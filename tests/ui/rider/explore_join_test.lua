-- The Explore page (2.7.0): the flight map and Stowaways on one page behind one row on the Ride page, and the line that
-- says a lacked flight path and one of today's spots share a place or a zone. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local L = dofile(H.root .. "/tests/ui/stow/lib.lua")(T)

local SIDES = { Horde = "H", Alliance = "A" }

local function world(faction)
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = faction == "Alliance" and "Stormwind" or "Thunder Bluff", faction = faction })
	T.settle(w)
	local W = r.W
	W.db.coach = true -- (the first-open coach card has been seen: it would lie over Home)
	W.Char().fly = { side = SIDES[faction or "Horde"], known = {}, seen = { [0] = 1, [1] = 1 } }
	return w, r, W, W.Stow
end

-- every shown text under a frame
local function texts(f, out)
	out = out or {}
	if not f:IsShown() then return out end
	for _, reg in ipairs({ f:GetRegions() }) do
		if reg.GetText and reg:IsShown() then out[#out + 1] = reg:GetText() or "" end
	end
	for _, c in ipairs({ f:GetChildren() }) do texts(c, out) end
	return out
end

local function sees(W, part)
	for _, t in ipairs(texts(W.UI.state.screens.flightmap.frame)) do
		if t:find(part, 1, true) then return true end
	end
	return false
end

local function page(w, W)
	W.UI.Toggle(true)
	W.UI.Show("flightmap")
	w:advance(1)
	W.UI.Refresh(true)
end

-- one open driver, so the list is not the empty state (there "Drive with Wuber" comes first)
local function open(W)
	W.drivers.Zappi = { key = "Zappi", name = "Zappi", short = "Zappi", addr = "Zappi", dest = "Ratchet", state = "open",
		price = 20000, heard = W.Now() }
end

local function sent(w) return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) end

-- the row's line as the Ride page draws it
local function newFrame(r) return r.env.CreateFrame("Frame", nil, r.env.UIParent) end

local function rowText(W, r)
	local content = newFrame(r)
	local _, row = W.UI.FlightMap.HomeSlot(content, 0, 0, "empty")
	if not row then return nil end
	local out = table.concat(texts(row), "\n")
	row:Hide()
	return out
end

test("ui.rider.explore: the page is Explore, with the Stowaways shelf above the flight map", function()
	local w, r, W, S = world("Horde")
	L.spots(S, { { place = "Feralas", creature = "s2" } })
	page(w, W)
	eq(W.UI.state.screen, "flightmap")
	ok(sees(W, "Explore"), "the title")
	ok(sees(W, "STOWAWAYS"))
	ok(sees(W, "1 Stowaway out today"))
	ok(sees(W, "Hitch"))
	ok(sees(W, "FLIGHT MAP"))
	ok(sees(W, "Kalimdor: counted"))
	S.SetOn(false)
	w:advance(1)
	ok(not sees(W, "Hitch"), "Stowaways off: the shelf goes at once")
	ok(not sees(W, "STOWAWAYS"))
	ok(not sees(W, "FLIGHT MAP"), "one shelf needs no header")
	ok(sees(W, "Kalimdor: counted"))
	S.SetOn(true)
	w:advance(1)
	ok(sees(W, "Hitch"), "and comes back")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.explore: the row's line with and without Stowaways, and when either part has nothing", function()
	local w, r, W, S = world("Horde")
	L.spots(S, { { place = "Feralas" }, { place = "Tanaris", creature = "s2" } })
	local s = W.UI.FlightMap.State()
	eq(s.stow, 2)
	local line = "Flight map " .. s.known .. " of " .. s.total .. " \194\183 2 Stowaways out today"
	ok(rowText(W, r):find(line, 1, true), rowText(W, r))
	ok(rowText(W, r):find("FLIGHT MAP", 1, true))
	W.db.stowOff = true
	ok(rowText(W, r):find(s.known .. " of " .. s.total .. " flight paths", 1, true), rowText(W, r))
	ok(not rowText(W, r):find("Stowaway", 1, true))
	W.db.stowOff = nil
	-- one continent not counted: the numbers are the counted one's
	W.Char().fly.seen = { [1] = 1 }
	local one = W.UI.FlightMap.State().checked[1]
	ok(rowText(W, r):find("Flight map " .. one.known .. " of " .. one.total .. " ", 1, true), rowText(W, r))
	-- no flight map part at all: the Stowaways alone, under their own name
	W.db.flightMapCard = false
	ok(rowText(W, r):find("2 Stowaways out today", 1, true))
	ok(rowText(W, r):find("STOWAWAYS", 1, true))
	ok(not rowText(W, r):find("Flight map", 1, true))
	L.spots(S, {})
	eq(W.UI.FlightMap.State(), nil, "nothing to say: no row")
	eq(rowText(W, r), nil)
	W.db.flightMapCard = true
	ok(rowText(W, r):find("open a flight map there", 1, true), "the flight map alone, as before")
	T.clean(w)
end)

test("ui.rider.explore: something true right now takes the line and lifts the row above the drivers", function()
	local w, r, W, S = world("Horde")
	W.db.explore.opened = true -- not "New" any more
	L.spots(S, { { place = "Feralas" } })
	local content = newFrame(r)
	eq(W.UI.FlightMap.HomeSlot(content, 0, 0, "top", false), 0, "normally under the drivers")
	ok(W.UI.FlightMap.HomeSlot(content, 0, 0, "under", false) > 0)
	local now = S.Now()
	L.spots(S, { { id = "r", place = "Gadgetzan", kind = "town", rarity = "rare", creature = "s8", from = now - 60, to = now + 3000 } })
	ok(W.UI.FlightMap.HomeSlot(content, 0, 0, "top", false) > 0, "the rare one is out: the row rises")
	eq(W.UI.FlightMap.HomeSlot(content, 0, 0, "under", false), 0)
	ok(rowText(W, r):find("Rare Stowaway: Gadgetzan", 1, true), rowText(W, r))
	T.clean(w)
end)

