"""Tests for tools/discord-release-edit.py with a fake Discord: it edits the one right post in place and nothing else.
    python tools/test_discord_release_edit.py
"""
import importlib.util
import os
import re
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
spec = importlib.util.spec_from_file_location("discord_release_edit", os.path.join(HERE, "discord-release-edit.py"))
E = importlib.util.module_from_spec(spec)
spec.loader.exec_module(E)

HOOK_ID, CHANNEL = "111", "222"


def notes(ver):
    with open(os.path.join(ROOT, "docs", "release-notes-%s.md" % ver), encoding="utf-8") as f:
        text = f.read()
    return text.split("\n---", 1)[1] if "\n---" in text else text


def release(ver="2.7.6"):
    return {"name": "Wuber " + ver, "tagName": "v" + ver, "url": "https://github.com/WuberAddon/wuber/releases/tag/v" + ver,
            "body": notes(ver)}


class Fake:
    def __init__(self, answers):
        self.answers = answers
        self.calls = []

    def request(self, method, path, body=None):
        self.calls.append((method, path, body))
        if method not in ("GET", "PATCH"):
            raise AssertionError("sent " + method)
        return self.answers.get((method, path.split("/messages/")[0] if method == "PATCH" else path), (200, {}))


def setup(messages, guild=E.GUILD):
    hook = Fake({("GET", ""): (200, {"id": HOOK_ID, "channel_id": CHANNEL, "guild_id": guild})})
    bot = Fake({("GET", "/channels/%s/messages?limit=50" % CHANNEL): (200, messages)})
    return hook, bot


OLD = "**Wuber 2.7.6 is out** \U0001F695\n...\n\u2022 **Drivers**\n"
MESSAGES = [
    {"id": "9", "webhook_id": HOOK_ID, "content": "**Wuber 2.7.7 is out** later"},
    {"id": "8", "author": {"id": "5"}, "content": "**Wuber 2.7.6 is out** said by a person"},
    {"id": "7", "webhook_id": "999", "content": OLD},
    {"id": "6", "webhook_id": HOOK_ID, "content": OLD},
    {"id": "5", "webhook_id": HOOK_ID, "content": "**Wuber 2.7.5 is out**"},
]


class Edit(unittest.TestCase):
    def test_edits_the_webhook_post_of_that_release_in_place(self):
        hook, bot = setup(MESSAGES)
        lines = []
        self.assertEqual(E.run(release(), hook, bot, out=lines.append), 0)
        patches = [c for c in hook.calls if c[0] == "PATCH"]
        self.assertEqual(len(patches), 1)
        self.assertEqual(patches[0][1], "/messages/6")
        body = patches[0][2]
        self.assertEqual(body["allowed_mentions"], {"parse": []})
        self.assertIn("\u2022 **Drivers: add a rider's friend with one click**", body["content"])
        self.assertNotRegex(body["content"], re.compile(r"^\u2022 \*\*(Drivers|Riders)\*\*$", re.M))
        self.assertEqual([c[0] for c in bot.calls], ["GET"], "the bot only reads")
        self.assertEqual(lines, ["Message id 6: Discord answered HTTP 200"])

    def test_dry_run_sends_nothing(self):
        hook, bot = setup(MESSAGES)
        lines = []
        self.assertEqual(E.run(release(), hook, bot, dry_run=True, out=lines.append), 0)
        self.assertFalse([c for c in hook.calls + bot.calls if c[0] != "GET"])
        self.assertTrue(lines[0].startswith("Message id 6: dry run"))

    def test_no_post_found_changes_nothing(self):
        hook, bot = setup([m for m in MESSAGES if m["id"] != "6"])
        lines = []
        self.assertEqual(E.run(release(), hook, bot, out=lines.append), 1)
        self.assertFalse([c for c in hook.calls + bot.calls if c[0] != "GET"])

    def test_already_up_to_date_sends_nothing(self):
        rel = release()
        current = E.D.build(rel["name"], rel["url"], rel["body"])
        hook, bot = setup([{"id": "6", "webhook_id": HOOK_ID, "content": current}])
        self.assertEqual(E.run(rel, hook, bot, out=lambda *_: None), 0)
        self.assertFalse([c for c in hook.calls if c[0] == "PATCH"])

    def test_refuses_another_server(self):
        hook, bot = setup(MESSAGES, guild="42")
        with self.assertRaises(E.Refused):
            E.run(release(), hook, bot, out=lambda *_: None)
        self.assertEqual(bot.calls, [])

    def test_http_layer_refuses_post_and_delete(self):
        h = E.Http("https://discord.invalid", "secret")
        for method in ("POST", "DELETE", "PUT"):
            with self.assertRaises(E.Refused):
                h.request(method, "/x")

    def test_missing_secrets_change_nothing(self):
        lines = []
        self.assertEqual(E.main(["release.json"], env={}, out=lines.append), 2)
        self.assertIn("nothing changed", lines[0])


if __name__ == "__main__":
    unittest.main()
