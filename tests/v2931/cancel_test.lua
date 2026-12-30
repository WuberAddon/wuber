-- A ride that is cancelled, as whole rides with a rider and a driver on this code (2.9.31): no summon after it, the rider out of the group by
-- themselves, and no fare for a summon that was declined. A summon that is taken all the same keeps its fare. (3.0.0: carried over.)
-- (Net/Rides.lua: CancelRide, goesOn, leaveLook; Drive/Net.lua: onCancel; Drive/Queue.lua: calledOff, cameWithBox; Drive/Cast.lua: c.saidNo.)
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KEY = P.key(P.RIDER)

-- a world whose windows say the version this tree is released as (an older Wuber: its own)
local function world(o)
	local w = H.NewWorld(o or {})
	local add = w.addClient
	function w:addClient(name, opts)
		opts = opts or {}
		if not opts.addonDirs and not opts.version then opts.version = "3.0.0" end
		return add(self, name, opts)
	end
	return w
end

local function whispers(w) return #w:whispersTo(P.RIDER) end
local function box(r) return r.player.pendingSummon end
local function grouped(r) return r.player.group ~= nil end
local function cast(w, by, d)
	if by == d then return P.cast(w, d, P.RIDER) end
	by:setTarget(w:player(P.RIDER)) -- (the second Warlock, by hand)
	w:cast(by, w.ritualName)
	w:advance(1.5)
	eq(P.rowState(d, P.RIDER), "summoning", "control: the captain's window knows")
end
local function decline(r) r.env.C_SummonInfo.CancelSummon() end
local function cancel(r)
	ok(r.W.CancelRide(), "cancelled")
	r.W.ClearRide()
end
-- o.auto = false: the invite waits for a click. o.crew: two Warlocks and two clickers, all with Wuber
local function scene(o)
	o = o or {}
	local w = world(o.world)
	local d, d2
	if o.crew then
		local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 })
		d, d2 = cs[1], cs[2]
	else d = P.driver(w) end
	local r = P.rider(w)
	P.noEats(d, r)
	if not o.crew then P.open(w, d) end
	P.look(r)
	P.knows(w, r, P.DRIVER)
	if o.auto == false then r.W.db.autoAccept = false end
	return w, d, r, d2
end
local function joined(o)
	local w, d, r, d2 = scene(o)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "joined", "control: ready to be summoned")
	return w, d, r, d2
end
local function boxUp(o)
	local w, d, r, d2 = joined(o)
	local by = o and o.by == 2 and d2 or d
	cast(w, by, d)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 10, "the summon box", function() return box(r) end)
	w:advance(3)
	return w, d, r, d2
end
local function plan(d) return d.W.Drive.Plan().title end
-- nobody of these drivers wants anything of the rider any more
local function nothingOwed(w, what, ...)
	for _, d in ipairs({ ... }) do
		local DR = d.W.Drive
		local c = P.row(d, P.RIDER)
		ok(not c or c.walked, what .. ": no fare on the list (" .. tostring(c and c.state) .. ")")
		eq(DR.BlockEntry(KEY), nil, what .. ": not blocked")
		eq(DR.leftUnpaid[KEY], nil, what .. ": not listed as left without paying")
		eq(DR.owing[KEY], nil, what .. ": nor about to be")
		for _, e in ipairs(DR.Pending()) do ok(e.c.key ~= KEY, what .. ": no whisper waits for them (" .. tostring(e.kind) .. ")") end
	end
	ok(not w:player(P.RIDER).trade, what .. ": no trade window")
end
-- the driver presses the big button for a while: no cast
local function noCast(w, seconds, ...)
	local n = w.casts
	for _ = 1, seconds / 5 do
		for _, d in ipairs({ ... }) do
			ok(d.W.Drive.NextSummon() == nil, d.player.name .. "'s button has nobody to summon (" .. tostring(plan(d)) .. ")")
		end
		w:advance(5)
	end
	eq(w.casts, n, "no cast")
end

---------------------------------------------------------------------------
-- The rider's side: out of the group
---------------------------------------------------------------------------

