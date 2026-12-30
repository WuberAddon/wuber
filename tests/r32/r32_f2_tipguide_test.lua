-- Round 32 group F, wave 2 (f2): REV-r28-2 a tip that is asked for (/wuber tips; the row in Help went in 3.0.0) shows alone, never the guide with it; the guide (Help > Replay since
-- 3.0.0) and the tip card never show together.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA = "mia runner"

local function login(w, saved)
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } } })
	w:advance(15)
	local W = c.W
	W.drivers = W.drivers or {}
	W.drivers[MIA] = { name = "Mia Runner", key = MIA, dest = "Ratchet", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = c.env.GetTime() }
	return c, W, W.Mod("UI.Tips"), W.Mod("UI.Kit").ui
end

local function cardUp(Mod)
	local c = Mod.Card()
	return c and H.visible(c) and true or false
end

test("r32 f2: REV-r28-2 a tip asked for by a player who never saw the guide: the tip alone; Replay asked for while it is up: the guide waits until it has gone", function()
	local w = T.newWorld()
	local _, W, Mod, ui = login(w, { Wuber = {} })
	local shown, why = Mod.ShowNow()
	w:advance(3)
	eq(shown, true, "it says it showed")
	eq(why, nil, "no reason given")
	ok(cardUp(Mod), "the tip card shows")
	ok(not ui.coaching, "the guide is not up at the same time")
	ok(not (ui.coach and H.visible(ui.coach)), "no guide bubble on screen")
	W.UI.ReplayCoach()
	w:advance(3)
	ok(cardUp(Mod), "the tip still shows")
	ok(not (ui.coach and H.visible(ui.coach)), "the guide waits for it")
	-- the tip closed: the guide that was asked for comes
	Mod.Hide()
	w:advance(4)
	ok(ui.coaching == true and H.visible(ui.coach), "the guide starts")
	ok(not cardUp(Mod), "and no tip card with it")
	eq(select(2, Mod.ShowNow()), "coach", "a tip asked for now is refused")
	T.clean(w)
end)
