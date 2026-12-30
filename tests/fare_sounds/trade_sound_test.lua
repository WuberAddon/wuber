-- 2.6.5 step 09d (#755): play a sound once per trade when payment is ready on the big button.
-- Tests of Core.Runtime (W.SOUND.trade), Drive.Plan (plan.acceptTrade, plan.acceptMin), and Drive.Button.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function tradeSoundCount(c)
	local id = c.W and c.W.SOUND and c.W.SOUND.trade
	if not id then return 0 end
	local n = 0
	for _, s in ipairs(c.sounds or {}) do
		if s == id then n = n + 1 end
	end
	return n
end

local function lastTradeSoundChannel(c)
	local id = c.W and c.W.SOUND and c.W.SOUND.trade
	if not id then return nil end
	for i = #(c.sounds or {}), 1, -1 do
		if c.sounds[i] == id then
			return c.soundChannels and c.soundChannels[i] or nil
		end
	end
	return nil
end

local function setupArrivedRide(priceCopper, acceptUnder)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	local DR = d.W.Drive
	DR.char().price = priceCopper or 10000
	if acceptUnder ~= nil then DR.SetOpt("acceptUnder", acceptUnder) end
	T.goOnline(d)
	w:advance(1)
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(1)
	local gold = math.max(1, math.floor((priceCopper or 10000) / 10000 + 0.5))
	if (priceCopper or 10000) < 20000 then
		-- RequestRide uses beacon price; whisper rider flow works at any price such as 1g
		d.W.Drive.Do("ARRIVED", T.TESTCHAR)
	end
	if not DR.customers["testchar two"] and not DR.customers[d.W.Key(T.TESTCHAR)] then
		w:botWhisper(T.TESTCHAR, d, "summon")
		w:advance(1)
	end
	if not r.W.InGroup() then
		w:invite(d, T.TESTCHAR)
		w:advance(0.5)
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(T.TESTCHAR, "Orgrimmar")
	DR.Do("ARRIVED", T.TESTCHAR)
	w:advance(1)
	local k = d.W.Key(T.TESTCHAR)
	local cust = DR.customers[k]
	ok(cust ~= nil, "customer record exists")
	if priceCopper ~= nil then cust.price = priceCopper end
	return w, d, r, cust, gold
end

test("trade sound: Wuber's own, distinct from other W.SOUND entries; where the file will not play 39516, and 891 if that is refused", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local W = d.W
	local SOUND = W.SOUND
	ok(SOUND.trade:find("payment_ready.ogg", 1, true), "Wuber's own sound (3.0.0)")
	eq(W.SOUND_ELSE.trade[1], 39516, "and the game's 39516 where the file will not play")
	for k, v in pairs(SOUND) do
		if k ~= "trade" then
			ok(v ~= SOUND.trade, "W.SOUND.trade differs from W.SOUND." .. tostring(k))
		end
	end

	d.env.PlaySoundFile = function() return false end
	-- Fallback check when client refuses 39516 or PlaySound errors (both soundMaster states)
	for _, master in ipairs({ false, true }) do
		local wantChan = master and "Master" or nil
		W.db.sound = true
		W.db.soundMaster = master

		d.noSound = { [39516] = true }
		local n0 = #d.sounds
		W.Sound("trade")
		eq(#d.sounds, n0 + 2, "refused 39516 attempts 39516 then falls back to 891")
		eq(d.sounds[n0 + 1], 39516, "first attempt is 39516")
		eq(d.sounds[n0 + 2], 891, "fallback sound is 891 (MONEY_FRAME_OPEN)")
		eq(d.soundChannels and d.soundChannels[n0 + 2], wantChan, "fallback channel matches soundMaster")

		d.noSound = {}
		local origPlay = d.env.PlaySound
		d.env.PlaySound = function(id, ch)
			if id == 39516 then error("boom") end
			return origPlay(id, ch)
		end
		local n1 = #d.sounds
		W.Sound("trade")
		d.env.PlaySound = origPlay
		eq(#d.sounds, n1 + 1, "erroring 39516 falls back to 891")
		eq(d.sounds[n1 + 1], 891, "error fallback is 891")
		eq(d.soundChannels and d.soundChannels[n1 + 1], wantChan, "error fallback channel matches soundMaster")
	end

	T.clean(w)
end)

test("trade sound: waits for quoted price even with acceptUnder on, plays once per trade, and plays again on a new trade", function()
	local w, d, r, cust = setupArrivedRide(10000, true)
	local DR = d.W.Drive
	local btn = d.env.WuberDriveButton
	ok(btn and H.visible(btn), "WuberDriveButton is visible")
	eq(DR.Due(cust), 10000, "customer owes 1g quoted price")
	eq(tradeSoundCount(d), 0, "no trade sound before trade opens")

	ok(w:openTrade(r, d), "trade opened")
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "no trade sound at 0c")

	-- Rider types "5" in silver first: acceptUnder makes button say Accept 5s, but below 1g quoted price
	w:typeTradeMoney(r.player, 0, 5, 0)
	w:advance(0.2)
	eq(btn.title:GetText(), "Accept 5s from " .. d.W.Short(T.TESTCHAR), "button shows Accept 5s while acceptUnder is on")
	eq(tradeSoundCount(d), 0, "silent below quoted 1g price (at 5s)")

	-- Rider types "99" in silver: still 1s below quoted 1g
	w:typeTradeMoney(r.player, 0, 99, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "silent at 99s (1s below quoted 1g)")

	-- Rider types 1 in gold: reaches quoted 1g -> plays once
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(btn.title:GetText(), "Accept 1g from " .. d.W.Short(T.TESTCHAR), "button shows Accept 1g")
	eq(tradeSoundCount(d), 1, "plays once when offered gold reaches quoted 1g")

	-- Same trade: rider adds a tip (1g 10s), accepts trade, button refreshes and driver clicks real WuberDriveButton -> still 1
	w:typeTradeMoney(r.player, 1, 10, 0)
	w:tradeAccept(r.player)
	w:advance(0.2)
	DR.Button.Refresh()
	eq(tradeSoundCount(d), 1, "never plays more than once in the same trade")

	-- Click the real named secure button WuberDriveButton through the topmost-frame click helper
	d:clickOn(d.env.WuberDriveButton)
	w:advance(2)
	eq(tradeSoundCount(d), 1, "clicking WuberDriveButton does not re-trigger trade sound")
	eq(cust.state, "paid", "first trade completed and paid")

	-- A new trade opens later (customer tips more; owed is now 0, so small floor 10s applies)
	ok(w:openTrade(r, d), "second trade opened")
	w:advance(0.2)
	w:typeTradeMoney(r.player, 0, 9, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 1, "second trade below 10s floor (9s) stays silent")
	w:typeTradeMoney(r.player, 0, 10, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 2, "second trade reaching 10s floor plays once")

	T.clean(w)
end)

test("trade sound: uses agreed deal price or remaining partial balance when due > 0, and 10s floor when due == 0", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	local DR = d.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	DR.SetOpt("skipLowOffers", false)
	DR.SetOpt("acceptUnder", true)
	DR.char().price = 20000
	DR.SetLowestPrice(16000)
	ok(DR.SetOpen(true), "driver open at 2g with 1g 60s lowest price")
	w:advance(3)

	-- Agreed lower deal of 1g 70s via public Trade chat
	local faction = (d.player and d.player.faction) or "Horde"
	w:chatFrom(T.TESTCHAR, "wtb summon to org 1g 70s", "CHANNEL", "Trade", faction)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(T.TESTCHAR, "Orgrimmar")
	DR.Do("ARRIVED", T.TESTCHAR)
	w:advance(1)
	local cust = DR.customers[d.W.Key(T.TESTCHAR)]
	ok(cust ~= nil, "agreed deal customer record exists")
	eq(cust.price, 17000, "agreed deal price is 1g 70s")
	eq(DR.Due(cust), 17000, "due is 1g 70s")

	ok(w:openTrade(r, d), "trade opened for 1g 70s deal")
	w:typeTradeMoney(r.player, 1, 69, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "silent at 1g 69s below 1g 70s agreed deal")
	w:typeTradeMoney(r.player, 1, 70, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 1, "plays at 1g 70s agreed deal")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- Partial payment already made: 1g 40s paid of 1g 70s -> 30s remaining due
	DR.SetOpt("acceptUnder", false)
	DR.Do("PAID", cust.name, 14000)
	DR.SetOpt("acceptUnder", true)
	eq(DR.Due(cust), 3000, "30s remaining due after 1g 40s partial payment")
	ok(w:openTrade(r, d), "trade opened for remaining 30s balance")
	w:typeTradeMoney(r.player, 0, 29, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 1, "silent at 29s below 30s remaining due")
	w:typeTradeMoney(r.player, 0, 30, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 2, "plays at 30s remaining due")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- Raincheck / zero-price ride (price = 0, due = 0): uses 10s (1000c) floor
	cust.price, cust.paid = 0, 0
	eq(DR.Due(cust), 0, "0 due")
	ok(w:openTrade(r, d), "trade opened with 0 due")
	w:typeTradeMoney(r.player, 0, 5, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 2, "0 due: silent at 5s below 10s floor")
	w:typeTradeMoney(r.player, 0, 10, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 3, "0 due: plays at 10s floor")

	T.clean(w)
end)

test("trade sound: respects Sounds off, Driver sounds All/Fares/Off, and Master channel setting", function()
	local w, d, r = setupArrivedRide(10000, false)
	local W = d.W

	-- 1. W.db.sound = false (even with soundMaster = true): silent
	W.db.sound = false
	W.db.soundMaster = true
	W.db.driverSounds = "all"
	ok(w:openTrade(r, d), "trade 1 opened with sound=false")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "silent when W.db.sound is false")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- 2. W.db.sound = true, W.db.driverSounds = "off": silent
	W.db.sound = true
	W.db.soundMaster = false
	W.db.driverSounds = "off"
	ok(w:openTrade(r, d), "trade 2 opened with driverSounds=off")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "silent when W.db.driverSounds is off")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- 3. W.db.driverSounds = "fares", soundMaster = false: plays on default channel (nil)
	W.db.driverSounds = "fares"
	W.db.soundMaster = false
	ok(w:openTrade(r, d), "trade 3 opened with driverSounds=fares, soundMaster=false")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 1, "plays when driverSounds is fares")
	eq(lastTradeSoundChannel(d), "SFX", "soundMaster=false uses the effects channel")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- 4. W.db.driverSounds = "all", soundMaster = true: plays on Master channel
	W.db.driverSounds = "all"
	W.db.soundMaster = true
	ok(w:openTrade(r, d), "trade 4 opened with driverSounds=all, soundMaster=true")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 2, "plays when driverSounds is all")
	eq(lastTradeSoundChannel(d), "Master", "soundMaster=true plays on Master channel")

	T.clean(w)
