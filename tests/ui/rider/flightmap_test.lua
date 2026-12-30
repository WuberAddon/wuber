-- Tests of UI.Rider.FlightMap: the Ride page's flight map row, its page, and that nothing of it comes by itself at a
-- flight map (until 24 Dec a card did, once per account).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local KAL, EK = 1, 0
local MAP = { [KAL] = 1414, [EK] = 1415 }

local function world(faction)
	local w = T.newWorld()
	local r = T.rider(w, nil, { spot = faction == "Alliance" and "Stormwind" or "Thunder Bluff", faction = faction })
	T.settle(w)
	r.W.db.stowOff = true -- the flight map's part alone here; the two together: tests/ui/rider/explore_join_test.lua
	return w, r, r.W
end

local function open(w, r, known)
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = known or { "Orgrimmar" } }))
	w:advance(0.5)
	w:closeTaxiMap(r)
	w:advance(2)
end

-- The flight map a character of this side would see on a continent, made from Wuber's flight master table (the only
-- recorded maps are a Horde character's, H.realTaxi): `all` marks every flight path known, else only `here`.
local function sideMap(W, side, cont, here, all)
	local ids = {}
	for id, n in pairs(W.TAXI.nodes) do
		if n[2] == cont and n[5]:find(side, 1, true) then ids[#ids + 1] = id end
	end
	table.sort(ids)
	local list = { mapID = MAP[cont] }
	for _, id in ipairs(ids) do
		local name = W.TAXI.nodes[id][1]
		list[#list + 1] = { name = name, nodeID = id, type = name == here and "CURRENT" or (all and "REACHABLE") or "DISTANT", cost = 0 }
	end
	return list
end

local function read(w, r, list)
	w:openTaxiMap(r, list)
	w:advance(0.5)
	w:closeTaxiMap(r)
	w:advance(2)
end

-- A real second client that goes online where it stands; returns their first name, which every row's
-- text for them holds.
local function driver(w, r, name, spot, faction)
	local d = T.driver(w, name, { spot = spot, faction = faction })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	w:advance(20)
	local row = r.W.drivers[r.W.Key(name)]
	ok(row and row.state == "open", name .. " was heard")
	return name:match("^%S+")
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

local function has(list, s)
	for _, t in ipairs(list) do if t:find(s, 1, true) then return true end end
	return false
end

test("ui.rider.flightmap: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("UI.Rider.FlightMap", "tests/ui/rider/flightmap_test.lua", {
		["W.UI.FlightMap"] = "table", ["W.UI.FlightMap.State"] = "function", ["W.UI.FlightMap.HomeSlot"] = "function",
		["W.UI.FlightMap.WhereSlot"] = "function", ["W.UI.FlightMap.Build"] = "function",
	})
	T.clean(w)
end)

