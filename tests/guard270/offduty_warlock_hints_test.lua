-- Guard tests for 2.6.5: Riders-waiting hints and pinned-wish notes for off-duty Warlocks.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function seedBountyDemand(lock, place, senders)
	lock.W.bounties = lock.W.bounties or {}
	lock.W.bounties[place] = {}
	for _, s in ipairs(senders) do
		lock.W.bounties[place][s] = { at = lock.W.Time and lock.W.Time() or 100 }
	end
	lock.W.Bounty = lock.W.Bounty or {}
	lock.W.Bounty.Demand = function()
		return { { place = place, riders = #senders } }
	end
end

test("guard270: off-duty Warlock sees riders-waiting hint when two or more riders wait at an unserved place", function()
	local w = T.newWorld()
	local lock = T.driver(w, T.ANITA) -- Warlock, off-duty (not open)
	T.settle(w)
	eq(lock.W.Drive.IsOpen(), false, "setup: Warlock is off-duty")

	-- Ensure ridersWaiting is enabled (default) and no driver is open at Ratchet
	lock.W.db.ridersWaiting = true
	seedBountyDemand(lock, "Ratchet", { "riderone", "ridertwo" })

	local toasts = {}
	local origToast = lock.W.UI.Toast
	lock.W.UI.Toast = function(text, kind, fn, dur, btns)
		toasts[#toasts + 1] = { text = text, kind = kind, btns = btns }
		return origToast(text, kind, fn, dur, btns)
	end

	lock.W.Fire("BOUNTY", "demand")
	local DM = lock.W.Mod("UI.Driver.Demand")
	ok(type(DM) == "table" and type(DM.ridersLooking) == "function", "UI.Driver.Demand exposes ridersLooking")
	local info = DM.ridersLooking()
	ok(info ~= nil and info.total >= 2, "ridersLooking reports 2+ waiting riders when nobody is open there")
	ok(#toasts >= 1, "a quiet riders-waiting toast is shown to the off-duty Warlock")
	T.clean(w)
end)

test("guard270: off-duty Warlock gets no riders-waiting hint when ridersWaiting is off or a driver is open there", function()
	local w = T.newWorld()
	local lock = T.driver(w, T.ANITA)
	T.settle(w)

	seedBountyDemand(lock, "Ratchet", { "riderone", "ridertwo" })
	local DM = lock.W.Mod("UI.Driver.Demand")
	ok(DM.ridersLooking() ~= nil, "setup: hint is active with setting on and no driver open")

	-- Turn off ridersWaiting in Settings
	lock.W.db.ridersWaiting = false
	eq(DM.ridersLooking(), nil, "ridersLooking returns nil when ridersWaiting setting is off")

	-- Re-enable setting, but put an open driver at Ratchet
	lock.W.db.ridersWaiting = true
	local other = T.driver(w, T.ANA, { spot = "Ratchet" })
	T.goOnline(other)
	T.settle(w)
	w:advance(3)
	eq(DM.ridersLooking(), nil, "ridersLooking returns nil when another driver is already open at Ratchet")
	T.clean(w)
end)

test("guard270: off-duty Warlock with a full crew gets a pinned-wish note with Open my shift when two riders wish for the same place", function()
	local w = T.newWorld()
	local lock = T.driver(w, T.ANITA)
	local h1 = T.rider(w, T.ANA)
	local h2 = T.rider(w, T.BEA)
	T.settle(w)

	-- Form a full crew (Warlock + 2 helpers) in group, still off-duty
	w:group(lock, h1, h2)
	w:advance(2)
	eq(lock.W.Drive.IsOpen(), false, "setup: Warlock is off-duty")
	eq(lock.W.Drive.CrewShort(), false, "setup: Warlock has a full crew")

	seedBountyDemand(lock, "Gadgetzan", { "riderone", "ridertwo" })

	local wishToast = nil
	local origToast = lock.W.UI.Toast
	lock.W.UI.Toast = function(text, kind, fn, dur, btns)
		if kind == "ask" then wishToast = { text = text, btns = btns } end
		return origToast(text, kind, fn, dur, btns)
	end

	lock.W.Fire("BOUNTY", "demand")
	ok(wishToast ~= nil, "pinned-wish toast fires for off-duty Warlock with a full crew")
	ok(tostring(wishToast.text):find("Gadgetzan", 1, true) ~= nil, "wish toast names the wished place")
	ok(type(wishToast.btns) == "table" and wishToast.btns.label == lock.W.L["Open my shift"],
		"wish toast carries the Open my shift action button")
	T.clean(w)
end)
