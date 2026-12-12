import os, subprocess, sys, tempfile, unittest, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(HERE, "test-build.py")
TOC = "## Interface: 16001\n## Title: Wuber\n## Version: 2.6.4\n## X-License: GPL-3.0-only\nCore\\Base.lua\n"


def run(*args):
    return subprocess.run([sys.executable, TOOL, *args], capture_output=True, text=True)


def folder(toc=TOC, crlf=False):
    d = tempfile.mkdtemp()
    with open(os.path.join(d, "Wuber.toc"), "wb") as f:
        f.write((toc.replace("\n", "\r\n") if crlf else toc).encode())
    return d


def toc_of(d):
    with open(os.path.join(d, "Wuber.toc"), "rb") as f:
        return f.read().decode()


class Marker(unittest.TestCase):
    def test_mark_adds_one_line_after_version_and_nothing_else(self):
        d = folder()
        self.assertEqual(run("mark", d).returncode, 0)
        self.assertEqual(toc_of(d), TOC.replace("## Version: 2.6.4\n", "## Version: 2.6.4\n## X-Wuber-Test-Build: 1\n"))

    def test_mark_twice_is_one_line(self):
        d = folder()
        run("mark", d)
        run("mark", d)
        self.assertEqual(toc_of(d).count("X-Wuber-Test-Build"), 1)

    def test_unmark_restores_the_toc(self):
        d = folder()
        run("mark", d)
        run("unmark", d)
        self.assertEqual(toc_of(d), TOC)

    def test_crlf_toc_keeps_its_line_ends(self):
        d = folder(crlf=True)
        run("mark", d)
        t = toc_of(d)
        self.assertIn("## X-Wuber-Test-Build: 1\r\n", t)
        self.assertNotIn("\n\n", t.replace("\r\n", ""))

    def test_check_folder_and_zip(self):
        d = folder()
        self.assertEqual(run("check", d).returncode, 0)
        run("mark", d)
        r = run("check", d)
        self.assertEqual(r.returncode, 1)
        self.assertIn("MARKED", r.stdout)
        z = os.path.join(tempfile.mkdtemp(), "w.zip")
        with zipfile.ZipFile(z, "w") as f:
            f.writestr("Wuber/Wuber.toc", TOC)
        self.assertEqual(run("check", z).returncode, 0)
        with zipfile.ZipFile(z, "w") as f:
            f.writestr("Wuber/Wuber.toc", toc_of(d))
        self.assertEqual(run("check", z).returncode, 1)

    def test_the_repo_toc_is_unmarked(self):
        self.assertEqual(run("check", os.path.join(HERE, "..", "Wuber")).returncode, 0)


if __name__ == "__main__":
    unittest.main()