test("cancel 2931: in the group before the cast: no summon, and the rider leaves by themselves", function()
	local w, d, r = joined()
	cancel(r)
	w:advance(1.5)
	eq(P.row(d, P.RIDER), nil, "off the driver's list")
	eq(d.W.Drive.NextSummon(), nil)
	w:advance(3)
	eq(grouped(r), false, "out of the group")
	w:advance(5)
	eq(d.W.Drive.leftEarly[KEY], nil, "no row to block them")
	nothingOwed(w, "after it", d)
	T.clean(w)
end)

test("cancel 2931: with the setting off, or with a friend from before in the group, the rider stays", function()
	local w, _, r = joined()
	r.W.db.autoLeave = false
	cancel(r)
	w:advance(20)
	eq(grouped(r), true, "the setting is off")
	w, _, r = joined()
	r.W.ride.origGroup = { [P.key(P.CLICK1)] = true }
	cancel(r)
	w:advance(20)
	eq(grouped(r), true, "a friend from before")
	T.clean(w)
end)

test("cancel 2931: as the group invite is accepted: the driver never lists them, and they leave", function()
	local w, d, r = scene({ auto = false })
	P.request(w, r, P.DRIVER)
	P.wait(w, 20, "the invite", function() return r.env.StaticPopup_FindVisible("PARTY_INVITE") end)
	r.env.AcceptGroup()
	cancel(r)
	w:advance(1)
	eq(P.row(d, P.RIDER), nil)
	w:advance(6)
	eq(grouped(r), false)
	nothingOwed(w, "after it", d)
	T.clean(w)
end)

test("cancel 2931: the invite box of a cancelled ride accepted later is no ride", function()
	for _, crew in ipairs({ false, true }) do
		local w, d, r, d2 = scene({ auto = false, crew = crew })
		P.request(w, r, P.DRIVER)
		P.wait(w, 20, "the invite", function() return r.env.StaticPopup_FindVisible("PARTY_INVITE") end)
		cancel(r)
		w:advance(8)
		r.env.AcceptGroup()
		w:advance(3)
		eq(grouped(r), true, "control: in the group, by their own click")
		noCast(w, 20, d, d2)
		nothingOwed(w, "in the group", d, d2)
		-- and they are a rider again as soon as they ask again
		r.W.db.autoAccept = true
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		w:advance(3)
		eq(P.rowState(d, P.RIDER), "joined", "asked again")
		T.clean(w)
	end
end)

test("cancel 2931: invited by hand after the cancel is a rider, as before", function()
	local w, d, r = scene({ auto = false })
	P.request(w, r, P.DRIVER)
	P.wait(w, 20, "the invite", function() return r.env.StaticPopup_FindVisible("PARTY_INVITE") end)
	cancel(r)
	w:advance(2)
	r.env.DeclineGroup()
	w:advance(2)
	d.env.C_PartyInfo.InviteUnit(P.RIDER)
	w:advance(2)
	r.env.AcceptGroup()
	w:advance(2)
	eq(P.rowState(d, P.RIDER), "joined")
	w:advance(20)
	eq(grouped(r), true, "and Wuber does not take them out again")
	T.clean(w)
end)

