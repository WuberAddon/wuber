"""Shared bits of the CI overflow (route.py, wait.py, decide.py). Standard library only; GitHub's REST API with GH_TOKEN."""
import json
import os
import re
import subprocess
import time
import urllib.error
import urllib.request

OVERFLOW_REPO = "wuber-garage/wuber-overflow"
OVERFLOW_FILE = ".github/workflows/split.yml"
HEAVY_FILE = ".github/workflows/checks-heavy.yml"
HEAVY_USES = "WuberAddon/wuber/" + HEAVY_FILE
HEAVY_JOBS = 33  # suite x18, layout x9, layout-extra, layout-languages x5
OVERFLOW_JOBS = 20  # of those, the overflow's share (checks-heavy.yml input part=overflow): suite x11, layout x5, extra, languages x3
HERE = os.path.dirname(os.path.abspath(__file__))
MIRROR = os.path.join(HERE, "split.yml")
USES_RE = re.compile(r"(uses:\s*" + re.escape(HEAVY_USES) + r")@(\S+)")

LONG_BRANCHES = os.path.join(os.path.dirname(HERE), "long-branches.txt")


def long_branches(path=LONG_BRANCHES):
    """The branches that collect pull requests before main (tools/long-branches.txt). Never main or a release branch, whatever
    the file says; no file: none."""
    try:
        with open(path, encoding="utf-8") as fh:
            names = [l.split("#", 1)[0].strip() for l in fh]
    except OSError:
        return []
    return [n for n in names if n and n not in ("main", "master") and not n.startswith("release/")]


def title(repo, run_id, attempt, sha):
    """The overflow run's name: how Wuber's run and the dispatcher find each other."""
    return "%s run %s.%s %s" % (repo, run_id, attempt, sha)


def normalise(text):
    """The overflow workflow without the @ref of its uses: line (the one part the overflow repository may differ in)."""
    return USES_RE.sub(r"\1@REF", text.replace("\r\n", "\n"))


def heavy_ref(text):
    m = USES_RE.search(text)
    return m.group(2) if m else None


def token_for(path):
    """OVERFLOW_TOKEN (the secret OVERFLOW_DISPATCH_TOKEN: Actions on the overflow repository only) for calls about the
    overflow repository, else GH_TOKEN (this run's own read-only token)."""
    if OVERFLOW_REPO in path and os.environ.get("OVERFLOW_TOKEN"):
        return os.environ["OVERFLOW_TOKEN"]
    return os.environ.get("GH_TOKEN")


def api(path, raw=False, tries=3, method="GET", data=None):
    """https://api.github.com/<path>; returns parsed JSON (or text when raw; "" for an empty answer). None on 404."""
    url = path if path.startswith("http") else "https://api.github.com/" + path.lstrip("/")
    headers = {"Accept": "application/vnd.github.raw" if raw else "application/vnd.github+json",
               "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "wuber-ci-overflow"}
    token = token_for(path)
    if token:
        headers["Authorization"] = "Bearer " + token
    body_out = None
    if data is not None:
        body_out = json.dumps(data).encode("utf-8")
        headers["Content-Type"] = "application/json"
    for i in range(tries if method == "GET" else 1):
        try:
            req = urllib.request.Request(url, headers=headers, data=body_out, method=method)
            with urllib.request.urlopen(req, timeout=30) as r:
                body = r.read().decode("utf-8", "replace")
                if raw or not body.strip():
                    return body
                return json.loads(body)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            if i == tries - 1 or method != "GET":
                raise
        except (urllib.error.URLError, TimeoutError, OSError):
            if i == tries - 1 or method != "GET":  # a POST is tried once: its failure must reach the caller
                raise
        time.sleep(3 * (i + 1))


def local_blob(path):
    """The blob id of path in the checked-out commit (what GitHub's contents API calls "sha")."""
    return subprocess.run(["git", "rev-parse", "HEAD:" + path], capture_output=True, text=True, check=True).stdout.strip()


def remote_blob(repo, path, ref):
    meta = api("repos/%s/contents/%s?ref=%s" % (repo, path, ref))
    return meta.get("sha") if isinstance(meta, dict) else None


def find_run(name):
    """The newest split.yml run named name (started by workflow_dispatch), or None."""
    d = api("repos/%s/actions/workflows/split.yml/runs?event=workflow_dispatch&per_page=100" % OVERFLOW_REPO) or {}
    runs = [r for r in d.get("workflow_runs", []) if r.get("display_title") == name]
    runs.sort(key=lambda r: r.get("id", 0))
    return runs[-1] if runs else None


def output(env=None, **kv):
    """Step outputs (the env's GITHUB_OUTPUT file) and the same lines on stdout."""
    out = (os.environ if env is None else env).get("GITHUB_OUTPUT")
    for k, v in kv.items():
        print("%s=%s" % (k, v))
        if out:
            with open(out, "a", encoding="utf-8") as fh:
                fh.write("%s=%s\n" % (k, v))
