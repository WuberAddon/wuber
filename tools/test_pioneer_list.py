"""Tests for tools/pioneer-list.py: the answer of the service is untrusted, and a release never stops for it. No network: files and a local port nobody listens on.
    python tools/test_pioneer_list.py
"""
import contextlib
import importlib.util
import io
import json
import os
import shutil
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("pioneer_list", os.path.join(HERE, "pioneer-list.py"))
pl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pl)


def answer(*rows, **more):
    return json.dumps(dict({"v": 1, "places": 1000, "pioneers": [dict(zip(("no", "name", "realm"), r)) for r in rows]}, **more))


class List(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.root, True)
        self.path = os.path.join(self.root, pl.FILE)
        os.makedirs(os.path.dirname(self.path))
        with open(self.path, "w", encoding="utf-8", newline="") as f:
            f.write("-- head\n-- BEGIN PIONEERS (tools/pioneer-list.py)\nW.PIONEER_LEFT = 1000\nW.PIONEER_LIST = {\n}\n-- END PIONEERS\n")

    def file(self):
        with open(self.path, encoding="utf-8", newline="") as f:
            return f.read()

    def run_it(self, text, *more):
        src = os.path.join(self.root, "answer.json")
        with open(src, "wb") as f:
            f.write(text if isinstance(text, bytes) else text.encode("utf-8"))
        out = io.StringIO()
        out.reconfigure = lambda **k: None
        with contextlib.redirect_stdout(out):
            code = pl.main(["--root", self.root, *(more or ("--from", src))])
        return code, out.getvalue()

    def test_a_good_answer_is_written_as_one_text_for_each_realm_type(self):
        code, out = self.run_it(answer((12, "Rowan Vale", "US-RP"), (2, "\u00c9mile O'Dray", "EU-PvE"), (1, "Jean-Luc Marsh", "EU-PvE"), (3, "\u0418\u0432\u0430\u043d \u041f\u0435\u0442\u0440\u043e\u0432", "EU-PvE")))
        self.assertEqual(code, 0, out)
        self.assertEqual(self.file(), "-- head\n-- BEGIN PIONEERS (tools/pioneer-list.py)\nW.PIONEER_LEFT = 996\nW.PIONEER_LIST = {\n"
                         "\t[\"EU-PvE\"] = \"1=jean-luc marsh,2=\u00c9mile o'dray,3=\u0418\u0432\u0430\u043d \u041f\u0435\u0442\u0440\u043e\u0432,\",\n"
                         "\t[\"US-RP\"] = \"12=rowan vale,\",\n}\n-- END PIONEERS\n")
        self.assertIn("4 Pioneer Drivers, 996 of 1000 places left", out)
        self.assertEqual(out.count("look at the name"), 4)
        code, out = self.run_it(answer((1, "Jean-Luc Marsh", "EU-PvE"), (4, "Mira Stone", "EU-PvE")))
        self.assertIn("new, look at the name: EU-PvE mira stone", out)
        self.assertEqual((out.count("look at the name"), out.count("no longer there")), (1, 3))

    def test_a_name_two_servers_share_stands_once_with_the_lower_number_and_uses_two_places(self):
        self.assertEqual(self.run_it(answer((9, "Rowan Vale", "EU-PvE"), (4, "ROWAN Vale", "EU-PvE"), (5, "Rowan Vale", "EU-RP")))[0], 0)
        self.assertIn('["EU-PvE"] = "4=rowan vale,"', self.file())
        self.assertIn('["EU-RP"] = "5=rowan vale,"', self.file())
        self.assertIn("W.PIONEER_LEFT = 997", self.file())

    def test_anything_odd_keeps_the_whole_old_list(self):
        self.run_it(answer((1, "Mira Stone", "EU-PvE")))
        before = self.file()
        good = (2, "Rowan Vale", "EU-PvE")
        bad_names = ["Rowan", "", None, 5, "Rowan Vale\n", 'Rowan Va"le', "Rowan Va\\le", "Rowan Vale,", "Rowan=a Vale", "Rowan ]]Vale", "Rowan Vale-Jones", "R0wan Vale", "Rowan  Vale",
                     "R\u043ewan Vale", "Rowan \u041f\u0435\u0442\u0440\u043e\u0432", "Rowan\u200bx Vale", "E\u0301mile Dray", "\u674e\u767d \u738b\u7ef4", "a" * 25 + " Vale", "Rowan |cffff0000Vale", "--Rowan Vale", "Rowan Val\u00aa", "Rowan \uff36ale", "Rowan Val\u00d7"]
        cases = [answer(good, (3, n, "EU-PvE")) for n in bad_names]
        cases += [answer(good, (n, "Tom Reed", "EU-PvE")) for n in (0, 1001, -1, 2, "3", 3.0, True, None)]
        cases += [answer(good, (3, "Tom Reed", r)) for r in ("EU", "eu-pve", '"] = 1', None, ["EU-PvE"])]
        cases += [answer(good, v=2), answer(good, pioneers={}), answer(good, pioneers=[1]), "[]", "null", "", "<html>", "{", "[" * 100000, b"\xff\xfe", answer(), " " * (pl.MAX_BYTES + 1),
                  json.dumps({"v": 1, "pioneers": [{"no": i % 1000 + 1, "name": "Rowan Vale", "realm": "EU-PvE"} for i in range(1001)]})]
        for i, text in enumerate(cases):
            code, out = self.run_it(text)
            self.assertEqual((code, self.file()), (3, before), "%d %r" % (i, text[:120]))
            self.assertIn("KEPT THE LIST OF THE LAST RELEASE", out)
            self.assertEqual(len(out.splitlines()), 1)

    def test_no_answer_keeps_the_list_and_says_so(self):
        before = self.file()
        for more in (("--url", "http://127.0.0.1:9/v1/pioneers.json"), ("--from", os.path.join(self.root, "none.json"))):
            code, out = self.run_it("", *more)
            self.assertEqual((code, self.file()), (3, before))
            self.assertIn("KEPT THE LIST OF THE LAST RELEASE: the service did not answer", out)

    def test_an_empty_list_is_fine_while_nobody_was_ever_on_it(self):
        self.assertEqual(self.run_it(answer())[0], 0)

    def test_the_real_file_has_the_two_marks_and_a_full_list_stays_small(self):
        with open(os.path.join(os.path.dirname(HERE), pl.FILE), encoding="utf-8") as f:
            self.assertTrue(pl.BLOCK.search(f.read()))
        letters = "abcdefghij"
        rows = [(i + 1, "Rowan%s Vale%s" % ("".join(letters[int(c)] for c in "%03d" % i), "stone"), "EU-PvE") for i in range(1000)]
        self.assertEqual(self.run_it(answer(*rows))[0], 0)
        self.assertIn("W.PIONEER_LEFT = 0\n", self.file())
        self.assertLess(len(self.file()), 40000)


if __name__ == "__main__":
    unittest.main()
