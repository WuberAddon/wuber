"""Tests for tools/discord-info-update.py, with no network: a fake Discord API holds copies of the real info posts
(tools/testdata/discord-info-posts.json) and is fed the real 2.5.2 and 2.5.3 release notes.
    python tools/test_discord_info_update.py
"""
import copy
import importlib.util
import io
import json
import os
import re
import tempfile
import unittest
import urllib.error
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


U = load("discord_info_update", "discord-info-update.py")
B = load("release_body", "release-body.py")
with open(os.path.join(HERE, "testdata", "discord-info-posts.json"), encoding="utf-8") as f:
    FIXTURE = json.load(f)
BOT = FIXTURE["bot_id"]
TOKEN = "fake-token-for-tests-only"
# What players must never see in an automated post (see "Everything public is for players only" in AGENTS.md).
NOT_PUBLIC = re.compile(r"CurseForge|Paste|test game|#\d+|\bPRs?\b|pull request|\.md\b|\.lua\b|maintainer|\bcommit", re.I)


def notes(ver):
    with open(os.path.join(ROOT, "docs", "release-notes-%s.md" % ver), encoding="utf-8") as f:
        return f.read()


def release(ver, body=None, **extra):
    rel = {"name": "Wuber " + ver, "tagName": "v" + ver, "body": notes(ver) if body is None else body,
           "url": "https://github.com/WuberAddon/wuber/releases/tag/v" + ver, "isDraft": False, "isPrerelease": False}
    rel.update(extra)
    return rel


class FakeDiscord:
    """The few Discord REST calls the tool makes, answered from a copy of the fixture. Records every call."""

    def __init__(self, data, guild=U.GUILD):
        self.data = copy.deepcopy(data)
        self.guild = guild
        self.calls = []

    def channel(self, cid):
        return next(c for c in self.data["channels"] if c["id"] == cid)

    def request(self, method, path, body=None):
        self.calls.append((method, path, copy.deepcopy(body)))
        if method == "GET" and path == "/users/@me":
            return {"id": self.data["bot_id"]}
        m = re.match(r"^/guilds/(\d+)/channels$", path)
        if method == "GET" and m:
            assert m.group(1) == U.GUILD, "asked for another server"
            return [{"id": c["id"], "name": c["name"], "type": c["type"], "guild_id": c.get("guild_id", self.guild)}
                    for c in self.data["channels"]]
        m = re.match(r"^/channels/(\d+)/messages\?limit=50$", path)
        if method == "GET" and m:
            return copy.deepcopy(self.channel(m.group(1))["messages"])
        m = re.match(r"^/channels/(\d+)/messages/(\d+)$", path)
        if method == "PATCH" and m:
            msg = next(x for x in self.channel(m.group(1))["messages"] if x["id"] == m.group(2))
            msg["components"] = copy.deepcopy(body["components"])
            msg["flags"] = body["flags"]
            return copy.deepcopy(msg)
        raise AssertionError("unexpected call %s %s" % (method, path))

    def writes(self):
        return [c for c in self.calls if c[0] != "GET"]

    def post(self, channel, index=0):
        return next(c for c in self.data["channels"] if U.base_name(c["name"]) == channel)["messages"][index]


def texts(msg):
    return [c["content"] for c in U.walk_texts(msg["components"])]


def bot_post(data, channel, needle):
    ch = next(c for c in data["channels"] if U.base_name(c["name"]) == channel)
    return next(m for m in ch["messages"] if m["author"]["id"] == BOT and needle in json.dumps(m))


def rewound():
    """The fixture as it was before 2.5.3: version 2.5.2 and a 2.5.2 "Out now" section."""
    data = copy.deepcopy(FIXTURE)
    ann = bot_post(data, "announcements", "current version")
    for c in U.walk_texts(ann["components"]):
        c["content"] = c["content"].replace("**Wuber 2.5.3**", "**Wuber 2.5.2**")
    road = bot_post(data, "roadmap", "Out now")
    first = next(U.walk_texts(road["components"]))
    head, _ = first["content"].split("## Out now", 1)
    first["content"] = head + "## Out now: 2.5.2\n- clickers see their own share\n- fixes for small game windows"
    return data


