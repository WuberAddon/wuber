-- Cases taken out of tests/wuberhour/wuberhour_test.lua when version 3 was split up: they look at the screens of the part "decide" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setRealmClock(c, h, m, srvTime, pcTime)
	c.env.GetGameTime = function() return h, m end
	if srvTime ~= nil then c.env.GetServerTime = function() return srvTime end end
	if pcTime ~= nil then c.env.time = function() return pcTime end end
end

-- (2.9.1 Part C) Pop-up card contrast helpers
local function whSrgbLin(c)
	c = math.max(0, math.min(1, tonumber(c) or 0))
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end
local function whRelLum(rgb)
	return 0.2126 * whSrgbLin(rgb[1]) + 0.7152 * whSrgbLin(rgb[2]) + 0.0722 * whSrgbLin(rgb[3])
end
local function whContrast(fg, bg)
	local l1, l2 = whRelLum(fg), whRelLum(bg)
	if l1 < l2 then l1, l2 = l2, l1 end
	return (l1 + 0.05) / (l2 + 0.05)
end
local function whBlendOver(fg, bg)
	local a = fg[4] == nil and 1 or fg[4]
	return { fg[1] * a + bg[1] * (1 - a), fg[2] * a + bg[2] * (1 - a), fg[3] * a + bg[3] * (1 - a), 1 }
end
local function whPillBg(btn, panelRgb)
	local fill = btn and btn.fill
	if type(fill) == "table" and type(fill.parts) == "table" then
		local _, part = next(fill.parts)
		if part and part.GetVertexColor then
			local r, g, b, a = part:GetVertexColor()
			if r then return whBlendOver({ r, g, b, a or 1 }, panelRgb) end
		end
	end
	return panelRgb
end

