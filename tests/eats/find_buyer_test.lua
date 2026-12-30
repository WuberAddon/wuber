-- Wuber Eats 2.9.2, finding the buyer (Wuber/Eats/Track.lua "Finding each other", Wuber/UI/Eats/Tracker.lua,
-- Wuber/UI/Eats/Handover.lua, Wuber/UI/Eats/Console.lua, Wuber/UI/Secure.lua WuberEatsTargetButton):
-- the Mage's Wuber invites the buyer once on Accept (solo or party leader with room; never raid, full party, non-leader,
-- already in group, instance/BG, combat, Decline, setting off, or blocked); the buyer's Wuber auto-accepts only its own
-- live order's Mage (waiting or accepted; never third party, ended order, already grouped, combat, instance, active ride,
-- or autoAccept == false) and leaves ~3 s after delivery/cancel/timeout (deferred out of combat; stays if grouped before,
-- pre-existing groupmates present, autoLeave == false, or new live order from same Mage; never calls UninviteUnit);
-- Mage always sees where the buyer is (PinView line non-nil, zone + W.PlaceAt place + compass + yards, plus live party
-- unit position when grouped with zero extra wire traffic); fallback Invite <buyer> and Target <buyer> (real secure
-- WuberEatsTargetButton, combat-safe, injection-safe) plus /reload persistence.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats find buyer"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, THIRD = T.ANA, T.BEA, T.CAL
local S = H.state

local function has(c, name)
	local Eats = c.W.Eats
	return type(Eats) == "table" and type(Eats[name]) == "function"
end

-- a Mage delivering (40 water, 20 food) at Orgrimmar and a buyer (a Warrior)
local function two(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = opts.mageSpot or { mapID = 1454, x = 0.2, y = 0.8, zone = "Orgrimmar", sub = "" } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = opts.buyerSpot or "Orgrimmar" })
	local c = opts.third and T.rider(w, THIRD, { class = "WARRIOR", spot = "Orgrimmar" }) or nil
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	local Em = m.W.Eats
	if type(Em) == "table" and type(Em.SignUp) == "function" then
		Em.SignUp()
		Em.SetDelivering(true)
	end
	w:advance(3)
	return w, m, b, c
end

local function order(w, m, b)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	return id
end

local function invitesFrom(w, name)
	local n = 0
	for _, e in ipairs(w.invites or {}) do if e.from == name then n = n + 1 end end
	return n
end

local function together(w)
	local pm, pb = w:player(MAGE), w:player(BUYER)
	return pm.group ~= nil and pm.group == pb.group
end

local function sentW(w)
	local n = 0
	for _, e in ipairs(T.msgs(w, "O", BUYER)) do
		if T.fields(e)[3] == "w" then n = n + 1 end
	end
	return n
end

local function durotar(x, y) return { mapID = 1411, x = x, y = y, zone = "Durotar", sub = "" } end
local function barrens(x, y) return { mapID = 1413, x = x, y = y, zone = "The Barrens", sub = "" } end

local function placedConsole(m)
	local con = E.console(m)
	if con then
		con:ClearAllPoints()
		con:SetPoint("TOPLEFT", con:GetParent(), "TOPLEFT", 0, 0)
		m.W.Eats.RefreshConsole()
	end
	return con
end

test("eats find buyer: contract (public names)", function()
	local w, m = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	for _, name in ipairs({ "InviteOn", "SetInviteOn", "InviteBlock", "InviteBuyer", "Invited", "InvitedForOrder", "Joined", "FindLines", "TargetMacro", "TargetPill", "TargetClicked" }) do
		eq(type(m.W.Eats[name]), "function", "Eats." .. name)
	end
	eq(m.W.Eats.TUNE.leaveAfter, 3, "leaveAfter tunable is 3 s")
	eq(m.W.Eats.InviteOn(), true, "eatsInvite defaults to on")
	T.clean(w)
end)

