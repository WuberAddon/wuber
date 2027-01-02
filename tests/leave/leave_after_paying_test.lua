-- Tests for 2.6.2 step 04a: leave-after-paying guards, Done-screen fallback button, and settings/starter-list words.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANITA = T.ANITA
local TESTCHAR = T.TESTCHAR

local function hasVisibleText(client, needle, plain)
	for _, obj in ipairs(client.widgets) do
		local s = T.S[obj]
		if s and s.otype == "FontString" and s.text and obj:IsVisible() then
			local t = s.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if plain then
				if t:find(needle, 1, true) then return true end
			else
				if t == needle then return true end
			end
		end
	end
	return false
end

local function makeRide(W, overrides)
	local t0 = W.Now()
	local r = {
		id = "LeaveTest1",
		state = "done",
		driver = ANITA,
		driverKey = "anita lift",
		addr = ANITA,
		dest = "Orgrimmar",
		price = 5000,
		paid = 5000,
		at = t0,
		changed = t0,
	}
	if overrides then
		for k, v in pairs(overrides) do r[k] = v end
	end
	return r
end

test("leave: AutoLeave defaults, paid and free rides, off switch, timeout, ended ride", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	-- on by default for a new character
	eq(r.W.db.autoLeave, true, "autoLeave is true by default for a new character")

	-- on by default for an old saved file (autoLeave nil)
	r.W.db.autoLeave = nil
	r.W.InitDB()
	eq(r.W.db.autoLeave, true, "autoLeave is repaired to true for an old saved file")

	-- off: never leaves
	w:group({ ANITA, TESTCHAR })
	r.W.db.autoLeave = false
	local rideOff = makeRide(r.W)
	r.W.ride = rideOff
	eq(r.W.AutoLeave(rideOff), false, "AutoLeave returns false when autoLeave is off")
	w:advance(5)
	ok(r.W.InGroup(), "rider stays in group when autoLeave is off")

	-- on: leaves 3s after a paid ride
	r.W.db.autoLeave = true
	local ridePaid = makeRide(r.W)
	r.W.ride = ridePaid
	eq(r.W.AutoLeave(ridePaid), true, "AutoLeave queues leave for paid ride")
	w:advance(2)
	ok(r.W.InGroup(), "still in group at 2s before 3s delay")
	w:advance(2)
	ok(not r.W.InGroup(), "left group after 3s on paid ride")
	eq(ridePaid.autoLeft, true, "autoLeft marked true on paid ride")

	-- on: leaves 3s after a free ride
	w:group({ ANITA, TESTCHAR })
	local rideFree = makeRide(r.W, { id = "LeaveTestFree", price = 0, paid = 0 })
	r.W.ride = rideFree
	eq(r.W.AutoLeave(rideFree), true, "AutoLeave queues leave for free ride")
	w:advance(4)
	ok(not r.W.InGroup(), "left group after 3s on free ride")
	eq(rideFree.autoLeft, true, "autoLeft marked true on free ride")

	-- not after a timeout
	w:group({ ANITA, TESTCHAR })
	local rideTimeout = makeRide(r.W, { id = "LeaveTestTO", doneByTimeout = true })
	r.W.ride = rideTimeout
	eq(r.W.AutoLeave(rideTimeout), false, "AutoLeave returns false after timeout")
	w:advance(4)
	ok(r.W.InGroup(), "stays in group after timeout")

	-- not after an ended ride
	local rideEnded = makeRide(r.W, { id = "LeaveTestEnd", endedBy = "driver" })
	r.W.ride = rideEnded
	eq(r.W.AutoLeave(rideEnded), false, "AutoLeave returns false after ended ride")
	w:advance(4)
	ok(r.W.InGroup(), "stays in group after ended ride")

	T.clean(w)
end)

test("leave: AutoLeave waits for combat, skips pre-existing group, skips if new ride started", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	-- waits for combat to end
	w:group({ ANITA, TESTCHAR })
	w:enterCombat(r)
	local rideCombat = makeRide(r.W, { id = "LeaveCombat" })
	r.W.ride = rideCombat
	eq(r.W.AutoLeave(rideCombat), true, "AutoLeave queues during combat")
	w:advance(4)
	ok(r.W.InGroup(), "still in group while in combat")
	w:leaveCombat(r)
	w:advance(1)
	ok(not r.W.InGroup(), "leaves group once combat ends")

	-- never from a group the rider was in before booking (wasGrouped)
	w:group({ ANITA, TESTCHAR })
	local rideWasGrouped = makeRide(r.W, { id = "LeaveWasGrouped", wasGrouped = true })
	r.W.ride = rideWasGrouped
	eq(r.W.AutoLeave(rideWasGrouped), false, "AutoLeave returns false when wasGrouped is true")
	w:advance(4)
	ok(r.W.InGroup(), "stays in pre-existing group when wasGrouped is true")

	-- never from a group with an origGroup member still present
	local rideOrig = makeRide(r.W, { id = "LeaveOrig", origGroup = { ["anita lift"] = true } })
	r.W.ride = rideOrig
	eq(r.W.AutoLeave(rideOrig), true, "AutoLeave queues and checks origGroup at fire time")
	w:advance(4)
	ok(r.W.InGroup(), "stays in group when an origGroup member is still present")

	-- never if a new ride started
	local rideOld = makeRide(r.W, { id = "LeaveOld" })
	r.W.ride = rideOld
	eq(r.W.AutoLeave(rideOld), true, "AutoLeave queues for old ride")
	r.W.ride = makeRide(r.W, { id = "LeaveNew", state = "requested" })
	w:advance(4)
	ok(r.W.InGroup(), "does not leave group if a new ride has started")

	T.clean(w)
end)

