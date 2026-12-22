-- Tests of 2.6.4 step 06d: "Skip the boat" / "Skip the zeppelin" dock card offers
-- any open driver on the far continent when no own-destination driver is open.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))() -- (3.0.0) all the words of the card, top to bottom, the fare last
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function addDriver(r, key, opts)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = opts.name or key,
		key = key,
		dest = opts.dest,
		price = opts.price or 10000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service,
		heard = r.env.GetTime(),
	}
end

local function setPos(r, mapID, x, y, subzone, zone)
	r.player.mapID = mapID
	r.player.x = x
	r.player.y = y
	if subzone ~= nil then r.player.subzone = subzone end
	if zone ~= nil then r.player.zone = zone end
end

test("skip_boat_far: far-continent driver is offered when no own-destination driver is open", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 10000 })

	-- Horde rider on Undercity zeppelin tower (map 1420, 0.6074, 0.5887)
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "zeppelin card shows for far-continent driver to Thunder Bluff")
	eq(said(c), "Skip the zeppelin? Mia summons to Thunder Bluff · 1g", "card names Thunder Bluff")
	ok(type(c.wuberShown.tip) == "string" and c.wuberShown.tip:find("Thunder Bluff", 1, true) ~= nil, "tooltip names Thunder Bluff")

	r:clickOn(c.book)
	w:advance(0.5)
	eq(W.UI.state.confirmKey, "mia runner", "clicking Book opens Confirm for Mia")
	T.clean(w)
end)

test("skip_boat_far: own destination wins when both are open even if far-side is cheaper", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 5000 })
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Orgrimmar", price = 20000 })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "card shows")
	eq(said(c), "Skip the zeppelin? Bob summons to Orgrimmar · 2g", "own destination Orgrimmar wins over cheaper Thunder Bluff")
	T.clean(w)
end)

test("skip_boat_far: near-side driver is never offered", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	-- Stonard is on Eastern Kingdoms (same side as Undercity)
	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Stonard", price = 10000 })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	ok(not (Mod.Card() and H.visible(Mod.Card())), "near-side Eastern Kingdoms driver is not offered at Undercity")
	T.clean(w)
end)

test("skip_boat_far: busy drivers are never offered; open far-side beats busy own-dest", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 10000, state = "busy" })
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Orgrimmar", price = 10000, state = "busy" })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "busy drivers to both own and far side stay silent")

	-- Open far-side driver + busy own-destination driver -> open far-side driver is offered
	W.drivers["mia runner"].state = "open"
	setPos(r, 1420, 0.50, 0.50, "Tirisfal Glades", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "open far-side driver shows when own-dest driver is busy")
	eq(said(c), "Skip the zeppelin? Mia summons to Thunder Bluff · 1g", "offers open Thunder Bluff driver")
	T.clean(w)
end)

test("skip_boat_far: two far-side drivers pick higher prominence over cheaper price", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	local origProm = W.UI.Prominence
	local glows = { ["mia runner"] = 2, ["bob stone"] = 0 }
	W.UI.Prominence = function(d) return glows[d.key] or 0 end

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 30000 })
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Gadgetzan", price = 10000 })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "card shows for prominent far-side driver")
	eq(said(c), "Skip the zeppelin? Mia summons to Thunder Bluff · 3g", "higher prominence wins over lower price")

	W.UI.Prominence = origProm
	T.clean(w)
end)

test("skip_boat_far: two far-side drivers with equal prominence pick lower price", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	local origProm = W.UI.Prominence
	W.UI.Prominence = function() return 0 end

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 30000 })
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Gadgetzan", price = 10000 })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "card shows for cheaper far-side driver")
	eq(said(c), "Skip the zeppelin? Bob summons to Gadgetzan · 1g", "equal prominence picks cheaper price")

	W.UI.Prominence = origProm
	T.clean(w)
end)

test("skip_boat_far: unplaceable destination is skipped, never guessed", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Nowhereia", price = 10000 })

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	ok(not (Mod.Card() and H.visible(Mod.Card())), "unknown destination name is skipped")

	-- Known place whose world position cannot be resolved is also skipped
	local origPlaceWorld = W.PlaceWorld
	local origDrivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Thunder Bluff", price = 10000, state = "open", team = 3, heard = r.env.GetTime() } }
	W.drivers = origDrivers
	W.PlaceWorld = function(p)
		if p and p.name == "Thunder Bluff" then return nil end
		return origPlaceWorld(p)
	end

	setPos(r, 1420, 0.50, 0.50, "Tirisfal Glades", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	ok(not (Mod.Card() and H.visible(Mod.Card())), "known destination with nil PlaceWorld is skipped")
	W.PlaceWorld = origPlaceWorld
	T.clean(w)
end)

test("skip_boat_far: silent in instance and once per visit for far-side offer", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Thunder Bluff", price = 10000 })
	local origInInstance = W.InInstance
	W.InInstance = function() return true end

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "silent in an instance")

	W.InInstance = origInInstance
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "shows once out of instance")

	-- Leave radius and return in same subzone -> once per visit holds
	setPos(r, 1420, 0.10, 0.10, "Brill", "Tirisfal Glades")
	w:advance(1.5)
	ok(not H.visible(c), "hides when leaving radius")

	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(5.5)
	ok(not H.visible(c), "once per visit holds for far-side offer")
	T.clean(w)
end)

test("skip_boat_far: boat dock gets boat wording for far-side driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", faction = "Alliance", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Stormwind", price = 10000 })

	setPos(r, 1413, 0.6380, 0.3875, "Ratchet", "The Barrens")
	r:fire("ZONE_CHANGED_INDOORS")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "boat card shows at Ratchet for far-side Stormwind driver")
	eq(said(c), "Skip the boat? Mia summons to Stormwind · 1g", "uses boat wording for far-side driver")
	T.clean(w)
end)

test("skip_boat_far: Durotar towers prefer own-destination Grom'gol over nearer spot's far-side driver", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	-- Stand right on the Orgrimmar->Undercity tower spot (map 1411, 0.5082, 0.1354);
	-- Orgrimmar->Grom'gol spot (1411, 0.5069, 0.1289) is also in range, slightly further.
	-- No Undercity driver, cheap far-side Booty Bay driver, more expensive own-dest Grom'gol driver.
	addDriver(r, "mia runner", { name = "Mia Runner", dest = "Booty Bay", price = 5000 })
	addDriver(r, "bob stone", { name = "Bob Stone", dest = "Grom'gol", price = 20000 })

	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "card shows on Durotar towers")
	eq(said(c), "Skip the zeppelin? Bob summons to Grom'gol · 2g", "own-destination Grom'gol wins over nearer tower's far-side Booty Bay")
	T.clean(w)
end)
