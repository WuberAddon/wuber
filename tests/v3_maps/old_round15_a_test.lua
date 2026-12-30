-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB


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

test("r15 a: the world map pin's card has no Pioneer line (3.0.0: four lines at the most, the driver's page says it)", function()
	local w, r, restore = riderWorld({}, { BOB })
	local pt = pinTip(r, "bob stone")
	ok(#pt > 0 and not pt:find("Pioneer", 1, true), "a Pioneer driver: " .. pt)
	restore()
	restore = fake(r, { BOB }, {})
	pt = pinTip(r, "bob stone")
	ok(#pt > 0 and not pt:find("Pioneer", 1, true), "a Pioneer rider: " .. pt)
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
	ok(#t > 0 and not t:find("Pioneer", 1, true), "map pin: no Pioneer line: " .. t)
	restore()
	T.clean(w)
end)
