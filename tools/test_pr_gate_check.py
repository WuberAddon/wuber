"""Tests for tools/pr-gate-check.py.  python tools/test_pr_gate_check.py"""
import importlib.util
import os
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("pr_gate_check", os.path.join(HERE, "pr-gate-check.py"))
G = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(G)

FAST = "pr-checks: PASS (fast gate)"
FULL = "pr-checks: PASS (full gate)"
TESTS_ONLY = ["tests/ui/new_test.lua"]
ADDON = ["Wuber/UI/Driver/Draw.lua", "tests/ui/new_test.lua"]


def ok(body, files, labels=(), actor="someone"):
    return G.check(body, list(labels), actor, files)[0]


class Line(unittest.TestCase):
    def test_no_line_fails(self):
        self.assertFalse(ok("What changed: a thing.", TESTS_ONLY))

    def test_empty_or_missing_body_fails(self):
        self.assertFalse(ok("", TESTS_ONLY))
        self.assertFalse(ok(None, TESTS_ONLY))

    def test_fast_line_passes_for_tests_only(self):
        self.assertTrue(ok("Text\n" + FAST + "\nmore", TESTS_ONLY))

    def test_full_line_passes_for_addon_change(self):
        self.assertTrue(ok(FULL, ADDON))

    def test_windows_line_endings(self):
        self.assertTrue(ok("Text\r\n" + FULL + "\r\nmore", ADDON))

    def test_fail_line_is_not_a_pass(self):
        self.assertFalse(ok("pr-checks: FAIL (full gate)", ADDON))

    def test_line_must_stand_alone(self):
        self.assertFalse(ok("I did not get " + FULL + " yet", ADDON))

    def test_list_item_line_passes(self):
        for mark in ("- ", "* ", "+ ", "  - ", "-\t"):
            self.assertTrue(ok("Proof\n" + mark + FULL + "\nmore", ADDON), repr(mark))

    def test_backticked_line_passes(self):
        self.assertTrue(ok("Proof\n`" + FULL + "`\nmore", ADDON))
        self.assertTrue(ok("- `" + FAST + "`", TESTS_ONLY))

    def test_list_item_as_two_pull_requests_wrote_it(self):
        body = ("## Proof\n- No new keys.\n- " + FULL + "\n\n"
                "  `pr-checks: mode=full check=ok suite=quick transcript=- layout=0 scrub=0/0 => PASS`\n"
                "- Scrub check, both lists: 0 hits.\n")
        good, why = G.check(body, [], "someone", ADDON)
        self.assertTrue(good, why)
        self.assertIn("full", why)

    def test_list_item_keeps_the_scope_rule(self):
        self.assertFalse(ok("- " + FAST, ADDON))

    def test_list_item_fail_line_is_not_a_pass(self):
        self.assertFalse(ok("- pr-checks: FAIL (full gate)", ADDON))

    def test_sentence_in_a_list_item_still_fails(self):
        self.assertFalse(ok("- not yet: " + FULL, ADDON))
        self.assertFalse(ok("- " + FULL + " (hoped for)", ADDON))

    def test_summary_line_alone_is_not_the_gate_line(self):
        self.assertFalse(ok("pr-checks: mode=full check=ok suite=quick transcript=- layout=0 scrub=0/0 => PASS", ADDON))

    def test_words_inside_a_sentence_say_so(self):
        good, why = G.check("I did not get " + FULL + " yet", [], "someone", ADDON)
        self.assertFalse(good)
        self.assertIn("line of their own", why)
        self.assertNotIn("has no line", why)

    def test_no_words_at_all_keeps_the_old_message(self):
        good, why = G.check("What changed: a thing.", [], "someone", ADDON)
        self.assertFalse(good)
        self.assertIn("has no line", why)


class Scope(unittest.TestCase):
    def test_fast_line_with_addon_change_fails(self):
        good, why = G.check(FAST, [], "someone", ADDON)
        self.assertFalse(good)
        self.assertIn("Wuber/", why)

    def test_fast_line_with_addon_change_fails_even_beside_a_full_line_missing(self):
        self.assertFalse(ok(FAST, ["Wuber/Core/Base.lua"]))

    def test_full_line_beside_fast_line_passes_addon_change(self):
        self.assertTrue(ok(FAST + "\n" + FULL, ADDON))

    def test_docs_only_with_fast_line_passes(self):
        self.assertTrue(ok(FAST, ["docs/notes.md", "AGENTS.md"]))


class Skips(unittest.TestCase):
    def test_dependabot_skipped(self):
        self.assertTrue(ok("", ADDON, actor="dependabot[bot]"))

    def test_no_gate_label_skipped(self):
        self.assertTrue(ok("", ["docs/a.md"], labels=["docs", "no-gate"]))

    def test_other_label_not_skipped(self):
        self.assertFalse(ok("", ["docs/a.md"], labels=["docs"]))


class Cli(unittest.TestCase):
    def run_cli(self, body, files, labels="", actor="someone"):
        env = dict(os.environ, PR_BODY=body, PR_LABELS=labels, PR_ACTOR=actor)
        return subprocess.run([sys.executable, os.path.join(HERE, "pr-gate-check.py"), "--files"] + files,
                              capture_output=True, text=True, env=env)

    def test_exit_codes(self):
        self.assertEqual(self.run_cli(FULL, ["Wuber/a.lua"]).returncode, 0)
        r = self.run_cli("nothing", ["Wuber/a.lua"])
        self.assertEqual(r.returncode, 1)
        self.assertIn("pr-checks", r.stdout)

    def test_labels_from_env(self):
        self.assertEqual(self.run_cli("", ["a.md"], labels="docs,no-gate").returncode, 0)


if __name__ == "__main__":
    unittest.main()
