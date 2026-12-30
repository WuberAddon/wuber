#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""tools/build-site.py: only Wuber's own releases reach the changelog and the download count; the video card is built only
with an id and loads nothing from YouTube.  python tools/test_build_site.py"""
import importlib.util
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("build_site", os.path.join(HERE, "build-site.py"))
bs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bs)

RELEASES = [
    {"tag_name": "v9.9.9", "body": "addon notes", "assets": [{"name": "Wuber-9.9.9.zip", "download_count": 20000}]},
    {"tag_name": "streamer-kit-v1.0.0", "body": "STREAMER KIT NOTES", "assets": [{"name": "Wuber-Streamer-Kit-1.0.0.zip", "download_count": 70000}]},
]


class Fake:
    def __init__(self, data):
        self.data = data

    def __enter__(self):
        return self

    def __exit__(self, *a):
        return False

    def read(self):
        return json.dumps(self.data).encode("utf-8")


ENV = {"GITHUB_TOKEN": "x", "GITHUB_REPOSITORY": "o/r"}


class Releases(unittest.TestCase):
    def test_changelog_leaves_out_other_tags(self):
        with mock.patch.dict(os.environ, ENV), mock.patch.object(bs.urllib.request, "urlopen", lambda *a, **k: Fake(RELEASES)), \
                mock.patch.object(bs, "git", lambda *a: "v9.9.9\nstreamer-kit-v1.0.0\n"):
            versions = [v for v, _, _ in bs.release_notes()]
            body = bs.changelog_page({"version": "9.9.9", "github": "https://example.invalid"})
        self.assertEqual(versions, ["9.9.9"])
        self.assertNotIn("streamer-kit", str(body))
        self.assertNotIn("STREAMER KIT NOTES", str(body))

    def test_download_count_leaves_out_other_tags(self):
        def http(url, headers=None, timeout=10):
            if "api.github.com" in url:
                return json.dumps(RELEASES)
            raise OSError("no network in this test")

        with mock.patch.dict(os.environ, ENV), mock.patch.object(bs, "_http_text", http):
            total = bs.fetch_downloads({"wago": "https://example.invalid", "downloads_fallback": 0, "wowup": ""})
        self.assertEqual(total, "20,000")


TEST_ID = "TEST_ID-000"  # not a real video


def build(**values):
    """The whole site built offline with these site.json values changed -> {page: html}; the builder's own link check must pass."""
    real = bs.read

    def read(path):
        text = real(path)
        return json.dumps(dict(json.loads(text), **values)) if os.path.basename(path) == "site.json" else text

    with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bs, "read", read), mock.patch.object(bs, "github_releases", dict), \
            mock.patch("builtins.print"):
        code = bs.main(["--offline", "--check", "--out", os.path.join(tmp, "site")])
        pages = {p: real(os.path.join(tmp, "site", *p.split("/"), "index.html"))
                 for p in ("guides/wuber-eats", "guides/mage-food-and-water", "privacy", "")}
    return code, pages


def video_data(page):
    blocks = [json.loads(b) for b in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S)]
    return [b for b in blocks if b["@type"] == "VideoObject"]