-- the first try goes nowhere: what the game does then
local FIRST = {
	["a loading screen (the game knows no names)"] = function(w, r)
		local real = r.env.UnitName
		r.env.UnitName = function(u) if u ~= "player" then return "Unknown" end return real(u) end
		w:advance(12)
		r.env.UnitName = real
	end,
	["a loading screen (the game says no group)"] = function(w, r)
		local real = r.env.IsInGroup
		r.env.IsInGroup = function() return false end
		w:advance(12)
		r.env.IsInGroup = real
	end,
	["a call the game lets go by"] = function(w, r)
		local real = r.env.C_PartyInfo.LeaveParty
		r.env.C_PartyInfo.LeaveParty = function() end
		w:advance(5)
		r.env.C_PartyInfo.LeaveParty = real
	end,
	["a fight"] = function(w, r)
		w:enterCombat(r)
		w:advance(40)
		eq(grouped(r), true, "not in a fight")
	end,
}
for name, fn in pairs(FIRST) do
	test("cancel 2931: the rider leaves the group also after " .. name, function()
		local w, _, r = joined()
		cancel(r)
		fn(w, r)
		eq(grouped(r), true, "control: the first try did nothing")
		w:leaveCombat(r)
		w:advance(7)
		eq(grouped(r), false, "out of the group")
		T.clean(w)
	end)
	test("cancel 2931: so does one who has paid, after " .. name, function()
		local w, d, r = boxUp()
		r.env.C_SummonInfo.ConfirmSummon()
		P.reach(w, r, "arrived", 15)
		local leave = r.env.C_PartyInfo.LeaveParty
		r.env.C_PartyInfo.LeaveParty = function() end
		P.pay(w, d, r, 10000)
		r.env.C_PartyInfo.LeaveParty = leave
		eq(P.state(r), "done", "control: paid")
		eq(d.W.Drive.session.copper, 10000)
		eq(grouped(r), true, "control: the first try did nothing")
		fn(w, r)
		w:leaveCombat(r)
		w:advance(7)
		eq(grouped(r), false, "out of the group")
		T.clean(w)
	end)
end

test("cancel 2931: a group the player joins afterwards is theirs, and a new ride stops it too", function()
	local w, d, r = joined()
	cancel(r)
	w:advance(1)
	w:leave(P.RIDER)
	w:advance(3)
	d.env.C_PartyInfo.InviteUnit(P.RIDER)
	w:advance(1)
	r.env.AcceptGroup()
	w:advance(30)
	eq(grouped(r), true, "back by their own click")
	w, d, r = joined()
	cancel(r)
	w:advance(1)
	P.request(w, r, P.DRIVER)
	w:advance(20)
	eq(grouped(r), true, "asked again: they stay")
	eq(P.rowState(d, P.RIDER), "joined", "and are to be summoned")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The cancel that never arrives
---------------------------------------------------------------------------

test("cancel 2931: the lost cancel is said again as the driver goes on, and there is no fare", function()
	local w, d, r = joined()
	local lost, real = 0, w.sendAddon
	function w:sendAddon(c, prefix, text, ...)
		if c == r and text:match("^C~") and lost < 1 then lost = lost + 1 return 0 end
		return real(self, c, prefix, text, ...)
	end
	r.W.db.autoLeave = false -- (the driver has to hear it from the message)
	cancel(r)
	w:advance(7)
	eq(lost, 1, "control: lost")
	eq(P.rowState(d, P.RIDER), "joined", "control: the driver knows nothing of it")
	P.cast(w, d, P.RIDER)
	w:advance(2)
	eq(P.row(d, P.RIDER).cancelled, "app", "heard now")
	P.portal(w, P.CLICK1, P.CLICK2)
	w:advance(2)
	decline(r)
	w:advance(3)
	eq(P.row(d, P.RIDER), nil, "declined: off the list")
	noCast(w, 10, d)
	w:move(P.RIDER, P.SPOT)
	w:advance(40)
	nothingOwed(w, "come by themselves", d)
	T.clean(w)
end)

test("cancel 2931: in line, a lost cancel is said again with the next word about the place", function()
	local w, d, r = scene()
	d.W.Drive.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "queued", "control: in line")
	local lost, real = 0, w.sendAddon
	function w:sendAddon(c, prefix, text, ...)
		if c == r and text:match("^C~") and lost < 1 then lost = lost + 1 return 0 end
		return real(self, c, prefix, text, ...)
	end
	cancel(r)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "queued", "control: lost")
	w:advance(70)
	eq(P.row(d, P.RIDER), nil, "off the list")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The summon is on its way already
---------------------------------------------------------------------------

