-- Proof tests for 2.6.2 step 03b: Last ride switch and the word that ends a shift, selling and raid.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(opts)
	opts = opts or {}
	local w = H.NewWorld({ restricted = true })
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = opts.saved })
	w:advance(15)
	local DR = a.W.Drive
	if opts.maxGroup then DR.opts().maxGroup = opts.maxGroup end
	ok(DR.SetOpen(true), "driver opened")
	w:advance(3)
	return w, a, DR
end

local function addGroupBots(w, a, names, away) -- (away: one who still waits for the summon in another town)
	local groupNames = { a.player.name }
	for _, n in ipairs(names) do
		w:addBot(n, { spot = n == away and "Orgrimmar" or SPOT })
		groupNames[#groupNames + 1] = n
	end
	w:group(groupNames)
	w:advance(1)
end

local function addRider(DR, name, state, extra)
	local k = key(name)
	local now = DR.W and DR.W.Now() or 100
	local c = {
		key = k, name = name, state = state, order = extra and extra.order or 1,
		at = now, price = 5000, paid = (state == "done" or state == "paid") and 5000 or 0,
		paidAt = extra and extra.paidAt, doneAt = extra and extra.doneAt,
		thanked = extra and extra.thanked, gone = extra and extra.gone,
		station = SPOT,
	}
	DR.customers[k] = c
	return c
end

test("last ride: the question before raid summons (3.0.3: Stop asks nothing) has Last ride, Cancel, Yes; each button works and finished riders are ignored", function()
	local w, a, DR = makeDriver()
	local D = a.W.Driver
	addGroupBots(w, a, { "Bob Two", "Cal Three" }, "Bob Two")
	addRider(DR, "Bob Two", "joined", { order = 1 })
	-- Paid rider still in group (not gone) must NOT count as unfinished
	addRider(DR, "Cal Three", "paid", { order = 2, paidAt = a.W.Now() - 5, gone = false })

	D.SetMode("raid")
	w:advance(1)
	local dlg = a.env.StaticPopupDialogs and a.env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
	local shown = a.env.StaticPopup_FindVisible and a.env.StaticPopup_FindVisible("WUBER_CLOSE_RIDERS")
	ok(dlg and shown, "the question is shown for 1 unfinished rider")
	eq(dlg and dlg.text, "1 rider is still with you. Stop anyway?", "only unfinished rider counted")
	eq(dlg and dlg.button1, "Last ride", "button1 is Last ride")
	eq(dlg and dlg.button2, "Cancel", "button2 is Cancel")
	eq(dlg and dlg.button3, "Yes", "button3 is Yes")

	-- Cancel keeps open and does not start Last ride
	a.env.StaticPopup_Hide("WUBER_CLOSE_RIDERS")
	dlg.OnCancel()
	w:advance(1)
	ok(DR.IsOpen(), "Cancel keeps driver open")
	eq(DR.LastRide(), false, "Cancel does not start Last ride")

	-- Last ride keeps open and turns Last ride on
	D.SetMode("raid")
	w:advance(1)
	dlg = a.env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
	a.env.StaticPopup_Hide("WUBER_CLOSE_RIDERS")
	dlg.OnAccept()
	w:advance(1)
	ok(DR.IsOpen(), "Last ride keeps driver open")
	eq(DR.LastRide(), true, "Last ride is active")

	-- Yes (OnAlt) closes and goes over
	D.SetMode("raid")
	w:advance(1)
	dlg = a.env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
	a.env.StaticPopup_Hide("WUBER_CLOSE_RIDERS")
	dlg.OnAlt()
	w:advance(1)
	ok(not DR.IsOpen(), "Yes closes at once")
	eq(DR.LastRide(), false, "closing clears Last ride")
	T.clean(w)
end)

test("last ride: refuses whisper, public, relay, and app request (declined busy); beacon is busy; manual and existing queue work", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = SPOT })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(a)
	local DR = a.W.Drive
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.opts().autoReply = true

	-- Open rider confirm before Last ride so the rider can click Request
	r.W.UI.Show("confirm", "anita lift")
	w:advance(2.5)

	-- Queue one rider before Last ride
	local bob = addRider(DR, "Bob Two", "queued", { order = 1 })
	ok(DR.SetLastRide(true), "Last ride enabled")

	-- Beacon says busy
	local beacon = DR.NetBeacon()
	ok(beacon and beacon.state == "busy", "beacon state is busy: " .. tostring(beacon and beacon.state))

	-- Whisper request refused, and CanReply refuses without sending
	w:addBot("Whisp Rider", { spot = "Ratchet", acceptsInvites = true })
	local can, why = DR.CanReply("Whisp Rider-TestRealm", false, true)
	eq(can, false, "CanReply refuses during Last ride")
	eq(DR.Request("Whisp Rider", "whisper", "summon"), nil, "whisper DR.Request refused")

	-- Public request refused
	eq(DR.Request("Whisp Rider", "public", "wtb summon uc"), nil, "public DR.Request refused")

	-- Crew relay refused
	eq(DR.Request("Whisp Rider", "relay", "summon"), nil, "relay DR.Request refused")

	-- Wuber app request declined with busy
	local declinedReason
	local origDecline = a.W.DeclineRequest
	a.W.DeclineRequest = function(id, reason, buyer)
		declinedReason = reason
		return origDecline(id, reason, buyer)
	end
	r:clickText("^Summon me", { pattern = true })
	w:advance(3)
	eq(declinedReason, "busy", "app request declined as busy")
	eq(DR.customers[key(T.TESTCHAR)], nil, "app rider not queued")

	-- Manual add still works
	local man = DR.Request("Man Rider", "manual", "summon")
	ok(type(man) == "table" and man.state == "queued", "manual request allowed during Last ride")

	-- Existing queued rider is still served (stays queued or was invited)
	ok(bob.state == "queued" or bob.state == "invited", "existing queued rider stays served: " .. tostring(bob.state))
	T.clean(w)
