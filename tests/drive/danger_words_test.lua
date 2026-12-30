local T = ...
local test, eq, ok, H, clean = T.test, T.eq, T.ok, T.H, T.clean
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

-- 2.7.2: the danger shield says what it means. The word "PvP" (also a realm type) is on no part of it: the driver
-- card and its tooltip, the booking sheet's danger card, the ride alert or the driver's own chip. The card shows the
-- word "Danger" beside the shield: amber for enemies seen, red for a fight.

local HEAD = "Danger at the landing spot"
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	Daylight.attach(H, w, r, { unitFrames = true })
	w:advance(15)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 5000,
		state = "open", team = 3, service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.drivers["mia runner"]
end

-- (words wrap as the game draws them: the shipped fonts' own widths)
local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
local function wrapping(fn)
	return function()
		H.textMetrics = TL
		local ran, err = pcall(fn)
		H.textMetrics = nil
		if not ran then error(err, 0) end
	end
end

local function noPvP(text, what)
	ok(not tostring(text):find("PvP", 1, true), what .. " never says PvP: " .. tostring(text))
end

local function colourOf(r, fs, token)
	local a, b, c = fs:GetTextColor()
	local x, y, z = r.W.Theme.RGB(token)
	return math.abs(a - x) < 0.01 and math.abs(b - y) < 0.01 and math.abs(c - z) < 0.01
end

test("danger words: the warning's head is 'Danger at the landing spot' at both levels", function()
	local w, r = setup()
	eq((r.W.UI.DangerLine(1, nil, "Mia")), HEAD, "enemies seen")
	eq((r.W.UI.DangerLine(2, 120, "Mia")), HEAD, "a fight")
	clean(w)
end)

test("danger words: the driver card says Danger beside the shield, amber then red, and its tooltip has no PvP", function()
	local w, r, d = setup()
	for _, case in ipairs({ { 1, "amber" }, { 2, "red" } }) do
		d.danger, d.dangerSecs = case[1], 60
		r.W.UI.Refresh(true)
		w:advance(1)
		local c = r.W.UI.state.cards["mia runner"]
		ok(c and c.shield and H.visible(c.shield), "the shield shows at level " .. case[1])
		ok(c.subText:find("Danger", 1, true), "with its word: " .. c.subText)
		local code = r.W.Theme.Code(case[2] == "red" and "danger2" or "danger1")
		ok(c.sub:GetText():find(code .. "Danger", 1, true), "level " .. case[1] .. " is " .. case[2])
		local tip = c.shield.wuberTip
		eq(tip.title, HEAD, "the tooltip's head")
		noPvP(tip.title, "the tooltip's head")
		noPvP(type(tip.text) == "function" and tip.text(c.shield) or tip.text, "the tooltip's words")
	end
	d.danger = 0
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not r.W.UI.state.cards["mia runner"].shield:IsShown(), "no danger: nothing")
	clean(w)
end)

test("danger words: the booking sheet's danger card is amber for enemies seen, red for a fight, with no PvP", function()
	local w, r, d = setup()
	d.danger, d.dangerSecs = 1, 30
	r.W.UI.Show("confirm", "mia runner")
	w:advance(1.5)
	-- the warning's head, wherever the driver's page draws it
	local function head()
		return P.says(r, HEAD) or error("the page doesn't say \"" .. HEAD .. "\": " .. P.words(r))
	end
	ok(colourOf(r, head(), "amber"), "amber at level 1")
	noPvP(P.words(r), "the page")
	d.danger, d.dangerSecs = 2, 120
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(colourOf(r, head(), "red"), "red at level 2")
	noPvP(P.words(r), "the page in a fight")
	clean(w)
end)

test("danger words: the ride alert and the driver's chip say danger, not PvP", function()
	local w, r = setup()
	for _, key in ipairs({ "Danger nearby", "Danger nearby · riders are warned" }) do
		noPvP(r.W.L[key], key)
	end
	for _, path in ipairs({ "Wuber/UI/Rider/Cards.lua", "Wuber/UI/Rider/Confirm.lua", "Wuber/UI/Rider/Ride.lua",
		"Wuber/UI/Driver/State.lua", "Wuber/UI/Driver/Build.lua", "Wuber/UI/Driver/Draw.lua", "Wuber/UI/Driver/Console.lua" }) do
		local f = assert(io.open(T.dir .. "/../" .. path, "rb"))
		local src = f:read("*a")
		f:close()
		for words in src:gmatch('W%.L%["([^"]*)"%]') do noPvP(words, path) end
		for words in src:gmatch('W%.Lf%("([^"]*)"') do noPvP(words, path) end
	end
	clean(w)
end)

test("danger words: on a card with a long name the shield and its word overlap neither the name nor the price", wrapping(function()
	local w, r, d = setup()
	d.danger, d.dangerSecs = 2, 60
	d.service = "Thunderstrikes Extraordinary Summoning Service"
	d.price = 1234567
	r.W.UI.Refresh(true)
	w:advance(2)
	local c = r.W.UI.state.cards["mia runner"]
	local function apart(a, b)
		a, b = H.rect(a), H.rect(b)
		return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
	end
	local box, whole = H.rect(c.shield), H.rect(c)
	ok(box.l >= whole.l - 0.5 and box.l + box.w <= whole.l + whole.w + 0.5, "inside the card")
	ok(apart(c.shield, c.price), "clear of the price")
	ok(apart(c.shield, c.heart), "clear of the heart")
	-- (the name's box is as wide as its longest line may be; the shield stands behind its first line as drawn)
	local name = c.title:GetLeft() + c.title:GetStringWidth()
	ok(apart(c.shield, c.title) or c.shield:GetLeft() >= name - 0.5, "clear of the name")
	clean(w)
end))
