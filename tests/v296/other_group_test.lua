-- 2.9.6, a rider who sits in a friend's group when the driver's invite is due. The game tells the driver "X is already in a group.",
-- the same words as for a rider who only has another invite box open (tests/v296/whose_invite_test.lua). The rider's own Wuber knows
-- which it is: it tells the rider at once and the driver's Wuber too (the request once more, field 9 "g"), and asks again once they have
-- left that group. Each pair of versions: what the rider sees, and after how many seconds.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 other group"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, DEE, FAY, BOB = "Ana Smith", "Dee Ward", "Fay Reed", "Bob Friend"

local HEAD, LINE = "Leave your group first", "You're in a group. Leave it so Ana can invite you."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- The game: whoever has an invite open is "already in a group" for everybody else.
local function oneInvite(w)
	local real = w.invite
	w.invite = function(self, client, name)
		local p = self:player((name:gsub("%-", " ")))
		self.asked = (self.asked or 0) + 1
		if p and p.pendingInvite then
			self:after(0.2, function() client:fire("CHAT_MSG_SYSTEM", ("%s is already in a group."):format(p.name)) end, client, "invite answer")
			return
		end
		real(self, client, name)
	end
end

-- Ana drives in Undercity (names: her crew, the first leads the group), Fay wants to go there and is asked by Bob.
-- driver, rider: the version each one's Wuber says; an older one does nothing that 2.9.6 brought.
local function scene(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local names = opts.names or { ANA }
	local c = {}
	for _, me in ipairs(names) do
		local crew = {}
		for _, n in ipairs(names) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
		c[me] = w:addClient(me, { spot = "Undercity", class = "WARLOCK", shards = 10,
			saved = { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == ANA and "" or ANA, wizard = true } } } } })
	end
	local group = {}
	for i, n in ipairs(names) do group[i] = n end
	for i = 1, opts.full and 5 - #names or 0 do
		group[#group + 1] = "Gu" .. string.char(96 + i) .. " Stone"
		w:addBot(group[#group], { spot = "Undercity", class = "WARRIOR" })
	end
	if #group > 1 then w:group(group) end
	local bob = w:addClient(BOB, { spot = "Orgrimmar", class = "WARLOCK", shards = 10 })
	local r = w:addClient(FAY, { spot = "Orgrimmar", class = "WARRIOR", money = 90000000 })
	if opts.driver then
		c[ANA].W.VERSION = opts.driver
		c[ANA].W.Drive.INVITE_AGAIN = {}
		c[ANA].W.Drive.InviteAgain = function() return false end
		c[ANA].W.Drive.InOtherGroup = function() return false end
	end
	if opts.rider then
		r.W.VERSION = opts.rider
		r.W.Mod("Net.Rides").watchGroup = function() end
	end
	w:advance(15)
	for _, n in ipairs(names) do c[n].W.Drive.SetOpt("autoTrade", false) end
	c[ANA].W.Drive.SetOpen(true)
	w:advance(10)
	ok(r.W.drivers[key(names[1])], "setup: the leader is listed")
	r.W.UI.Show("home")
	oneInvite(w)
	return w, c[ANA], r, bob, c
end

local function sees(r, text)
	for _, t in ipairs(r:visibleTexts()) do
		local s = type(t) == "table" and (t.text or t[1]) or t
		if tostring(s):find(text, 1, true) then return true end
	end
	return false
end
local function together(a, b) return a.player.group ~= nil and a.player.group == b.player.group end
local function until_(w, seconds, fn)
	for s = 0.5, seconds, 0.5 do
		w:advance(0.5)
		if fn() then return s end
	end
end
local function row(ana) return ana.W.Drive.customers[key(FAY)] end
local function state(ana) local c = row(ana) return c and c.state or "gone" end
-- Fay asks Ana for a ride and joins Bob before Ana's invite can come.
local function joinsBob(w, r)
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:group({ BOB, FAY })
end
-- the requests Fay's Wuber sent, and how many of them say "in another group"
local function requests(w)
	local n, grouped = 0, 0
	for _, e in ipairs(T.msgs(w, "R")) do
		if key(e.from) == key(FAY) then
			n = n + 1
			if T.fields(e)[11] == "g" then grouped = grouped + 1 end
		end
	end
	return n, grouped
end

test("296 other group: both on 2.9.6: Fay reads it in seconds, Ana stops inviting, and the ride ends after half a minute", function()
	local w, ana, r = scene()
	joinsBob(w, r)
	local read = until_(w, 20, function() return sees(r, HEAD) and sees(r, LINE) end)
	ok(read and read <= 4, "read after " .. tostring(read) .. " s")
	ok(not sees(r, "Accept invite"), "nothing to accept")
	local lead = until_(w, 10, function() return state(ana) == "lead" end)
	ok(lead or state(ana) == "lead", "Ana is free for others: " .. state(ana))
	eq(row(ana).busy, true, "she reads that Fay is in a group")
	ok(w.asked <= 2, "invites: " .. w.asked)
	local over = until_(w, 45, function() return r.W.ride.state == "declined" end)
	ok(over and read + (lead or 0) + over <= 36, "over after " .. tostring(over and read + (lead or 0) + over) .. " s")
	eq(r.W.ride.reason, "group", "Fay is told why")
	ok(w.asked <= 2, "no more invites: " .. w.asked)
	local _, grouped = requests(w)
	ok(grouped >= 1 and grouped <= 6, "said a few times at most: " .. grouped)
	T.clean(w)
end)

test("296 other group: both on 2.9.6: Fay leaves Bob, and Ana's invite comes without asking again, at the same fare", function()
	local w, ana, r = scene()
	joinsBob(w, r)
	local id, fare = r.W.ride.id, r.W.ride.price
	w:advance(12)
	eq(state(ana), "lead", "setup: Ana stopped")
	r.env.C_PartyInfo.LeaveParty()
	w:advance(0.5)
	eq(r.player.group, nil, "setup: left Bob")
	local s = until_(w, 20, function() return together(r, ana) end)
	ok(s and s <= 10, "in Ana's group after " .. tostring(s) .. " s: " .. state(ana) .. " " .. tostring(r.W.ride.state))
	w:advance(2)
	eq(r.W.ride.id, id, "the same ride")
	eq(r.W.ride.price, fare, "the same fare for Fay")
	eq(row(ana).price, fare, "and for Ana")
	eq(r.W.ride.state, "ingroup", "it goes on")
	ok(not sees(r, HEAD), "the line is gone")
	T.clean(w)
end)

test("296 other group: going in and out of a friend's group brings a few more invites, not one each time", function()
	local w, ana, r = scene()
	joinsBob(w, r)
	r.W.db.autoAccept = false
	for _ = 1, 8 do
		w:advance(7)
		r.env.C_PartyInfo.LeaveParty()
		w:advance(5)
		r.popups.PARTY_INVITE, r.player.pendingInvite = nil, nil
		w:group({ BOB, FAY })
	end
	ok(w.asked <= 8, "invites: " .. w.asked)
	T.clean(w)
end)

test("296 other group: an older rider with a 2.9.6 driver: two more tries, then told, no later than before", function()
	local w, ana, r = scene({ rider = "2.9.5" })
	joinsBob(w, r)
	local over = until_(w, 60, function() return r.W.ride.state == "declined" end)
	ok(over and over <= 36, "told after " .. tostring(over) .. " s")
	eq(r.W.ride.reason, "group", "why")
	ok(w.asked <= 3, "invites: " .. w.asked)
	T.clean(w)
end)

test("296 other group: an older rider with only a box open gets in at one of the two tries", function()
	local w, ana, r, bob = scene({ rider = "2.9.5" })
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:invite(bob, FAY)
	w:advance(5)
	ok(not together(r, ana), "setup: Bob's box is in the way")
	r.popups.PARTY_INVITE = nil
	r.W.ride.askedTimes = 99 -- (an older Wuber does not ask again)
	r.env.DeclineGroup()
	local s = until_(w, 20, function() return together(r, ana) end)
	ok(s and s <= 12, "in Ana's group after " .. tostring(s) .. " s")
	T.clean(w)
end)

test("296 other group: a 2.9.6 rider with an older driver reads it at once; nothing new is sent", function()
	local w, ana, r = scene({ driver = "2.9.5" })
	eq(r.W.drivers[key(ANA)].ver, "2.9.5", "setup: an older driver")
	joinsBob(w, r)
	local read = until_(w, 20, function() return sees(r, LINE) end)
	ok(read and read <= 4, "read after " .. tostring(read) .. " s")
	eq(state(ana), "lead", "the driver's own way")
	local over = until_(w, 45, function() return r.W.ride.state == "declined" end)
	ok(over and read + over <= 36, "over after " .. tostring(over and read + over) .. " s")
	eq(r.W.ride.reason, "group", "why")
	local n, grouped = requests(w)
	eq(n, 1, "one request") eq(grouped, 0, "none with the new field")
	T.clean(w)
end)

test("296 other group: the lead went to the crew's other Warlock, who invites: the window Fay asked hears it and tells that one", function()
	local w, ana, r, _, c = scene({ names = { DEE, ANA }, full = true })
	ok(r.W.RequestRide(key(DEE)), "setup: requested")
	w:advance(8)
	c[DEE].env.C_PartyInfo.PromoteToLeader(ANA)
	w:group({ BOB, FAY })
	w:advance(3)
	w:uninvite(ana, "Gua Stone")
	ok(until_(w, 20, function() return (w.asked or 0) > 0 end), "setup: Ana invited")
	local s = until_(w, 12, function()
		for _, me in ipairs({ ANA, DEE }) do
			local at = c[me].W.Drive.customers[key(FAY)]
			if at and at.state ~= "lead" then return false end
		end
		return true
	end)
	ok(s and s <= 8, "neither window waits for Fay after " .. tostring(s) .. " s")
	ok(sees(r, "Leave it so Dee can invite you."), "Fay reads why: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	ok(w.asked <= 2, "invites: " .. w.asked)
	T.clean(w)
end)

test("296 other group: in line with a friend's group: the line is there, nothing is sent, and the place stays", function()
	local w, ana, r = scene({ full = true })
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(8)
	eq(state(ana), "queued", "setup: in line")
	w:group({ BOB, FAY })
	w:advance(4)
	ok(sees(r, LINE), "read")
	local _, grouped = requests(w)
	eq(grouped, 0, "nothing to stop yet")
	r.env.C_PartyInfo.LeaveParty()
	w:advance(5)
	ok(not sees(r, LINE), "gone")
	eq(state(ana), "queued", "still in line")
	eq(r.W.ride.state, "accepted", "the ride waits")
	T.clean(w)
end)

test("296 other group: Fay joins Ana's own group: no line, nothing sent", function()
	local w, ana, r = scene()
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	local seen = false
	ok(until_(w, 20, function() seen = seen or sees(r, LINE) return together(r, ana) end), "setup: in Ana's group")
	until_(w, 6, function() seen = seen or sees(r, LINE) return false end)
	eq(seen, false, "never told to leave it")
	local _, grouped = requests(w)
	eq(grouped, 0, "nothing said")
	T.clean(w)
end)

test("296 other group: the new field on a request Ana does not have is no request", function()
	local w, ana = scene()
	w:inject(FAY, "R~1~qwerty~Undercity~20000~0~0~2.9.6~~~g", "WHISPER", ana)
	w:advance(3)
	eq(state(ana), "gone", "nobody is listed")
	eq(#T.msgs(w, "A"), 0, "nothing accepted")
	T.clean(w)
end)
