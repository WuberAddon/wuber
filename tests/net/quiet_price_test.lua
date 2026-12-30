-- (3.0.0) Very low fares are quiet (W.DriverList.Quiet): who is, who never is, and that a quiet driver leads nothing: last in
-- "Best" among the drivers who can take the rider, not in "For you", not the lowest fare of a place, no strong glow, not the
-- first in a toast; and that the orders a player asks for stay honest. Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(T.H)

-- a D heard on the channel. o: dest, price, state, queue, team, rank, speed (usual summon), hour (WUBER HOUR), ver, ahead
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 35 do f[i] = "" end
	for i, v in ipairs({ "D", "1", o.dest or "Ratchet", "1413", "500", "500", tostring(o.price or 20000), "Svc", o.state or "open", tostring(o.team or 3), "4",
		"", o.ver or "2.9.5", "", tostring(o.queue or 0), "1", "", "1" }) do f[i] = v end
	f[23], f[24] = o.speed and tostring(o.speed) or "", o.rank and tostring(o.rank) or ""
	if o.ahead then f[30] = tostring(o.ahead) end
	if o.hour then f[35] = "1" end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end
local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = (d.d or d.driver or d).name end
	return table.concat(out, ",")
end
-- hour: the realm's clock stands inside WUBER HOUR (16:20 to 17:20), else outside it
local function rider(opts, hour)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	r.env.GetGameTime = function() return hour and 16 or 12, 30 end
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
	beacon(w, "Low Lock", { price = 5000, state = "busy" })
	eq(quiet(r), "Low Lock", "a busy driver with a very low fare is quiet as well")
	-- drivers known only from somebody else's list count for nothing, or a made-up one could make an honest driver quiet
	beacon(w, "Low Lock", { price = 5000 })
	r.W.drivers["fair lock"].told = true
	w:advance(0.1)
	eq(quiet(r), "", "the other one is hearsay")
	r.W.drivers["fair lock"].told, r.W.drivers["low lock"].told = nil, true
	w:advance(0.1)
	eq(quiet(r), "Low Lock", "a row from hearsay can be quiet itself")
	T.clean(w)
end)

-- who is offered first to 100 riders of the place, as shares: { ["Low Lock"] = 1 }, each about 0.01
local function offered(r)
	local me, first = r.W.myKey, {}
	for i = 1, 100 do
		r.W.myKey = "rider " .. i * 7919 .. " late"
		local list = r.W.DriverList.OpenFor("Ratchet")
		first[list[1].name] = (first[list[1].name] or 0) + 0.01
	end
	r.W.myKey = me
	return first
end

