-- (3.0.0) How large the drivers' pins are on the world map: as large as before on the maximised map, two thirds of that in the game's own
-- window, and between the two on a map that another addon has dragged to a size of its own; on a continent and on a zone, at every zoom.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H, S = T.test, T.eq, T.ok, T.H, T.S

local KALIMDOR, BARRENS = 1414, 1413
local SMALL, LARGE = { 702, 467 }, { 1054, 701 } -- the part of the window that holds the map, in the game's two windows (UI units)
local PIN, RING = 24, 48

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.fx = "full"
	return w, r
end
-- the window's map at this size; scale: the whole window's (some addons drag it that way); zoom: 1 is the whole map in view
local function window(r, size, scale, zoom)
	local wm = r.env.WorldMapFrame
	wm:SetScale(scale or 1)
	wm:SetSize(size[1], size[2] + 67)
	wm.ScrollContainer:SetSize(size[1], size[2])
	r.mapCanvas:SetScale(size[2] / 668 * (zoom or 1))
end
local function driver(r, key, o)
	o = o or {}
	r.W.drivers[key] = { key = key, name = key, dest = o.dest or "Ratchet", price = o.price or 15000, state = o.state or "open", team = 3, seats = 4,
		mapID = o.map or BARRENS, x = o.x or 0.5, y = o.y or 0.5, rank = o.rank, badge = o.badge, heard = r.env.GetTime() }
end
local function pinOf(r, key)
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins) do if p.key == key and p:IsShown() then return p end end
end
local function near(a, b, what, by) ok(a and math.abs(a - b) <= (by or 0.05), ("%s: %.2f, wanted %.2f"):format(what, a or -1, b)) end
local function wide(f) return H.rect(f).w end
local function middle(f) local a = H.rect(f) return a.l + a.w / 2, a.b + a.h / 2 end
-- where a pin takes the mouse, on the screen: left, bottom, right, top (the insets are in the pin's own units, as in the game)
local function hit(r, pin)
	local a, k = H.rect(pin), pin:GetEffectiveScale() / r.env.UIParent:GetEffectiveScale()
	local il, ir, it, ib = pin:GetHitRectInsets()
	return a.l + il * k, a.b + ib * k, a.l + a.w - ir * k, a.b + a.h - it * k
end
-- the fake game takes the insets of a scaled frame in screen units: told in those while do_() looks for what is under the mouse
local function mouse(r, do_)
	local was = {}
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins) do
		local k, own = p:GetEffectiveScale() / r.env.UIParent:GetEffectiveScale(), S[p].hitIns
		was[p] = own
		S[p].hitIns = { own[1] * k, own[2] * k, own[3] * k, own[4] * k }
	end
	local got = do_()
	for p, own in pairs(was) do S[p].hitIns = own end
	return got
end

for _, m in ipairs({ { "a continent", KALIMDOR }, { "a zone", BARRENS } }) do
	test("v3 maps pin size: on " .. m[1] .. " pins are two thirds in the game's window, whole on the maximised map, and stay on their spot", function()
		local w, r = world()
		driver(r, "bob stone", { map = m[2], x = 0.3, y = 0.4, badge = "flame" })
		driver(r, "ann lee", { map = m[2], x = 0.7, y = 0.6, state = "paused" })
		window(r, SMALL)
		r.W.Map.Open(m[2]) w:advance(1)
		local pin = pinOf(r, "bob stone")
		local function look(part, what)
			near(wide(pin.edge), PIN * part, what .. ": the disc")
			near(wide(pin.auraRing.frame), RING * part, what .. ": the ring")
			local map, x, y = H.rect(r.mapCanvas), middle(pin)
			near((x - map.l) / map.w, 0.3, what .. ": across", 0.001)
			near((map.b + map.h - y) / map.h, 0.4, what .. ": down", 0.001)
			for _, key in ipairs({ "bob stone", "ann lee" }) do
				local l, b, rr, t = hit(r, pinOf(r, key))
				ok(rr - l >= 19.99 and t - b >= 19.99, what .. ": " .. key .. " takes the mouse at least 20 wide: " .. (rr - l))
				ok(rr - l <= PIN + 0.01, what .. ": and not further than before")
			end
		end
		look(2 / 3, "the game's window")
		ok(wide(pin.portal) >= 13.9, "the swirl is as large as the one on a price at the least: " .. wide(pin.portal))
		window(r, LARGE) w:advance(0.15)
		look(1, "maximised, a moment later")
		window(r, SMALL) w:advance(0.15)
		look(2 / 3, "and restored")
		T.clean(w)
	end)