end)

test("trade sound: waits while big button is hidden or in combat, and plays once shown out of combat", function()
	local w, d, r = setupArrivedRide(10000, false)
	local DR = d.W.Drive
	local btn = d.env.WuberDriveButton

	-- 1. Big button hidden on screen (Only in Wuber, window closed): silent until shown
	DR.Button.SetShown(false)
	w:advance(0.2)
	eq(btn:IsShown(), false, "button hidden while SetShown(false) and undocked")
	ok(w:openTrade(r, d), "trade opened while button hidden")
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 0, "silent while big button is hidden")
	DR.Button.SetShown(true)
	w:advance(0.2)
	eq(btn:IsShown(), true, "button shown again")
	eq(tradeSoundCount(d), 1, "plays once when big button becomes shown with ready trade")
	w:tradeCancel(r.player)
	w:advance(0.5)

	-- 2. In combat: button shows Paused during combat -> silent until combat ends
	ok(w:openTrade(r, d), "second trade opened before combat")
	w:enterCombat(d)
	w:advance(0.1)
	w:typeTradeMoney(r.player, 1, 0, 0)
	w:advance(0.2)
	eq(tradeSoundCount(d), 1, "silent while in combat (button shows Paused during combat)")
	w:leaveCombat(d)
	w:advance(0.2)
	eq(btn.title:GetText(), "Accept 1g from " .. d.W.Short(T.TESTCHAR), "button shows Accept 1g after combat")
	eq(tradeSoundCount(d), 2, "plays once when combat ends and button shows Accept 1g")

	-- 3. Stale plan guard: if DR.trade cleared before Place runs, does not play
	w:tradeCancel(r.player)
	w:advance(0.5)
	btn.plan = { acceptTrade = { money = 10000 }, acceptMin = 10000 }
	DR.Button.Place()
	eq(tradeSoundCount(d), 2, "stale plan.acceptTrade ~= DR.trade does not play")

	T.clean(w)
end)
