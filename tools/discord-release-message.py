#!/usr/bin/env python3
"""tools/discord-release-message.py: the Discord post for a published release (used by .github/workflows/discord-release.yml).

    python tools/discord-release-message.py <release.json> <message.json>
        release.json: the output of gh release view <tag> --json name,tagName,body,url
        message.json: the webhook payload {"content": ..., "allowed_mentions": {"parse": []}} (never pings anyone)
    python tools/discord-release-message.py --notes <notes.md> --name "Wuber x.y.z" --url <release url>
        prints the post for a notes file (to look at one before a release)

The post is short: "**<name> is out**", the summary line, the first Important point as one line, then each section's bullets with
only their bold lead-in (the whole bold part when it ends in a colon, else the text up to the first colon, without "(everyone)"-style
audience notes; a lead-in that is only an audience word such as "Drivers:" keeps the words after it; bold words inside a sentence are not
a lead-in, the first sentence is used without its bold marks), then the link and a last line "Get Wuber on CurseForge: <link>". A leading block
that holds the CurseForge paste instructions (up to and including the first "---" line) is dropped. When the post would be too long,
whole sections are dropped from the end (then whole bullets), so it never ends with a heading or a cut-off line.
A release may carry its own post instead, in a hidden comment of the release body: "<!-- discord-post", the text on its own lines, "-->".
It is used word for word when it starts with "**<name> is out**" and fits OWN_LIMIT; otherwise the post is built as above.
"""
import json
import re
import sys

CURSEFORGE = "https://www.curseforge.com/wow/addons/wuber"   # every post ends with this link
LIMIT = 1900          # Discord allows 2000 characters; keep a margin
OWN_LIMIT = 1990      # a post written by hand is never cut, so it needs less margin
OWN_POST = re.compile(r"<!--[ \t]*discord-post[ \t]*\n(.*?)\n[ \t]*-->", re.S)
SKIP = {"translations"}   # sections not worth a Discord line
# Sections meant for testers or the maintainer, never for players (matched on the lower-case heading).
INTERNAL_HEADINGS = re.compile(
    r"^(known (limits|issues)|behind the scenes|maintainer notes?|notes for the maintainer|for the maintainer"
    r"|already in\b.*|for testers|testing|internal\b.*|checks?|gate)$")
# A line naming the test game, a tag, a PR, a commit, a file path or a check is not for players.
PR_REF = re.compile(r"\s*\((?:#\d+(?:,\s*)?)+\)")
INTERNAL_LINE = re.compile(
    r"test game|\btags?\b|\bv\d+\.\d+(\.\d+)?\b|#\d+|\bPRs?\b|pull request|\bcommits?\b|\b[0-9a-f]{7,40}\b"
    r"|\b[\w.-]+\.(lua|md|py|toc|json|ya?ml|sh|ps1|txt|xml)\b|[A-Za-z]:\\|\b[\w.-]+/[\w.-]+/"
    r"|\b(layout|offline|scrub|gate|quick|hosted|automatic) (check|test)s?\b|\bpr-checks\b|\bCI\b|\bbranch\b",
    re.I)


def is_internal(text):
    """True for a line meant for testers or the maintainer (after dropping trailing "(#123)" references)."""
    return bool(INTERNAL_LINE.search(PR_REF.sub("", text)))
