"""Tests for tools/release-text-check.py.  python tools/test_release_text_check.py"""
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib.util  # noqa: E402

_spec = importlib.util.spec_from_file_location("release_text_check", os.path.join(HERE, "release-text-check.py"))
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
RULES, ALLOW = R.load_rules(R.DEFAULT_RULES)


AT = "@"  # (the tests build addresses with it, so the repo's own scrub check finds no address written out here)


def kinds(text, as_="files"):
    return sorted({h[2] for h in R.scan("t", text, as_, RULES, ALLOW)})


def tmp(text):
    f = tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8")
    f.write(text)
    f.close()
    return f.name


def run(*args, stdin=None):
    return subprocess.run([sys.executable, os.path.join(HERE, "release-text-check.py"), *args], capture_output=True,
                          text=True, input=stdin)


class Prose(unittest.TestCase):
    def test_plain_notes_pass(self):
        self.assertEqual(kinds("Fixed the bird card cutting its title. Riders now see the map first."), [])

    def test_size_claims(self):
        for t in ("This is the biggest update yet.", "A massive update for riders", "our biggest ever release", "A huge release."):
            self.assertEqual(kinds(t), ["prose-size"], t)

    def test_hype_and_comparisons(self):
        self.assertEqual(kinds("A game-changing way to ride"), ["prose-hype"])
        self.assertEqual(kinds("Wuber is better than other addons"), ["prose-compare"])
        self.assertEqual(kinds("the only summon addon that pays"), ["prose-compare"])

    def test_price_wording(self):
        self.assertEqual(kinds("Wuber is free of charge"), ["price"])
        self.assertEqual(kinds("Wuber stays completely free"), ["price"])
        self.assertEqual(kinds("A free seat on the zeppelin"), [])

    def test_names_only_in_release_text_and_pull_requests(self):
        self.assertEqual(kinds("works like Questie"), ["names"])
        self.assertEqual(kinds("works like Questie", "pr"), ["names"])
        self.assertEqual(kinds("works like Questie", "message"), [])
        self.assertEqual(kinds("uses the free OpenMap addon"), [])


class Private(unittest.TestCase):
    def test_private_things_everywhere(self):
        drive = "F" + ":" + "\\x"  # (two parts so the repo's own scrub does not read a path here)
        for as_ in ("files", "message", "pr", "branch"):
            self.assertEqual(kinds("see " + drive, as_), ["private"], as_)
            self.assertEqual(kinds("job 4168 did it", as_), ["private"], as_)
            self.assertEqual(kinds("mail a.b" + AT + "example.org", as_), ["private"], as_)

    def test_a_window_size_with_a_scale_is_not_an_address(self):
        for t in ("size=1920x1080" + AT + "2.2", "1920x1080" + AT + "2", "3840x2160" + AT + "1.5"):
            for as_ in ("files", "message", "pr", "branch"):
                self.assertEqual(kinds(t, as_), [], t)

    def test_real_addresses_still_hit(self):
        for t in ("a" + AT + "b.com", "first.last" + AT + "sub.example.co.uk", "someone" + AT + "example.com",
                  "12345+anita" + AT + "users.noreply.github.com"):
            self.assertTrue(any(k == "private" and rx.search(t) for k, rx, _ in RULES if "e-mail" in _), t)
        for t in ("a" + AT + "b.com", "first.last" + AT + "sub.example.co.uk", "someone" + AT + "example.com"):
            self.assertEqual(kinds(t, "message"), ["private"], t)

    def test_the_no_reply_address_and_attribution_lines_are_fine(self):
        self.assertEqual(kinds("Anita Lift <12345+anita" + AT + "users.noreply.github.com>", "message"), [])
        self.assertEqual(kinds("Co-Authored-By: Claude <noreply" + AT + "example.net>", "message"), [])

    def test_a_hit_never_prints_the_text(self):
        r = run("--files", tmp("the biggest update with job 4168\n"))
        self.assertEqual(r.returncode, 1)
        self.assertNotIn("4168", r.stdout)
        self.assertNotIn("biggest", r.stdout)
        self.assertIn("prose-size", r.stdout)


