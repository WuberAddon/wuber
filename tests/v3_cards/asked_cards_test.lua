-- Version 3, the guide and the tip card (UI.Coach, UI.Tips): neither comes by itself (3.0.0), only when the player asks in Help; where they
-- stand, when they go, and that going for the game's sake is never the same as "seen". What they show and what their buttons do: data_test.lua.
-- (draw_test.lua beside this file is from the time they came by themselves.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- one scene for each card: the frame's name, ask(c): what Help's row does, seen(c): is it done with?, answer(card): the button that ends it
local CARDS = {
	{ "the guide", frame = "WuberGuideCard", ask = function(c) c.W.UI.ReplayCoach() end, back = true, -- (asked for, so it comes back by itself)
		seen = function(c) return c.W.db.coach == true end, answer = function(card) return card.skip end },
	{ "the tip", frame = "WuberTipCard", ask = function(c) return c.W.Mod("UI.Tips").ShowNow() end,
		seen = function(c) return next(c.W.db.tipsSeen or {}) ~= nil end, answer = function(card) return card.x end },
}

local function login(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = { Wuber = { coach = true } }
	local c = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	c.W.UI.Toggle(true)
	return w, c
end

local function up(c, it)
	local f = rawget(c.env, it.frame)
	return f and f.open and H.visible(f) and f or nil
end

local function wait(w, secs, what)
	for _ = 1, secs * 2 do
		if what() then return what() end
		w:advance(0.5)
	end
end

-- the scene played until its card stands
local function shown(it, opts)
	local w, c = login(opts)
	if opts and opts.before then opts.before(c, w) end
	it.ask(c)
	return w, c, wait(w, 40, function() return up(c, it) end)
end

local function apart(a, b)
	return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
end

test("v3 asked cards: neither comes by itself: not at login, not with the window, not the first time ever, not after a reload", function()
	for _, saved in ipairs({ {}, { coach = false }, { coach = true, tipsOn = true } }) do
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = saved }, frontDoor = true })
		w:advance(30)
		c.W.UI.Toggle(true)
		w:advance(60)
		c.W.UI.Toggle(false)
		c = w:reload(c)
		w:advance(10)
		c.W.UI.Toggle(true)
		w:advance(60)
		for _, it in ipairs(CARDS) do eq(rawget(c.env, it.frame), nil, it[1]) end
		T.clean(w)
	end
end)

for _, it in ipairs(CARDS) do
	test("v3 asked cards: " .. it[1] .. " stands beside the window, whole on the screen, over no button that asks, pays or summons", function()
		local stood = 0
		for _, at in ipairs({ { 1366, 768, 0.8 }, { 1920, 1080, 1.25 }, { 2560, 1440, 0.8 }, { 3440, 1440, 1.25 } }) do
			local w, c, card = shown(it, { screenW = at[1], screenH = at[2], before = function(c) c.W.db.scale = at[3] c.W.UI.Refresh(true) end })
			local tag = ("%s at %dx%d, size %s"):format(it[1], at[1], at[2], at[3])
			if card then
				stood = stood + 1
				w:advance(1)
				local a, s = H.rect(card), H.rect(c.env.UIParent)
				ok(apart(a, H.rect(c.env.WuberFrame)), tag .. ": over the window")
				ok(a.l >= s.l - 0.5 and a.b >= s.b - 0.5 and a.l + a.w <= s.l + s.w + 0.5 and a.b + a.h <= s.b + s.h + 0.5, tag .. ": not whole on the screen")
				eq(c.W.Mod("UI.Coach").StandsOn(card), nil, tag)
			else
				eq(it.seen(c), false, tag .. ": it had no room, so it is not seen")
			end
			T.clean(w)
		end
		ok(stood >= 3, "it stood on " .. stood .. " of 4 screens")
	end)

	test("v3 asked cards: " .. it[1] .. " goes in a fight and at the game's summon question, unseen, and can be had again", function()
		local w, c, card = shown(it)
		ok(card, "it stands")
		w:enterCombat(c)
		w:advance(0.5)
		ok(not up(c, it), "gone in a fight")
		eq(it.seen(c), false, "not seen by that")
		w:advance(20)
		ok(not up(c, it), "and it stays away while the fight lasts")
		w:leaveCombat(c)
		w:advance(5)
		if not it.back then
			ok(not up(c, it), "asked for once, it does not come back by itself")
			it.ask(c)
		end
		ok(wait(w, 45, function() return up(c, it) end), "it comes back after the fight")
		-- a stranger's summon, no ride of Wuber's: the game asks
		w:addBot("Stranger", { class = "WARLOCK" })
		w:summon({ player = w:player("Stranger") }, T.TESTCHAR)
		ok(not up(c, it), "gone at once at the summon question")
		w:advance(10)
		ok(not up(c, it), "and it stays away while that waits for an answer")
		eq(it.seen(c), false, "not seen by that")
		T.clean(w)
	end)

	test("v3 asked cards: " .. it[1] .. " does not start in a fight", function()
		local w, c = login()
		w:enterCombat(c)
		it.ask(c)
		w:advance(20)
		ok(not up(c, it), "nothing came up")
		T.clean(w)
	end)

	test("v3 asked cards: " .. it[1] .. " gives way to the game's own box; not while the mouse is on it", function()
		local w, c, card = shown(it)
		ok(card, "it stands")
		w:advance(1)
		local box = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		local was = rawget(c.env, "StaticPopup1")
		rawset(c.env, "StaticPopup1", box)
		c:hoverOn(card)
		box:SetAllPoints(card)
		w:advance(1)
		ok(up(c, it), "the mouse is on it: it does not jump away from under the click")
		c:moveMouse(1, 1)
		w:advance(0.6)
		ok(not up(c, it), "gone")
		eq(it.seen(c), false, "not seen by that")
		rawset(c.env, "StaticPopup1", was)
		T.clean(w)
	end)

	test("v3 asked cards: " .. it[1] .. ", once answered, does not come back", function()
		local w, c, card = shown(it)
		ok(card, "it stands")
		w:advance(1)
		c:clickOn(it.answer(card))
		w:advance(1)
		ok(not up(c, it), "gone")
		ok(it.seen(c), "answered")
		c.W.UI.Toggle(false) w:advance(2) c.W.UI.Toggle(true)
		w:advance(20)
		ok(not up(c, it), "not again")
		T.clean(w)
	end)