HEADING = re.compile(r"^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$")
RULE = re.compile(r"^\s{0,3}([-*_])(\s*\1){2,}\s*$")
BULLET = re.compile(r"^\s{0,3}[-*+]\s+(.*)$")
AUDIENCE = re.compile(r"\s*\((everyone|drivers?|riders?|clickers?|warlocks?)(,\s*[^)]*)?\)\s*$", re.I)
# "Drivers", "Riders and drivers", "For everyone": a lead-in that is only this keeps the words after its colon too.
AUDIENCE_WORD = r"(?:everyone|everybody|drivers?|riders?|mages?|clickers?|warlocks?|buyers?|players?)"
AUDIENCE_ONLY = re.compile(r"^(?:for\s+)?%s(?:\s*(?:,|and|&|/)\s*(?:for\s+)?%s)*$" % (AUDIENCE_WORD, AUDIENCE_WORD), re.I)
# A bold start is a lead-in when it ends in : . ? ! or is followed by a colon (also "**Gift ride** (Advanced mode):").
BOLD_START = re.compile(r"^\*\*(.+?)\*\*(\s*(?:\([^)]*\))?\s*:)?")
IMPORTANT_PARA = re.compile(r"^\*\*important\b", re.I)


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


def cut_at_colon(part):
    """The words before the first colon, unless they are only an audience word ("Drivers: add a friend" stays whole)."""
    if ":" not in part:
        return part
    head = part.split(":", 1)[0]
    if AUDIENCE_ONLY.match(AUDIENCE.sub("", head).strip()):
        return part
    return head


def lead_in(text):
    """The heading of a bullet: its bold lead-in (a whole bold part ending in a colon, else up to its first colon) without an
    audience note; else its first sentence with the bold marks taken out. A lead-in that is only an audience word ("Drivers:")
    keeps the words after it, so the post never shows a bare "Drivers" or "Riders"."""
    text = text.strip()
    m = BOLD_START.match(text)
    if m and (m.group(2) or re.search(r"[:.?!]$", m.group(1).strip())):
        part = m.group(1).strip()
        part = part[:-1] if part.endswith(":") else cut_at_colon(part)
        part = AUDIENCE.sub("", part).strip().rstrip(".:,;").strip()
        if not AUDIENCE_ONLY.match(part):
            return part
        # (only the audience word is bold: "**Drivers:** add a friend" falls through to its first sentence)
    first = re.split(r"(?<=[.!?])\s", text, 1)[0]     # split before taking the bold out: "**Where to?** says" is one sentence
    part = cut_at_colon(re.sub(r"\*\*(.+?)\*\*", r"\1", first))
    return AUDIENCE.sub("", part).strip().rstrip(".:,;").strip()


def parse(body, name):
    """(summary, sections), as parse_all without the opening Important paragraph (discord-info-update.py uses this)."""
    summary, _, sections = parse_all(body, name)
    return summary, sections


def parse_all(body, name):
    """(summary, important, sections): sections is a list of (heading, [items]); items are bullet texts or paragraph lines."""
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
    paras = []
    para = []
    summary = [s for s in summary if not (s and is_internal(s))]
    for s in summary + [""]:
        if not s:
            if para:
                paras.append(" ".join(para))
                para = []
            continue
        para.append(s)
    # notes that open with a bold "Important: ..." paragraph: that is the warning line, the next paragraph is the summary
    important = ""
    if paras and IMPORTANT_PARA.match(paras[0]):
        important = paras.pop(0)
    first_para = paras[0] if paras else ""
    return first_para, important, [(h, items) for h, items in sections if items]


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
    blocks.append("Get Wuber on CurseForge: <%s>" % CURSEFORGE)
    return "\n\n".join(blocks)


def own_post(name, body):
    """The post written by hand in the release body's hidden discord-post comment, or None when there is none that can be used."""
    m = OWN_POST.search((body or "").replace("\r\n", "\n"))
    text = m.group(1).strip() if m else ""
    return text if text.startswith("**%s is out**" % name) and len(text) <= OWN_LIMIT else None


def build(name, url, body):
    name = (name or "").strip()
    own = own_post(name, body)
    if own:
        return own
    summary, important, sections = parse_all(clean_body(body), name)
    rest = []
    for title, items in sections:
        if INTERNAL_HEADINGS.match(title.strip().lower()):
            continue
        items = [PR_REF.sub("", i) for i in items if not is_internal(i)]
        if not items:
            continue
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
