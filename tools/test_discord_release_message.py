"""Tests for tools/discord-release-message.py and tools/release-body.py, fed the real 2.5.2 and 2.5.3 release notes.
    python tools/test_discord_release_message.py
"""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


D = load("discord_release_message", "discord-release-message.py")
B = load("release_body", "release-body.py")
VERSIONS = ("2.5.2", "2.5.3")
HEADING_THEN_CUT = re.compile(r"^(\*\*[^*\n]+\*\*|#+ .*)\s*\n+\s*(\u2026|\.\.\.)", re.M)


def notes(ver):
    with open(os.path.join(ROOT, "docs", "release-notes-%s.md" % ver), encoding="utf-8") as f:
        return f.read()


def url(ver):
    return "https://github.com/WuberAddon/wuber/releases/tag/v" + ver


class Post(unittest.TestCase):
    def check_post(self, text, ver):
        self.assertNotIn("Paste", text)
        body, _, last = text.rpartition("\n\n")
        self.assertEqual(last, "Get Wuber on CurseForge: <https://www.curseforge.com/wow/addons/wuber>")
        self.assertNotIn("CurseForge", body, "the CurseForge words are only in the last line")
        text = body
        self.assertIsNone(HEADING_THEN_CUT.search(text), "a heading followed by a cut mark")
        self.assertNotIn("\u2026", text)
        self.assertLess(len(text), 2000)
        self.assertTrue(text.endswith("<%s>" % url(ver)), text[-120:])
        self.assertTrue(text.startswith("**Wuber %s is out**" % ver))

    def test_the_whole_notes_file_as_the_release_body(self):
        # 2.5.3 went out with the whole file (paste instructions included) as the GitHub release body
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), notes(ver)), ver)

    def test_only_the_player_part_as_the_release_body(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), B.player_part(notes(ver))), ver)

    def test_windows_line_endings(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                self.check_post(D.build("Wuber " + ver, url(ver), notes(ver).replace("\n", "\r\n")), ver)

    def test_short_shape_like_the_hand_made_2_5_3_post(self):
        text = D.build("Wuber 2.5.3", url("2.5.3"), notes("2.5.3"))
        self.assertIn("\n\n\u26a0\ufe0f **Exit the game completely and start it again once.**", text)
        self.assertIn("**New**\n\u2022 **\"I need clickers\" and \"I can click\"**\n", text)
        self.assertIn("**Fixed**\n\u2022 **Block a rider who left before the summon**\n", text)
        self.assertIn("**Changed**\n\u2022 **Clickers tab icon**\n", text)
        self.assertNotIn("(everyone)", text)
        self.assertNotIn("Translations", text)
        self.assertNotIn("Share drivers with my guild", text, "Important is one line: its first point only")
        self.assertLess(len(text), 1000)

    def test_too_long_cuts_at_a_section_boundary(self):
        long_ = "# Wuber 9.9.9\n\nA big one.\n\n"
        for s in range(12):
            long_ += "### Section %d\n\n" % s + "".join("* **Point %d of section %d with a long lead-in to fill the post up:** text.\n" % (b, s) for b in range(6)) + "\n"
        text = D.build("Wuber 9.9.9", url("9.9.9"), long_)
        self.assertLessEqual(len(text), D.LIMIT)
        self.assertTrue(text.endswith("Get Wuber on CurseForge: <https://www.curseforge.com/wow/addons/wuber>"))
        self.assertIn("Download and full notes: <%s>" % url("9.9.9"), text)
        self.assertIsNone(HEADING_THEN_CUT.search(text))
        blocks = text.split("\n\n")
        for block in blocks[1:-2]:   # the last two blocks are the download line and the CurseForge line
            lines = block.split("\n")
            self.assertGreater(len(lines), 1, "a heading with no bullet: " + block)
            self.assertEqual(len(lines), 7, "a section was cut in the middle: " + block)
        self.assertNotIn("Section 11", text)

    def test_notes_without_instructions_keep_their_first_section(self):
        body = "Intro line.\n\n---\n\n### Fixed\n\n* **A fix (riders):** detail.\n"
        text = D.build("Wuber 1.0.0", url("1.0.0"), body)
        self.assertIn("**Fixed**\n\u2022 **A fix**", text)
        self.assertIn("Intro line.", text)

    def test_cli_writes_the_webhook_payload(self):
        d = tempfile.mkdtemp()
        rel, msg = os.path.join(d, "release.json"), os.path.join(d, "message.json")
        with open(rel, "w", encoding="utf-8") as f:
            json.dump({"name": "Wuber 2.5.3", "tagName": "v2.5.3", "body": notes("2.5.3"), "url": url("2.5.3")}, f)
        r = subprocess.run([sys.executable, os.path.join(HERE, "discord-release-message.py"), rel, msg], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        with open(msg, encoding="utf-8") as f:
            payload = json.load(f)
        self.assertEqual(payload["allowed_mentions"], {"parse": []})
        self.check_post(payload["content"], "2.5.3")


AUDIENCE_ONLY = re.compile(r"^(for\s+)?(everyone|drivers?|riders?|mages?|clickers?|warlocks?|buyers?|players?)"
                           r"(\s*(,|and|&)\s*(everyone|drivers?|riders?|mages?|clickers?|warlocks?|buyers?|players?))*$", re.I)
BULLET_LINE = re.compile(r"^\u2022 \*\*(.*)\*\*$")


class Headings(unittest.TestCase):
    """Every bullet of the post is a whole heading: never only an audience word, never cut mid-phrase, never empty."""

    def bullets(self, text):
        out = []
        for line in text.split("\n"):
            if line.startswith("\u2022"):
                m = BULLET_LINE.match(line)
                self.assertIsNotNone(m, "a bullet that is not one bold heading: " + line)
                out.append(m.group(1))
        return out

    def check_headings(self, text):
        heads = self.bullets(text)
        self.assertTrue(heads, "no bullets at all")
        for h in heads:
            self.assertTrue(h.strip(), "an empty heading")
            self.assertIsNone(AUDIENCE_ONLY.match(h.strip()), "a heading that is only an audience word: " + h)
            self.assertNotIn("**", h, "bold inside a bold heading breaks the Discord formatting: " + h)
            self.assertFalse(h.rstrip().endswith((":", ",")), "a heading cut mid-phrase: " + h)

    def test_audience_word_before_the_colon_keeps_the_rest(self):
        self.assertEqual(D.lead_in("**Drivers: add a rider's friend with one click:** Someone who joins..."),
                         "Drivers: add a rider's friend with one click")
        self.assertEqual(D.lead_in("**Riders and drivers: fewer pop-ups:** text"), "Riders and drivers: fewer pop-ups")
        self.assertEqual(D.lead_in("**Streaming: hide names:** Turn on ..."), "Streaming: hide names")
        self.assertEqual(D.lead_in("**Time is gold:** fly-or-summon now counts ..."), "Time is gold")
        self.assertEqual(D.lead_in("**A fix (riders):** detail."), "A fix")

    def test_only_the_audience_word_bold_keeps_the_words_after_it(self):
        self.assertEqual(D.lead_in("**Drivers:** add a friend. More."), "Drivers: add a friend")
        self.assertEqual(D.lead_in("**Drivers**: add a friend. More."), "Drivers: add a friend")
        self.assertEqual(D.lead_in("**Riders and drivers:** fewer pop-ups. More."), "Riders and drivers: fewer pop-ups")
        self.assertEqual(D.lead_in("**Drivers:** add a friend"), "Drivers: add a friend")

    def test_bold_words_inside_a_sentence_are_not_a_heading(self):
        self.assertEqual(D.lead_in("**Settings**, **Stowaways** turns them off. **Easy pickups** makes the games easier."),
                         "Settings, Stowaways turns them off")
        self.assertEqual(D.lead_in("A small note beside **Where to?** says how many are still out today. More."),
                         "A small note beside Where to? says how many are still out today")

    def test_every_2_7_release_has_whole_headings(self):
        for ver in ("2.7.0", "2.7.1", "2.7.2", "2.7.3", "2.7.4", "2.7.5", "2.7.6"):
            with self.subTest(ver=ver):
                self.check_headings(D.build("Wuber " + ver, url(ver), B.player_part(notes(ver))))

    def test_2_7_6_post_reads_whole(self):
        text = D.build("Wuber 2.7.6", url("2.7.6"), B.player_part(notes("2.7.6")))
        self.assertIn("\u2022 **Drivers: add a rider's friend with one click**\n", text)
        self.assertIn("\u2022 **Riders: a clear answer when no driver can take you**\n", text)
        self.assertIn("2.7.6 offers you a ride while you quest", text)
        self.assertLessEqual(len(text), D.LIMIT)


class Body(unittest.TestCase):
    def test_player_part_drops_the_paste_instructions(self):
        for ver in VERSIONS:
            with self.subTest(ver=ver):
                body = B.player_part(notes(ver))
                self.assertTrue(body.startswith("# Wuber %s\n" % ver), body[:80])
                self.assertNotIn("CurseForge changelog box", body)
                self.assertNotIn("Paste everything", body)
                self.assertIn("### Important", body)

    def test_download_link_is_last_and_never_doubled(self):
        once = B.with_download_link("Notes.\n")
        self.assertEqual(once, "Notes.\n\n[Get Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber)\n")
        self.assertEqual(B.with_download_link(once), once)

    def test_no_rule_line_keeps_everything(self):
        self.assertEqual(B.player_part("Just notes.\n"), "Just notes.\n")

    def test_cli_by_version_and_to_a_file(self):
        r = subprocess.run([sys.executable, os.path.join(HERE, "release-body.py"), "2.5.3"], capture_output=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        out = r.stdout.decode("utf-8").replace("\r\n", "\n")
        self.assertEqual(out, B.with_download_link(B.player_part(notes("2.5.3"))))
        self.assertTrue(out.rstrip().endswith("(https://www.curseforge.com/wow/addons/wuber)"))
        f = os.path.join(tempfile.mkdtemp(), "body.md")
        r = subprocess.run([sys.executable, os.path.join(HERE, "release-body.py"), "--file",
                            os.path.join(ROOT, "docs", "release-notes-2.5.2.md"), "--out", f], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        with open(f, encoding="utf-8") as fh:
            self.assertNotIn("Paste everything", fh.read())

    def test_cli_errors(self):
        py = [sys.executable, os.path.join(HERE, "release-body.py")]
        self.assertEqual(subprocess.run(py, capture_output=True).returncode, 2)
        self.assertEqual(subprocess.run(py + ["0.0.1"], capture_output=True).returncode, 1)


# The v2.5.2 and v2.5.3 release bodies as published (gh release view vX --json body), cut to the parts that matter here.
BODY_252 = """# Wuber 2.5.2

This is everything since Wuber 2.5.1 (the v2.5.1 tag), newest first. These changes have passed the automatic tests in the test game; they have not all been tried in the real game yet.

**Upgrading from 2.5.1: a `/reload` is enough.** This update adds no new addon files.

## For drivers
- **Clickers see their own share without Advanced mode.** A crew member who clicks the portal now sees their own share. (#174)

## For everyone
- **A public "tp" ask now counts like "summon".** "wtb tp to uc" is a buyer. (#337)

## Already in 2.5.1, missing from its notes
- **A crew window keeps holding across a /reload.** This shipped in the 2.5.1 download.

## Translations
- Machine translated; corrections are welcome (see "Translations" in CONTRIBUTING.md).

## Known limits
- The button changes were measured with the test game's font sizes.
- In the offline layout check, the first line of the 2.5.2 What's new card is reported cut in Simplified Chinese, because the test game wraps text only at spaces.
- None of these changes has been tried in the real game yet.
"""

BODY_253 = """# Wuber 2.5.3

A Clickers tab that works both ways, drivers shared quietly with your guild and group.

### Important

* **Exit the game completely and start it again once.** This update adds new addon files, so `/reload` is not enough.

### New

* **"I need clickers" and "I can click" (everyone):** a Warlock short of clickers presses "I need clickers".

### Fixed

* **Block a rider who left before the summon (drivers):** stays on a card for 30 minutes.

### Behind the scenes

* The layout check now runs on every PR; see tools/pr-checks.sh and commit abc1234.

## Maintainer notes

- Tag v2.5.3 from the release branch after the gate.

### Notes for the maintainer

- Keep it in step with docs/release-notes-2.5.3.md.
"""

INTERNAL_WORDS = ["test game", "layout check", "offline", "Known limits", "Behind the scenes", "Maintainer",
                  "maintainer", "Already in", "v2.5.1", "v2.5.3", " tag", "#174", "#337", "PR", "commit",
                  "pr-checks", ".md", ".sh", "tools/", "gate"]


class PlayersOnly(unittest.TestCase):
    def check(self, body, ver):
        text = D.build("Wuber " + ver, url(ver), body)
        words = text.rsplit("\n\nDownload and full notes:", 1)[0]   # the link itself names the tag
        for word in INTERNAL_WORDS:
            self.assertNotIn(word, words, "%r in the %s post:\n%s" % (word, ver, text))
        return text

    def test_2_5_2_body(self):
        text = self.check(BODY_252, "2.5.2")
        self.assertIn("Clickers see their own share without Advanced mode", text)
        self.assertIn('A public "tp" ask now counts like "summon"', text)
        self.assertIn("/reload", text)

    def test_2_5_3_body(self):
        text = self.check(BODY_253, "2.5.3")
        self.assertIn("I need clickers", text)
        self.assertIn("Block a rider who left before the summon", text)
        self.assertIn("Exit the game completely", text)

    def test_internal_headings_and_lines(self):
        self.assertTrue(D.INTERNAL_HEADINGS.match("already in 2.5.1, missing from its notes"))
        self.assertFalse(D.INTERNAL_HEADINGS.match("for drivers"))
        self.assertTrue(D.is_internal("Passed in the test game."))
        self.assertFalse(D.is_internal("**Fixed a thing.** (#12)"))


class OwnPost(unittest.TestCase):
    """A release body may carry its own Discord text in a hidden discord-post comment."""
    NOTES = "# Wuber 9.9.9\n\nShort summary.\n\n### New\n- **Thing:** it works.\n"
    OWN = "**Wuber 9.9.9 is out**\n\n\u2022 **Thing:** the whole sentence stays."

    def body(self, own):
        return self.NOTES + "\n<!-- discord-post\n" + own + "\n-->\n"

    def test_used_word_for_word(self):
        self.assertEqual(D.build("Wuber 9.9.9", "u", self.body(self.OWN)), self.OWN)
        self.assertEqual(D.build("Wuber 9.9.9", "u", self.body(self.OWN).replace("\n", "\r\n")), self.OWN)

    def test_built_post_when_it_cannot_be_used(self):
        plain = D.build("Wuber 9.9.9", "u", self.NOTES)
        for own in ("", "**Wuber 9.9.8 is out**\nold text", self.OWN + "x" * 2000):
            self.assertEqual(D.build("Wuber 9.9.9", "u", self.body(own)), plain)


if __name__ == "__main__":
    unittest.main()
