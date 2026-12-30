-- 3.0.0: a row passed on by another driver shows what its own driver said earlier this session (Net.RingRider keepFacts): the
-- count, the crew, the picture, the name of the service. To look at only: no order and no "open" comes from it, no VIG mark, never
-- from another player's word or the community's channel, and never for a name that two servers have.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local WHO, OTHER, TELLER = "Known Driver", "Plain Driver", "Teller Test"

local function world()
	local w = T.newWorld({ seed = 5 })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, r
end
-- the driver's own message. f: fields by number; o.chat: how it came
local function say(w, r, name, f, chat)
	local all = {}
	for i = 1, 34 do all[i] = "" end
	all[1], all[2], all[3], all[4], all[5], all[7] = "Ratchet", "1413", "500", "500", "15000", "open"
	all[8], all[9], all[11], all[13], all[14], all[16] = "2", "4", r.W.VERSION, "0", "1", "1"
	for k, v in pairs(f or {}) do all[k] = v end
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. table.concat(all, "~"), chat or "WHISPER", r)
end
-- the row is gone, and another driver's table brings the name back
local function pass(r, name, price)
	local RR, key = r.W.Mod("Net.RingRider"), r.W.Key(name)
	local t = r.W.Now()
	r.W.drivers[key] = RR.inner.buildRow({ key = key, name = name, state = "o", price = price or 15000, age = 5 }, "Ratchet", "teller", t)
	RR.L.told[key] = { vouchers = { teller = t }, firsts = {}, tellers = { teller = true }, since = t }
	return r.W.drivers[key]
end
local function view(r, name) return r.W.UI.Driver(r.W.Key(name)) end
local function bare(v, say_)
	eq(v.rank, nil, say_ .. ": no count") eq(v.team, nil, say_ .. ": no crew") eq(v.badge, nil, say_ .. ": no picture")
end

test("told row 300: it shows the count, the crew, the picture and the service that its own driver said earlier", function()
	local w, r = world()
	local badge = r.W.BADGES[1].id
	say(w, r, WHO, { [6] = "Night Cabs", [12] = badge, [22] = "37" })
	eq(view(r, WHO).rank, 37, "heard first-hand")
	local d = pass(r, WHO)
	local v = view(r, WHO)
	eq(v.rank, 37) eq(v.team, 2) eq(v.badge, badge) eq(v.service, "Night Cabs")
	eq(r.W.Mod("UI.Rider.Cards").helpersText(v), "Bring 1 clicker")
	eq(d.rank, nil, "the row that every list and rule reads stays as it was passed on") eq(d.team, nil) eq(d.told, true)
	bare({ rank = pass(r, OTHER).rank, team = view(r, OTHER).team, badge = view(r, OTHER).badge }, "never heard")
	T.clean(w)
end)

test("told row 300: the driver's newest word is the one that counts, also when it says less", function()
	local w, r = world()
	say(w, r, WHO, { [22] = "37", [12] = r.W.BADGES[1].id })
	w:advance(5)
	say(w, r, WHO, { [8] = "3" })
	pass(r, WHO)
	bare(view(r, WHO), "said nothing of it since")
	say(w, r, WHO, { [8] = "1", [22] = "38" })
	eq(view(r, WHO).rank, 38, "their own message again") eq(view(r, WHO).team, 1)
	eq(r.W.drivers[r.W.Key(WHO)].told, nil)
	T.clean(w)
end)

test("told row 300: nothing remembered says ready, free or summoned by somebody", function()
	local w, r = world()
	for _, f in ipairs({ { [8] = "3" }, { [8] = "2", [24] = "1" }, { [8] = "2", [17] = "Bea Test" } }) do
		say(w, r, WHO, f)
		pass(r, WHO).state = "busy"
		local v = view(r, WHO)
		eq(v.team, nil, "no crew: nobody needed, on call, or somebody else casts")
		eq(v.state, "busy") eq(v.seats, nil) eq(v.queue, nil) eq(v.summoner, nil)
		eq(v.raw.avgSummon, nil)
	end
	T.clean(w)
end)

