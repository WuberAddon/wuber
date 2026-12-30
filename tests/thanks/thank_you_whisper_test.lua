-- Step 04b: Riders thank their driver by whisper in their own words (on by default).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupRide(w, opts)
	opts = opts or {}
	local dname = opts.driver or "Dan Driver"
	local d = T.driver(w, dname, { spot = "Orgrimmar", price = opts.price ~= nil and opts.price or 5000 })
	local r = T.rider(w, opts.rider or "Rita Rider")
	T.settle(w)
	r.player.zone = "Orgrimmar"
	local dkey = dname:lower()
	r.W.drivers[dkey] = {
		key = dkey, name = dname, addr = dname, spot = "Orgrimmar",
		price = opts.price ~= nil and opts.price or 5000, state = "open", seen = r.W.Now(), online = true,
	}
	ok(r.W.RequestRide(dkey) ~= nil, "ride requested")
	w:advance(0.5)
	d.env.C_PartyInfo.InviteUnit(opts.rider or "Rita Rider")
	w:advance(1)
	if not r.W.InGroup() then w:group({ d.player.name, r.player.name }) end
	if r.W.ride then
		r.W.ride.state = "arrived"
		r.W.ride.arrivedAt = r.W.Now()
	end
	return d, r
end

local function completeTrade(w, r, d, copper)
	ok(w:openTrade(r, d), "trade opened")
	w:tradeMoney(r, copper)
	w:tradeAccept(r)
	w:tradeAccept(d)
	w:advance(0.6)
end

test("thank-you 1: defaults are on and ready-made message", function()
	local w = T.newWorld()
	local r = T.rider(w, "Rita Rider")
	eq(r.W.db.thankWhisper, true, "thankWhisper defaults to on")
	eq(r.W.db.thankText, "Thank you, {driver}! o/", "thankText defaults to ready-made message")
	eq(r.W.THANK_GAP, 600, "W.THANK_GAP is 600")
	eq(r.W.THANK_PER_HOUR, 6, "W.THANK_PER_HOUR is 6")
	T.clean(w)
end)

