#!/usr/bin/env python3
"""Builds the Wuber website (site/) into a folder of static files for GitHub Pages.

  python tools/build-site.py [--out _site] [--check] [--preview] [--base-url URL]

Reads site/site.json (the base URL and the links: change "base_url" there to move the site to its own domain),
site/templates/base.html, site/pages/**/*.html (each page starts with a <!--meta {...}--> JSON block) and copies
site/assets/. It fills in, at build time:
  * the Changelog page, from the release notes in the repository (docs/release-notes-<version>.md, else
    release/CHANGELOG-<version>.md) and, for a released version with no notes in the repository, the GitHub
    Release text (only when GITHUB_TOKEN and GITHUB_REPOSITORY are set, as in the Pages workflow). Only versions
    with a v<version> git tag are listed when the checkout has tags. --preview also lists the addon's own version
    before it has its tag, to look at the site before a release; the Pages workflow never uses it.
  * sitemap.xml, robots.txt, llms.txt and the 404 page.
A page that shows a video names it in its meta block ("video") and places it with {{video}}; the video's id and upload
date are two values in site/site.json. Text between <!--if key--> and <!--/if--> is built only when site.json has a value
for that key, so nothing about a video is on the site before its id is there.
--check then reads every built page and fails (exit 1) on an internal link or asset that does not exist,
a missing #anchor, a page without exactly one <h1>, a title or meta description used twice, or an <img>
without alt text, width and height.
Standard library only (Python 3.8+). Writes nothing outside --out.
"""
import html
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
from datetime import date
from html.parser import HTMLParser
from urllib.parse import urlparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SITE = os.path.join(ROOT, "site")


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


# ---------- a small Markdown reader for the release notes (headings, lists, bold, code, links, paragraphs) ----------
def inline(s):
    s = html.escape(s, quote=False)
    s = re.sub(r"\x60([^\x60]+)\x60", r"<code>\1</code>", s)
    s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(?<![\w*])\*([^*\s][^*]*)\*(?![\w*])", r"<em>\1</em>", s)

    def link(m):
        url = html.unescape(m.group(2))
        if not re.match(r"^https?://", url):
            return m.group(1)  # repository-relative links mean nothing on the website
        return '<a href="%s" rel="noopener">%s</a>' % (html.escape(url), m.group(1))
    return re.sub(r"\[([^\]]+)\]\(([^)\s]+)\)", link, s)


def markdown(md, shift=1, top=None):
    """top: the HTML level the shallowest heading in md becomes (the shift follows from it)."""
    if top is not None:
        levels = [len(m) for m in re.findall(r"^(#{1,6})\s", md, flags=re.M)]
        shift = top - min(levels) if levels else 0
    out, para, items = [], [], []

    def flush():
        if para:
            out.append("<p>%s</p>" % inline(" ".join(para)))
            para.clear()
        if items:
            out.append("<ul>%s</ul>" % "".join("<li>%s</li>" % inline(i) for i in items))
            items.clear()
    for raw in md.splitlines():
        line = raw.rstrip()
        m = re.match(r"^(#{1,6})\s+(.*)$", line)
        if m:
            flush()
            lvl = min(6, len(m.group(1)) + shift)
            out.append("<h%d>%s</h%d>" % (lvl, inline(m.group(2)), lvl))
        elif re.match(r"^\s*[*-]\s+", line):
            if para:
                flush()
            items.append(re.sub(r"^\s*[*-]\s+", "", line))
        elif not line.strip() or line.strip() == "---":
            flush()
        elif items and raw.startswith((" ", "\t")):
            items[-1] += " " + line.strip()
        else:
            if items:
                flush()
            para.append(line.strip())
    flush()
    return "\n".join(out)


PLAYER_ONLY = re.compile(r"behind the scenes|for testers", re.I)


def tidy(md):
    """Release notes as players read them: no "Behind the scenes" or "For testers" sections, no issue numbers,
    no lists of source files."""
    out, skip = [], 0
    for line in md.splitlines():
        m = re.match(r"^(#{1,6})\s+(.*)$", line)
        if m:
            lvl = len(m.group(1))
            if skip and lvl > skip:
                continue
            skip = lvl if PLAYER_ONLY.search(m.group(2)) else 0
        if skip:
            continue
        line = re.sub(r"\s*\((?:#\d+[,\s]*)+\)", "", line)            # (#277), (#393, #416)
        line = re.sub(r"\s*\([^()]*\.(?:lua|md|py|xml)\b[^()]*\)", "", line)  # (`Wuber/Net/Notes.lua`, ...)
        out.append(line)
    return "\n".join(out)


