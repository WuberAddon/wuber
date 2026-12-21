#!/usr/bin/env python3
"""tools/discord-info-update.py: after a release, bring the Wuber Discord's info posts up to date (used by
.github/workflows/discord-info.yml, which .github/workflows/discord-release.yml calls after the release post).

    python tools/discord-info-update.py <release.json> [--dry-run] [--token-file <file>] [--guild <id>]
        release.json: the output of gh release view <tag> --json name,tagName,body,url,isPrerelease,isDraft
        --dry-run:    print the before and after text of every post it would change, and send nothing (GET requests only)
        --token-file: read the bot token from a file; otherwise from the environment variable DISCORD_BOT_TOKEN
        --guild:      only the Wuber server is allowed; any other id is refused (exit 2) before anything is read

What it changes, and nothing else:
  (a) every one of the bot's own posts in a text or announcement channel that says "The current version is Wuber x.y.z"
      (bold or not) gets the new version;
  (b) the bot's post in the roadmap channel: its "Out now" section becomes the release's summary line and the lead-ins of its
      New, Fixed and Changed points (player part only: the same parsing as tools/discord-release-message.py), unless its heading
      already names this version (a hand-worded section stays); an item under
      "Planned" is removed only when its text is exactly one of those lead-ins (ignoring bold marks, case and a final full
      stop), and never the last one.
Posts are found by channel name and by the bot's own authorship, never by message id, so a re-made post still works. Only the
changed lines of text components change: every other byte, the components, their ids and the message flags stay as they are.
A post with pictures, a version older than the one a post already shows, a draft or a pre-release is left alone. Edits never
ping anyone (allowed_mentions parse []), and the tool never creates or deletes a message. The token is never printed.
Exit 0: done (or nothing to do); 1: a Discord or input error; 2: bad usage or refused.
"""
import importlib.util
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

GUILD = "1578569449244594228"          # the Wuber Discord; the only server this tool may touch
API = "https://discord.com/api/v10"
USER_AGENT = "DiscordBot (https://github.com/WuberAddon/wuber, 1.0)"
TEXT_CHANNEL_TYPES = (0, 5)            # text and announcement channels
TEXT, MEDIA_TYPES = 10, (11, 12, 13)   # text display; thumbnail, media gallery, file
TEXT_LIMIT = 4000                      # Discord's limit for all the text of a components-v2 message
MAX_BULLETS = 8
SECTIONS = ("new", "fixed", "changed")
VER_PART = r"\d+\.\d+\.\d+(?:-[0-9A-Za-z]+(?:\.[0-9A-Za-z]+)*)?"
VERSION_RE = re.compile(r"(The current version is (?:\*\*|__)?Wuber )(%s)" % VER_PART)
HEADING_LINE = re.compile(r"^\s{0,3}#{1,6}\s")
OUT_NOW = re.compile(r"^\s{0,3}#{1,6}\s*Out now\b(?:\s*:\s*(%s))?" % VER_PART, re.I)
PLANNED = re.compile(r"^\s{0,3}#{1,6}\s*Planned\b", re.I)
ITEM = re.compile(r"^\s{0,3}[-*]\s+(.*)$")
# Never in what this tool writes: words for the maintainer rather than players (see "Everything public is for players only").
NOT_FOR_PLAYERS = re.compile(r"CurseForge|Paste\b|test game|maintainer|changelog box|\bjob\b", re.I)

HERE = os.path.dirname(os.path.abspath(__file__))