def run(fake, rel, dry_run=False):
    lines = []
    plans = U.Updater(fake, out=lines.append).run(rel, dry_run)
    return plans, "\n".join(lines)


class Version(unittest.TestCase):
    def test_version_replaced_and_nothing_else_in_that_post(self):
        data = rewound()
        before = copy.deepcopy(bot_post(data, "announcements", "current version"))
        fake = FakeDiscord(data)
        run(fake, release("2.5.3"))
        after = bot_post(fake.data, "announcements", "current version")
        self.assertEqual(texts(after), [t.replace("**Wuber 2.5.2**", "**Wuber 2.5.3**") for t in texts(before)])
        self.assertIn("The current version is **Wuber 2.5.3**.", texts(after)[0])

    def test_plain_and_bold_forms(self):
        self.assertEqual(U.set_version("The current version is Wuber 2.5.2.", "2.5.3"), "The current version is Wuber 2.5.3.")
        self.assertEqual(U.set_version("x The current version is **Wuber 2.4.9** y", "2.5.3"), "x The current version is **Wuber 2.5.3** y")

    def test_never_goes_backwards(self):
        fake = FakeDiscord(FIXTURE)
        plans, _ = run(fake, release("2.5.2"))
        self.assertEqual(plans, [])
        self.assertEqual(fake.writes(), [])


class Roadmap(unittest.TestCase):
    def setUp(self):
        self.data = rewound()
        self.road = copy.deepcopy(bot_post(self.data, "roadmap", "Out now"))

    def test_out_now_replaced_with_the_release(self):
        fake = FakeDiscord(self.data)
        run(fake, release("2.5.3"))
        first = texts(bot_post(fake.data, "roadmap", "Out now"))[0]
        head = texts(self.road)[0].split("## Out now", 1)[0]
        self.assertEqual(first, head + "\n".join([
            "## Out now: 2.5.3",
            "A Clickers tab that works both ways, drivers shared quietly with your guild and group, a way to block a rider who "
            "left before the summon, and a plain Clickers tab icon.",
            '- "I need clickers" and "I can click"',
            "- Drivers shared with your guild and group",
            "- Block a rider who left before the summon",
            "- Second account on another layer",
            "- Clickers tab icon"]))
        self.assertTrue(first.startswith("# <:wuber_portal:"), "the roadmap title line is kept")

    def test_planned_and_footer_untouched_without_an_exact_match(self):
        fake = FakeDiscord(self.data)
        run(fake, release("2.5.3"))
        self.assertEqual(texts(bot_post(fake.data, "roadmap", "Out now"))[1:], texts(self.road)[1:])

    def test_planned_item_removed_only_on_an_exact_match(self):
        road = bot_post(self.data, "roadmap", "Out now")
        planned = [c for c in U.walk_texts(road["components"]) if "Planned" in c["content"]][0]
        original = planned["content"]
        planned["content"] = original + "\n- Clickers tab icon\n- **block a rider who left before the summon.**\n- a clickers tab icon"
        fake = FakeDiscord(self.data)
        run(fake, release("2.5.3"))
        got = [c for c in U.walk_texts(bot_post(fake.data, "roadmap", "Out now")["components"]) if "Planned" in c["content"]][0]
        self.assertEqual(got["content"], original + "\n- a clickers tab icon")

    def test_planned_never_emptied(self):
        text = "## Planned for 2.6.0\n- Clickers tab icon"
        self.assertEqual(U.prune_planned(text, ["Clickers tab icon"]), text)

    def test_hand_worded_section_for_the_same_release_stays(self):
        fake = FakeDiscord(FIXTURE)
        plans, out = run(fake, release("2.5.3"))
        self.assertEqual(plans, [])
        self.assertEqual(fake.writes(), [])
        self.assertIn("Nothing to change", out)

    def test_section_followed_by_a_heading_keeps_it(self):
        text = "# Roadmap\n## Out now: 1.0.0\n- old\n\n## Planned\n- a"
        got = U.replace_out_now(text, "1.0.1", "Summary.", ["New thing"])
        self.assertEqual(got, "# Roadmap\n## Out now: 1.0.1\nSummary.\n- New thing\n\n## Planned\n- a")

    def test_long_release_is_capped(self):
        body = "# Wuber 9.9.9\n\nA big one.\n\n### New\n\n" + "".join(
            "* **Point %d with a long lead-in to fill the roadmap post right up to the brim and past it %s:** text.\n" % (i, "x" * 400)
            for i in range(30))
        fake = FakeDiscord(self.data)
        run(fake, release("9.9.9", body=body))
        road = bot_post(fake.data, "roadmap", "Out now")
        self.assertLessEqual(U.total_text(road["components"]), U.TEXT_LIMIT)
        self.assertLessEqual(texts(road)[0].count("\n- "), U.MAX_BULLETS)


