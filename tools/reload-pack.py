"""Writes the released versions the /reload proof starts from (tests/reload/, tests/lib/oldwuber.lua).

A player who updates while the game runs and types /reload goes from a RELEASED Wuber to this tree's. The proof plays the
first half of the ride with the released code itself, so the packs hold it: tests/fixtures/reload/wuber-<version>.pack.

  python tools/reload-pack.py --add 2.9.5      write (or write again) the pack of a released tag (v2.9.5)
  python tools/reload-pack.py --check          every pack is exactly what its tag gives, and a new pack is needed or not
  python tools/reload-pack.py --report         what this tree adds to each packed version: code, pictures, changed pictures

A pack is one text file (no archive, so git can compare two versions and a reader can search them):
  wuber-pack 1
  version <x.y.z>
  text <lines> <path>     then that many lines: Wuber.toc, Bindings.xml and each code file, in .toc order.
                          Comments are blanked (same line numbers, the same byte code: --check compiles both).
  empty <path>            a language file: the proof plays in English, where they only register themselves
  file <blob> <path>      any other file of the addon (pictures, sounds, fonts): its name is what the game knew
Never edit a pack by hand: --check compares it with the tag.
"""
import argparse, os, re, shutil, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = os.path.join(ROOT, "tests", "fixtures", "reload")
FIRST = (2, 9, 0)  # the oldest version the proof covers (docs/RELOAD-PROOF.md)


def git(*args, text=True):
    out = subprocess.run(["git", "-C", ROOT, *args], capture_output=True, check=True).stdout
    return out.decode("utf-8") if text else out


def blobs(ref):
    """path under Wuber/ -> blob id"""
    out = {}
    for line in git("ls-tree", "-r", ref, "Wuber").splitlines():
        meta, path = line.split("\t", 1)
        out[path[len("Wuber/"):]] = meta.split()[2]
    return out


LONG = re.compile(r"\[(=*)\[")


def blank_comments(src):
    """The source without its comments; every line break stays, so line numbers do not move."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "-" and src.startswith("--", i):
            m = LONG.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                e = src.index(close, m.end()) + len(close)
                out.append(" " + "\n" * src.count("\n", i, e))
            else:
                e = src.find("\n", i)
                e = n if e < 0 else e
            i = e
        elif c in "\"'":
            e = i + 1
            while src[e] != c:
                e += 2 if src[e] == "\\" else 1
            out.append(src[i:e + 1])
            i = e + 1
        elif c == "[" and LONG.match(src, i):
            m = LONG.match(src, i)
            close = "]" + m.group(1) + "]"
            e = src.index(close, m.end()) + len(close)
            out.append(src[i:e])
            i = e
        else:
            out.append(c)
            i += 1
    text = "".join(out)
    return text


def toc_files(toc):
    out = []
    for line in toc.splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            out.append(line.replace("\\", "/"))
    return out


def tidy(src):
    """spaces at a line's end go too, unless a long string is there (then the file is left as it is)"""
    if LONG.search(src):
        return src
    return "\n".join(l.rstrip() for l in src.split("\n"))


def build(version):
    ref = "v" + version
    tree = blobs(ref)
    toc = git("show", ref + ":Wuber/Wuber.toc")
    out = ["wuber-pack 1", "version " + version]

    def put(path, text):
        if not text.endswith("\n"):
            text += "\n"
        lines = text.split("\n")[:-1]
        out.append("text %d %s" % (len(lines), path))
        out.extend(lines)

    put("Wuber.toc", toc)
    if "Bindings.xml" in tree:
        put("Bindings.xml", git("show", ref + ":Wuber/Bindings.xml"))
    listed = toc_files(toc)
    for path in listed:
        if path.startswith("Locales/"):
            out.append("empty " + path)
        else:
            put(path, tidy(blank_comments(git("show", ref + ":Wuber/" + path))))
    for path in sorted(tree):
        if path not in listed and path not in ("Wuber.toc", "Bindings.xml"):
            out.append("file %s %s" % (tree[path][:12], path))
    return "\n".join(out) + "\n"


def same_code(version, pack):
    """the packed code compiles to the same byte code as the tag's (names and line numbers included)"""
    files = read_pack(pack)["text"]
    bad = []
    lua = os.environ.get("WUBER_LUA") or shutil.which("lua5.1") or shutil.which("lua5.1.exe") or "lua5.1"
    with tempfile.TemporaryDirectory() as tmp:
        names = [p for p in files if p.endswith(".lua")]
        for i, p in enumerate(names):
            with open(os.path.join(tmp, "a%d" % i), "wb") as f:
                f.write(git("show", "v%s:Wuber/%s" % (version, p), text=False))
            with open(os.path.join(tmp, "b%d" % i), "wb") as f:
                f.write(files[p].encode("utf-8"))
        with open(os.path.join(tmp, "cmp.lua"), "w") as f:
            f.write("local dir, n = arg[1], tonumber(arg[2])\n"
                    "local function code(p) local h = assert(io.open(p, 'rb')) local s = h:read('*a') h:close() return string.dump(assert(loadstring(s, '@x'))) end\n"
                    "for i = 0, n - 1 do if code(dir .. '/a' .. i) ~= code(dir .. '/b' .. i) then print(i) end end\n")
        r = subprocess.run([lua, os.path.join(tmp, "cmp.lua"), tmp, str(len(names))], capture_output=True, text=True)
        if r.returncode != 0:
            return ["could not compare the byte code: " + r.stderr.strip()]
        bad = [names[int(x)] for x in r.stdout.split()]
    return bad