for _, crew in ipairs({ false, true }) do
	local who = crew and " (a crew, the second Warlock casts)" or ""
	local o = { crew = crew, by = crew and 2 or nil }

	-- the player's report, step by step
	test("cancel 2931: declined, then to the same town by hearthstone: no second summon, no fare, no block" .. who, function()
		local w, d, r, d2 = boxUp(o)
		r.W.db.autoLeave = false -- (as an older rider's Wuber: the driver's side alone)
		cancel(r)
		w:advance(2)
		decline(r)
		w:advance(3)
		noCast(w, 150, d, d2)
		local said = whispers(w)
		w:move(P.RIDER, P.SPOT)
		w:advance(45)
		nothingOwed(w, "in the town", d, d2)
		w:leave(P.RIDER)
		w:advance(30)
		nothingOwed(w, "after leaving", d, d2)
		eq(whispers(w), said, "nothing is whispered to them")
		T.clean(w)
	end)

	test("cancel 2931: declined, and the rider is out of the group at once" .. who, function()
		for _, after in ipairs({ 1, 8 }) do
			local w, d, r, d2 = boxUp(o)
			cancel(r)
			w:advance(after)
			eq(grouped(r), true, "not while the box is up")
			decline(r)
			w:advance(8)
			eq(grouped(r), false, "out of the group")
			w:advance(20)
			nothingOwed(w, "after it", d, d2)
			T.clean(w)
		end
	end)

	test("cancel 2931: cancelled while the portal is up, the summon comes and is declined" .. who, function()
		local w, d, r, d2 = joined(o)
		cast(w, crew and d2 or d, d)
		cancel(r)
		w:advance(5)
		eq(grouped(r), true, "control: it has begun")
		P.portal(w, P.CLICK1, P.CLICK2)
		w:advance(2)
		ok(box(r), "control: the box")
		decline(r)
		w:advance(8)
		eq(grouped(r), false)
		w:move(P.RIDER, P.SPOT)
		w:advance(30)
		nothingOwed(w, "after it", d, d2)
		T.clean(w)
	end)

	test("cancel 2931: the driver breaks the summon off: no second one, and the rider leaves" .. who, function()
		local w, d, r, d2 = joined(o)
		local by = crew and d2 or d
		cast(w, by, d)
		cancel(r)
		w:advance(3)
		w:cancelRitual(by.player.name)
		w:advance(8)
		eq(grouped(r), false, "out of the group")
		noCast(w, 10, d, d2)
		nothingOwed(w, "after it", d, d2)
		T.clean(w)
	end)

	test("cancel 2931: the box is left to run out: no second summon" .. who, function()
		local w, d, r, d2 = boxUp(o)
		r.W.db.autoLeave = false
		cancel(r)
		noCast(w, 150, d, d2)
		w:move(P.RIDER, P.SPOT)
		w:advance(40)
		nothingOwed(w, "in the town", d, d2)
		T.clean(w)
	end)

	test("cancel 2931: to the town by hearthstone with the box still open: no fare" .. who, function()
		local w, d, r, d2 = boxUp(o)
		cancel(r)
		w:advance(10)
		w:move(P.RIDER, P.SPOT)
		w:advance(150)
		eq(grouped(r), false, "out of the group once the box is gone")
		w:advance(20)
		nothingOwed(w, "after it", d)
		T.clean(w)
	end)

	test("cancel 2931: a summon taken after the cancel keeps its fare, and the rider stays to pay" .. who, function()
		for _, there in ipairs({ false, true }) do
			local w, d, r, d2 = boxUp(o)
			cancel(r)
			w:advance(4)
			if there then w:move(P.RIDER, P.SPOT) w:advance(4) end
			r.env.C_SummonInfo.ConfirmSummon()
			w:advance(6)
			local by = crew and d2 or d
			for _, c in ipairs({ d, d2 }) do
				eq(P.rowState(c, P.RIDER), "arrived", c.player.name .. ": landed")
				eq(P.row(c, P.RIDER).walked, nil, "by the summon")
				eq(c.W.Drive.Due(P.row(c, P.RIDER)), 10000, "and owes the fare")
			end
			w:advance(15)
			eq(grouped(r), true, "still in the group")
			P.pay(w, by, r, 10000)
			eq(by.W.Drive.session.copper, 10000, "paid")
			T.clean(w)
		end
	end)
