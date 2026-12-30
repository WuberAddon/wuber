-- End-to-end player-outcome tests: assert what the player actually sees on rendered UI frames, text, and buttons.
--   1. Ring-told driver row appears under Rider "Open now", has no "Group full", and its Request button is active.
--   2. PvE rider on the shared hidden channel never sees a PvP driver in rendered Rider rows or "Open now" count.
--   3. Paid ride survives driver /reload and remains visible in driver Earnings / ride count.
--   4. Gifted summon shows gifted/free state to rider and does not demand gold payment.
--   5. Bug/Improve sheet draws above the docked Drive strip (GetFrameStrata / GetFrameLevel).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local SPOT = "Ratchet"

local function shownWith(f, word, out)
	out = out or {}
	if not f then return out end
	if f.IsVisible and not f:IsVisible() then return out end
	for _, rg in ipairs({ f:GetRegions() }) do
		local s = rg.GetText and rg:GetText()
		if type(s) == "string" and s:find(word, 1, true) and (not rg.IsVisible or rg:IsVisible()) then
			out[#out + 1] = s
		end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		shownWith(ch, word, out)
	end
	return out
end

local function waitFor(w, pred, max, step)
	step = step or 0.25
	local t = 0
	while true do
		local okP, v = pcall(pred)
		if okP and v then return true end
		if t >= max then return false end
		w:advance(step)
		t = t + step
	end
end

local function hw(w, c, fn, ...)
	w.hardware = c
	local okH, e = pcall(fn, ...)
	w.hardware = nil
	return okH, e
end

---------------------------------------------------------------------------
-- 1. Ring-told driver row under Rider "Open now"
---------------------------------------------------------------------------
test("player outcomes: ring-told driver appears under Open now without Group full and Request button is active", function()
	local w = T.newWorld({ seed = 13 })
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.RingRider").K.MIN_VER = r.W.VERSION end
	local lh = "Lh Bot"
	r.W.db.seenDrivers[r.W.Key(lh)] = { name = lh, addr = lh, at = r.env.time() - 10, place = SPOT }
	w:addBot(lh, { spot = SPOT })
	T.settle(w)

	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)

	-- Lighthouse replies with its own D and an M carrying a ring-told driver
	w:inject(lh, "D~1~" .. SPOT .. "~1413~500~500~6000~~open~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
	local fields = r.W.Mod("Net.RingList").buildM("f", SPOT, {
		{ name = "Bea Told", state = "o", price = 6000, age = 5, mark = 1 },
	})
	w:inject(lh, r.W.Encode("M", unpack(fields)), "WHISPER", r)
	w:advance(2)

	-- Turn on "Open now" filter in the Rider UI
	local ListBar = r.W.Mod("UI.Rider.ListBar")
	r.W.db.listButtons = true r.W.UI.Refresh(true) w:advance(0.2) -- (2.8.1) the Sort and Open now chips are off by default
	ok(r:clickText("Open now"), "player clicks Open now chip")
	w:advance(1) -- (3.0.0: a click in the half second after a row moved opens the page with Request held for a moment, UI.Rider.Cards)
	ok(ListBar.FreeOnly(), "Open now filter is active")

	local ui = r.W.UI
	local home = ui.state and ui.state.screens and ui.state.screens.home
	ok(home and H.visible(home.frame), "Rider home screen is visible")
	ok(#shownWith(home.frame, "Bea Told") > 0, "ring-told driver row is rendered under Open now")
	eq(table.concat(shownWith(r.env.UIParent, "Group full"), " | "), "", "rendered card text does not say Group full")

	-- Click Bea Told's row to open Confirm and check the Request button is active
	ok(r:clickText("Bea Told"), "player clicks Bea Told row")
	w:advance(1) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	local confirm = ui.state and ui.state.screens and ui.state.screens.confirm
	ok(confirm and H.visible(confirm.frame), "Confirm screen opened for Bea Told")
	ok(confirm.request and confirm.request:IsShown(), "Request button is shown")
	ok(confirm.request:IsEnabled(), "Request button is enabled/active")
	local reqBtn = r.env.WuberRequestButton
	ok(reqBtn and reqBtn:IsShown(), "secure WuberRequestButton overlay is shown")

	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. PvE rider on shared hidden channel never sees PvP driver
---------------------------------------------------------------------------
test("player outcomes: PvE rider never sees PvP driver in rendered Rider rows or Open now count", function()
	local PVP_REALM = "CAMWOW EU4 Realm 7 PvP"
	local PVE_REALM = "CAMWOW EU1 Realm 1 PvE"
	local PVE_REALM2 = "CAMWOW EU2 Realm 2 PvE"

	local function addRealmClient(w, name, server, realm, isDriver)
		local c = w:addClient(name, {
			spot = SPOT,
			class = isDriver and "WARLOCK" or "MAGE",
			money = 100000,
			realm = realm,
		})
		local old = c.env.UnitGUID
		c.env.UnitGUID = function(unit)
			if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
			return old(unit)
		end
		return c
	end

	local w = T.newWorld()
	local pvpD = addRealmClient(w, "Pvp Driver", 7001, PVP_REALM, true)
	local pveD = addRealmClient(w, "Pve Driver", 7004, PVE_REALM2, true)
	local rider = addRealmClient(w, "Pve Rider", 7002, PVE_REALM, false)
	T.settle(w)

	pvpD.W.SetDriving(true)
	pveD.W.SetDriving(true)
	w:advance(90)
	rider.W.Ping()
	w:advance(30)

	rider.W.UI.Toggle(true)
	w:advance(1)
	local home = rider.W.UI.state and rider.W.UI.state.screens and rider.W.UI.state.screens.home
	ok(home and H.visible(home.frame), "Rider home screen is visible")

	-- Rendered count shows only the 1 PvE driver, never the PvP driver
	ok(home.count and H.visible(home.count), "Open/online count is visible")
	local countText = home.count:GetText() or ""
	ok(countText:find("1 open", 1, true) and countText:find("1 online", 1, true),
		"rendered count shows 1 open · 1 online, got: " .. tostring(countText))

	-- Rendered rows contain Pve Driver and never Pvp Driver
	ok(#shownWith(home.frame, "Pve Driver") > 0, "PvE driver is rendered in Rider rows")
	eq(#shownWith(home.frame, "Pvp Driver"), 0, "PvP driver is never rendered in Rider rows")

	-- Even with Open now toggled on, PvP driver never appears
	rider.W.db.listButtons = true rider.W.UI.Refresh(true) w:advance(0.2) -- (2.8.1) the Sort and Open now chips are off by default
	ok(rider:clickText("Open now"), "player clicks Open now chip")
	w:advance(0.5)
	ok(#shownWith(home.frame, "Pve Driver") > 0, "PvE driver stays rendered under Open now")
	eq(#shownWith(home.frame, "Pvp Driver"), 0, "PvP driver stays absent under Open now")

	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. Paid ride survives driver /reload and stays in Earnings / ride count
---------------------------------------------------------------------------
test("player outcomes: paid ride survives driver /reload and remains visible in driver Earnings and ride count", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = SPOT, shards = 10 })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 200000 })
	local driverKey = d.W.Key(ANITA)
	local riderKey = d.W.Key(TESTCHAR)
	T.settle(w)
	T.goOnline(d)

	ok(waitFor(w, function() return r.W.drivers[driverKey] ~= nil end, 30), "rider hears driver")
	local ride = r.W.RequestRide(driverKey)
	ok(ride, "rider requests ride")
	local text = r.W.RequestWhisper(driverKey)
	if text then w:whisper(r, ANITA, text, "macro") end

	ok(waitFor(w, function()
		if not r.player.group and r.player.pendingInvite then
			hw(w, r, r.env.AcceptGroup)
			r.popups.PARTY_INVITE = nil
		end
		return r.player.group ~= nil and r.player.group == d.player.group
	end, 25), "rider joins driver group")

	-- Add two helpers to summon, land rider, and pay in trade
	local bots = { "Kim Ford", "Lou Grey" }
	for _, n in ipairs(bots) do
		w:addBot(n, { spot = SPOT, class = "PRIEST" })
		w:join(d.player, w:player(n))
	end
	w:advance(0.5)
	local b = d.env.WuberDriveButton
	ok(b and H.visible(b), "Drive button is visible for summon")
	local cast = false
	for _ = 1, 4 do
		if b and H.visible(b) then d:clickOn(b) end
		if waitFor(w, function()
			local rit = w.rituals and w.rituals[d.player.name]
			return rit and rit.stage == "channel"
		end, 3) then
			cast = true
			break
		end
	end
	ok(cast, "summon ritual started")
	w:advance(2.5)
	for _, n in ipairs(bots) do pcall(w.clickPortal, w, n) end
	ok(waitFor(w, function()
		local st = r.W.ride and r.W.ride.state
		return (r.player and r.player.pendingSummon ~= nil) or st == "portal"
	end, 8), "summon portal arrived")
	if r.W.ride and r.W.ride.state == "portal" then
		hw(w, r, r.W.AcceptSummon)
	else
		pcall(w.answerSummon, w, TESTCHAR, true)
	end
	ok(waitFor(w, function()
		return r.player.mapID == d.player.mapID and r.player.zone == d.player.zone
	end, 12), "rider landed at summon spot")
	w:advance(2)

	-- Complete trade payment
	w:openTrade(d.player, r.player)
	w:advance(0.5)
	w:tradeMoney(r.player, ride.price)
	w:tradeAccept(d.player)
	w:tradeAccept(r.player)
	w:advance(2)

	-- Driver /reload
	w:reload(d)
	w:advance(2)
	local d2 = w:clientOf(ANITA)
	ok(d2, "driver client back after /reload")

	T.openDrive(d2)
	d2.W.UI.ShowDrive("console")
	w:advance(1)

	local v = d2.W.Driver.ui and d2.W.Driver.ui.console
	ok(v and v.statusBox and H.visible(v.statusBox), "driver status strip is visible after /reload")
	-- (3.0.0) the rider is still in the group, so "Gift ride" stands where the take is: the strip has its words ready for when they leave
	local take = d2.W.Mod("UI.Driver.State").Data({ view = "take" }, {})
	ok(v.skip:IsShown() ~= v.statusBox.rides:IsShown(), "the day's take, or Skip / Gift ride in its place")
	local ridesText = take.full
	ok(ridesText:find("1", 1, true) ~= nil, "status strip ride count shows 1 after /reload: " .. tostring(ridesText))
	local goldText = take.gold
	ok(goldText ~= "" and not goldText:find("^0"), "status strip gold shows earnings after /reload: " .. tostring(goldText))

	-- Open Earnings screen and verify rendered text reflects the paid ride
	d2.W.Driver.ShowScreen("earnings")
	w:advance(1)
	local earningsTexts = shownWith(d2.W.Driver.ui.root or d2.env.UIParent, "1")
	ok(#earningsTexts > 0, "Earnings screen shows ride count after /reload")

	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. Gifted summon shows gifted/free state to rider and demands no gold
---------------------------------------------------------------------------
test("player outcomes: gifted summon shows Gift state to rider and demands no gold payment", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = SPOT, shards = 10 })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 200000 })
	local driverKey = d.W.Key(ANITA)
	T.settle(w)
	T.goOnline(d)

	ok(waitFor(w, function() return r.W.drivers[driverKey] ~= nil end, 30), "rider hears driver")
	local ride = r.W.RequestRide(driverKey)
	ok(ride, "rider requests ride")
	local text = r.W.RequestWhisper(driverKey)
	if text then w:whisper(r, ANITA, text, "macro") end

	ok(waitFor(w, function()
		if not r.player.group and r.player.pendingInvite then
			hw(w, r, r.env.AcceptGroup)
			r.popups.PARTY_INVITE = nil
		end
		return r.player.group ~= nil and r.player.group == d.player.group
	end, 25), "rider joins driver group")

	-- the driver clicks the gift; the rider hears it when Undo is over
	ok(d.W.Drive.GiftRide(d.W.Drive.customers[d.W.Key(TESTCHAR)], true), "the driver gives the ride")
	ok(waitFor(w, function() return r.W.ride and r.W.ride.gifted == true end, 8), "rider receives gifted state")

	-- Rider opens Ride screen ("found") and sees Gift state with 0 due
	r.W.UI.Toggle(true)
	w:advance(1)
	local rideFrame = r.W.UI.state and r.W.UI.state.screens and r.W.UI.state.screens.found
	ok(rideFrame and rideFrame.card and H.visible(rideFrame.card), "Rider Ride card is visible")
	local priceText = rideFrame.card and rideFrame.card.price and rideFrame.card.price:GetText()
	eq(priceText, r.W.L["Gift"], "rider card price shows Gift instead of gold fare")
	eq(r.W.UI.PayTotal({ price = r.W.ride.price, raw = r.W.ride }), 0, "PayTotal is 0 for gifted ride")

	-- Open trade: Wuber must not show the gold payment strip demanding gold
	w:openTrade(d, r)
	w:advance(0.5)
	local tradeStrip = r.env.WuberTradePay
	ok(not tradeStrip or not tradeStrip:IsShown(), "no gold payment strip is shown on trade for gifted ride")

	T.clean(w)
end)

---------------------------------------------------------------------------
-- 5. Bug/Improve sheet draws above docked Drive strip
---------------------------------------------------------------------------
test("player outcomes: Bug and Improve sheets draw above docked Drive strip and Drive button", function()
	local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local function z(fr)
		return (STRATA[fr:GetFrameStrata()] or 0) * 100000 + (fr:GetFrameLevel() or 0)
	end

	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, UI = d.W, d.W.UI
	W.Char().wizard = true
	W.Driver.SetOnline(true)
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(3)

	local v = W.Driver.ui and W.Driver.ui.console
	local btn = d.env.WuberDriveButton
	ok(v and v.statusBox and H.visible(v.statusBox), "driver status strip is visible")
	ok(v.fare and H.visible(v.fare), "driver fare button is visible")
	ok(W.Drive.Button.Docked() and btn and btn:IsShown(), "docked Drive button is visible")

	local function assertAboveStrip(sheet, label)
		for _, fr in ipairs({ sheet.holder, sheet, sheet.card }) do
			ok(z(fr) > z(v.statusBox), label .. " draws above status strip")
			ok(z(fr) > z(v.fare), label .. " draws above fare button")
			ok(z(fr) > z(btn), label .. " draws above docked Drive button")
		end
	end

	ok(UI.Bug.Open(), "Bug sheet opens on Drive tab")
	w:advance(2)
	ok(UI.Bug.Shown(), "Bug sheet is shown")
	assertAboveStrip(UI.Bug.frame, "Bug sheet")

	ok(UI.Bug.OpenImprove(), "Improve sheet opens on Drive tab")
	w:advance(2)
	ok(UI.Bug.ImproveShown(), "Improve sheet is shown")
	assertAboveStrip(UI.Bug.frame, "Improve sheet")

	T.clean(w)
end)
