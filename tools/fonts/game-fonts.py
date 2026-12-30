"""Copies the game's own text fonts out of an installed client, so that their letters can be read from the files themselves
(tools/fonts/locale-glyphs.py --game <folder>). Only reads the client. The fonts belong to the game: never commit them, never ship them.
  python tools/fonts/game-fonts.py "C:/Program Files (x86)/World of Warcraft" <folder outside the repository> [product, default wowf]"""
import glob, os, struct, sys, zlib

# (the numbers the client's file list gives these names; the first four are the ones Wuber draws in)
FONTS = {"ARIALN.TTF": 615958, "2002.TTF": 615966, "ARKai_T.ttf": 615974, "bLEI00D.ttf": 615963, "FRIZQT__.TTF": 615960, "FRIZQT___CYR.TTF": 615971,
         "2002B.TTF": 615968, "ARHei.ttf": 615964, "bKAI00M.ttf": 615965, "bHEI00M.ttf": 615969, "bHEI01B.ttf": 615977}


def unpack(d):
    """one file of the archive: a head and its pieces, each plain or zipped"""
    if d[:4] != b"BLTE":
        raise ValueError("not a file of the archive")
    head = struct.unpack(">I", d[4:8])[0]
    pieces, at = [(len(d) - 8, 0)], 8
    if head:
        pieces, at = [struct.unpack_from(">II", d, 12 + 24 * i) for i in range(int.from_bytes(d[9:12], "big"))], head
    out = []
    for size, _ in pieces:
        x, at = d[at:at + size], at + size
        if x[:1] not in (b"N", b"Z"):
            raise ValueError("a piece of another kind: %r" % x[:1])
        out.append(x[1:] if x[:1] == b"N" else zlib.decompress(x[1:]))
    return b"".join(out)


def main(game, out, product="wowf"):
    rows = [ln.split("|") for ln in open(os.path.join(game, ".build.info"), encoding="utf-8").read().splitlines()]
    cols = [c.split("!")[0] for c in rows[0]]
    row = [r for r in rows[1:] if r[cols.index("Product")] == product][0]
    key = row[cols.index("Build Key")]
    data = os.path.join(game, "Data")
    conf = dict(ln.split(" = ", 1) for ln in open(os.path.join(data, "config", key[:2], key[2:4], key)).read().splitlines() if " = " in ln)
    newest, where = {}, {}
    for f in glob.glob(os.path.join(data, "data", "*.idx")):
        n = os.path.basename(f)
        newest[n[:2]] = max(n, newest.get(n[:2], ""))
    for n in newest.values():
        d = open(os.path.join(data, "data", n), "rb").read()
        for o in range(0x28, 0x28 + struct.unpack_from("<I", d, 0x20)[0], 18):
            v = int.from_bytes(d[o + 9:o + 14], "big")
            where.setdefault(d[o:o + 9], (v >> 30, v & 0x3FFFFFFF, struct.unpack_from("<I", d, o + 14)[0]))

    def stored(ekey):
        part, at, size = where[ekey[:9]]
        with open(os.path.join(data, "data", "data.%03d" % part), "rb") as f:
            f.seek(at + 30)
            return unpack(f.read(size - 30))

    enc = stored(bytes.fromhex(conf["encoding"].split()[1]))
    page, count = struct.unpack_from(">H", enc, 5)[0] * 1024, struct.unpack_from(">I", enc, 9)[0]
    first, keys = 22 + struct.unpack_from(">I", enc, 18)[0] + count * 32, {}
    for p in range(count):
        o = first + p * page
        end = o + page
        while o < end and enc[o]:
            keys[enc[o + 6:o + 22]] = enc[o + 22:o + 38]
            o += 22 + 16 * enc[o]
    root = stored(keys[bytes.fromhex(conf["root"].split()[0])])
    o, names, found = struct.unpack_from("<I", root, 4)[0], {i: n for n, i in FONTS.items()}, {}
    while o < len(root):
        n, _, f1, f2, f3 = struct.unpack_from("<IIIIB", root, o)
        o += 17
        steps = struct.unpack_from("<%di" % n, root, o)
        o += 4 * n
        i = -1
        for j, step in enumerate(steps):
            i += step + 1
            if i in names:
                found.setdefault(i, root[o + 16 * j:o + 16 * j + 16])
        o += 16 * n + (0 if (f1 | f2 | f3 << 17) & 0x10000000 else 8 * n)
    os.makedirs(out, exist_ok=True)
    for i, ckey in sorted(found.items()):
        d = stored(keys[ckey])
        open(os.path.join(out, names[i]), "wb").write(d)
        print(names[i], len(d), "bytes")
    print("client", row[cols.index("Version")], "-", len(found), "of", len(FONTS), "fonts")


if __name__ == "__main__":
    main(*sys.argv[1:4])