class PublicText(unittest.TestCase):
    def test_no_internal_text_in_what_is_written(self):
        for ver in ("2.5.2", "2.5.3"):
            for label, body in (("whole notes file", notes(ver)), ("player part", B.player_part(notes(ver)))):
                with self.subTest(ver=ver, body=label):
                    data = rewound()
                    if ver == "2.5.2":
                        for c in U.walk_texts(bot_post(data, "roadmap", "Out now")["components"]):
                            c["content"] = c["content"].replace("Out now: 2.5.2", "Out now: 2.5.1")
                    fake = FakeDiscord(data)
                    plans, _ = run(fake, release(ver, body=body))
                    self.assertTrue(plans)
                    for name, _, _, diffs in plans:
                        for before, after in diffs:
                            if name != "roadmap":   # only the version number changes there
                                self.assertEqual(after, re.sub(r"Wuber \d+\.\d+\.\d+", "Wuber " + ver, before))
                                continue
                            new = set(after.split("\n")) - set(before.split("\n"))
                            for line in new:
                                self.assertIsNone(NOT_PUBLIC.search(line), line)
                                self.assertNotIn("…", line)
                    summary, leads = U.release_points(release(ver, body=body))
                    self.assertTrue(leads)
                    self.assertNotIn("A crew window keeps holding across a /reload", leads, "an internal section leaked")


