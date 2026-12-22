-- Topmost-frame click probes (c:frameAt / c:clickOn) for every Settings row added or updated since v2.4.5
-- plus Settings action buttons, Panel.lua unfolded navigation, and Simple mode rows.
local META = {
	settings = {
		-- Post-2.4.5 Settings controls & rows
		{ key = "showDriverNotes", label = "Show drivers' notes", sec = "riding", adv = false },
		{ key = "listButtons", label = "Sort and Open now buttons", sec = "riding", adv = false }, -- (2.8.1) off by default
		{ key = "heardSellers", label = "Show sellers heard in chat", sec = "riding", adv = false },
		{ key = "thankSellers", label = "Say thanks to drivers without Wuber", sec = "riding", adv = false }, -- on by default
		{ key = "acceptSeller", label = "Accept the invite of a seller I whispered", sec = "riding", adv = false }, -- off by default
		{ key = "clickersBoard", label = "Show the Clickers board", sec = "riding", adv = true }, -- (2.5.0; 2.6.3 11c: moved to Advanced) on by default
		{ key = "eatsOff", label = "Wuber Eats: on/off", sec = "riding", adv = false }, -- (2.6.0) on by default
		{ key = "eatsOffers", label = "Food and water offers", sec = "riding", adv = false }, -- (2.7.7) on by default
		{ key = "eatsMark", label = "Show when Mages are delivering", sec = "riding", adv = false }, -- (2.7.7) on by default
		{ key = "favOnline", label = "Favourite drivers online", sec = "riding", adv = false }, -- (2.6.0) on by default
		{ key = "suggestions", label = "Suggestions", sec = "riding", adv = false }, -- (2.6.3 05a) on by default
		{ key = "onlyWhenOpened", label = "Only when I open it", sec = "riding", adv = false }, -- (2.9.5) off by default
		{ key = "nextStop", label = "Next stop rides", sec = "riding", adv = false }, -- the "Next stop" card, on by default
		{ key = "flightMapCard", label = "Flight map card", sec = "riding", adv = false }, -- (2.7.0) on by default
		{ key = "stowOff", label = "Stowaways", sec = "riding", adv = false }, -- (2.7.0) on by default
		{ key = "stowOpen", label = "Stowaways", sec = "riding", adv = false }, -- (2.7.0) opens the shelf
		{ key = "stowEasy", label = "Easy pickups", sec = "riding", adv = false }, -- (2.7.0) off by default
		{ key = "driverNote", label = "Note for riders", sec = "driving", adv = true },
		{ key = "_info:seen", label = "What riders see about you", sec = "driving", adv = true, infoOnly = true },
		{ key = "drive.skipLowOffers", label = "Skip requests that offer less than my price", sec = "driving", adv = true },
		{ key = "drive.lowestPrice", label = "Lowest price I accept", sec = "driving", adv = true },
		{ key = "drive.regularsAfter", label = "Regulars: rides needed", sec = "driving", adv = true },
		{ key = "drive.regularsOff", label = "Regulars: percent off", sec = "driving", adv = true },
		{ key = "drive.autoPause", label = "Pause driving when I am away, in an instance or on a flight", sec = "driving", adv = true },
		{ key = "drive.clickersOffline", label = "Keep driving with clickers offline", sec = "driving", adv = true }, -- (2.5.1) off by default
		{ key = "drive.crewOnCall", label = "Open with my crew on call", sec = "driving", adv = true }, -- (2.6.2) off by default, needs 2 saved crew
		{ key = "ridersWaiting", label = "Tell me when riders are waiting", sec = "driving", adv = false }, -- (2.6.5 05b) Simple Driving, on by default
		{ key = "bgAlerts", label = "Alerts in battlegrounds", sec = "driving", adv = false }, -- (2.8.2) Simple Driving, off by default
		{ key = "drive.lineTest", label = "What would this line do?", sec = "driving", adv = true },
		{ key = "drive.lineTestSource", label = "What would this line do?", sec = "driving", adv = true },
		{ key = "drive.answerPortals", label = "Also answer portal requests", sec = "driving", adv = true },
		{ key = "drive.watchBounty", label = "Showing what riders want", sec = "driving", adv = true },
		{ key = "drive.shareNotes", label = "Sharing notes with your own accounts", sec = "driving", adv = true },
		{ key = "drive.takeNextRider", label = "Take the next rider while one is on the way", sec = "driving", adv = true },
		-- Action buttons & info rows in Rows.lua / Panel.lua (previously skipped in reload-only gate)
		{ key = "coach", label = "Login tips", sec = "riding", adv = false },
		{ key = "hidden", label = "Hidden drivers", sec = "riding", adv = false },
		{ key = "thankReset", label = "Thank-you message", sec = "riding", adv = true },
		{ key = "_info:sending", label = "What Wuber sends", sec = "riding", adv = true, infoOnly = true },
		{ key = "drive.youDecide", label = "You Drive, You Decide", sec = "driving", adv = false }, -- (2.8.0) Run the setup again: shows the setup card
		{ key = "drive.resetEarnings", label = "Reset my earnings", sec = "driving", adv = false }, -- (2.9.2) confirm step and earnings reset
		{ key = "drive.fit", label = "Big button size", sec = "driving", adv = true },
		{ key = "drive.resetPos", label = "Lock the big button", sec = "driving", adv = true },
		{ key = "drive.miniSizeReset", label = "Driving window size", sec = "driving", adv = true }, -- (2.9.0) back to Medium
		{ key = "drive.bellForget", label = "Alert character", sec = "driving", adv = true },
		{ key = "nameplates", label = "Turn on friendly nameplates", sec = "sound", adv = false },
		{ key = "ballerShades", label = "Show my BALLER shades", sec = "riding", adv = false }, -- (2.8.1) on by default; 2.8.2: Riding
		{ key = "ballerOthers", label = "Show shades on other players", sec = "riding", adv = false }, -- (2.8.2) on by default
		{ key = "glowMine", label = "Show my GLOW UP", sec = "riding", adv = false }, -- (2.9.0) on by default
		{ key = "glowOthers", label = "Show GLOW UP on other players", sec = "riding", adv = false }, -- (2.9.0) on by default
		{ key = "driverSounds", label = "Driver sounds", sec = "sound", adv = false },
		{ key = "streamHide", label = "Streaming: hide names", sec = "window", adv = false }, -- (2.7.1) off by default
		{ key = "streamMark", label = "Streaming: login cover marker", sec = "window", adv = false }, -- (2.7.2) off by default; clicked in google_b2_settings_probe_test.lua
		{ key = "fxWindow", label = "Effects", sec = "window", adv = false }, -- (2.7.1) same W.db.fx setting as Sound and effects
		{ key = "colorblind", label = "Colourblind-safe palette", sec = "window", adv = false }, -- living themes
		{ key = "particleIntensity", label = "Particle intensity", sec = "window", adv = false }, -- living themes
		{ key = "themeTestBtn", label = "Test living effects", sec = "window", adv = false }, -- living themes
		{ key = "_info:livingSkins", label = "Living skins", sec = "window", adv = false, infoOnly = true }, -- living themes
		{ key = "resetPos", label = "Window size", sec = "window", adv = false },
		{ key = "check", label = "Check my game", sec = "window", adv = false },
		{ key = "realmTypeBtn", label = "Realm type", sec = "window", adv = false, optional = true },
		{ key = "foldReset", label = "Wide pages", sec = "window", adv = true },
		{ key = "myEmblem", label = "Show my Pioneer emblem", sec = "map", adv = true, optional = true },
	},
}