end

test("v3 asked cards: a player's tips of an older version stay seen, whatever they were called there", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true,
		tipsSeen = { fly_or_summon = true, world_view = true, bounty = true, old_tip_gone = true } } } })
	T.settle(w)
	c.W.UI.Toggle(true)
	w:advance(3)
	local Tips = c.W.Mod("UI.Tips")
	ok(Tips.ShowNow() and Tips.Card().open, "a tip comes when it is asked for")
	eq(Tips.state.current.id, "passphrase", "the first one not seen yet")
	for _, id in ipairs({ "fly_or_summon", "world_view", "bounty", "old_tip_gone" }) do eq(c.W.db.tipsSeen[id], true, id .. " stays seen") end
	T.clean(w)
end)

test("v3 asked cards: a double click on Next turns one step of the guide, on Next tip one tip", function()
	local w, c, card = shown(CARDS[1])
	eq(c.W.Mod("UI.Coach").Kept.guide.step, 1)
	w:advance(1)
	c:clickOn(card.next) w:advance(0.1) c:clickOn(card.next)
	eq(c.W.Mod("UI.Coach").Kept.guide.step, 2, "one step")
	T.clean(w)
	w, c, card = shown(CARDS[2])
	w:advance(1)
	c:clickOn(card.next) w:advance(0.1) c:clickOn(card.next)
	local n = 0
	for _ in pairs(c.W.db.tipsSeen) do n = n + 1 end
	eq(n, 2, "the first tip and the next one, no third")
	T.clean(w)
end)

test("v3 asked cards: a button counts for what it was shown under", function()
	local w, c, card = shown(CARDS[2])
	w:advance(1)
	local Tips = c.W.Mod("UI.Tips")
	local first = Tips.state.current.id
	Tips.NextTip()
	local second = Tips.state.current.id
	Tips.Acts.next(first)
	Tips.Acts.show(first)
	eq(Tips.state.current.id, second, "a click meant for the tip before does nothing")
	ok(card.open, "and the card stands")
	T.clean(w)
end)

test("v3 asked cards: the first Escape closes the tip, the second the window", function()
	for _, i in ipairs({ 2 }) do
		local w, c, card = shown(CARDS[i])
		ok(card, CARDS[i][1])
		w:advance(1)
		c:pressEscape()
		w:advance(1)
		ok(not up(c, CARDS[i]), CARDS[i][1] .. " is closed")
		ok(c.W.UI.IsShown(), "the window stays")
		c:pressEscape()
		w:advance(1)
		ok(not c.W.UI.IsShown(), "and goes with the next one")
		local n = 0
		for _, name in ipairs(c.env.UISpecialFrames) do if name == "WuberFrame" then n = n + 1 end end
		eq(n, 1, "the window is in the game's list once")
		T.clean(w)
	end
end)

