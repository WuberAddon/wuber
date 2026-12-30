-- Tests of the world view's screen (UI.Rider.WorldMap, UI.Rider.SeaRoute) on the real Ride page in the wide window: what a click does,
-- what gives way to what, and that nothing is drawn for nobody.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NAMES = { "Bob Stone", "Mia Runner", "Nia Walker", "Cal Cole", "Dee Dark", "Eve Ember", "Fay Fern", "Gil Gray" }

local function driver(s, name, dest, state, price, more)
	local d = { key = name:lower(), name = name, dest = dest, state = state or "open", price = price or 10000, team = 3, queue = 0,
		service = "Rides", heard = s.r.env.GetTime() }
	for k, v in pairs(more or {}) do d[k] = v end
	s.W.drivers[d.key] = d
	return d
end

-- the Ride page wide, on World, with these drivers and wishes
local function open(opts, fill)
	local w = T.newWorld()
	opts = opts or { spot = "Orgrimmar", faction = "Horde" }
	opts.screenW, opts.screenH = 2560, 1440
	local r = T.rider(w, nil, opts)
	r.wide = true
	T.settle(w)
	local s = { w = w, r = r, W = r.W, UI = r.W.UI, Mod = r.W.Mod("UI.Rider.WorldMap"), wanted = {} }
	for k in pairs(s.W.drivers) do s.W.drivers[k] = nil end
	s.W.Bounty.Demand = function() return s.wanted end
	s.W.DriverBeacon = function() return s.beacon end
	s.W.db.coach = true
	if fill then fill(s) end
	s.UI.Toggle(true)
	w:advance(3)
	s.UI.SelectTab("Ride")
	w:advance(1)
	s.Mod.Show("world")
	w:advance(1)
	s.wm = s.Mod.cache.last
	ok(s.wm and s.wm.built and s.wm.view:IsVisible(), "control: the world view is open in the wide window")
	return s
end

