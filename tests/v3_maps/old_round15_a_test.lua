-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

local RIDER_TIP = "Pioneer: one of Wuber's first riders"
local DRIVER_TIP = "Pioneer Driver: one of Wuber's first drivers"

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

-- a world map / OpenMap pin's tooltip lines (UI.Map.Pins' Tooltip, the pin not placed)
local function pinTip(c, key, creator)
	local Pins = c.W.Mod("UI.Map.Pins")
	local pin = Pins.NewPin(c.env.UIParent)
	pin.key, pin.creator = key, creator
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	Pins.Tooltip(pin)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

local function tipOf(c, f)
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the frame has a tooltip")
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

-- a rider (Wuber) with Bob driving (Net-only), the app open on Home; lists set before the window opens
local function riderWorld(riders, drivers, spot)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, BOB, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = spot })
	local restore = fake(r, riders, drivers)
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, restore
end

-- the colour (r, g, b) of the line holding text in a client's GameTooltip
local function tipColour(c, text)
	local s = S[c.env.GameTooltip]
	for i, l in ipairs(s.tipLines or {}) do
		if tostring(l):find(text, 1, true) then
			local m = (s.tipMeta or {})[i] or {}
			return m[1], m[2], m[3]
		end
	end
end

test("r15 a: the world map pin's Pioneer line has the theme's Pioneer colour (driver and rider)", function()
	local w, r, restore = riderWorld({}, { BOB })
	local Th = r.W.Theme
	local pt = pinTip(r, "bob stone")
	ok(pt:find(DRIVER_TIP, 1, true), "the driver line: " .. pt)
	local er, eg, eb = Th.RGB(Th.PIONEER.driver.colour)
	local cr, cg, cb = tipColour(r, DRIVER_TIP)
	eq(cr, er, "driver line red")
	eq(cg, eg, "driver line green")
	eq(cb, eb, "driver line blue")
	restore()
	restore = fake(r, { BOB }, {})
	pt = pinTip(r, "bob stone")
	ok(pt:find(RIDER_TIP, 1, true), "the rider line: " .. pt)
	er, eg, eb = Th.RGB(Th.PIONEER.rider.colour)
	cr, cg, cb = tipColour(r, RIDER_TIP)
	eq(cr, er, "rider line red")
	eq(cg, eg, "rider line green")
	eq(cb, eb, "rider line blue")
	restore()
	T.clean(w)
end)

test("r15 a: the founder's look wins - a founder on the lists gets the crown and no Pioneer badge or line", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	local restore = fake(r, { ANITA }, { ANITA })
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	local card = r.W.UI.state.cards["anita lift"]
	ok(card, "Anita's card")
	ok(not (card.pioneer and card.pioneer:IsShown()), "no Pioneer badge on a founder's card")
	-- (design 2) the crown after the name is gone: the Founder badge and the tooltip say it
	ok(not (card.crown and card.crown:IsShown()), "no crown after the name")
	ok(card.tag and card.tag:IsShown() and card.tag:GetText() == "Founder", "the Founder badge")
	ok(tipOf(r, card):find("A Wuber founder. Wuber was made by this driver's team.", 1, true), "the crown's words are in the tooltip")
	ok(not tipOf(r, card):find("Pioneer", 1, true), "no Pioneer line")
	local t = pinTip(r, "anita lift", true)
	ok(t:find("Wuber founder", 1, true) and not t:find("Pioneer", 1, true), "map pin: founder only: " .. t)
	restore()
	T.clean(w)
end)