end

test("v3 maps pin size: a window that is dragged, by its size or by its scale, has pins that suit it", function()
	local w, r = world()
	driver(r, "bob stone")
	window(r, SMALL)
	r.W.Map.Open(BARRENS) w:advance(1)
	local pin, last = pinOf(r, "bob stone"), 0
	for _, high in ipairs({ 300, 400, 467, 500, 540, 580, 620, 701, 900, 1030 }) do
		window(r, { high * 1.5, high }) w:advance(0.15)
		local now = wide(pin.edge)
		ok(now >= 15.99 and now <= 24.01 and now >= last - 0.01, ("a map %d high: %.1f, never smaller than on a smaller map"):format(high, now))
		last = now
		window(r, SMALL, high / 467) w:advance(0.15)
		near(wide(pin.edge), now, "the same by the window's scale")
	end
	near(last, 24, "the largest: whole")
	window(r, { 814.5, 543 }) w:advance(0.15)
	near(wide(pin.edge), 20, "half the way: half the way")
	window(r, { 467, 701 }) w:advance(0.15)
	near(wide(pin.edge), 16, "a tall, narrow window has a small map")
	T.clean(w)
end)

test("v3 maps pin size: a zoom changes no pin's size, and a map that stands still asks for no new places", function()
	local w, r = world()
	driver(r, "bob stone") driver(r, "ann lee", { x = 0.6 })
	window(r, SMALL)
	r.W.Map.Open(BARRENS) w:advance(1)
	local pin = pinOf(r, "bob stone")
	for _, zoom in ipairs({ 1, 1.4, 2, 3.7, 1 }) do
		window(r, SMALL, 1, zoom) w:advance(0.15)
		near(wide(pin.edge), 16, "zoom " .. zoom)
	end
	local n, real = 0, pin.SetScale
	pin.SetScale = function(...) n = n + 1 return real(...) end
	w:advance(3)
	eq(n, 0, "nothing changed: the pin is not placed again")
	window(r, LARGE) w:advance(0.15)
	eq(n, 1, "control: maximised, once")
	T.clean(w)
end)

test("v3 maps pin size: what hangs on a pin keeps to it, and a price stays as large as any other", function()
	local w, r = world()
	driver(r, "bob stone", { badge = "flame", rank = 60000 })
	window(r, LARGE)
	r.W.Map.ShowDriver("bob stone") w:advance(1)
	local pin = pinOf(r, "bob stone")
	local function parts()
		local out, x, y = { base = wide(pin.edge) }, middle(pin.body)
		for name, f in pairs({ ring = pin.auraRing.frame, halo = pin.halo, badge = select(2, next(pin.badges)), medal = select(2, next(pin.topMedals or {})) }) do
			local fx, fy = middle(f)
			out[name] = { wide(f), fx - x, fy - y }
		end
		return out
	end
	local a = parts()
	near(a.base, 30, "maximised: chosen, as before")
	near(wide(pin.tag) / pin.tag:GetWidth(), 1.25, "maximised: the price as before")
	local badge = a.badge
	ok(badge and a.medal, "control: a badge and a medal")
	window(r, SMALL) w:advance(0.15)
	local b = parts()
	for name, at in pairs(a) do
		if name ~= "base" then for i = 1, 3 do near(b[name][i], at[i] * 2 / 3, name .. " " .. i) end end
	end
	near(wide(pin.tag) / pin.tag:GetWidth(), 1, "the price's words are as large as on the flight map")
	local tag, ring = H.rect(pin.tag), H.rect(pin.auraRing.frame)
	ok(tag.b + tag.h <= ring.b + 0.01, "and under the ring")
	near(H.rect(pin.tag).l + H.rect(pin.tag).w / 2, (middle(pin)), "in its middle")
	near(r.W.Mod("UI.Map.Pins").Reach("bob stone"), 24 * 1.25 * 1.15 * 2 / 3, "how far the pin reaches")
	T.clean(w)
end)

