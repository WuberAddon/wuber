-- Cases taken out of tests/drive/danger_words_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H, clean = T.test, T.eq, T.ok, T.H, T.clean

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

local function noPvP(text, what)
	ok(not tostring(text):find("PvP", 1, true), what .. " never says PvP: " .. tostring(text))
end

local function colourOf(r, fs, token)
	local a, b, c = fs:GetTextColor()
	local x, y, z = r.W.Theme.RGB(token)
	return math.abs(a - x) < 0.01 and math.abs(b - y) < 0.01 and math.abs(c - z) < 0.01
end

test("danger words: the booking sheet's danger card is amber for enemies seen, red for a fight, with no PvP (as drawn)", function()
	local w, r, d = setup()
	d.danger, d.dangerSecs = 1, 30
	r.W.UI.Show("confirm", "mia runner")
	w:advance(1.5)
	local s = r.W.UI.state.screens.confirm
	local tip = s.danger.wuberTip
	ok(H.visible(s.danger), "the danger card")
	eq(s.danger.head.wuberText, HEAD, "head")
	eq(tip.title(), HEAD, "its tooltip's head")
	noPvP(tip.title() .. tostring(tip.text()), "the card's tooltip")
	ok(colourOf(r, s.danger.head, "amber") and colourOf(r, s.danger.mark, "amber"), "amber at level 1")
	d.danger, d.dangerSecs = 2, 120
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(colourOf(r, s.danger.head, "red") and colourOf(r, s.danger.mark, "red"), "red at level 2")
	noPvP(s.danger.head.wuberText, "head")
	noPvP(s.danger.body.wuberText, "body")
	clean(w)
end)