class Safety(unittest.TestCase):
    def test_components_and_flags_kept_and_nobody_pinged(self):
        data = rewound()
        fake = FakeDiscord(data)
        run(fake, release("2.5.3"))
        writes = fake.writes()
        self.assertEqual(len(writes), 2, [w[1] for w in writes])   # the announcements post and the roadmap post
        for method, path, body in writes:
            self.assertEqual(method, "PATCH")
            mid = path.rsplit("/", 1)[1]
            orig = next(m for c in data["channels"] for m in c["messages"] if m["id"] == mid)
            self.assertEqual(orig["author"]["id"], BOT)
            self.assertEqual(body["flags"], 32768)
            self.assertEqual(body["allowed_mentions"], {"parse": []})
            self.assertNotIn("content", body)

            def shape(comps):
                return [{k: (shape(v) if k == "components" else v) for k, v in c.items() if k != "content"} for c in comps]
            self.assertEqual(shape(body["components"]), shape(orig["components"]))

    def test_other_guild_refused(self):
        with self.assertRaises(U.Refused):
            U.Updater(FakeDiscord(FIXTURE), guild="123456789012345678")
        d = tempfile.mkdtemp()
        rel = os.path.join(d, "release.json")
        with open(rel, "w", encoding="utf-8") as f:
            json.dump(release("2.5.3"), f)
        fakes = []
        out = []
        with mock.patch.dict(os.environ, {"DISCORD_BOT_TOKEN": TOKEN}):
            code = U.main([rel, "--guild", "123456789012345678"], http_factory=lambda t: fakes.append(FakeDiscord(FIXTURE)) or fakes[-1],
                          out=out.append)
        self.assertEqual(code, 2)
        self.assertEqual(fakes, [], "nothing was even read")
        self.assertIn("refused", "\n".join(out))

    def test_channel_from_another_server_refused(self):
        data = rewound()
        data["channels"][0]["guild_id"] = "123456789012345678"
        fake = FakeDiscord(data)
        with self.assertRaises(U.Refused):
            run(fake, release("2.5.3"))
        self.assertEqual(fake.writes(), [])

    def test_dry_run_sends_nothing_and_shows_before_and_after(self):
        d = tempfile.mkdtemp()
        rel = os.path.join(d, "release.json")
        with open(rel, "w", encoding="utf-8") as f:
            json.dump(release("2.5.3"), f)
        fake = FakeDiscord(rewound())
        out = []
        with mock.patch.dict(os.environ, {"DISCORD_BOT_TOKEN": TOKEN}):
            code = U.main([rel, "--dry-run"], http_factory=lambda t: fake, out=out.append)
        text = "\n".join(out)
        self.assertEqual(code, 0, text)
        self.assertEqual(fake.writes(), [])
        self.assertEqual(fake.data, rewound())
        self.assertIn("--- before", text)
        self.assertIn("+++ after", text)
        self.assertIn("## Out now: 2.5.3", text)
        self.assertNotIn(TOKEN, text)

    def test_read_only_layer_refuses_writes(self):
        with self.assertRaises(U.Refused):
            U.ReadOnly(FakeDiscord(FIXTURE)).request("PATCH", "/channels/1/messages/2", {})

    def test_others_posts_and_pictures_left_alone(self):
        data = rewound()
        # a webhook post and a post by someone else that state the version, and the bot's welcome post (it has a picture)
        ann = next(c for c in data["channels"] if U.base_name(c["name"]) == "announcements")
        ann["messages"].append({"id": "1", "channel_id": ann["id"], "author": {"id": "42"}, "flags": 32768,
                                "components": [{"type": 10, "id": 1, "content": "The current version is Wuber 2.5.1"}]})
        for m in ann["messages"]:
            if m.get("webhook_id"):
                m["components"] = [{"type": 10, "id": 1, "content": "The current version is Wuber 2.5.1"}]
        welcome = bot_post(data, "welcome", "Where to, guv")
        next(U.walk_texts(welcome["components"]))["content"] += "\nThe current version is Wuber 2.5.1."
        fake = FakeDiscord(data)
        _, out = run(fake, release("2.5.3"))
        patched = {w[1].rsplit("/", 1)[1] for w in fake.writes()}
        self.assertNotIn("1", patched)
        self.assertNotIn(welcome["id"], patched)
        self.assertTrue(all(not m.get("webhook_id") for c in data["channels"] for m in c["messages"] if m["id"] in patched))
        self.assertIn("has pictures", out)

    def test_draft_and_prerelease_skipped(self):
        for extra in ({"isDraft": True}, {"isPrerelease": True}):
            fake = FakeDiscord(rewound())
            run(fake, release("2.5.3", **extra))
            self.assertEqual(fake.calls, [])

    def test_http_errors_never_show_the_token(self):
        err = urllib.error.HTTPError(U.API + "/users/@me", 401, "Unauthorized", {}, io.BytesIO(("bad " + TOKEN).encode()))
        with mock.patch.object(U.urllib.request, "urlopen", side_effect=err):
            with self.assertRaises(U.ApiError) as cm:
                U.Http(TOKEN).request("GET", "/users/@me")
        self.assertNotIn(TOKEN, str(cm.exception))

    def test_no_token_refused(self):
        with mock.patch.dict(os.environ, {"DISCORD_BOT_TOKEN": ""}):
            self.assertEqual(U.main(["x.json"], http_factory=lambda t: None, out=lambda *a: None), 2)


class Fixture(unittest.TestCase):
    def test_fixture_has_no_secrets_or_real_ids(self):
        with open(os.path.join(HERE, "testdata", "discord-info-posts.json"), encoding="utf-8") as f:
            raw = f.read()
        self.assertNotIn(U.GUILD, raw)
        self.assertNotIn("discordapp", raw)
        self.assertIsNone(re.search(r"[A-Za-z0-9_-]{24}\.[A-Za-z0-9_-]{6}\.[A-Za-z0-9_-]{27,}", raw), "a bot token")


if __name__ == "__main__":
    unittest.main()