test("told row 300: the size of the crew goes after a quarter of an hour, the rest after two hours", function()
	local w, r = world()
	say(w, r, WHO, { [22] = "37" })
	w.time = w.time + 890
	pass(r, WHO)
	eq(view(r, WHO).team, 2)
	w.time = w.time + 20
	eq(view(r, WHO).team, nil) eq(view(r, WHO).rank, 37)
	w.time = w.time + 6300
	eq(view(r, WHO).rank, nil)
	T.clean(w)
end)

test("told row 300: two servers have a driver of that name: neither's words are shown", function()
	local w, r = world()
	say(w, r, WHO, { [22] = "37", [32] = "A7401" })
	pass(r, WHO)
	eq(view(r, WHO).rank, 37)
	say(w, r, WHO, { [22] = "900", [32] = "A7402" })
	pass(r, WHO)
	bare(view(r, WHO), "whose row it is nobody knows")
	T.clean(w)
end)

test("told row 300: words heard over the community's channel, where worlds mix, are not kept", function()
	local w, r = world()
	local B = r.W.Mod("Net.Beacons")
	local keep, kept = r.W.Mod("Net.RingRider").keepFacts, 0
	r.W.Mod("Net.RingRider").keepFacts = function(...) kept = kept + 1 return keep(...) end
	local f = { "Ratchet", "1413", "500", "500", "15000", "", "open", "2", "4" }
	for i = 10, 34 do f[i] = "" end
	f[11], f[22] = r.W.VERSION, "37"
	B.heardBeacon(WHO, WHO, r.W.Key(WHO), f, 1, "CHANNEL", true)
	ok(r.W.drivers[r.W.Key(WHO)], "listed") eq(kept, 0)
	B.heardBeacon(WHO, WHO, r.W.Key(WHO), f, 1, "CHANNEL")
	eq(kept, 1, "a Wuber channel's are")
	T.clean(w)
end)

test("told row 300: it moves nobody up: the order is the same with a remembered count of thousands as with none", function()
	local function order(count)
		local w, r = world()
		for i, name in ipairs({ "Aaa Driver", "Bbb Driver", "Ccc Driver" }) do say(w, r, name, { [22] = i == 3 and count or nil }) pass(r, name, 15000) end
		say(w, r, OTHER, { [5] = "90000" })
		local out = {}
		for _, kind in ipairs({ "list", "best", "price" }) do for _, v in ipairs(r.W.UI.Drivers(nil, kind)) do out[#out + 1] = v.key end end
		T.clean(w)
		return table.concat(out, " "), out[1]
	end
	local with, first = order("99999")
	eq(with, (order(nil)))
	eq(first, "plain driver", "and their own word stands first")
end)

test("told row 300: no VIG mark comes from what was kept, and a title that is now another driver's name is not shown", function()
	local w, r = world()
	local vig = r.W.IsVig
	r.W.IsVig = function(key) return key == r.W.Key(WHO) end
	say(w, r, WHO, { [6] = "Real Name", [25] = "1", [34] = "1" })
	r.W.IsVig = vig
	pass(r, WHO)
	ok(not view(r, WHO).vig, "the proof does not hold now")
	eq(view(r, WHO).service, "Real Name")
	say(w, r, "Real Name")
	ok(view(r, WHO).service ~= "Real Name", view(r, WHO).service)
	T.clean(w)
end)

test("told row 300: at most 150 names are kept, the one not heard for longest goes first", function()
	local w, r = world()
	local RR = r.W.Mod("Net.RingRider")
	local function keep(i) RR.keepFacts({ key = "drv" .. i, rank = i, team = 2 }, "A7401") end
	for i = 1, 150 do keep(i) w.time = w.time + 1 end
	keep(1) w.time = w.time + 1
	keep(151)
	local function has(i) return (RR.facts({ key = "drv" .. i, told = true })) end
	eq(has(1), 1, "heard again") eq(has(2), nil, "the oldest") eq(has(3), 3) eq(has(151), 151)
	T.clean(w)
end)

test("told row 300: /wuber netreport counts more than eight drivers", function()
	local w, r = world()
	r.W.net.drivers = { whisper = {}, table = {}, channel = {} }
	for i = 1, 30 do r.W.NetHeard("channel", "drv" .. i) end
	eq(r.W.NetHeardCounts().channel, 30)
	eq(r.W.Mod("Net.Base").NETK.HEARD_MAX, 8, "the sellers heard in chat: as before")
	T.clean(w)
end)
