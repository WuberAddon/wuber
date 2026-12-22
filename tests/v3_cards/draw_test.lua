-- Version 3, the cards that come by themselves on the screen (UI.Coach, UI.Tips, UI.WhatsNew): where they stand, when they go, and that
-- going for the game's sake is never the same as "seen". What they show and what their buttons do: data_test.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- one scene for each card: what is saved, the frame's name, seen(c): is it done with?, answer(card): the button that ends it
local CARDS = {
	{ "the guide", { coach = false, sizeAsked = true, tipsOn = false }, frame = "WuberGuideCard",
		seen = function(c) return c.W.db.coach == true end, answer = function(card) return card.skip end },
	{ "the front door", { coach = true, sizeAsked = true, tipsOn = false }, door = true, frame = "WuberFrontDoorCard",
		seen = function(c) return c.W.Char().frontDoor == true end, answer = function(card) return card.skip end },
	{ "the size card", { coach = true, tipsOn = false }, frame = "WuberSizeCard",
		seen = function(c) return c.W.db.sizeAsked == true end, answer = function(card) return card.done end },
	{ "the tip", { coach = true, sizeAsked = true }, frame = "WuberTipCard",
		seen = function(c) return next(c.W.db.tipsSeen or {}) ~= nil end, stays = true, answer = function(card) return card.x end },
	{ "What's new", { coach = true, sizeAsked = true, tipsOn = false, newsSeen = "2.4.1" }, frame = "WuberNewsCard", news = true,
		seen = function(c) return c.W.db.newsSeen ~= "2.4.1" end, answer = function(card) return card.x end },
}

local function copy(t)
	local o = {}
	for k, v in pairs(t) do o[k] = v end
	return o
end

local function login(it, opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = { Wuber = copy(it[2]) }
	opts.saved.Wuber.newsSeen = opts.saved.Wuber.newsSeen or "99.0.0" -- (What's new goes first where it is due)
	opts.frontDoor = not it.door
	local c = T.rider(w, T.TESTCHAR, opts)
	local W = c.W
	if it.news then W.Mod("UI.WhatsNew").NOTES[W.Mod("UI.WhatsNew").Version()] = { "One new line for the test.", "And one more." } end
	return w, c, W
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
	local w, c, W = login(it, opts)
	T.settle(w)
	W.UI.Toggle(true)
	if opts and opts.before then opts.before(c, w) end
	return w, c, wait(w, 40, function() return up(c, it) end)
end

local function apart(a, b)
	return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
end

test("v3 cards: none of the five is built at login or with the window shut", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsSeen = "99.0.0" } } })
	w:advance(30)
	for _, it in ipairs(CARDS) do eq(rawget(c.env, it.frame), nil, it[1]) end
	T.clean(w)
end)

for _, it in ipairs(CARDS) do
	test("v3 cards: " .. it[1] .. " stands beside the window, whole on the screen, over no button that asks, pays or summons", function()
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

	test("v3 cards: " .. it[1] .. " goes in a fight and at the game's summon question, unseen, and comes back", function()
		local w, c, card = shown(it)
		ok(card, "it stands")
		w:enterCombat(c)
		w:advance(0.5)
		ok(not up(c, it), "gone in a fight")
		eq(it.seen(c), false, "not seen by that")
		w:advance(20)
		ok(not up(c, it), "and it stays away while the fight lasts")
		w:leaveCombat(c)
		if not wait(w, 45, function() return up(c, it) end) then
			c.W.UI.Toggle(false) w:advance(1) c.W.UI.Toggle(true)
			ok(wait(w, 45, function() return up(c, it) end), "it comes back after the fight")
		end
		-- a stranger's summon, no ride of Wuber's: the game asks
		w:addBot("Stranger", { class = "WARLOCK" })
		w:summon({ player = w:player("Stranger") }, T.TESTCHAR)
		ok(not up(c, it), "gone at once at the summon question")
		w:advance(10)
		ok(not up(c, it), "and it stays away while that waits for an answer")
		eq(it.seen(c), false, "not seen by that")
		T.clean(w)
	end)

	test("v3 cards: " .. it[1] .. " does not start in a fight", function()
		local w, c = login(it)
		T.settle(w)
		c.W.UI.Toggle(true)
		w:advance(0.1)
		if up(c, it) then rawget(c.env, it.frame):Hide() end
		w:enterCombat(c)
		w:advance(20)
		ok(not up(c, it), "nothing came up")
		T.clean(w)
	end)

	test("v3 cards: " .. it[1] .. " gives way to the game's own box; not while the mouse is on it", function()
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

	test("v3 cards: " .. it[1] .. ", once answered, does not come back", function()
		local w, c, card = shown(it)
		ok(card, "it stands")
		w:advance(1)
		c:clickOn(it.answer(card))
		w:advance(1)
		ok(not up(c, it), "gone")
		ok(it.seen(c), "answered")
		if not it.stays then -- (the next login has the next tip)
			c.W.UI.Toggle(false) w:advance(2) c.W.UI.Toggle(true)
			w:advance(20)
			ok(not up(c, it), "not again")
		end
		T.clean(w)
	end)
end

test("v3 cards: a player's tips of an older version stay seen, whatever they were called there", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, sizeAsked = true, newsSeen = "99.0.0",
		tipsSeen = { fly_or_summon = true, world_view = true, bounty = true, old_tip_gone = true } } } })
	c.W.Char().frontDoor = true
	T.settle(w)
	c.W.UI.Toggle(true)
	local Tips = c.W.Mod("UI.Tips")
	ok(wait(w, 30, function() return Tips.Card() and Tips.Card().open end), "a tip comes")
	eq(Tips.state.current.id, "passphrase", "the first one not seen yet")
	for _, id in ipairs({ "fly_or_summon", "world_view", "bounty", "old_tip_gone" }) do eq(c.W.db.tipsSeen[id], true, id .. " stays seen") end
	T.clean(w)