def pack_path(version):
    return os.path.join(PACKS, "wuber-%s.pack" % version)


def packs():
    out = []
    for name in sorted(os.listdir(PACKS)):
        m = re.fullmatch(r"wuber-(\d+\.\d+\.\d+)\.pack", name)
        if m:
            out.append(m.group(1))
    return out


def read_pack(path):
    with open(path, encoding="utf-8", newline="") as f:
        lines = f.read().split("\n")
    d = {"text": {}, "empty": [], "file": {}}
    i = 0
    while i < len(lines):
        kind, _, rest = lines[i].partition(" ")
        i += 1
        if kind == "text":
            n, _, p = rest.partition(" ")
            d["text"][p] = "\n".join(lines[i:i + int(n)]) + "\n"
            i += int(n)
        elif kind == "empty":
            d["empty"].append(rest)
        elif kind == "file":
            b, _, p = rest.partition(" ")
            d["file"][p] = b
    return d


def report():
    here = blobs("HEAD")
    code_now = toc_files(git("show", "HEAD:Wuber/Wuber.toc"))
    for v in packs():
        d = read_pack(pack_path(v))
        old_code = set(toc_files(d["text"]["Wuber.toc"]))
        new_code = [p for p in code_now if p not in old_code]
        other = {p: b for p, b in here.items() if p not in code_now and p not in ("Wuber.toc", "Bindings.xml")}
        new = sorted(p for p in other if p not in d["file"])
        changed = sorted(p for p, b in other.items() if p in d["file"] and not b.startswith(d["file"][p]))
        print("from %s: %d new code files, %d new pictures and other files, %d changed ones" % (v, len(new_code), len(new), len(changed)))
        for title, l in (("new code", new_code), ("new file", new), ("changed file (the game may still show the old one)", changed)):
            for p in l:
                print("  %s: %s" % (title, p))


def check(new_later=False):
    bad = 0
    have = packs()
    if not have:
        print("reload-pack: no packs in tests/fixtures/reload")
        return 1
    with open(os.path.join(ROOT, "tests", "lib", "oldwuber.lua"), encoding="utf-8") as f:
        used = re.findall(r'"([\d.]+)"', re.search(r"^Old\.versions = \{(.*)\}", f.read(), re.M).group(1))
    if sorted(used) != have:
        print("reload-pack: packs are %s, Old.versions in tests/lib/oldwuber.lua says %s" % (", ".join(have), ", ".join(used)))
        bad += 1
    for v in have:
        try:
            want = build(v)
        except subprocess.CalledProcessError:
            print("reload-pack: cannot read the tag v%s (git fetch --tags): not checked, counted as a failure" % v)
            bad += 1
            continue
        with open(pack_path(v), encoding="utf-8", newline="") as f:
            got = f.read()
        if got != want:
            print("reload-pack: tests/fixtures/reload/wuber-%s.pack is not what v%s gives" % (v, v))
            bad += 1
        differ = same_code(v, pack_path(v))
        for p in differ:
            print("reload-pack: %s of %s does not compile to the same code" % (p, v))
            bad += 1
        if got == want and not differ:
            print("reload-pack: %s is exactly v%s" % (v, v))
    lists = {tuple(toc_files(read_pack(pack_path(v))["text"]["Wuber.toc"])) for v in have}
    for tag in git("tag", "--list", "v*").split():
        m = re.fullmatch(r"v(\d+)\.(\d+)\.(\d+)", tag)
        if m and tuple(map(int, m.groups())) >= FIRST:
            if tuple(toc_files(git("show", tag + ":Wuber/Wuber.toc"))) not in lists:
                print("reload-pack: %s has a file list no pack covers: python tools/reload-pack.py --add %s" % (tag, tag[1:]))
                bad += 0 if new_later else 1
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--add", metavar="VERSION")
    g.add_argument("--check", action="store_true")
    g.add_argument("--report", action="store_true")
    ap.add_argument("--new-later", action="store_true", help="with --check: a release without a pack is said, and is no failure (a release branch fails)")
    a = ap.parse_args()
    if a.add:
        if not re.fullmatch(r"\d+\.\d+\.\d+", a.add):
            ap.error("a released version, like 2.9.5")
        text = build(a.add)
        os.makedirs(PACKS, exist_ok=True)
        with open(pack_path(a.add), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("wrote tests/fixtures/reload/wuber-%s.pack (%d KB)" % (a.add, len(text) // 1024))
        return 0
    if a.report:
        report()
        return 0
    return check(a.new_later)


if __name__ == "__main__":
    sys.exit(main())
