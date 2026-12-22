-- May-I-open, group l (2.9.5): the Dialogue UI addon hides the game's interface while its NPC window (DUIQuestFrame) is open:
-- what opens by itself waits until it closes; a ride or driver note, the pay window and the player's own click never wait.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

local function npc(c, on) c.env.DUIQuestFrame = { IsShown = function() return on end } end

test("mayopen l: cards that open by themselves wait for the NPC window, then come", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	npc(c, true)
	for _, what in ipairs({ "bird", "inflight", "tip", "coach", "frontDoor", "crew", "raincheck", "milestone", "rank", "news", "toast",
		"weekly", "wuberHour", "helperNudge", "getHelper", "mageTip", "eatsOffer", "realmAsk", "size" }) do
		local may, why, who = UI.MayOpen(what)
		eq(may, false, what .. " waits") eq(why, "other", what .. ": the reason") eq(who, "npc", what .. ": for the NPC window")
	end
	c.W.Fire("MILESTONE", "first", { "first" })
	UI.Toast("Mia is online", "fav")
	w:advance(3)
	ok(not L.pop(c), "no milestone card behind the NPC window")
	eq(UI.ToastShowing(), false, "no favourite note either")
	npc(c, false)
	w:advance(30)
	eq(UI.MayOpen("size") or L.pop(c), true, "nothing is held by it any more")
	ok(c.W.UI.NpcWindowUp() == false, "the window is closed")
	T.clean(w)
end)

test("mayopen l: a held milestone card and a held favourite note come back after a talk of any length", function()
	local w, c = L.settled()
	L.noNews(w, c)
	npc(c, true)
	c.W.Fire("MILESTONE", "first", { "first" })
	w:advance(200)
	ok(not L.pop(c), "held")
	npc(c, false)
	w:advance(5)
	ok(L.pop(c), "the milestone card shows")
	T.clean(w)
	local w2, c2 = L.settled()
	L.noNews(w2, c2)
	npc(c2, true)
	c2.W.UI.Toast("Mia is online", "fav")
	w2:advance(200)
	eq(c2.W.UI.ToastShowing(), false, "held")
	npc(c2, false)
	w2:advance(2)
	eq(c2.W.UI.ToastShowing(), true, "the favourite note shows")
	T.clean(w2)
end)

test("mayopen l: the time spent with an NPC does not use up a waiting card's patience", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local ran = 0
	npc(c, true)
	c.W.UI.WhenMayOpen("size", function() ran = ran + 1 end, { every = 1, max = 10 })
	w:advance(60)
	eq(ran, 0, "held")
	npc(c, false)
	w:advance(3)
	eq(ran, 1, "it still comes, once")
	T.clean(w)
end)

test("mayopen l: the GLOW UP moment waits for the NPC window instead of giving up", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local M = c.W.Mod("FX.Moments")
	npc(c, true)
	c.W.Fire("DRIVE_GLOW", 3, 2, "baller")
	w:advance(60)
	ok(M.GlowPending(), "still waiting after a minute")
	eq(M.GlowRun(), nil, "nothing plays behind the NPC window")
	npc(c, false)
	w:advance(1)
	ok(M.GlowRun(), "the moment plays after the talk")
	T.clean(w)
end)

test("mayopen l: a paying rider, a summon, the pay window and a click never wait for the NPC window", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	npc(c, true)
	for _, what in ipairs({ "toastnow", "pay", "mini" }) do eq(UI.MayOpen(what), true, what .. " goes through") end
	ok(UI.Toast("Accept the summon to Orgrimmar!", "summon"), "a summon note shows at once")
	w:advance(10)
	ok(UI.Toast("Bob wants a summon", "request"), "a rider's request shows at once")
	T.clean(w)
end)

test("mayopen l: without Dialogue UI, or when its window changes shape, nothing is held", function()
	local w, c = L.settled()
	L.noNews(w, c)
	local UI = c.W.UI
	for _, f in ipairs({ false, "x", 5, {}, { IsShown = 1 }, { IsShown = function() error("boom") end }, { IsShown = function() end } }) do
		c.env.DUIQuestFrame = f or nil
		eq(UI.NpcWindowUp(), false, "not up: " .. type(f))
		eq(UI.MayOpen("size"), true, "nothing waits: " .. type(f))
	end
	T.clean(w)
end)
