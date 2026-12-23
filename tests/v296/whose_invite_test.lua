-- 2.9.6, whose group invite it is. While a ride waits for its driver, only an invite from the driver or from somebody the driver named
-- is the ride's. Any other one is the rider's own business: it moves nothing, Wuber's button never answers it and Wuber never declines
-- it; the rider reads whose it is. The game turns a second invite away while one is open ("X is already in a group."), so the driver's
-- Wuber invites again, and the rider's Wuber asks again as soon as the other box is gone.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 whose invite"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DEE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward"
local FAY, BOB = "Fay Reed", "Bob Friend"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- The game: whoever has an invite open is "already in a group" for everybody else, and a box runs out after 60 s.
local function oneInvite(w)
	local real = w.invite
	w.invite = function(self, client, name)
		local p = self:player((name:gsub("%-", " ")))
		if p and p.pendingInvite then
			self.turnedAway = (self.turnedAway or 0) + 1
			self:after(0.2, function() client:fire("CHAT_MSG_SYSTEM", ("%s is already in a group."):format(p.name)) end, client, "invite answer")
			return
		end
		local inviter = client.player
		real(self, client, name)
		if p and p.pendingInvite == inviter then
			local mark = {}
			p.boxMark = mark
			self:after(60, function() if p.boxMark == mark and p.pendingInvite == inviter then self:withdrawInvite(inviter, p) end end, client, "invite ran out")
		end
	end
end