local T = ...
if not T then return META end

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local BASE_BEACON = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.4.9", "", "0", "1", "", "1" }

local function injectBeacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE_BEACON) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	if o.note then
		for i = 19, 24 do f[i] = "" end
		f[25] = o.note
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.4)
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(needle, 1, true) then return true end
	end
	return false
end

local function assertTopmost(c, region, label)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local taker = c:frameAt(r.l + r.w / 2, r.b + r.h / 2)
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

-- After scrollIntoView the row's centre is inside the scroll area, but it can stop under the window's top strip (the
-- header the window is dragged by). Then the player turns the wheel one notch more, back up (as Panel's OnMouseWheel: 70).
local function clearOfTop(c, w, st, region)
	for _ = 1, 4 do
		local r = H.rect(region)
		local taker = r and c:frameAt(r.l + r.w / 2, r.b + r.h / 2)
		if taker == region or Lib.isUnder(taker, region) then return end
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, (st.scrollTarget or 0) - 70))
		w:advance(0.3)
	end
end

local function openSection(ctx, sec, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	if not W.UI.IsShown() then
		W.UI.Toggle(true)
		W.UI.EndSplash()
		ctx.w:advance(0.5)
	end
	W.UI.OpenSettings(sec)
	ctx.w:advance(0.6)
	return W.UI.settings
end

local function commitEdit(c, w, edit, text, label)
	c:scrollIntoView(edit)
	w:advance(0.2)
	assertTopmost(c, edit, label)
	c:clickOn(edit)
	edit:SetFocus()
	edit:SetText(text)
	local onEnter = edit:GetScript("OnEnterPressed")
	if onEnter then onEnter(edit) end
	edit:ClearFocus()
	w:advance(0.4)
end

---------------------------------------------------------------------------
-- 1. Riding (Simple): showDriverNotes and heardSellers
---------------------------------------------------------------------------

test("probes2 b20 Settings Riding: showDriverNotes switch hides and restores driver notes on Home and Confirm", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	injectBeacon(w, "Mia Runner", { dest = "Ratchet", price = 5000, note = "Guildies ride free" })

	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	w:advance(0.6)
	ok(hasText(c, "Guildies ride free"), "driver note starts visible on Home")

	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.showDriverNotes
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Show drivers' notes switch")
	eq(ctl.on, true, "showDriverNotes starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "showDriverNotes switch turned off")
	eq(W.db.showDriverNotes, false, "saved showDriverNotes = false")

	W.UI.CloseSettings(true)
	W.UI.state.homeList = true
	W.UI.Show("home")
	W.UI.Refresh(true)
	w:advance(0.5)
	ok(not hasText(c, "Guildies ride free"), "driver note hidden on Home when switch off")
	W.UI.Show("confirm", "mia runner")
	w:advance(0.5)
	ok(not hasText(c, "Guildies ride free"), "driver note hidden on Confirm when switch off")

	st = openSection(ctx, "riding", false)
	ctl = st.controls.showDriverNotes
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Show drivers' notes switch (restore)")
	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "showDriverNotes switch turned back on")
	eq(W.db.showDriverNotes, nil, "showDriverNotes restored to default nil")

	W.UI.CloseSettings(true)
	W.UI.Show("confirm", "mia runner")
	w:advance(0.5)
	ok(hasText(c, "Guildies ride free"), "driver note shown again on Confirm")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Riding: heardSellers switch shows and clears Heard in chat block on Home", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true

	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.heardSellers
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Show sellers heard in chat switch")
	eq(ctl.on, true, "heardSellers starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "heardSellers switch turned off")
	eq(W.db.heardSellers, false, "saved heardSellers = false")
	eq(#W.Heard.List(), 0, "turning heardSellers off cleared heard list")

	W.UI.CloseSettings(true)
	W.UI.SelectTab("Ride")
	W.UI.state.homeList = true
	W.UI.Show("home")
	w:advance(0.4)
	w:chatFrom("Cal Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(1.5)
	ok(not hasText(c, "Heard in chat"), "Heard in chat block hidden on Home when switch off")

	st = openSection(ctx, "riding", false)
	ctl = st.controls.heardSellers
	c:scrollIntoView(ctl)
	w:advance(0.2)
	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "heardSellers switch turned back on")
	eq(W.db.heardSellers, true, "saved heardSellers = true")

	W.UI.CloseSettings(true)
	W.UI.state.homeList = true
	W.UI.Show("home")
	w:advance(0.4)
	w:chatFrom("Cal Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(1.5)
	ok(hasText(c, "Heard in chat") and hasText(c, "Cal Seller"), "Heard in chat block shown on Home when switch on")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Riding: thankSellers switch hides and restores the Say thanks card", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	w:addBot("Cal Seller", { class = "WARLOCK" })
	w:placePlayer(w:player("Cal Seller"), { mapID = 1413, x = 0.63, y = 0.37, zone = "The Barrens", sub = "Ratchet" })
	w:chatFrom("Cal Seller", "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
	w:advance(1.5)
	W.Heard.Whispered(W.Key("Cal Seller"))
	w:join(w:player("Cal Seller"), c.player)
	w:advance(1)
	w:summon(w:player("Cal Seller"), c.player.name)
	w:advance(1)
	c.env.C_SummonInfo.ConfirmSummon()
	w:advance(8)

	local function shown()
		W.UI.CloseSettings(true) -- back on the Ride tab (a second click on that tab would put the card away)
		w:advance(1)
		return hasText(c, "Good summon from Cal?")
	end
	local function press(want)
		local ctl = openSection(ctx, "riding", false).controls.thankSellers
		c:scrollIntoView(ctl)
		w:advance(0.2)
		assertTopmost(c, ctl, "Say thanks to drivers without Wuber switch")
		eq(ctl.on, not want, "before the click")
		c:clickOn(ctl)
		w:advance(0.5)
		eq(ctl.on, want, "the switch")
		eq(W.db.thankSellers, want, "saved")
	end
	press(false)
	ok(not shown(), "switched off: no card")
	press(true)
	ok(shown(), "switched on: the card")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Riding: acceptSeller switch starts off; on, the whispered seller's invite is accepted", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	w:addBot("Cal Seller", { class = "WARLOCK" })
	local function press(want)
		local ctl = openSection(ctx, "riding", false).controls.acceptSeller
		c:scrollIntoView(ctl)
		w:advance(0.2)
		assertTopmost(c, ctl, "Accept the invite of a seller I whispered switch")
		eq(ctl.on, not want, "before the click")
		c:clickOn(ctl)
		w:advance(0.5)
		eq(ctl.on, want, "the switch")
		eq(W.db.acceptSeller, want, "saved")
	end
	local function invited()
		w:chatFrom("Cal Seller", "WTS summons to Ratchet 2g", "CHANNEL", "Trade")
		w:advance(1.5)
		W.Heard.Whispered(W.Key("Cal Seller"))
		c.player.pendingInvite = w:player("Cal Seller")
		c.popups.PARTY_INVITE = { which = "PARTY_INVITE" }
		c:fire("PARTY_INVITE_REQUEST", "Cal Seller", false, false, false, true, false, false, "Player-1-x", false)
		w:advance(2)
		return c.player.group ~= nil
	end
	ok(not invited(), "off: the player answers the box")
	press(true)
	ok(invited(), "switched on: accepted")
	w:leave(c.player.name)
	w:advance(1)
	press(false)
	ok(not invited(), "switched off: the player answers the box")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 2. Driving (Advanced): driverNote + What riders see about you
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: driverNote field validates disallowed text, saves clean note, and shows What riders see", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W

	-- Simple mode hides Advanced Driving rows
	local stSimple = openSection(ctx, "driving", false)
	ok(not isVisible(stSimple.controls.driverNote), "driverNote is hidden in Simple mode")

	local st = openSection(ctx, "driving", true)
	local ctl = st.controls.driverNote
	ok(ctl ~= nil and ctl.edit ~= nil, "driverNote control exists in Advanced Driving")
	c:scrollIntoView(ctl.edit)
	w:advance(0.3)
	ok(hasText(c, "Every Wuber user on your realm and faction sees this while you are open."), "public visibility caption shown")
	ok(hasText(c, "What riders see about you"), "What riders see about you info row shown")

	-- Disallowed link is rejected and shown in red stat text
	commitEdit(c, w, ctl.edit, "http://gold.example", "Note for riders EditBox (bad link)")
	eq(W.Char().driverNote, nil, "disallowed link was not saved")
	ok((ctl.stat:GetText() or ""):find("Not saved:", 1, true) ~= nil, "screen shows Not saved reason: " .. tostring(ctl.stat:GetText()))

	-- Valid note saves and clears warning
	commitEdit(c, w, ctl.edit, "Fast summons at bank", "Note for riders EditBox (clean)")
	eq(W.Char().driverNote, "Fast summons at bank", "valid driverNote saved on character")
	eq(ctl:Text(), "Fast summons at bank", "field shows saved note")
	eq(ctl.stat:GetText() or "", "", "warning cleared on valid note")

	-- Empty text clears note
	commitEdit(c, w, ctl.edit, "", "Note for riders EditBox (clear)")
	eq(W.Char().driverNote, nil, "emptying field cleared driverNote")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. Driving (Advanced): drive.skipLowOffers + drive.lowestPrice
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: skipLowOffers gates lowestPrice field and OfferDeal accepts or skips offers", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetPrice(10000) -- 1g
	W.Drive.SetOpen(true)
	w:advance(0.5)

	local st = openSection(ctx, "driving", true)
	local skipCtl = st.controls["drive.skipLowOffers"]
	local lowCtl = st.controls["drive.lowestPrice"]
	ok(skipCtl and lowCtl, "skipLowOffers and lowestPrice controls exist")

	c:scrollIntoView(skipCtl)
	w:advance(0.2)
	assertTopmost(c, skipCtl, "Skip requests that offer less than my price switch")
	eq(skipCtl.on, true, "skipLowOffers starts on")
	eq(lowCtl.disabled, true, "lowestPrice starts disabled while skipLowOffers is on")
	ok((lowCtl:GetParent():GetAlpha() or 1) < 0.5, "lowestPrice row starts dimmed")

	-- With skipLowOffers on, 80s offer is skipped
	eq(W.Drive.WouldDo("wtb summon to Undercity 80s", "public").action, "skip", "80s skipped when skipLowOffers is on")

	-- Click skipLowOffers off -> enables lowestPrice
	c:clickOn(skipCtl)
	w:advance(0.4)
	eq(skipCtl.on, false, "skipLowOffers toggled off")
	eq(lowCtl.disabled, false, "lowestPrice enabled when skipLowOffers is off")
	eq(lowCtl:GetParent():GetAlpha(), 1, "lowestPrice row alpha restored to 1")

	-- Set lowestPrice to 70s via topmost click
	commitEdit(c, w, lowCtl.edit, "70s", "Lowest price I accept EditBox")
	eq(W.Char().lowestPrice, 7000, "saved lowestPrice = 7000 copper")
	eq(lowCtl:Text(), "70s", "field displays formatted 70s")

	local deal80 = W.Drive.WouldDo("wtb summon to Undercity 80s", "whisper")
	eq(deal80.action, "invite", "80s whisper accepted when >= 70s floor")
	ok(tostring(deal80.note or ""):find("80s", 1, true) ~= nil, "note records deal at 80s")
	eq(W.Drive.WouldDo("wtb summon to Undercity 50s", "whisper").action, "skip", "50s whisper skipped below 70s floor")

	-- Click skipLowOffers back on -> dims lowestPrice again
	c:scrollIntoView(skipCtl)
	w:advance(0.2)
	c:clickOn(skipCtl)
	w:advance(0.4)
	eq(skipCtl.on, true, "skipLowOffers restored on")
	eq(lowCtl.disabled, true, "lowestPrice disabled again")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 4. Driving (Advanced): drive.regularsAfter + drive.regularsOff
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: regularsAfter and regularsOff require both fields and discount returning riders", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetPrice(10000) -- 1g
	local log = W.Drive.Log and W.Drive.Log()
	ok(type(log) == "table" and type(log.rides) == "table", "drive log rides table exists")
	log.rides[#log.rides + 1] = "1700000100,10000,Bob Rider,Undercity,,10000"
	log.rides[#log.rides + 1] = "1700010000,10000,Bob Rider,Undercity,,10000"

	local st = openSection(ctx, "driving", true)
	local afterCtl = st.controls["drive.regularsAfter"]
	local offCtl = st.controls["drive.regularsOff"]
	ok(afterCtl and offCtl, "regularsAfter and regularsOff controls exist")

	-- Setting only rides needed keeps discount inactive
	commitEdit(c, w, afterCtl.edit, "2", "Regulars: rides needed EditBox")
	eq(afterCtl:Text(), "2", "regularsAfter shows 2")
	eq(W.Drive.RegularPrice("Bob Rider", "Undercity"), nil, "with only one number set, regular discount stays off")

	-- Setting percent off activates 20% discount for Bob Rider (2 rides), leaving new riders un-discounted
	commitEdit(c, w, offCtl.edit, "20", "Regulars: percent off EditBox")
	eq(offCtl:Text(), "20", "regularsOff shows 20")
	eq(W.Drive.RegularPrice("Bob Rider", "Undercity"), 8000, "returning rider with 2 rides gets 20% off (80s)")
	eq(W.Drive.RegularPrice("Cal Newcomer", "Undercity"), nil, "new rider gets no regular discount")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5. Driving (Advanced): drive.autoPause
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: drive.autoPause toggles AFK/flight automatic pause and updates Drive status", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Drive.SetOpen(true)
	w:advance(0.5)

	-- Simulate player being AFK
	local origAFK = c.env.UnitIsAFK
	c.env.UnitIsAFK = function(u) if u == "player" then return true end return origAFK and origAFK(u) end
	c:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(1.0)
	eq(W.Drive.AutoPauseReason(), "away", "driver auto-pauses when AFK with autoPause on")

	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.autoPause"]
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Pause driving when away/instance/flight switch")
	eq(ctl.on, true, "drive.autoPause starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "drive.autoPause toggled off")
	eq(W.Drive.AutoPauseReason(), nil, "auto-pause clears immediately when switch turned off")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "drive.autoPause toggled back on")
	eq(W.Drive.AutoPauseReason(), "away", "auto-pause resumes when switch turned back on")

	W.UI.CloseSettings(true)
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	W.Driver.RefreshNow()
	w:advance(0.4)
	ok(hasText(c, "Paused: away"), "Drive console displays Paused: away")

	c.env.UnitIsAFK = origAFK
	c:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5b. Driving (Advanced): drive.clickersOffline (2.5.1, power users, off by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: drive.clickersOffline is off by default and a click turns it on and off", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.clickersOffline"]
	ok(ctl ~= nil, "Keep driving with clickers offline: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Keep driving with clickers offline switch")
	eq(ctl.on, false, "drive.clickersOffline starts off")
	eq(W.Drive.Opt("clickersOffline"), false, "the setting starts off")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "drive.clickersOffline toggled on")
	eq(W.Drive.Opt("clickersOffline"), true, "the click turned the setting on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "drive.clickersOffline toggled back off")
	eq(W.Drive.Opt("clickersOffline"), false, "a second click turned it off")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5b2. Driving (Advanced): drive.crewOnCall (2.6.2, off by default, needs 2 saved crew)
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: drive.crewOnCall is disabled without crew and toggles with two saved crew", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.crewOnCall"]
	ok(ctl ~= nil, "Open with my crew on call: its switch")
	if not ctl then return end
	eq(ctl.disabled, true, "disabled without two saved crew")
	local ch = W.Drive.char()
	ch.crew = { { name = "Bea", role = "lock", app = false }, { name = "Cal", role = "lock", app = false } }
	W.Fire("DRIVE_CREW")
	eq(ctl.disabled, false, "enabled with two saved crew")
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Open with my crew on call switch")
	eq(ctl.on, false, "drive.crewOnCall starts off")
	eq(W.Drive.Opt("crewOnCall"), false, "the setting starts off")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "drive.crewOnCall toggled on")
	eq(W.Drive.Opt("crewOnCall"), true, "the click turned the setting on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "drive.crewOnCall toggled back off")
	eq(W.Drive.Opt("crewOnCall"), false, "a second click turned it off")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5b3. Driving (Simple): ridersWaiting (2.6.5 05b, Tell me when riders are waiting, on by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: ridersWaiting is on by default and a click turns it off and on", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "driving", false)
	local ctl = st.controls.ridersWaiting
	ok(ctl ~= nil, "Tell me when riders are waiting: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	assertTopmost(c, ctl, "Tell me when riders are waiting switch")
	eq(ctl.on, true, "ridersWaiting starts on")
	ok(W.db.ridersWaiting ~= false, "the setting starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "ridersWaiting toggled off")
	eq(W.db.ridersWaiting, false, "the click turned the setting off")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "ridersWaiting toggled back on")
	eq(W.db.ridersWaiting, true, "a second click turned it back on")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5b4. Driving (Simple): bgAlerts (2.8.2, Alerts in battlegrounds, off by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: bgAlerts is off by default and a click turns it on and off", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "driving", false)
	local ctl = st.controls.bgAlerts
	ok(ctl ~= nil, "Alerts in battlegrounds: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	assertTopmost(c, ctl, "Alerts in battlegrounds switch")
	eq(ctl.on, false, "bgAlerts starts off")
	ok(W.db.bgAlerts ~= true, "the setting starts off")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "bgAlerts toggled on")
	eq(W.db.bgAlerts, true, "the click turned the setting on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "bgAlerts toggled back off")
	ok(W.db.bgAlerts ~= true, "a second click turned it off")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5c. Riding (Simple): favOnline (2.6.0, the favourite driver online toast, on by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Riding: favOnline is on by default and a click turns it off and on", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.favOnline
	ok(ctl ~= nil, "Favourite drivers online: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Favourite drivers online switch")
	eq(ctl.on, true, "favOnline starts on")
	ok(W.db.favOnline ~= false, "the setting starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "favOnline toggled off")
	eq(W.db.favOnline, false, "the click turned the setting off (saved)")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "favOnline toggled back on")
	eq(W.db.favOnline, true, "a second click turned it on")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5c2. Riding (Simple): listButtons (2.8.1, the Sort and Open now chips over Ride home's list, off by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Riding: listButtons (Sort and Open now buttons) is off by default and a click brings the chips back", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	injectBeacon(w, "Mia Runner", { dest = "Ratchet", price = 5000 })
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Ride")
	W.UI.state.homeList = true
	W.UI.Show("home")
	w:advance(0.6)
	ok(not hasText(c, "Sort: Price"), "no Sort chip on Home by default")
	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.listButtons
	ok(ctl ~= nil, "Sort and Open now buttons: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	assertTopmost(c, ctl, "Sort and Open now buttons switch")
	eq(ctl.on, false, "listButtons starts off")
	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "listButtons toggled on")
	eq(W.db.listButtons, true, "the click turned the setting on (saved)")
	W.UI.CloseSettings(true)
	W.UI.state.homeList = true
	W.UI.Show("home")
	W.UI.Refresh(true)
	w:advance(0.5)
	ok(hasText(c, "Sort: Price"), "on: the Sort chip shows on Home")
	st = openSection(ctx, "riding", false)
	ctl = st.controls.listButtons
	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "listButtons toggled off again")
	eq(W.db.listButtons, nil, "off: nothing kept")
	W.UI.CloseSettings(true)
	W.UI.Show("home")
	W.UI.Refresh(true)
	w:advance(0.5)
	ok(not hasText(c, "Sort: Price"), "off: the Sort chip is gone")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5d. Riding (Simple): suggestions (2.6.3 05a, For you suggestions on Ride home, on by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Riding: suggestions is on by default and a click turns it off and on", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.suggestions
	ok(ctl ~= nil, "Suggestions: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Suggestions switch")
	eq(ctl.on, true, "suggestions starts on")
	ok(W.db.suggestions ~= false, "the setting starts on")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "suggestions toggled off")
	eq(W.db.suggestions, false, "the click turned the setting off (saved)")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "suggestions toggled back on")
	eq(W.db.suggestions, true, "a second click turned it on")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 5e. Riding (Simple): nextStop ("Next stop rides", the self-appearing card's own switch, on by default)
---------------------------------------------------------------------------

test("probes2 b20 Settings Riding: nextStop (Next stop rides) is on by default and a click turns it off and on", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.nextStop
	ok(ctl ~= nil, "Next stop rides: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Next stop rides switch")
	eq(ctl.on, true, "nextStop starts on")
	ok(W.db.nextStop ~= false, "the setting starts on")
	local under = st.controls.suggestions
	ok(ctl:GetTop() < under:GetBottom(), "it sits below Suggestions")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, false, "nextStop toggled off")
	eq(W.db.nextStop, false, "the click turned the setting off (saved)")

	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "nextStop toggled back on")
	eq(W.db.nextStop, true, "a second click turned it on")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

-- 5f. (2.9.5) Riding (Simple): onlyWhenOpened ("Only when I open it", off by default)
test("probes2 b20 Settings Riding: onlyWhenOpened (Only when I open it) is off by default and a click turns it on and off", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "riding", false)
	local ctl = st.controls.onlyWhenOpened
	ok(ctl ~= nil, "Only when I open it: its switch")
	if not ctl then return end
	c:scrollIntoView(ctl)
	w:advance(0.2)
	assertTopmost(c, ctl, "Only when I open it switch")
	eq(ctl.on, false, "starts off")
	c:clickOn(ctl)
	w:advance(0.5)
	eq(ctl.on, true, "on after a click")
	eq(W.db.onlyWhenOpened, true, "saved")
	c:clickOn(ctl)
	w:advance(0.5)
	eq(W.db.onlyWhenOpened, false, "a second click turned it off")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 6. Driving (Advanced): drive.lineTest + drive.lineTestSource
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: What would this line do? field and Public/Whisper switch show live verdict with zero sends", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetPrice(10000) -- 1g
	W.Drive.SetOpen(true)
	w:advance(0.5)

	local st = openSection(ctx, "driving", true)
	local ltField = st.controls["drive.lineTest"]
	local ltSeg = st.controls["drive.lineTestSource"]
	ok(ltField and ltSeg and ltSeg.buttons, "lineTest field and lineTestSource segmented control exist")
	eq(st.lineTestShown or "", "", "starts with empty verdict")

	local whispers0 = #w.whispers
	local invites0 = #(w.invites or {})
	local posts0 = #(w.chatPosts or {})

	-- Type a place-less request: ignored in Public chat, invited in Whisper
	commitEdit(c, w, ltField.edit, "summon pls", "What would this line do? EditBox")
	ok((st.lineTestShown or ""):find("^Would ignore:", 1) ~= nil, "Public chat without place shows Would ignore: " .. tostring(st.lineTestShown))
	ok(hasText(c, "Would ignore:"), "verdict paragraph is visible on screen")

	local publicBtn, whisperBtn = ltSeg.buttons[1], ltSeg.buttons[2]
	c:scrollIntoView(whisperBtn)
	w:advance(0.2)
	assertTopmost(c, whisperBtn, "LineTest Whisper segment button")
	c:clickOn(whisperBtn)
	w:advance(0.3)
	eq(ltSeg.value, "whisper", "segmented control switched to whisper")
	ok((st.lineTestShown or ""):find("^Would invite:", 1) ~= nil, "Whisper mode shows Would invite: " .. tostring(st.lineTestShown))
	ok(hasText(c, "Would invite:"), "updated Whisper verdict shown on screen")

	-- Switch back to Public chat with an under-price offer -> Would skip
	commitEdit(c, w, ltField.edit, "wtb summon to Undercity 50s", "What would this line do? EditBox (low offer)")
	c:scrollIntoView(publicBtn)
	w:advance(0.2)
	assertTopmost(c, publicBtn, "LineTest Public chat segment button")
	c:clickOn(publicBtn)
	w:advance(0.3)
	eq(ltSeg.value, "public", "segmented control switched back to public")
	ok((st.lineTestShown or ""):find("^Would skip:", 1) ~= nil, "low offer shows Would skip: " .. tostring(st.lineTestShown))
	ok(hasText(c, "Would skip:"), "Would skip shown on screen")

	eq(#w.whispers, whispers0, "dry run sent zero whispers")
	eq(#(w.invites or {}), invites0, "dry run sent zero invites")
	eq(#(w.chatPosts or {}), posts0, "dry run sent zero chat posts")
	eq(W.db.lineTest, nil, "dry run saved nothing to W.db")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 7. Driving (Advanced): drive.answerPortals
---------------------------------------------------------------------------

test("probes2 b20 Settings Driving: answerPortals dims when autoReply off and whispers normal summon text on portal ask", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	w:addBot("Cal Mageasker", { spot = "Orgrimmar", class = "WARRIOR" })
	w:joinChannel(c, "Trade - City")
	W.Drive.SetOpen(true)
	w:advance(0.5)

	local st = openSection(ctx, "driving", true)
	local replyCtl = st.controls["drive.autoReply"]
	local portalCtl = st.controls["drive.answerPortals"]
	ok(replyCtl and portalCtl, "autoReply and answerPortals controls exist")
	eq(portalCtl.on, true, "answerPortals starts on")

	-- Turning autoReply off dims and disables answerPortals
	c:scrollIntoView(replyCtl)
	w:advance(0.2)
	c:clickOn(replyCtl)
	w:advance(0.4)
	eq(portalCtl.disabled, true, "answerPortals disabled while autoReply is off")
	ok((portalCtl:GetParent():GetAlpha() or 1) < 0.5, "answerPortals row dimmed while autoReply is off")

	-- Restore autoReply on, then toggle answerPortals off
	c:clickOn(replyCtl)
	w:advance(0.4)
	eq(portalCtl.disabled, false, "answerPortals re-enabled when autoReply is on")
	c:scrollIntoView(portalCtl)
	w:advance(0.2)
	assertTopmost(c, portalCtl, "Also answer portal requests switch")
	c:clickOn(portalCtl)
	w:advance(0.4)
	eq(portalCtl.on, false, "answerPortals toggled off")

	local w0 = #w.whispers
	w:chatFrom("Cal Mageasker", "LF mage portal to Undercity", "CHANNEL", "Trade")
	w:advance(1.5)
	eq(#w.whispers, w0, "portal ask gets no whisper when answerPortals is off")

	-- Toggle answerPortals back on -> portal ask gets normal summon whisper (#261)
	c:scrollIntoView(portalCtl)
	w:advance(0.2)
	c:clickOn(portalCtl)
	w:advance(0.4)
	eq(portalCtl.on, true, "answerPortals toggled back on")
	w:chatFrom("Cal Mageasker", "LF mage portal to Undercity pls", "CHANNEL", "Trade")
	w:advance(1.5)
	eq(#w.whispers, w0 + 1, "portal ask gets 1 whisper when answerPortals is on")
	ok(w.whispers[#w.whispers].text:find("I'm in Undercity", 1, true) ~= nil, "uses normal summon whisper")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 8. Settings action buttons, Pioneer emblem toggle, and unfolded Panel.lua nav
---------------------------------------------------------------------------

test("probes2 b20 Settings Actions: Simple and Advanced action buttons and unfolded nav rows work via clickOn", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W

	-- Hide one driver so Hidden drivers -> Show all row is visible on Riding (Simple)
	W.HideDriver("bob stone", true)
	local st = openSection(ctx, "riding", false)
	local hiddenBtn = st.controls.hidden
	c:scrollIntoView(hiddenBtn)
	w:advance(0.2)
	assertTopmost(c, hiddenBtn, "Hidden drivers Show all button")
	c:clickOn(hiddenBtn)
	w:advance(0.4)
	eq(W.IsHidden("bob stone"), false, "clicking Show all unhid bob stone")

	-- Coach Replay button on Riding (Simple)
	local coachBtn = st.controls.coach
	W.UI.MayOpen = function() return true end
	c:scrollIntoView(coachBtn)
	w:advance(0.2)
	clearOfTop(c, w, st, coachBtn) -- (2.6.0 with 2.5.3: the Riding page is two rows longer)
	assertTopmost(c, coachBtn, "Login tips Replay button")
	c:clickOn(coachBtn)
	w:advance(0.5)
	ok(W.UI.state.coaching == true or W.db.coach == false, "clicking Replay triggered coach replay")
	W.UI.EndCoach()

	-- Riding (Advanced): Thank-you message field and Reset button
	st = openSection(ctx, "riding", true)
	local thankCtl = st.controls.thankText
	local thankReset = st.controls.thankReset
	ok(thankCtl ~= nil and thankCtl.edit ~= nil, "thankText control exists in Advanced Riding")
	ok(thankReset ~= nil, "thankReset control exists in Advanced Riding")
	commitEdit(c, w, thankCtl.edit, "Cheers, {driver}!", "Thank-you message edit box")
	eq(W.db.thankText, "Cheers, {driver}!", "editing Thank-you message saved custom text")
	c:scrollIntoView(thankReset)
	w:advance(0.2)
	clearOfTop(c, w, st, thankReset)
	assertTopmost(c, thankReset, "Thank-you message Reset button")
	c:clickOn(thankReset)
	w:advance(0.4)
	eq(W.db.thankText, "Thank you, {driver}! o/", "clicking Thank-you Reset restored default message")

	-- Sound (Simple): Driver sounds segmented control and Turn on friendly nameplates pill when CVar is 0
	c.env.C_CVar.SetCVar("nameplateShowFriends", "0")
	st = openSection(ctx, "sound", false)
	local dsCtl = st.controls.driverSounds
	c:scrollIntoView(dsCtl.buttons[2])
	w:advance(0.2)
	assertTopmost(c, dsCtl.buttons[2], "Driver sounds Fares only button")
	c:clickOn(dsCtl.buttons[2])
	w:advance(0.2)
	eq(W.db.driverSounds, "fares", "clicking Driver sounds Fares only updated db")
	assertTopmost(c, dsCtl.buttons[1], "Driver sounds All button")
	c:clickOn(dsCtl.buttons[1])
	w:advance(0.2)
	eq(W.db.driverSounds, "all", "clicking Driver sounds All restored db")
	local platesBtn = st.controls.nameplates
	c:scrollIntoView(platesBtn)
	w:advance(0.2)
	assertTopmost(c, platesBtn, "Turn on friendly nameplates button")
	c:clickOn(platesBtn)
	w:advance(0.4)
	eq(c.env.C_CVar.GetCVar("nameplateShowFriends"), "1", "clicking Turn on friendly nameplates set CVar to 1")

	-- Window (Simple): Reset window size/pos and Check my game
	W.db.scale = 1.25
	st = openSection(ctx, "window", false)
	local resetPosBtn = st.controls.resetPos
	c:scrollIntoView(resetPosBtn)
	w:advance(0.2)
	assertTopmost(c, resetPosBtn, "Window size Reset button")
	c:clickOn(resetPosBtn)
	w:advance(0.4)
	eq(W.db.scale, nil, "clicking Window Reset cleared custom scale")

	local checkBtn = st.controls.check
	c:scrollIntoView(checkBtn)
	w:advance(0.2)
	assertTopmost(c, checkBtn, "Check my game button")
	c:clickOn(checkBtn)
	w:advance(0.5)
	ok(st.results and st.results:IsShown(), "clicking Check revealed diagnostics results card")

	-- Window (Advanced): Wide pages Reset button
	W.db.fold = { v = 1, pages = { home = "closed" }, narrow = false }
	st = openSection(ctx, "window", true)
	local foldReset = st.controls.foldReset
	c:scrollIntoView(foldReset)
	w:advance(0.2)
	assertTopmost(c, foldReset, "Wide pages Reset button")
	c:clickOn(foldReset)
	w:advance(0.4)
	eq(next(W.db.fold and W.db.fold.pages or {}), nil, "clicking Wide pages Reset cleared per-page fold overrides")

	-- Driving (Advanced): Fit, Reset place, and Alert character Forget buttons
	W.db.drive.button.scale = 1.4
	W.db.drive.button.pos = { point = "CENTER", x = 40, y = 40 }
	W.db.miniScale = 1.25 -- (2.9.0) the driving window at Large: its Reset puts it back to Medium (no saved size)
	st = openSection(ctx, "driving", true)
	for _, item in ipairs({
		{ key = "drive.fit", label = "Big button Fit" },
		{ key = "drive.resetPos", label = "Big button Reset place" },
		{ key = "drive.miniSizeReset", label = "Driving window size Reset" },
		{ key = "drive.bellForget", label = "Alert character Forget" },
	}) do
		local b = st.controls[item.key]
		c:scrollIntoView(b)
		w:advance(0.2)
		assertTopmost(c, b, item.label)
		c:clickOn(b)
		w:advance(0.3)
	end
	eq(W.db.drive.button.pos, nil, "clicking Big button Reset place cleared button pos")
	eq(W.db.miniScale, nil, "clicking Driving window size Reset put the driving window back to Medium")

	-- (2.9.2) Driving (Simple): Reset my earnings row, inline confirm Cancel and Reset
	W.db.drive.stats = { rides = 5, copper = 50000, tips = 10000 }
	st = openSection(ctx, "driving", false)
	local resetEarn = st.controls["drive.resetEarnings"]
	c:scrollIntoView(resetEarn)
	w:advance(0.2)
	assertTopmost(c, resetEarn, "Reset my earnings button")
	c:clickOn(resetEarn)
	w:advance(0.2)
	ok(st.resetEarningsConfirm and isVisible(st.resetEarningsConfirm), "Reset my earnings confirm step is visible")
	eq(resetEarn:IsShown(), false, "row Reset pill hides while confirm step is open")
	c:scrollIntoView(st.resetEarningsCancel)
	w:advance(0.2)
	assertTopmost(c, st.resetEarningsCancel, "Reset my earnings confirm Cancel")
	c:clickOn(st.resetEarningsCancel)
	w:advance(0.2)
	eq(st.resetEarningsConfirm:IsShown(), false, "clicking Cancel closed confirm step")
	eq(resetEarn:IsShown(), true, "clicking Cancel restored row Reset pill")
	eq(W.db.drive.stats.copper, 50000, "clicking Cancel kept earnings")
	c:scrollIntoView(resetEarn)
	w:advance(0.2)
	c:clickOn(resetEarn)
	w:advance(0.2)
	c:scrollIntoView(st.resetEarningsYes)
	w:advance(0.2)
	assertTopmost(c, st.resetEarningsYes, "Reset my earnings confirm Reset")
	c:clickOn(st.resetEarningsYes)
	w:advance(0.2)
	eq(st.resetEarningsConfirm:IsShown(), false, "clicking Reset closed confirm step")
	eq(W.db.drive.stats.copper, 0, "clicking Reset zeroed stats.copper")
	eq(W.db.drive.stats.tips, 0, "clicking Reset zeroed stats.tips")
	eq(W.db.drive.stats.rides, 5, "clicking Reset kept stats.rides")
	st = openSection(ctx, "driving", true)

	-- Unfolded Settings Panel.lua left navigation buttons (nav.rows, nav.help, nav.bug)
	if W.UI.Fold then W.UI.Fold.Fits = function() return true end end
	W.db.fold = { v = 1, pages = { settings = true }, narrow = false }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	W.UI.LayoutSettings()
	w:advance(0.4)
	ok(st.nav and isVisible(st.nav), "unfolded Settings left navigation column is visible")
	for _, navBtn in ipairs(st.nav.rows or {}) do
		if isVisible(navBtn) then
			assertTopmost(c, navBtn, "Settings nav " .. tostring(navBtn.key))
			c:clickOn(navBtn)
			w:advance(0.2)
			eq(st.sec, navBtn.key, "clicking nav button switched section to " .. tostring(navBtn.key))
		end
	end
	assertTopmost(c, st.nav.help, "Settings nav Help link")
	c:clickOn(st.nav.help)
	w:advance(0.3)
	eq(W.UI.HelpShown(), true, "clicking unfolded nav Help opened Help")
	W.UI.CloseHelp(true)
	w:advance(0.2)

	assertTopmost(c, st.nav.bug, "Settings nav Report a bug link")
	c:clickOn(st.nav.bug)
	w:advance(0.3)
	eq(W.UI.Bug.Shown(), true, "clicking unfolded nav Report a bug opened Bug sheet")
	W.UI.Bug.Close()
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Riding: Stowaways switch, its Open button and Easy pickups work via clickOn", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "riding", false)
	local function click(key, label)
		local ctl = st.controls[key]
		ok(ctl, label .. " exists")
		c:scrollIntoView(ctl)
		w:advance(0.2)
		clearOfTop(c, w, st, ctl)
		assertTopmost(c, ctl, label)
		c:clickOn(ctl)
		w:advance(0.4)
		return ctl
	end
	local on = click("stowOff", "Stowaways switch")
	eq(on.on, false, "Stowaways off")
	eq(W.db.stowOff, true, "saved off")
	click("stowOff", "Stowaways switch (back on)")
	eq(W.db.stowOff, nil, "back on")
	local easy = click("stowEasy", "Easy pickups switch")
	eq(easy.on, true, "Easy pickups on")
	eq(W.db.stowEasy, true, "saved")
	click("stowEasy", "Easy pickups switch (back off)")
	eq(W.db.stowEasy, nil, "back off")
	click("stowOpen", "Stowaways Open button")
	w:advance(0.6)
	ok(hasText(c, "STOWAWAYS"), "the shelf opened")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("b20 probe: Settings Driving: You Drive, You Decide row's Run the setup again shows the setup card", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "driving", false)
	local ctl = st.controls["drive.youDecide"]
	ok(ctl, "Run the setup again exists")
	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	assertTopmost(c, ctl, "Run the setup again button")
	eq(W.Driver.SetupShown(), false, "the setup is not up before the click")
	c:clickOn(ctl)
	w:advance(0.6)
	eq(W.Driver.SetupShown(), true, "the click shows the setup card")
	eq(W.Driver.SetupPage(), 0, "on its first page")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("b20 probe: Settings Realm type row Choose and Change picker", function()
	local ctx = Lib.newWorld()
	local c, w, W = ctx.c, ctx.w, ctx.W
	c.realm = ""
	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return c.name, "" end
	c.env.UnitGUID = function() return "Player-" .. "9777-00000001" end
	if W.db and W.db.chars and W.myKey and W.db.chars[W.myKey] then
		W.db.chars[W.myKey].ruleset = nil
		W.db.chars[W.myKey].rulesetChosen = nil
	end
	W.db.serverRuleset = {}
	W.db.serverRulesetChosen = {}

	local st = openSection(ctx, "window", false)
	local btn = st.controls.realmTypeBtn
	ok(st.realmTypeRow ~= nil, "Realm type row exists")
	c:scrollIntoView(btn)
	w:advance(0.2)
	clearOfTop(c, w, st, btn)
	assertTopmost(c, btn, "Realm type Choose button")
	c:clickOn(btn)
	w:advance(0.2)

	local usBtn = st.controls.realmTypeRegion and st.controls.realmTypeRegion.buttonsByVal and st.controls.realmTypeRegion.buttonsByVal.US
	local rpBtn = st.controls.realmTypeTypes and st.controls.realmTypeTypes.RPPvP
	ok(usBtn and rpBtn, "region and type buttons exist")
	c:scrollIntoView(rpBtn)
	w:advance(0.2)
	clearOfTop(c, w, st, usBtn)
	assertTopmost(c, usBtn, "Realm type US button")
	c:clickOn(usBtn)
	w:advance(0.1)
	clearOfTop(c, w, st, rpBtn)
	assertTopmost(c, rpBtn, "Realm type RP-PvP button")
	c:clickOn(rpBtn)
	w:advance(0.2)

	eq(W.Ruleset(), "US-RPPvP", "probe choice saved US-RPPvP")
	eq(W.RulesetChosen(), true, "probe choice marked chosen")
	eq(btn.label:GetText(), W.L["Change"], "button updated to Change")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Window: Effects Full/Light/Off buttons work via clickOn in realm-unknown and realm-chosen states", function()
	local ctx = Lib.newWorld()
	local c, w, W = ctx.c, ctx.w, ctx.W
	c.realm = ""
	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return c.name, "" end
	c.env.UnitGUID = function() return "Player-" .. "9777-00000001" end
	if W.db and W.db.chars and W.myKey and W.db.chars[W.myKey] then
		W.db.chars[W.myKey].ruleset = nil
		W.db.chars[W.myKey].rulesetChosen = nil
	end
	W.db.serverRuleset = {}
	W.db.serverRulesetChosen = {}

	local st = openSection(ctx, "window", false)
	local fxWin = st.controls.fxWindow
	local fxSound = st.controls.fx
	ok(fxWin and fxWin.buttons and #fxWin.buttons == 3, "This window Effects segmented control has Full/Light/Off buttons")
	ok(fxSound ~= nil, "Sound and effects Effects control exists")

	local Pages = type(W.Mod) == "function" and W.Mod("UI.Settings.Pages") or nil
	ok(Pages and type(Pages.SetRealmTypePickerOpen) == "function", "Pages.SetRealmTypePickerOpen exists")

	local function clickFx(idx, want, tag)
		local b = fxWin.buttons[idx]
		ok(b ~= nil, tag .. " button exists")
		c:scrollIntoView(b)
		w:advance(0.2)
		clearOfTop(c, w, st, b)
		assertTopmost(c, b, tag)
		c:clickOn(b)
		w:advance(0.2)
		eq(W.db.fx, want, tag .. " sets W.db.fx = " .. want)
		eq(fxWin.value, want, tag .. " updates fxWindow.value")
		eq(fxSound.value, want, tag .. " syncs Sound and effects control")
	end

	-- State 1: settings_realm_type_unknown (realm unknown, picker open)
	Pages.SetRealmTypePickerOpen(true)
	w:advance(0.2)
	clickFx(3, "off", "fxWindow Off (realm unknown)")
	clickFx(2, "light", "fxWindow Light (realm unknown)")
	clickFx(1, "full", "fxWindow Full (realm unknown)")

	-- State 2: settings_realm_type_chosen (realm chosen, picker closed)
	Pages.SetRealmTypePickerOpen(false)
	if type(W.SetRuleset) == "function" then W.SetRuleset("US-RPPvP") end
	if type(W.UI.UpdateSettings) == "function" then W.UI.UpdateSettings() end
	w:advance(0.2)
	clickFx(2, "light", "fxWindow Light (realm chosen)")
	clickFx(3, "off", "fxWindow Off (realm chosen)")
	clickFx(1, "full", "fxWindow Full (realm chosen)")

	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Driving: all DR.COMMAND_TOGGLES driver switches toggle on click", function()
	local ctx = Lib.newWorld()
	local c, w, W = ctx.c, ctx.w, ctx.W
	W.db.coach = true
	local st = openSection(ctx, "driving", true)
	local keys = {
		"watchPublic", "awayGuard", "autoAccept", "autoTrade", "remindPay",
		"needShards", "raidsum", "raidclick", "watchBounty", "shareNotes",
	}
	for _, key in ipairs(keys) do
		local ctl = st.controls["drive." .. key]
		ok(ctl ~= nil, "drive." .. key .. ": switch exists")
		if ctl then
			c:scrollIntoView(ctl)
			w:advance(0.2)
			clearOfTop(c, w, st, ctl)
			assertTopmost(c, ctl, "drive." .. key .. " switch")
			eq(ctl.on, true, "drive." .. key .. " starts on")
			eq(W.Drive.Opt(key), true, "DR.Opt(" .. key .. ") starts true")

			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, false, "drive." .. key .. " toggled off")
			eq(W.Drive.Opt(key), false, "DR.Opt(" .. key .. ") saved false")

			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, true, "drive." .. key .. " toggled back on")
			eq(W.Drive.Opt(key), true, "DR.Opt(" .. key .. ") saved true")
		end
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Driving: takeNextRider toggle updates drive option", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.5)

	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.takeNextRider"]
	ok(ctl ~= nil, "drive.takeNextRider control exists")
	eq(ctl.on, true, "takeNextRider starts on")
	eq(W.Drive.Opt("takeNextRider"), true, "W.Drive.Opt('takeNextRider') starts true")

	c:scrollIntoView(ctl)
	w:advance(0.2)
	clearOfTop(c, w, st, ctl)
	assertTopmost(c, ctl, "Take the next rider while one is on the way switch")
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "takeNextRider toggled off")
	eq(W.Drive.Opt("takeNextRider"), false, "W.Drive.Opt('takeNextRider') is false")
	eq(W.Drive.opts().takeNextRider, false, "and saved as the player's own choice")

	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "takeNextRider toggled back on")
	eq(W.Drive.Opt("takeNextRider"), true, "W.Drive.Opt('takeNextRider') is true again")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Settings Window: living themes controls (colorblind, particleIntensity, themeTestBtn)", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "window", false)
	local cb = st.controls.colorblind
	local pi = st.controls.particleIntensity
	local tb = st.controls.themeTestBtn
	ok(cb ~= nil, "colorblind control exists")
	ok(pi ~= nil, "particleIntensity control exists")
	ok(tb ~= nil, "themeTestBtn control exists")

	c:scrollIntoView(cb)
	w:advance(0.2)
	clearOfTop(c, w, st, cb)
	assertTopmost(c, cb, "Colourblind-safe palette switch")
	c:clickOn(cb)
	w:advance(0.3)
	eq(W.db.colorblind, true, "colorblind toggled on")
	c:clickOn(cb)
	w:advance(0.3)
	eq(W.db.colorblind, false, "colorblind toggled back off")

	-- (the walk of tests/buttons/ clicks one control of an id: "Off" and "Medium" of this file are the effects' and the window size's too)
	for _, v in ipairs({ { 1, "off" }, { 3, "medium" } }) do
		local seg = pi and pi.buttons and pi.buttons[v[1]]
		ok(seg ~= nil, "particle intensity's segment " .. v[2])
		c:scrollIntoView(seg)
		w:advance(0.2)
		clearOfTop(c, w, st, seg)
		assertTopmost(c, seg, "Particle intensity " .. v[2])
		c:clickOn(seg)
		w:advance(0.3)
		eq(W.db.particleIntensity, v[2], "the click saves " .. v[2])
	end

	if tb and W.UI and W.UI.ThemePicker then
		c:scrollIntoView(tb)
		w:advance(0.2)
		clearOfTop(c, w, st, tb)
		assertTopmost(c, tb, "Test living effects button")
		c:clickOn(tb)
		w:advance(0.3)
		eq(W.UI.ThemePicker.IsTesting(), true, "themeTestBtn started 20s showcase")
		W.UI.ThemePicker.StopTest()
		eq(W.UI.ThemePicker.IsTesting(), false, "showcase stopped cleanly")
	end
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

-- (living themes) each skin button of Settings > Window > Living skins, clicked as the player does: the skin applies and is saved,
-- the classic look comes back by the Classic choice, no Lua errors. (The three buttons the realm-type screens show.)
local SKIN_BUTTONS = {
	{ name = "Arcane Plasma", id = "arcane_plasma" },
	{ name = "Fel Fire", id = "fel_fire" },
	{ name = "Liquid Gold", id = "liquid_gold" },
}
for _, sk in ipairs(SKIN_BUTTONS) do
	test("b20 probe: Settings Window: Living skins button " .. sk.name .. " applies the skin, Classic puts the old look back", function()
		local ctx = Lib.newWorld()
		local w, c, W = ctx.w, ctx.c, ctx.W
		local st = openSection(ctx, "window", false)
		local btn
		for _, f in ipairs(c.frames) do
			if rawget(f, "skinId") == sk.id then btn = f end
		end
		ok(btn, sk.name .. " skin button is in the Window page")
		local classic = st.controls.theme and st.controls.theme.byId and st.controls.theme.byId.classic
		ok(classic, "the Classic choice of the Theme row exists")
		eq(W.Theme.activeTheme, "classic", "the look is classic before the click")
		c:scrollIntoView(btn)
		w:advance(0.2)
		clearOfTop(c, w, st, btn)
		assertTopmost(c, btn, sk.name .. " skin button")
		c:clickOn(btn)
		w:advance(0.5)
		eq(W.Theme.activeTheme, sk.id, "the click applies the skin")
		eq(W.db.theme, sk.id, "and saves it")
		-- Classic, clicked back as the player does
		c:scrollIntoView(classic)
		w:advance(0.2)
		clearOfTop(c, w, st, classic)
		assertTopmost(c, classic, "Classic choice")
		c:clickOn(classic)
		w:advance(0.5)
		eq(W.Theme.activeTheme, "classic", "classic again")
		eq(W.db.theme, "classic", "classic saved")
		eq(#w.errors, ctx.errors0, "no Lua errors")
	end)
end

return META