_SEMVER_RE = re.compile(r"^[vV]?(\d+(?:\.\d+)*)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$")


def vkey(v):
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


def git(*args):
    try:
        return subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


WUBER_TAG = re.compile(r"^v?(\d+\.\d+\.\d+)$")   # the addon's own releases; other tags (streamer-kit-v1.0.0) are not Wuber versions


def addon_notes(releases):
    """{version: body} of the published Wuber releases in a GitHub releases list."""
    out = {}
    for x in releases:
        m = WUBER_TAG.match(x.get("tag_name", ""))
        if m and not x.get("draft"):
            out[m.group(1)] = x.get("body") or ""
    return out


def github_releases():
    token, repo = os.environ.get("GITHUB_TOKEN"), os.environ.get("GITHUB_REPOSITORY")
    if not token or not repo:
        return {}
    req = urllib.request.Request("https://api.github.com/repos/%s/releases?per_page=100" % repo,
                                 headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            data = json.load(r)
    except Exception as e:  # the changelog still builds from the repository's notes
        print("build-site: GitHub Releases not read (%s); using the repository's notes only" % e)
        return {}
    return addon_notes(data)


def site_extras(version, md):
    """Lines that only the website's changelog shows (site/changelog-extras.json), each after the paragraph that ends with "after"."""
    path = os.path.join(ROOT, "site", "changelog-extras.json")
    for x in (json.loads(read(path)).get(version, []) if os.path.isfile(path) else []):
        if md.count(x["after"] + "\n") != 1:
            sys.exit("build-site: changelog-extras.json: no single place for the extra line of %s" % version)
        md = md.replace(x["after"] + "\n", x["after"] + "\n\n" + x["text"] + "\n")
    return md


def release_notes(unreleased=None):
    """[(version, html, source)] newest first. unreleased: a version listed although it has no tag yet (--preview)."""
    notes = {}
    for f in os.listdir(os.path.join(ROOT, "release")):
        m = re.match(r"^CHANGELOG-(\d+\.\d+\.\d+)\.md$", f)
        if m:
            notes[m.group(1)] = ("release/" + f, read(os.path.join(ROOT, "release", f)))
    for f in os.listdir(os.path.join(ROOT, "docs")):
        m = re.match(r"^release-notes-(\d+\.\d+\.\d+)\.md$", f)
        if m:  # the player-facing text wins over the developer changelog
            notes[m.group(1)] = ("docs/" + f, read(os.path.join(ROOT, "docs", f)))
    tags = {t.strip()[1:] for t in git("tag", "-l", "v*").split() if re.match(r"^v\d+\.\d+\.\d+$", t.strip())}
    gh = github_releases()
    versions = sorted(tags | set(gh) if tags else set(notes), key=vkey, reverse=True)
    if unreleased in notes and unreleased not in versions:
        versions = sorted(versions + [unreleased], key=vkey, reverse=True)
    out = []
    for v in versions:
        if v in notes:
            src, md = notes[v]
            if "\n---\n" in md:  # drop the "paste this into CurseForge" preface
                md = md.split("\n---\n", 1)[1]
            md = re.sub(r"^#\s+Wuber\s+" + re.escape(v) + r"\s*$", "", md, flags=re.M)
            md = re.sub(r"^#\s+.*$", "", md, count=1, flags=re.M) if md.lstrip().startswith("# ") else md
            out.append((v, markdown(tidy(site_extras(v, md)), top=3), src))
        elif gh.get(v, "").strip():
            out.append((v, markdown(tidy(gh[v]), top=3), "GitHub Release v" + v))
        else:
            out.append((v, "", ""))
    return out


# ---------- pages ----------
META = re.compile(r"^\s*<!--meta\s*(\{.*?\})\s*-->\s*", re.S)


def load_pages():
    pages = []
    pd = os.path.join(SITE, "pages")
    for dirpath, _, files in os.walk(pd):
        for f in sorted(files):
            if f.endswith(".html"):
                src = os.path.join(dirpath, f)
                text = read(src)
                m = META.match(text)
                if not m:
                    sys.exit("build-site: %s has no <!--meta {...}--> block" % src)
                meta = json.loads(m.group(1))
                meta["body"] = text[m.end():]
                meta["src"] = os.path.relpath(src, ROOT).replace(os.sep, "/")
                pages.append(meta)
    return pages


def rel_root(path):
    depth = path.strip("/").count("/") + 1 if path.strip("/") else 0
    return "../" * depth if depth else "./"


def faq_items(body):
    items = []
    for m in re.finditer(r'<details class="faq"[^>]*>\s*<summary>(.*?)</summary>(.*?)</details>', body, re.S):
        q = re.sub(r"<[^>]+>", "", m.group(1)).strip()
        a = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", m.group(2))).strip()
        items.append({"@type": "Question", "name": html.unescape(q),
                      "acceptedAnswer": {"@type": "Answer", "text": html.unescape(a)}})
    return items


# ---------- videos (a card that loads nothing from YouTube until it is pressed) ----------
VIDEO_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")


def only_if(body, cfg):
    """<!--if key-->...<!--/if-->: kept when site.json has a value for key, else left out."""
    return re.sub(r"<!--if (\w+)-->(.*?)<!--/if-->", lambda m: m.group(2) if cfg.get(m.group(1)) else "", body, flags=re.S)


def seconds(clock):
    """"3:28" -> 208"""
    total = 0
    for part in clock.split(":"):
        total = total * 60 + int(part)
    return total


def video_of(meta, cfg):
    """(video, id, upload date) of the page's video; None while site.json has no id for it. A wrong id or date stops the build."""
    v = meta.get("video")
    vid = (cfg.get(v["key"]) or "").strip() if v else ""
    if not vid:
        return None
    if not VIDEO_ID.match(vid):
        sys.exit('build-site: "%s" in site.json is not a YouTube video id (11 characters)' % v["key"])
    day = (cfg.get(v["key"] + "_date") or "").strip()
    if day:
        try:
            date.fromisoformat(day)
        except ValueError:
            sys.exit('build-site: "%s_date" in site.json is not a date (YYYY-MM-DD)' % v["key"])
    return v, vid, day


def video_card(meta, cfg, root):
    """The card: the video's own picture, a play button, the title and the length. A plain link to YouTube; site.js swaps it
    for the youtube-nocookie.com player on a click. The chapters are links to the same video at that time."""
    found = video_of(meta, cfg)
    if not found:
        return ""
    v, vid, _ = found
    watch = "https://www.youtube.com/watch?v=" + vid
    img = "%sassets/img/%s" % (root, v["image"])
    out = ['<div class="video" id="video" data-video="%s" data-title="%s">' % (vid, html.escape(v["title"])),
           '<a class="video-card" href="%s" rel="noopener">' % watch,
           '<span class="video-pic"><img src="%s-720.webp" srcset="%s-360.webp 360w, %s-720.webp 720w" sizes="(max-width: 780px) 92vw, 736px" '
           'width="720" height="405" alt="%s" decoding="async">' % (img, img, img, html.escape(v["alt"])),
           '<span class="video-play" aria-hidden="true"><svg viewBox="0 0 24 24" width="38" height="38" focusable="false"><path d="M8 5v14l11-7z" fill="currentColor"/></svg></span></span>',
           '<span class="video-bar"><span class="video-title"><span class="sr">Play video: </span>%s</span><span class="video-len"><span class="sr">Length </span>%s</span></span></a>'
           % (html.escape(v["title"]), html.escape(v["length"]))]
    if v.get("chapters"):
        out.append('<details class="video-chapters"><summary>Chapters</summary><ol>%s</ol></details>' % "".join(
            '<li><a href="%s&amp;t=%ds" data-start="%d" rel="noopener"><span class="t">%s</span> %s</a></li>'
            % (watch, seconds(at), seconds(at), at, html.escape(name)) for at, name in v["chapters"]))
    return "\n".join(out + ["</div>"])


def jsonld(meta, cfg, url):
    base = cfg["base_url"]
    blocks = []
    if "software" in meta.get("schema", []):
        blocks.append({
            "@context": "https://schema.org", "@type": "SoftwareApplication", "name": "Wuber",
            "applicationCategory": "GameApplication", "applicationSubCategory": "World of Warcraft addon",
            "operatingSystem": "Windows, macOS (World of Warcraft: Forever)",
            "softwareVersion": cfg["version"], "url": base, "downloadUrl": cfg["curseforge"],
            "license": "https://www.gnu.org/licenses/gpl-3.0.html", "image": base + cfg["og_image"],
            "description": cfg["description"], "codeRepository": cfg["github"], "inLanguage": "en-GB",
            "sameAs": [cfg["curseforge"], cfg["wago"], cfg["github"], cfg["youtube"]]})
    crumbs = meta.get("crumbs")
    if crumbs is not None:
        items = [{"@type": "ListItem", "position": 1, "name": "Home", "item": base}]
        for i, (name, path) in enumerate(crumbs, start=2):
            items.append({"@type": "ListItem", "position": i, "name": name, "item": base + path})
        items.append({"@type": "ListItem", "position": len(items) + 1, "name": meta["crumb"], "item": url})
        blocks.append({"@context": "https://schema.org", "@type": "BreadcrumbList", "itemListElement": items})
    if "faq" in meta.get("schema", []):
        qs = faq_items(meta["body"])
        if qs:
            blocks.append({"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": qs})
    if "article" in meta.get("schema", []):
        blocks.append({"@context": "https://schema.org", "@type": "Article", "headline": meta["h1"],
                       "description": meta["description"], "inLanguage": "en-GB", "mainEntityOfPage": url,
                       "image": base + meta.get("og_image", cfg["og_image"]), "dateModified": meta.get("modified", str(date.today())),
                       "author": {"@type": "Organization", "name": "The Wuber maintainers", "url": base},
                       "publisher": {"@type": "Organization", "name": "Wuber", "url": base,
                                     "logo": {"@type": "ImageObject", "url": base + "assets/img/logo-512.webp"}}})
    found = video_of(meta, cfg)
    if found and found[2]:  # search engines need the real upload date: without it the card is there, this block is not
        v, vid, day = found
        length = seconds(v["length"])
        blocks.append({"@context": "https://schema.org", "@type": "VideoObject", "name": v["title"], "description": v["description"],
                       "thumbnailUrl": [base + "assets/img/%s-720.webp" % v["image"]], "duration": "PT%dM%dS" % divmod(length, 60),
                       "uploadDate": day, "embedUrl": "https://www.youtube-nocookie.com/embed/" + vid, "inLanguage": "en"})
    return "\n".join(
        '<script type="application/ld+json">%s</script>'
        % json.dumps(b, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
        for b in blocks
    )


def breadcrumbs_html(meta, root):
    crumbs = meta.get("crumbs")
    if crumbs is None:
        return ""
    parts = ['<a href="%s">Home</a>' % root]
    for name, path in crumbs:
        parts.append('<a href="%s%s">%s</a>' % (root, path, html.escape(name)))
    parts.append('<span aria-current="page">%s</span>' % html.escape(meta["crumb"]))
    return '<nav class="crumbs" aria-label="Breadcrumb">%s</nav>' % '<span class="sep" aria-hidden="true">/</span>'.join(parts)


def fill(tpl, values):
    def rep(m):
        k = m.group(1)
        if k not in values:
            sys.exit("build-site: unknown placeholder {{%s}}" % k)
        return values[k]
    return re.sub(r"\{\{(\w+)\}\}", rep, tpl)


def last_modified(src):
    d = git("log", "-1", "--format=%cs", "--", src).strip()
    return d or str(date.today())


def _http_text(url, headers=None, timeout=10):
    req = urllib.request.Request(url, headers=dict({"User-Agent": "wuber-site-build/1.0"}, **(headers or {})))
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8", errors="replace")


CF_PROJECT_ID = 1813140


def curseforge_downloads():
    """CurseForge's total for the Wuber project: the official API first (key from CF_API_KEY, never printed), then cfwidget.
    Returns 0 when neither answers. Logs which source answered."""
    key = (os.environ.get("CF_API_KEY") or "").strip()
    if key:
        try:
            data = json.loads(_http_text("https://api.curseforge.com/v1/mods/%d" % CF_PROJECT_ID, {"x-api-key": key, "Accept": "application/json"}))
            n = int((data.get("data") or {}).get("downloadCount") or 0)
            if n > 0:
                print("build-site: CurseForge count from the official API")
                return n
            print("build-site: CurseForge official API gave no count")
        except Exception as e:
            print("build-site: CurseForge official API skipped (%s)" % type(e).__name__)
    else:
        print("build-site: CurseForge official API skipped (no key)")
    try:
        n = int((json.loads(_http_text("https://api.cfwidget.com/%d" % CF_PROJECT_ID)).get("downloads") or {}).get("total") or 0)
        if n > 0:
            print("build-site: CurseForge count from cfwidget")
            return n
    except Exception as e:
        print("build-site: CurseForge cfwidget skipped (%s)" % e)
    return 0


def live_downloads(cfg):
    """The total the live site shows now (its Downloads link's label), the last good number; 0 if it cannot be read."""
    try:
        if not cfg.get("base_url"):
            return 0
        page = _http_text(cfg["base_url"])
        m = re.search(r'aria-label="([\d,]+) Downloads across', page)
        return int(m.group(1).replace(",", "")) if m else 0
    except Exception as e:
        print("build-site: live count not read (%s)" % e)
        return 0


DOWNLOADS_URL = "https://helper.wuber.io/v1/downloads"   # the same address as in site/assets/downloads.js


def service_downloads():
    """The total our own service gives the live pages; 0 if it has none or it is not a believable whole number."""
    try:
        n = json.loads(_http_text(DOWNLOADS_URL)).get("total")
        return n if type(n) is int and 0 < n < 100000000 else 0
    except Exception as e:
        print("build-site: service count not read (%s)" % e)
        return 0


WOWUP_ID = re.compile(r"^[A-Za-z0-9_-]{1,64}$")
WOWUP_REPO = "https://github.com/wuberaddon/wuber"


def _norm_repo(url):
    s = (url or "").strip().lower().rstrip("/")
    if s.endswith(".git"):
        s = s[:-4].rstrip("/")
    return s


def wowup_addon_url(addons):
    """Return the WowUp addon page URL for the exact Wuber repository entry, or None."""
    for item in addons or []:
        if not isinstance(item, dict):
            continue
        if _norm_repo(item.get("repository")) != WOWUP_REPO:
            continue
        raw_id = item.get("id")
        if raw_id is None or isinstance(raw_id, bool):
            continue
        aid = str(raw_id).strip()
        if WOWUP_ID.fullmatch(aid):
            return "https://wowup.io/addons/%s" % aid
    return None


def fetch_downloads(cfg):
    """Fetch live download counts (CurseForge + Wago + GitHub) and upgrade WowUp link if indexed."""
    cf_dl = wago_dl = gh_dl = 0
    cf_dl = curseforge_downloads()
    try:
        page = _http_text(cfg["wago"])
        m = re.search(r'<script[^>]*data-page="app"[^>]*>(.*?)</script>', page, re.S)
        if m:
            meta = (json.loads(m.group(1)).get("props") or {}).get("metadata") or {}
            wago_dl = int(meta.get("download_count") or 0)
    except Exception as e:
        print("build-site: Wago count skipped (%s)" % e)
    try:
        token = os.environ.get("GITHUB_TOKEN")
        repo = os.environ.get("GITHUB_REPOSITORY") or "WuberAddon/wuber"
        rels = None
        if token:
            hdrs = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json"}
            rels = json.loads(_http_text("https://api.github.com/repos/%s/releases?per_page=100" % repo, hdrs))
        else:
            try:
                out = subprocess.run(
                    ["gh", "api", "repos/%s/releases?per_page=100" % repo],
                    capture_output=True, text=True, timeout=12, check=True,
                ).stdout
                rels = json.loads(out)
            except Exception:
                rels = json.loads(_http_text("https://api.github.com/repos/%s/releases?per_page=100" % repo))
        for rel in rels or []:
            if not WUBER_TAG.match(rel.get("tag_name", "")):
                continue   # not an addon download
            for a in rel.get("assets") or []:
                if (a.get("name") or "").lower().endswith(".zip"):
                    gh_dl += int(a.get("download_count") or 0)
    except Exception as e:
        print("build-site: GitHub count skipped (%s)" % e)
    try:
        wu = json.loads(_http_text("https://hub.wowup.io/addons/search?query=Wuber"))
        wu_url = wowup_addon_url(wu.get("addons"))
        if wu_url:
            cfg["wowup"] = wu_url
            for s in cfg.get("other_stores", []):
                if s.get("name") == "WowUp":
                    s["url"] = wu_url
    except Exception as e:
        print("build-site: WowUp Hub lookup skipped (%s)" % e)
    fallback = int(cfg.get("downloads_fallback") or 0)
    fresh = cf_dl + wago_dl + gh_dl
    last_good = max(live_downloads(cfg), service_downloads())
    # a source that fails must never make the counter go down: keep the best of the new total, what is live and the fallback
    total = max(fresh, last_good, fallback)
    print("build-site: downloads=%s (cf=%d wago=%d gh=%d live=%d)" % (f"{total:,}", cf_dl, wago_dl, gh_dl, last_good))
    return f"{total:,}"


def addon_cards(cfg, root):
    """One card per addon in site.json "addons" (name, url, line, optional image), for the addons page."""
    out = []
    for a in cfg.get("addons", []):
        img = ""
        if a.get("image"):
            img = '<img src="%s%s" width="96" height="96" alt="" loading="lazy" decoding="async">' % (root, html.escape(a["image"]))
        out.append('<li><article class="card addon-card">%s<div><h2>%s</h2><p>%s</p>'
                   '<a class="btn btn-gold btn-sm" href="%s" rel="noopener" aria-label="Get %s on CurseForge">Get it on CurseForge</a></div></article></li>'
                   % (img, html.escape(a["name"]), html.escape(a["line"]), html.escape(a["url"]), html.escape(a["name"])))
    return "\n".join(out)


def addon_footer(cfg):
    """The footer's "More from the creator of Wuber" list, from the same site.json "addons" list."""
    return "\n".join('      <li><a href="%s" rel="noopener"><b>%s</b><span>%s</span></a></li>'
                     % (html.escape(a["url"]), html.escape(a["name"]), html.escape(a["line"])) for a in cfg.get("addons", []))


def render(meta, cfg, tpl, root=None):
    base = cfg["base_url"]
    path = meta["path"]
    url = base + path
    if root is None:
        root = rel_root(path)
    meta.setdefault("modified", last_modified(meta["src"]))
    body = only_if(meta["body"], cfg)
    dl_count = cfg.get("downloads_count", f"{int(cfg.get('downloads_fallback') or 0):,}")
    dl_inner = (
        '<span class="dl-glow" aria-hidden="true"></span>'
        '<img class="dl-swirl" src="%sassets/img/portal-256.webp" width="256" height="256" alt="" decoding="async">'
        '<span class="dl-core"><strong data-downloads>%s</strong><span>Downloads</span></span>'
    ) % (root, html.escape(dl_count))
    if path == "download/":
        dl_portal = '<div class="dl-portal" title="Total downloads across CurseForge, Wago Addons, WowUp and GitHub Releases">%s</div>' % dl_inner
    else:
        dl_portal = (
            '<a class="dl-portal" data-downloads-label href="%s" rel="noopener" '
            'aria-label="%s Downloads across CurseForge, Wago Addons, WowUp and GitHub Releases" '
            'title="Total downloads across CurseForge, Wago Addons, WowUp and GitHub Releases">%s</a>'
        ) % (html.escape(cfg["curseforge"], quote=True), html.escape(dl_count, quote=True), dl_inner)
    esc = lambda s: html.escape(str(s), quote=True)
    values = {
        "root": esc(root), "title": esc(meta["title"]), "description": esc(meta["description"]),
        "canonical": esc(url), "og_image": esc(base + meta.get("og_image", cfg["og_image"])), "og_type": esc(meta.get("og_type", "website")),
        "og_image_width": esc(meta.get("og_image_width", 1200)), "og_image_height": esc(meta.get("og_image_height", 630)),
        "og_image_alt": esc(meta.get("og_image_alt", "The Wuber Summons crest: a purple portal in a gold shield")),
        "theme_color": esc(cfg["theme_color"]), "jsonld": jsonld(meta, cfg, url),
        "crumbs": breadcrumbs_html(meta, root), "version": esc(cfg["version"]), "curseforge": esc(cfg["curseforge"]),
        "curseforge_title": esc(cfg["curseforge_title"]), "potato_mode": esc(cfg["potato_mode"]),
        "video": video_card(meta, cfg, root),
        "addon_cards": addon_cards(cfg, root), "addon_footer": addon_footer(cfg),
        "wago": esc(cfg["wago"]), "wowup": esc(cfg["wowup"]), "github_releases": esc(cfg["github_releases"]),
        "downloads_count": esc(dl_count), "download_portal": dl_portal,
        "github": esc(cfg["github"]), "youtube": esc(cfg["youtube"]), "kofi": esc(cfg["kofi"]), "year": str(date.today().year),
        "eats_video": esc(cfg.get("eats_video", "")),
        "robots": esc(meta.get("robots", "index,follow")), "body_class": esc(meta.get("body_class", "page")),
        "frame_src": "https://www.youtube-nocookie.com" if video_of(meta, cfg) else "'none'",
        "other_stores": " · ".join('<a href="%s" rel="noopener">%s</a>' % (esc(s["url"]), esc(s["name"]))
                                   for s in cfg.get("other_stores", [])),
        "modified": esc(meta["modified"]),
    }
    body = fill(body, dict(values, install=fill(read(os.path.join(SITE, "templates", "install.html")), values)))
    values["content"] = body
    return fill(tpl, values)


def redirect_page(meta, cfg):
    """A short address (wuber.io/mage, named in the addon): a page with "redirect" in its meta block sends the reader straight on
    to that part of a guide ("guides/wuber-eats/#mages"). Not in the sitemap and not indexed; its one link works without the
    refresh, and the link check follows it like any other."""
    to = meta["redirect"]
    rel = rel_root(meta["path"]) + to
    return ('<!DOCTYPE html>\n<html lang="en-GB"><head><meta charset="utf-8"><title>%s</title>'
            '<meta name="description" content="%s"><meta name="robots" content="noindex">'
            '<link rel="canonical" href="%s"><meta http-equiv="refresh" content="0; url=%s"></head>'
            '<body><h1>%s</h1><p><a href="%s">%s</a></p></body></html>\n') % (
        html.escape(meta["title"]), html.escape(meta["description"]), html.escape(cfg["base_url"] + to.split("#")[0]),
        html.escape(rel), html.escape(meta["h1"]), html.escape(rel), html.escape(meta["link"]))


def changelog_page(cfg):
    rows = []
    toc = []
    notes = release_notes(cfg["version"] if cfg.get("preview") else None)
    oldest = notes[-1][0] if notes else cfg["version"]
    for v, h, src in notes:
        anchor = "v" + v.replace(".", "-")
        toc.append('<a href="#%s">%s</a>' % (anchor, v))
        if not h:
            h = '<p>The notes for this version are on <a href="%s/releases/tag/v%s" rel="noopener">its GitHub Release</a>.</p>' % (html.escape(cfg["github"], quote=True), html.escape(v, quote=True))
        rows.append('<section class="release reveal" id="%s"><h2>Wuber %s%s</h2>%s</section>' % (
            anchor, v, ' <span class="chip">current</span>' if v == cfg["version"] else "", h))
    body = ("<!--meta {}-->" + '<header class="page-head"><div class="wrap narrow">{{crumbs}}<p class="eyebrow">Changelog · every release</p><h1>Wuber changelog</h1>'
            '<p class="lede">Every released version of Wuber, newest first, in the words of its release notes. '
            'Built from the notes in the source repository each time the site is published.</p>'
            '<nav class="toc-row" aria-label="Versions">%s</nav></div></header>'
            '<div class="wrap narrow prose changelog">%s{{install}}</div>') % (" ".join(toc), "".join(rows))
    meta = {"path": "changelog/", "title": "Wuber changelog: every release of the WoW Forever summon addon",
            "description": "What changed in each Wuber release, from %s back to %s: new features, fixes and the notes for upgrading." % (cfg["version"], oldest),
            "crumb": "Changelog", "crumbs": [], "schema": [], "src": "docs", "modified": str(date.today())}
    meta["body"] = body[len("<!--meta {}-->"):]
    return meta


# ---------- checks ----------
class Scan(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.links, self.ids, self.h1, self.imgs, self.title, self.desc, self._t = [], set(), 0, [], "", "", False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "a" and "href" in a:
            self.links.append(a["href"])
        if tag in ("link", "script", "img", "source") and (a.get("href") or a.get("src")):
            if not (tag == "link" and a.get("rel") in ("canonical", "alternate")):
                self.links.append(a.get("href") or a.get("src"))
        if tag in ("img", "source") and a.get("srcset"):
            self.links += [p.strip().split(" ")[0] for p in a["srcset"].split(",")]
        if tag == "img":
            self.imgs.append(a)
        if tag == "h1":
            self.h1 += 1
        if tag == "title":
            self._t = True
        if tag == "meta" and a.get("name") == "description":
            self.desc = a.get("content", "")

    def handle_endtag(self, tag):
        if tag == "title":
            self._t = False

    def handle_data(self, data):
        if self._t:
            self.title += data


def check(out, cfg):
    problems, scans = [], {}
    base_path = urlparse(cfg["base_url"]).path
    for dirpath, _, files in os.walk(out):
        for f in files:
            if f.endswith(".html"):
                p = os.path.join(dirpath, f)
                s = Scan()
                s.feed(read(p))
                scans[p] = s
    titles, descs = {}, {}
    for p, s in scans.items():
        rel = os.path.relpath(p, out)
        if s.h1 != 1:
            problems.append("%s: %d <h1> (want 1)" % (rel, s.h1))
        if not s.title.strip() or not s.desc.strip():
            problems.append("%s: no title or meta description" % rel)
        elif len(html.unescape(s.title)) > 70 or len(html.unescape(s.desc)) > 160:  # search results cut them short
            problems.append("%s: title %d characters (max 70), description %d (max 160)"
                            % (rel, len(html.unescape(s.title)), len(html.unescape(s.desc))))
        titles.setdefault(s.title, []).append(rel)
        descs.setdefault(s.desc, []).append(rel)
        for img in s.imgs:
            if "alt" not in img or not img.get("width") or not img.get("height"):
                problems.append("%s: <img src=%s> needs alt, width and height" % (rel, img.get("src")))
        for href in s.links:
            u = urlparse(href)
            if u.scheme in ("http", "https", "mailto") or href.startswith("data:") or href.startswith("//"):
                continue
            path, frag = u.path, u.fragment
            if path.startswith("/"):
                if not path.startswith(base_path):
                    problems.append("%s: %s leaves the site's base path %s" % (rel, href, base_path))
                    continue
                target = os.path.join(out, path[len(base_path):])
            elif path:
                target = os.path.normpath(os.path.join(os.path.dirname(p), path))
            else:
                target = p
            if os.path.isdir(target):
                target = os.path.join(target, "index.html")
            if not os.path.exists(target):
                problems.append("%s: broken link %s" % (rel, href))
                continue
            if frag and target.endswith(".html"):
                t = scans.get(os.path.normpath(target))
                if t is not None and frag not in t.ids:
                    problems.append("%s: no #%s in %s" % (rel, frag, os.path.relpath(target, out)))
    for what, seen in (("title", titles), ("description", descs)):
        for k, v in seen.items():
            if len(v) > 1 and "404.html" not in v:
                problems.append("the same %s on %s" % (what, ", ".join(v)))
    return problems, len(scans)


def main(argv):
    out = os.path.join(ROOT, "_site")
    do_check = "--check" in argv
    cfg = json.loads(read(os.path.join(SITE, "site.json")))
    if "--out" in argv:
        out = os.path.abspath(argv[argv.index("--out") + 1])
    if "--base-url" in argv:
        cfg["base_url"] = argv[argv.index("--base-url") + 1]
    if not cfg["base_url"].endswith("/"):
        cfg["base_url"] += "/"
    m = re.search(r"^## Version:\s*(\S+)", read(os.path.join(ROOT, "Wuber", "Wuber.toc")), re.M)
    cfg["version"] = m.group(1) if m else "?"
    cfg["preview"] = "--preview" in argv  # only to look at the site before a release: the changelog shows the addon's own version without its tag
    if "--offline" in argv:
        cfg["downloads_count"] = f"{int(cfg.get('downloads_fallback') or 0):,}"
    else:
        cfg["downloads_count"] = fetch_downloads(cfg)
    if os.path.isdir(out):
        shutil.rmtree(out)
    shutil.copytree(os.path.join(SITE, "assets"), os.path.join(out, "assets"))
    tpl = read(os.path.join(SITE, "templates", "base.html"))
    pages = load_pages() + [changelog_page(cfg)]
    base = cfg["base_url"]
    base_path = urlparse(base).path
    sitemap = []
    for meta in pages:
        if meta["path"] == "404.html":
            write(os.path.join(out, "404.html"), render(meta, cfg, tpl, root=base_path))
            continue
        if meta.get("redirect"):
            write(os.path.join(out, meta["path"], "index.html"), redirect_page(meta, cfg))
            continue
        write(os.path.join(out, meta["path"], "index.html"), render(meta, cfg, tpl))
        if meta.get("sitemap", True) and "noindex" not in meta.get("robots", ""):
            sitemap.append((base + meta["path"], meta["modified"], meta.get("priority", "0.6")))
    sitemap.sort(key=lambda x: (x[0] != base, x[0]))
    write(os.path.join(out, "sitemap.xml"), '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n%s\n</urlset>\n' % "\n".join(
        "  <url><loc>%s</loc><lastmod>%s</lastmod><priority>%s</priority></url>" % (html.escape(u), d, pr) for u, d, pr in sitemap))
    write(os.path.join(out, "robots.txt"), "User-agent: *\nAllow: /\n\nSitemap: %ssitemap.xml\n" % base)
    llms = fill(read(os.path.join(SITE, "templates", "llms.txt")), {"base": base, "version": cfg["version"], "curseforge": cfg["curseforge"],
                                                                      "github": cfg["github"], "youtube": cfg["youtube"]})
    write(os.path.join(out, "llms.txt"), llms)
    write(os.path.join(out, ".nojekyll"), "")
    print("build-site: %d pages, version %s, base %s -> %s" % (len(sitemap) + 1, cfg["version"], base, out))
    if do_check:
        problems, n = check(out, cfg)
        for p in problems:
            print("  " + p)
        print("build-site check: %d pages, %d problems" % (n, len(problems)))
        return 1 if problems else 0
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