test("leave: Done screen Leave group fallback button when leave is blocked", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	w:group({ ANITA, TESTCHAR })
	r.W.ride = makeRide(r.W, { id = "LeaveBtnTest" })
	r.W.UI.Show("done")
	ok(not hasVisibleText(r, "Leave group"), "Leave group button hidden when leave is not blocked")

	-- blocked + autoLeave off -> hidden
	r.W.db.blockedBuild = { [r.W.Build()] = { leave = true } }
	r.W.db.autoLeave = false
	r.W.UI.RefreshNow()
	ok(not hasVisibleText(r, "Leave group"), "Leave group button hidden when autoLeave is off")

	-- blocked + autoLeave on + unpaid -> hidden
	r.W.db.autoLeave = true
	r.W.ride = makeRide(r.W, { id = "LeaveBtnUnpaid", unpaid = true, paid = 0 })
	r.W.UI.RefreshNow()
	ok(not hasVisibleText(r, "Leave group"), "Leave group button hidden on unpaid Done screen")

	-- blocked + autoLeave on + paid + in a non-driver group -> hidden
	local other = T.rider(w, "StrayLeader", { spot = "Orgrimmar" })
	T.settle(w)
	w:group({ "StrayLeader", TESTCHAR })
	r.W.ride = makeRide(r.W, { id = "LeaveBtnOtherGroup" })
	r.W.UI.RefreshNow()
	w:advance(0.5)
	ok(not hasVisibleText(r, "Leave group"), "Leave group button hidden when rider is in a non-driver group")

	-- blocked + autoLeave on + paid -> shown, and clicking it leaves the group
	w:group({ ANITA, TESTCHAR })
	r.W.ride = makeRide(r.W, { id = "LeaveBtnPaid" })
	r.W.UI.RefreshNow()
	w:advance(0.5)
	ok(hasVisibleText(r, "Leave group"), "Leave group button shown after payment when leave is blocked and option is on")
	r:clickText("Leave group")
	ok(not r.W.InGroup(), "clicking Leave group on Done screen leaves the group")

	T.clean(w)
end)

test("leave: Settings row and starter list consent words", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)

	d.W.UI.OpenSettings("riding")
	ok(hasVisibleText(d, "Leave the driver's group after I pay"), "Settings shows new leave option label")
	ok(hasVisibleText(d, "A few seconds after your payment has gone through."), "Settings shows new leave option hint")

	d.W.UI.OpenSettings("driving")
	-- (4.2.1) there is no next release: the row says what the switch does, and promises none
	ok(hasVisibleText(d, "So new riders can find you."), "Starter list hint says what the switch is for")
	ok(not hasVisibleText(d, "next Wuber release", true), "no line of the page promises a next release")

	local st = d.W.UI.settings
	local starterTip, seenBody
	for _, entry in ipairs(st and st.index or {}) do
		if entry.label == "List me in Wuber's starter list" then starterTip = entry.tip end
		if entry.label == "What riders see about you" then seenBody = entry.tip end
	end
	ok(starterTip and starterTip:find("New Wuber users start with a short list of drivers to ask. On: you can be on it", 1, true) == 1, "Starter list tooltip starts with what the list is")
	ok(starterTip and starterTip:find("Off: you are never put on it; a Wuber release that is already out keeps the names in its list.", 1, true), "Starter list tooltip says what Off does, and what it can't take back")
	local RowsMod = d.W.Mod("UI.Settings.Rows")
	local seenText = seenBody or (RowsMod and RowsMod.LISTWORDS and RowsMod.LISTWORDS.seenText)
	ok(seenText and seenText:find("your note, and which Wuber version you use. While you are closed", 1, true), "What riders see about you ends its list with the Wuber version")
	for what, words in pairs({ tooltip = starterTip or "", seen = seenText or "" }) do
		ok(not words:find("next release", 1, true) and not words:find("next Wuber release", 1, true) and not words:find("the one after", 1, true),
			"the " .. what .. " text promises no next release")
	end

	T.clean(w)
end)