end)

test("v3 cards: a double click on Next turns one step of the guide, on Next tip one tip, on Read more only opens the list", function()
	local w, c, card = shown(CARDS[1])
	eq(c.W.Mod("UI.Coach").Kept.guide.step, 1)
	w:advance(1)
	c:clickOn(card.next) w:advance(0.1) c:clickOn(card.next)
	eq(c.W.Mod("UI.Coach").Kept.guide.step, 2, "one step")
	T.clean(w)
	w, c, card = shown(CARDS[4])
	w:advance(1)
	c:clickOn(card.next) w:advance(0.1) c:clickOn(card.next)
	local n = 0
	for _ in pairs(c.W.db.tipsSeen) do n = n + 1 end
	eq(n, 2, "the first tip and the next one, no third")
	T.clean(w)
	w, c, card = shown(CARDS[5])
	w:advance(1)
	c:clickOn(card.got) w:advance(0.1) c:clickOn(card.got)
	w:advance(0.5)
	ok(up(c, CARDS[5]) and card.expanded, "the list stands")
	eq(CARDS[5].seen(c), false, "and was not closed by the second click")
	T.clean(w)
end)

test("v3 cards: a button counts for what it was shown under", function()
	local w, c, card = shown(CARDS[4])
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

test("v3 cards: the size card keeps beside the window at every size it is asked for, and waits where a wide window leaves no room", function()
	for _, screen in ipairs({ { 1366, 768 }, { 1920, 1080 }, { 2560, 1440 } }) do
		local w, c, card = shown(CARDS[3], { screenW = screen[1], screenH = screen[2] })
		local tag = screen[1] .. "x" .. screen[2]
		if card then
			for _, size in ipairs({ "large", "small", "fit", "medium", "large" }) do
				for _, b in ipairs(card.seg.buttons) do if b.value == size and card.open then c:clickOn(b) end end
				ok(not card.open or apart(H.rect(card), H.rect(c.env.WuberFrame)), tag .. " " .. size .. ": at once")
				w:advance(1)
				ok(not card.open or apart(H.rect(card), H.rect(c.env.WuberFrame)), tag .. " " .. size .. ": a moment later")
			end
		end
		T.clean(w)
	end
	-- a wide window over nearly the whole screen: no room, so it is not asked and not counted as asked
	local w, c = login(CARDS[3], { screenW = 1366, screenH = 768 })
	T.settle(w)
	c.wide = true
	c.W.UI.Toggle(true)
	w:advance(1)
	if not c.W.UI.Fold.IsUnfolded() then c.W.UI.Fold.Toggle() end
	w:advance(20)
	local win = H.rect(c.env.WuberFrame)
	local card = rawget(c.env, "WuberSizeCard")
	if card and card.open then ok(apart(H.rect(card), win), "beside the wide window") else eq(c.W.db.sizeAsked, nil, "still to be asked") end
	T.clean(w)
end)

test("v3 cards: the first Escape closes the tip and the front door, the second the window", function()
	for _, i in ipairs({ 2, 4 }) do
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

test("v3 cards: What's new says where it stands when it comes, grows or moves, and not at every look", function()
	local w, c, W = login(CARDS[5])
	local told = 0
	W.Listen("NEWS_MOVED", function() told = told + 1 end)
	T.settle(w)
	W.UI.Toggle(true)
	local card = wait(w, 40, function() return up(c, CARDS[5]) end)
	ok(card, "it stands")
	w:advance(1)
	local n = told
	ok(n >= 1, "told when it came")
	w:advance(10)
	eq(told, n, "not told again while nothing moves")
	c:clickOn(card.got)
	w:advance(1)
	ok(told > n, "told when it grew")
	T.clean(w)
end)

test("v3 cards: a card that only stands there asks for nothing at every look", function()
	local w, c, card = shown(CARDS[4])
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

test("v3 cards: closed and opened again at once, many times, a card is still looked at by one timer", function()
	local w, c, card = shown(CARDS[4])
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