end

test("cancel 2931: taken after the cancel and gone without paying is what it was", function()
	local w, d, r = boxUp()
	cancel(r)
	w:advance(2)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(6)
	eq(P.rowState(d, P.RIDER), "arrived")
	w:leave(P.RIDER)
	w:advance(15)
	local DR = d.W.Drive
	ok(DR.BlockEntry(KEY) or DR.leftUnpaid[KEY], "left without paying")
end)

test("cancel 2931: a game that does not say who declined: the row and the fare stay as before", function()
	local w, d, r = boxUp({ world = { incomingSummon = false } })
	r.W.db.autoLeave = false
	cancel(r)
	w:advance(2)
	decline(r)
	w:advance(5)
	eq(P.rowState(d, P.RIDER), "waiting")
	w:move(P.RIDER, P.SPOT)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "arrived")
	eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000)
	T.clean(w)
end)

test("cancel 2931: asked again after a declined summon: a whole new ride", function()
	local w, d, r = boxUp()
	cancel(r)
	w:advance(1)
	decline(r)
	w:advance(1.5)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "joined")
	P.finish(w, d, r, 10000)
	eq(d.W.Drive.session.copper, 10000)
	T.clean(w)
end)

test("cancel 2931: asked again: the crew's other windows learn the new ride id and may summon them", function()
	-- before the cast, 1 s after the cancel (they are still in the group); and with the summon box up
	for _, up in ipairs({ false, true }) do
		local w, d, r, d2 = (up and boxUp or joined)({ crew = true })
		local function id(c) local x = P.row(c, P.RIDER) return x and (x.wuberRide or x.rideId) end
		local first = id(d)
		ok(first, "control: a ride id")
		eq(id(d2), first, "control: the other window has it")
		cancel(r)
		w:advance(1)
		if up then
			eq(P.row(d2, P.RIDER).cancelled, "app", "control: the other window knows of the cancel")
			decline(r)
		end
		P.request(w, r, P.DRIVER)
		w:advance(8)
		ok(id(d) and id(d) ~= first, "a new ride")
		eq(id(d2), id(d), "and the other window has its id")
		eq(id(d), r.W.ride.id, "the rider's own")
		for _, c in ipairs({ d, d2 }) do
			eq(P.row(c, P.RIDER).cancelled, nil, c.player.name .. ": not called off")
			eq(P.rowState(c, P.RIDER), "joined", c.player.name .. ": to be summoned")
		end
		eq(grouped(r), true, "still in the group")
		T.clean(w)
	end
end)

-- a released Wuber's folder, once each: { Wuber = dir }, or nil without the tag
local release, dirs = dofile(T.dir .. "/lib/release_dir.lua")(T), {}
local function old(ver)
	if dirs[ver] == nil then
		local dir, no = release("v" .. ver)
		if not dir then print("SKIP cancel 2931 with " .. ver .. ": " .. tostring(no)) end
		dirs[ver] = dir and { Wuber = dir } or false
	end
	return dirs[ver] or nil
end
-- a rider with that Wuber, in the driver's group, with the summon box up
local function oldBox(ver)
	local w = world()
	local d = P.driver(w)
	local r = w:addClient(P.RIDER, { money = 500000, addonDirs = old(ver), allowMissing = true })
	P.noEats(d, r)
	P.open(w, d)
	P.look(r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	eq(r.W.VERSION, ver, "control: the rider's Wuber")
	cast(w, d, d)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 10, "the summon box", function() return box(r) end)
	w:advance(3)
	return w, d, r
end

---------------------------------------------------------------------------
-- Declined without a cancel: a rider before 3.0.0 says nothing of it (from 3.0.0 on a no ends the ride: cancelfare/refused_test)
---------------------------------------------------------------------------

