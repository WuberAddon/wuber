-- Messages changed on purpose, for the scripts of this folder (tests/lib/twin.lua, X.allow). Empty when this tree sends what
-- main sends. A line makes ONE script accept ONE change; everything else in that script must still be the same bytes:
--
--   { script = "the script's name, as X.same has it", side = "old", road = "addon messages",
--     words = "a Lua pattern", to = "what it becomes", why = "the change, in one sentence" },
--
-- side "old": main's message, rewritten to what this tree sends. side "new" without `to`: a message only this tree sends, taken
-- out before the comparison; side "old" without `to`: one that only main sends. road: a part of "<player>, <road>" (addon messages,
-- whispers, chat lines, clicked macros, invites, summons, trades). To see a record's words: WUBER_TWIN_SHOW=1.
-- A line that finds nothing to change is a failure. So once main has the change and the baseline names that commit, the line goes.
-- Old and new Wuber must still ride together (m_mixed_test.lua): there is no list for that.
return {
	{ script = "a raider asks for a summon and takes it back by the buttons of Ride home", side = "old", road = "addon messages",
		words = "CFG~1~0~5000~", to = "CFG~1~0~10000~", why = "1g is the lowest fare: a raid's settings carry the price a new driver starts with" },
}
