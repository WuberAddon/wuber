#!/usr/bin/env python3
"""tools/safety-list-check.py: what counts as taking a safety test away."""
import importlib.util
import os
import re
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "safety-list-check.py")
spec = importlib.util.spec_from_file_location("safety_list_check", SCRIPT)
S = importlib.util.module_from_spec(spec)
spec.loader.exec_module(S)
OLD = "# words\nattacks/* 156\nrec/a_test 6 # why\nrec/b_test 2\n"


class List(unittest.TestCase):
    def code(self, new, labels="", old=OLD):
        return S.judge(old, new, labels)[0]

    def test_the_same_and_more_are_fine(self):
        for new in (OLD, OLD + "leave/* 4\n", OLD.replace("156", "157"), "rec/* 8\nattacks/* 156\n"):
            self.assertEqual(self.code(new), 0, new)
        self.assertEqual(S.judge(None, OLD, "")[0], 0)

    def test_less_is_not(self):
        for new in (OLD.replace("rec/a_test 6 # why\n", ""), OLD.replace("attacks/* 156", "attacks/* 1"), OLD.replace("attacks/* 156\n", ""),
                    OLD.replace("rec/a_test", "# rec/a_test"), "attacks/* 156\nrec/* 7\n", "", None):
            self.assertEqual(self.code(new), 1, new)
        # a folder that was on the base's list already does not take a file's place
        self.assertEqual(self.code("rec/* 9\n", old="rec/* 9\nrec/a_test 6\n"), 1)

    def test_only_the_label_lets_it_through_and_says_what_went(self):
        code, said = S.judge(OLD, "attacks/* 156\n", "no-gate, fewer-safety-tests")
        self.assertEqual(code, 0)
        self.assertIn("rec/a_test", said)
        self.assertEqual(self.code("attacks/* 156\n", "no-gate"), 1)

    def test_a_line_nobody_understands_is_no_pass(self):
        for text in ("attacks/*\n", "attacks/* many\n", OLD + "rec/a_test 1\n"):
            self.assertRaises(ValueError, S.read, text)

    def test_the_real_list_can_be_read(self):
        with open(os.path.join(HERE, "..", "tests", "safety-tests.txt"), encoding="utf-8") as fh:
            got = S.read(fh.read())
        self.assertGreater(len(got), 100)
        self.assertGreaterEqual(got["attacks/*"], 156)

    def test_against_a_real_base(self):
        with tempfile.TemporaryDirectory() as d:
            def git(*a):
                subprocess.run(["git", "-C", d, "-c", "user.name=x", "-c", "user.email=x@x.invalid", "-c", "commit.gpgsign=false"] + list(a),
                               check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

            def said(base):
                env = dict(os.environ, PR_LABELS="")
                return subprocess.run([sys.executable, SCRIPT, "--base", base], cwd=d, env=env, stdout=subprocess.PIPE).returncode
            git("init", "-q")
            git("commit", "-q", "--allow-empty", "-m", "none")
            os.mkdir(os.path.join(d, "tests"))
            path = os.path.join(d, "tests", "safety-tests.txt")
            with open(path, "w") as fh:
                fh.write(OLD)
            self.assertEqual(said("HEAD"), 0)
            git("add", "-A")
            git("commit", "-q", "-m", "list")
            with open(path, "w") as fh:
                fh.write(OLD.replace("156", "1"))
            self.assertEqual((said("HEAD"), said("HEAD~1"), said("nowhere")), (1, 0, 2))
            os.remove(path)
            self.assertEqual(said("HEAD"), 1)

    def test_the_hosted_checks_ask_the_bases_copy(self):
        with open(os.path.join(HERE, "..", ".github", "workflows", "ci.yml"), encoding="utf-8") as fh:
            ci = fh.read()
        step = re.search(r"      - name: No safety test may go[^\n]*\n(?:        [^\n]*\n)+", ci).group(0)
        self.assertIn("git show HEAD^1:tools/safety-list-check.py >", step)
        self.assertIn("--base HEAD^1", step)
        self.assertNotIn("continue-on-error", step)
        self.assertIn("python3 tools/test_safety_list_check.py", ci)


if __name__ == "__main__":
    unittest.main(verbosity=1)
