-- (3.0.0) Very low fares are quiet (W.DriverList.Quiet): who is, who never is, and that a quiet driver leads nothing: last in
-- "Best" among the drivers who can take the rider, not in "For you", not the lowest fare of a place, no strong glow, not the
-- first in a toast; and that the orders a player asks for stay honest. Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(T.H)

-- a D heard on the channel. o: dest, price, state, queue, team, rank, speed (usual summon), hour (WUBER HOUR), ver
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 35 do f[i] = "" end
	for i, v in ipairs({ "D", "1", o.dest or "Ratchet", "1413", "500", "500", tostring(o.price or 20000), "Svc", o.state or "open", tostring(o.team or 3), "4",
		"", o.ver or "2.9.5", "", tostring(o.queue or 0), "1", "", "1" }) do f[i] = v end
	f[23], f[24] = o.speed and tostring(o.speed) or "", o.rank and tostring(o.rank) or ""
	if o.hour then f[35] = "1" end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = (d.d or d.driver or d).name end
	return table.concat(out, ",")
end
local function rider(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	return w, r, r.W.DriverList
end
-- the names of the quiet ones among everybody heard
local function quiet(r)
	local out = {}
	for key in pairs(r.W.drivers) do if r.W.DriverList.Quiet(key) then out[#out + 1] = r.W.drivers[key].name end end
	table.sort(out)
	return table.concat(out, ",")
end

test("quiet price: under 1g is quiet when somebody else drives there, whatever they ask", function()
	local w, r, DL = rider()
	beacon(w, "Low Lock", { price = 5000 })
	eq(quiet(r), "", "alone for Ratchet: shown as usual")
	beacon(w, "Far Lock", { price = 20000, dest = "Gadgetzan" })
	eq(quiet(r), "", "somebody at another place changes nothing")
	beacon(w, "Shut Lock", { price = 20000, state = "paused" })
	eq(quiet(r), "", "nor does one who takes nobody")
	beacon(w, "Fair Lock", { price = 20000 })
	eq(quiet(r), "Low Lock", "another open driver for Ratchet")
	eq(DL.Quiet(r.W.drivers["low lock"]), true, "asked with a driver")
	eq(DL.Quiet({ key = "low lock", raw = r.W.drivers["low lock"] }), true, "asked with a screen's row")
	eq(DL.Quiet(nil), false, "asked with nothing")
	eq(DL.Quiet("nobody here"), false, "asked with a stranger")
	beacon(w, "Low Lock", { price = 9999 })
	eq(quiet(r), "Low Lock", "99s 99c is under 1g")
	beacon(w, "Low Lock", { price = 10000 })
	eq(quiet(r), "", "1g is not")
	eq(r.W.drivers["low lock"].price, 10000, "the fare is as asked")
	T.clean(w)
end)

test("quiet price: under half of the usual fare, from four open drivers on", function()
	local w, r = rider()
	beacon(w, "Aye One", { price = 30000 })
	beacon(w, "Bee Two", { price = 30000 })
	beacon(w, "Low Lock", { price = 14900 })
	eq(quiet(r), "", "three open: no usual fare yet")
	beacon(w, "Cee Three", { price = 30000, state = "busy" })
	eq(quiet(r), "", "a busy one does not count")
	beacon(w, "Cee Three", { price = 30000 })
	eq(quiet(r), "Low Lock", "four open, usual 3g")
	beacon(w, "Low Lock", { price = 15000 })
	eq(quiet(r), "", "exactly half is not under half")
	beacon(w, "Low Lock", { price = 14900, state = "busy" })
	beacon(w, "Dee Four", { price = 30000 })
	eq(quiet(r), "Low Lock", "a busy driver with a very low fare is quiet as well")
	-- drivers known only from somebody else's list count for nothing, or one liar could make honest drivers quiet
	r.W.drivers["cee three"].told, r.W.drivers["dee four"].told = true, true
	w:advance(0.1)
	eq(quiet(r), "", "two of the dear ones are hearsay")
	r.W.drivers["low lock"].told, r.W.drivers["low lock"].price = true, 5000
	w:advance(0.1)
	eq(quiet(r), "Low Lock", "a row from hearsay can be quiet itself")
	T.clean(w)
end)

test("quiet price: never a favourite, WUBER HOUR, or a guild ride on the house", function()
	local w, r = rider()
	beacon(w, "Fair Lock", { price = 20000 })
	beacon(w, "Low Lock", { price = 5000 })
	beacon(w, "Hour Lock", { price = 6700, hour = true })
	eq(quiet(r), "Low Lock", "WUBER HOUR's 67s is not a low fare")
	r.W.ToggleFav("Low Lock")
	eq(quiet(r), "", "a favourite never is")
	r.W.ToggleFav("Low Lock")
	eq(quiet(r), "Low Lock", "no favourite any more")
	local was = r.W.GuildRideWith
	r.W.GuildRideWith = function(d) return d.name == "Low Lock" end
	w:advance(0.1)
	eq(quiet(r), "", "a guild ride on the house has no fare to speak of")
	r.W.GuildRideWith = was
	r.W.HideDriver("Fair Lock")
	beacon(w, "Hour Lock", { price = 6700, hour = true, dest = "Gadgetzan" })
	eq(quiet(r), "", "a hidden driver is nobody else for that place")
	T.clean(w)
end)

test("quiet price: Best has the fare last, and a very low one behind everybody who can take the rider", function()
	local w, r, DL = rider()
	-- the same in everything but the fare, then rank, speed, queue and crew each win over a lower fare
	beacon(w, "Same Dear", { price = 30000 })
	beacon(w, "Same Cheap", { price = 20000 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "all else the same: the lower fare")
	beacon(w, "Same Dear", { price = 30000, rank = 50 })
	eq(names(DL.Sorted("best")), "Same Dear,Same Cheap", "more summons before a lower fare")
	beacon(w, "Same Dear", { price = 30000, speed = 60 })
	eq(names(DL.Sorted("best")), "Same Dear,Same Cheap", "the quicker before a lower fare")
	beacon(w, "Same Cheap", { price = 20000, team = 1 })
	beacon(w, "Same Dear", { price = 30000 })
	eq(names(DL.Sorted("best")), "Same Dear,Same Cheap", "a whole crew before a lower fare")
	-- the very low one is better in all of that, and still last of the open ones; busy and paused come after
	beacon(w, "Low Lock", { price = 5000, rank = 900, speed = 30 })
	beacon(w, "Busy Lock", { price = 20000, state = "busy", queue = 1 })
	beacon(w, "Busy Low", { price = 5000, state = "busy" })
	eq(names(DL.Sorted("best")), "Same Dear,Same Cheap,Low Lock,Busy Lock,Busy Low", "last among those as ready")
	eq(names(DL.OpenFor("Ratchet")), "Same Dear,Same Cheap,Low Lock", "a request for the place asks them last")
	local plan = r.W.Booking.Plan("Ratchet")
	eq(names(plan.drivers), "Same Dear,Same Cheap,Low Lock", "and so does the page")
	eq(plan.drivers[3].quiet, true, "which can tell")
	eq(plan.drivers[1].quiet, nil, "only for that one")
	eq(plan.drivers[3].price, 5000, "and asks at the real fare")
	-- the orders the player asks for
	eq(DL.Sorted("price")[1].name, "Busy Low", "Price is honest")
	eq(DL.Sorted("ready")[1].name, "Low Lock", "Ready now is honest")
	-- a VIG code does not carry a very low fare to the top
	r.W.IsVig = function(key) return key == "low lock" or key == "same cheap" end
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear,Low Lock,Busy Lock,Busy Low", "VIG first, a very low one not")
	r.W.ToggleFav("Low Lock")
	eq(names(DL.Sorted("best")):match("^[^,]+"), "Low Lock", "a favourite's VIG counts as ever")
	T.clean(w)
end)

test("quiet price: not in For you, and not the driver a toast names", function()
	local w, r = rider()
	w:move(r.player.name, "Barrens")
	r:setBindLocation("Orgrimmar")
	r:setItemCooldown(6948, r.env.GetTime(), 1800, 1)
	beacon(w, "Low Lock", { price = 5000, dest = "Orgrimmar" })
	beacon(w, "Fair Lock", { price = 20000, dest = "Orgrimmar", rank = 0 })
	w:advance(12)
	local list = r.W.ForYou()
	eq(list[1] and list[1].driver and list[1].driver.name, "Fair Lock", "the suggestion shows the other one")
	beacon(w, "Fair Lock", { price = 8000, dest = "Orgrimmar" })
	w:advance(12)
	list = r.W.ForYou()
	eq(list[1].place, "Orgrimmar", "both very low: the place is still suggested")
	eq(list[1].driver, nil, "with nobody's name")
	T.clean(w)

	w, r = rider()
	local hit, count
	r.W.Listen("WATCH_HIT", function(d, n) hit, count = d.name, n end)
	r.W.ToggleWatch("Gadgetzan")
	beacon(w, "Low Lock", { price = 5000, dest = "Gadgetzan" })
	beacon(w, "Fair Lock", { price = 20000, dest = "Gadgetzan" })
	w:advance(8)
	eq(hit, "Fair Lock", "the toast names the other one")
	eq(count, 2, "and counts both")
	T.clean(w)
end)

-- the kit's list (UI.Drivers), which every page of the rider takes its drivers from
test("quiet price: every page's list of drivers follows the rider's sort: last under Best, in price order under Price", function()
	local w, r, DL = rider()
	local UI, bar = r.W.UI, r.W.Mod("UI.Rider.ListBar")
	beacon(w, "Dear Lock", { price = 30000 })
	beacon(w, "Fair Lock", { price = 20000, rank = 90 })
	beacon(w, "Low Lock", { price = 5000, rank = 900, speed = 20 })
	beacon(w, "Busy Lock", { price = 12000, state = "busy" })
	beacon(w, "Shut Lock", { price = 11000, state = "paused" })
	eq(quiet(r), "Low Lock", "control: one very low fare")
	r.W.db.listButtons = true -- (the Sort chip shows)
	bar.SetOrder("best")
	eq(names(UI.Drivers()), "Fair Lock,Dear Lock,Low Lock,Busy Lock,Shut Lock", "Best: behind the others who are open")
	eq(names(UI.Drivers()), names(DL.Sorted("best")), "the same order as the engine's")
	bar.SetOrder("price")
	eq(names(UI.Drivers()), "Low Lock,Fair Lock,Dear Lock,Busy Lock,Shut Lock", "Price: where the fare belongs")
	bar.SetOrder("ready")
	eq(names(UI.Drivers()), "Low Lock,Fair Lock,Dear Lock,Busy Lock,Shut Lock", "Ready now: honest as well")
	-- a page can ask for one of them, whatever the rider chose
	eq(UI.Drivers(nil, "best")[1].name, "Fair Lock", "asked for Best")
	bar.SetOrder("best")
	eq(UI.Drivers(nil, "price")[1].name, "Low Lock", "asked for Price")
	eq(#UI.Drivers(1), 1, "just one")
	-- with the chip hidden: the usual order of the driver list
	r.W.db.listButtons = nil
	eq(names(UI.Drivers()), names(UI.Drivers(nil, bar.Order())), "no Sort chip: the list's usual order")
	-- the only driver for a place leads like any other
	beacon(w, "Lone Lock", { price = 5000, dest = "Gadgetzan", rank = 950 })
	eq(UI.Drivers(nil, "best")[1].name, "Lone Lock", "the only one for Gadgetzan is not quiet")
	eq(UI.Drivers(nil, "best")[1].price, 5000, "at the true fare")
	T.clean(w)
end)

test("quiet price: a place's lowest fare is never a very low one", function()
	local w, r, DL = rider()
	beacon(w, "Low Lock", { price = 5000 })
	beacon(w, "Aye One", { price = 20000 })
	beacon(w, "Bee Two", { price = 30000 })
	local lo, mid, hi, n = DL.PriceRange("Ratchet")
	eq(table.concat({ lo, mid, hi, n }, ","), "20000,25000,30000,2", "what drivers read of each other")
	eq(DL.PriceRange(), 20000, "and over all places")
	local e = DL.PlaceSummary()[1]
	eq(table.concat({ e.lo, e.mid, e.hi, e.priceCount, e.open }, ","), "20000,25000,30000,2,3", "the board: the fares of two, all three counted")
	eq(e._low, nil, "no scratch left in it")
	local g = DL.PlaceGroups(DL.Sorted("price"))[1]
	eq(g.minPrice, 20000, "the place's fare")
	eq(g.quietCount, 1, "one is quiet")
	eq(g.openCount, 3, "and counted")
	ok(g.fastest.name ~= "Low Lock", "not the one the row is about")
	-- only very low ones: no fare on the place, the drivers' hint says what there is
	beacon(w, "Aye One", { price = 6000 })
	beacon(w, "Bee Two", { price = 7000 })
	eq(quiet(r), "Aye One,Bee Two,Low Lock", "all three")
	g = DL.PlaceGroups(DL.Sorted("price"))[1]
	eq(g.minPrice, nil, "no fare to lead with")
	eq(g.quietCount, 3, "all quiet")
	eq(DL.PriceRange("Ratchet"), 5000, "drivers read the real ones")
	eq(DL.PlaceSummary()[1].lo, 5000, "on the board as well")
	-- alone it is the place's fare like any other
	r.W.HideDriver("Aye One")
	r.W.HideDriver("Bee Two")
	g = DL.PlaceGroups(DL.Sorted("price"))[1]
	eq(g.minPrice, 5000, "the only one for that place")
	T.clean(w)
end)

test("quiet price: no strong glow, and none taken from the others", function()
	local w, r = rider()
	beacon(w, "Low Lock", { price = 5000 })
	beacon(w, "Aye One", { price = 20000 })
	beacon(w, "Bee Two", { price = 30000 })
	eq((r.W.Prominence(r.W.drivers["low lock"])), 0.15, "as quiet as a busy one")
	eq((r.W.Prominence(r.W.drivers["aye one"])), 0.7, "the lowest of the usual fares glows most")
	T.clean(w)
end)

test("quiet price: asking for every row makes no garbage", function()
	local w, r, DL = rider()
	for i = 1, 12 do beacon(w, "Lock " .. string.char(64 + i), { price = i % 3 == 0 and 5000 or 20000, dest = i % 2 == 0 and "Ratchet" or "Gadgetzan" }) end
	local rows = DL.Sorted("best")
	local low = 0
	for _, d in ipairs(rows) do if DL.Quiet(d) then low = low + 1 end end
	eq(low, 4, "four of twelve")
	local now = r.env.GetTime()
	r.env.GetTime = function() now = now + 0.01 return now end -- (every question comes at another moment: worked out anew each time)
	local kb = allocKB(function() for _ = 1, 20 do for i = 1, #rows do DL.Quiet(rows[i]) end end end)
	ok(kb < 2, ("240 questions: %.1f KB"):format(kb))
	T.clean(w)
end)