class Video(unittest.TestCase):
    def test_no_id_builds_nothing_about_a_video(self):
        code, pages = build(eats_video="", eats_video_date="", baller_video="", baller_video_date="", wuber_hour_video="", wuber_hour_video_date="")
        self.assertEqual(code, 0)
        for name, page in pages.items():
            for word in ('class="video', "#video", "youtube-nocookie", "VideoObject", "<!--if", "{{"):
                self.assertNotIn(word, page, name)

    def test_an_id_builds_the_card_the_link_and_the_data(self):
        code, pages = build(eats_video=TEST_ID, eats_video_date="2026-01-02")
        self.assertEqual(code, 0)  # every picture and the #video link exist
        guide = pages["guides/wuber-eats"]
        self.assertEqual(guide.count('id="video"'), 1)
        self.assertLess(guide.index('id="video"'), guide.index('<h2 id="where">'))
        self.assertIn('<a class="video-card" href="https://www.youtube.com/watch?v=%s"' % TEST_ID, guide)  # works without JavaScript
        self.assertIn("&amp;t=32s", guide)
        self.assertIn("guides/wuber-eats/#video", pages["guides/mage-food-and-water"])
        self.assertIn("youtube-nocookie.com", pages["privacy"])
        data = video_data(guide)
        self.assertEqual(len(data), 1)
        self.assertEqual((data[0]["duration"], data[0]["uploadDate"]), ("PT3M28S", "2026-01-02"))
        self.assertEqual(data[0]["embedUrl"], "https://www.youtube-nocookie.com/embed/" + TEST_ID)
        self.assertTrue(data[0]["name"] and data[0]["description"] and data[0]["thumbnailUrl"][0].startswith("https://wuber.io/"))

    def test_the_home_page_shows_the_baller_mode_video(self):
        code, pages = build(eats_video="", eats_video_date="", baller_video=TEST_ID, baller_video_date="2026-01-03")
        self.assertEqual(code, 0)
        home = pages[""]
        self.assertEqual(home.count('id="video"'), 1)
        self.assertLess(home.index('id="baller"'), home.index('id="video"'))
        self.assertLess(home.index('id="video"'), home.index('id="eats"'))
        self.assertNotIn("<iframe", home)
        self.assertIn("#baller", pages["privacy"])
        self.assertNotIn("guides/wuber-eats/#video", pages["privacy"])
        data = video_data(home)
        self.assertEqual(len(data), 1)
        self.assertEqual((data[0]["duration"], data[0]["uploadDate"]), ("PT2M59S", "2026-01-03"))

    def test_nothing_is_loaded_from_youtube_before_the_click(self):
        guide = build(eats_video=TEST_ID, eats_video_date="2026-01-02")[1]["guides/wuber-eats"]
        self.assertNotIn("<iframe", guide)
        loads = re.findall(r'<(?:link|script|img|source|iframe|video)\b[^>]*?\s(?:href|src|srcset)="([^"]+)"', guide)
        self.assertTrue(loads)
        self.assertEqual([u for u in loads if re.search(r"youtube|ytimg|google", u)], [])
        js = bs.read(os.path.join(bs.SITE, "assets", "site.js"))  # the one place that names the player is the click's function
        self.assertEqual(js.count("youtube-nocookie.com"), 1)
        self.assertLess(js.index("function playVideo("), js.index("youtube-nocookie.com"))

    def test_no_upload_date_no_search_data(self):
        code, pages = build(eats_video=TEST_ID, eats_video_date="")
        self.assertEqual(code, 0)
        self.assertIn('id="video"', pages["guides/wuber-eats"])
        self.assertEqual(video_data(pages["guides/wuber-eats"]), [])

    def test_a_wrong_id_or_date_stops_the_build(self):
        for values in ({"eats_video": "https://youtu.be/x"}, {"eats_video": TEST_ID, "eats_video_date": "17 Dec"}):
            with self.assertRaises(SystemExit):
                build(**values)


class ShortAddress(unittest.TestCase):
    """wuber.io/mage (the addon's Mage tip shows it): a page that sends the reader on to the Mage part of the Wuber Eats guide."""

    def test_mage_goes_to_the_mage_part_of_the_guide(self):
        real = bs.read
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bs, "github_releases", dict), mock.patch("builtins.print"):
            out = os.path.join(tmp, "site")
            code = bs.main(["--offline", "--check", "--out", out])
            page = real(os.path.join(out, "mage", "index.html"))
            sitemap = real(os.path.join(out, "sitemap.xml"))
            guide = real(os.path.join(out, "guides", "wuber-eats", "index.html"))
        self.assertEqual(code, 0, "the link check passes")
        self.assertIn('http-equiv="refresh" content="0; url=../guides/wuber-eats/#mages"', page)
        self.assertIn('href="../guides/wuber-eats/#mages"', page)
        self.assertIn('name="robots" content="noindex"', page)
        self.assertNotIn("/mage/", sitemap)
        self.assertIn('id="mages"', guide)
        self.assertIn("t=111s", guide)
        self.assertNotIn("free", page.lower())