test("v3 asked cards: a card that only stands there asks for nothing at every look", function()
	local w, c, card = shown(CARDS[2])
	w:advance(2)
	local laid, set = 0, 0
	local layout, point = card.column.Layout, card.SetPoint
	card.column.Layout = function(...) laid = laid + 1 return layout(...) end
	card.SetPoint = function(...) set = set + 1 return point(...) end
	w:advance(10)
	eq(laid, 0, "not laid out again")
	eq(set, 0, "not placed again")
	card.column.Layout, card.SetPoint = nil, nil
	T.clean(w)
end)

test("v3 asked cards: closed and opened again at once, many times, a card is still looked at by one timer", function()
	local w, c, card = shown(CARDS[2])
	local Tips = c.W.Mod("UI.Tips")
	for _ = 1, 5 do Tips.Hide() ok(Tips.ShowNow(), "a tip shows") end
	w:advance(1)
	local looks, over = 0, card.IsMouseOver
	card.IsMouseOver = function(...) looks = looks + 1 return over(...) end
	w:advance(5)
	ok(looks > 0 and looks <= 30, "looked at " .. looks .. " times in 5 s (four a second, and one more by UI.Float)")
	card.IsMouseOver = nil
	T.clean(w)
end)

test("v3 asked cards: a tip, and the line after the last one", function()
	local w, c = login()
	local W = c.W
	local Mod = W.Mod("UI.Tips")
	local tip = W.Mod("UI.TipTexts").list[1]
	local d = Mod.Data({ tip = tip, place = 1, of = 14 })
	eq(d.step, "Tip 1 of 14")
	eq(d.title .. " " .. d.line, tip.text, "the whole tip")
	eq(d.main.label .. "/" .. d.quiet.label, "Show me/Next tip")
	eq(d.never, nil, "there is nothing to turn off: a tip comes only when it is asked for")
	eq(d.main.arg, tip.id, "Show me shows the tip it stands under")
	Mod.Data({ say = "done" }, d)
	eq(d.title .. ". " .. d.line, Mod.DONE_LINE)
	eq(d.main or d.quiet or d.step, nil, "a line has no buttons")
	T.clean(w)
end)

test("v3 asked cards: tips: Eligible filters by WindowWide and Advanced", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	local origList = TextsMod.list
	local origWide = UI.WindowWide
	local origFits = UI.Fold and UI.Fold.Fits
	local origAdv = W.Advanced
	TextsMod.list = {
		{ id = "t-basic", text = "Basic tip" },
		{ id = "t-adv", text = "Advanced tip", advanced = true },
		{ id = "t-world", text = "World tip", screen = "world" },
	}

	if UI.Fold then UI.Fold.Fits = function() return true end end
	UI.WindowWide = function() return false end
	W.Advanced = function() return false end
	local list1 = TipsMod.Eligible()
	eq(#list1, 1, "only basic tip eligible when narrow and simple")
	eq(list1[1].id, "t-basic", "basic tip kept")

	UI.WindowWide = function() return true end
	W.Advanced = function() return true end
	local list2 = TipsMod.Eligible()
	eq(#list2, 3, "all three tips eligible when wide and advanced")

	TextsMod.list = origList
	UI.WindowWide = origWide
	if UI.Fold then UI.Fold.Fits = origFits end
	W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Tips.lua:156 (negate if: Next skips seen tips and returns first unseen)
-- (3.0.0) there is no switch and no "why not" for tips any more: when all are seen, the next ask begins again
test("v3 asked cards: tips: Next skips the seen ones, and an ask begins again when all were seen", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	local origList = TextsMod.list
	TextsMod.list = {
		{ id = "t1", text = "First tip" },
		{ id = "t2", text = "Second tip" },
	}
	W.db.coach = true
	W.db.tipsSeen = { t1 = true }

	local nxt, idx, total = TipsMod.Next()
	eq(nxt and nxt.id, "t2", "Next skips seen tip t1 and returns t2")
	eq(idx, 2, "index is 2")
	eq(total, 2, "total is 2")

	W.db.tipsSeen = { t1 = true, t2 = true }
	eq(TipsMod.Next(), nil, "Next returns nil when all tips seen")
	W.UI.Toggle(true)
	w:advance(3)
	eq(TipsMod.ShowNow(), true, "asked for: it shows")
	eq(W.db.tipsSeen.t1, true, "the first one again")
	eq(W.db.tipsSeen.t2, nil, "and the second is new again")

	TextsMod.list = origList
	T.clean(w)
end)