end)

test("last ride: closes itself with Shift complete when last unfinished rider finishes; /reload keeps it up to 2h", function()
	local w, a, DR = makeDriver()
	DR.opts().kickNow = false -- ("When full": who is thanked stays in the group; with the default they leave first: tests/v3_remove_now)
	addGroupBots(w, a, { "Paid One", "Arrived Two" })
	-- Paid rider already in group, plus one arrived (unpaid) rider
	local paidR = addRider(DR, "Paid One", "paid", { order = 1, paidAt = a.W.Now() - 10, gone = false })
	local arrivedR = addRider(DR, "Arrived Two", "arrived", { order = 2 })
	-- Record a ride in Log so Shift complete card has a shift to show
	DR.session.rides = 1
	DR.session.copper = 5000

	ok(DR.SetLastRide(true), "Last ride enabled with 1 unfinished rider")
	eq(DR.LastRide(), true, "still open while arrived rider has not paid")
	ok(DR.IsOpen(), "still open")

	-- Reload keeps Last ride
	a = w:reload(a)
	w:advance(5)
	DR = a.W.Drive
	eq(DR.LastRide(), true, "/reload keeps Last ride")

	-- Advance 2h+1s -> Last ride expires
	local origTime = a.env.time
	local baseT = origTime()
	a.env.time = function() return baseT + 7201 end
	eq(DR.LastRide(), false, "Last ride drops after 2 hours")
	a.env.time = origTime

	-- Re-enable Last ride, then finish the arrived rider -> closes by itself and shows Shift complete
	addGroupBots(w, a, { "Paid One", "Arrived Two" })
	addRider(DR, "Paid One", "paid", { order = 1, paidAt = a.W.Now() - 10, gone = false, thanked = true })
	local r2 = addRider(DR, "Arrived Two", "arrived", { order = 2 })
	DR.LogRide(5000, ANA, "Arrived Two", 5000)
	T.openDrive(a)
	ok(DR.SetLastRide(true), "Last ride re-enabled")
	DR.SetState(r2, "paid")
	w:advance(1)
	ok(DR.IsOpen(), "(#920) still open: the last rider's thank-you is owed")
	DR.MarkSent(r2, "thanks")
	w:advance(1)
	ok(not DR.IsOpen(), "shift closed by itself when last unfinished rider paid and was thanked")
	eq(DR.LastRide(), false, "Last ride cleared on close")
	local sh = a.W.Driver.ui and a.W.Driver.ui.sheets and a.W.Driver.ui.sheets.shift
	ok(a.W.Driver.lastShift ~= nil and sh and sh.frame and sh.frame.open, "Shift complete card shown via W.Driver.SetOnline")
	T.clean(w)
end)

test("last ride: Draw status strip shows 'Last ride: N riders to go'", function()
	local w, a, DR = makeDriver()
	addRider(DR, "Bob Two", "joined", { order = 1 })
	addRider(DR, "Cal Three", "arrived", { order = 2 })
	addRider(DR, "Dan Four", "paid", { order = 3, gone = false })
	ok(DR.SetLastRide(true), "Last ride enabled")
	a.W.UI.ShowDrive("console")
	w:advance(1)
	local found = false
	for _, t in ipairs(a:visibleTexts()) do
		if tostring(t):find("Last ride: 2 riders to go", 1, true) then
			found = true
			break
		end
	end
	ok(found, "status strip shows 'Last ride: 2 riders to go'")
	T.clean(w)
end)

test("last ride: the button under the big one reads Stop driving in selling mode and Stop in raid mode, in nine languages", function()
	local locales = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
	for _, loc in ipairs(locales) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = SPOT, locale = loc })
		w:advance(15)
		local W, DR = a.W, a.W.Drive
		W.Char().wizard = true
		local closeWord, stopWord = W.L["Stop driving"], W.L["Stop"] -- (3.0.0: as on the small driver window)
		-- Selling mode open
		DR.SetMode("sell")
		DR.SetOpen(true)
		T.openDrive(a)
		W.UI.ShowDrive("console")
		w:advance(1)
		W.Driver.RefreshNow()
		local v = a.W.Driver.ui and a.W.Driver.ui.console
		local sellLabel = v and v.open and v.open.label and v.open.label:GetText()
		eq(sellLabel, closeWord, loc .. " sell mode button reads Stop driving")

		-- Raid mode open
		DR.SetOpen(false)
		addGroupBots(w, a, { "Bob Two" })
		a.player.inRaid = true
		local bob = w:player("Bob Two")
		if bob then bob.inRaid = true end
		DR.SetMode("raid")
		ok(DR.SetOpen(true), loc .. " raid mode opened")
		W.Driver.RefreshNow()
		w:advance(1)
		local raidLabel = v and v.open and v.open.label and v.open.label:GetText()
		eq(raidLabel, stopWord, loc .. " raid mode button reads Stop")
		T.clean(w)
	end
end)