class SitemapExclusion(unittest.TestCase):
    """Pages marked sitemap: false or robots: noindex still build and pass --check, but stay out of sitemap.xml."""

    def test_noindex_and_sitemap_false_are_omitted_from_sitemap(self):
        real_read = bs.read
        real_load = bs.load_pages

        def fake_load():
            pages = real_load()
            pages.append({
                "path": "test-hidden/",
                "title": "Hidden test page for sitemap exclusion check",
                "description": "A temporary page with sitemap set to false and robots set to noindex.",
                "crumb": "Hidden test",
                "crumbs": [],
                "schema": [],
                "robots": "noindex,nofollow",
                "sitemap": False,
                "src": "docs",
                "body": "<header class=\"page-head\"><div class=\"wrap\"><h1>Hidden test page</h1></div></header>",
            })
            return pages

        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bs, "load_pages", fake_load), \
                mock.patch.object(bs, "github_releases", dict), mock.patch("builtins.print"):
            out = os.path.join(tmp, "site")
            code = bs.main(["--offline", "--check", "--out", out])
            hidden = real_read(os.path.join(out, "test-hidden", "index.html"))
            sitemap = real_read(os.path.join(out, "sitemap.xml"))
        self.assertEqual(code, 0, "hidden page builds and passes --check")
        self.assertIn('<meta name="robots" content="noindex,nofollow">', hidden)
        self.assertNotIn("/test-hidden/", sitemap)
        self.assertIn("/addons/", sitemap)


class AddonPages(unittest.TestCase):
    """The small-addon pages and the Our addons hub: every picture is a real file with a size and loads at once,
    every card says the same thing and points at the addon's own CurseForge page, unpublished addons stay hidden."""

    ROOT = os.path.dirname(HERE)
    PAGES = os.path.join(ROOT, "site", "pages")
    HIDDEN = ("pipe-down", "punch-line")
    CF = "https://www.curseforge.com/wow/addons/"

    def pages(self):
        folder = os.path.join(self.PAGES, "addons")
        out = {n[:-5]: open(os.path.join(folder, n), encoding="utf-8").read() for n in sorted(os.listdir(folder)) if n.endswith(".html")}
        out["(hub)"] = open(os.path.join(self.PAGES, "addons.html"), encoding="utf-8").read()
        return out

    def test_every_picture_exists_has_a_size_and_is_not_lazy(self):
        for name, page in self.pages().items():
            for tag in re.findall(r"<img\b[^>]*>", page):
                src = re.search(r'src="\{\{root\}\}([^"]+)"', tag)
                self.assertTrue(src, name + ": img without a site-relative src: " + tag)
                self.assertTrue(os.path.isfile(os.path.join(self.ROOT, "site", src.group(1))), name + ": missing file " + src.group(1))
                self.assertRegex(tag, r'width="\d+"', name + ": no width on " + src.group(1))
                self.assertRegex(tag, r'height="\d+"', name + ": no height on " + src.group(1))
                self.assertNotIn('loading="lazy"', tag, name + ": lazy picture never loads in a full-page capture: " + src.group(1))
                self.assertNotIn('decoding="async"', tag, name + ": async decoding leaves off-screen pictures blank in a full-page capture: " + src.group(1))

    def test_curseforge_buttons_use_one_wording_and_real_project_pages(self):
        for name, page in self.pages().items():
            if name in self.HIDDEN:
                continue
            self.assertNotIn("Find on CurseForge", page, name)
            self.assertNotIn("/members/", page, name + ": a profile link instead of the project page")
            links = re.findall(r'<a [^>]*href="(https://www\.curseforge\.com/[^"]*)"[^>]*>([^<]*)</a>', page)
            self.assertTrue(links, name + ": no CurseForge button")
            for url, label in links:
                self.assertRegex(url, r"^" + re.escape(self.CF) + r"[a-z0-9-]+$", name)
                self.assertEqual(label, "Get it on CurseForge", name)
        hub = self.pages()["(hub)"]
        self.assertEqual(len(re.findall(r'>Get it on CurseForge<', hub)), 12, "Wuber and 11 small addons")

    def test_unpublished_addons_stay_hidden(self):
        pages = self.pages()
        for hidden in self.HIDDEN:
            self.assertIn('"robots":"noindex,nofollow"', pages[hidden])
            self.assertIn('"sitemap":false', pages[hidden])
            self.assertNotIn(self.CF, pages[hidden], hidden + " is not on CurseForge yet")
            for other, page in pages.items():
                if other != hidden:
                    self.assertNotIn("addons/" + hidden + "/", page, other + " links to " + hidden)
        base = open(os.path.join(self.ROOT, "site", "templates", "base.html"), encoding="utf-8").read()
        site = open(os.path.join(self.ROOT, "site", "site.json"), encoding="utf-8").read()
        for hidden in self.HIDDEN:
            self.assertNotIn(hidden, base)
            self.assertNotIn(hidden, site)

    def test_no_player_facing_slips(self):
        for name, page in self.pages().items():
            text = re.sub(r"<!--meta.*?-->", "", page, flags=re.S)
            text = re.sub(r"<[^>]+>", " ", text).lower()
            for bad in ("free", "vip", "reward", ".lua", ".md", "pull request", "claude", "gemini", "google"):
                self.assertNotRegex(text, r"\b" + re.escape(bad), name + ": " + bad)