def _load_builder():
    spec = importlib.util.spec_from_file_location("discord_release_message", os.path.join(HERE, "discord-release-message.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


D = _load_builder()


class Refused(Exception):
    """Something this tool must not do (another server, a write in a dry run)."""


class ApiError(Exception):
    pass


# ---------------------------------------------------------------- HTTP

class Http:
    """The Discord REST API with the bot token. Error text names the method and path only, never the token."""

    def __init__(self, token, sleep=time.sleep):
        self._token = token
        self._sleep = sleep

    def request(self, method, path, body=None):
        data = None if body is None else json.dumps(body).encode("utf-8")
        headers = {"Authorization": "Bot " + self._token, "User-Agent": USER_AGENT}
        if data is not None:
            headers["Content-Type"] = "application/json"
        for _ in range(6):
            req = urllib.request.Request(API + path, data=data, method=method, headers=headers)
            try:
                with urllib.request.urlopen(req, timeout=30) as r:
                    text = r.read().decode("utf-8")
                    return json.loads(text) if text else {}
            except urllib.error.HTTPError as e:
                detail = e.read().decode("utf-8", "replace")[:300].replace(self._token, "<token>")
                if e.code == 429:
                    try:
                        wait = float(json.loads(detail).get("retry_after", 2))
                    except ValueError:
                        wait = 2.0
                    self._sleep(min(wait, 30) + 0.3)
                    continue
                raise ApiError("%s %s -> HTTP %d %s" % (method, path, e.code, detail))
            except urllib.error.URLError as e:
                raise ApiError("%s %s -> %s" % (method, path, e.reason))
        raise ApiError("%s %s: still rate limited" % (method, path))


class ReadOnly:
    """Wraps an HTTP layer for --dry-run: GET passes, anything else is refused before it is sent."""

    def __init__(self, http):
        self._http = http

    def request(self, method, path, body=None):
        if method != "GET":
            raise Refused("dry run: refused to send %s %s" % (method, path))
        return self._http.request(method, path, body)


# ---------------------------------------------------------------- the release

def version_of(rel):
    tag = (rel.get("tagName") or "").strip()
    m = re.match(r"^v?(\d+\.\d+\.\d+)$", tag)
    if not m:
        raise ApiError("the release tag %r is not vX.Y.Z" % tag)
    return m.group(1)


_SEMVER_RE = re.compile(r"^[vV]?(\d+(?:\.\d+)*)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$")


def vtuple(v):
    """Numeric semver sort key: 2.9.10 > 2.9.10-rc1 > 2.9.9, 2.10.0 > 2.9.12."""
    m = _SEMVER_RE.match(str(v).strip())
    if not m:
        raise ValueError("invalid version: %r" % (v,))
    nums = tuple(int(x) for x in m.group(1).split("."))
    pre = m.group(2)
    if not pre:
        return (nums, 1, ())
    pre_key = tuple(
        tuple((0, int(t)) if t.isdigit() else (1, t.lower()) for t in re.findall(r"\d+|[A-Za-z]+", seg))
        for seg in pre.split(".")
    )
    return (nums, 0, pre_key)


def release_points(rel):
    """(summary, lead-ins) of the player part: the New, Fixed and Changed points, internal lines and sections dropped."""
    name = (rel.get("name") or rel.get("tagName") or "").strip()
    summary, sections = D.parse(D.clean_body(rel.get("body") or ""), name)
    leads = []
    for title, items in sections:
        t = title.strip().lower()
        if t not in SECTIONS or D.INTERNAL_HEADINGS.match(t):
            continue
        for item in items:
            if D.is_internal(item):
                continue
            lead = D.lead_in(D.PR_REF.sub("", item))
            if lead and not NOT_FOR_PLAYERS.search(lead):
                leads.append(lead)
    if summary and (D.is_internal(summary) or NOT_FOR_PLAYERS.search(summary)):
        summary = ""
    return summary, leads


def for_players(line):
    return not (D.is_internal(line) or NOT_FOR_PLAYERS.search(line))


# ---------------------------------------------------------------- text edits (pure)

def set_version(text, version):
    """text with every "The current version is Wuber x.y.z" set to version; never moves a version backwards."""
    def repl(m):
        return m.group(1) + (version if vtuple(version) >= vtuple(m.group(2)) else m.group(2))
    return VERSION_RE.sub(repl, text)


def out_now_block(version, summary, leads, max_bullets=MAX_BULLETS):
    lines = ["## Out now: %s" % version]
    if summary:
        lines.append(summary)
    lines += ["- %s" % lead for lead in leads[:max_bullets]]
    return [line for line in lines if line.startswith("## Out now") or for_players(line)]


def replace_out_now(text, version, summary, leads, max_bullets=MAX_BULLETS):
    """text with its "Out now" section (heading up to the next heading or the end) replaced; text itself when it has none,
    or when its heading already names this version or a newer one."""
    lines = text.split("\n")
    for i, line in enumerate(lines):
        m = OUT_NOW.match(line)
        if not m:
            continue
        if m.group(1) and vtuple(m.group(1)) >= vtuple(version):
            return text   # already this release (perhaps worded by hand) or a newer one
        end = i + 1
        while end < len(lines) and not HEADING_LINE.match(lines[end]):
            end += 1
        tail = lines[end:]
        # keep the blank lines that separated the old section from the next heading
        gap = 0
        while end - 1 - gap > i and lines[end - 1 - gap] == "":
            gap += 1
        return "\n".join(lines[:i] + out_now_block(version, summary, leads, max_bullets) + [""] * gap + tail)
    return text


def norm(item):
    return re.sub(r"\s+", " ", item.replace("**", "").replace("__", "")).strip().rstrip(".").casefold()


def prune_planned(text, leads):
    """text with the "Planned" items that exactly match a shipped lead-in removed (never the last one)."""
    shipped = {norm(x) for x in leads}
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if not PLANNED.match(line):
            continue
        end = i + 1
        while end < len(lines) and not HEADING_LINE.match(lines[end]):
            end += 1
        items = [j for j in range(i + 1, end) if ITEM.match(lines[j])]
        gone = {j for j in items if norm(ITEM.match(lines[j]).group(1)) in shipped}
        if gone and len(gone) < len(items):
            lines = [line for j, line in enumerate(lines) if j not in gone]
        return "\n".join(lines)
    return text


# ---------------------------------------------------------------- components

def walk_texts(components):
    for c in components or []:
        if c.get("type") == TEXT:
            yield c
        yield from walk_texts(c.get("components"))
        if isinstance(c.get("accessory"), dict):
            yield from walk_texts([c["accessory"]])


def has_media(components):
    for c in components or []:
        if c.get("type") in MEDIA_TYPES or (isinstance(c.get("accessory"), dict) and c["accessory"].get("type") in MEDIA_TYPES):
            return True
        if has_media(c.get("components")):
            return True
    return False


def total_text(components):
    return sum(len(c.get("content") or "") for c in walk_texts(components))


def edit_message(msg, change):
    """(new components, [(before, after)]) with change(text) applied to every text component; the message is not modified."""
    comps = json.loads(json.dumps(msg.get("components") or []))
    diffs = []
    for c in walk_texts(comps):
        before = c.get("content") or ""
        after = change(before)
        if after != before:
            c["content"] = after
            diffs.append((before, after))
    return comps, diffs


# ---------------------------------------------------------------- the run

def base_name(name):
    """"👋・welcome" -> "welcome"; "🗺️・roadmap" -> "roadmap"."""
    return re.sub(r"^[^\w]+", "", (name or "").split("・")[-1]).strip().lower()


class Updater:
    def __init__(self, http, out=print, guild=GUILD):
        if str(guild) != GUILD:
            raise Refused("refused: guild %s is not the Wuber Discord" % guild)
        self.http = http
        self.out = out
        self.guild = GUILD

    def channels(self):
        chans = self.http.request("GET", "/guilds/%s/channels" % self.guild)
        for c in chans:
            if str(c.get("guild_id", self.guild)) != self.guild:
                raise Refused("refused: channel %s belongs to another server" % c.get("id"))
        return chans

    def bot_posts(self, channel, bot_id):
        msgs = self.http.request("GET", "/channels/%s/messages?limit=50" % channel["id"])
        return [m for m in msgs if (m.get("author") or {}).get("id") == bot_id and not m.get("webhook_id")
                and str(m.get("channel_id", channel["id"])) == str(channel["id"])]

    def run(self, rel, dry_run):
        if rel.get("isDraft") or rel.get("isPrerelease"):
            self.out("Nothing to do: the release is a draft or a pre-release.")
            return []
        version = version_of(rel)
        summary, leads = release_points(rel)
        bot_id = self.http.request("GET", "/users/@me")["id"]
        chans = self.channels()
        plans = []   # (channel name, message, new components, diffs)
        for ch in chans:
            if ch.get("type") not in TEXT_CHANNEL_TYPES:
                continue
            roadmap = base_name(ch.get("name")) == "roadmap"
            for msg in self.bot_posts(ch, bot_id):
                def change(text, roadmap=roadmap):
                    text = set_version(text, version)
                    if roadmap:
                        text = prune_planned(replace_out_now(text, version, summary, leads), leads)
                    return text
                comps, diffs = edit_message(msg, change)
                n = MAX_BULLETS
                while diffs and roadmap and total_text(comps) > TEXT_LIMIT and n > 0:
                    n -= 1
                    comps, diffs = edit_message(msg, lambda t, n=n: prune_planned(
                        replace_out_now(set_version(t, version), version, summary, leads, n), leads))
                if not diffs:
                    continue
                if total_text(comps) > TEXT_LIMIT:
                    self.out("Left alone: a post in #%s would be too long." % base_name(ch.get("name")))
                    continue
                if has_media(msg.get("components")):
                    self.out("Left alone: a post in #%s has pictures (edit it by hand)." % base_name(ch.get("name")))
                    continue
                plans.append((base_name(ch.get("name")), msg, comps, diffs))
        if not plans:
            self.out("Nothing to change for %s: the posts already say it." % version)
        for name, msg, comps, diffs in plans:
            self.out("=== #%s: the bot's post %s ===" % (name, "(dry run, not sent)" if dry_run else "(edited in place)"))
            for before, after in diffs:
                self.out("--- before\n%s\n+++ after\n%s\n" % (before, after))
            if not dry_run:
                body = {"components": comps, "flags": msg.get("flags", 0), "allowed_mentions": {"parse": []}}
                self.http.request("PATCH", "/channels/%s/messages/%s" % (msg["channel_id"], msg["id"]), body)
        return plans


def main(argv, http_factory=Http, out=print):
    if not argv or argv[0] in ("-h", "--help"):
        out(__doc__.strip())
        return 0 if argv else 2
    rel_path, dry_run, token_file, guild = None, False, None, GUILD
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--dry-run":
            dry_run = True
        elif a in ("--token-file", "--guild") and i + 1 < len(argv):
            if a == "--token-file":
                token_file = argv[i + 1]
            else:
                guild = argv[i + 1]
            i += 1
        elif a.startswith("-") or rel_path:
            out("discord-info-update: unexpected argument %s (--help)" % a)
            return 2
        else:
            rel_path = a
        i += 1
    if str(guild) != GUILD:
        out("discord-info-update: refused: guild %s is not the Wuber Discord" % guild)
        return 2
    if not rel_path:
        out("discord-info-update: give <release.json> (--help)")
        return 2
    if token_file:
        with open(token_file, encoding="utf-8-sig") as f:
            token = f.read().strip()
    else:
        token = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not token:
        out("discord-info-update: no bot token (DISCORD_BOT_TOKEN or --token-file)")
        return 2
    with open(rel_path, encoding="utf-8") as f:
        rel = json.load(f)
    http = http_factory(token)
    if dry_run:
        http = ReadOnly(http)
    try:
        Updater(http, out=out, guild=guild).run(rel, dry_run)
    except Refused as e:
        out("discord-info-update: %s" % e)
        return 2
    except ApiError as e:
        out("discord-info-update: %s" % str(e).replace(token, "<token>"))
        return 1
    return 0


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except AttributeError:
        pass
    sys.exit(main(sys.argv[1:]))
