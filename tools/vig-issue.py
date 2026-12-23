"""Makes and checks VIG proofs (the maintainer's tool; Wuber/Core/Proof.lua is the side that checks them in the game).

    python tools/vig-issue.py new-key --out <file>
        makes a private key file and prints only the public number, for Mod.PUBLIC in Wuber/Core/Proof.lua. Never writes over a
        file, and never inside a git work tree. Whoever has this file can make proofs: keep it private, and keep a copy of it.
    python tools/vig-issue.py issue --key <file> --serial N --world EU-PvE --name "First Last"
        prints one proof, for the character with exactly this name in that world (its region and ruleset, as Wuber's settings name
        it). It says beside it which name key was signed, and warns when that is not the name as typed. Give every person a
        serial number of their own (1 to 999999): the numbers given out are kept in <file>.serials, beside the key, and one
        given to somebody else before is warned of. Both files are private.
    python tools/vig-issue.py check --proof <proof> --world EU-PvE --name "First Last" [--public <256 hex digits>]
        says whether the proof is good for that name in that world (exit code 0 or 1), with the public number of Proof.lua unless
        one is given. It does not look at W.VIG_REVOKED.
    python tools/vig-issue.py release-check
        exit code 1 while Proof.lua holds a test key (TEST_KEYS here, tests/fixtures/vig-proofs.txt) or no usable number.
        tools/release.sh runs it.

Only Python's standard library. The private key is never printed. Tests: python tools/test_vig_issue.py
"""
import argparse
import base64
import hashlib
import json
import os
import re
import secrets
import sys
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROOF_LUA = os.path.join("Wuber", "Core", "Proof.lua")
FIXTURE = os.path.join("tests", "fixtures", "vig-proofs.txt")
BITS, E = 1024, 3
MAX_SERIAL = 999999
# the rulesets of Wuber/Core/Base.lua (W.RulesetOf)
WORLDS = [region + "-" + rule for region in ("EU", "US") for rule in ("PvE", "PvP", "RP", "RPPvP", "HC")]
# The start of every public number tests/fixtures/vig-proofs.txt ever had. Their private halves lay in temporary folders: none may be
# released. tests/tools/vig_vectors.py writes no fixture with a key that is not named here; never take one out.
TEST_KEYS = ("f45cddd2ff6a5c0d5727f4fdc93380c7",)


def say(text):
    sys.stderr.write("vig-issue: " + text + "\n")


def stop(text):
    say(text)
    raise SystemExit(1)


# --- the name's key: the same answer as W.Key (Wuber/Core/Runtime.lua), byte by byte: only A-Z change case, accents stay ---

def split_name(name):
    if b"-" not in name:
        return name
    person = re.match(rb"([^ \t-\r]+ [^ \t-\r]+)-.+\Z", name, re.S)
    if person:
        return person.group(1)
    tail = re.match(rb"(.+)-([^-]+)\Z", name, re.S)
    if tail and (re.search(rb"[0-9]", tail.group(2)) or tail.group(2).lower().startswith(b"camwow")):
        name = tail.group(1)
    if b" " not in name:
        name = re.sub(rb"\A(.+)-([^-]+)\Z", rb"\1 \2", name, flags=re.S)
    return name


def name_key(name):
    """W.Key's answer as bytes, or None. (A player's own realm after the name is only known in the game: leave it out.)"""
    k = split_name(name.encode("utf-8")).lower()
    k = re.sub(rb"[ \t-\r]+", b" ", k)
    k = re.sub(rb"\A ", b"", k)
    k = re.sub(rb" \Z", b"", k)
    k = re.sub(rb"-+", b"-", k)
    k = k.replace(b" -", b" ").replace(b"- ", b" ")
    k = re.sub(rb"\A-", b"", k)
    k = re.sub(rb"-\Z", b"", k)
    return k or None


# --- the signature ---

def block(serial, world, key):
    seed = b"wuber-vig:3:%d:%s:" % (serial, world.encode("ascii")) + key
    out = b"".join(hashlib.sha256(seed + i.to_bytes(4, "big")).digest() for i in range(4))
    return int.from_bytes(bytes([out[0] & 127]) + out[1:], "big")