test("ui.rider.flightmap: no row until a continent is counted, none with the switch off; counts per faction", function()
	for _, c in ipairs({ { "Horde", 35 }, { "Alliance", 37 } }) do
		local w, r, W = world(c[1])
		eq(W.UI.FlightMap.State(), nil, "nothing counted yet")
		read(w, r, sideMap(W, c[1]:sub(1, 1), KAL))
		local s = W.UI.FlightMap.State()
		eq(s.total, c[2], c[1])
		eq(#s.checked, 1)
		eq(#s.unchecked, 1)
		W.db.flightMapCard = false
		eq(W.UI.FlightMap.State(), nil, "switch off")
		W.db.flightMapCard = true
		W.FLIGHTMAP_ON = false
		eq(W.UI.FlightMap.State(), nil, "code switch off")
		T.clean(w)
	end
end)

test("ui.rider.flightmap: a character never sees an enemy flight master; neutral ones show to both", function()
	for _, c in ipairs({ "Horde", "Alliance" }) do
		local w, r, W = world(c)
		local side = c:sub(1, 1)
		read(w, r, sideMap(W, side, KAL))
		read(w, r, sideMap(W, side, EK))
		eq(#W.UI.FlightMap.State().checked, 2)
		local listed, neutral = {}, 0
		for _, per in pairs(W.FlightKnown.Gaps().perContinent) do
			for _, id in ipairs(per.missing) do
				local n = W.TAXI.nodes[id]
				ok(n[5]:find(side, 1, true), c .. " is shown " .. n[1] .. " (" .. n[5] .. ")")
				listed[n[1]] = true
				if n[5] == "HA" then neutral = neutral + 1 end
			end
		end
		for id, n in pairs(W.TAXI.nodes) do
			if n[5] == "HA" then ok(listed[n[1]], c .. " lacks neutral " .. n[1]) end
		end
		ok(neutral > 0, "neutral flight masters listed")
		T.clean(w)
	end
end)

test("ui.rider.flightmap: the page lists drivers and nobody, names no Mage, sends nothing", function()
	local w, r, W = world()
	open(w, r)
	local name = driver(w, r, T.ANA, "Crossroads")
	local function count() return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) end
	W.UI.Show("flightmap")
	w:advance(5) -- (opening the window may ask a newly heard driver one question: that is not the page's doing)
	local before = count()
	W.UI.Refresh(true)
	eq(W.UI.state.screen, "flightmap")
	local page = texts(W.UI.state.screens.flightmap.frame)
	ok(has(page, "Explore"))
	ok(has(page, "Kalimdor") and has(page, "2 of 21"), "Kalimdor is counted")
	ok(has(page, "Eastern Kingdoms: not counted yet"))
	ok(has(page, "Driver open now"))
	ok(has(page, "No driver right now"))
	local names = W.UI.state.screens.flightmap.names
	ok(names.n > 0)
	ok(names.cells[1].wuberTip.text(names.cells[1]):find("Nobody summons there right now", 1, true))
	ok(has(page, name))
	ok(not has(page, "Mage"), "no Mage row")
	ok(not has(page, "Portal"), "no portal row")
	for i = 1, names.n do page[#page + 1] = names.cells[i].wuberTip.text(names.cells[i]) end
	local floors = 0
	for _, t in ipairs(page) do
		if t:find("your nearest flight path", 1, true) then floors = floors + 1 end
		ok(not t:find("From .-, your nearest flight path") or t:find("at least %d+ min"), "a floor is always 'at least': " .. t)
	end
	ok(floors > 0, "a way there without a summon is told")
	eq(count(), before, "drawing the page sends nothing")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.flightmap: clicking the top frame of a row opens the place page, the row on Home the page", function()
	local w, r, W = world()
	open(w, r)
	local name = driver(w, r, T.ANA, "Crossroads")
	W.db.ui = W.db.ui or {}
	W.db.coach = true -- (the first-open coach card has been seen: it would lie over Home)
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.Refresh(true)
	w:advance(1)
	r:clickText("FLIGHT MAP")
	eq(W.UI.state.screen, "flightmap")
	w:advance(1)
	r:clickOn(W.UI.state.screens.flightmap.back)
	eq(W.UI.state.screen, "home", "the back arrow")
	w:advance(1)
	r:clickText("FLIGHT MAP")
	w:advance(1)
	eq(W.UI.state.screen, "flightmap", "opened again from the row")
	r:clickText(name, { pattern = true })
	w:advance(1)
	eq(W.UI.state.screen, "confirm")
	eq(W.UI.state.placeName, "Crossroads")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.flightmap: a near row opens the driver page", function()
	local w, r, W = world()
	open(w, r)
	local name = driver(w, r, T.BEA, "Crossroads")
	local target
	for _, per in pairs(W.FlightKnown.Gaps().perContinent) do
		for _, id in ipairs(per.missing) do
			if W.Explore.For(id).tier == 2 then target = id break end
		end
		if target then break end
	end
	ok(target, "a flight path within reach of a driver but not their town")
	W.UI.Show("flightmap")
	w:advance(1)
	r:clickText(name .. ".*, .* yards away", { pattern = true })
	w:advance(1)
	eq(W.UI.state.screen, "confirm")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.flightmap: all learned is said once, then the row goes", function()
	local w, r, W = world()
	read(w, r, sideMap(W, "H", KAL, nil, true))
	read(w, r, sideMap(W, "H", EK, nil, true))
	ok(W.UI.FlightMap.State().complete)
	W.Char().fly.doneShown = true -- (the page sets this once it has said so)
	eq(W.UI.FlightMap.State(), nil)
	T.clean(w)
end)

-- what stands on the screen: every shown frame of its own, by itself or its name
local function onScreen(r)
	local set = {}
	for _, f in ipairs({ r.env.UIParent:GetChildren() }) do if H.visible(f) then set[f] = f:GetName() or "a frame with no name" end end
	return set
end
-- a flight map opened by the player: nothing else opens with it, not beside it and not later. Then it is closed
local function opensAlone(w, r, list, what)
	local before = onScreen(r)
	w:openTaxiMap(r, list)
	for _, wait in ipairs({ 0.2, 1, 5 }) do
		w:advance(wait)
		for f, name in pairs(onScreen(r)) do
			ok(before[f] or f == r.env.TaxiFrame or f == r.env.FlightMapFrame, what .. ": " .. name .. " opened by itself: " .. table.concat(texts(f), " | "):sub(1, 200))
		end
	end
	eq(#r:findText("FLIGHT PATHS NOTED"), 0, what)
	w:closeTaxiMap(r)
	w:advance(2)
	for f, name in pairs(onScreen(r)) do ok(before[f], what .. ": " .. name .. " is there once the map is closed") end
end
local function thunderBluff() return H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }) end

test("ui.rider.flightmap: a continent counted for the first time opens nothing; the row says it, and its page opens and closes with real clicks", function()
	local w, r, W = world()
	W.db.coach = true
	w:advance(30)
	opensAlone(w, r, thunderBluff(), "the first flight map")
	ok(W.UI.FlightMap.State(), "counted")
	W.UI.Show("home")
	W.UI.state.homeList = true
	W.UI.Refresh(true)
	w:advance(1)
	r:clickText("FLIGHT MAP")
	w:advance(1)
	eq(W.UI.state.screen, "flightmap")
	r:clickOn(W.UI.state.screens.flightmap.back)
	w:advance(1)
	eq(W.UI.state.screen, "home")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.flightmap: nothing opens at a flight map, with Tips off or on, the first time or later", function()
	local w, r, W = world()
	W.db.coach = true
	w:advance(30)
	for _, tips in ipairs({ false, true, true }) do
		W.db.tipsOn, W.db.hints = tips, nil
		opensAlone(w, r, thunderBluff(), "tips " .. tostring(tips))
	end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

-- (its switch said "Flight map card" while there was one; the row was always the other half of it. 2.9.10 turned the tips off once: that never was about the row)
test("ui.rider.flightmap: the switch Explore says what is so, also to whoever had the tips off; Off takes the row away, On brings it back, neither opens anything", function()
	for _, seen in ipairs({ false, true }) do
		local w = T.newWorld()
		local r = T.rider(w, nil, { spot = "Thunder Bluff", saved = { Wuber = { coach = true, sizeAsked = true, popupsOff = true, tipsOn = false, stowOff = true,
			hints = { flightPaths = seen or nil } } } })
		T.settle(w)
		w:advance(30)
		local W, what = r.W, seen and "the card was seen in an older version: " or "never seen: "
		local Rows = W.Mod("UI.Settings.Rows")
		eq(Rows.Value("flightMapCard"), true, what .. "the switch says On")
		W.UI.OpenSettings("riding")
		w:advance(1)
		local t = W.UI.settings.controls.flightMapCard
		eq(t.on, true, what .. "and is drawn so")
		W.UI.Toggle(false)
		w:advance(1)
		opensAlone(w, r, thunderBluff(), what .. "On")
		ok(W.UI.FlightMap.State(), what .. "the row has something to say")
		W.UI.Act(Rows, "set", { id = "flightMapCard", on = false })
		eq(Rows.Value("flightMapCard"), false, what .. "turned off")
		eq(W.UI.FlightMap.State(), nil, what .. "no row")
		opensAlone(w, r, thunderBluff(), what .. "Off")
		W.UI.Act(Rows, "set", { id = "flightMapCard", on = true })
		eq(Rows.Value("flightMapCard"), true, what .. "and on again")
		ok(W.UI.FlightMap.State(), what .. "the row is back")
		opensAlone(w, r, thunderBluff(), what .. "On again")
		eq(W.db.tipsOn, false, what .. "the old choice about tips is left alone")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

test("ui.rider.flightmap: each continent is counted when its own flight map opens, and the page names both", function()
	for _, c in ipairs({ { EK, KAL }, { KAL, EK } }) do
		local w, r, W = world()
		w:advance(30)
		opensAlone(w, r, sideMap(W, "H", c[1]), "the first continent")
		eq(#W.UI.FlightMap.State().checked, 1, "one counted")
		opensAlone(w, r, sideMap(W, "H", c[2]), "the second")
		eq(#W.UI.FlightMap.State().checked, 2, "both continents counted")
		W.UI.Show("flightmap")
		w:advance(1)
		local page = texts(W.UI.state.screens.flightmap.frame)
		ok(has(page, "Kalimdor") and has(page, "Eastern Kingdoms") and not has(page, "not counted yet"), table.concat(page, " | "))
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

test("ui.rider.flightmap: an Alliance character's page, the side taken from the game", function()
	local w, r, W = world("Alliance")
	read(w, r, sideMap(W, "A", KAL, "Auberdine"))
	eq(W.FlightKnown.Gaps().known, 1, "the flight path they stand at")
	eq(W.FlightKnown.Gaps().total, 37)
	local name = driver(w, r, T.ANA, { mapID = 1438, x = 0.5, y = 0.5, zone = "Teldrassil", sub = "Darnassus" }, "Alliance")
	W.UI.Show("flightmap")
	w:advance(5)
	eq(W.UI.state.screen, "flightmap")
	local page = texts(W.UI.state.screens.flightmap.frame)
	local all = table.concat(page, " | ")
	ok(has(page, "Kalimdor") and has(page, "1 of "), all)
	ok(has(page, "Eastern Kingdoms: not counted yet"), all)
	ok(has(page, "Driver open now"), all)
	ok(has(page, name), all)
	for _, enemy in ipairs({ "Crossroads", "Thunder Bluff", "Orgrimmar", "Camp Taurajo", "Freewind Post" }) do
		ok(not has(page, enemy), "a Horde flight master is listed: " .. enemy)
	end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("ui.rider.flightmap: the layout check's row shows on an Alliance character", function()
	local w, r, W = world("Alliance")
	local L = { PHOTO_SCREENS = { { id = "home", run = function() return true end } }, PhotoReset = function() end }
	assert(loadfile(H.root .. "/tests/layout/flightmap_screens.lua"))().install(L, W)
	local screens = {}
	for _, s in ipairs(L.PHOTO_SCREENS) do screens[s.id] = s end
	W.UI.Toggle(true)
	w:advance(1)
	eq(screens.flightmap_row.run(W), true)
	eq(W.Char().fly.side, "A")
	ok(W.UI.FlightMap.State() ~= nil, "the row has a state")
	eq(screens.flightmap_card, nil, "(its card is gone)")
	L.PhotoReset(W)
	T.clean(w)
end)

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if H.exists(LAB_DIR .. "/AutoLayout2.lua") then
	test("ui.rider.flightmap: the Lab's Auto check passes the row and the page on an Alliance character", function()
		local had = H.ADDONS.WuberLab
		H.ADDONS.WuberLab = LAB_DIR
		local passed, err = pcall(function()
			local w = T.newWorld()
			local c = w:addClient("Watcher", { spot = "Stormwind", faction = "Alliance", class = "WARLOCK", money = 100000,
				addons = { "Wuber", "WuberLab" }, allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
			T.settle(w)
			c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
			local L = c.ns.WuberLab
			ok(L.AutoStart({ words = { "flightmap_row", "flightmap_one" } }), "started")
			for _ = 1, 1800 do
				if not L.AutoRunning() then break end
				w:advance(1)
			end
			ok(not L.AutoRunning(), "ended")
			-- (a row that passes is only counted; one that does not is listed)
			for _, row in ipairs(L.lastAuto and L.lastAuto.results or {}) do
				if row.id == "flightmap_row" or row.id == "flightmap_one" then
					ok(row.status == "info", row.id .. " " .. tostring(row.status) .. ": " .. tostring(row.detail))
				end
			end
			local counts = L.lastAuto and L.lastAuto.counts or {}
			eq(counts.skip or 0, 0, "skipped")
			ok((counts.pass or 0) >= 2, "both rows ran")
		end)
		H.ADDONS.WuberLab = had
		if not passed then error(err, 0) end
	end)
end
