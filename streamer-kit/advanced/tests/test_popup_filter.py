"""Pop-up filter tests (stdlib unittest). Nothing here touches a network, OBS or the game."""
import os, sys, unittest

KIT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))   # tests sit in advanced/tests
sys.path.insert(0, os.path.join(KIT, "chat"))
import popup_filter as pf  # noqa: E402

W = pf.load_words()


def m(text, author="Viewer1", source="youtube"):
    return {"source": source, "author": author, "text": text}


class Decide(unittest.TestCase):
    def shown(self, text, **kw):
        return pf.decide(m(text, **kw), W)

    def test_normal_chat_shows(self):
        for t in ["hi from the UK!", "can I get a summon please", "nice class", "Great stream :)", "how does the Warlock ride work?",
                  "assassin class is fun", "Scunthorpe is a town", "GG", "what time is it there?"]:
            self.assertEqual(self.shown(t), (True, "ok"), t)

    def test_links_hide(self):
        for t in ["see https://evil.example/x", "www.evil.com", "go to evil dot com", "evil(dot)com now", "bit.ly/abc", "win stuff at foo.xyz",
                  "discord.gg/abcd", "HTTP://X", "join t.me/foo", "visit wuber .io"]:
            ok, why = self.shown(t)
            self.assertFalse(ok, t)

    def test_blocked_words_hide_even_disguised(self):
        for t in ["this is shit", "f.u.c.k", "f u c k", "fuuuuck you", "sh1t", "$hit", "what a b!tch", "FUCKING hell", "shits"]:
            self.assertEqual(self.shown(t), (False, "blocked word"), t)

    def test_blocked_word_in_name_hides(self):
        self.assertEqual(self.shown("hello", author="xX_shit_Xx"), (False, "blocked word"))

    def test_long_and_spam_hide(self):
        self.assertEqual(self.shown("a" * 121)[0], False)
        self.assertEqual(self.shown("hahahahahahahaha")[0], False)
        self.assertFalse(self.shown("buy buy buy buy buy buy")[0])
        self.assertFalse(self.shown("one two one two one two one two one two")[0])
        self.assertTrue(self.shown("ha ha that was great")[0])
        self.assertEqual(self.shown("THIS IS ALL CAPS AND LOUD"), (False, "shouting"))
        self.assertEqual(self.shown("@a @b @c @d hi")[0], False)

    def test_hidden_characters_and_zalgo_hide(self):
        self.assertEqual(self.shown("hel\u200blo"), (False, "hidden characters"))
        self.assertEqual(self.shown("h\u0300\u0301\u0302\u0303ello")[0], False)
        self.assertEqual(self.shown("hi", author="bad\u202ename")[0], False)

    def test_unknown_source_and_junk_input_hide(self):
        for msg in [m("hi", source="discord"), m("hi", source="game"), m("hi", source=""), None, "hi", {}, {"source": "twitch"},
                    m(123), m("hi", author=None), m("   "), m("hi", author=" ")]:
            self.assertFalse(pf.decide(msg, W)[0], msg)

    def test_twitch_and_youtube_both_ok(self):
        self.assertTrue(self.shown("hi", source="Twitch")[0])
        self.assertTrue(self.shown("hi", source="YOUTUBE")[0])

    def test_empty_word_list_still_blocks_links(self):
        self.assertFalse(pf.decide(m("www.x.com"), [])[0])

    def test_word_list_file_has_words_and_no_comment_lines(self):
        self.assertGreaterEqual(len(W), 10)
        self.assertTrue(all(not w.startswith("#") for w in W))


class GateTests(unittest.TestCase):
    def test_cooldown_and_cap(self):
        now = [100.0]
        g = pf.Gate(W, per_person_s=8, per_minute=3, clock=lambda: now[0])
        self.assertTrue(g.check(m("one", author="A"))[0])
        self.assertEqual(g.check(m("two", author="A")), (False, "same person too soon"))
        now[0] += 9
        self.assertTrue(g.check(m("three", author="A"))[0])
        self.assertTrue(g.check(m("four", author="B"))[0])
        self.assertEqual(g.check(m("five", author="C")), (False, "too many a minute"))
        now[0] += 61
        self.assertTrue(g.check(m("six", author="C"))[0])

    def test_hidden_message_does_not_start_cooldown(self):
        g = pf.Gate(W, clock=lambda: 1.0)
        self.assertFalse(g.check(m("go to www.x.com", author="A"))[0])
        self.assertTrue(g.check(m("hello", author="A"))[0])


if __name__ == "__main__":
    unittest.main()