for _, ver in ipairs({ "2.9.30", "2.9.31" }) do if old(ver) then
	test("cancel 2931: a " .. ver .. " rider declines without a cancel, then is there by themselves: no fare; summoned again and taken: the fare", function()
		local w, d, r = oldBox(ver)
		decline(r)
		w:advance(3)
		local c = P.row(d, P.RIDER)
		eq(c.saidNo, true)
		w:move(P.RIDER, P.SPOT)
		w:advance(3)
		eq(P.rowState(d, P.RIDER), "arrived")
		eq(c.walked, true, "not by the summon")
		w:advance(40)
		nothingOwed(w, "in the town", d)
		w:leave(P.RIDER)
		w:advance(20)
		nothingOwed(w, "after leaving", d)

		w, d, r = oldBox(ver)
		decline(r)
		P.wait(w, 150, "summoned again", function() return P.rowState(d, P.RIDER) == "joined" end)
		P.cast(w, d, P.RIDER)
		P.portal(w, P.CLICK1, P.CLICK2)
		P.takeSummon(w, r)
		eq(P.rowState(d, P.RIDER), "arrived")
		eq(P.row(d, P.RIDER).walked, nil, "by the summon")
		eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000, "and owes the fare")
		T.clean(w)
	end)

	test("cancel 2931: a " .. ver .. " rider cancels with the box up: declined is no fare, taken is one", function()
		for _, yes in ipairs({ false, true }) do
			local w, d, r = oldBox(ver)
			cancel(r)
			w:advance(3)
			if yes then
				r.env.C_SummonInfo.ConfirmSummon()
				w:advance(6)
				eq(P.rowState(d, P.RIDER), "arrived")
				P.pay(w, d, r, 10000)
				eq(d.W.Drive.session.copper, 10000, "paid")
			else
				decline(r)
				w:advance(5)
				noCast(w, 10, d)
				w:move(P.RIDER, P.SPOT)
				w:advance(40)
				nothingOwed(w, "in the town", d)
				if r.player.group then w:leave(P.RIDER) end
				w:advance(20)
				nothingOwed(w, "after leaving", d)
			end
			T.clean(w)
		end
	end)
end end

---------------------------------------------------------------------------
-- With a released Wuber in the driver's or the crew's window: it knows no "declined", and lists who goes soon after the box
---------------------------------------------------------------------------

-- olds: { [name] = "2.9.30" } runs that one; crew: Bob is a second Warlock of the crew
local function mixed(olds, crew)
	local w = world()
	local locks, helpers = crew and { P.DRIVER, P.SECOND } or { P.DRIVER }, { P.CLICK1, P.CLICK2 }
	local cs, names = {}, {}
	for i, list in ipairs({ locks, helpers }) do
		for _, n in ipairs(list) do
			names[#names + 1] = n
			cs[n] = w:addClient(n, { spot = P.SPOT, class = i == 1 and "WARLOCK" or "MAGE", shards = i == 1 and 20 or 0,
				saved = P.crewSaved(n, locks, helpers), addonDirs = olds[n] and old(olds[n]) or nil, allowMissing = olds[n] and true or nil })
		end
	end
	w:group(names)
	T.settle(w)
	ok(cs[P.DRIVER].W.Drive.SetOpen(true) ~= false, "open")
	w:advance(5)
	local r = P.rider(w)
	P.noEats(cs[P.DRIVER], r)
	P.look(r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	for n, c in pairs(cs) do eq(c.W.VERSION, olds[n] or "3.0.0", "control: " .. n .. " runs " .. c.W.VERSION) end
	return w, cs[P.DRIVER], r, cs[P.SECOND]
end
local function mixedBox(olds, crew, by)
	local w, d, r, d2 = mixed(olds, crew)
	cast(w, by == 2 and d2 or d, d)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 10, "the summon box", function() return box(r) end)
	w:advance(3)
	return w, d, r, d2
end
local function listed(d)
	local DR = d.W.Drive
	return DR.leftUnpaid[KEY] ~= nil or DR.BlockEntry(KEY) ~= nil or DR.owing[KEY] ~= nil
end

if old("2.9.30") then
	local WHO = {
		{ "an older driver", { [P.DRIVER] = "2.9.30" } },
		{ "an older captain, the other Warlock casts", { [P.DRIVER] = "2.9.30" }, 2 },
		{ "an older second Warlock, who casts", { [P.SECOND] = "2.9.30" }, 2 },
		{ "an older second Warlock, the captain casts", { [P.SECOND] = "2.9.30" }, 1 },
	}
	for _, x in ipairs(WHO) do
		test("cancel 2931: declined with " .. x[1] .. ": the rider stays, and nobody lists them", function()
			local w, d, r, d2 = mixedBox(x[2], x[3] ~= nil, x[3])
			cancel(r)
			w:advance(2)
			decline(r)
			for _ = 1, 20 do
				w:advance(2)
				for _, c in ipairs({ d, d2 }) do eq(listed(c), false, c.player.name .. ": not listed") end
			end
			eq(grouped(r), true, "still in the group, as before")
			T.clean(w)
		end)
	end

	test("cancel 2931: taken with an older driver after the cancel: the fare, and the rider stays to pay", function()
		local w, d, r = mixedBox({ [P.DRIVER] = "2.9.30" })
		cancel(r)
		w:advance(4)
		r.env.C_SummonInfo.ConfirmSummon()
		w:advance(8)
		eq(P.rowState(d, P.RIDER), "arrived")
		eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000, "owes the fare")
		w:advance(20)
		eq(grouped(r), true, "stays")
		P.pay(w, d, r, 10000)
		eq(d.W.Drive.session.copper, 10000, "paid")
		T.clean(w)
	end)

	test("cancel 2931: before the cast the rider leaves an older driver's group too", function()
		local w, d, r = mixed({ [P.DRIVER] = "2.9.30" })
		cancel(r)
		w:advance(8)
		eq(grouped(r), false, "out of the group")
		eq(listed(d), false, "not listed")
		T.clean(w)
	end)