-- (24 December) until then a fare under half of the usual one at the place was very low too, and the big button took a dearer driver
test("quiet price: from 1g on a cheap driver is picked like anyone else, however much the others ask; under 1g they are not", function()
	local w, r, DL = rider()
	for _, n in ipairs({ "Aye One", "Bee Two", "Cee Three", "Dee Four" }) do beacon(w, n, { price = 50000 }) end
	beacon(w, "Low Lock", { price = 20000 })
	eq(quiet(r), "", "2g where 5g is usual")
	ok((offered(r)["Low Lock"] or 0) > 0.99, "every rider is offered the 2g driver")
	eq(r.W.Booking.Plan("Ratchet").drivers[1].name, "Low Lock", "the page's own plan too")
	eq(r.W.Booking.Plan("Ratchet").drivers[1].quiet, nil, "and it may say the fare in a headline")
	eq(DL.Sorted("best")[1].name, "Low Lock", "first in Best")
	eq(DL.Sorted("list")[1].name, "Low Lock", "first in the list")
	beacon(w, "Low Lock", { price = 10000 })
	eq(quiet(r), "", "1g, a fifth of the usual fare")
	ok((offered(r)["Low Lock"] or 0) > 0.99, "is picked as well")
	-- sharing within 1g: 2g and 2g 90s are close, whatever the others ask
	beacon(w, "Low Lock", { price = 20000 })
	beacon(w, "Aye One", { price = 29000 })
	local share = offered(r)
	ok(math.abs((share["Low Lock"] or 0) - 0.5) < 0.16 and math.abs((share["Aye One"] or 0) - 0.5) < 0.16, "2g and 2g 90s share the riders")
	-- under 1g: last of those who are free, 99s as an older Wuber's 50s
	for _, c in ipairs({ { 9900, "3.0.0" }, { 5000, "2.9.10" } }) do
		beacon(w, "Low Lock", { price = c[1], ver = c[2] })
		eq(quiet(r), "Low Lock", c[1] .. " is very low")
		local list = DL.OpenFor("Ratchet")
		eq(list[#list].name, "Low Lock", c[1] .. ": asked last")
		eq(offered(r)["Low Lock"], nil, c[1] .. ": offered first to nobody")
	end
	-- one who let this player down is after the others, a cheap one too; a VIG mark changes nothing
	beacon(w, "Low Lock", { price = 20000 })
	local was = r.W.LetDown
	r.W.LetDown = function(key) return key == "low lock" end
	eq(DL.OpenFor("Ratchet")[1].name, "Aye One", "let down: the next one")
	eq(DL.OpenFor("Ratchet")[5].name, "Low Lock", "and they are last")
	r.W.LetDown = was
	r.W.IsVig = function(key) return key == "bee two" end
	local marked = names(DL.OpenFor("Ratchet"))
	r.W.IsVig = function() return false end
	eq(marked, names(DL.OpenFor("Ratchet")), "a VIG at 5g stands where the fare puts them")
	T.clean(w)
end)

-- a driver who already has riders is no other choice: whoever is free comes first, also with a very low fare
test("quiet price: a free driver under 1g is before a dearer one who has riders ahead or waiting, and last again beside one who is free", function()
	for _, line in ipairs({ { ahead = 1 }, { ahead = 2 }, { queue = 1 }, { queue = 2, ahead = 2 } }) do
		local w, r, DL = rider()
		local UI, what = r.W.UI, ("9g with %d ahead, %d waiting: "):format(line.ahead or 0, line.queue or 0)
		-- the driver list on the screen, the page's own plan and what a booking asks: one order
		local function all(want, why)
			eq(names(DL.OpenFor("Ratchet")), want, what .. why .. ": asked")
			eq(names(r.W.Booking.Plan("Ratchet").drivers), want, what .. why .. ": the page's plan")
			eq(names(UI.Drivers(nil, "list")), want, what .. why .. ": the list on the screen")
			eq(names(UI.Drivers(nil, "best")), want, what .. why .. ": Best")
		end
		beacon(w, "Low Lock", { price = 5000, ver = "2.9.11" })
		beacon(w, "Dear Lock", { price = 90000, ver = "2.9.11", queue = line.queue, ahead = line.ahead })
		all("Low Lock,Dear Lock", "the free one first")
		eq(quiet(r), "", what .. "nobody is quiet")
		eq(r.W.Booking.Plan("Ratchet").drivers[1].quiet, nil, what .. "and the page may name the fare")
		eq(DL.PlaceGroups(DL.Sorted("price"))[1].minPrice, 5000, what .. "as the place's row does")
		eq(DL.PriceRange("Ratchet"), 90000, what .. "but no driver is asked to go under it")
		eq(DL.PlaceSummary()[1].lo, 90000, what .. "nor on the board")
		-- both have riders: the fare and the line decide, as for everybody
		beacon(w, "Low Lock", { price = 5000, ver = "2.9.11", queue = line.queue, ahead = line.ahead })
		all("Low Lock,Dear Lock", "both have riders")
		-- another one who is free: last again, whatever that one asks
		beacon(w, "Low Lock", { price = 5000, ver = "2.9.11" })
		beacon(w, "Fair Lock", { price = 95000 })
		all("Fair Lock,Dear Lock,Low Lock", "somebody else is free")
		eq(quiet(r), "Low Lock", what .. "and is quiet again")
		beacon(w, "Fair Lock", { price = 95000, state = "paused" })
		beacon(w, "Dear Lock", { price = 90000, ver = "2.9.11" })
		eq(names(DL.OpenFor("Ratchet")), "Dear Lock,Low Lock", what .. "the line is gone: both are free")
		-- a favourite and a VIG stand where they stood
		beacon(w, "Dear Lock", { price = 90000, ver = "2.9.11", queue = line.queue, ahead = line.ahead })
		r.W.ToggleFav("Dear Lock")
		eq(names(DL.OpenFor("Ratchet")), "Dear Lock,Low Lock", what .. "the rider's favourite first")
		r.W.ToggleFav("Dear Lock")
		beacon(w, "Fair Lock", { price = 95000 })
		r.W.IsVig = function(key) return key == "fair lock" end
		eq(names(DL.OpenFor("Ratchet")), "Fair Lock,Dear Lock,Low Lock", what .. "a VIG who is free first")
		T.clean(w)
	end
end)

test("quiet price: in WUBER HOUR its drivers at 67s are first, before a cheap one, and an older Wuber's 50s stays last", function()
	local w, r, DL = rider(nil, true)
	for _, n in ipairs({ "Aye One", "Bee Two", "Cee Three" }) do beacon(w, n, { price = 50000 }) end
	beacon(w, "Cheap Lock", { price = 10000 })
	beacon(w, "Hour Lock", { price = 6700, hour = true })
	eq(quiet(r), "", "nobody is very low")
	eq(DL.OpenFor("Ratchet")[1].name, "Hour Lock", "67s in the hour is first")
	eq(DL.OpenFor("Ratchet")[2].name, "Cheap Lock", "then 1g")
	ok((offered(r)["Hour Lock"] or 0) > 0.99, "for every rider")
	beacon(w, "Old Lock", { price = 5000, ver = "2.9.10" })
	eq(quiet(r), "Old Lock", "50s of an older Wuber, not in the hour")
	local list = DL.OpenFor("Ratchet")
	eq(list[1].name, "Hour Lock", "the hour's driver is still first")
	eq(list[#list].name, "Old Lock", "and 50s last")
	eq(DL.Sorted("best")[1].name, "Hour Lock", "in Best too")
	T.clean(w)
end)

test("quiet price: never a favourite, WUBER HOUR, or a guild ride on the house", function()
	-- (2.9.6) the hour's mark counts while it is WUBER HOUR by the realm's clock, and at no other time
	local w0, r0 = rider()
	beacon(w0, "Fair Lock", { price = 20000 })
	beacon(w0, "Hour Lock", { price = 6700, hour = true })
	eq(quiet(r0), "Hour Lock", "outside the hour its mark excuses no low fare")
	T.clean(w0)
	local w, r = rider(nil, true)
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
	-- (2.9.6) what a driver says of themselves (summons made, usual time, a whole crew) moves nobody up past a lower fare, one by one
	-- or all of it at once; until 2.9.5 each of them did, and this test asked for that
	-- (2.9.8: 3g 50s, not 3g: up to half as much again shares the riders of a place, the test below)
	beacon(w, "Same Dear", { price = 35000 })
	beacon(w, "Same Cheap", { price = 20000 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "all else the same: the lower fare")
	beacon(w, "Same Dear", { price = 35000, rank = 50 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "many summons, claimed, are not before a lower fare")
	beacon(w, "Same Dear", { price = 35000, speed = 60 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "a quick usual time, claimed, is not either")
	beacon(w, "Same Cheap", { price = 20000, team = 1 })
	beacon(w, "Same Dear", { price = 35000 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "nor a whole crew")
	beacon(w, "Same Dear", { price = 35000, rank = 999, speed = 30 })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear", "nor all of it at once")
	-- the very low one claims the most, asks the least, and is still last of the open ones; busy and paused come after
	beacon(w, "Low Lock", { price = 5000, rank = 900, speed = 30 })
	beacon(w, "Busy Lock", { price = 20000, state = "busy", queue = 1 })
	beacon(w, "Busy Low", { price = 5000, state = "busy" })
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear,Low Lock,Busy Lock,Busy Low", "last among those as ready")
	eq(names(DL.OpenFor("Ratchet")), "Same Cheap,Same Dear,Low Lock", "a request for the place asks them last")
	local plan = r.W.Booking.Plan("Ratchet")
	eq(names(plan.drivers), "Same Cheap,Same Dear,Low Lock", "and so does the page")
	eq(plan.drivers[3].quiet, true, "which can tell")
	eq(plan.drivers[1].quiet, nil, "only for that one")
	eq(plan.drivers[3].price, 5000, "and asks at the real fare")
	-- the orders the player asks for
	eq(DL.Sorted("price")[1].name, "Busy Low", "Price is honest")
	eq(DL.Sorted("ready")[1].name, "Low Lock", "Ready now is honest")
	-- (3.0.0) a VIG mark moves nobody: a dearer one stays behind, a very low fare stays quiet
	r.W.IsVig = function(key) return key == "same dear" end
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear,Low Lock,Busy Lock,Busy Low", "a dearer VIG")
	r.W.IsVig = function(key) return key == "low lock" or key == "same dear" or key == "busy low" end
	eq(names(DL.Sorted("best")), "Same Cheap,Same Dear,Low Lock,Busy Lock,Busy Low", "nor a very low one")
	eq(names(DL.Sorted("list")), "Same Cheap,Same Dear,Low Lock,Busy Lock,Busy Low", "in the list too")
	eq(DL.Quiet("low lock"), true, "a VIG's very low fare is in no headline")
	eq(DL.Quiet("busy low"), true, "a busy one with a very low fare is not")
	T.clean(w)
end)

-- (2.9.8) fares close to the cheapest share the riders of a place, but a very low one is not the cheapest they are measured by
test("quiet price: a very low fare neither sets the fare that others are close to nor shares with them", function()
	local LOW = "Low Lock"
	-- low fare, two others, whether those two share (else the cheaper is first)
	for _, c in ipairs({ { 5000, 10000, 15000, true }, { 9900, 10000, 15000, true }, { 9900, 10000, 15001, false }, { 6700, 15000, 22500, true },
		{ 9900, 20000, 30000, true }, { 9900, 30000, 40000, true } }) do
		local w, r, DL = rider()
		beacon(w, "Aa Lock", { price = c[2] })
		beacon(w, "Bb Lock", { price = c[3] })
		beacon(w, LOW, { price = c[1] })
		eq(quiet(r), LOW, c[1] .. ": setup: very low")
		local me, first = r.W.myKey, {}
		for i = 1, 200 do
			r.W.myKey = "rider " .. i * 7919 .. " late"
			local list = DL.OpenFor("Ratchet")
			eq(list[#list].name, LOW, c[1] .. " beside " .. c[2] .. " and " .. c[3] .. ": last for every rider")
			first[list[1].name] = (first[list[1].name] or 0) + 1 / 200
		end
		r.W.myKey = me
		local aa = first["Aa Lock"] or 0
		if c[4] then ok(aa > 0.35 and aa < 0.65, c[1] .. " beside " .. c[2] .. " and " .. c[3] .. ": the two share: " .. aa)
		else eq(aa > 0.999, true, c[1] .. " beside " .. c[2] .. " and " .. c[3] .. ": the cheaper of the two first") end
		T.clean(w)
	end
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
	eq(names(UI.Drivers()), names(DL.Sorted("list")), "the same order as the engine's")
	eq(names(UI.Drivers()), names(DL.Sorted("best")), "and nobody with a VIG mark: the order Wuber picks by")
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
