-- (3.0.0) The card of a pin on the world map is small and quiet: four lines at the most, little work while it is up, no blinking from one pin
-- to the next, and the drivers' rows that keep coming in give no pin its place again. (A player's word: "laggy" and "quite intrusive".)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local CC = dofile(T.dir .. "/lib/callcount.lua")

local BARRENS = 1413
local function driver(r, key, o)
	local d = { key = key, name = key, dest = "Ratchet", price = 5000, state = "open", team = 3, seats = 4, mapID = BARRENS, x = 0.5, y = 0.5, heard = r.env.GetTime() }
	for k, v in pairs(o or {}) do d[k] = v end
	r.W.drivers[key] = d
	return d
end
local function world(n)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.fx = "full"
	for i = 1, n do
		driver(r, ("driver %02d"):format(i), { price = 5000 + 100 * i, x = 0.1 + (i % 10) * 0.08, y = 0.1 + math.floor(i / 10) * 0.08, team = 1, queue = 2, badge = "bolt", rank = 300 })
	end
	r.W.Map.Open(BARRENS) w:advance(1)
	w.frameStep = 1 / 60 -- (a real screen's pictures)
	return w, r, r.W.Mod("UI.Map.Base").pins
end
local function pinOf(pins, key) for _, p in ipairs(pins) do if p.key == key and p:IsShown() then return p end end end
local function away(r) return r:moveMouse(1, 1) end
-- the words of the card that is up
local function said(r)
	local out, tip = {}, r.env.WuberTip
	if tip and tip:IsShown() then for i, s in ipairs(tip.shown) do out[i] = s:GetText() end end
	return table.concat(out, " / "), #out
end

test("v3 maps tip: a pin's card has four lines at the most: who, where to, how much, and what matters most now", function()
	local w, r, pins = world(0)
	local W, L = r.W, r.W.L
	W.IsFav = function() return true end
	W.IsVig = function() return true end
	W.PioneerKind = function() return "driver" end
	local all = { service = "Lou's Portals", team = 1, queue = 2, seats = 0, rank = 60000, badge = "star" }
	local function last(what, want, o)
		local d = driver(r, "bob stone", all)
		for k, v in pairs(o) do d[k] = v end
		W.Fire("DRIVERS") w:advance(1)
		r:hoverOn(pinOf(pins, "bob stone")) w:advance(1)
		eq(said(r), table.concat({ "Lou's Portals", W.Lf("To %s", "Ratchet"), W.Money(5000), want }, " / "), what)
		away(r)
	end
	last("paused", L["Paused"], { state = "paused" })
	last("busy", L["Busy right now"], { state = "busy" })
	last("full", L["Group full"], {})
	last("riders before you", "2 riders waiting", { seats = 4 })
	last("a crew to fill up", "Bring 2 clickers", { seats = 4, queue = 0 })
	last("nothing in the way", L["Click to request"], { seats = 4, queue = 0, team = 3 })
	last("crew unknown", L["Click to request"], { seats = 4, queue = 0, team = 0 / 0 })
	W.myKey = "bob stone"
	last("yourself", L["This is you"], {})
	T.clean(w)
end)

test("v3 maps tip: a pin's card is measured a few times, not at every picture", function()
	local w, r, pins = world(90)
	local pin = pinOf(pins, "driver 40")
	r:hoverOn(pin) w:advance(1) away(r) w:advance(1)
	local tip = r.env.WuberTip
	local parts = { tip, tip.title }
	for _, l in ipairs(tip.lines) do parts[#parts + 1] = l end
	for _, l in pairs(tip.probe) do parts[#parts + 1] = l end
	local n = CC.count(parts)
	n.on = true
	r:hoverOn(pin) w:advance(1)
	n.on = false
	print(("tip: one hover, 60 pictures: %d texts set, %d game calls"):format(n.SetText or 0, n.all))
	-- (before: 871 and more than 2,500)
	ok((n.SetText or 0) > 0 and n.SetText <= 110, "texts set: " .. tostring(n.SetText))
	ok(n.all <= 400, "game calls: " .. n.all)
	T.clean(w)
end)

test("v3 maps tip: a font that comes a moment late still widens the card", function()
	for _, late in ipairs({ 0.01, 0.2, 0.5 }) do
		local w, r, pins = world(1)
		local pin = pinOf(pins, "driver 01")
		r:hoverOn(pin) w:advance(1) away(r) w:advance(1)
		local probe, from = r.env.WuberTip.probe.body, w.time
		local real = probe.GetStringWidth
		probe.GetStringWidth = function(self) return w.time - from < late and 1 or real(self) + 300 end
		r:hoverOn(pin)
		local first = r.env.WuberTip:GetWidth()
		w:advance(0.7)
		ok(r.env.WuberTip:GetWidth() > first + 100, ("a font %.2f s late: %.0f, then %.0f wide"):format(late, first, r.env.WuberTip:GetWidth()))
		T.clean(w)
	end
end)

test("v3 maps tip: from one pin to the next the card is there at once; after a pause it fades in", function()
	local w, r, pins = world(20)
	local tip
	r:hoverOn(pinOf(pins, "driver 03"))
	tip = r.env.WuberTip
	ok(tip:GetAlpha() < 1, "control: the first one fades in")
	w:advance(0.05)
	for _, key in ipairs({ "driver 04", "driver 05", "driver 06" }) do
		away(r) w:advance(0.05)
		r:hoverOn(pinOf(pins, key))
		eq(tip:GetAlpha(), 1, key .. ": no blinking")
		w:advance(0.05)
		eq(tip:GetAlpha(), 1, key .. ": and it stays so")
	end
	away(r) w:advance(1)
	r:hoverOn(pinOf(pins, "driver 03"))
	ok(tip:GetAlpha() < 1, "after a pause: a fade again")
	T.clean(w)
end)

test("v3 maps tip: drivers' rows that move nobody give no pin its place again; who moves, comes or changes size gets theirs", function()
	local w, r, pins = world(90)
	r:hoverOn(pinOf(pins, "driver 40")) w:advance(1)
	local n = CC.count(pins)
	local function placed(what, change)
		n.SetPoint, n.SetScale, n.ClearAllPoints = 0, 0, 0
		n.on = true change() r.W.Fire("DRIVERS") w:advance(0.5) n.on = false
		return n.SetPoint, n.SetScale + n.ClearAllPoints, what
	end
	local function none(what, change)
		local a, b = placed(what, change)
		eq(a + b, 0, what)
	end
	none("nothing changed", function() end)
	none("another price", function() r.W.drivers["driver 07"].price = 777 end)
	local function at(key) local q = H.rect(pinOf(pins, key).body) return q.l + q.w / 2, q.b + q.h / 2 end
	local x, y = at("driver 07")
	placed("moved", function() r.W.drivers["driver 07"].x = r.W.drivers["driver 07"].x + 0.03 end)
	local x2, y2 = at("driver 07")
	ok(x2 > x + 5 and math.abs(y2 - y) < 0.5, "a driver who moved stands elsewhere")
	placed("a new one", function() driver(r, "newcomer", { x = 0.5, y = 0.95 }) end)
	ok((at("newcomer")), "a newcomer has a place")
	ok(select(2, at("newcomer")) < select(2, at("driver 40")), "and the right one")
	placed("one goes, one comes", function() r.W.drivers["driver 08"] = nil driver(r, "zed north", { x = 0.05, y = 0.05 }) end)
	ok(at("zed north") < at("driver 40") and select(2, at("zed north")) > select(2, at("driver 40")), "the pin that is used again too")
	local before = pinOf(pins, "driver 09"):GetScale()
	placed("chosen", function() r.W.Map.focus = "driver 09" end)
	ok(pinOf(pins, "driver 09"):GetScale() > before * 1.2, "the chosen one is larger")
	r.W.Map.focus = nil
	r.env.WorldMapFrame:Hide() w:advance(0.5)
	r.W.drivers["driver 10"].y = 0.9
	r.W.Map.Open(BARRENS) w:advance(1)
	ok(select(2, at("driver 10")) < select(2, at("driver 40")), "the map shut and opened: every pin has its place")
	T.clean(w)
end)

test("v3 maps tip: the mouse at a pin's edge, or between two that overlap, does not go in and out by itself", function()
	local w, r, pins = world(0)
	driver(r, "bob stone", { x = 0.500 }) driver(r, "mia runner", { x = 0.515 }) driver(r, "zed north", { x = 0.54 })
	r.W.Fire("DRIVERS") w:advance(1)
	local a, b = H.rect(pinOf(pins, "bob stone").body), H.rect(pinOf(pins, "zed north").body)
	for x = a.l - 6, b.l + b.w + 6, 0.5 do
		away(r)
		r:moveMouse(x, a.b + a.h / 2)
		local first = r.mouseAt.focus
		for _ = 1, 4 do eq(r:moveMouse(x, a.b + a.h / 2), first, ("at %.1f the same pin stays under a still mouse"):format(x)) end
	end
	T.clean(w)
end)

test("v3 maps tip: the card by the cursor goes with the mouse at every picture, and never stands beside a pin's card", function()
	local w, r, pins = world(0)
	driver(r, "bob stone", { x = 0.6380, y = 0.3875, dest = "Orgrimmar" })
	r.W.Fire("DRIVERS")
	local hover = r.W.Mod("UI.Map.Map").hover
	local sc = r.env.WorldMapFrame.ScrollContainer
	local function over(x) away(r) r.mouseOver = sc r.mapCursorX, r.mapCursorY = x, 0.3875 end
	over(0.6200) w:advance(0.5)
	local tag = hover.tag
	ok(tag and H.visible(tag), "control: the place's card is up")
	local last, stood = H.rect(tag).l, 0
	for i = 1, 12 do
		r.mapCursorX = 0.6200 + i * 0.0005
		w:advance(1 / 60 + 0.0001)
		local now = H.rect(tag).l
		if now - last < 0.1 then stood = stood + 1 end
		last = now
	end
	ok(stood <= 1, "pictures in which the mouse moved and the card did not: " .. stood .. " of 12")
	r:hoverOn(pinOf(pins, "bob stone"))
	ok(H.visible(r.env.WuberTip), "control: the pin's card is up")
	ok(not H.visible(tag), "and the place's is gone at the same moment")
	w:advance(0.3)
	over(0.6300) w:advance(0.12)
	ok(not H.visible(tag), "just off the pin it does not flash up")
	w:advance(0.4)
	ok(H.visible(tag), "a moment later it is back")
	T.clean(w)
end)
