-- (3.0.0) A cancelled ride beside version 3's own rules: what may never be broken off, whose group is left alone, and each Wuber that can
-- be on the other side. The rides themselves: cancel_test.lua. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local L = dofile(T.dir .. "/v3_pay/lib.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local KEY = P.key(P.RIDER)
local FRIEND = "Fay Friend"

local function box(r) return r.player.pendingSummon end
local function grouped(r) return r.player.group ~= nil end
local function decline(r) r.env.C_SummonInfo.CancelSummon() end
local function cancel(r)
	ok(r.W.CancelRide(), "cancelled")
	r.W.ClearRide()
end
-- how many messages of that kind (and with that word in field 4) this player whispered since n0
local function sent(w, from, kind, word)
	local n = 0
	for _, e in ipairs(w.addonLog or {}) do
		local f = T.fields(e)
		if e.from == from and e.target and f[1] == kind and (not word or f[4] == word) then n = n + 1 end
	end
	return n
end
-- o.dirs = { [name] = "2.9.31" }: that window runs a released Wuber; o.crew: Bob is a second Warlock; o.auto = false: invites wait for a click
local function scene(o)
	o = o or {}
	local w = H.NewWorld({})
	local function own(name, opts)
		local ver = o.dirs and o.dirs[name]
		opts.addonDirs = ver and { Wuber = assert(release("v" .. ver)) } or nil
		opts.allowMissing = ver and true or nil
		opts.version = not ver and "3.0.0" or nil
		local c = w:addClient(name, opts)
		eq(c.W.VERSION, ver or "3.0.0", "control: " .. name)
		return c
	end
	local locks, helpers = o.crew and { P.DRIVER, P.SECOND } or { P.DRIVER }, { P.CLICK1, P.CLICK2 }
	local cs, names = {}, {}
	for i, list in ipairs({ locks, helpers }) do
		for _, n in ipairs(list) do
			names[#names + 1] = n
			cs[n] = own(n, { spot = P.SPOT, class = i == 1 and "WARLOCK" or "MAGE", shards = i == 1 and 20 or 0, saved = P.crewSaved(n, locks, helpers) })
		end
	end
	w:group(names)
	T.settle(w)
	ok(cs[P.DRIVER].W.Drive.SetOpen(true) ~= false, "open")
	w:advance(5)
	local r = own(P.RIDER, { money = 500000 })
	P.noEats(cs[P.DRIVER], r)
	P.look(r)
	P.knows(w, r, P.DRIVER)
	if o.auto == false then r.W.db.autoAccept = false end
	return w, cs[P.DRIVER], r, cs[P.SECOND]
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
	if by == d then P.cast(w, d, P.RIDER) else
		by:setTarget(w:player(P.RIDER))
		w:cast(by, w.ritualName)
		w:advance(1.5)
	end
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 10, "the summon box", function() return box(r) end)
	w:advance(3)
	return w, d, r, d2
end
local function listed(d)
	local DR = d.W.Drive
	return DR.leftUnpaid[KEY] ~= nil or DR.BlockEntry(KEY) ~= nil or DR.owing[KEY] ~= nil
end
local function has(name) return release("v" .. name) ~= nil end

---------------------------------------------------------------------------
-- What is under way is never broken off
---------------------------------------------------------------------------

test("cancel 300: with the summon box up the rider stays, also when a newer box takes the first one over", function()
	local w, d, r = boxUp()
	cancel(r)
	w:advance(20)
	eq(grouped(r), true, "the box is up")
	-- (the game calls the same function for the box that goes as for a no)
	local SI = r.env.C_SummonInfo
	w:summon(d, P.RIDER)
	local newer = r.player.pendingSummon
	SI.CancelSummon()
	r.player.pendingSummon, r.player.summonAnswer = newer, nil
	w:advance(20)
	eq(grouped(r), true, "the newer box is up")
	SI.ConfirmSummon()
	w:advance(20)
	eq(grouped(r), true, "taken: they stay")
	eq(P.rowState(d, P.RIDER), "arrived", "and landed")
	P.pay(w, d, r, 10000)
	eq(d.W.Drive.session.copper, 10000, "and paid")
	T.clean(w)
end)

test("cancel 300: who has landed cannot cancel, and nobody takes them out of the group before they paid", function()
	local w, d, r = boxUp()
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived", 15)
	eq(r.W.CancelRide(), false)
	w:advance(45)
	eq(grouped(r), true)
	eq(P.rowState(d, P.RIDER), "arrived")
	T.clean(w)
end)

test("cancel 300: paid before the summon: a cancel does not take the rider out of the group", function()
	for _, up in ipairs({ false, true }) do
		local s = L.scene()
		local w, r = s.w, s.rae
		L.ask(s)
		L.pays(s, 10000)
		eq(r.W.ride.paid, 10000, "control: paid")
		w:advance(20)
		eq(grouped(r), true, "the payment alone takes nobody out")
		if up then L.box(s) end
		cancel(r)
		w:advance(1)
		if up then decline(r) end
		w:advance(40)
		eq(grouped(r), true, "they stay" .. (up and ", with the summon declined" or ""))
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- Whose group it is
---------------------------------------------------------------------------

-- in line with the driver (no invite yet), then the rider's own group forms
local function ownGroup(names)
	local w, d, r = scene({ auto = false })
	d.W.Drive.SetOpt("autoInvite", false)
	P.request(w, r, P.DRIVER)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "queued", "control: in line")
	for _, n in ipairs(names) do w:addBot(n, { spot = "Orgrimmar" }) end
	local all = { P.RIDER }
	for _, n in ipairs(names) do all[#all + 1] = n end
	w:group(all)
	w:advance(3)
	return w, d, r
end

test("cancel 300: a group or a raid the player joined while in line is left alone, also when the driver comes into it", function()
	for _, names in ipairs({ { FRIEND }, { FRIEND, "Gus Friend", "Hal Friend", "Ida Friend", "Jon Friend" } }) do
		local w, d, r = ownGroup(names)
		eq(r.player.group.raid, #names > 4, "control")
		cancel(r)
		w:advance(20)
		eq(grouped(r), true, "their own group")
		w:leave(P.DRIVER)
		w:advance(1)
		w:join(w:player(P.RIDER), w:player(P.DRIVER))
		w:advance(40)
		eq(grouped(r), true, "with the driver in it")
		T.clean(w)
	end
end)

test("cancel 300: asked from a group of their own: that one is kept", function()
	local w, _, r = scene({ auto = false })
	w:addBot(FRIEND, { spot = "Orgrimmar" })
	w:group({ P.RIDER, FRIEND })
	w:advance(2)
	if r.W.RequestRide(P.key(P.DRIVER)) then
		w:advance(3)
		r.W.CancelRide()
	end
	w:advance(30)
	eq(grouped(r), true)
	T.clean(w)
end)

test("cancel 300: in a battleground nothing is left; back outside they leave the driver's group", function()
	local w, _, r = joined()
	r.player.instance = "pvp"
	w:advance(2)
	cancel(r)
	w:advance(60)
	eq(grouped(r), true, "inside")
	r.player.instance = nil
	w:advance(6)
	eq(grouped(r), false, "outside")
	T.clean(w)
end)

test("cancel 300: a battleground's own group that ends is not the driver's group", function()
	local w, _, r = joined()
	w:enterCombat(r)
	cancel(r)
	r:fire("GROUP_JOINED", 2, "Instance-0-1")
	w:advance(5)
	r:fire("GROUP_LEFT", 2, "Instance-0-1")
	w:leaveCombat(r)
	w:advance(6)
	eq(grouped(r), false)
	T.clean(w)
end)

test("cancel 300: out of the group once, and never again after they come back by hand", function()
	for _, how in ipairs({ "cancelled", "paid" }) do
		local w, d, r
		if how == "cancelled" then
			w, d, r = joined()
			cancel(r)
			w:advance(4)
		else
			w, d, r = boxUp()
			r.env.C_SummonInfo.ConfirmSummon()
			P.reach(w, r, "arrived", 15)
			P.pay(w, d, r, 10000)
			w:advance(4)
		end
		eq(grouped(r), false, how .. ": out of the group")
		d.env.C_PartyInfo.InviteUnit(P.RIDER)
		w:advance(0.5)
		r.env.AcceptGroup()
		w:advance(1)
		eq(grouped(r), true, how .. ": control: back by hand")
		local calls, real = 0, r.env.C_PartyInfo.LeaveParty
		r.env.C_PartyInfo.LeaveParty = function(...) calls = calls + 1 return real(...) end
		w:advance(90)
		eq(calls, 0, how .. ": Wuber does not leave a second time")
		T.clean(w)
	end
end)

test("cancel 300: out by hand and back again at once, faster than Wuber would leave: they stay", function()
	local w, d, r = joined()
	r.W.db.autoAccept = false
	cancel(r)
	w:advance(0.5)
	w:leave(P.RIDER)
	w:advance(0.5)
	d.env.C_PartyInfo.InviteUnit(P.RIDER)
	w:advance(0.5)
	r.env.AcceptGroup()
	w:advance(60)
	eq(grouped(r), true)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Version 3's own rules
---------------------------------------------------------------------------

test("cancel 300: removed at once after the thanks: the rider's own leaving is over with it", function()
	local w, d, r = boxUp()
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived", 15)
	local calls = 0
	r.env.C_PartyInfo.LeaveParty = function() calls = calls + 1 end -- (the driver is first)
	P.pay(w, d, r, 10000)
	w:leave(P.RIDER, "removed")
	local before = calls
	w:advance(1)
	d.env.C_PartyInfo.InviteUnit(P.RIDER)
	w:advance(0.5)
	r.env.AcceptGroup()
	w:advance(60)
	eq(calls, before, "no call for the next group")
	eq(grouped(r), true)
	T.clean(w)
end)

test("cancel 300: taken after the cancel where the game does not take the click yet: the driver hears no yes until it does", function()
	local w, _, r = boxUp()
	cancel(r)
	w:advance(2)
	local go = false
	r.env.PlayerCanTeleport = function() return go end
	local SI, summon = r.env.C_SummonInfo, r.player.pendingSummon
	local left = SI.GetSummonConfirmTimeLeft
	SI.GetSummonConfirmTimeLeft = function() return 90 end
	r.player.pendingSummon = nil -- (the game does nothing with the call; its box stays)
	SI.ConfirmSummon()
	w:advance(8)
	eq(sent(w, P.RIDER, "Y"), 0, "nothing said")
	eq(grouped(r), true, "and they stay")
	r.player.pendingSummon, go, SI.GetSummonConfirmTimeLeft = summon, true, left
	SI.ConfirmSummon()
	w:advance(8)
	eq(sent(w, P.RIDER, "Y"), 1, "said once")
	eq(grouped(r), true, "they stay, to pay")
	T.clean(w)
end)

test("cancel 300: the request said again after 8 s keeps its id: one cancel ends both, and none is asked again after it", function()
	-- the first request is lost
	local w, d, r = scene()
	local lost, real = 0, w.sendAddon
	function w:sendAddon(c, prefix, text, ...)
		if c == r and text:match("^R~") and lost < 1 then lost = lost + 1 return 0 end
		return real(self, c, prefix, text, ...)
	end
	P.request(w, r, P.DRIVER)
	local id = r.W.ride.id
	P.reach(w, r, "ingroup")
	eq(lost, 1, "control")
	eq(r.W.ride.id, id, "the same id")
	w:advance(3)
	cancel(r)
	w:advance(5)
	eq(P.row(d, P.RIDER), nil, "off the list")
	eq(grouped(r), false)
	eq(sent(w, P.RIDER, "C"), 1, "said once")
	-- cancelled before the 8 seconds are over
	w, d, r = scene()
	real = w.sendAddon
	function w:sendAddon(c, prefix, text, ...)
		if c == r and text:match("^R~") then return 0 end
		return real(self, c, prefix, text, ...)
	end
	P.request(w, r, P.DRIVER)
	w:advance(1)
	cancel(r)
	w.sendAddon = real
	w:advance(30)
	eq(sent(w, P.RIDER, "R"), 0, "not asked again")
	eq(P.row(d, P.RIDER), nil)
	T.clean(w)
end)

test("cancel 300: a cancel says one C to the driver and nothing else to anybody", function()
	local w, _, r = joined()
	w:advance(20)
	local n = #w.addonLog
	cancel(r)
	w:advance(10)
	local out = {}
	for i = n + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == P.RIDER then out[#out + 1] = T.fields(e)[1] .. (e.target and "" or " (channel)") end
	end
	eq(table.concat(out, ","), "C")
	eq(#r.W.Booking.State().list, 0, "nobody else is asked")
	T.clean(w)
end)

-- in the driver's group for a ride without a fare: given by the driver, or free for the guild
for _, kind in ipairs({ "a gift", "a guild ride on the house" }) do
	local function free()
		local s = G.scene({ wuber = true, guild = kind == "a gift" and false or nil, set = kind ~= "a gift" })
		local c = G.join(s)
		if kind == "a gift" then s.DR.GiftRide(c, true) end
		s.w:advance(12)
		eq(s.DR.Due(c), 0, "control: no fare")
		return s, c
	end
	test("cancel 300: " .. kind .. " cancelled: out of the group, off the list, nothing owed", function()
		for _, up in ipairs({ false, true }) do
			local s = free()
			if up then
				G.cast(s)
				s.w:summon(s.d, G.DAN)
				s.w:advance(1)
			end
			ok(s.r.W.CancelRide())
			s.w:advance(up and 5 or 8)
			if up then
				eq(s.w:player(G.DAN).group ~= nil, true, "the box is up")
				s.r.env.C_SummonInfo.CancelSummon()
				s.w:advance(12)
			end
			eq(s.w:player(G.DAN).group, nil, "out of the group")
			s.w:advance(20)
			eq(s.DR.leftUnpaid[G.key(G.DAN)], nil)
			eq(s.DR.owing[G.key(G.DAN)], nil)
			eq(G.blocked(s), nil)
			eq(G.row(s), nil, "off the list")
			T.clean(s.w)
		end
	end)
	test("cancel 300: " .. kind .. " taken after the cancel: still free, and no row for the driver when they go", function()
		local s = free()
		G.cast(s)
		s.w:summon(s.d, G.DAN)
		s.w:advance(1)
		ok(s.r.W.CancelRide())
		s.w:advance(2)
		s.r.env.C_SummonInfo.ConfirmSummon()
		s.w:advance(10)
		local c = G.row(s)
		ok(not c or s.DR.Due(c) == 0, "nothing to pay")
		if s.w:player(G.DAN).group then s.w:leave(G.DAN) end
		s.w:advance(20)
		eq(s.DR.leftUnpaid[G.key(G.DAN)], nil)
		eq(G.blocked(s), nil)
		T.clean(s.w)
	end)
end

test("cancel 300: a crew member's own ride: they stay, they click", function()
	local w, _, r = joined()
	r.W.ride.crewRide = true
	cancel(r)
	w:advance(20)
	eq(grouped(r), true)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Out of time is not called off
---------------------------------------------------------------------------

for _, ver in ipairs({ "3.0.0", "2.9.31" }) do if ver == "3.0.0" or has(ver) then
	test("cancel 300: a ride that ran out of time is not called off for a " .. ver .. " driver: they stay on the list", function()
		local w, d, r = joined({ dirs = ver ~= "3.0.0" and { [P.DRIVER] = ver } or nil })
		P.cast(w, d, P.RIDER)
		r.W.RIDE_LIMITS.summoning[1] = 6
		P.wait(w, 20, "out of time", function() return P.state(r) == "failed" end)
		w:advance(1)
		local c = P.row(d, P.RIDER)
		ok(c, "on the list")
		eq(c.cancelled, nil)
		eq(c.calledOff, nil)
		eq(sent(w, P.RIDER, "C", "t"), 1, "and the message says so")
		T.clean(w)
	end)
end end

---------------------------------------------------------------------------
-- The other side
---------------------------------------------------------------------------

if has("2.9.31") then
	local WHO = {
		{ "a 2.9.31 driver", { [P.DRIVER] = "2.9.31" } },
		{ "a 2.9.31 captain, the other Warlock casts", { [P.DRIVER] = "2.9.31" }, 2 },
		{ "a 2.9.31 second Warlock, who casts", { [P.SECOND] = "2.9.31" }, 2 },
		{ "a 2.9.31 second Warlock, the captain casts", { [P.SECOND] = "2.9.31" }, 1 },
	}
	for _, x in ipairs(WHO) do
		local o = { dirs = x[2], crew = x[3] ~= nil, by = x[3] }
		test("cancel 300: with " .. x[1] .. ": declined is out of the group and no fare, taken is one", function()
			local w, d, r, d2 = boxUp(o)
			cancel(r)
			w:advance(2)
			for _, c in ipairs({ d, d2 }) do
				local row = P.row(c, P.RIDER)
				ok(row.cancelled == "app" or row.calledOff, c.player.name .. " knows of the cancel")
			end
			decline(r)
			w:advance(10)
			eq(grouped(r), false, "out of the group")
			for _ = 1, 15 do
				w:advance(2)
				for _, c in ipairs({ d, d2 }) do eq(listed(c), false, c.player.name .. ": not listed") end
			end
			T.clean(w)
			w, d, r, d2 = boxUp(o)
			cancel(r)
			w:advance(3)
			r.env.C_SummonInfo.ConfirmSummon()
			w:advance(20)
			eq(grouped(r), true, "taken: they stay")
			for _, c in ipairs({ d, d2 }) do
				eq(P.rowState(c, P.RIDER), "arrived", c.player.name)
				eq(c.W.Drive.Due(P.row(c, P.RIDER)), 10000, c.player.name .. ": the fare")
			end
			local by = x[3] == 2 and d2 or d
			P.pay(w, by, r, 10000)
			eq(by.W.Drive.session.copper, 10000, "paid")
			T.clean(w)
		end)
	end
	test("cancel 300: a 2.9.31 rider cancels before the cast and leaves this driver's group: no row, nothing owed", function()
		local w, d, r = joined({ dirs = { [P.RIDER] = "2.9.31" } })
		cancel(r)
		w:advance(8)
		eq(grouped(r), false)
		eq(P.row(d, P.RIDER), nil)
		eq(listed(d), false)
		eq(d.W.Drive.leftEarly[KEY], nil)
		T.clean(w)
	end)
end
