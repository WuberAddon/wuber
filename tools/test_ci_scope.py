#!/usr/bin/env python3
"""tools/ci-scope.py: which pull requests run the heavy checks and the layout check."""
import importlib.util
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ci_scope", os.path.join(HERE, "ci-scope.py"))
S = importlib.util.module_from_spec(spec)
spec.loader.exec_module(S)

LOGIC = "local n = 1\nreturn n\n"


def layout(paths, before=LOGIC, after=LOGIC, lines=()):
    return S.layout_needed(paths, lambda p: (before, after), lambda p: list(lines))


class Docs(unittest.TestCase):
    def test_docs_only(self):
        for p in ("README.md", "AGENTS.md", "GEMINI.md", "docs/a.md", "docs/pic.png", "release/changes/x.md",
                  "release/notes.md", "site/index.html", "site/a.txt", ".agents/skills/x/SKILL.md", ".agents/notes.txt"):
            self.assertTrue(S.docs_only([p]), p)

    def test_full_run(self):
        for p in ("Wuber/README.md", "lab/README.md", "tests/README.md", "tools/x.md", ".github/workflows/ci.yml",
                  ".github/PULL_REQUEST_TEMPLATE.md", "Wuber/Locales/deDE.lua", "tests/fixtures/test-times.txt",
                  "docs/x.lua", ".agents/run.py", "site/app.js", "site/logo.png", "x.sh", "Wuber/Wuber.toc",
                  "scrub-patterns.public.txt", "release/page.html"):
            self.assertFalse(S.docs_only([p]), p)
            self.assertFalse(S.docs_only(["README.md", p]), p)
        self.assertFalse(S.docs_only([]))


class Layout(unittest.TestCase):
    def test_paths_that_always_need_it(self):
        for p in ("Wuber/UI/Rider/Trips.lua", "Wuber/Theme/Theme.lua", "Wuber/Locales/deDE.lua", "Wuber/Media/a.tga",
                  "Wuber/FX/Effects.lua", "Wuber/Features/TeaTime/Feature.lua", "Wuber/Features/TeaTime/Tea.lua", "Wuber/Wuber.toc", "Wuber/Bindings.xml", "Wuber/Core/Words.lua",
                  "lab/WuberLab/AutoLayout.lua", "lab/WuberLab/Photo.lua", "tests/layout/run.lua", "tests/lib/fakes8.lua",
                  "tests/harness.lua", "tests/fixtures/probe/game-a.lua", "tests/locale/fit_known.lua",
                  "tools/layout-check.lua", "tools/preview/fontmetrics.lua", "tools/ci-scope.py",
                  ".github/workflows/checks-heavy.yml", ".github/actions/merge-check/action.yml"):
            self.assertTrue(layout([p]), p)

    def test_paths_that_do_not(self):
        for p in ("tools/ci-shard.sh", "tools/release.sh", "tests/net/a_test.lua", "tests/fixtures/test-times.txt",
                  ".github/workflows/ci.yml", "README.md", "Wuber/Net/Rings.lua"):
            self.assertFalse(layout([p]), p)

    def test_a_features_own_test_does_not(self):
        p = "Wuber/Features/TeaTime/tests/tea_test.lua"
        self.assertFalse(layout([p], before=None, after='f:SetPoint("TOP")', lines=['say("clickers offline")']))
        self.assertTrue(layout([p, "Wuber/Features/TeaTime/Tea.lua"]))

    def test_addon_logic_files(self):
        p = ["Wuber/Drive/Rank.lua"]
        self.assertFalse(layout(p, lines=["local x = 2", "-- two words here: \"not text\""]))
        self.assertTrue(layout(p, lines=['say("clickers offline")']))
        self.assertTrue(layout(p, after='f:SetPoint("TOP")'))
        self.assertTrue(layout(p, before='t = W.L["Ride"]'))
        self.assertTrue(layout(p, before=None))
        self.assertTrue(layout(p, after=None))


class Release(unittest.TestCase):
    def test_a_release_head_runs_everything(self):
        # no git call is made: the head alone decides, so a docs-only release change still runs every check
        for event in ("pull_request", "push"):
            self.assertEqual(S.decide(event, "release/2.7.0")[:2], (True, True))


class Git(unittest.TestCase):
    """The diff is the merge commit against its first parent."""

    def run_in(self, files):
        old = os.getcwd()
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
            os.chdir(d)
            try:
                def git(*a):
                    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=none",
                                    "-c", "commit.gpgsign=false", *a], check=True, capture_output=True)

                git("init", "-q", "-b", "main")
                git("commit", "-q", "--allow-empty", "-m", "base")
                git("checkout", "-q", "-b", "topic")
                for name in files:
                    os.makedirs(os.path.dirname(name) or ".", exist_ok=True)
                    with open(name, "w") as fh:
                        fh.write(LOGIC)
                git("add", "-A")
                git("commit", "-q", "-m", "change")
                single = S.decide("pull_request")[:2]
                git("checkout", "-q", "main")
                git("merge", "-q", "--no-ff", "-m", "merge", "topic")
                return single, S.decide("pull_request")[:2], S.decide("push")[:2]
            finally:
                os.chdir(old)

    def test_decide(self):
        self.assertEqual(self.run_in(["README.md"]), ((True, True), (False, False), (True, True)))
        self.assertEqual(self.run_in(["tools/x.py"])[1], (True, False))
        self.assertEqual(self.run_in(["Wuber/UI/x.lua"])[1], (True, True))


if __name__ == "__main__":
    unittest.main(verbosity=1)
