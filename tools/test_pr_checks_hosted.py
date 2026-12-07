#!/usr/bin/env python3
"""Tests for tools/pr-checks.sh --hosted (with a fake gh script).  python tools/test_pr_checks_hosted.py"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
PR_CHECKS = os.path.join(HERE, "pr-checks.sh")


def find_bash():
    pf = os.environ.get("ProgramFiles", "")
    cands = [os.path.join(pf, "Git", "bin", "bash.exe")] if pf else []
    cands.append(shutil.which("bash"))
    for cand in cands:
        if cand and os.path.isfile(cand):
            return cand
    raise RuntimeError("Git Bash not found")


BASH = find_bash()


def run_git(cwd, *args):
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)} failed: {r.stderr}")
    return r.stdout.strip()


class HostedGateTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = self.tmp.name
        self.bare = os.path.join(self.root, "origin.git")
        self.repo = os.path.join(self.root, "repo")
        os.makedirs(self.bare)
        run_git(self.bare, "init", "--bare")
        run_git(self.root, "clone", self.bare, self.repo)
        run_git(self.repo, "config", "user.name", "Test")
        run_git(self.repo, "config", "user.email", "test@example.com")

        tools = os.path.join(self.repo, "tools")
        tests = os.path.join(self.repo, "tests")
        os.makedirs(tools, exist_ok=True)
        os.makedirs(tests, exist_ok=True)
        shutil.copy2(PR_CHECKS, os.path.join(tools, "pr-checks.sh"))
        with open(os.path.join(tools, "check.lua"), "w", encoding="utf-8") as f:
            f.write('print("check: ok")\n')
        with open(os.path.join(tools, "quick-check.sh"), "w", encoding="utf-8", newline="\n") as f:
            f.write('#!/bin/bash\necho "quick-check: ok"\nexit 0\n')
        with open(os.path.join(tools, "pr-scope.lua"), "w", encoding="utf-8") as f:
            f.write('print("mode=small")\nprint("reason=docs")\nprint("layout=skip")\n')
        with open(os.path.join(tests, "run.lua"), "w", encoding="utf-8") as f:
            f.write("local NOT_AUTO = {}\n")
        with open(os.path.join(self.repo, "scrub-check.py"), "w", encoding="utf-8") as f:
            f.write('import sys\nprint("0 hits")\n')
        with open(os.path.join(self.repo, "scrub-patterns.public.txt"), "w", encoding="utf-8") as f:
            f.write("# empty\n")

        run_git(self.repo, "checkout", "-b", "main")
        run_git(self.repo, "add", "-A")
        run_git(self.repo, "commit", "-m", "base")
        run_git(self.repo, "push", "-u", "origin", "main")

        run_git(self.repo, "checkout", "-b", "agy/hosted-test")
        with open(os.path.join(self.repo, "README.md"), "w", encoding="utf-8") as f:
            f.write("hello\n")
        run_git(self.repo, "add", "README.md")
        run_git(self.repo, "commit", "-m", "change")
        run_git(self.repo, "push", "-u", "origin", "agy/hosted-test")
        self.sha = run_git(self.repo, "rev-parse", "HEAD")

        # Fake lua5.1 via python script? No, use real lua5.1 if set, else a tiny python shim
        self.lua = os.environ.get("WUBER_LUA") or shutil.which("lua5.1")
        if not self.lua:
            shim = os.path.join(self.root, "lua-shim.sh")
            with open(shim, "w", encoding="utf-8", newline="\n") as f:
                f.write('#!/bin/bash\npython -c \'import sys; p=sys.argv[1]; print("mode=small\\nreason=docs\\nlayout=skip" if "pr-scope" in p else "ok")\' "$1"\n')
            os.chmod(shim, 0o755)
            self.lua = shim

    def tearDown(self):
        self.tmp.cleanup()

    def write_fake_gh(self, body):
        gh = os.path.join(self.root, "fake-gh.sh")
        with open(gh, "w", encoding="utf-8", newline="\n") as f:
            f.write("#!/bin/bash\n" + body + "\n")
        os.chmod(gh, 0o755)
        return gh.replace("\\", "/")

    def run_pr_checks(self, gh_path, extra_env=None):
        env = os.environ.copy()
        env["WUBER_GH"] = gh_path
        env["WUBER_LUA"] = self.lua.replace("\\", "/")
        env["PYTHON"] = sys.executable.replace("\\", "/")
        env["WUBER_HOSTED_START_TIMEOUT"] = "2"
        env["WUBER_HOSTED_POLL"] = "1"
        env["WUBER_HOSTED_WATCH_TIMEOUT"] = "30"
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [BASH, "tools/pr-checks.sh", ".", "--hosted"],
            cwd=self.repo,
            env=env,
            capture_output=True,
            text=True,
        )

    def test_hosted_pass(self):
        state_file = os.path.join(self.root, "dispatched_pass").replace("\\", "/")
        gh = self.write_fake_gh(f'''
case "$1 $2" in
  "workflow run") touch "{state_file}"; exit 0 ;;
  "run list")
    if [ -f "{state_file}" ]; then
      echo '[{{"databaseId": 98765, "headSha": "{self.sha}", "status": "completed"}}]'
    else
      echo '[]'
    fi ;;
  "run watch") exit 0 ;;
  *) exit 0 ;;
esac
''')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("pr-checks: PASS (hosted gate, run 98765)", r.stdout)
        self.assertIn("mode=hosted", r.stdout)

    def test_hosted_ci_failure_does_not_fallback(self):
        state_file = os.path.join(self.root, "dispatched_fail").replace("\\", "/")
        gh = self.write_fake_gh(f'''
case "$1 $2" in
  "workflow run") touch "{state_file}"; exit 0 ;;
  "run list")
    if [ -f "{state_file}" ]; then
      echo '[{{"databaseId": 55555, "headSha": "{self.sha}", "status": "completed"}}]'
    else
      echo '[]'
    fi ;;
  "run watch") exit 1 ;;
  "run view") echo "failure" ;;
  *) exit 0 ;;
esac
''')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("pr-checks: FAIL (hosted gate, run 55555, conclusion=failure)", r.stdout)
        self.assertNotIn("falling back to local gate", r.stdout)

    def test_hosted_trigger_error_falls_back(self):
        gh = self.write_fake_gh('''
case "$1 $2" in
  "workflow run") echo "api error" >&2; exit 1 ;;
  *) exit 0 ;;
esac
''')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("hosted gate unavailable (gh workflow run failed); falling back to local gate", r.stdout)
        self.assertIn("pr-checks: PASS (small change: scrub only)", r.stdout)

    def test_hosted_start_timeout_falls_back(self):
        gh = self.write_fake_gh('''
case "$1 $2" in
  "workflow run") exit 0 ;;
  "run list") echo '[]' ;;
  *) exit 0 ;;
esac
''')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("hosted gate unavailable (run did not start within 2s); falling back to local gate", r.stdout)
        self.assertIn("pr-checks: PASS (small change: scrub only)", r.stdout)

    def test_hosted_ignores_preexisting_run_for_same_sha(self):
        state_file = os.path.join(self.root, "dispatched").replace("\\", "/")
        gh = self.write_fake_gh(f'''
case "$1 $2" in
  "workflow run") touch "{state_file}"; exit 0 ;;
  "run list")
    if [ -f "{state_file}" ]; then
      echo '[{{"databaseId": 22222, "headSha": "{self.sha}", "status": "in_progress"}}, {{"databaseId": 11111, "headSha": "{self.sha}", "status": "completed"}}]'
    else
      echo '[{{"databaseId": 11111, "headSha": "{self.sha}", "status": "completed"}}]'
    fi ;;
  "run watch")
    if [ "$3" != "22222" ]; then echo "watched wrong run $3" >&2; exit 1; fi
    exit 0 ;;
  *) exit 0 ;;
esac
''')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("pr-checks: PASS (hosted gate, run 22222)", r.stdout)

    def test_hosted_rejects_dirty_working_tree(self):
        with open(os.path.join(self.repo, "README.md"), "a", encoding="utf-8") as f:
            f.write("dirty\n")
        gh = self.write_fake_gh('exit 0')
        r = self.run_pr_checks(gh)
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.assertIn("clean working tree", r.stdout)


if __name__ == "__main__":
    unittest.main()
