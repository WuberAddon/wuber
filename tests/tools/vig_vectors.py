"""Writes tests/fixtures/vig-proofs.txt: proofs made with a TEST key, and thousands of texts that are no proof.

    python tools/vig-issue.py new-key --out <file in a temporary folder>
    python tests/tools/vig_vectors.py --key <that file> [--out <file>] [--bad 2500]

The test key itself is never kept in the repository; the start of its public number is in TEST_KEYS of tools/vig-issue.py (a new
key: add it there first). The same key and options give the same file. Rows (tab between fields):
    public  <the test key's public number>
    good    <serial> <world> <name as typed> <the name's key> <proof>
    bad     <row number of a good proof> <from> <to> <instead> <name, or empty: the same name> <world, or empty: the same world>
    near    <row number of a good proof> <limb> <a block, 256 hex digits>: differs from that proof's own block in this one limb only,
            as Proof.lua holds the two when it compares them (both divided by 2^2048)
A bad text is the good proof with the letters from..to (counted from 1) taken out and <instead> put in.
Python's own check says what each row is before it is written; tests/core/proof_test.lua asks the addon the same.
"""
import argparse
import importlib.util
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
spec = importlib.util.spec_from_file_location("vig_issue", os.path.join(ROOT, "tools", "vig-issue.py"))
V = importlib.util.module_from_spec(spec)
spec.loader.exec_module(V)

WORLD = "EU-PvE"  # the world of the names below
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
# the fake game's own characters, so that other tests have proofs for them (serial = place in this list)
CAST = ["Anita Lift", "Wuber TestCharacter", "Bob Stone", "Wuber Rocks", "Dan Miller", "Ana Smith", "Rita Rider", "Nora Frost",
        "Vig Lock", "Pop Lock", "Mia Runner", "Dan Driver", "Cal Driver", "Abe Cross", "Sela Stranger", "Gold Rider", "Bob",
        "Testchar", "Observer", "Locko", "Bob Rider"]
SPELLINGS = ["ANA SMITH", "ana smith", "Ana-Smith", " Ana   Smith ", "Ana Smith-CAMWOW EU4 Realm 7", "Dan-CAMWOWEU4Realm7PvE",
             "Jean-Luc Picard", "Jean-Luc-Picard", "Jean--Luc Picard", "Ana\tSmith", "Ana- Smith", "-Ana Smith-", "Ana-Realm5",
             "\u00c9lodie M\u00fcller", "\u00e9lodie m\u00fcller", "\u00c9LODIE M\u00dcLLER", "\u00c5sa-\u00d6berg", "Zo\u00eb-Ma\u00ebl D\u2019Arc",
             "\u0410\u043d\u043d\u0430 \u041b\u0438\u0444\u0442", "\u0410\u043d\u043d\u0430-\u041b\u0438\u0444\u0442", "\u5b89\u5a1c \u51ef\u5e03",
             "\uc548\ub098 \ub9ac\ud504\ud2b8", "\u0130pek I\u015f\u0131k", "Ana Smith-Jones-Realm5"]


