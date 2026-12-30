#!/usr/bin/env python
"""The Pioneer Drivers a release carries: takes the current list from Wuber's service and writes it into Wuber/Core/PioneerList.lua.

    python tools/pioneer-list.py                 asks https://helper.wuber.io/v1/pioneers.json (tools/release.sh does, before the version bump)
    python tools/pioneer-list.py --from FILE     reads the answer from a file instead

The answer is untrusted text. All of it is checked first (known realm types, numbers 1 to 1000 once each, names of two words in letters of
one alphabet), and only then is it written, as plain strings. No answer, or one that is not right in every part: the file stays as it is
and one line says so. Exit 0: the file holds the current list. Exit 3: the list of the last release stays (a release goes on).
"""
import argparse
import json
import os
import re
import sys
import urllib.request

URL = "https://helper.wuber.io/v1/pioneers.json"
FILE = os.path.join("Wuber", "Core", "PioneerList.lua")
PLACES = 1000
MAX_BYTES = 400000
REALMS = [side + "-" + kind for side in ("EU", "US") for kind in ("PvE", "PvP", "RP", "RPPvP", "HC")]
LATIN = "A-Za-z\u00c0-\u00d6\u00d8-\u00f6\u00f8-\u024f"
CYRILLIC = "\u0400-\u045f\u0490\u0491"
BLOCK = re.compile(r"(-- BEGIN PIONEERS [^\n]*\n)(.*?)(-- END PIONEERS)", re.S)


class Refused(Exception):
    pass


def check_name(name):
    """A character's name as the list may hold it (the same rule as checkPioneerName in the service)."""
    return isinstance(name, str) and len(name) <= 40 and any(
        re.fullmatch("[{0}](?:['-]?[{0}]){{1,23}} [{0}](?:'?[{0}]){{1,23}}".format(a), name) for a in (LATIN, CYRILLIC))


def check(raw):
    """The answer's bytes -> [(number, realm type, name)], lowest number first; raises Refused."""
    if len(raw) > MAX_BYTES:
        raise Refused("the answer is too long")
    try:
        data = json.loads(raw.decode("utf-8"))
    except (ValueError, RecursionError):
        raise Refused("the answer is no list")
    rows = data.get("pioneers") if isinstance(data, dict) and data.get("v") == 1 else None
    if not isinstance(rows, list) or len(rows) > PLACES:
        raise Refused("the answer is no list")
    out, seen = [], set()
    for i, row in enumerate(rows):
        no, name, realm = (row.get("no"), row.get("name"), row.get("realm")) if isinstance(row, dict) else (None, None, None)
        if type(no) is not int or not 1 <= no <= PLACES or no in seen:
            raise Refused("entry %d has no number of its own" % (i + 1))
        if realm not in REALMS:
            raise Refused("number %d has no known realm type" % no)
        if not check_name(name):
            raise Refused("number %d has a name that cannot be one" % no)
        seen.add(no)
        out.append((no, realm, name))
    return sorted(out)


def key(name):
    """As W.Key in Wuber/Core/Runtime.lua writes it: A to Z small, every other letter as it is."""
    return "".join(c.lower() if c.isascii() else c for c in name)


def block(rows):
    """The lines between the two marks. A name two characters of one realm type share stands there once, with the lower number."""
    lists = {}
    for no, realm, name in rows:
        lists.setdefault(realm, {}).setdefault(key(name), no)
    lines = ["W.PIONEER_LEFT = %d" % (PLACES - len(rows)), "W.PIONEER_LIST = {"]
    for realm in REALMS:
        if realm in lists:
            lines.append('\t["%s"] = "%s",' % (realm, "".join("%d=%s," % (no, k) for k, no in lists[realm].items())))
    return "\n".join(lines + ["}"]) + "\n"


def names_in(text):
    return {realm + " " + k for realm, body in re.findall(r'\["([A-Za-z-]+)"\] = "([^"\n]*)"', text) for k in re.findall(r"=([^,=]+),", body)}


def update(root, raw):
    """Writes the list into the file; returns the lines to say."""
    path = os.path.join(root, FILE)
    with open(path, encoding="utf-8", newline="") as f:
        src = f.read()
    m = BLOCK.search(src)
    if not m:
        raise Refused("%s has no list to fill" % FILE.replace(os.sep, "/"))
    rows = check(raw)
    old, new = names_in(m.group(2)), block(rows)
    if old and not rows:
        raise Refused("the answer names nobody, the last release named %d" % len(old))
    eol = "\r\n" if "\r\n" in src else "\n"
    done = src[:m.start(2)] + new.replace("\n", eol) + src[m.end(2):]
    if done != src:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(done)
    now = names_in(new)
    said = ["%d Pioneer Drivers, %d of %d places left" % (len(rows), PLACES - len(rows), PLACES)]
    said += ["new, look at the name: " + n for n in sorted(now - old)] + ["no longer there: " + n for n in sorted(old - now)]
    return said


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a):
        return None


def fetch(url):
    req = urllib.request.Request(url, headers={"Accept": "application/json", "User-Agent": "wuber-release"})
    with urllib.request.build_opener(NoRedirect).open(req, timeout=20) as res:
        return res.read(MAX_BYTES + 1)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--from", dest="source", metavar="FILE")
    ap.add_argument("--url", default=URL)
    ap.add_argument("--root", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    args = ap.parse_args(argv)
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    try:
        if args.source:
            with open(args.source, "rb") as f:
                raw = f.read(MAX_BYTES + 1)
        else:
            raw = fetch(args.url)
        said = update(args.root, raw)
    except Refused as e:
        why = str(e)
    except Exception as e:  # no network, a timeout, an error page: never a reason to stop a release
        why = "the service did not answer (%s)" % type(e).__name__
    else:
        for line in said:
            print("pioneer-list: " + line)
        return 0
    print("pioneer-list: KEPT THE LIST OF THE LAST RELEASE: " + why)
    return 3


if __name__ == "__main__":
    sys.exit(main())
