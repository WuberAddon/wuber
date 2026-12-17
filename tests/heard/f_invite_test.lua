-- The whispered seller's group invite is accepted for the rider (Net.Heard, setting autoAccept): from that player only, for 5 minutes,
-- once per whisper, never in a group. Loaded by tests/run.lua with its helper table T.
-- Run: lua5.1 tests/run.lua --files=heard/f_invite_test
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SELLER = "Dan Seller"

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	w:addBot(SELLER, { class = "WARLOCK" })
	eq(r.W.db.autoAccept, true, "the switch is on by default")
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r, r.W
end

-- the real Whisper button of the seller's row
local function whisper(w, r)
	w:chatFrom(SELLER, "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(3)
	local n = #w.whispers
	for _, row in ipairs(r.W.UI.state.screens.home.heardPool or {}) do
		if row:IsShown() and row.heardKey == r.W.Key(SELLER) then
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

test("seller invite: from the seller just whispered: accepted, and the game's box is closed", function()
	local w, r = world()
	whisper(w, r)
	invite(w, r, SELLER)
	ok(joined(r), "in the group")
	eq(r.acceptedGroup, 1, "accepted once")
	T.clean(w)
end)

test("seller invite: never from anyone else, a look-alike name included", function()
	for _, name in ipairs({ "Moe Stranger", "Dan Sellers", "Dan Sel", "Dan", "D\195\160n Seller", "Dan Se11er" }) do
		local w, r = world()
		whisper(w, r)
		invite(w, r, name)
		ok(not joined(r), name .. " is not the seller")
		T.clean(w)
	end
end)

test("seller invite: never without a whisper from Heard in chat", function()
	local w, r = world()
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

test("seller invite: not with the auto-accept switch off", function()
	local w, r, W = world()
	W.db.autoAccept = false
	whisper(w, r)
	invite(w, r, SELLER)
	ok(not joined(r), "the rider answers the box")
	T.clean(w)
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

test("seller invite: never while a Wuber ride is on", function()
	local w, r, W = world()
	whisper(w, r)
	W.ride = { id = "t1", driver = "Mia Runner", driverKey = "mia runner", dest = "Orgrimmar", price = 5000, state = "requesting",
		at = W.Now(), changed = W.Now(), from = "Ratchet" }
	invite(w, r, SELLER)
	ok(not joined(r), "the ride comes first")
	T.clean(w)
end)
