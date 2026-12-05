#!/usr/bin/env python3
"""tools/discord-release-message.py: the Discord post for a published release (used by .github/workflows/discord-release.yml).

    python tools/discord-release-message.py <release.json> <message.json>
        release.json: the output of gh release view <tag> --json name,tagName,body,url
        message.json: the webhook payload {"content": ..., "allowed_mentions": {"parse": []}} (never pings anyone)
    python tools/discord-release-message.py --notes <notes.md> --name "Wuber x.y.z" --url <release url>
        prints the post for a notes file (to look at one before a release)

The post is short: "**<name> is out**", the summary line, the first Important point as one line, then each section's bullets with
only their bold lead-in (the text up to the first colon, without "(everyone)"-style audience notes), then the link. A leading block
that holds the CurseForge paste instructions (up to and including the first "---" line) is dropped. When the post would be too long,
whole sections are dropped from the end (then whole bullets), so it never ends with a heading or a cut-off line.
"""
import json
import re
import sys

LIMIT = 1900          # Discord allows 2000 characters; keep a margin
SKIP = {"translations"}   # sections not worth a Discord line
HEADING = re.compile(r"^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$")
RULE = re.compile(r"^\s{0,3}([-*_])(\s*\1){2,}\s*$")
BULLET = re.compile(r"^\s{0,3}[-*+]\s+(.*)$")
AUDIENCE = re.compile(r"\s*\((everyone|drivers?|riders?|clickers?|warlocks?)(,\s*[^)]*)?\)\s*$", re.I)


def clean_body(body):
    """Line endings, hidden comments, and a leading CurseForge instructions block up to its first "---" line."""
    body = (body or "").replace("\r\n", "\n")
    body = re.sub(r"<!--.*?-->", "", body, flags=re.S)
    lines = body.split("\n")
    for i, line in enumerate(lines):
        if RULE.match(line):
            head = "\n".join(lines[:i])
            if re.search(r"CurseForge changelog box|Paste everything below", head, re.I):
                lines = lines[i + 1:]
            break
    return "\n".join(lines).strip()


def lead_in(text):
    """The bold lead-in of a bullet up to its first colon, without an audience note; else its first sentence."""
    text = text.strip()
    m = re.match(r"^\*\*(.+?)\*\*", text)
    part = m.group(1) if m else text
    if ":" in part:
        part = part.split(":", 1)[0]
    elif not m:
        part = re.split(r"(?<=[.!?])\s", part, 1)[0]
    part = AUDIENCE.sub("", part).strip().rstrip(".:")
    return part


def parse(body, name):
    """(summary, sections): sections is a list of (heading, [items]); items are bullet texts or paragraph lines."""
    summary = []
    sections = []
    cur = None
    for line in body.split("\n"):
        if RULE.match(line):
            continue
        m = HEADING.match(line)
        if m:
            title = m.group(2).strip()
            if len(m.group(1)) == 1 or title == name:   # the title line ("# Wuber 2.5.3")
                continue
            cur = (title, [])
            sections.append(cur)
            continue
        b = BULLET.match(line)
        if cur is None:
            if line.strip():
                summary.append(line.strip())
            elif summary:
                summary.append("")
            continue
        if b:
            cur[1].append(b.group(1).strip())
        elif line.strip():
            if cur[1] and not BULLET.match(line) and line.startswith(("  ", "\t")):
                cur[1][-1] += " " + line.strip()         # a wrapped bullet
            else:
                cur[1].append(line.strip())
    para = []
    for s in summary:
        if not s:
            if para:
                break
            continue
        para.append(s)
    first_para = " ".join(para)
    return first_para, [(h, items) for h, items in sections if items]


def render(name, url, summary, important, sections):
    head = ["**%s is out** \U0001F695" % name]
    if summary:
        head.append(summary)
    blocks = ["\n".join(head)]
    if important:
        blocks.append("\u26a0\ufe0f " + important)
    for title, bullets in sections:
        blocks.append("**%s**\n" % title + "\n".join("\u2022 **%s**" % b for b in bullets))
    blocks.append("Download and full notes: <%s>" % url)
    return "\n\n".join(blocks)


def build(name, url, body):
    name = (name or "").strip()
    summary, sections = parse(clean_body(body), name)
    important = ""
    rest = []
    for title, items in sections:
        if title.lower() == "important":
            if not important:
                important = items[0]
        elif title.lower() not in SKIP:
            bullets = [lead_in(i) for i in items]
            rest.append((title, [b for b in bullets if b]))
    rest = [(t, b) for t, b in rest if b]
    text = render(name, url, summary, important, rest)
    # too long: drop whole sections from the end, then whole bullets of the last one, then the summary
    while len(text) > LIMIT and rest:
        t, b = rest[-1]
        if len(b) > 1 and len(rest) == 1:
            rest[-1] = (t, b[:-1])
        else:
            rest.pop()
        text = render(name, url, summary, important, rest)
    if len(text) > LIMIT:
        text = render(name, url, "", important[:300], [])
    return text


def main(argv):
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__.strip())
        return 0 if argv else 2
    if argv[0] == "--notes":
        opts = dict(zip(argv[0::2], argv[1::2]))
        with open(opts["--notes"], encoding="utf-8") as f:
            body = f.read()
        sys.stdout.reconfigure(encoding="utf-8")
        print(build(opts.get("--name", "Wuber"), opts.get("--url", "https://example.invalid"), body))
        return 0
    if len(argv) != 2:
        print("discord-release-message: give <release.json> <message.json> (--help)", file=sys.stderr)
        return 2
    with open(argv[0], encoding="utf-8") as f:
        rel = json.load(f)
    name = (rel.get("name") or rel.get("tagName") or "").strip()
    content = build(name, rel["url"], rel.get("body") or "")[:2000]
    with open(argv[1], "w", encoding="utf-8") as f:
        json.dump({"content": content, "allowed_mentions": {"parse": []}}, f, ensure_ascii=False)
    print("Message: %d characters for %s" % (len(content), name))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
