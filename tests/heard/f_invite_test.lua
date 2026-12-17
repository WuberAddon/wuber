-- The whispered seller's group invite is accepted for the rider (Net.Heard, setting acceptSeller, OFF by default): from that player only,
-- for 5 minutes, once per whisper, never in a group, on a Wuber ride or booking, in combat, in an instance or while driving.
-- Loaded by tests/run.lua with its helper table T.
-- Run: lua5.1 tests/run.lua --files=heard/f_invite_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SELLER, OTHER = "Dan Seller", "Bea Seller"

-- A rider with the setting on (off: "default" leaves the fresh install as it is).
local function world(setting)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	for _, name in ipairs({ SELLER, OTHER }) do w:addBot(name, { class = "WARLOCK" }) end
	if setting ~= "default" then r.W.db.acceptSeller = true end
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r, r.W
end

-- the real Whisper button of the seller's row
local function whisper(w, r, name)
	w:chatFrom(name or SELLER, "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(3)
	local n = #w.whispers
	for _, row in ipairs(r.W.UI.state.screens.home.heardPool or {}) do
		if row:IsShown() and row.heardKey == r.W.Key(name or SELLER) then
			r:scrollIntoView(row.button)
			w:advance(1.5)
			r:clickOn(row.button)
			w:advance(1)
		end
	end
	eq(#w.whispers, n + 1, "whispered")
end

-- A player without a window invites the rider (what World:invite does for a client).
local function invite(w, r, name)
	local by = w:player(name) or (w:addBot(name, {}) and w:player(name))
	r.player.pendingInvite = by
	r.popups.PARTY_INVITE = { which = "PARTY_INVITE" }
	r:fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, false, "Player-1-x", false)
	w:advance(3)
end
local function joined(r) return r.player.group ~= nil end

-- The switch on the Riding page, clicked for real. Returns the control.
local function press(w, r)
	local UI = r.W.UI
	UI.OpenSettings("riding")
	w:advance(1)
	local ctl = UI.settings.controls.acceptSeller
	ok(ctl and r:scrollIntoView(ctl), "the switch is on the Riding page")
	r:clickOn(ctl)
	w:advance(1)
	UI.CloseSettings(true)
	w:advance(1)
	return ctl
end

test("seller invite: from the seller just whispered: accepted, and the game's box is closed", function()
	local w, r = world()
	whisper(w, r)
	invite(w, r, SELLER)
	ok(joined(r), "in the group")
	eq(r.acceptedGroup, 1, "accepted once")
	T.clean(w)
end)

test("seller invite: off on a fresh install; the player turns it on with the switch", function()
	local w, r, W = world("default")
	eq(W.DEFAULTS.acceptSeller, false, "the default is off")
	eq(W.db.acceptSeller, false, "off on a fresh install")
	eq(W.db.autoAccept, true, "while the driver's invite switch is on")
	whisper(w, r)
	invite(w, r, SELLER)
	ok(not joined(r), "off: the rider answers the box")
	eq(r.acceptedGroup or 0, 0, "AcceptGroup was not called")
	r.player.pendingInvite = nil
	w:advance(301) -- (the same player can be whispered again)
	eq(press(w, r).on, true, "switched on")
	eq(W.db.acceptSeller, true, "saved")
	whisper(w, r)
	invite(w, r, SELLER)
	ok(joined(r), "on: accepted")
	T.clean(w)
end)

-- Every function of Net/Heard.lua that runs while fn does.
local function heardCalls(fn)
	local n, hook, mask, count = 0, debug.gethook()
	debug.sethook(function()
		local i = debug.getinfo(2, "S")
		if i and i.source:gsub("\\", "/"):find("Net/Heard.lua", 1, true) then n = n + 1 end
	end, "c")
	local good, err = pcall(fn)
	debug.sethook(hook, mask, count)
	if not good then error(err, 0) end
	return n
end

test("seller invite: with the setting off not one line of it runs when an invite comes", function()
	for _, on in ipairs({ false, true }) do
		local w, r = world(not on and "default" or nil)
		whisper(w, r)
		local by = w:player(SELLER)
		r.player.pendingInvite = by
		local n = heardCalls(function()
			r:fire("PARTY_INVITE_REQUEST", SELLER, false, false, false, true, false, false, "Player-1-x", false)
		end)
		if on then ok(n > 0, "on: the measure sees it") else eq(n, 0, "off: nothing in Net.Heard runs") end
		T.clean(w)
	end
end)

test("seller invite: its own switch: the driver's auto-accept switch changes nothing here", function()
	local w, r, W = world()
	W.db.autoAccept = false
	whisper(w, r)
	invite(w, r, SELLER)
	ok(joined(r), "accepted with autoAccept off")
	T.clean(w)
end)

test("seller invite: \"Auto-accept my driver's invite\" stays the booked driver's alone", function()
	for _, case in ipairs({ { "Mia Runner", true, true }, { "Mia Runner", false, false }, { SELLER, true, false } }) do
		local w, r, W = world()
		W.db.autoAccept = case[2]
		whisper(w, r)
		w:addBot("Mia Runner", { class = "WARLOCK" })
		W.ride = { id = "t1", driver = "Mia Runner", addr = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000,
			state = "accepted", at = W.Now(), changed = W.Now(), from = "Ratchet" }
		invite(w, r, case[1])
		eq(joined(r), case[3], case[1] .. ", autoAccept " .. tostring(case[2]))
		T.clean(w)
	end
end)

test("seller invite: never from anyone else, a look-alike name included", function()
	for _, name in ipairs({ "Moe Stranger", "Dan Sellers", "Dan Sel", "Dan", "D\195\160n Seller", "Dan Se11er", OTHER }) do
		local w, r = world()
		whisper(w, r)
		invite(w, r, name)
		ok(not joined(r), name .. " is not the seller")
		T.clean(w)
	end
end)

test("seller invite: never without a whisper from Heard in chat", function()
	local w, r = world()
	whisper(w, r, OTHER) -- (so it listens)
	w:chatFrom(SELLER, "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(3)
	invite(w, r, SELLER)
	ok(not joined(r), "only heard, never whispered")
	T.clean(w)
end)

test("seller invite: for 5 minutes after the whisper, not longer", function()
	for _, case in ipairs({ { 280, true }, { 310, false } }) do
		local w, r = world()
		whisper(w, r)
		w:advance(case[1])
		invite(w, r, SELLER)
		eq(joined(r), case[2], case[1] .. " seconds later")
		T.clean(w)
	end
end)

test("seller invite: once per whisper: after leaving, a second invite is the rider's to answer", function()
	local w, r = world()
	whisper(w, r)
	invite(w, r, SELLER)
	ok(joined(r), "the first")
	w:leave(r.player.name)
	w:advance(2)
	invite(w, r, SELLER)
	ok(not joined(r), "the second is not accepted")
	T.clean(w)
end)

test("seller invite: never while the rider is in a group", function()
	local w, r = world()
	whisper(w, r)
	w:addBot("Pal Friend", {})
	w:join(w:player("Pal Friend"), r.player)
	w:advance(1)
	-- the fake game ignores AcceptGroup in a group, so the calls themselves are counted
	local calls, real = 0, r.env.AcceptGroup
	r.env.AcceptGroup = function(...) calls = calls + 1 return real(...) end
	invite(w, r, SELLER)
	eq(calls, 0, "AcceptGroup was not called")
	T.clean(w)
end)

test("seller invite: never while a Wuber ride or a booking is on", function()
	for _, case in ipairs({ "ride", "booking" }) do
		local w, r, W = world()
		whisper(w, r)
		if case == "ride" then
			W.ride = { id = "t1", driver = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000, state = "requesting",
				at = W.Now(), changed = W.Now(), from = "Ratchet" }
		else
			local real = W.Booking.State
			W.Booking.State = function() local s = real() s.active = true return s end -- stub: between two drivers asked, no ride yet
		end
		invite(w, r, SELLER)
		ok(not joined(r), "the " .. case .. " comes first")
		T.clean(w)
	end
end)

test("seller invite: never in combat or in an instance; after the fight a new invite is accepted", function()
	local w, r = world()
	whisper(w, r)
	w:enterCombat(r) w:advance(1)
	invite(w, r, SELLER)
	ok(not joined(r), "in combat")
	w:leaveCombat(r) w:advance(1)
	r.player.instance = true
	invite(w, r, SELLER)
	ok(not joined(r), "in an instance")
	r.player.instance = nil
	invite(w, r, SELLER)
	ok(joined(r), "outside again")
	T.clean(w)
end)

test("seller invite: never while the player is open as a driver or still has a rider", function()
	local w, r, W = world()
	local DR = W.Drive
	whisper(w, r)
	local ch = DR.char()
	ch.runner, ch.drive = true, true
	eq(DR.IsOpen(), true, "open")
	invite(w, r, SELLER)
	ok(not joined(r), "open as a driver")
	ch.runner, ch.drive = nil, false
	eq(DR.IsOpen(), false, "closed")
	local busy = DR.Busy
	DR.Busy = function() return true end -- stub: closed, but a rider is still on the way
	invite(w, r, SELLER)
	ok(not joined(r), "closed, with a rider on the way")
	DR.Busy = busy
	invite(w, r, SELLER)
	ok(joined(r), "not driving any more")
	T.clean(w)
end)

test("seller invite: turning the setting off ends a waiting one at once, and on again does not bring it back", function()
	local w, r, W = world()
	whisper(w, r)
	eq(press(w, r).on, false, "switched off")
	eq(W.db.acceptSeller, false, "saved")
	press(w, r)
	eq(W.db.acceptSeller, true, "on again")
	invite(w, r, SELLER)
	ok(not joined(r), "the whisper from before no longer counts")
	T.clean(w)
end)

test("seller invite: hiding the seller, or turning Heard in chat off, ends a waiting one at once", function()
	local ways = {
		row = function(W, key) W.Heard.Hide(key) end,
		player = function(W, key) W.HideDriver(key, true) W.HideDriver(key, false) end, -- (shown again: still over)
		hidden = function(W, key) W.db.hidden[key] = true end, -- (the crew offer's "Hide them" writes it without a word)
		block = function(W) W.db.heardSellers = false W.Fire("SETTINGS", "heardSellers") end,
	}
	for name, hide in pairs(ways) do
		local w, r, W = world()
		whisper(w, r)
		hide(W, W.Key(SELLER))
		invite(w, r, SELLER)
		ok(not joined(r), name)
		T.clean(w)
	end
end)