def cube_root(n):
    lo, hi = 0, 1 << (n.bit_length() // 3 + 2)
    while lo < hi:
        mid = (lo + hi + 1) // 2
        lo, hi = (mid, hi) if mid ** 3 <= n else (lo, mid - 1)
    return lo


def build(n, d, want_bad):
    r = random.Random(296)
    parts = ["an", "bel", "cor", "dra", "el", "fin", "gor", "hal", "is", "jo", "kar", "lu", "mor", "nim", "or", "pel", "ra", "sil", "tor", "u",
             "vex", "wy", "yl", "zan", "\u00e9", "\u00f6r", "\u00fc", "\u00f1a"]

    def word():
        w = "".join(r.choice(parts) for _ in range(r.randint(2, 4)))[:12]
        return w[0].upper() + w[1:]

    good = [(i + 1, WORLD, name) for i, name in enumerate(CAST)] + [(100 + i, WORLD, name) for i, name in enumerate(SPELLINGS)]
    good += [(500 + i, WORLD, name) for i, name in enumerate(CAST[:4])]  # a second serial for the same person
    good += [(V.MAX_SERIAL, WORLD, "Ana Smith"), (9, WORLD, "Ana Smith")]
    good += [(800 + i, world, "Ana Smith") for i, world in enumerate(V.WORLDS)]  # the same name in every world
    good += [(820, "US-PvP", "Vig Lock"), (821, "US-PvP", "Gold Rider")]
    while len(good) < 220:
        good.append((r.randint(1, V.MAX_SERIAL), r.choice(V.WORLDS), word() + r.choice([" ", " ", " ", "-", "  "]) + word()))
    good = [(s, name, V.name_key(name), V.issue(n, d, s, world, name), world) for s, world, name in good]
    for s, name, _, proof, world in good:
        assert V.check_proof(n, proof, world, name) == s

    bad, seen = [], set()

    def add(row, a, b, instead, name="", world=""):
        s, own, _, proof, there = good[row]
        text = proof[:a - 1] + instead + proof[b:]
        if (text == proof and not name and not world) or (text, name or own, world or there) in seen:
            return
        assert V.check_proof(n, text, world or there, name or own) is None, (row, a, b, instead, name, world)
        assert not set("\t\r\n") & set(instead + name)
        seen.add((text, name or own, world or there))
        bad.append((row + 1, a, b, instead, name, world))

    def number(row, value, serial=None):
        s, proof = good[row][0], good[row][3]
        add(row, 1, len(proof), V.to_text(serial or s, value))

    def raw(seed, clear=True):
        out = b"".join(V.hashlib.sha256(seed + i.to_bytes(4, "big")).digest() for i in range(4))
        return int.from_bytes(out, "big") % (1 << (1023 if clear else 1024))

    for row, (s, name, key, proof, world) in enumerate(good):
        dot, end = proof.index(".") + 1, len(proof)
        value = int.from_bytes(V.base64.urlsafe_b64decode(proof[dot:] + "="), "big")
        # the same number written another way
        last = LETTERS.index(proof[-1])
        for spare in (1, 2, 3):
            add(row, end, end, LETTERS[last + spare])
        add(row, end + 1, end, r.choice(["=", "A", " ", "==", "."]))
        add(row, 1, 0, r.choice(["0", " ", "+", "-", "1", "\u00a0"]))
        add(row, dot, dot, r.choice(["", ":", ",", "..", " .", ".0"]))
        for i in range(dot, end):
            if proof[i] in "-_":
                add(row, i + 1, i + 1, "+" if proof[i] == "-" else "/")
                break
        # another serial, another world, another name, another proof's letters
        for there in V.WORLDS if row < 4 else [r.choice(V.WORLDS)]:
            if there != world:
                add(row, 1, 0, "", "", there)
        add(row, 1, dot - 1, str(s % V.MAX_SERIAL + 1))
        add(row, 1, dot - 1, str(r.randint(1, V.MAX_SERIAL)))
        t = r.choice([g for g in good if g[2] != key and "\t" not in g[1]])
        add(row, 1, 0, "", t[1])
        add(row, 1, 0, "", key.decode("utf-8") + r.choice(["a", "s", " two", "\u00e9", "'"]))
        if row % 4:
            continue
        add(row, dot + 1, end, t[3].split(".")[1])
        # near numbers, and numbers made without the key
        if value + n < 1 << 1024:
            number(row, value + n)
        number(row, n - value)
        number(row, r.getrandbits(1023))
        number(row, r.choice([value - 1, value + 1, value ^ (1 << r.randrange(1023))]))
        root = cube_root(V.block(s, world, key))
        number(row, root + r.randint(0, 1))
        number(row, cube_root(V.block(s, world, key) + r.randint(1, 5) * n) + r.randint(0, 1))
        # signed by the right key, but not this text
        text = b"wuber-vig:3:%d:%s:" % (s, world.encode("ascii"))
        seed = r.choice([b"wuber-vig:2:%d:" % s + key, b"wuber-vig:3:%d:" % s + key, text + key + b" ", text[:-1] + key, key])
        number(row, pow(raw(seed), d, n))
        whole = raw(text + key, False)
        if V.block(s, world, key) != whole < n:
            number(row, pow(whole, d, n))
    for row, value in enumerate([0, 1, 2, 3, n - 1, n, n + 1, (1 << 1024) - 1, 1 << 1023, n // 2]):
        number(row, value)
    while len(bad) < want_bad:  # one letter changed, dropped, doubled or two swapped, anywhere
        row = r.randrange(len(good))
        proof = good[row][3]
        i = r.randint(1, len(proof) - 1)
        c = proof[i - 1]
        what = r.randrange(10)
        if what < 7:
            add(row, i, i, r.choice(LETTERS))
        elif what == 7:
            add(row, i, i, "")
        elif what == 8:
            add(row, i, i, c + c)
        else:
            add(row, i, i + 1, proof[i] + c)
    return good, bad


def near(n, good):
    """Blocks that differ from a proof's own in one limb of the comparison."""
    out = []
    for limb in (1, 2, 16, 32, 33, 48, 63, 64):
        for row, (s, _, key, _, world) in enumerate(good):
            held = V.block(s, world, key) * pow(2, -2048, n) % n
            changed = held ^ (1 << (16 * (limb - 1)))
            block = changed * pow(2, 2048, n) % n
            if changed < n and block < 1 << 1023:
                out.append((row + 1, limb, block))
                break
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--key", required=True)
    ap.add_argument("--out", default=os.path.join(ROOT, "tests", "fixtures", "vig-proofs.txt"))
    ap.add_argument("--bad", type=int, default=2500)
    o = ap.parse_args()
    n, d = V.read_key(o.key)
    if not ("%0256x" % n).startswith(V.TEST_KEYS):
        V.stop("a new test key: add the first 32 digits of its public number to TEST_KEYS in tools/vig-issue.py first")
    good, bad = build(n, d, o.bad)
    with open(o.out, "w", encoding="utf-8", newline="\n") as f:
        f.write("# Made by tests/tools/vig_vectors.py with a TEST key (the key itself is not kept): what a row means is written there.\n")
        f.write("public\t%0256x\n" % n)
        for s, name, key, proof, world in good:
            f.write("good\t%d\t%s\t%s\t%s\t%s\n" % (s, world, name.replace("\t", "\\t"), key.decode("utf-8"), proof))
        for row in bad:
            f.write("bad\t%d\t%d\t%d\t%s\t%s\t%s\n" % row)
        for row in near(n, good):
            f.write("near\t%d\t%d\t%0256x\n" % row)
    print("%d good, %d bad" % (len(good), len(bad)))


if __name__ == "__main__":
    main()
