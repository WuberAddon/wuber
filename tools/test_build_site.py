#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""tools/build-site.py: only Wuber's own releases reach the changelog and the download count.  python tools/test_build_site.py"""
import importlib.util
import json
import os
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


if __name__ == "__main__":
    unittest.main()
