#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""tools/build-site.py: only Wuber's own releases reach the changelog and the download count; the video card is built only
with an id and loads nothing from YouTube.  python tools/test_build_site.py"""
import importlib.util
import json
import os
import re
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
                 for p in ("guides/wuber-eats", "guides/mage-food-and-water", "privacy")}
    return code, pages


def video_data(page):
    blocks = [json.loads(b) for b in re.findall(r'<script type="application/ld\+json">(.*?)</script>', page, re.S)]
    return [b for b in blocks if b["@type"] == "VideoObject"]


class Video(unittest.TestCase):
    def test_no_id_builds_nothing_about_a_video(self):
        code, pages = build(eats_video="", eats_video_date="")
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


if __name__ == "__main__":
    unittest.main()
