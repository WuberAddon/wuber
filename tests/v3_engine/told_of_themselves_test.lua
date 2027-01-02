-- tests/v3_engine/told_of_themselves_test.lua: what a driver only says of themselves (how many summons, how big the crew, the usual time
-- of a summon) decides no order (2.9.6, Net/DriverList.lua and Net/Beacons.lua): two drivers alike but for those three stand in the
-- same order whatever they say, in every order the player can pick, in what a booking asks by itself, and in how strongly they glow.
-- The three stand on the row to read. Run through tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/lib/strangers.lua")
local SPOT, ONE, TWO = "Ratchet", "One Driver", "Two Driver"

local LITTLE, MUCH = { team = 1, avg = 900 }, { team = 3, avg = 20, count = 9000 } -- (20 s: the least that is believed since 2.9.9)

-- the driver's beacon, as heard
local function say(w, r, name, price, says, state)
	if not w:player(name) then S.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4] = SPOT, "1413", "500", "500"
	f[5], f[7], f[8], f[9], f[11] = tostring(price), state or "open", tostring(says.team), "4", r.W.VERSION
	f[13], f[14], f[16], f[21], f[22] = "0", "1", "1", tostring(says.avg), says.count and tostring(says.count) or ""
	w:inject(name, "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	-- (a count is only believed as it grows, Net/Counts.lua: here it is, all of it)
	r.W.drivers[r.W.Key(name)].rank = says.count
	r.W.Fire("DRIVERS")
end

local function world()
	local w = T.newWorld({ seed = 5 })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r
end

-- every order there is: what -> "one driver,two driver"
local function orders(W)
	local out = {}
	local function put(what, list, key)
		local names = {}
		for i, d in ipairs(list) do names[i] = key and d[key] or d.key end
		out[what] = table.concat(names, ",")
	end
	local Bar = W.Mod("UI.Rider.ListBar")
	for _, o in ipairs({ "price", "ready", "best" }) do
		put("engine " .. o, W.DriverList.Sorted(o))
		Bar.SetOrder(o)
		put("the list the player sees, " .. o, Bar.Data().items, "id")
		put("the pages, " .. o, W.UI.Drivers())
	end
	put("everybody", W.DriversSorted())
	put("a place's open drivers", W.DriverList.OpenFor(SPOT))
	put("what a booking asks", W.Booking.Plan(SPOT, 1000000).drivers)
	local group = W.DriverList.PlaceGroups(W.UI.Drivers())[1]
	out["who speaks for the place"] = group.fastest.key
	return out
end

test("v3 engine: the summons, crew and usual time a driver names move nobody up or down, in any order", function()
	for _, state in ipairs({ "open", "busy" }) do
		local w, r = world()
		local W, was = r.W, nil
		for _, pair in ipairs({ { LITTLE, LITTLE }, { MUCH, LITTLE }, { LITTLE, MUCH }, { MUCH, MUCH } }) do
			say(w, r, ONE, 15000, pair[1], state)
			say(w, r, TWO, 15000, pair[2], state)
			local one = W.UI.Driver(W.Key(ONE))
			eq(tostring(one.rank) .. " " .. one.team .. " " .. W.drivers[W.Key(ONE)].avgSummon, tostring(pair[1].count) .. " " .. pair[1].team .. " " .. pair[1].avg,
				"control: the row has all three")
			local now = orders(W)
			was = was or now
			for what, order in pairs(was) do
				if state == "open" then ok(order ~= "", "control: " .. what .. " names somebody") end
				eq(now[what], order, state .. ", " .. what)
			end
			eq(W.Prominence(W.drivers[W.Key(ONE)]), W.Prominence(W.drivers[W.Key(TWO)]), state .. ": they glow alike")
		end
		T.clean(w)
	end
end)

-- (2.9.8) Where one place is offered, fares close to the cheapest take turns (tests/v2961/close_fares_test.lua): there one copper less is
-- not first for every rider, and what the dearer one says of themselves leaves the turn as it was. 1g 50s: close up to 2g 25s.
local TURNS = { ["a place's open drivers"] = true, ["what a booking asks"] = true }
test("v3 engine: who asks one copper less stands first in every order, whatever the other one says of themselves", function()
	for _, cheap in ipairs({ ONE, TWO }) do
		for _, more in ipairs({ 15001, 22501 }) do
			local w, r = world()
			local W, dear = r.W, cheap == ONE and TWO or ONE
			say(w, r, cheap, 15000, LITTLE)
			say(w, r, dear, more, LITTLE)
			local quiet = orders(W)
			say(w, r, dear, more, MUCH)
			for what, order in pairs(orders(W)) do
				if TURNS[what] and more == 15001 then eq(order, quiet[what], what .. ": the same turn as before they said it")
				else eq(order:match("^[^,]+"), W.Key(cheap), what .. ", at " .. more) end
			end
			T.clean(w)
		end
	end
end)