end

test("cancel 2931: the driver's /reload with the box up: the no still counts, and so does a yes", function()
	for _, yes in ipairs({ false, true }) do
		local w, d, r = boxUp()
		d = w:reload(d)
		w:advance(5)
		cancel(r)
		w:advance(2)
		if yes then r.env.C_SummonInfo.ConfirmSummon() else decline(r) end
		w:advance(8)
		if yes then
			eq(P.rowState(d, P.RIDER), "arrived")
			eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000, "owes the fare")
			w:leave(P.RIDER)
			w:advance(15)
			ok(listed(d), "gone without paying")
		else
			eq(grouped(r), false, "out of the group")
			w:advance(20)
			nothingOwed(w, "after the no", d)
		end
	end
end)

---------------------------------------------------------------------------
-- The time for leaving, and a ride that ran out of time
---------------------------------------------------------------------------

test("cancel 2931: paid in a fight of over a minute: out of the group once it is over", function()
	local w, d, r = boxUp()
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived", 15)
	w:enterCombat(r)
	P.pay(w, d, r, 10000)
	w:advance(100)
	eq(grouped(r), true, "control: not in a fight")
	w:leaveCombat(r)
	w:advance(5)
	eq(grouped(r), false, "out of the group")
	T.clean(w)
end)

test("cancel 2931: an invite taken just after the ride ran out of time is a ride, as before", function()
	local w, d, r = scene({ auto = false })
	P.request(w, r, P.DRIVER)
	P.wait(w, 20, "the invite", function() return r.env.StaticPopup_FindVisible("PARTY_INVITE") end)
	-- (the rider's own clock for the ride runs out while the box is still up)
	r.W.RIDE_LIMITS.invited[1] = 10
	P.wait(w, 40, "out of time", function() return P.state(r) == "failed" end)
	w:advance(1)
	ok(r.env.StaticPopup_FindVisible("PARTY_INVITE"), "control: the box is still up")
	r.env.AcceptGroup()
	w:advance(5)
	eq(P.rowState(d, P.RIDER), "joined", "a rider in the group")
	eq(d.W.Drive.ignored[KEY], nil)
	ok(d.W.Drive.NextSummon(), "to be summoned")
	T.clean(w)
end)