-- Ana drives in Undercity; names: the crew in her group (the first leads); own: her marked windows; captain: who runs the crew
-- (Ana); full: strangers fill her group. Fay wants to go there, Bob knows Fay.
local function scene(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	oneInvite(w)
	local names = opts.names or { ANA }
	local class = { [ANA] = "WARLOCK", [BEA] = "ROGUE", [CAL] = "PRIEST", [DEE] = "WARLOCK" }
	local captain = opts.captain or ANA
	local c = {}
	for _, me in ipairs(names) do
		local crew = {}
		for _, n in ipairs(names) do
			if n ~= me then crew[#crew + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		local char = { crew = crew, captain = me == captain and "" or captain, wizard = true }
		if me == captain and class[me] ~= "WARLOCK" then char.runner, char.summoners = true, { key(ANA) } end
		char.bookOwn = {}
		for _, n in ipairs(opts.own or {}) do if n ~= me then char.bookOwn[key(n)] = true end end
		c[me] = w:addClient(me, { spot = "Undercity", class = class[me], shards = 10, saved = { Wuber = { chars = { [key(me)] = char } } } })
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
	w:advance(15)
	for _, n in ipairs(names) do c[n].W.Drive.SetOpt("autoTrade", false) end
	c[captain].W.Drive.SetOpen(true)
	w:advance(10)
	ok(next(r.W.drivers), "setup: a driver is listed")
	r.W.UI.Show("home")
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
	for s = 1, seconds do
		w:advance(1)
		if fn() then return s end
	end
end
-- the player clicks Decline on the game's box
local function decline(r)
	r.popups.PARTY_INVITE = nil
	r.env.DeclineGroup()
end

---------------------------------------------------------------------------
-- An invite that is not the ride's
---------------------------------------------------------------------------

test("296 whose invite: a friend's invite while the rider only looks at the list is left alone", function()
	local w, _, r, bob = scene()
	w:invite(bob, FAY)
	w:advance(10)
	ok(r.popups.PARTY_INVITE, "the box is still up")
	eq(r.declinedGroup, nil, "Wuber declined nothing")
	ok(not sees(r, "isn't your driver"), "and says nothing")
	r.popups.PARTY_INVITE.inviteAccepted = 1
	r.env.AcceptGroup() r.popups.PARTY_INVITE = nil
	w:advance(2)
	ok(together(r, bob), "Fay is in Bob's group")
	T.clean(w)
end)

test("296 whose invite: somebody else's invite and summon during a ride are not the driver's, and they are not the one to pay", function()
	for _, late in ipairs({ false, true }) do
		local w, _, r, bob = scene({ full = true })
		ok(r.W.RequestRide(key(ANA)), "setup: requested")
		w:advance(6)
		local ride = r.W.ride
		eq(ride.state, "accepted", "setup: in line")
		w:invite(bob, FAY)
		w:advance(5)
		eq(ride.state, "accepted", "the ride waits as before")
		eq(ride.inviter, nil, "nobody invited for it")
		ok(r.popups.PARTY_INVITE and r.declinedGroup == nil, "the box is Fay's to answer")
		ok(sees(r, "Bob isn't your driver"), "the page says whose it is")
		ok(not sees(r, "Accept invite"), "and offers no Accept invite")
		eq(r.W.AcceptInvite(), false, "not even for a click that was under way")
		-- Fay takes it all the same
		r.popups.PARTY_INVITE = nil
		r.env.AcceptGroup() w:advance(3)
		ok(together(r, bob), "setup: in Bob's group")
		eq(ride.state, "accepted", "not the ride's group")
		if late then -- (the game fills in the summoner's name a moment later)
			local real = r.env.C_SummonInfo.GetSummonConfirmSummoner
			local from = w.time + 2.5
			r.env.C_SummonInfo.GetSummonConfirmSummoner = function(...) if w.time < from then return nil end return real(...) end
		end
		w:summon(bob, FAY)
		w:advance(5)
		eq(ride.state, "accepted", "nor the ride's summon")
		eq(ride.summonedBy, nil, "cast by nobody of the ride's")
		eq(r.W.RideTrader(ride, key(BOB)), false, "Bob may not take Ana's fare")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The driver's own one still gets in
---------------------------------------------------------------------------

test("296 whose invite: a box left open when the ride is asked for: Fay declines it and Ana's invite comes at once", function()
	local w, ana, r, bob = scene()
	w:invite(bob, FAY)
	w:advance(4)
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(8)
	ok(w.turnedAway and w.turnedAway >= 1, "setup: the game turned Ana's invite away")
	ok(r.W.RideActive(), "the ride stands")
	ok(sees(r, "Bob isn't your driver"), "the page says whose invite is open")
	eq(r.declinedGroup, nil, "Wuber declined nothing")
	decline(r)
	local s = until_(w, 6, function() return together(r, ana) end)
	ok(s, "Fay is in Ana's group: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	eq(r.W.ride.inviter, key(ANA), "invited by Ana")
	T.clean(w)
end)

test("296 whose invite: a box nobody answers runs out, and Ana's invite comes then", function()
	local w, ana, r, bob = scene()
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:invite(bob, FAY) -- (a moment before Ana's)
	local s = until_(w, 75, function() return together(r, ana) end)
	ok(s and s > 55, "Fay is in Ana's group after the box ran out: " .. tostring(s) .. " " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	eq(r.declinedGroup, nil, "Wuber declined nothing")
	T.clean(w)
end)

test("296 whose invite: a driver whose invite could not come because of somebody else's box does not go behind the others", function()
	for _, box in ipairs({ false, true }) do
		local w, ana, r, bob = scene({ full = true })
		ok(r.W.RequestRide(key(ANA)), "setup: requested")
		for s = 1, 240 do
			w:advance(1)
			if box and s % 65 == 5 then w:invite(bob, FAY) end
		end
		eq(r.W.ride.state, "accepted", "setup: still waiting")
		ok(r.W.CancelRide(), "Fay gives up after 4 minutes")
		w:advance(5)
		eq(r.W.LetDown(key(ANA)), not box, box and "with Bob's box open: not Ana's doing" or "control: with no box in the way it counts")
		T.clean(w)
	end
end)

test("296 whose invite: a rider with an older Wuber says nothing when the box is gone; Ana's own next tries get in", function()
	local w, ana, r, bob = scene()
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:invite(bob, FAY)
	w:advance(5)
	r.W.ride.askedTimes = 99 -- (no second request from this rider)
	decline(r)
	local s = until_(w, 25, function() return together(r, ana) end)
	ok(s, "Fay is in Ana's group: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	T.clean(w)
end)

test("296 whose invite: an invite sent again the moment it was declined does not keep Ana out", function()
	local w, ana, r, bob = scene()
	local said = 0
	bob.W.On("CHAT_MSG_SYSTEM", function(text)
		if tostring(text):find("declines your group invitation", 1, true) then said = said + 1 w:invite(bob, FAY) end
	end)
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:invite(bob, FAY)
	w:advance(8)
	decline(r) -- once
	local s = until_(w, 40, function() return together(r, ana) end)
	ok(said >= 1, "setup: Bob's came again")
	ok(s, "Fay is in Ana's group: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason) .. ", Bob asked " .. said .. " times more")
	T.clean(w)
end)

test("296 whose invite: a friend who asks again a few seconds after a no gets the box again", function()
	local w, _, r, bob = scene({ full = true })
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(4)
	w:invite(bob, FAY)
	w:advance(3)
	decline(r)
	w:advance(4)
	w:invite(bob, FAY)
	w:advance(4)
	eq(r.declinedGroup, 1, "only Fay's own no")
	ok(r.popups.PARTY_INVITE, "the box is up")
	eq(r.W.ride.state, "accepted", "the ride waits")
	T.clean(w)
end)

test("296 whose invite: a rider who really joined a friend goes back to the leads after Ana's tries, and Ana keeps room for others", function()
	local w, ana, r, bob = scene()
	local A = ana.W.Drive
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:invite(bob, FAY)
	w:advance(3)
	r.popups.PARTY_INVITE = nil r.env.AcceptGroup()
	w:advance(5)
	ok(together(r, bob), "setup: in Bob's group")
	w:advance(75)
	local row = A.customers[key(FAY)]
	ok(not row or row.state == "lead", "Fay's row is a lead or gone: " .. tostring(row and row.state))
	ok(#w.invites <= 9, "a handful of invites: " .. #w.invites)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- An honest driver's invite, late or twice
---------------------------------------------------------------------------

test("296 whose invite: Ana's invite after a long wait in line, and her second one after the first ran out, are taken", function()
	local w, ana, r = scene({ full = true })
	r.W.db.autoAccept = false
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(100)
	eq(r.W.ride.state, "accepted", "setup: still in line")
	w:uninvite(ana, "Gua Stone")
	local s = until_(w, 20, function() return r.W.ride.state == "invited" end)
	ok(s, "invited once there was room")
	eq(r.W.ride.inviter, key(ANA), "by Ana")
	w:advance(2)
	ok(sees(r, "Accept invite"), "the button is there")
	w:withdrawInvite(ana.player, r.player) -- the first one is gone
	w:advance(3)
	ok(not sees(r, "Accept invite"), "no box, no button")
	w:invite(ana, FAY) -- by hand
	w:advance(2)
	ok(sees(r, "Accept invite"), "the button is back")
	ok(r.W.AcceptInvite(), "it answers Ana's box")
	w:advance(3)
	ok(together(r, ana), "Fay is in Ana's group")
	eq(r.W.ride.state, "ingroup", "and the ride goes on")
	T.clean(w)
end)

test("296 whose invite: Ana invited by hand before the ride was asked for: her open box is taken once she accepts", function()
	local w, ana, r = scene()
	w:invite(ana, FAY)
	w:advance(3)
	eq(r.declinedGroup, nil, "setup: the box is up")
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	local s = until_(w, 12, function() return together(r, ana) end)
	ok(s, "Fay is in Ana's group: " .. tostring(r.W.ride.state))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Crews
---------------------------------------------------------------------------

-- The listed driver is the crew's leader. Fay waits in line with Dee, then the lead goes to Ana, whose window invites.
local function leadMoves(opts)
	local w, ana, r, bob, c = scene(opts)
	ok(r.W.drivers[key(DEE)], "setup: Dee is listed")
	r.W.db.autoAccept = false
	ok(r.W.RequestRide(key(DEE)), "setup: requested")
	w:advance(8)
	eq(r.W.ride.state, "accepted", "setup: in line")
	c[DEE].env.C_PartyInfo.PromoteToLeader(ANA)
	w:advance(3)
	ok(ana.W.Drive.IsLeader(), "setup: Ana leads")
	w:uninvite(ana, "Gua Stone")
	return w, ana, r, bob, c
end

test("296 whose invite: the lead of the crew moved to its other Warlock, who invites: the rider gets the button", function()
	local w, ana, r = leadMoves({ names = { DEE, ANA }, full = true })
	local s = until_(w, 25, function() return r.W.ride.inviter == key(ANA) end)
	ok(s, "Ana's invite is the ride's: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	eq(r.W.ride.state, "invited", "invited")
	w:advance(5)
	ok(sees(r, "Accept invite"), "the button is there")
	ok(not sees(r, "isn't your driver"), "no warning about Ana")
	ok(r.W.AcceptInvite(), "clicked")
	w:advance(3)
	ok(together(r, ana), "in their group")
	eq(r.W.ride.state, "ingroup", "the ride goes on")
	T.clean(w)
end)

test("296 whose invite: the driver's own marked window leads and invites by hand: the rider gets the button", function()
	local w, ana, r, _, c = scene({ names = { ANA, CAL }, own = { CAL }, full = true })
	r.W.db.autoAccept = false
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(8)
	ana.env.C_PartyInfo.PromoteToLeader(CAL)
	w:advance(2)
	w:uninvite(c[CAL], "Gua Stone")
	w:invite(c[CAL], FAY)
	w:advance(1)
	ana.W.SendStage(r.W.ride.id, "invited", FAY, nil, { CAL }) -- (Ana's Wuber names her own windows)
	w:advance(2)
	eq(r.W.ride.inviter, key(CAL), "the ride's")
	ok(sees(r, "Accept invite"), "the button is there")
	ok(r.W.AcceptInvite(), "clicked")
	w:advance(3)
	ok(together(r, ana), "in their group")
	T.clean(w)
end)

test("296 whose invite: a clicker who leads and invites by hand: the game's own box brings the rider in, and the clicker is not paid", function()
	local w, ana, r, _, c = scene({ names = { BEA, ANA, DEE } })
	local ride = { id = "rideCl", driver = ANA, addr = ANA, driverKey = key(ANA), service = ANA, dest = "Undercity", price = 20000,
		state = "accepted", at = r.W.Now(), changed = r.W.Now(), acceptedAt = r.W.Now() }
	r.W.ride = ride
	w:group({ BEA, ANA, DEE })
	w:invite(c[BEA], FAY)
	w:advance(2)
	eq(ride.state, "accepted", "not known to be the ride's")
	ok(r.popups.PARTY_INVITE and r.declinedGroup == nil, "the box stays up")
	r.popups.PARTY_INVITE = nil r.env.AcceptGroup()
	w:advance(3)
	ok(together(r, ana), "setup: in the crew's group")
	eq(ride.state, "ingroup", "Ana is in it: the ride goes on")
	eq(r.W.RideTrader(ride, key(BEA)), false, "Bea only clicks")
	T.clean(w)
end)

-- The driver is heard as paused, also when only the lead of the group went to somebody else of the crew, who may only click and is
-- not named to the rider. The page calls nobody a stranger then; Wuber still answers no invite the driver did not name.
test("296 whose invite: while the driver is heard as paused nobody is called a stranger, and Wuber still answers nothing", function()
	for _, clicker in ipairs({ true, false }) do
		local w, ana, r, bob, c = scene({ names = clicker and { ANA, BEA, DEE } or { ANA }, full = true })
		local tag = clicker and "a clicker who leads now: " or "a friend, the driver on a break: "
		local from = clicker and c[BEA] or bob
		r.W.db.autoAccept = true
		local told, real = {}, r.W.UI.Toast
		r.W.UI.Toast = function(t, ...) told[#told + 1] = tostring(t) return real(t, ...) end
		ok(r.W.RequestRide(key(ANA)), tag .. "setup: requested")
		w:advance(8)
		if clicker then
			ana.env.C_PartyInfo.PromoteToLeader(BEA)
			w:advance(4)
			w:uninvite(from, "Gua Stone")
		else
			ana.W.Drive.SetPaused(true)
			w:advance(4)
		end
		eq((r.W.HeardDriver(key(ANA)) or {}).state, "paused", tag .. "setup: how Ana is heard")
		w:invite(from, FAY)
		w:advance(6)
		ok(not sees(r, "isn't your driver"), tag .. "the page says nothing against them")
		ok(not table.concat(told, " | "):find("isn't your driver", 1, true), tag .. "nor does a message: " .. table.concat(told, " | "))
		ok(not sees(r, "Accept invite"), tag .. "no Accept invite")
		eq(r.W.AcceptInvite(), false, tag .. "not for a click either")
		ok(r.popups.PARTY_INVITE and r.declinedGroup == nil and not together(r, from), tag .. "the box is Fay's to answer")
		eq(r.W.ride.inviter, nil, tag .. "not the ride's invite")
		if clicker then
			r.popups.PARTY_INVITE = nil r.env.AcceptGroup()
			w:advance(3)
			ok(together(r, ana), tag .. "Fay accepts in the game's box and is with the crew")
			eq(r.W.ride.state, "ingroup", tag .. "the ride goes on")
			eq(r.W.RideTrader(r.W.ride, key(BEA)), false, tag .. "Bea only clicks")
		else
			ana.W.Drive.SetPaused(false)
			w:advance(8)
			ok(sees(r, "Bob isn't your driver"), tag .. "after Resume the page says whose it is")
		end
		r.W.UI.Toast = real
		T.clean(w)
	end
end)

test("296 whose invite: a runner who is no Warlock invites, and their Warlock summons", function()
	local w, ana, r, _, c = scene({ names = { CAL, ANA }, captain = CAL })
	local d = r.W.drivers[key(CAL)] and key(CAL) or key(ANA)
	ok(r.W.drivers[d], "setup: the crew is listed")
	ok(r.W.RequestRide(d), "setup: requested")
	local s = until_(w, 25, function() return r.W.ride.state == "invited" or together(r, c[CAL]) end)
	ok(s, "invited: " .. tostring(r.W.ride.state) .. " " .. tostring(r.W.ride.reason))
	eq(r.W.ride.inviter, key(CAL), "by the runner")
	if not together(r, c[CAL]) then r.W.AcceptInvite() end
	w:advance(4)
	ok(together(r, ana), "in their group")
	w:summon(ana, FAY)
	w:advance(2)
	eq(r.W.ride.summonedBy, key(ANA), "summoned by the Warlock")
	eq(r.W.RideTrader(r.W.ride, key(ANA)), true, "who may take the fare")
	eq(r.W.RideTrader(r.W.ride, key(CAL)), true, "and so may the runner")
	T.clean(w)
end)

test("296 whose invite: a Mage booked for a scroll hop with a friend's box open: Ana asks again, the friend's box is not touched", function()
	local w, ana, r, bob = scene()
	local A = ana.W.Drive
	w:invite(bob, FAY)
	w:advance(2)
	A.Request(FAY, "wuber", "WTB summon to Undercity (Wuber)")
	local row = A.customers[key(FAY)]
	ok(row, "setup: Ana has Fay")
	row.scrollHop = true
	w:advance(10)
	ok((w.turnedAway or 0) >= 1, "setup: turned away")
	eq(row.state, "invited", "Ana's row waits")
	eq(r.declinedGroup, nil, "Wuber declined nothing")
	decline(r)
	w:advance(25)
	ok(r.popups.PARTY_INVITE and r.player.pendingInvite == ana.player, "then Ana's box is up")
	T.clean(w)
end)