test("thank-you 2: paid ride whispers driver before leaving group; free ride also whispers", function()
	local w = T.newWorld()
	local d, r = setupRide(w, { driver = "Dan-Stormrage", rider = "Rita Rider", price = 5000 })
	local order = {}
	local origSend = r.env.C_ChatInfo.SendChatMessage
	r.env.C_ChatInfo.SendChatMessage = function(msg, chatType, lang, target)
		if chatType == "WHISPER" and msg:find("Thank you", 1, true) then
			order[#order + 1] = "whisper:" .. tostring(r.W.InGroup())
		end
		return origSend(msg, chatType, lang, target)
	end
	local origLeave = r.env.C_PartyInfo.LeaveParty
	r.env.C_PartyInfo.LeaveParty = function()
		order[#order + 1] = "leave"
		return origLeave()
	end

	completeTrade(w, r, d, 5000)
	local whispers = w:whispersTo("Dan-Stormrage")
	local found = 0
	for _, m in ipairs(whispers) do
		if m.text == "Thank you, Dan! o/" then found = found + 1 end
	end
	eq(found, 1, "exactly one thank-you whisper with {driver} without realm")
	w:advance(4)
	eq(order[1], "whisper:true", "whisper sent while still in group")
	eq(order[2], "leave", "leave happened after whisper")
	eq(r.W.ride.thankSent, true, "thankSent marked on ride")
	T.clean(w)

	-- Free ride (price 0)
	local w2 = T.newWorld()
	local _, r2 = setupRide(w2, { driver = "Free Lock", rider = "Rita Rider", price = 0 })
	r2.player.zone = "Orgrimmar"
	r2.W.ride.dest = "Orgrimmar"
	r2.W.ride.destWire = "Orgrimmar"
	r2.W.ride.state = "summoning"
	r2.W.ride.summonAccepted = true
	r2.W.CheckArrival()
	w2:advance(1)
	local freeWhispers = w2:whispersTo("Free Lock")
	local freeFound = 0
	for _, m in ipairs(freeWhispers) do
		if m.text == "Thank you, Free Lock! o/" then freeFound = freeFound + 1 end
	end
	eq(freeFound, 1, "free ride sends one thank-you whisper")
	T.clean(w2)
end)

test("thank-you 3: never on timeout, cancel, unpaid ride, switch off, or empty text", function()
	-- Switch off
	local w1 = T.newWorld()
	local d1, r1 = setupRide(w1)
	r1.W.db.thankWhisper = false
	completeTrade(w1, r1, d1, 5000)
	w1:advance(4)
	local sent1 = 0
	for _, m in ipairs(w1:whispersTo("Dan Driver")) do
		if m.text:find("Thank you", 1, true) then sent1 = sent1 + 1 end
	end
	eq(sent1, 0, "no whisper when thankWhisper is false")
	T.clean(w1)

	-- Empty text
	local w2 = T.newWorld()
	local d2, r2 = setupRide(w2)
	r2.W.db.thankText = ""
	completeTrade(w2, r2, d2, 5000)
	w2:advance(4)
	local sent2 = 0
	for _, m in ipairs(w2:whispersTo("Dan Driver")) do
		if m.text:find("Thank", 1, true) then sent2 = sent2 + 1 end
	end
	eq(sent2, 0, "no whisper when thankText is empty")
	T.clean(w2)

	-- Unpaid ride (EndRide)
	local w3 = T.newWorld()
	local _, r3 = setupRide(w3)
	r3.W.EndRide("rider")
	w3:advance(4)
	local sent3 = 0
	for _, m in ipairs(w3:whispersTo("Dan Driver")) do
		if m.text:find("Thank", 1, true) then sent3 = sent3 + 1 end
	end
	eq(sent3, 0, "no whisper on unpaid EndRide")
	T.clean(w3)

	-- Timeout (doneByTimeout)
	local w4 = T.newWorld()
	local _, r4 = setupRide(w4)
	r4.W.ride.doneByTimeout = true
	r4.W.ride.paid = 5000
	r4.W.ThankDriver(r4.W.ride)
	local sent4 = 0
	for _, m in ipairs(w4:whispersTo("Dan Driver")) do
		if m.text:find("Thank", 1, true) then sent4 = sent4 + 1 end
	end
	eq(sent4, 0, "no whisper when doneByTimeout")
	T.clean(w4)
end)

test("thank-you 4: waits out combat; skips instance, raid, blocked chat, offline driver; never twice across reload", function()
	-- Combat wait
	local w1 = T.newWorld()
	local d1, r1 = setupRide(w1)
	r1.player.combat = true
	completeTrade(w1, r1, d1, 5000)
	local during = 0
	for _, m in ipairs(w1:whispersTo("Dan Driver")) do
		if m.text:find("Thank you", 1, true) then during = during + 1 end
	end
	eq(during, 0, "not sent during combat")
	r1.player.combat = false
	r1:fire("PLAYER_REGEN_ENABLED")
	local after = 0
	for _, m in ipairs(w1:whispersTo("Dan Driver")) do
		if m.text:find("Thank you", 1, true) then after = after + 1 end
	end
	eq(after, 1, "sent once combat ends")
	T.clean(w1)

	-- Instance & Raid
	local w2 = T.newWorld()
	local d2, r2 = setupRide(w2)
	r2.env.IsInInstance = function() return true end
	completeTrade(w2, r2, d2, 5000)
	eq(#w2:whispersTo("Dan Driver"), 0, "no whisper in instance")
	T.clean(w2)

	local w3 = T.newWorld()
	local d3, r3 = setupRide(w3)
	r3.env.IsInRaid = function() return true end
	completeTrade(w3, r3, d3, 5000)
	eq(#w3:whispersTo("Dan Driver"), 0, "no whisper in raid")
	T.clean(w3)

	-- Blocked chat
	local w4 = T.newWorld()
	local d4, r4 = setupRide(w4)
	r4.W.db.blockedBuild[r4.W.Build()] = { chat = true }
	completeTrade(w4, r4, d4, 5000)
	eq(#w4:whispersTo("Dan Driver"), 0, "no whisper when chat is blocked")
	T.clean(w4)

	-- Offline driver
	local w5 = T.newWorld()
	local d5, r5 = setupRide(w5)
	d5.player.online = false
	completeTrade(w5, r5, d5, 5000)
	eq(#w5:whispersTo("Dan Driver"), 0, "no whisper when driver is offline")
	T.clean(w5)

	-- Reload does not send twice
	local w6 = T.newWorld()
	local d6, r6 = setupRide(w6)
	completeTrade(w6, r6, d6, 5000)
	eq(r6.W.ride.thankSent, true, "thankSent set")
	eq(r6.W.db.ride.thankSent, true, "thankSent persisted in W.db.ride")
	local r6b = w6:reload(r6)
	eq(r6b.W.ride.thankSent, true, "thankSent restored after reload")
	eq(r6b.W.ThankDriver(r6b.W.ride), false, "ThankDriver refuses after reload when already thanked")
	T.clean(w6)
end)

test("thank-you 5: sanitization, 255-byte limit, and driver-side request word guard", function()
	local w = T.newWorld()
	local r = T.rider(w, "Rita Rider")
	local W = r.W

	-- Sanitization: pipes, control chars, line breaks, leading slash
	local valid, clean = W.ValidateThankText("/say |cffff0000Thanks!\r\n|r")
	eq(valid, true, "sanitized text is valid")
	eq(clean, "say cffff0000Thanks!r", "pipe, newline, control chars, leading slash removed")

	-- 255 byte limit (UTF-8 Cyrillic = 2 bytes per char; 130 chars = 260 bytes > 255)
	local longCyrillic = string.rep("\208\176", 130)
	local okLong, whyLong = W.ValidateThankText(longCyrillic)
	eq(okLong, false, "over 255 bytes refused")
	ok(type(whyLong) == "string" and #whyLong > 0, "refusal gives a reason")

	-- Request words refused
	for _, bad in ipairs({ "Thanks for the summon!", "inv me again", "great ride!", "best taxi ever" }) do
		local okBad, whyBad = W.ValidateThankText(bad)
		eq(okBad, false, "'" .. bad .. "' refused")
		eq(whyBad, "A driver's Wuber would read this as a new request. Try other words.", "exact reason shown")
	end

	-- Default message passes driver-side reader
	local DR = W.Drive
	eq(DR.Classify("Thank you, Dan! o/"), "other", "default message with driver name is not a request")

	-- Rate limits: W.THANK_GAP and W.THANK_PER_HOUR
	for i = 1, 7 do
		local dname = "Driver" .. i
		local ride = { id = "r" .. i, driver = dname, addr = dname, driverKey = dname:lower(), paid = 5000, state = "done" }
		local sent = W.ThankDriver(ride)
		if i <= 6 then
			eq(sent, true, "driver " .. i .. " within hourly cap")
		else
			eq(sent, false, "driver 7 blocked by THANK_PER_HOUR = 6")
		end
	end

	-- Same driver is not thanked twice within W.THANK_GAP (600s)
	local repeatRide1 = { id = "r_same_1", driver = "SameDriver", addr = "SameDriver", driverKey = "samedriver", paid = 5000, state = "done" }
	local repeatRide2 = { id = "r_same_2", driver = "SameDriver", addr = "SameDriver", driverKey = "samedriver", paid = 5000, state = "done" }
	w:advance(3700)
	eq(W.ThankDriver(repeatRide1), true, "same driver thanked the first time")
	w:advance(W.THANK_GAP - 1)
	eq(W.ThankDriver(repeatRide2), false, "same driver not thanked twice within W.THANK_GAP")
	w:advance(2)
	eq(W.ThankDriver(repeatRide2), true, "same driver thanked again after W.THANK_GAP")
	T.clean(w)
end)

test("thank-you 6: Settings UI box (empty: none is sent), validation, Reset, and What Wuber sends", function()
	local w = T.newWorld()
	local r = T.rider(w, "Rita Rider")
	r.W.db.advanced = true
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.OpenSettings("riding")
	w:advance(0.5)
	local st = r.W.UI.settings
	eq(st.controls.thankWhisper, nil, "no switch beside it (3.0.0)")
	ok(st.controls.thankText ~= nil, "thankText box exists")
	ok(st.controls.thankReset ~= nil, "thankReset button exists")

	local function typeAndCommit(f, text)
		local eb = f.edit
		eb:GetScript("OnEditFocusGained")(eb)
		eb:SetText(text)
		eb:GetScript("OnEditFocusLost")(eb)
	end

	-- Invalid text in box is not saved
	typeAndCommit(st.controls.thankText, "Thanks for the summon!")
	eq(r.W.db.thankText, "Thank you, {driver}! o/", "request word not saved")

	-- Valid text in box is saved
	typeAndCommit(st.controls.thankText, "Cheers, {driver}!")
	eq(r.W.db.thankText, "Cheers, {driver}!", "valid text saved")

	-- (3.0.0) the box emptied is the switch: no thank-you; words in it switch it on again
	typeAndCommit(st.controls.thankText, "")
	eq(r.W.db.thankText, "", "emptied: nothing is sent")
	r.W.db.thankWhisper = false -- (switched off in an older Wuber)
	typeAndCommit(st.controls.thankText, "Cheers, {driver}!")
	ok(r.W.db.thankWhisper ~= false, "words: on")

	-- Reset puts default back
	r:scrollIntoView(st.controls.thankReset)
	r:clickOn(st.controls.thankReset)
	eq(r.W.db.thankText, "Thank you, {driver}! o/", "Reset restores default")

	-- What Wuber sends mentions thank-you
	local sending = r.W.Mod("UI.Settings.Rows").SENDING
	ok(sending.text:find("thank-you", 1, true), "SENDING.text mentions thank-you")
	ok(sending.tip:find("thank-you", 1, true), "SENDING.tip mentions thank-you")
	T.clean(w)
end)