local CASES = {
	Horde = { town = "Crossroads", zone = "Feralas", enemy = { "Theramore", "Feathermoon Stronghold", "Sentinel Hill" } },
	Alliance = { town = "Theramore", zone = "Feralas", enemy = { "Crossroads", "Camp Mojache", "Freewind Post" } },
}

for faction, case in pairs(CASES) do
	test("ui.rider.explore: " .. faction .. " reads where one summon gets a flight path and a Stowaway", function()
		local w, r, W, S = world(faction)
		local now = S.Now()
		local from, to = now - 60, now + 3000
		L.spots(S, {
			{ id = "c1", place = case.town, kind = "town", creature = "s1" },
			{ id = "u1", place = case.zone, creature = "s2", from = from, to = to },
		})
		local before = sent(w)
		page(w, W)
		ok(sees(W, case.town .. ": flight path and Fizzle, 24h"), "the same place, all day")
		ok(sees(W, case.zone .. ": flight path and Hitch, " .. S.Clock(from) .. "-" .. S.Clock(to)), "the same zone")
		for _, name in ipairs(case.enemy) do ok(not sees(W, name), faction .. " is shown " .. name) end
		eq(sent(w), before, "nothing is sent")
		-- picked up, or over: no longer a reason to go
		S.Got = function() return true end
		W.UI.Refresh(true)
		w:advance(1)
		ok(not sees(W, "flight path and"), "picked up")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end)

	test("ui.rider.explore: a month of real days shows " .. faction .. " no enemy town, path or spot", function()
		local w, r, W, S = world(faction)
		local side = SIDES[faction]
		local enemy = {}
		for _, p in ipairs(S.POOL) do
			if p.side ~= "B" and p.side ~= side then enemy[p.name] = true end
		end
		for _, n in pairs(W.TAXI.nodes) do
			if not n[5]:find(side, 1, true) then
				local p = W.ExactPlace(n[1])
				if p and p.side and p.side ~= side then enemy[p.name] = true end
			end
		end
		ok(next(enemy), "there are enemy places to look for")
		local real, start = S.Now, S.Now()
		page(w, W)
		local before = sent(w)
		local doubles = 0
		for d = 0, 29 do
			S.Now = function() return (math.floor(start / 86400) + d) * 86400 + 13 * 3600 end
			W.UI.Refresh(true)
			w:advance(1)
			local shown = texts(W.UI.state.screens.flightmap.frame)
			for _, t in ipairs(shown) do
				if t:find("flight path and", 1, true) then doubles = doubles + 1 end
				for name in pairs(enemy) do
					ok(not t:find(name, 1, true), faction .. " day " .. d .. " is shown " .. name .. ": " .. t)
				end
			end
		end
		ok(doubles > 0, "real days have double value rows")
		S.Now = real
		eq(sent(w), before, "nothing is sent")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end)
end

test("ui.rider.explore: the row opens the page, and a spot's button on it opens the place", function()
	local w, r, W, S = world("Horde")
	L.spots(S, { { place = "Feralas" } })
	open(W)
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.Toggle(true)
	W.UI.Refresh(true)
	w:advance(1)
	r:clickText("Flight map %d+ of", { pattern = true })
	w:advance(1)
	eq(W.UI.state.screen, "flightmap")
	r:clickText("Find a summon")
	w:advance(1)
	eq(W.UI.state.screen, "confirm", "the place page")
	eq(W.UI.state.placeName, "Feralas")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

local function home(w, W, drivers)
	for i = 1, drivers do
		local k = "Driver" .. i
		W.drivers[k] = { key = k, name = k, short = k, addr = k, dest = "Ratchet", state = "open", price = 20000, heard = W.Now() }
	end
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.Toggle(true)
	W.UI.Refresh(true)
	w:advance(1)
end

test("ui.rider.explore: Stowaways alone never makes a page that fits start to scroll", function()
	local w, _, W, S = world("Horde")
	W.Char().fly = nil
	L.spots(S, { { place = "Feralas" } })
	home(w, W, 1)
	local s = W.UI.state.screens.home
	ok(s.content:GetHeight() <= s.clip:GetHeight() + 1, "one driver still fits")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.explore: with no flight map read the row is called Stowaways, ends the list, and opens the page", function()
	local w, r, W, S = world("Horde")
	W.Char().fly = nil
	L.spots(S, { { place = "Feralas" } })
	home(w, W, 9) -- (3.0.0) nine short rows; (2.8.1) Ride home has more room: three drivers now fit, and a page that fits keeps the row off (the test above)
	local s = W.UI.state.screens.home
	ok(s.content:GetHeight() > s.clip:GetHeight() + 1, "nine drivers scroll")
	local wheel = s.clip:GetScript("OnMouseWheel") or (s.scroll and s.scroll:GetScript("OnMouseWheel"))
	for _ = 1, 30 do if wheel then wheel(s.clip, -1) else s.clip:SetVerticalScroll(s.content:GetHeight() - s.clip:GetHeight()) end end
	w:advance(1)
	r:clickText("STOWAWAYS")
	w:advance(1)
	eq(W.UI.state.screen, "flightmap")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)