class CurseForgeCount(unittest.TestCase):
    """fetch_downloads with fake answers: the official API, cfwidget, and both failing (the live number stays)."""
    CFG = {"wago": "https://example.invalid", "base_url": "https://site.invalid/", "downloads_fallback": 1000, "wowup": ""}
    LIVE = '<a aria-label="70,000 Downloads across CurseForge, Wago Addons, WowUp and GitHub Releases">'

    def run_with(self, answers, key="k-secret"):
        seen = []

        def http(url, headers=None, timeout=10):
            seen.append((url, headers or {}))
            for part, ans in answers.items():
                if part in url:
                    if isinstance(ans, Exception):
                        raise ans
                    return ans
            raise OSError("no network in this test")

        env = {"GITHUB_TOKEN": "x", "GITHUB_REPOSITORY": "o/r"}
        if key:
            env["CF_API_KEY"] = key
        with mock.patch.dict(os.environ, env, clear=False), mock.patch.object(bs, "_http_text", http), \
                mock.patch("builtins.print") as pr:
            total = bs.fetch_downloads(dict(self.CFG))
        logged = " ".join(str(c.args[0]) for c in pr.call_args_list if c.args)
        return total, seen, logged

    def test_official_api_answers(self):
        total, seen, logged = self.run_with({"api.curseforge.com": json.dumps({"data": {"downloadCount": 82194}}),
                                             "site.invalid": self.LIVE})
        self.assertEqual(total, "82,194")
        official = [h for u, h in seen if "api.curseforge.com" in u]
        self.assertEqual(official[0]["x-api-key"], "k-secret")
        self.assertFalse([u for u, _ in seen if "cfwidget" in u])  # the second try is not needed
        self.assertIn("official API", logged)
        self.assertNotIn("k-secret", logged)

    def test_official_fails_cfwidget_answers(self):
        total, seen, logged = self.run_with({"api.curseforge.com": OSError("boom k-secret"),
                                             "cfwidget": json.dumps({"downloads": {"total": 75000}}),
                                             "site.invalid": self.LIVE})
        self.assertEqual(total, "75,000")
        self.assertIn("cfwidget", logged)
        self.assertNotIn("k-secret", logged)

    def test_no_key_goes_straight_to_cfwidget(self):
        with mock.patch.dict(os.environ, {}, clear=False):
            os.environ.pop("CF_API_KEY", None)
            total, seen, logged = self.run_with({"cfwidget": json.dumps({"downloads": {"total": 65000}})}, key="")
        self.assertEqual(total, "65,000")
        self.assertFalse([u for u, _ in seen if "api.curseforge.com" in u])

    def test_both_fail_keeps_the_last_good_total(self):
        total, _, logged = self.run_with({"api.curseforge.com": OSError("down"), "cfwidget": OSError("down"),
                                          "site.invalid": self.LIVE})
        self.assertEqual(total, "70,000")  # the number already on the live page, never lower
        self.assertNotIn("k-secret", logged)

    def test_all_fail_uses_the_fallback(self):
        total, _, _ = self.run_with({"api.curseforge.com": OSError("down"), "cfwidget": OSError("down")})
        self.assertEqual(total, "1,000")

    def test_a_lower_new_total_never_wins(self):
        total, _, _ = self.run_with({"api.curseforge.com": json.dumps({"data": {"downloadCount": 500}}),
                                     "site.invalid": self.LIVE})
        self.assertEqual(total, "70,000")


