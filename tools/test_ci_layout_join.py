#!/usr/bin/env python3
"""tools/ci-layout-join.py: the halves of a layout walk that two runners shared are the whole walk, or all-checks is red."""
import contextlib
import importlib.util
import io
import os
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ci_layout_join", os.path.join(HERE, "ci-layout-join.py"))
J = importlib.util.module_from_spec(spec)
spec.loader.exec_module(J)

ONE = "SHARE\tw\t1\t4\t5\t0\there\nSHARE\tw\t2\t4\t5\t2\t-\nTRIED\tw\ta\nTRIED\tw\tb\n"
TWO = "SHARE\tw\t3\t4\t5\t2\t-\nSHARE\tw\t4\t4\t5\t1\t-\nTRIED\tw\tc\nTRIED\tw\td\nTRIED\tw\te\n"


class Join(unittest.TestCase):
    def bad(self, want, *texts, must=None):
        found = J.problems(texts, must)[0]
        self.assertTrue(any(want in b for b in found), found)

    def test_two_halves(self):
        self.assertEqual(J.problems([ONE, TWO], 1), ([], 1, 5))

    def test_anything_less_is_red(self):
        self.bad("shares 1, 2 answered, of 4", ONE)
        self.bad("shares 3, 4 answered, of 4", TWO)
        self.bad("shares 1 (2 times), 2 (2 times), 3, 4 answered", ONE, TWO, ONE)
        self.bad("4 of its 5 shots were taken", ONE, TWO.replace("TRIED\tw\te\n", ""))
        self.bad("a twice", ONE, TWO.replace("\te\n", "\ta\n"))
        self.bad("5 of its 5 shots", ONE, TWO.replace("\t2\t-", "\t1\t-"))
        self.bad("not dealt from one list", ONE, TWO.replace("\t5\t", "\t6\t"))
        self.bad("0 shares took the tour", ONE.replace("here", "-"), TWO)
        self.bad("2 shares took the tour", ONE, TWO.replace("\t1\t-", "\t1\there"))
        self.bad("nobody understands", ONE, TWO, "half a li")
        self.bad("1 walks are here, checks-heavy.yml halves 2", ONE, TWO, must=2)
        self.bad("0 walks are here", must=6)

    def test_the_folder(self):
        def run(files, *extra):
            with tempfile.TemporaryDirectory() as d:
                for name, text in files.items():
                    with open(os.path.join(d, name), "w", newline="\n") as fh:
                        fh.write(text)
                out = io.StringIO()
                with contextlib.redirect_stdout(out):
                    return J.main([d, *extra]), out.getvalue()
        walks = J.halved()
        self.assertGreater(len(walks), 1)
        files = {}
        for w in walks:
            files["failed-shares-%s-1.txt" % w] = ONE.replace("\tw\t", "\t%s\t" % w)
            files["failed-shares-%s-2.txt" % w] = TWO.replace("\tw\t", "\t%s\t" % w)
        code, said = run(files, "--must")
        self.assertEqual(code, 0, said)
        self.assertIn("%d, whole (%d declared shots" % (len(walks), 5 * len(walks)), said)
        self.assertEqual(run({"failed-1-of-2.txt": "x\n"})[0], 0)  # a pull request whose layout jobs had nothing to do
        self.assertEqual(run({"failed-1-of-2.txt": "x\n"}, "--must")[0], 1)
        for gone in list(files)[:2]:
            self.assertEqual(run({k: v for k, v in files.items() if k != gone})[0], 1)
        self.assertEqual(run({k: v for k, v in files.items() if walks[0] not in k})[0], 1)  # both halves of one walk


if __name__ == "__main__":
    unittest.main(verbosity=1)
