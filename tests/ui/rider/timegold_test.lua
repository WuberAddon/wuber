-- Tests of "time is gold" (2.7.0): W.OwnWay, the lines on the place page and the booking screen, the rate link.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ORG, DEST = "Orgrimmar", "Gadgetzan"

-- A Horde rider at Orgrimmar who has Orgrimmar and Thunder Bluff; Kalimdor's flight map read unless unread.
local function world(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = ORG, faction = "Horde" })
	T.settle(w)
	local W = r.W
	W.db.advanced = opts.simple ~= true
	W.Booking.ON = true
	if not opts.unread then
		w:openTaxiMap(r, H.realTaxi("Kalimdor", ORG, { known = opts.known or { "Thunder Bluff" } }))
		w:advance(0.5)
		w:closeTaxiMap(r)
		w:advance(2)
	end
	return w, r, W
end

local function driver(W, key, dest, price)
	W.drivers[key] = { key = key, name = key, short = key, addr = key, dest = dest, state = "open", price = price or 120000, heard = W.Now() }
end

local function texts(f, out)
	out = out or {}
	if not f:IsShown() then return out end
	for _, reg in ipairs({ f:GetRegions() }) do
		if reg.GetText and reg:IsShown() then out[#out + 1] = reg:GetText() or "" end
	end
	for _, c in ipairs({ f:GetChildren() }) do texts(c, out) end
	return out
end

local function all(f) return table.concat(texts(f), "\n") end
local function has(f, s) return all(f):find(s, 1, true) ~= nil end

local function showPlace(w, W, dest)
	W.UI.Show("place", dest or DEST)
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.state.animUntil = 0
	W.UI.RefreshNow()
	w:advance(1)
	return W.UI.state.screens.confirm
end

local function showDriver(w, W, key)
	W.UI.Show("confirm", key)
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.state.animUntil = 0
	W.UI.RefreshNow()
	w:advance(1)
	return W.UI.state.screens.confirm
end

test("time is gold: own way is fly to the nearest path you have, then ride, with a floor", function()
	local w, r, W = world()
	local own = W.OwnWay(DEST)
	eq(own.state, "walk")
	eq(own.from, "Thunder Bluff")
	ok(own.flight > 0 and own.ride >= 60 and own.ride % 60 == 0 and own.total % 60 == 0, "numbers")
	ok(own.total <= own.flight + own.ride, "never more than the sum")
	eq(W.OwnWay("Thunder Bluff").state, "known")
	T.clean(w)
end)

test("time is gold: unread flight map, other continent, switches off and a missing module say nothing", function()
	local w, r, W = world({ unread = true })
	eq(W.OwnWay(DEST).state, "unchecked")
	eq(W.OwnWay("Undercity"), nil, "another continent")
	W.TIMEGOLD_ON = false
	eq(W.OwnWay(DEST), nil, "code switch")
	W.TIMEGOLD_ON = true
	W.FLIGHTMAP_ON = false
	eq(W.OwnWay(DEST), nil, "flight map off")
	W.FLIGHTMAP_ON = true
	local fk = W.FlightKnown
	W.FlightKnown = nil
	eq(W.OwnWay(DEST), nil, "no FlightKnown")
	W.FlightKnown = fk
	T.clean(w)
end)

test("time is gold: the place page says the flight, the ride and the saving, and nothing about what time is worth", function()
	local w, r, W = world()
	driver(W, "Zappi", DEST, 90000)
	local s = showPlace(w, W)
	local own = W.OwnWay(DEST)
	ok(s.gold:IsShown(), "card shown")
	ok(has(s.gold, "Saves at least "), all(s.gold))
	for _, gone in ipairs({ "Worth", "worth", "At most ", "at your rate", "Your time", "My time" }) do
		ok(not has(s.gold, gone) and not s.gold.tip:find(gone, 1, true), "(3.0.0) gone: " .. gone .. " / " .. all(s.gold) .. " / " .. s.gold.tip)
	end
	ok(has(s.gold, "Thunder Bluff") or s.gold.tip:find("Thunder Bluff", 1, true), "names the path it flies to")
	ok(s.gold.tip:find("\"About\" times are worked out", 1, true), "says what was estimated")
	T.clean(w)
end)

test("time is gold: what an older Wuber saved as the worth of time changes nothing", function()
	local w, r, W = world()
	local Mod = W.Mod("UI.Rider.Booking")
	local info = Mod.DialInfo({ dest = DEST, price = 20000, queue = 0 }, 20000)
	eq(info.own.state, "walk")
	local said, knob, worth
	for _, rate in ipairs({ 100000, 10000, 1000000 }) do
		W.db.timeValue, W.db.timeValueSet = rate, true
		local now = {}
		for i, row in ipairs(Mod.Gold(info, { place = true }).rows) do now[i] = row.text end
		now = table.concat(now, "|")
		local at, value = Mod.Score(info), W.TimeValue(3600)
		eq(value, 100000, "10g an hour")
		said, knob, worth = said or now, knob or at, worth or value
		eq(now, said) eq(at, knob, "the knob") eq(value, worth)
	end
	T.clean(w)
end)

test("time is gold: the booking screen flies to the nearest path you have, never to the one you lack", function()
	local w, r, W = world()
	driver(W, "Zappi", DEST, 20000)
	local s = showDriver(w, W, "Zappi")
	ok(s.dial:IsShown(), "dial")
	ok(has(s.dial, "On your own"), all(s.dial))
	ok(has(s.dial, "In all: at least "), "total")
	ok(has(s.dial, "Saves at least "), "verdict")
	ok(not has(s.frame, "Flying is") and not has(s.frame, "Summon is"), "no claim about flying there")
	ok(not s.gold:IsShown() and not has(s.frame, "at your rate"), "(3.0.0) no second card: the dial says it all")
	local tip = W.Mod("UI.Rider.Booking").OwnLines(s.dial.info)
	ok(tip:find("On your own: fly to Thunder Bluff", 1, true), tip)
	T.clean(w)
end)

test("time is gold: a flight path the character has keeps the dial and adds nothing", function()
	local w, r, W = world()
	driver(W, "Zappi", "Thunder Bluff", 20000)
	local s = showDriver(w, W, "Zappi")
	ok(s.dial:IsShown() and not has(s.dial, "On your own"), "today's dial")
	ok(not s.gold:IsShown() and not has(s.frame, "at your rate"), "(3.0.0) no card under it")
	ok(not has(s.dial, "at least"), "no floor claimed for an estimate")
	T.clean(w)
end)

test("time is gold: the place page keeps the payment line beside the card", function()
	local w, r, W = world()
	driver(W, "Zappi", DEST, 20000)
	local s = showPlace(w, W)
	ok(s.gold:IsShown() and has(s.frame, "Pay by trade after you arrive"), "place page")
	s = showDriver(w, W, "Zappi")
	ok(has(s.frame, "Pay 2g when you land"), "booking: " .. all(s.frame))
	T.clean(w)
end)

test("time is gold: an unread continent says to open a flight map, and claims no saving", function()
	local w, r, W = world({ unread = true })
	driver(W, "Zappi", DEST, 20000)
	local s = showPlace(w, W)
	ok(s.gold:IsShown() and has(s.gold, "Open a flight map here once"), all(s.gold))
	ok(not has(s.gold, "Saves") and not has(s.gold, "at your rate"), "no claim")
	T.clean(w)
end)

test("time is gold: the code switch off draws none of the new lines", function()
	local w, r, W = world()
	W.TIMEGOLD_ON = false
	driver(W, "Zappi", DEST, 20000)
	local s = showPlace(w, W)
	ok(not s.gold:IsShown(), "place page")
	s = showDriver(w, W, "Zappi")
	ok(not s.gold:IsShown() and not has(s.frame, "On your own") and not has(s.frame, "at your rate"), all(s.frame))
	T.clean(w)
end)

test("time is gold: Simple mode shows it on the place page only", function()
	local w, r, W = world({ simple = true })
	driver(W, "Zappi", DEST, 20000)
	local s = showPlace(w, W)
	ok(s.gold:IsShown() and has(s.gold, "Saves at least "), "place page")
	s = showDriver(w, W, "Zappi")
	ok(not s.gold:IsShown(), "no comparison on the booking screen in Simple mode, as before")
	T.clean(w)
end)

test("time is gold: no line on the card leads to a setting, in Simple mode neither", function()
	for _, simple in ipairs({ false, true }) do
		local w, r, W = world({ simple = simple })
		driver(W, "Zappi", DEST, 20000)
		local s = showPlace(w, W)
		ok(s.gold:IsShown(), "control: the card")
		eq(s.gold.link, nil)
		eq((W.Mod("UI.Rider.Booking").Acts or {}).worth, nil)
		T.clean(w)
	end
end)

test("time is gold: Settings asks no worth of time; what an older Wuber saved stays as it is", function()
	local w, r, W = world()
	W.db.timeValue, W.db.timeValueSet = 250000, true
	W.UI.Toggle(true)
	W.UI.OpenSettings("riding")
	w:advance(2)
	eq(W.UI.settings.controls.timeValue, nil, "no slider")
	W.UI.OpenSettings("sound")
	w:advance(2)
	eq(W.UI.settings.controls.timeValue, nil, "nor on the page where it was")
	eq(W.db.timeValue, 250000) eq(W.db.timeValueSet, true)
	T.clean(w)
end)

test("time is gold: opening and reading it sends nothing", function()
	local w, r, W = world()
	driver(W, "Zappi", DEST, 20000)
	local function count() return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) end
	local before = count()
	W.OwnWay(DEST)
	W.Mod("UI.Rider.Booking").Gold(W.Mod("UI.Rider.Booking").DialInfo({ dest = DEST, price = 20000, queue = 0 }, 20000), { place = true })
	eq(count(), before, "working it out sends nothing")
	T.clean(w)
end)
