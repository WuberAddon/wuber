-- Version 3, the cards that come by themselves on the screen (UI.Coach, UI.Tips): where they stand, when they go, and that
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
	opts.frontDoor = not it.door
	local c = T.rider(w, T.TESTCHAR, opts)
	local W = c.W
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

test("v3 cards: none of the four is built at login or with the window shut", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(30)
	for _, it in ipairs(CARDS) do eq(rawget(c.env, it.frame), nil, it[1]) end
	T.clean(w)
end)

for _, it in ipairs(CARDS) do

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

end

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

test("v3 cards: the guide's and the tip's lines keep the usual room to the buttons under them", function()
	local w = T.newWorld()
	local c = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR" })
	w:advance(10)
	local W, want = c.W, c.W.Theme.Look("gap.big")
	local function check(what, card)
		w:advance(1)
		ok(card and H.visible(card), "control: " .. what .. " is up")
		local head, main = H.rect(card.head), H.rect(card.main)
		local room = head.b - (main.b + main.h)
		ok(math.abs(room - want) < 0.6, what .. ": " .. room .. " and " .. want)
	end
	W.db.sizeAsked = true
	W.UI.Toggle(true)
	w:advance(5)
	W.UI.ReplayCoach()
	check("the guide", wait(w, 60, function() return up(c, CARDS[1]) end))
	W.UI.EndCoach()
	w:advance(1)
	W.Mod("UI.Tips").ShowNow()
	check("the tip", W.Mod("UI.Tips").Card())
	T.clean(w)
end)