class GrowingCounts(unittest.TestCase):
    """Public 'Wuber is growing' card on home and Helper pages: uses only already-published download totals and
    the 16 public Helper list JSONs, degrades cleanly offline, preserves privacy promises and honest wording."""

    ROOT = os.path.dirname(HERE)

    def build_pages(self, downloads_fallback=62194):
        real = bs.read

        def fake_read(path):
            text = real(path)
            if os.path.basename(path) == "site.json":
                return json.dumps(dict(json.loads(text), downloads_fallback=downloads_fallback))
            return text

        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(bs, "read", fake_read), \
                mock.patch.object(bs, "github_releases", dict), mock.patch("builtins.print"):
            out = os.path.join(tmp, "site")
            code = bs.main(["--offline", "--check", "--out", out])
            pages = {
                "home": real(os.path.join(out, "index.html")),
                "helper": real(os.path.join(out, "helper", "index.html")),
                "privacy": real(os.path.join(out, "privacy", "index.html")),
                "helper_privacy": real(os.path.join(out, "privacy", "helper", "index.html")),
            }
        return code, pages

    def test_home_and_helper_render_growing_card_with_offline_fallback(self):
        code, pages = self.build_pages(downloads_fallback=73456)
        self.assertEqual(code, 0)

        for name in ("home", "helper"):
            page = pages[name]
            self.assertIn('id="growing"', page, name)
            self.assertIn("Wuber is growing", page, name)
            self.assertIn("73,456", page, name)
            self.assertIn("assets/helper/counts.js", page, name)
            # Live Helper tiles start hidden so offline / no-JS visitors never see broken zeros.
            self.assertIn("data-growing-live hidden", page, name)
            self.assertIn('data-growing-count="drivers"', page, name)
            self.assertIn('data-growing-count="clickers"', page, name)
            self.assertIn('data-growing-count="riders"', page, name)
            self.assertIn("data-growing-status", page, name)
            self.assertIn("data-growing-fallback", page, name)
            self.assertIn("<noscript>", page, name)
            self.assertNotIn("{{", page, name)

        self.assertIn('href="./helper/#growing"', pages["home"])
        self.assertIn('id="helper-counts"', pages["helper"])
        self.assertIn('href="#sends"', pages["helper"])
        self.assertIn('href="../privacy/helper/#public"', pages["helper"])

    def test_honest_wording_and_privacy_promises_intact(self):
        code, pages = self.build_pages()
        self.assertEqual(code, 0)

        # Existing privacy promises stay 100% intact.
        self.assertIn("Wuber has no server and sends nothing outside the game.", pages["privacy"])
        self.assertIn("sets no cookies, runs no analytics or tracking", pages["privacy"])
        self.assertIn("rides, prices, chat", pages["helper_privacy"])
        self.assertIn("never leave your PC", pages["helper_privacy"])
        self.assertIn("gold, rides, prices, chat", pages["helper"])
        self.assertIn("never leave your PC", pages["helper"])

        # Inspect only the #growing card text on home and helper pages.
        for name in ("home", "helper"):
            m = re.search(r'<section[^>]*id="growing".*?</section>', pages[name], re.S)
            self.assertIsNotNone(m, name + ": missing #growing section")
            plain = re.sub(r"<[^>]+>", " ", m.group(0))
            plain_lo = plain.lower()
            self.assertIn('before wuber', plain_lo, name + ": explicit no-baseline disclaimer required")
            self.assertNotIn("!", plain, name + ": no exclamation marks in body text")
            for bad in ("free", "summons per hour", "summons/hour", "summons an hour", "vip", "reward", ".lua", ".py", "pull request", "claude", "gemini"):
                self.assertNotRegex(plain_lo, r"\b" + re.escape(bad), name + ": forbidden wording: " + bad)

    def test_css_supports_hidden_tiles_and_reduced_motion(self):
        css = bs.read(os.path.join(bs.SITE, "assets", "site.css"))
        marker = "/* Wuber is growing:"
        self.assertIn(marker, css)
        self.assertIn(".growing-card", css)
        self.assertIn("[data-growing-live][hidden]", css)
        self.assertIn(".growing-fallback[hidden]", css)
        self.assertIn("prefers-reduced-motion:reduce", css)
        grow_css = css[css.index(marker):]
        self.assertNotIn("animation:", grow_css)
        self.assertNotIn("@keyframes", grow_css)
        self.assertNotIn("transition:", grow_css)
        self.assertNotRegex(grow_css, r"(?<!-)transform:")

    def test_counts_js_runtime_via_node(self):
        node = shutil.which("node")
        if not node:
            self.skipTest("node not installed")
        res = subprocess.run(
            [node, os.path.join(HERE, "test_helper_counts.js")],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(res.returncode, 0, res.stdout + res.stderr)


class SiteTemplateAndAssets(unittest.TestCase):
    """Template escaping, WowUp hub lookup checks, policy meta tags, takeoff form state and video id checks."""

    def _run_wowup_lookup(self, addons):
        default_url = "https://wowup.io/addons/search?q=wuber"
        cfg = {
            "wago": "https://example.invalid",
            "base_url": "https://site.invalid/",
            "downloads_fallback": 1000,
            "wowup": default_url,
            "other_stores": [{"name": "WowUp", "url": default_url}],
        }

        def http(url, headers=None, timeout=10):
            if "hub.wowup.io" in url:
                return json.dumps({"addons": addons})
            raise OSError("no network in this test")

        with mock.patch.dict(os.environ, ENV), mock.patch.object(bs, "_http_text", http), mock.patch("builtins.print"):
            bs.fetch_downloads(cfg)
        return cfg

    def test_wowup_lookup_requires_exact_repo_and_plain_id(self):
        default_url = "https://wowup.io/addons/search?q=wuber"

        cfg_wrong_host = self._run_wowup_lookup([
            {"repository": "https://example.invalid/wuberaddon/wuber", "id": "12345"},
        ])
        self.assertEqual(cfg_wrong_host["wowup"], default_url)

        cfg_bad_id = self._run_wowup_lookup([
            {"repository": "https://github.com/WuberAddon/wuber", "id": '123" data-x="1'},
        ])
        self.assertEqual(cfg_bad_id["wowup"], default_url)

        cfg_good = self._run_wowup_lookup([
            {"repository": "https://github.com/WuberAddon/wuber.git/", "id": 98765},
        ])
        self.assertEqual(cfg_good["wowup"], "https://wowup.io/addons/98765")
        self.assertEqual(cfg_good["other_stores"][0]["url"], "https://wowup.io/addons/98765")

    def test_render_escapes_template_urls(self):
        cfg = json.loads(bs.read(os.path.join(bs.SITE, "site.json")))
        cfg["version"] = "2.9.9"
        cfg["wowup"] = 'https://wowup.io/addons/search?q=a&b="c"'
        cfg["curseforge"] = 'https://www.curseforge.com/wow/addons/wuber?a=1&b="2"'
        tpl = bs.read(os.path.join(bs.SITE, "templates", "base.html"))
        meta = {
            "path": "test/",
            "title": "Test page",
            "description": "Test description",
            "crumb": "Test",
            "crumbs": [],
            "schema": [],
            "src": "docs",
            "modified": "2026-01-01",
            "body": "<h1>Test</h1>",
        }
        out = bs.render(meta, cfg, tpl)
        self.assertIn('href="https://wowup.io/addons/search?q=a&amp;b=&quot;c&quot;"', out)
        self.assertIn('href="https://www.curseforge.com/wow/addons/wuber?a=1&amp;b=&quot;2&quot;"', out)
        self.assertNotIn('b="c"', out)
        self.assertNotIn('b="2"', out)

    def test_base_template_has_policy_meta_and_no_inline_scripts(self):
        base = bs.read(os.path.join(bs.SITE, "templates", "base.html"))
        self.assertIn('<meta name="referrer" content="strict-origin-when-cross-origin">', base)
        m = re.search(r'<meta\s+http-equiv="Content-Security-Policy"\s+content="([^"]+)"', base)
        self.assertIsNotNone(m, "base.html should include a Content-Security-Policy meta tag")
        csp = m.group(1)
        for part in (
            "default-src 'self'",
            "script-src 'self'",
            "connect-src 'self' https://helper.wuber.io",
            "frame-src {{frame_src}}",
        ):
            self.assertIn(part, csp)
        # Render checks: pages without a video use frame-src 'none'; pages with a video allow youtube-nocookie.com
        cfg = json.loads(bs.read(os.path.join(bs.SITE, "site.json")))
        cfg["version"] = "2.9.9"
        cfg["eats_video"] = TEST_ID
        meta_plain = {
            "path": "plain/", "title": "Plain", "description": "Plain", "crumb": "Plain",
            "crumbs": [], "schema": [], "src": "docs", "modified": "2026-01-01", "body": "<h1>Plain</h1>",
        }
        meta_video = dict(meta_plain, path="vid/", video={
            "key": "eats_video", "image": "eats-video", "title": "T", "alt": "A", "length": "1:00", "description": "D",
        })
        self.assertIn("frame-src 'none'", bs.render(meta_plain, cfg, base))
        self.assertIn("frame-src https://www.youtube-nocookie.com", bs.render(meta_video, cfg, base))
        # No executable inline <script> tags in templates or pages
        for rel in ("templates/base.html", "pages/guides/accept-less-gold.html"):
            text = bs.read(os.path.join(bs.SITE, *rel.split("/")))
            for tag in re.findall(r"<script\b[^>]*>", text, re.I):
                if 'type="application/' in tag:
                    continue
                self.assertIn("src=", tag, rel + " has an inline script tag: " + tag)

    def test_takeoff_button_starts_disabled_and_script_enables_it(self):
        page = bs.read(os.path.join(bs.SITE, "pages", "helper-privacy.html"))
        m = re.search(r'<form\s+id="takeoff-form"[^>]*>.*?</form>', page, re.S)
        self.assertIsNotNone(m)
        btn = re.search(r'<button\b[^>]*type="submit"[^>]*>', m.group(0))
        self.assertIsNotNone(btn)
        self.assertRegex(btn.group(0), r"\bdisabled\b")
        js = bs.read(os.path.join(bs.SITE, "assets", "helper", "takeoff.js"))
        self.assertIn("submitBtn.disabled = false", js)
        # Ensure takeoff.js enables the button on load (outside the submit handler's finally/then block)
        before_submit = js[:js.index('form.addEventListener("submit"')]
        after_handler = js[js.rindex("});"):]
        self.assertTrue(
            "submitBtn.disabled = false" in before_submit or "submitBtn.disabled = false" in after_handler,
            "takeoff.js must enable the submit button when the script loads",
        )

    def test_takeoff_form_and_privacy_page_say_what_the_service_does(self):
        js = bs.read(os.path.join(bs.SITE, "assets", "helper", "takeoff.js"))
        self.assertRegex(js, r"data\.removed === false \? MSG_NOT_LISTED : MSG_DONE")
        page = bs.read(os.path.join(bs.SITE, "pages", "helper-privacy.html"))
        self.assertNotIn("in-memory", page)
        self.assertIn("never your network address itself", page)
        self.assertIn("At most 5 tries an hour and 10 a day.", page)
        self.assertIn("or tomorrow after 10 tries in one day.", js)
        self.assertIn("it puts the name back at its next upload", page)
        self.assertIn("no other Helper can list the name for 7 days", page)

    def test_bug_page_asks_for_nothing_personal_and_works_with_labels(self):
        page = bs.read(os.path.join(bs.SITE, "pages", "bug.html"))
        form = re.search(r'<form\s+id="bug-form"[^>]*>.*?</form>', page, re.S).group(0)
        self.assertEqual(re.findall(r'<(?:input|select|textarea)\b[^>]*\bid="([^"]+)"', form), ["bug-report", "bug-note"])
        self.assertNotRegex(form, r"<(?:input|select)\b|\baction=")
        for box in ("bug-report", "bug-note"):
            self.assertIn('<label for="%s">' % box, form)
        # without its script the page must not look as if it could send
        self.assertRegex(form, r'<button\b[^>]*id="bug-send"[^>]*\bdisabled\b')
        self.assertIn('id="bug-error" class="bug-error" role="alert"', form)
        # the one other way stands outside the form, so it is there before and after sending
        self.assertIn('href="{{github}}/issues"', page[page.index('id="bug-done"'):])

    def test_bug_script_and_page_match_the_service(self):
        js = bs.read(os.path.join(bs.SITE, "assets", "bug.js"))
        base = bs.read(os.path.join(bs.SITE, "templates", "base.html"))
        host = re.search(r'ENDPOINT = "(https://[^/"]+)/v1/bug"', js).group(1)
        self.assertRegex(base, r"connect-src [^;]*" + re.escape(host))
        self.assertIn("MAX_REPORT = 150000", js)  # service: MAX_REPORT_CHARS
        page = bs.read(os.path.join(bs.SITE, "pages", "bug.html"))
        self.assertIn('id="bug-note" rows="2" maxlength="1000"', page)  # service: MAX_NOTE_CHARS
        self.assertNotRegex(js, r"innerHTML|insertAdjacentHTML|document\.write|localStorage|cookie")
        # what a player wrote is cleared only after the service has it
        self.assertEqual(js.count('report.value = note.value = ""'), 1)
        self.assertLess(js.index("data.ok === true"), js.index('report.value = note.value = ""'))

    def test_privacy_page_says_what_happens_to_a_bug_report(self):
        page = bs.read(os.path.join(bs.SITE, "pages", "privacy.html"))
        part = page[page.index('<h2 id="bug">'):page.index('<h2 id="website">')]
        for words in ("Only we can read it", "delete it after 60 days", "private Discord channel", "never kept with a report"):
            self.assertIn(words, part)
        self.assertIn("privacy/#bug", bs.read(os.path.join(bs.SITE, "pages", "bug.html")))

    def test_pioneer_page_asks_for_the_claim_only_and_says_the_name_is_public(self):
        page = bs.read(os.path.join(bs.SITE, "pages", "pioneer.html"))
        form = re.search(r'<form\s+id="pio-form"[^>]*>.*?</form>', page, re.S).group(0)
        self.assertEqual(re.findall(r'<(?:input|select|textarea)\b[^>]*\bid="([^"]+)"', form), ["pio-claim"])
        self.assertNotRegex(form, r"<(?:input|select)\b|\baction=")
        self.assertIn('<label for="pio-claim">', form)
        self.assertRegex(form, r'<button\b[^>]*id="pio-send"[^>]*\bdisabled\b')
        # said before the button, not after it
        self.assertLess(form.index("will be on Wuber's public Pioneer list"), form.index('id="pio-send"'))
        self.assertNotRegex(page, r"(?i)discord|e-mail")

    def test_pioneer_script_matches_the_service_and_the_addon(self):
        js = bs.read(os.path.join(bs.SITE, "assets", "pioneer.js"))
        base = bs.read(os.path.join(bs.SITE, "templates", "base.html"))
        host = re.search(r'ENDPOINT = "(https://[^/"]+)/v1/pioneer"', js).group(1)
        self.assertRegex(base, r"connect-src [^;]*" + re.escape(host))
        self.assertIn("MAX_CLAIM = 1000;", js)  # service: MAX_CLAIM_CHARS
        self.assertNotRegex(js, r"innerHTML|insertAdjacentHTML|document\.write|localStorage|cookie")
        self.assertIn("\"You're Pioneer #\" + data.no", js)
        known = re.search(r"KNOWN = /\^\\s\*(Wuber Pioneer claim )", js).group(1)
        root = os.path.dirname(bs.SITE)
        self.assertIn('"' + known + '1"', bs.read(os.path.join(root, "Wuber", "Drive", "Rank.lua")))
        self.assertIn('Bug.CLAIM_PAGE = "wuber.io/pioneer"', bs.read(os.path.join(root, "Wuber", "UI", "Bug.lua")))

    def test_privacy_page_says_what_happens_to_a_pioneer_claim(self):
        page = bs.read(os.path.join(bs.SITE, "pages", "privacy.html"))
        part = page[page.index('<h2 id="pioneer">'):page.index('<h2 id="website">')]
        for words in ("name, realm type and Pioneer number are then public", "confirmed summons", "first driving day", "never kept with your claim", "off the list"):
            self.assertIn(words, part)
        self.assertIn("privacy/#pioneer", bs.read(os.path.join(bs.SITE, "pages", "pioneer.html")))

    def test_jsonld_escapes_closing_tag_sequence(self):
        cfg = json.loads(bs.read(os.path.join(bs.SITE, "site.json")))
        cfg["version"] = "2.9.9"
        meta = {
            "path": "test/",
            "h1": "Guide </script><p>tail</p>",
            "description": "Desc </script>",
            "schema": ["article"],
            "modified": "2026-01-01",
            "body": "",
        }
        out = bs.jsonld(meta, cfg, "https://wuber.io/test/")
        blocks = re.findall(r'<script type="application/ld\+json">(.*?)</script>', out, re.S)
        self.assertEqual(len(blocks), 1)
        self.assertNotIn("</", blocks[0])
        self.assertIn(r"<\/script>", blocks[0])
        parsed = json.loads(blocks[0])
        self.assertEqual(parsed["headline"], "Guide </script><p>tail</p>")

    def test_play_video_checks_video_id_format(self):
        js = bs.read(os.path.join(bs.SITE, "assets", "site.js"))
        start = js.index("function playVideo(")
        end = js.index("d.addEventListener(\"click\"", start)
        body = js[start:end]
        self.assertIn("/^[A-Za-z0-9_-]{11}$/.test(", body)
        self.assertLess(body.index("/^[A-Za-z0-9_-]{11}$/.test("), body.index("youtube-nocookie.com"))


TEST_ID = "TEST_ID-000"  # not a real video


if __name__ == "__main__":
    unittest.main()