test("eats find buyer: Accept with Mage solo or party leader with room sends one invite, buyer auto-accepts", function()
	-- solo Mage
	local w, m, b = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	local id = order(w, m, b)
	eq(invitesFrom(w, MAGE), 0, "no invite while order waits")
	ok(m.W.Eats.AcceptOrder(id), "accepted")
	w:advance(2)
	eq(invitesFrom(w, MAGE), 1, "one invite on Accept")
	eq(w.invites[1] and w.invites[1].to, BUYER, "to the buyer")
	ok(together(w), "buyer is in the Mage's group")
	eq(b.popups.PARTY_INVITE, nil, "no invite popup left open")
	ok(m.W.Eats.Invited(id), "Mage recorded Invited")
	ok(b.W.Eats.Joined(id), "buyer recorded Joined")
	eq(m.W.Eats.InviteBlock(id), "grouped", "already grouped now")
	w:advance(60)
	eq(invitesFrom(w, MAGE), 1, "still one: never re-invited automatically")
	eq(#w.violations, 0, "no violation")
	eq(#w.errors, 0, "no error")
	T.clean(w)

	-- Mage leading a 4-member party (has room: 4 < 5)
	w, m, b = two({ third = true })
	local g = w:group({ MAGE, THIRD })
	g.members[#g.members + 1] = "AllyOne"
	g.members[#g.members + 1] = "AllyTwo"
	id = order(w, m, b)
	ok(m.W.Eats.AcceptOrder(id), "accepted as party leader with room")
	w:advance(2)
	eq(invitesFrom(w, MAGE), 1, "invited when party has 4 members")
	ok(together(w), "buyer joined the 4-member party")
	T.clean(w)
end)

test("eats find buyer: no auto-invite in raid, full party, non-leader, already grouped, instance, BG, combat, setting off, blocked, or Decline", function()
	local cases = {
		{ "raid", function(w) local g = w:group({ MAGE, THIRD }) g.raid = true end, "group" },
		{ "secret IsInRaid", function(w, m)
			w:group({ MAGE, THIRD })
			local orig = m.env.IsInRaid
			m.env.IsInRaid = function() return H.SECRET end
			return function() m.env.IsInRaid = orig end
		end, "group" },
		{ "full party", function(w) local g = w:group({ MAGE, THIRD }) for i = 1, 3 do g.members[#g.members + 1] = "Nobody" .. i end end, "group" },
		{ "not leader", function(w) w:group({ THIRD, MAGE }) end, "group" },
		{ "buyer already in group", function(w) w:group({ MAGE, BUYER }) end, "grouped" },
		-- (late: the Mage goes inside with the order already waiting; inside, nobody is offered the Mage: audit_295_test)
		{ "instance", function(w, m) m.player.instance = "party" end, "instance", late = true },
		{ "battleground", function(w, m) m.player.instance = "pvp" end, "instance", late = true },
		{ "setting off", function(w, m) m.W.Eats.SetInviteOn(false) end, nil },
		{ "blocked", function(w, m)
			local db = m.W.db
			db.blockedBuild = db.blockedBuild or {}
			db.blockedBuild[m.W.Build()] = { invite = true }
		end, "blocked" },
		{ "W.Invite returns false", function(_, m)
			local orig = m.W.Invite
			m.W.Invite = function() return false end
			return function() m.W.Invite = orig end
		end, nil },
		{ "decline", nil, nil },
	}
	for _, case in ipairs(cases) do
		local w, m, b = two({ third = true })
		if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
		local undo = case[2] and not case.late and case[2](w, m) or nil
		local id = order(w, m, b)
		if case.late then undo = case[2](w, m) end
		local before = invitesFrom(w, MAGE)
		if case[1] == "decline" then m.W.Eats.DeclineOrder(id) else m.W.Eats.AcceptOrder(id) end
		w:advance(3)
		eq(invitesFrom(w, MAGE) - before, 0, case[1] .. ": no invite")
		if case[1] == "W.Invite returns false" then
			ok(not m.W.Eats.Invited(id), "W.Invite returning false is NOT marked Invited")
		end
		if case[1] ~= "decline" then
			eq((b.W.Eats.Order(id) or {}).state, "accepted", case[1] .. ": order continues")
			if case[3] then eq(m.W.Eats.InviteBlock(id), case[3], case[1] .. ": InviteBlock reason") end
		end
		if undo then undo() end
		T.clean(w)
	end

	-- combat guard on InviteBlock and InviteBuyer
	local w, m, b = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	m.W.Eats.SetInviteOn(false)
	local id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(1)
	w:enterCombat(m)
	eq(m.W.Eats.InviteBlock(id), "combat", "InviteBlock reports combat")
	eq(m.W.Eats.InviteBuyer(id), false, "InviteBuyer refuses in combat")
	eq(invitesFrom(w, MAGE), 0, "no invite sent in combat")
	w:leaveCombat(m)
	eq(m.W.Eats.InviteBlock(id), nil, "InviteBlock clears after combat")
	T.clean(w)
end)

test("eats find buyer: buyer auto-accepts only own live order Mage (waiting or accepted); respects all guards", function()
	-- accepts while order is still waiting (invite arrives before 'a'), rejects third player, rejects after cancel
	local w, m, b, c = two({ third = true })
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	m.W.Eats.SetInviteOn(false)
	local id = order(w, m, b)
	-- third player while waiting: popup stays
	c.env.C_PartyInfo.InviteUnit(BUYER)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "third player's invite not accepted")
	ok(b.popups.PARTY_INVITE ~= nil, "third player's popup left to player")
	b.popups.PARTY_INVITE = nil
	w:player(BUYER).pendingInvite = nil
	-- own Mage while waiting (before Accept arrives): accepted!
	eq((b.W.Eats.Order(id) or {}).state, "waiting", "order still waiting")
	m.env.C_PartyInfo.InviteUnit(BUYER)
	w:advance(2)
	ok(together(w), "buyer accepted own Mage's invite while waiting")
	ok(b.W.Eats.Joined(id), "Joined recorded while waiting")
	-- cancel ends order; buyer leaves after 3s; later invite from Mage is NOT accepted
	b.W.Eats.CancelOrder(id)
	w:advance(5)
	eq(w:player(BUYER).group, nil, "buyer left after cancel")
	m.env.C_PartyInfo.InviteUnit(BUYER)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "invite after ended order not accepted")
	T.clean(w)

	-- already grouped with a friend: invite is not accepted, order continues (not a failure)
	w, m, b, c = two({ third = true })
	w:group({ BUYER, THIRD })
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	ok(w:player(BUYER).group and w:player(BUYER).group.leader == BUYER, "stays in friend's group")
	ok(not b.W.Eats.Joined(id), "nothing auto-accepted while grouped")
	eq((b.W.Eats.Order(id) or {}).state, "accepted", "order continues")
	T.clean(w)

	-- buyer in combat: does not auto-accept
	w, m, b = two()
	id = order(w, m, b)
	w:enterCombat(b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "no auto-accept in combat")
	ok(not b.W.Eats.Joined(id), "not marked Joined in combat")
	w:leaveCombat(b)
	T.clean(w)

	-- buyer in instance / BG: does not auto-accept
	w, m, b = two()
	b.player.instance = "pvp"
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "no auto-accept in instance/BG")
	T.clean(w)

	-- buyer on active ride: does not auto-accept
	w, m, b = two()
	b.W.ride = { id = "r1", state = "accepted", driverKey = "other" }
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "no auto-accept during active ride")
	b.W.ride = nil
	T.clean(w)

	-- autoAccept = false vs autoAccept = nil (~= false)
	w, m, b = two()
	b.W.db.autoAccept = false
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	eq(invitesFrom(w, MAGE), 1, "Mage invited")
	eq(w:player(BUYER).group, nil, "autoAccept=false does not accept")
	ok(b.popups.PARTY_INVITE ~= nil, "popup stays for player")
	T.clean(w)

	w, m, b = two()
	b.W.db.autoAccept = nil -- nil counts as on (~= false)
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	ok(together(w), "autoAccept=nil (~= false) still accepts")
	T.clean(w)
end)

test("eats find buyer: buyer leaves ~3 s after delivered/cancel/timeout, defers combat, keeps prior group & pre-existing groupmates, never uninvites", function()
	local uninvites = 0
	local function spyUninvite(c)
		local orig = c.env.UninviteUnit
		c.env.UninviteUnit = function(...)
			uninvites = uninvites + 1
			if orig then return orig(...) end
		end
	end

	-- delivered -> leaves after 3 s
	local w, m, b = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	spyUninvite(m)
	spyUninvite(b)
	local id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped for delivery")
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(1)
	ok(together(w), "still grouped at 1 s")
	w:advance(3)
	eq(w:player(BUYER).group, nil, "buyer left ~3 s after delivery")
	eq(uninvites, 0, "UninviteUnit never called")
	T.clean(w)

	-- timeout -> leaves after 3 s
	w, m, b = two()
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped before timeout")
	w:advance(b.W.Eats.TUNE.orderMax + 5)
	eq(w:player(BUYER).group, nil, "buyer left ~3 s after timeout")
	T.clean(w)

	-- combat deferral on leave
	w, m, b = two()
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped before cancel")
	b.W.Eats.CancelOrder(id)
	w:advance(0.5)
	w:enterCombat(b)
	w:advance(10)
	ok(together(w), "never leaves in combat")
	w:leaveCombat(b)
	w:advance(1)
	eq(w:player(BUYER).group, nil, "leaves once combat ends")
	T.clean(w)

	-- autoLeave == nil (default on: ~= false) still leaves
	w, m, b = two()
	b.W.db.autoLeave = nil
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped with autoLeave=nil")
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(4)
	eq(w:player(BUYER).group, nil, "autoLeave=nil (~= false) leaves after delivery")
	T.clean(w)

	-- autoLeave == false (at end, and toggled off mid-delay during the 3 s wait) -> stays
	for _, late in ipairs({ false, true }) do
		w, m, b = two()
		if not late then b.W.db.autoLeave = false end
		id = order(w, m, b)
		m.W.Eats.AcceptOrder(id)
		w:advance(2)
		ok(together(w), (late and "late " or "") .. "grouped before autoLeave check")
		m.W.Eats.MarkDelivered(id, "trade")
		b.W.Eats.MarkDelivered(id, "trade")
		if late then
			w:advance(1)
			b.W.db.autoLeave = false
		end
		w:advance(10)
		ok(together(w), (late and "late " or "") .. "stays in group when autoLeave is false")
		T.clean(w)
	end

	-- grouped before order -> stays
	local c
	w, m, b, c = two({ third = true })
	w:group({ BUYER, THIRD })
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	b.W.Eats.CancelOrder(id)
	w:advance(10)
	ok(w:player(BUYER).group ~= nil, "buyer's own pre-existing group stays")
	T.clean(w)

	-- pre-existing groupmate rejoined Mage's group -> buyer stays (origGroup guard)
	w, m, b, c = two({ third = true })
	w:group({ BUYER, THIRD })
	id = order(w, m, b) -- records THIRD in origGroups[id]
	w:leave(BUYER)
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "buyer accepted Mage's invite after leaving old group")
	-- pre-existing groupmate THIRD joins the same party
	local g = w:player(MAGE).group
	g.members[#g.members + 1] = THIRD
	w:player(THIRD).group = g
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(10)
	ok(together(w), "stays in group because pre-existing groupmate is present")
	T.clean(w)

	-- new order from same Mage placed before 3s leave fires -> stays in group
	w, m, b = two()
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped for first order")
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(1)
	local id2 = order(w, m, b)
	ok(id2 ~= nil, "second order placed with same Mage")
	w:advance(5)
	ok(together(w), "stays in group for second live order with same Mage")
	T.clean(w)
end)

test("eats find buyer: /reload persists Mage eatsInvite setting and drops buyer live order trust", function()
	local w, m, b = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	m.W.Eats.SetInviteOn(false)
	eq(m.W.Eats.InviteOn(), false, "off before reload")
	m = w:reload(m)
	w:advance(3)
	eq(m.W.Eats.InviteOn(), false, "off persists after /reload")
	m.W.Eats.SetInviteOn(true)
	m = w:reload(m)
	w:advance(3)
	eq(m.W.Eats.InviteOn(), true, "on persists after /reload")

	-- buyer reloads mid-order -> old order gone -> Mage's invite is NOT auto-accepted
	m.W.Eats.SetInviteOn(false)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local id = order(w, m, b)
	ok(id ~= nil, "order placed")
	b = w:reload(b)
	w:advance(3)
	m.env.C_PartyInfo.InviteUnit(BUYER)
	w:advance(2)
	eq(w:player(BUYER).group, nil, "after /reload buyer has no live order and does not auto-accept")
	eq(m.W.Eats.Invited(id), false, "invited state not persisted across /reload")
	eq(b.W.Eats.Joined(id), false, "joined state not persisted across /reload")
	if T.HAVE_UI then
		ok(m.env.WuberEatsTargetButton ~= nil, "WuberEatsTargetButton recreated after /reload")
	end
	T.clean(w)
end)

test("eats find buyer: Mage PinView line is non-nil (zone + place + compass + yards) and uses live party unit position", function()
	-- Repro case: Mage in Orgrimmar, buyer in Durotar (no nearby town in Places.lua -> "<buyer> is in Durotar")
	local w, m, b = two({ buyerSpot = durotar(0.5, 0.3) })
	if not has(m, "FindLines") then ok(false, "Eats.FindLines is there") T.clean(w) return end
	m.W.Eats.SetInviteOn(false) -- test ungrouped w-based fallback first
	local id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(20)
	local Em = m.W.Eats
	local v = Em.PinView(id)
	eq(v.state, "zone", "strip cannot place pin (report repro)")
	ok(type(v.line) == "string" and v.line:find("Durotar", 1, true) ~= nil, "PinView.line is non-nil and names zone: " .. tostring(v.line))
	ok(type(v.line) == "string" and v.line:find(BUYER, 1, true) ~= nil, "PinView.line names buyer: " .. tostring(v.line))
	ok(type(v.heading) == "string" and v.heading:match("^About %d+ yards %a+%. About %d+ min %(a guess%)%.$") ~= nil, "PinView.heading has yards and compass: " .. tostring(v.heading))
	local where, heading = Em.FindLines(id)
	eq(where, v.line, "FindLines matches PinView.line")
	eq(heading, v.heading, "FindLines matches PinView.heading")
	eq(b.W.Eats.FindLines(id), nil, "buyer does not get Mage FindLines")
	if T.HAVE_UI then
		local con = placedConsole(m)
		local tr = con and con.track and con.track.wuberEatsTrack
		ok(tr ~= nil, "Mage map strip drawn")
		eq(tr and E.text(tr.status), where, "buyer line shown on Mage console")
		eq(tr and E.text(tr.estimate), heading, "compass and yards shown on Mage console")
	end
	-- stale hidden ungrouped position (age > PIN_HIDE) returns nil, nil from FindLines
	b.W.Eats.TUNE.trackRepeat = 100000
	m.W.Eats.TUNE.trackRepeat = 100000
	w:advance(Em.EATS.PIN_HIDE + 20)
	eq(Em.PinView(id).state, "hidden", "stale ungrouped buyer becomes hidden")
	local sw, sh = Em.FindLines(id)
	eq(sw, nil, "FindLines returns nil where when stale hidden")
	eq(sh, nil, "FindLines returns nil heading when stale hidden")
	T.clean(w)

	-- W.PlaceAt case: buyer near Crossroads in The Barrens (1413, 0.517, 0.300) -> "<buyer> is near Crossroads in The Barrens"
	w, m, b = two({ buyerSpot = barrens(0.517, 0.300) })
	m.W.Eats.SetInviteOn(false)
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(20)
	v = m.W.Eats.PinView(id)
	eq(v.state, "zone", "Barrens off Orgrimmar strip")
	ok(type(v.line) == "string" and v.line:find("Crossroads", 1, true) ~= nil and v.line:find("The Barrens", 1, true) ~= nil,
		"PinView.line names place and zone: " .. tostring(v.line))
	ok(type(v.heading) == "string" and v.heading:match("^About %d+ yards %a+%. About %d+ min %(a guess%)%.$") ~= nil,
		"heading has compass: " .. tostring(v.heading))
	T.clean(w)

	-- Live party unit position when grouped: fresher than 15s w with zero extra wire messages
	w, m, b = two({ buyerSpot = barrens(0.517, 0.300) })
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped for live party position")
	local wBefore = sentW(w)
	local d1 = m.W.Eats.Distance(id)
	ok(type(d1) == "number", "initial distance known")
	-- move buyer to Ratchet just 2 seconds after Accept (well inside 15s w cooldown!)
	w:move(BUYER, barrens(0.627, 0.370))
	w:advance(2)
	eq(sentW(w), wBefore, "zero extra w messages sent inside 15s cooldown")
	local where2 = m.W.Eats.FindLines(id)
	ok(type(where2) == "string" and where2:find("Ratchet", 1, true) ~= nil,
		"live party unit position updated place to Ratchet immediately: " .. tostring(where2))
	local d2 = m.W.Eats.Distance(id)
	ok(type(d2) == "number" and math.abs(d2 - d1) > 10, "live party unit position updated distance immediately")
	T.clean(w)

	-- Different continent (Orgrimmar vs Undercity): zone line still works, heading nil, no error
	w, m, b = two({ buyerSpot = "Undercity" })
	m.W.Eats.SetInviteOn(false)
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(20)
	local wUC, hUC = m.W.Eats.FindLines(id)
	ok(type(wUC) == "string" and wUC:find("Undercity", 1, true) ~= nil, "cross-continent zone line: " .. tostring(wUC))
	eq(hUC, nil, "no compass across continents")
	eq(#w.errors, 0, "no error across continents")
	T.clean(w)
end)

test("eats find buyer: Invite <buyer> pill & More toggle on Mage console; combat refusal", function()
	local w, m, b = two()
	if not T.HAVE_UI then T.clean(w) return end
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	local Em = m.W.Eats
	-- More toggle on console toggles eatsInvite and refuses in combat
	local con = placedConsole(m)
	con.moreOpen = true
	Em.RefreshConsole()
	ok(H.visible(con.invite), "invite setting pill visible behind More")
	eq(Em.InviteOn(), true, "starts on")
	w:enterCombat(m)
	m:clickOn(con.invite)
	w:advance(1)
	eq(Em.InviteOn(), true, "More toggle refused in combat")
	w:leaveCombat(m)
	w:advance(1)
	m:clickOn(con.invite)
	w:advance(1)
	eq(Em.InviteOn(), false, "More toggle switches eatsInvite off")
	con.moreOpen = nil
	Em.RefreshConsole()

	-- Fallback Invite <buyer> button on Handover when auto-invite is off
	b.W.db.autoAccept = false
	local id = order(w, m, b)
	Em.AcceptOrder(id)
	w:advance(2)
	con = placedConsole(m)
	local h = con and con.handover and con.handover.wuberHandover
	ok(h and H.visible(h.invite), "Invite <buyer> shows while buyer not grouped")
	local who = m.W.ShowName(BUYER, "rider", "as")
	ok(con and E.says(con.handover, m.W.Lf("Invite %s", who)), "label names buyer")
	eq(invitesFrom(w, MAGE), 0, "no invite sent yet")
	w:enterCombat(m)
	m:clickOn(h.invite)
	w:advance(1)
	eq(invitesFrom(w, MAGE), 0, "Invite <buyer> refused in combat")
	ok(E.says(con, m.W.L["After combat"]), "shows After combat")
	w:leaveCombat(m)
	w:advance(1)
	m:clickOn(h.invite)
	w:advance(1)
	eq(invitesFrom(w, MAGE), 1, "one click sends one invite")
	b.env.AcceptGroup()
	w:advance(2)
	ok(together(w), "buyer joined manually")
	ok(not H.visible(h.invite), "Invite <buyer> hides once buyer is grouped")
	T.clean(w)
end)

test("eats find buyer: Target <buyer> clicks real WuberEatsTargetButton, refuses combat, blocks macro injection", function()
	local w, m, b = two()
	if not T.HAVE_UI then T.clean(w) return end
	if not has(m, "TargetMacro") then ok(false, "Eats.TargetMacro is there") T.clean(w) return end
	local Em = m.W.Eats
	local id = order(w, m, b)
	Em.AcceptOrder(id)
	w:advance(2)
	eq(Em.TargetMacro(), "/target " .. BUYER, "macro names buyer")
	local con = placedConsole(m)
	local h = con and con.handover and con.handover.wuberHandover
	ok(h and H.visible(h.target), "Target <buyer> shows while target is not buyer")
	eq(Em.TargetPill(), h and h.target, "TargetPill points to Target pill")
	local btn = m.env.WuberEatsTargetButton
	ok(btn ~= nil, "WuberEatsTargetButton exists")
	if not (btn and h) then T.clean(w) return end
	local s = S[btn]
	ok(s.clicks and s.clicks.LeftButtonUp and not s.clicks.LeftButtonDown, "LeftButtonUp only")
	eq(s.attrs.useOnKeyDown, false, "useOnKeyDown false")
	eq(s.attrs.macrotext, "", "macro empty before click")
	m.W.UI.SyncSecure()
	w:advance(1)
	m.W.UI.SyncSecure()
	ok(H.visible(btn), "WuberEatsTargetButton visible over pill")

	-- In combat: secure overlay hides, TargetMacro/TargetPill are nil, clicking Target pill shows After combat with zero taint
	w:enterCombat(m)
	ok(not H.visible(btn), "WuberEatsTargetButton hides in combat")
	eq(Em.TargetMacro(), nil, "no macro in combat")
	eq(Em.TargetPill(), nil, "no overlay target in combat")
	local combatHit = m:clickOn(h.target)
	w:advance(1)
	eq(combatHit, h.target, "combat click lands on pill when overlay is hidden")
	eq(m.player.target, nil, "did not target in combat")
	ok(E.says(con, m.W.L["After combat"]), "combat click on Target shows After combat")
	eq(#w.violations, 0, "zero combat violations")
	w:leaveCombat(m)
	w:advance(1)
	m.W.UI.SyncSecure()
	ok(H.visible(btn), "WuberEatsTargetButton returns after combat")

	-- Out of combat click at h.target's center MUST hit real WuberEatsTargetButton (not the pill under it)
	local hit = m:clickOn(h.target)
	w:advance(1)
	eq(hit, btn, "click hit real WuberEatsTargetButton, not the pill under it")
	eq(m.player.target and m.player.target.name, BUYER, "buyer is now targeted")
	eq(S[btn].attrs.macrotext, "", "macrotext emptied after click")
	Em.RefreshConsole()
	ok(not H.visible(h.target), "Target <buyer> hides once buyer is targeted")
	eq(Em.TargetPill(), nil, "no overlay target once targeted")

	-- Direct click on real WuberEatsTargetButton after clearing target also targets buyer cleanly
	m.player.target = nil
	m:fire("PLAYER_TARGET_CHANGED")
	w:advance(1)
	m.W.UI.SyncSecure()
	ok(H.visible(btn), "WuberEatsTargetButton reappears when target cleared")
	local directHit = m:clickOn(btn)
	w:advance(1)
	eq(directHit, btn, "direct click hit WuberEatsTargetButton")
	eq(m.player.target and m.player.target.name, BUYER, "direct click targeted buyer")
	eq(S[btn].attrs.macrotext, "", "macrotext emptied after direct click")

	-- Combat lockdown while overlay is left visible: clicking REAL WuberEatsTargetButton directly shows After combat
	m.player.target = nil
	m:fire("PLAYER_TARGET_CHANGED")
	w:advance(1)
	m.W.UI.SyncSecure()
	ok(H.visible(btn), "WuberEatsTargetButton visible before lockdown check")
	m.player.combat = true -- (simulates combat lockdown starting while overlay is still shown)
	eq(Em.TargetMacro(), nil, "no macro during lockdown")
	local lockHit = m:clickOn(btn)
	w:advance(1)
	eq(lockHit, btn, "lockdown click hit real WuberEatsTargetButton")
	eq(m.player.target, nil, "lockdown click did not target buyer")
	ok(E.says(con, m.W.L["After combat"]), "lockdown click on WuberEatsTargetButton shows After combat")
	m.player.combat = false
	m:fire("PLAYER_REGEN_ENABLED")
	w:advance(1)

	-- Macro injection guard rejects control chars and macro separators in BOTH TargetMacro and WuberEatsTargetButton
	m.player.target = nil
	m:fire("PLAYER_TARGET_CHANGED")
	Em.RefreshConsole()
	m.W.UI.SyncSecure()
	ok(H.visible(btn), "WuberEatsTargetButton visible for injection tests")
	local realActive = Em.ActiveOrder
	local realMacro = Em.TargetMacro
	local realClicked = Em.TargetClicked
	for _, bad in ipairs({ "Bea\n/dance", "Bea\r/say hi", "Bea|cffffffff", "Bea; /camp", "Bea/test", "Bea\\test", "Bea[help]", " Bea", "" }) do
		Em.ActiveOrder = function() return { id = id, role = "mage", state = "accepted", buyer = "bad", buyerName = bad } end
		eq(Em.TargetMacro(), nil, "TargetMacro rejected injection name: " .. string.format("%q", bad))
		Em.ActiveOrder = realActive
		local sawArmed = nil
		Em.TargetMacro = function() return "/target " .. bad end
		Em.TargetClicked = function(a) sawArmed = a end
		m:clickOn(btn)
		ok(sawArmed ~= true, "WuberEatsTargetButton refused injected macro: " .. string.format("%q", bad))
		eq(m.player.target, nil, "and nobody was targeted")
		eq(S[btn].attrs.macrotext, "", "WuberEatsTargetButton left macrotext empty: " .. string.format("%q", bad))
		Em.TargetMacro = realMacro
		Em.TargetClicked = realClicked
	end
	Em.ActiveOrder = realActive
	Em.TargetMacro = realMacro
	Em.TargetClicked = realClicked
	eq(#w.violations, 0, "no violation")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats find buyer: auto-invited delivery still earns Mage title credit; pre-existing groupmate does not", function()
	-- auto-invited stranger counts
	local w, m, b = two()
	if not has(m, "InviteBuyer") then ok(false, "Eats.InviteBuyer is there") T.clean(w) return end
	eq(m.W.Eats.TitleCount(), 0, "starts at 0")
	local id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(together(w), "grouped by Wuber auto-invite")
	ok(m.W.Eats.Invited(id), "order recorded as Wuber-invited")
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(1)
	eq(m.W.Eats.TitleCount(), 1, "auto-invited buyer delivery still counts for Mage title")
	T.clean(w)

	-- pre-existing groupmate still does NOT count (even if they drop group and Mage clicks Invite <buyer>)
	w, m, b = two()
	w:group({ MAGE, BUYER })
	w:advance(1)
	id = order(w, m, b)
	m.W.Eats.AcceptOrder(id)
	w:advance(2)
	ok(not m.W.Eats.Invited(id), "pre-existing groupmate was not auto-invited")
	ok(not m.W.Eats.InvitedForOrder(id), "InvitedForOrder false for pre-existing groupmate")
	w:leave(BUYER)
	w:advance(1)
	ok(m.W.Eats.InviteBuyer(id), "manual re-invite goes out")
	w:advance(2)
	ok(together(w), "pre-existing groupmate rejoined")
	ok(not m.W.Eats.InvitedForOrder(id), "InvitedForOrder stays false even after manual re-invite")
	m.W.Eats.MarkDelivered(id, "trade")
	b.W.Eats.MarkDelivered(id, "trade")
	w:advance(1)
	eq(m.W.Eats.TitleCount(), 0, "pre-existing groupmate still excluded from Mage title")
	T.clean(w)
end)
