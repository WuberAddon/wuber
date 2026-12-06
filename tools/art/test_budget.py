"""Tests for tools/art/budget.py.  python -m unittest tools.art.test_budget  (skipped without git)"""
import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import budget as B  # noqa: E402


@unittest.skipUnless(shutil.which("git"), "git is not on PATH")
class Budget(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        r = cls.repo = cls.tmp.name
        git = ["git", "-C", r, "-c", "user.name=t", "-c", "user.email=test"]
        subprocess.run(["git", "init", "-q", r], check=True)
        os.makedirs(os.path.join(r, "Wuber", "Media"))
        with open(os.path.join(r, "Wuber", "Media", "noise.bin"), "wb") as f:
            f.write(os.urandom(200000))  # does not compress: the zip is a little over 200,000 bytes
        with open(os.path.join(r, "outside.bin"), "wb") as f:
            f.write(os.urandom(500000))  # not in Wuber/, so not counted
        subprocess.run(git + ["add", "-A"], check=True)
        subprocess.run(git + ["commit", "-q", "-m", "one"], check=True)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def run_tool(self, *argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            rc = B.main(["--repo", self.repo] + list(argv))
        return rc, out.getvalue()

    def test_size_counts_only_wuber(self):
        size = B.zip_size(self.repo)
        self.assertGreater(size, 200000)
        self.assertLess(size, 260000)

    def test_within_budget(self):
        rc, out = self.run_tool("--limit-mb", "1")
        self.assertEqual(rc, 0, out)
        self.assertIn("PASS", out)

    def test_over_budget_fails(self):
        rc, out = self.run_tool("--limit-mb", "0.1")
        self.assertEqual(rc, 1, out)
        self.assertIn("FAIL, over by", out)

    def test_bad_ref(self):
        rc, out = self.run_tool("--ref", "no-such-ref")
        self.assertEqual(rc, 2)
        self.assertIn("git archive failed", out)


if __name__ == "__main__":
    unittest.main()