local function done(s)
	eq(#s.w.errors, 0, table.concat(s.w.errors, "\n"))
	T.clean(s.w)
end

local function pinOf(s, key)
	for i = 1, s.wm.pinCount do if s.wm.pins[i].key == key then return s.wm.pins[i] end end
end

local function rect(f) local x = H.rect(f) return { x.l, x.b, x.l + x.w, x.b + x.h } end
local function apart(a, b) return a[1] >= b[3] - 0.5 or b[1] >= a[3] - 0.5 or a[2] >= b[4] - 0.5 or b[2] >= a[4] - 0.5 end

test("v3 world: a click on a driver's pin opens that driver, and says that the player picked", function()
	local s = open(nil, function(x)
		driver(x, "Bob Stone", "Ratchet")
		driver(x, "Mia Runner", "Gadgetzan")
	end)
	local picked, shown = {}, nil
	local P, S = s.UI.Picked, s.UI.Show
	s.UI.Picked = function(name, ...) picked[#picked + 1] = name return P(name, ...) end
	s.UI.Show = function(screen, key, ...) shown = { screen, key } return S(screen, key, ...) end
	s.r:clickOn(pinOf(s, "mia runner"))
	s.UI.Picked, s.UI.Show = P, S
	-- (before anything else is asked; the page may say it once more)
	eq(picked[1], "request")
	eq(shown and shown[1], "confirm") eq(shown and shown[2], "mia runner")
	done(s)
end)

test("v3 world: your own pin leads to Drive and picks nobody", function()
	local s = open(nil, function(x) x.beacon = { dest = "Gadgetzan", price = 10000 } end)
	local picked, tab = 0, nil
	local P, S = s.UI.Picked, s.UI.SelectTab
	s.UI.Picked = function(...) picked = picked + 1 return P(...) end
	s.UI.SelectTab = function(t, ...) tab = t return S(t, ...) end
	ok(s.wm.ownPin and s.wm.ownPin:IsVisible() and s.wm.ownPin.tag:IsVisible(), "control: the pin with You")
	s.r:clickOn(s.wm.ownPin)
	s.UI.Picked, s.UI.SelectTab = P, S
	eq(tab, "Drive") eq(picked, 0)
	done(s)
end)

test("v3 world: Here and World are kept for the next time", function()
	local s = open()
	s.r:clickOn(s.wm.seg.buttons[1])
	eq(s.W.db.mapView, "here") eq(s.wm.view:IsShown(), false)
	s.r:clickOn(s.wm.seg.buttons[2])
	eq(s.W.db.mapView, "world") eq(s.wm.view:IsShown(), true)
	eq(s.Mod.Control(), s.wm.seg, "the control a tip rings")
	done(s)
end)

test("v3 world: a flight master under a pin leaves the mouse to the pin, and gets it back", function()
	local s = open(nil, function(x) driver(x, "Bob Stone", "Ratchet") end)
	local function under()
		local n = 0
		for _, b in ipairs(s.wm.nodes) do if b:IsShown() and not b:IsMouseEnabled() then n = n + 1 end end
		return n
	end
	ok(under() >= 1, "Ratchet's flight master is out of the way")
	for k in pairs(s.W.drivers) do s.W.drivers[k] = nil end
	s.Mod.Refresh()
	eq(s.wm.pinCount, 0)
	-- (your own dot in Orgrimmar still stands over one)
	eq(under(), 0, "without the pin every one has the mouse")
	done(s)
end)

test("v3 world: pins that leave take their price and their crown with them", function()
	local s = open(nil, function(x)
		x.W.IsCreator = function(key) return key == "mia runner" end
		driver(x, "Bob Stone", "Ratchet")
		driver(x, "Mia Runner", "Gadgetzan")
	end)
	local crown = pinOf(s, "mia runner").crown
	ok(crown and crown:IsShown(), "control: the crown")
	for k in pairs(s.W.drivers) do s.W.drivers[k] = nil end
	s.Mod.Refresh()
	for _, p in ipairs(s.wm.pins) do
		ok(not p:IsShown(), "no pin")
		for _, k in ipairs({ "tag", "crown", "vigCrown" }) do ok(not (p[k] and p[k]:IsShown()), "no " .. k) end
	end
	driver(s, "Mia Runner", "Gadgetzan")
	s.Mod.Refresh()
	local p = pinOf(s, "mia runner")
	ok(p.crown and p.crown:IsShown(), "and back again, crown and all")
	done(s)
end)

test("v3 world: words, prices, pins, the portal and the names never lie on each other, on a busy evening", function()
	for _, case in ipairs({
		{ "Orgrimmar", "Horde", "Orgrimmar", "Tarren Mill" }, { "Orgrimmar", "Horde", "Orgrimmar", "Everlook" },
		{ "Stormwind", "Alliance", "Theramore", "Menethil Harbor" }, { "Undercity", "Horde", "Undercity", "Gadgetzan" },
	}) do
		local s = open({ spot = case[1], faction = case[2] }, function(x)
			x.beacon = { dest = "Tarren Mill", price = 10000 }
			for i, at in ipairs({ "Orgrimmar", "Ratchet", "Gadgetzan", "Everlook", "Undercity", "Tarren Mill", "Kargath", "Booty Bay" }) do
				driver(x, NAMES[i], at, i % 3 == 0 and "busy" or "open", 10000 + 1250 * i)
			end
		end)
		s.Mod.Show("world", { route = { from = case[3], to = case[4] }, focus = case[4] })
		s.w:advance(1)
		local wm, things = s.wm, {}
		local function add(name, f) if f and f:IsVisible() then things[#things + 1] = { name, rect(f) } end end
		for cont, b in pairs(wm.boxes) do add("name " .. cont, b.label) end
		for i = 1, wm.pinCount do add("price " .. wm.pins[i].key, wm.pins[i].tag) end
		add("You", wm.ownPin and wm.ownPin.tag)
		add("sea words", wm.seaArrow and wm.seaArrow.tag)
		ok(#things >= 4, "control: " .. #things .. " words on the map")
		local card = rect(wm.card)
		for i, a in ipairs(things) do
			local r = a[2]
			ok(r[1] >= card[1] - 0.5 and r[3] <= card[3] + 0.5 and r[2] >= card[2] - 0.5 and r[4] <= card[4] + 0.5, case[4] .. ": " .. a[1] .. " inside the card")
			for j = i + 1, #things do ok(apart(r, things[j][2]), case[4] .. ": " .. a[1] .. " lies on " .. things[j][1]) end
			for k = 1, wm.pinCount do
				local p = rect(wm.pins[k].icon)
				ok(apart(r, { p[1] + 3, p[2] + 2, p[3] - 3, p[4] - 2 }), case[4] .. ": " .. a[1] .. " lies on the pin of " .. wm.pins[k].key)
			end
			if wm.focusRing:IsVisible() and not a[1]:find("^name") then
				local p = rect(wm.focusRing)
				ok(apart(r, { p[1] + 4, p[2] + 4, p[3] - 4, p[4] - 4 }), case[4] .. ": " .. a[1] .. " lies on the portal")
			end
		end
		done(s)
	end
end)

test("v3 world: a wish's number can be read beside a driver's pin, and beside its neighbour's", function()
	local s = open(nil, function(x)
		x.wanted = { { place = "Ratchet", riders = 12 }, { place = "Everlook", riders = 3 } }
		for i, at in ipairs({ "Ratchet", "The Crossroads", "Everlook" }) do driver(x, NAMES[i], at) end
	end)
	eq(s.wm.coinCount, 2)
	for i = 1, 2 do
		local n = H.rect(s.wm.coins[i].count)
		local wide = s.wm.coins[i].count:GetStringWidth()
		local r = { n.l + (n.w - wide) / 2 + 1, n.b + 2, n.l + (n.w + wide) / 2 - 1, n.b + n.h - 2 }
		for q = 1, s.wm.pinCount do
			local p = rect(s.wm.pins[q].icon)
			ok(apart(r, { p[1] + 3, p[2] + 2, p[3] - 3, p[4] - 2 }), s.wm.coins[i].count:GetText() .. " under the pin of " .. s.wm.pins[q].key)
		end
	end
	done(s)
end)

test("v3 world: the arrow over the sea lies on the crossing at the cut, and points along it", function()
	local s = open()
	s.Mod.Show("world", { route = { from = "Orgrimmar", to = "Tarren Mill" }, focus = "Tarren Mill" })
	local spec = s.wm.seaSpec
	ok(spec and spec.along, "an arrow along the crossing")
	local cut = s.Mod.CutEdge(1)
	ok(math.abs(spec.x2 - cut) <= 20, ("near the cut: %.1f, %.1f"):format(spec.x2, cut))
	local SR = s.W.Mod("UI.Rider.SeaRoute")
	local a = SR.Arrow({ mine = {}, other = {}, word = "boat", cross = { cont = 1, to = 0, kind = "boat", pts = { 0, 0, 100, 100 } } }, { x = 50, along = true })
	ok(math.abs(a.x2 - 50) < 1e-6 and math.abs(a.y2 - 50) < 1e-6, "on the line where it meets the cut")
	-- both ends of the head lie behind the point, one on each side of the line
	local h = a.head
	ok(h[1] + h[2] < 100 and h[5] + h[6] < 100, "the head points on")
	ok((h[1] - h[2]) * (h[5] - h[6]) < 0, "one arm on each side")
	-- another ride without the sea: gone, words and all
	s.Mod.Show("world", { route = { from = "Orgrimmar", to = "Gadgetzan" }, focus = "Gadgetzan" })
	eq(s.wm.seaSpec, nil) ok(not s.wm.seaArrow.tag:IsVisible(), "no words left")
	done(s)
end)

test("v3 world: your way stands out: the other lines step back while it is shown", function()
	local s = open()
	local function strength()
		local l = s.wm.lines.list[1]
		local st = H.state[l]
		return (st.color and st.color[4] or 1) * (st.vertex and st.vertex[4] or 1) * (st.alphaAsked or st.alpha or 1)
	end
	local quiet = strength()
	s.Mod.Show("world", { route = { from = "Orgrimmar", to = "Gadgetzan" }, focus = "Gadgetzan" })
	ok(s.wm.gold.used > 0, "control: the way")
	ok(strength() < quiet * 0.7, ("%.3f against %.3f"):format(strength(), quiet))
	s.Mod.Show("world", { route = false, focus = false })
	eq(s.wm.gold.used, 0) ok(math.abs(strength() - quiet) < 1e-6, "and come back")
	done(s)
end)

test("v3 world: another theme colours the pins, the prices, the land and the lines anew", function()
	local s = open(nil, function(x) driver(x, "Bob Stone", "Ratchet") driver(x, "Mia Runner", "Gadgetzan") end)
	local TH = s.W.Theme
	local function colours()
		local p = s.wm.pins[1]
		local a, b, c = p.icon:GetVertexColor()
		local g = H.state[s.wm.boxes[1].tiles[1]].gradient[2]
		return ("%.3f %.3f %.3f"):format(a, b, c), ("%.3f %.3f %.3f"):format(g.r, g.g, g.b)
	end
	local pin, land = colours()
	TH.SetTheme("daylight")
	s.w:advance(1)
	local pin2, land2 = colours()
	ok(pin ~= pin2, "the pin: " .. pin2) ok(land ~= land2, "the land: " .. land2)
	eq(pin2, ("%.3f %.3f %.3f"):format(TH.RGB("accent")))
	done(s)
end)

test("v3 world: nothing is drawn while nobody sees it, and one redraw answers many changes", function()
	local s = open(nil, function(x) driver(x, "Bob Stone", "Ratchet") end)
	s.w:advance(2)
	local n = s.wm.redraws
	for _ = 1, 5 do s.W.Fire("DRIVERS") s.W.Fire("BOUNTY") s.W.Fire("SETTINGS") end
	s.w:advance(1)
	eq(s.wm.redraws, n + 1, "one")
	s.UI.Toggle(false)
	s.w:advance(1)
	n = s.wm.redraws
	for _ = 1, 3 do s.W.Fire("DRIVERS") s.w:advance(1) end
	eq(s.wm.redraws, n, "none behind a closed window")
	done(s)
end)

test("v3 world: the same scene again makes nothing new", function()
	local s = open(nil, function(x)
		x.beacon = { dest = "Kargath", price = 10000 }
		for i, at in ipairs({ "Ratchet", "Gadgetzan", "Everlook", "Undercity" }) do driver(x, NAMES[i], at) end
	end)
	s.Mod.Show("world", { route = { from = "Orgrimmar", to = "Tarren Mill" }, focus = "Tarren Mill" })
	s.Mod.Refresh()
	local n = #s.r.widgets
	for _ = 1, 20 do s.Mod.Refresh() end
	eq(#s.r.widgets, n, "frames, pictures and texts")
	ok(#s.wm.lines.list + #s.wm.dots.list + #s.wm.tiles <= s.Mod.WM.BUDGET, "inside the budget")
	done(s)
end)

test("v3 world: the legend stands inside the card in one line or two columns, nothing cut", function()
	-- (languages in Latin letters: the fake game counts bytes; the pictures are measured with the real fonts, in Russian too)
	for _, lang in ipairs({ "enUS", "deDE", "frFR", "esES", "ptBR" }) do
		local s = open({ spot = "Orgrimmar", faction = "Horde", locale = lang })
		local card = rect(s.wm.card)
		local rows = {}
		for i, f in ipairs(s.wm.legendParts) do
			local r = rect(f)
			ok(r[1] >= card[1] + 4 and r[3] <= card[3] - 4 and r[2] >= card[2], lang .. ": " .. tostring(f.label:GetText()) .. " inside")
			ok(f.label:GetWidth() + 0.5 >= f.label:GetStringWidth() and not f.label:IsTruncated(), lang .. ": " .. tostring(f.label:GetText()) .. " whole")
			for j = 1, i - 1 do ok(apart(r, rows[j]), lang .. ": two signs touch") end
			rows[i] = r
		end
		done(s)
	end
end)

-- (from the fresh review of the view)
local HP = { "Orgrimmar", "Ratchet", "The Crossroads", "Thunder Bluff", "Gadgetzan", "Everlook", "Splintertree Post", "Camp Taurajo",
	"Freewind Post", "Camp Mojache", "Undercity", "Tarren Mill", "Hammerfall", "Kargath", "Grom'gol", "Booty Bay", "Stonard", "Flame Crest", "Light's Hope Chapel" }

test("v3 world: every flight master with no pin over it has its tooltip", function()
	local s = open(nil, function(x)
		for i, at in ipairs({ "Ratchet", "Undercity", "Gadgetzan", "Everlook", "Kargath", "Booty Bay" }) do driver(x, NAMES[i], at) end
	end)
	local seen, bad = 0, {}
	for _, b in ipairs(s.wm.nodes) do
		if b:IsShown() then
			seen = seen + 1
			local f, taken = s.r:topAt(b), false
			for i = 1, s.wm.pinCount do taken = taken or f == s.wm.pins[i] end
			if f ~= b and not taken then bad[#bad + 1] = b.wuberTip.title end
			-- (one that a pin touches at its side is smaller by that much: no part of it is a pin's)
			for i = 1, s.wm.pinCount do ok(taken or apart(rect(b), rect(s.wm.pins[i])), b.wuberTip.title .. " lies beside the pin, not under it") end
		end
	end
	ok(seen > 10, "control: the flight masters are there: " .. seen)
	eq(table.concat(bad, ", "), "")
	done(s)
end)

test("v3 world: a wish at the place you picked lies over the portal", function()
	local s = open(nil, function(x) x.wanted = { { place = "Hammerfall", riders = 12 } } end)
	s.Mod.Show("world", { focus = "Hammerfall", route = false })
	s.w:advance(1)
	ok(s.wm.focusRing:IsShown() and s.wm.coins[1]:IsShown(), "control: both are drawn")
	local coin, ring = s.wm.coins[1]:GetFrameLevel(), s.wm.focusRing:GetFrameLevel()
	ok(coin > ring, "the number's level " .. coin .. ", the portal's " .. ring)
	done(s)
end)

test("v3 world: your own pin covers no wish's number, wherever you drive to", function()
	local s = open(nil, function(x) for _, at in ipairs(HP) do x.wanted[#x.wanted + 1] = { place = at, riders = 12 } end end)
	ok(s.wm.coinCount > 10, "control: the wishes are there: " .. s.wm.coinCount)
	local bad = {}
	for _, at in ipairs(HP) do
		s.beacon = { dest = at, price = 10000 }
		s.Mod.Refresh()
		local p = rect(s.wm.ownPin.icon)
		for i = 1, s.wm.coinCount do
			local n = rect(s.wm.coins[i].count)
			local w, h = math.min(p[3], n[3]) - math.max(p[1], n[1]), math.min(p[4], n[4]) - math.max(p[2], n[2])
			if w > 0 and h > 0 and w * h > 20 then bad[#bad + 1] = at .. " on " .. s.wm.coins[i].wuberTip.title end
		end
	end
	eq(table.concat(bad, "; "), "")
	done(s)
end)

test("v3 world: a price has air round it, stands level with its pin's head, and no tag lies on a crown", function()
	local s = open(nil, function(x)
		x.W.IsCreator = function(key) return key == "nia walker" end
		x.W.IsVig = function(key) return key == "cal cole" end
		x.beacon = { dest = "Tarren Mill", price = 10000 }
		for i, at in ipairs({ "Orgrimmar", "Ratchet", "Everlook", "Undercity", "Gadgetzan", "Splintertree Post", "Kargath", "Booty Bay" }) do driver(x, NAMES[i], at, "open", 10000 + 1250 * i) end
	end)
	local wm, WM, crowns, prices = s.wm, s.Mod.WM, 0, 0
	for _, to in ipairs({ "Tarren Mill", "Gadgetzan", "Ratchet", "Undercity", "Booty Bay" }) do
		s.Mod.Show("world", { route = { from = "Orgrimmar", to = to }, focus = to })
		s.w:advance(1)
		local tags = {}
		local function add(name, f) if f and f:IsVisible() then tags[#tags + 1] = { name, rect(f) } end end
		add("You", wm.ownPin.tag) add("sea words", wm.seaArrow and wm.seaArrow.tag)
		for i = 1, wm.pinCount do
			local p = wm.pins[i]
			add("price " .. p.key, p.tag)
			if p.tag and p.tag:IsVisible() then
				prices = prices + 1
				local t, ic, g = rect(p.tag), rect(p.icon), wm.focusRing:IsVisible() and rect(wm.focusRing)
				if g and not apart(ic, g) then
					ok(t[1] >= g[3] + 1 or t[3] <= g[1] - 1, to .. ": the price touches the portal")
				else
					local _, _, _, _, up = p.count:GetPoint()
					eq(math.floor((t[2] + t[4]) / 2 + 0.5), math.floor((ic[2] + ic[4]) / 2 + up + 0.5), to .. ": the price of " .. p.key .. " beside the pin's head")
				end
			end
		end
		for i, a in ipairs(tags) do
			for j = i + 1, #tags do
				local b, k = tags[j], 2.5
				ok(apart({ a[2][1] - k, a[2][2] - k, a[2][3] + k, a[2][4] + k }, b[2]), to .. ": " .. a[1] .. " touches " .. b[1])
			end
			for i2 = 1, wm.pinCount do
				local p = wm.pins[i2]
				local c = p.crown and p.crown:IsShown() and p.crown or p.vigCrown and p.vigCrown:IsShown() and p.vigCrown
				if c then crowns = crowns + 1 ok(apart(a[2], rect(c)), to .. ": " .. a[1] .. " lies on the crown of " .. p.key) end
			end
		end
	end
	ok(crowns > 0 and prices > 5, "control: crowns " .. crowns .. ", prices " .. prices)
	eq(wm.boxes[0].label:GetJustifyH(), "RIGHT", "the right name ends at the card's margin") eq(wm.boxes[1].label:GetJustifyH(), "LEFT")
	done(s)
end)