test("wuberhour popup: shows at 16:15 with window closed and during active up to 17:19; blocks Mage/helper/non-captain/raid/auto/answered", function()
	local w = T.newWorld()
	local d = T.driver(w, "Pop Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC

	-- 16:14: not shown
	setRealmClock(d, 16, 14, srv - 60, srv - 60)
	eq(D.CanShowWuberHourPop(), false, "not eligible at 16:14")
	eq(D.CheckWuberHourPop(), false, "does not show at 16:14")
	eq(D.WuberHourPopShown(), false, "popup hidden at 16:14")

	-- 16:15 (pre): shows automatically via the 5s tick even with window closed
	setRealmClock(d, 16, 15, srv, srv)
	w:advance(6)
	local blk = D.WuberHourPopBlock()
	eq(D.WuberHourPopShown(), true, "popup shown at 16:15 with window closed (block=" .. tostring(blk) .. ")")
	eq(W.UI.IsShown(), false, "main window stays closed")
	local card = D.WuberHourPopCard()
	eq(card:GetName(), "WuberHourCard", "named WuberHourCard")
	ok(card.logo ~= nil and card.logo:IsShown(), "Wuber crest logo shown")
	eq(card.card.surface.edge.colour, "gold", "rounded gold edge present")
	eq(card.title:GetText(), "WUBER HOUR at 4:20", "popup title")
	eq(card.text:GetText(), "67s summons for an hour, and riders see you first.", "popup body line")
	eq(card.joinBtn.label:GetText(), "Join today", "Join today label")
	eq(card.skipBtn.label:GetText(), "Not today", "Not today label")
	eq(card.everyDayBtn.label:GetText(), "Every day", "Every day label")
	eq(W.Char().wuberHourPopDay, W.RealmDay(), "16:15 showing stamps wuberHourPopDay")
	D.HideWuberHourPop()

	-- 17:19 (still active): eligible if not yet shown or answered today
	W.Char().wuberHourPopDay = 0
	setRealmClock(d, 17, 19, srv + 3840, srv + 3840)
	eq(D.CanShowWuberHourPop(), true, "eligible at 17:19 if unanswered")
	eq(D.CheckWuberHourPop(), true, "shows at 17:19 if unanswered")
	-- Passing 17:20 hides it without answering
	setRealmClock(d, 17, 20, srv + 3900, srv + 3900)
	w:advance(6)
	eq(D.WuberHourPopShown(), false, "hides at 17:20")
	eq(W.Char().wuberHourJoinDay, 0, "did not stamp joinDay on timeout")
	eq(W.Char().wuberHourSkipDay, 0, "did not stamp skipDay on timeout")
	eq(D.CanShowWuberHourPop(), false, "not eligible at 17:20")

	-- Back to 16:15: raid mode, non-captain crew Warlock, auto on, already answered
	W.Char().wuberHourPopDay = 0
	setRealmClock(d, 16, 15, srv, srv)
	DR.SetMode("raid")
	eq(D.CanShowWuberHourPop(), false, "blocked in raid mode")
	DR.SetMode("sell")

	W.Char().captain = "Other Captain"
	eq(D.CanShowWuberHourPop(), false, "blocked for non-captain crew Warlock")
	W.Char().captain = ""

	W.Char().wuberHourAuto = true
	eq(D.CanShowWuberHourPop(), false, "blocked when wuberHourAuto is true")
	W.Char().wuberHourAuto = false

	local day = W.RealmDay()
	W.Char().wuberHourJoinDay = day
	eq(D.CanShowWuberHourPop(), false, "blocked when already joined today")
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = day
	eq(D.CanShowWuberHourPop(), false, "blocked when already skipped today")
	W.Char().wuberHourSkipDay = 0

	-- Mage never sees the pop-up
	local m = T.rider(w, "Pop Mage", { class = "MAGE" })
	T.settle(w)
	m.W.db.coach = true
	m.W.Char().frontDoor = true
	m.W.Char().wuberHourAuto = false
	m.W.Char().wuberHourJoinDay = 0
	m.W.Char().wuberHourSkipDay = 0
	setRealmClock(m, 16, 15, srv, srv)
	w:advance(6)
	eq(m.W.Driver.CanShowWuberHourPop(), false, "Mage never eligible for popup")
	eq(m.W.Driver.CheckWuberHourPop(), false, "Mage never shown popup")
	eq(m.W.Driver.WuberHourPopShown(), false, "Mage popup stays hidden")

	-- Helper role (non-Warlock in someone's crew) never sees the pop-up
	local h = T.rider(w, "Pop Helper", { class = "ROGUE" })
	T.settle(w)
	h.W.db.coach = true
	h.W.Char().frontDoor = true
	h.W.Char().captain = "Pop Lock"
	h.W.Char().wuberHourAuto = false
	setRealmClock(h, 16, 15, srv, srv)
	eq(h.W.Driver.Role(), "helper", "helper role verified")
	eq(h.W.Driver.CanShowWuberHourPop(), false, "helper never eligible for popup")
	eq(h.W.Driver.CheckWuberHourPop(), false, "helper never shown popup")

	T.clean(w)
end)

local function whSetCombat(c, on)
	c.env.InCombatLockdown = function() return on and true or false end
	c:fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

test("wuberhour popup: waits in combat, instance, battleground, flight, ride, summon, and over other cards; shows after", function()
	local w = T.newWorld()
	local d = T.driver(w, "Wait Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, D = d.W, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC
	setRealmClock(d, 16, 15, srv, srv)
	w:advance(3)
	D.HideWuberHourPop()
	W.Char().wuberHourPopDay = 0

	-- Combat (even if entered before first check): waits, then shows immediately when combat ends
	whSetCombat(d, true)
	eq(D.WuberHourPopBlock(), "combat", "blocked in combat")
	eq(D.WuberHourPopShown(), false, "hidden in combat")
	whSetCombat(d, false)
	w:advance(0.5)
	eq(D.WuberHourPopShown(), true, "shows automatically after combat ends (block=" .. tostring(D.WuberHourPopBlock()) .. ")")
	-- Entering combat hides it without answering; whPopLive brings it back even though wuberHourPopDay == today
	whSetCombat(d, true)
	eq(D.WuberHourPopShown(), false, "hides when combat starts")
	whSetCombat(d, false)
	w:advance(0.5)
	eq(D.WuberHourPopShown(), true, "comes back after combat when still unanswered")
	D.HideWuberHourPop()
	W.Char().wuberHourPopDay = 0

	-- Instance / Battleground (and ZONE_CHANGED_NEW_AREA wakes when leaving)
	local origInst = d.env.IsInInstance
	d.env.IsInInstance = function() return true, "party" end
	eq(D.WuberHourPopBlock(), "instance", "blocked in instance")
	eq(D.CheckWuberHourPop(), false, "waits in instance")
	d.env.IsInInstance = function() return true, "pvp" end
	eq(D.WuberHourPopBlock(), "battleground", "blocked in battleground")
	eq(D.CheckWuberHourPop(), false, "waits in battleground")
	d.env.IsInInstance = origInst

	-- Flight
	local origTaxi = W.OnTaxi
	W.OnTaxi = function() return true end
	eq(D.WuberHourPopBlock(), "flight", "blocked on flight")
	W.OnTaxi = origTaxi

	-- Summoning (incoming request and pending summon confirmation)
	local origInc = W.incoming
	W.incoming = { { id = "wh1" } }
	eq(D.WuberHourPopBlock(), "summoning", "blocked while incoming request")
	W.incoming = origInc

	local origConfirm = d.env.GetSummonConfirmTimeLeft
	d.env.GetSummonConfirmTimeLeft = function() return 45 end
	eq(D.WuberHourPopBlock(), "summoning", "blocked while summon confirm pending")
	d.env.GetSummonConfirmTimeLeft = origConfirm

	-- Ride
	local origRide = W.Mod("UI.Kit").rideActive
	W.Mod("UI.Kit").rideActive = function() return true end
	eq(D.WuberHourPopBlock(), "ride", "blocked during ride")
	W.Mod("UI.Kit").rideActive = origRide

	-- Another Wuber card up
	local fakeOther = d.env.CreateFrame("Frame", "WuberWeeklyCard", d.env.UIParent)
	fakeOther:Show()
	ok(D.WuberHourPopBlock() ~= nil, "blocked over WuberWeeklyCard")
	fakeOther:Hide()

	eq(D.WuberHourPopBlock(), nil, "unblocked when all clear")
	eq(D.CheckWuberHourPop(), true, "shows once clear")
	T.clean(w)
end)

test("wuberhour popup: Join/Not today/Every day/X each act once, never open window or go Open, never show twice a day or after reload", function()
	local w = T.newWorld()
	local d = T.driver(w, "Act Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC
	setRealmClock(d, 16, 15, srv, srv)
	local day = W.RealmDay()
	eq(DR.Selling(), false, "starts Closed")

	-- Join today: stamps joinDay, hides, runs once, does NOT open window or go Open, never shows again today
	eq(D.CheckWuberHourPop(), true, "popup shown for Join (block=" .. tostring(D.WuberHourPopBlock()) .. ")")
	w:advance(0.5)
	local card = D.WuberHourPopCard()
	local joinCalls = 0
	local origJoin = DR.WuberHourJoinToday
	DR.WuberHourJoinToday = function(...)
		joinCalls = joinCalls + 1
		return origJoin(...)
	end
	d:clickOn(card.joinBtn)
	local ocJoin = card.joinBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocJoin then ocJoin(card.joinBtn) end
	DR.WuberHourJoinToday = origJoin
	eq(joinCalls, 1, "Join today runs once")
	eq(W.Char().wuberHourJoinDay, day, "Join today stamps wuberHourJoinDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after Join today")
	eq(W.UI.IsShown(), false, "Join today does not open main window")
	eq(DR.Selling(), false, "Join today does not go Open")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after Join")

	-- Reload same day: saved answer persists and pop-up never re-appears
	local d2 = w:reload(d)
	setRealmClock(d2, 16, 18, srv + 180, srv + 180)
	T.settle(w)
	w:advance(6)
	eq(d2.W.Driver.WuberHourPopShown(), false, "never shows again after /reload same day")
	W, DR, D = d2.W, d2.W.Drive, d2.W.Driver
	W.UI.Toggle(false)
	card = D.WuberHourPopCard()

	-- Not today: stamps skipDay, hides, runs once
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for Not today")
	w:advance(0.5)
	local skipCalls = 0
	local origSkip = DR.WuberHourSkipToday
	DR.WuberHourSkipToday = function(...)
		skipCalls = skipCalls + 1
		return origSkip(...)
	end
	d2:clickOn(card.skipBtn)
	local ocSkip = card.skipBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocSkip then ocSkip(card.skipBtn) end
	DR.WuberHourSkipToday = origSkip
	eq(skipCalls, 1, "Not today runs once")
	eq(W.Char().wuberHourSkipDay, day, "Not today stamps wuberHourSkipDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after Not today")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after Not today")

	-- X close counts as Not today
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for X")
	w:advance(0.5)
	d2:clickOn(card.close)
	eq(W.Char().wuberHourSkipDay, day, "X close stamps wuberHourSkipDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after X")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after X")

	-- Every day link: sets wuberHourAuto = true, hides, runs once, does not open window or go Open
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for Every day")
	w:advance(0.5)
	local autoCalls = 0
	local origAuto = DR.WuberHourSetAuto
	DR.WuberHourSetAuto = function(...)
		autoCalls = autoCalls + 1
		return origAuto(...)
	end
	d2:clickOn(card.everyDayBtn)
	local ocAuto = card.everyDayBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocAuto then ocAuto(card.everyDayBtn) end
	DR.WuberHourSetAuto = origAuto
	eq(autoCalls, 1, "Every day runs once")
	eq(W.Char().wuberHourAuto, true, "Every day sets wuberHourAuto = true")
	eq(D.WuberHourPopShown(), false, "popup hidden after Every day")
	eq(W.UI.IsShown(), false, "Every day does not open main window")
	eq(DR.Selling(), false, "Every day does not go Open")
	eq(D.CheckWuberHourPop(), false, "never shows when auto is on")

	T.clean(w)
end)

test("wuberhour popup: every label has text, font, and >= 4.5:1 contrast across all 11 looks", function()
	local w = T.newWorld()
	local d = T.driver(w, "Look Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, D = d.W, d.W.Driver
	local TH = W.Theme
	local looks = {
		"classic", "daylight",
		"arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost",
		"shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
	}
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	setRealmClock(d, 16, 15, 1797783300, 1797783300)
	W.UI.Toggle(false)
	eq(D.ShowWuberHourPop(true), true, "popup opened for look sweep")
	w:advance(0.5)
	local card = D.WuberHourPopCard()

	for _, look in ipairs(looks) do
		TH.SetTheme(look)
		w:advance(0.1)
		local panelRgb = { TH.C.panel[1], TH.C.panel[2], TH.C.panel[3], 1 }
		local items = {
			{ name = "title", fs = card.title, bg = panelRgb },
			{ name = "body", fs = card.text, bg = panelRgb },
			{ name = "Join today", fs = card.joinBtn.label, bg = whPillBg(card.joinBtn, panelRgb) },
			{ name = "Not today", fs = card.skipBtn.label, bg = whPillBg(card.skipBtn, panelRgb) },
			{ name = "Every day", fs = card.everyDayBtn.label, bg = whPillBg(card.everyDayBtn, panelRgb) },
		}
		for _, it in ipairs(items) do
			local txt = it.fs:GetText()
			ok(type(txt) == "string" and #txt > 0, look .. " " .. it.name .. " has non-empty text")
			local fp, fsz = it.fs:GetFont()
			ok(type(fp) == "string" and #fp > 0 and (tonumber(fsz) or 0) > 0, look .. " " .. it.name .. " has font")
			ok(it.fs:IsVisible() == true, look .. " " .. it.name .. " is visible")
			local r, g, b, a = it.fs:GetTextColor()
			local fg = whBlendOver({ r, g, b, a or 1 }, it.bg)
			local cr = whContrast(fg, it.bg)
			ok(cr >= 4.5, string.format("%s %s contrast %.2f >= 4.5", look, it.name, cr))
		end
	end

	T.clean(w)
end)
