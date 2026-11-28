"""Tests for tools/license-check.py.  python tools/test_license_check.py"""
import importlib.util
import os
import shutil
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
spec = importlib.util.spec_from_file_location("license_check", os.path.join(HERE, "license-check.py"))
LC = importlib.util.module_from_spec(spec)
spec.loader.exec_module(LC)


def copy(rel_files, dest):
    for rel in rel_files:
        d = os.path.join(dest, rel)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        shutil.copy(os.path.join(ROOT, rel), d)


FILES = ["LICENSE", "Wuber/LICENSE", "NOTICE", "README.md", "Wuber/Wuber.toc", "lab/WuberLab/WuberLab.toc"]


class LicenceCheck(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        copy(FILES, self.d)

    def tearDown(self):
        shutil.rmtree(self.d, ignore_errors=True)

    def write(self, rel, text):
        with open(os.path.join(self.d, rel), "w", encoding="utf-8") as f:
            f.write(text)

    def test_this_repository_is_clean(self):
        self.assertEqual(LC.check(ROOT), [])

    def test_mit_licence_file_fails(self):
        self.write("LICENSE", "MIT License\n\nCopyright (c) 2026 Someone\n")
        self.assertTrue(any(b.startswith("LICENSE:") for b in LC.check(self.d)))

    def test_shipped_copy_must_match(self):
        self.write("Wuber/LICENSE", "GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007\nEND OF TERMS AND CONDITIONS\n")
        self.assertTrue(any("differs" in b for b in LC.check(self.d)))

    def test_toc_saying_mit_fails(self):
        with open(os.path.join(self.d, "Wuber/Wuber.toc"), encoding="utf-8") as f:
            t = f.read()
        self.write("Wuber/Wuber.toc", t.replace("## X-License: GPL-3.0-only", "## X-License: MIT"))
        bad = LC.check(self.d)
        self.assertTrue(any("still says MIT" in b for b in bad))
        self.assertTrue(any("no '## X-License" in b for b in bad))

    def test_missing_toc_field_fails(self):
        self.write("lab/WuberLab/WuberLab.toc", "## Title: WuberLab\n")
        self.assertTrue(any("WuberLab.toc" in b for b in LC.check(self.d)))


if __name__ == "__main__":
    unittest.main()