test("v3 maps pin size: in the small window a click anywhere on a driver's disc opens that driver, beside close neighbours", function()
	local w, r = world()
	local W = r.W
	-- (across the map, in screen units: 17, 19 and 60 apart; a disc is 16 wide)
	local row = { { "ann lee", 200 }, { "bob stone", 217 }, { "kit marsh", 236 }, { "lou carter", 296 } }
	for _, d in ipairs(row) do driver(r, d[1], { x = d[2] / SMALL[1], y = 0.5 }) end
	window(r, SMALL)
	W.Map.Open(BARRENS) w:advance(1)
	local log, show = {}, W.UI.Show
	W.UI.Show = function(page, key, ...) if page == "confirm" then log[#log + 1] = key return true end return show(page, key, ...) end
	for i, d in ipairs(row) do
		local pin = pinOf(r, d[1])
		local x, y = middle(pin)
		for _, off in ipairs({ -7.8, 0, 7.8 }) do
			r:moveMouse(5, 5) w:advance(0.6)
			log = {}
			mouse(r, function() r:clickAt(x + off, y) end)
			eq(log[1], d[1], ("%s, %.1f from the middle"):format(d[1], off))
		end
		r:moveMouse(5, 5) w:advance(0.6)
		if row[i + 1] then
			local _, _, right = hit(r, pin)
			ok(right <= (hit(r, pinOf(r, row[i + 1][1]))) + 0.01, d[1] .. " and the next one never take the same click")
		end
	end
	local l, _, rr = hit(r, pinOf(r, "lou carter"))
	near(rr - l, 20, "with room round it: 20 wide")
	T.clean(w)
end)

test("v3 maps pin size: the way of a ride ends at the smaller ring, and a place counts from less far", function()
	local w, r = world()
	local W = r.W
	driver(r, "lou carter", { x = 0.62, y = 0.38 })
	W.MyPosition = function() return BARRENS, 0.36, 0.60 end
	W.ride = { id = "size1", driver = "lou carter", driverKey = "lou carter", dest = "Ratchet", price = 15000, state = "accepted", at = r.env.GetTime() }
	for _, at in ipairs({ { SMALL, 1 }, { SMALL, 1.2 }, { LARGE, 1 } }) do
		window(r, at[1], at[2])
		W.Map.Open(BARRENS) w:advance(1)
		local pin = pinOf(r, "lou carter")
		local x, y = middle(pin)
		local least = 1e9
		for _, f in ipairs(r.widgets) do
			local under = rawget(f, "under")
			if under and rawget(f, "k") and H.visible(f) then
				local dx, dy = middle(f)
				least = math.min(least, math.sqrt((dx - x) ^ 2 + (dy - y) ^ 2))
			end
		end
		local reach = wide(pin) / 2
		ok(least < 1e9, "control: a way is drawn")
		ok(least >= reach and least <= reach * 1.15 + 45, ("the last dot is %.1f from the middle, the pin reaches %.1f"):format(least, reach))
	end
	W.ride = nil
	-- the place under the cursor: Ratchet's spot, and a little beside it
	local p = W.ExactPlace("Ratchet")
	r.mouseOver = r.env.WorldMapFrame.ScrollContainer
	local function at(size, beside)
		window(r, size)
		w:advance(0.15)
		local es = r.mapCanvas:GetEffectiveScale()
		r.mapCursorX, r.mapCursorY = p.x + beside / (r.mapCanvas:GetWidth() * es), p.y
		local got = W.Map.PlaceUnderCursor()
		return got and got.name
	end
	eq(p.mapID, BARRENS, "control: Ratchet is on this map")
	eq(at(LARGE, 24), "Ratchet", "maximised: 24 beside it still counts")
	eq(at(SMALL, 24), nil, "in the small window it does not")
	eq(at(SMALL, 15), "Ratchet", "15 does")
	T.clean(w)
end)
