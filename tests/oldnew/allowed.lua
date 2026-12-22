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
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "old", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "Ride home does not ask when a Mage was heard first; the press on Order asks at once (the script counts it)" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "new", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "the ask of the press, left out on both sides" },
	{ script = "Wuber Eats: an order made with the buttons of the buyer's card, accepted by the Mage's button", side = "old", road = "Bea Jones, addon messages",
		words = "~5350x1~", to = "~5350x2~", why = "an order starts with one stack, so the script's one press on + makes two" },
	{ script = "Wuber Eats: ordered, accepted, handed over; a no; one taken back; the Mage stops", side = "old", road = "Bea Jones, addon messages",
		words = "^.*E~1~e1~a~H$", why = "a Mage was listed before the ask found its quiet moment, so it had no purpose; the order still goes out in the same second" },
	{ script = "the clickers' board: a Warlock with a short crew asks, a player offers, another says they can click, both ends", side = "old", road = "Anita Lift, addon messages",
		words = "^.*E~1~e1~a~H$", why = "Ride home asks for Mages in a quiet moment, 3 to 10 s after the window opens (it is still sent: the script counts it)" },
	{ script = "the clickers' board: a Warlock with a short crew asks, a player offers, another says they can click, both ends", side = "new", road = "Anita Lift, addon messages",
		words = "^.*E~1~e1~a~H$", why = "the same ask, some seconds later: left out on both sides" },
}
