"""Tests for tools/vig-issue.py. Every key is made in a new temporary folder and thrown away.
    python tools/test_vig_issue.py
"""
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TOOL = os.path.join(HERE, "vig-issue.py")
spec = importlib.util.spec_from_file_location("vig_issue", TOOL)
V = importlib.util.module_from_spec(spec)
spec.loader.exec_module(V)


def run(*args):
    r = subprocess.run([sys.executable, TOOL, *args], capture_output=True, text=True, encoding="utf-8", env=dict(os.environ, PYTHONIOENCODING="utf-8"))
    return r.returncode, r.stdout, r.stderr


def put(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


class Tool(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        cls.key = os.path.join(cls.tmp, "key.json")
        cls.code, cls.out, cls.err = run("new-key", "--out", cls.key)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def private(self):
        with open(self.key, encoding="ascii") as f:
            k = json.load(f)
        return k, [k["p"], k["q"], "%x" % V.read_key(self.key)[1]]

    def test_new_key_prints_only_the_public_number(self):
        k, private = self.private()
        self.assertEqual((self.code, self.err), (0, ""))
        self.assertEqual(self.out, k["n"] + "\n")
        n, p, q = (int(k[x], 16) for x in "npq")
        self.assertEqual(p * q, n)
        self.assertEqual(n.bit_length(), 1024)
        self.assertTrue(V.is_prime(p) and V.is_prime(q))
        self.assertNotEqual(p % 3, 1)
        self.assertNotEqual(q % 3, 1)
        for x in private:
            self.assertNotIn(x, self.out)

    def test_a_key_file_is_never_written_over(self):
        with open(self.key, "rb") as f:
            before = f.read()
        code, out, err = run("new-key", "--out", self.key)
        self.assertEqual((code, out), (1, ""))
        self.assertIn("never written over", err)
        with open(self.key, "rb") as f:
            self.assertEqual(f.read(), before)

    def test_no_key_inside_a_git_work_tree(self):
        for mark in ("folder", "file"):  # (a linked work tree has a .git file)
            top = os.path.join(self.tmp, "tree-" + mark)
            deep = os.path.join(top, "a", "b")
            os.makedirs(deep)
            if mark == "folder":
                os.makedirs(os.path.join(top, ".git"))
            else:
                put(os.path.join(top, ".git"), "gitdir: elsewhere\n")
            for folder in (top, deep):
                code, out, err = run("new-key", "--out", os.path.join(folder, "k.json"))
                self.assertEqual((code, out), (1, ""))
                self.assertIn("git work tree", err)
                self.assertFalse(os.path.exists(os.path.join(folder, "k.json")))
        self.assertTrue(V.in_work_tree(os.path.join(ROOT, "k.json")))

    def test_issue_prints_one_proof_and_check_agrees(self):
        k, private = self.private()
        for serial, name, world in ((1, "Ana Smith", "EU-PvE"), (999999, "\u00c9lodie M\u00fcller", "US-HC"), (42, "E\u0301lodie Mu\u0308ller", "EU-RPPvP")):
            code, out, err = run("issue", "--key", self.key, "--serial", str(serial), "--world", world, "--name", name)
            self.assertEqual(code, 0, err)
            self.assertRegex(out, r"\A%d\.[A-Za-z0-9_-]{171}\n\Z" % serial)
            self.assertEqual("accents" in err, not name.isascii())
            for x in private:
                self.assertNotIn(x, out + err)
            for who, where, good in ((name, world, True), (name.upper() if name.isascii() else name, world, True), ("Ana Smit", world, False), (name, "US-PvE", False)):
                code, said, _ = run("check", "--proof", out.strip(), "--world", where, "--name", who, "--public", k["n"])
                self.assertEqual((code, said), (0, "good: serial %d\n" % serial) if good else (1, "NOT good for this name in this world\n"))
        # the composed and the taken-apart spelling of an accent make the same proof
        self.assertEqual(*(run("issue", "--key", self.key, "--serial", "7", "--world", "EU-PvE", "--name", x)[1] for x in ("\u00c9va Kis", "E\u0301va Kis")))

    def test_the_world_must_be_given_and_is_one_of_the_addons(self):
        proof = run("issue", "--key", self.key, "--serial", "1", "--world", "EU-PvE", "--name", "Ana Smith")[1].strip()
        for args in (["issue", "--key", self.key, "--serial", "1", "--name", "Ana Smith"], ["check", "--proof", proof, "--name", "Ana Smith"],
                     ["issue", "--key", self.key, "--serial", "1", "--world", "EU", "--name", "Ana Smith"],
                     ["check", "--proof", proof, "--world", "eu-pve", "--name", "Ana Smith"]):
            code, out, err = run(*args)
            self.assertEqual((code, out), (2, ""), args)
            self.assertIn("--world", err)
        with open(os.path.join(ROOT, "Wuber/Core/Base.lua"), encoding="utf-8") as f:
            table = re.search(r"local RULESETS = \{(.*?)\}", f.read(), re.S).group(1)
        self.assertEqual(sorted(re.findall(r'\["([^"]+)"\]\s*=\s*true', table)), sorted(V.WORLDS))

    def test_issue_says_what_it_signed(self):
        for name, key, odd in (("Ana Smith", "ana smith", False), (" ana  SMITH ", "ana smith", False), ("Ana Smith-Jones", "ana smith", True),
                               ("Bob Stone-Realm5", "bob stone", True), ("Ana-Smith", "ana smith", True)):
            code, out, err = run("issue", "--key", self.key, "--serial", "50", "--world", "EU-PvP", "--name", name)
            self.assertEqual(code, 0)
            self.assertIn("signed for the name key: %s (EU-PvP)\n" % key, err)
            self.assertEqual("not the name as typed" in err, odd, name)

    def test_a_number_given_twice_is_noticed(self):
        folder = os.path.join(self.tmp, "twice")
        os.makedirs(folder)
        key = shutil.copy(self.key, os.path.join(folder, "k.json"))
        def issue(serial, world, name, file=key):
            code, out, err = run("issue", "--key", file, "--serial", serial, "--world", world, "--name", name)
            self.assertEqual(code, 0, err)
            self.assertRegex(out, r"\A%s\.[A-Za-z0-9_-]{171}\n\Z" % serial)
            return err
        self.assertNotIn("WARNING", issue("5", "EU-PvE", "Ana Smith"))
        self.assertNotIn("WARNING", issue("5", "EU-PvE", "ANA SMITH"), "the same person again")
        self.assertNotIn("WARNING", issue("6", "EU-PvE", "Bob Stone"))
        self.assertIn("number 5 was given out before, for EU-PvE ana smith.", issue("5", "EU-PvE", "Bob Stone"))
        self.assertIn("for EU-PvE ana smith, EU-PvE bob stone.", issue("5", "US-PvE", "Ana Smith"))
        with open(key + ".serials", encoding="utf-8") as f:
            self.assertEqual(f.read(), "5\tEU-PvE\tana smith\n6\tEU-PvE\tbob stone\n5\tEU-PvE\tbob stone\n5\tUS-PvE\tana smith\n")
        # the list never lands in a repository
        tree = os.path.join(self.tmp, "twice-tree")
        os.makedirs(os.path.join(tree, ".git"))
        inside = shutil.copy(self.key, os.path.join(tree, "k.json"))
        self.assertIn("WARNING: the list", issue("5", "EU-PvE", "Ana Smith", inside))
        self.assertEqual(sorted(os.listdir(tree)), [".git", "k.json"])

    def test_issue_refuses_bad_input_without_a_word_of_the_key(self):
        k, private = self.private()
        broken = os.path.join(self.tmp, "broken.json")
        put(broken, json.dumps(dict(k, p=k["q"])))
        cut = os.path.join(self.tmp, "cut.json")
        put(cut, json.dumps(k)[:-20])
        for file, serial, name in ((self.key, "0", "Ana Smith"), (self.key, "1000000", "Ana Smith"), (self.key, "1", "  "), (broken, "1", "Ana Smith"),
                                   (cut, "1", "Ana Smith"), (self.key + "x", "1", "Ana Smith")):
            code, out, err = run("issue", "--key", file, "--serial", serial, "--world", "EU-PvE", "--name", name)
            self.assertEqual((code, out), (1, ""), (file, serial, name))
            for x in private + [k["q"][:40]]:
                self.assertNotIn(x, err)

    def test_the_fixture_rows_are_what_they_say(self):
        with open(os.path.join(ROOT, V.FIXTURE), encoding="utf-8") as f:
            rows = [line.rstrip("\n").split("\t") for line in f if not line.startswith("#")]
        n = int(rows[0][1], 16)
        good = [r for r in rows if r[0] == "good"]
        bad = [r for r in rows if r[0] == "bad"]
        self.assertGreaterEqual(len(good), 200)
        self.assertGreaterEqual(len(bad), 2000)
        self.assertTrue(rows[0][1].startswith(V.TEST_KEYS), "release-check knows the fixture's key by itself")
        for _, serial, world, name, key, proof in good:
            name = name.replace("\\t", "\t")
            self.assertEqual(V.name_key(name), key.encode("utf-8"))
            self.assertEqual(V.check_proof(n, proof, world, name), int(serial))
        for _, row, a, b, instead, name, other in bad:
            _, _, world, own, _, proof = good[int(row) - 1]
            self.assertIsNone(V.check_proof(n, proof[:int(a) - 1] + instead + proof[int(b):], other or world, name or own.replace("\\t", "\t")))

    def test_release_check(self):
        test_key = V.test_public(ROOT)
        real = self.private()[0]["n"]
        top = os.path.join(self.tmp, "release")

        def tree(lua, fixture="public\t%s\n" % test_key):
            shutil.rmtree(top, ignore_errors=True)
            if lua is not None:
                put(os.path.join(top, V.PROOF_LUA), lua)
            if fixture is not None:
                put(os.path.join(top, V.FIXTURE), "# made\n" + fixture)
            return run("release-check", top)

        line = 'local Mod = {}\nMod.PUBLIC = "%s"\n'
        code, out, err = tree(line % real)
        self.assertEqual((code, err), (0, ""))
        code, out, err = tree(line % test_key)
        self.assertEqual(code, 1)
        self.assertIn("still holds the TEST key", err)
        # an earlier test key, after the fixture got a new one
        code, out, err = tree(line % test_key, "public\t%s\n" % self.private()[0]["n"])
        self.assertEqual(code, 1)
        self.assertIn("still holds the TEST key", err)
        for lua, fixture in ((None, "x"), ("local Mod = {}\n", "x"), (line % "", "x"), (line % real[:-2], "x"), ((line % real) + (line % test_key), "x"),
                             (line % real, None), (line % real, "nothing\n")):
            code, out, err = tree(lua, *(() if fixture == "x" else (fixture,)))
            self.assertEqual(code, 1, (lua, fixture))
            self.assertEqual(len(err.strip().splitlines()), 1)

    def test_name_key(self):
        for name, key in (("Ana Smith", "ana smith"), ("ANA-SMITH", "ana smith"), ("Ana Smith-CAMWOW EU4 Realm 7", "ana smith"), ("Dan-Realm7", "dan"),
                          ("Jean-Luc Picard", "jean-luc picard"), ("Jean-Luc-Picard", "jean-luc picard"), ("\u00c9va  Kis ", "\u00c9va kis")):
            self.assertEqual(V.name_key(name), key.encode("utf-8"), name)
        for name in ("", " ", "\t \n"):
            self.assertIsNone(V.name_key(name))


if __name__ == "__main__":
    unittest.main()
