"""tools/make_stow_art.py on a tiny synthetic sheet: the cell map, and each check that refuses a cell.
  python tools/test_make_stow_art.py   (needs Pillow)"""
import contextlib
import importlib.util
import io
import json
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))

try:
    from PIL import Image, ImageDraw
    spec = importlib.util.spec_from_file_location("make_stow_art", os.path.join(HERE, "make_stow_art.py"))
    ART = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(ART)
except ImportError:  # no Pillow
    ART = None

SIZE = 64   # source cell; the pupil travel is 4 px of 256, so 1 px here


def colour(col, row):
    return (20 + 25 * col, 40 + 40 * row, 200, 255)


def sheets(white_box=(20, 20, 44, 40), pupil_box=(28, 26, 35, 33)):
    out = {k: Image.new("RGBA", (8 * SIZE, 4 * SIZE), (0, 0, 0, 0)) for k in ART.SHEETS}

    def rect(key, col, row, box, fill):
        x, y = col * SIZE, row * SIZE
        ImageDraw.Draw(out[key]).rectangle((x + box[0], y + box[1], x + box[2], y + box[3]), fill=fill)

    for col in range(8):
        for row in (0, 1):
            rect("body", col, row, (8, 8, 55, 55), colour(col, row))
            rect("white", col, row, white_box, (255, 255, 255, 255))
            rect("pupil", col, row, pupil_box, (0, 0, 0, 255))
            if col == ART.TOP_COLUMN:
                rect("top", col, row, (16, 12, 48, 24), (250, 200, 0, 255))
    for face_row, layer_row in ((0, 0), (2, 1)):
        stack = None
        for key in ("body", "white", "pupil", "top"):
            part = out[key].crop((0, layer_row * SIZE, 8 * SIZE, (layer_row + 1) * SIZE))
            stack = part if stack is None else Image.alpha_composite(stack, part)
        out["full"].paste(stack, (0, face_row * SIZE))
    for col in range(8):
        rect("full", col, 1, (8, 8, 55, 55), colour(col, 2))
        rect("full", col, 3, (8, 8, 55, 55), colour(col, 3))
    return out


@unittest.skipIf(ART is None, "Pillow is not installed")
class StowArt(unittest.TestCase):
    def run_tool(self, made, *extra):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        src = os.path.join(tmp.name, "art", "sheets")
        os.makedirs(src)
        for key, img in made.items():
            img.save(os.path.join(src, ART.SHEETS[key]))
        out = os.path.join(tmp.name, "out")
        text = io.StringIO()
        with contextlib.redirect_stdout(text):
            code = ART.main([os.path.dirname(src), "--cell", "16", "--out", out] + list(extra))
        return code, text.getvalue(), out

    def decode(self, path):
        """RGBA picture of an RLE TGA with bottom-up rows."""
        with open(path, "rb") as f:
            raw = f.read()
        self.assertEqual(raw[2], 10)
        self.assertEqual(raw[17], 0x08)
        _, px, w, h, _ = ART.tga_rle.decode_tga_raw(raw)
        return Image.frombytes("RGBA", (w, h), px, "raw", "BGRA").transpose(Image.FLIP_TOP_BOTTOM)

    def near(self, got, want, where):
        """Within a few steps: Lanczos rings beside an edge."""
        self.assertLessEqual(max(abs(a - b) for a, b in zip(got, want)), 12, (where, got, want))

    def test_cell_map(self):
        with tempfile.TemporaryDirectory() as d:
            manifest = os.path.join(d, "m.json")
            code, text, out = self.run_tool(sheets(), "--manifest", manifest)
            self.assertEqual(code, 0, text)
            with open(manifest, encoding="utf-8") as f:
                data = json.load(f)
        atlas = self.decode(os.path.join(out, "stow.tga"))
        top = self.decode(os.path.join(out, "stow_top.tga"))
        self.assertEqual(atlas.size, (128, 128))
        self.assertEqual(top.size, (32, 16))
        for col in range(8):
            def at(row, x, y):
                return atlas.getpixel((col * 16 + x, row * 16 + y))
            for row, want in ((0, colour(col, 0)), (1, colour(col, 1)), (6, colour(col, 2)), (7, colour(col, 3))):
                self.near(at(row, 3, 8), want, (col, row))
            for row in (2, 3):
                self.near(at(row, 6, 7), (255, 255, 255, 255), (col, row))
                self.assertEqual(at(row, 1, 1)[3], 0)
            for row in (4, 5):
                self.near(at(row, 8, 7), (0, 0, 0, 255), (col, row))
        for x in (8, 24):
            self.near(top.getpixel((x, 4)), (250, 200, 0, 255), x)
        self.assertEqual(data["cell"], 16)
        self.assertEqual(data["creatures"][0]["calm"], {"difference": 0, "pupil_outside": 0,
                                                        "eye_midpoint_256": [128.0, 120.0]})

    def refused(self, made, words):
        code, text, out = self.run_tool(made)
        self.assertEqual(code, 1, text)
        self.assertIn(words, text)
        self.assertFalse(os.path.exists(out), "a failing sheet writes nothing")

    def test_edge_touched(self):
        made = sheets()
        made["full"].putpixel((3 * SIZE + 1, SIZE + 30), (9, 9, 9, 255))
        self.refused(made, "s4 Backseat: full blink touches the outer 2 px")

    def test_layers_differ_from_the_face(self):
        made = sheets()
        ImageDraw.Draw(made["full"]).rectangle((10, 2 * SIZE + 40, 20, 2 * SIZE + 50), fill=(255, 0, 0, 255))
        self.refused(made, "s1 Fizzle: delighted layers differ from the full face")

    def test_pupil_without_room(self):
        self.refused(sheets(white_box=(28, 20, 44, 40)), "calm pupils leave the white")

    def test_top_layer_on_another_creature(self):
        made = sheets()
        made["top"].putpixel((30, 30), (1, 2, 3, 255))
        self.refused(made, "s1 Fizzle: has a top layer")

    def test_missing_sheet(self):
        made = sheets()
        del made["pupil"]
        code, text, _ = self.run_tool(made)
        self.assertEqual(code, 2)
        self.assertIn("stow-3d-eyes-pupil.png", text)


if __name__ == "__main__":
    unittest.main()