def to_text(serial, number):
    return "%d.%s" % (serial, base64.urlsafe_b64encode(number.to_bytes(BITS // 8, "big")).decode().rstrip("="))


def check_proof(n, proof, world, name):
    """The serial number, or None. One proof has one spelling only."""
    m = re.match(r"([1-9][0-9]{0,5})\.([A-Za-z0-9_-]{171})\Z", proof)
    key = name_key(name)
    if not m or not key:
        return None
    serial, number = int(m.group(1)), int.from_bytes(base64.urlsafe_b64decode(m.group(2) + "="), "big")
    if number >= n or to_text(serial, number) != proof or pow(number, E, n) != block(serial, world, key):
        return None
    return serial


def is_prime(n, rounds=64):
    for p in (2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37):
        if n % p == 0:
            return n == p
    d, r = n - 1, 0
    while d % 2 == 0:
        d, r = d // 2, r + 1
    for _ in range(rounds):
        x = pow(secrets.randbelow(n - 3) + 2, d, n)
        if x in (1, n - 1):
            continue
        for _ in range(r - 1):
            x = x * x % n
            if x == n - 1:
                break
        else:
            return False
    return True


def make_prime(bits):
    while True:
        p = secrets.randbits(bits) | (3 << (bits - 2)) | 1  # the top two bits: the product then has all its bits
        if p % E != 1 and is_prime(p):
            return p


def make_key():
    p = make_prime(BITS // 2)
    q = make_prime(BITS // 2)
    while abs(p - q) >> (BITS // 2 - 100) == 0:
        q = make_prime(BITS // 2)
    return {"kind": "wuber-vig-key", "n": "%0256x" % (p * q), "p": "%x" % p, "q": "%x" % q}


def in_work_tree(path):
    folder = os.path.dirname(os.path.realpath(path))
    while True:
        if os.path.exists(os.path.join(folder, ".git")):
            return True
        up = os.path.dirname(folder)
        if up == folder:
            return False
        folder = up


def write_key(path):
    """Makes the key file; returns the public number."""
    if in_work_tree(path):
        stop("%s is inside a git work tree: choose a private folder outside every repository" % path)
    if os.path.lexists(path):
        stop("%s is already there: a key file is never written over" % path)
    key = make_key()
    try:
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    except OSError as e:
        stop("cannot make %s: %s" % (path, e.strerror))
    with os.fdopen(fd, "w", encoding="ascii", newline="\n") as f:
        json.dump(key, f, indent=1)
        f.write("\n")
        f.flush()
        os.fsync(f.fileno())
    return key["n"]


def read_key(path):
    """(n, d). No message ever shows what is in the file."""
    try:
        with open(path, encoding="ascii") as f:
            key = json.load(f)
        n, p, q = (int(key[k], 16) for k in ("n", "p", "q"))
        good = key["kind"] == "wuber-vig-key" and p * q == n and n.bit_length() == BITS
        d = pow(E, -1, (p - 1) * (q - 1)) if good else None
    except OSError as e:
        stop("cannot read %s: %s" % (path, e.strerror))
    except Exception:
        d = None
    if d is None:
        stop("%s is not a key file of this tool" % path)
    return n, d


def issue(n, d, serial, world, name):
    key = name_key(name)
    if not key:
        stop("the name is empty")
    if not 1 <= serial <= MAX_SERIAL:
        stop("the serial number is 1 to %d" % MAX_SERIAL)
    if world not in WORLDS:
        stop("the world is one of " + ", ".join(WORLDS))
    proof = to_text(serial, pow(block(serial, world, key), d, n))
    if check_proof(n, proof, world, name) != serial:
        stop("the proof did not check out: nothing printed")
    return proof


def note_serial(keyfile, serial, world, key):
    """Writes down who has this number, beside the key file; returns who else had it before."""
    path, who = keyfile + ".serials", "%s\t%s" % (world, key.decode("utf-8"))
    if in_work_tree(path):
        raise OSError("inside a git work tree")
    try:
        with open(path, encoding="utf-8") as f:
            given = [line.rstrip("\n").split("\t", 1) for line in f if "\t" in line]
    except FileNotFoundError:
        given = []
    had = [g[1] for g in given if g[0] == str(serial)]
    if who not in had:
        with open(path, "a", encoding="utf-8", newline="\n") as f:
            f.write("%d\t%s\n" % (serial, who))
    return [h.replace("\t", " ") for h in dict.fromkeys(had) if h != who]


def public_of(root):
    """The public number in Proof.lua, or None."""
    try:
        with open(os.path.join(root, PROOF_LUA), encoding="utf-8") as f:
            found = re.findall(r'^Mod\.PUBLIC = "([^"\n]*)"', f.read(), re.M)
    except OSError:
        return None
    return found[0] if len(found) == 1 and re.match(r"[89a-f][0-9a-f]{254}[13579bdf]\Z", found[0]) else None


def test_public(root):
    try:
        with open(os.path.join(root, FIXTURE), encoding="utf-8") as f:
            m = re.search(r"^public\t([0-9a-f]{256})$", f.read(), re.M)
    except OSError:
        return None
    return m and m.group(1)


def release_problem(root):
    """Why this tree may not be released, or None."""
    have, test = public_of(root), test_public(root)
    if have is None:
        return "Wuber/Core/Proof.lua has no usable public number"
    if test is None:
        return "tests/fixtures/vig-proofs.txt does not name the test key, so it cannot be ruled out"
    if have == test or have.startswith(TEST_KEYS):
        return "Wuber/Core/Proof.lua still holds the TEST key: put the maintainer's public number in Mod.PUBLIC"
    return None


def main(argv=None):
    ap = argparse.ArgumentParser(description="Makes and checks VIG proofs.")
    sub = ap.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("new-key")
    a.add_argument("--out", required=True)
    a = sub.add_parser("issue")
    a.add_argument("--key", required=True)
    a.add_argument("--serial", required=True, type=int)
    a.add_argument("--world", required=True, choices=WORLDS)
    a.add_argument("--name", required=True)
    a = sub.add_parser("check")
    a.add_argument("--proof", required=True)
    a.add_argument("--world", required=True, choices=WORLDS)
    a.add_argument("--name", required=True)
    a.add_argument("--public")
    a = sub.add_parser("release-check")
    a.add_argument("root", nargs="?", default=ROOT)
    o = ap.parse_args(argv)
    if "name" in o:
        o.name = unicodedata.normalize("NFC", o.name)  # one code point for a letter with an accent, as in the game
    if o.cmd == "new-key":
        print(write_key(o.out))
    elif o.cmd == "issue":
        n, d = read_key(o.key)
        proof = issue(n, d, o.serial, o.world, o.name)
        key = name_key(o.name)
        say("signed for the name key: %s (%s)" % (key.decode("utf-8"), o.world))
        if key != " ".join(o.name.split()).encode("utf-8").lower():
            say("WARNING: that is not the name as typed. The proof is good for everybody whose name gives this key")
        if not o.name.isascii():
            say("letters with accents count exactly as typed: write the name as the game shows it")
        try:
            others = note_serial(o.key, o.serial, o.world, key)
        except (OSError, UnicodeError):
            others = []
            say("WARNING: the list of numbers given out (%s.serials) cannot be kept: unreadable, or inside a git work tree" % o.key)
        if others:
            say("WARNING: number %d was given out before, for %s. Revoking it takes the mark from all of them" % (o.serial, ", ".join(others)))
        print(proof)
    elif o.cmd == "check":
        public = o.public or public_of(ROOT)
        if not public or not re.match(r"[0-9a-f]{256}\Z", public):
            stop("no usable public number (256 hex digits)")
        serial = check_proof(int(public, 16), o.proof, o.world, o.name)
        print("good: serial %d" % serial if serial else "NOT good for this name in this world")
        return 0 if serial else 1
    else:
        why = release_problem(o.root)
        if why:
            stop(why)
        print("vig-issue: Proof.lua holds no test key")
    return 0


if __name__ == "__main__":
    sys.exit(main())