class Branches(unittest.TestCase):
    def test_branch_names(self):
        for ok in ("claude/zip-smoke", "claude/61", "author/theme", "google/probes", "agy/bookkeeping-gates", "release/2.5.3", "release/10.0.12"):
            self.assertEqual(run("--branch", ok).returncode, 0, ok)
        for bad in ("main-fix", "claude/Job4168", "claude/job-4168", "claude/F:x", "feature/x", "claude/UPPER", "release/next", "release/2.5", "release/v2.5.3"):
            self.assertEqual(run("--branch", bad).returncode, 1, bad)


class Messages(unittest.TestCase):
    def test_commit_message_file_drops_comment_lines(self):
        ok = tmp("#61 Add a thing\n\n# job 4168 in a comment line is dropped by git too\nCo-Authored-By: Claude <noreply" + AT + "example.net>\n")
        self.assertEqual(run("--message", ok).returncode, 0)
        bad = tmp("#61 Add a thing, our biggest update\n\nbody\n".replace("#61 ", "Issue 61: "))
        self.assertEqual(run("--message", bad).returncode, 1)

    def test_private_list_hits_do_not_print_the_text(self):
        lst = tmp("name-x\t\\bZorkWord\\b\n")
        r = run("--message", tmp("by ZorkWord\n"), "--patterns", lst)
        self.assertEqual(r.returncode, 1)
        self.assertNotIn("ZorkWord", r.stdout)
        self.assertIn("name-x", r.stdout)

    def test_pull_request_text(self):
        self.assertEqual(run("--pr-text", tmp("What changed: the bird card.\n")).returncode, 0)
        self.assertEqual(run("--pr-text", tmp("A massive update\n")).returncode, 1)


class Hooks(unittest.TestCase):
    def test_pre_push_judges_branch_and_new_commits_and_skips_deletes(self):
        d = tempfile.mkdtemp()
        env = dict(os.environ, GIT_AUTHOR_NAME="A", GIT_AUTHOR_EMAIL="a" + AT + "users.noreply.github.com",
                   GIT_COMMITTER_NAME="A", GIT_COMMITTER_EMAIL="a" + AT + "users.noreply.github.com")

        def g(*a):
            return subprocess.run(["git", "-C", d, *a], capture_output=True, text=True, env=env, check=True).stdout.strip()
        g("init", "-q")
        g("commit", "-q", "--allow-empty", "-m", "first")
        base = g("rev-parse", "HEAD")
        g("commit", "-q", "--allow-empty", "-m", "this is our biggest update")
        head = g("rev-parse", "HEAD")
        script = os.path.join(HERE, "release-text-check.py")
        # run from inside the temp repo so git log sees it: the tool runs git in its own ROOT, so point ROOT there
        code = ("import importlib.util,sys;s=importlib.util.spec_from_file_location('r',%r);m=importlib.util.module_from_spec(s);"
                "s.loader.exec_module(m);m.ROOT=%r;sys.exit(m.main(['--pre-push']))") % (script, d)
        line = "refs/heads/claude/x %s refs/heads/claude/x %s\n" % (head, base)
        r = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, input=line)
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("prose-size", r.stdout)
        r = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True,
                           input="refs/heads/claude/x %s refs/heads/claude/x %s\n" % (base, base))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        bad_branch = "refs/heads/Job-4168 %s refs/heads/Job-4168 %s\n" % (base, base)
        r = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, input=bad_branch)
        self.assertEqual(r.returncode, 1)
        delete = "(delete) %s refs/heads/Job-4168 %s\n" % ("0" * 40, base)
        r = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, input=delete)
        self.assertEqual(r.returncode, 0, r.stdout)


class Tracked(unittest.TestCase):
    def test_this_repos_release_text_is_clean(self):
        r = run("--release")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_the_rules_file_loads_and_every_rule_has_a_message(self):
        self.assertGreater(len(RULES), 10)
        for kind, rx, msg in RULES:
            self.assertIn(kind, ("prose-size", "prose-hype", "prose-compare", "price", "names", "private"))
            self.assertTrue(msg)


if __name__ == "__main__":
    unittest.main()
