-- Tests for the "Get Wuber Helper" card (UI.Bird: WuberGetHelperCard).
-- Covers every show trigger, every suppression rule (both sides), all 6 HelperStatus values,
-- SavedVariables persistence, click behaviors, MayOpen / SELF_CARDS integration, and zero outbound messages.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local DAY = 86400
local THREE_DAYS = 3 * DAY

local TITLE = "Find drivers even when channels are busy"
local BODY = "Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."

local function mkHelperData(W, now, madeAge, checkedAge)
	local rs = W.Ruleset() or "EU-PvE"
	local fac = (type(W.Faction) == "function" and W.Faction()) or "H"
	local d = {
		v = 1,
		made = now - (madeAge or 60),
		[rs] = { [fac] = { "Anita|d|1|1", "Bob|r|1|1" } },
	}
	if checkedAge ~= nil then d.checked = now - checkedAge end
	return d
end

local function setup(opts)
	opts = opts or {}
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = T.rider(w, opts.char or T.TESTCHAR, {
		class = opts.class or "WARLOCK",
		screenW = 1365,
		screenH = 768,
	})
	local W = r.W
	-- Keep the separate 60 s login nudge quiet unless a test turns it on.
	W.db.helperNudgeOff = true
	if opts.advanced ~= nil then W.db.advanced = opts.advanced end
	if opts.isMac then r.env.IsMacClient = function() return true end end
	if opts.helperData ~= nil then
		r.env.WuberHelperData = opts.helperData
		W.Mod("Net.Discovery").loadHelperList()
	end
	if opts.settle ~= false then w:advance(5) end
	return w, r, W, W.Mod("UI.Bird")
end

local function sentCount(w, fromName)
	local n = 0
	for _, k in ipairs({ "addonLog", "whispers", "chatPosts", "invites" }) do
		for _, e in ipairs(w[k] or {}) do
			if not fromName or e.from == fromName then n = n + 1 end
		end
	end
	return n
end

local function addPaidRides(W, count, baseAt)
	baseAt = baseAt or 1000000
	for i = 1, count do
		W.AddTrip({
			id = "ride-" .. i,
			at = baseAt + i * 100,
			driver = "Driver" .. i,
			driverKey = "driver" .. i,
			dest = "Orgrimmar",
			price = 5000,
		})
	end
end

local function setSelling(W, on)
	W.Drive = W.Drive or {}
	-- stub: Drive.Selling returns bool; fake game cannot toggle selling state without full driver setup
	W.Drive.Selling = function() return on end
end

local function setSignalBars(W, n)
	-- stub: UI.SignalBars returns 0-4|nil; fake game tests exact bar boundary values directly
	W.UI.SignalBars = function() return n end
end

test("helper card: exact words, layering, SELF_CARDS, MayOpen, URL copy box, close x, and zero outbound messages", function()
	local w, r, W, Bird = setup({ advanced = true })
	local sent0 = sentCount(w, W.myName)
	W.Char().helperSummons = 3

	eq(Bird.GetHelperWhy("summons"), nil, "eligible at 3 summons")
	eq(Bird.ShowGetHelper("summons"), true, "card shows")
	local c = Bird.GetHelperCard()
	ok(c and H.visible(c), "card is visible")
	eq(c:GetName(), "WuberGetHelperCard", "card frame name")
	eq(c:GetFrameStrata(), "DIALOG", "card uses DIALOG strata")
	eq(c.text:GetText(), TITLE, "exact title")
	eq(c.line:GetText(), BODY, "exact body")
	eq(c.primary.label:GetText(), "Get it", "the one gold button")
	eq(c.notNow.label:GetText(), "Not now", "exact Not now button")
	eq(c.never.label:GetText(), "Don't show again", "exact Don't show again button")

	-- SELF_CARDS & MayOpen integration
	local inSelf = false
	for _, name in ipairs(W.UI.SELF_CARDS or {}) do
		if name == "WuberGetHelperCard" then inSelf = true end
	end
	ok(inSelf, "WuberGetHelperCard registered in UI.SELF_CARDS")
	eq(W.UI.OtherCardUp("WuberOtherCard"), "WuberGetHelperCard", "OtherCardUp sees WuberGetHelperCard")
	eq(W.UI.OtherCardUp("WuberGetHelperCard"), nil, "OtherCardUp excludes itself")
	eq(W.UI.MayOpen("weekly"), true, "higher-rank weekly outranks getHelper")
	local may, why, who = W.UI.MayOpen("mageTip")
	eq(may, false, "lower-rank mageTip waits for getHelper")
	eq(why, "other", "MayOpen reason is other")
	eq(who, "getHelper", "MayOpen names getHelper")

	-- Clicking Get it hides card immediately and opens helper copy box without permanent opt-out
	r:clickOn(c.primary)
	ok(not H.visible(c), "clicking Get it hides card immediately")
	local box = W.UI.HelperCopyBox and W.UI.HelperCopyBox()
	ok(box and H.visible(box), "clicking Get it opens copy box")
	eq(box.edit:GetText(), "wuber.io/helper", "copy box holds wuber.io/helper")
	eq(W.db.helperCardOff, false, "clicking Get it does not set helperCardOff")
	eq(W.db.helperCardLaterAt, nil, "clicking Get it does not set helperCardLaterAt")
	eq(sentCount(w, W.myName), sent0, "zero outbound messages on show and Get it")

	-- Clicking close x hides without setting Not now or Don't show again
	W.UI.HideHelperCopy()
	eq(Bird.ShowGetHelper(nil, true), true, "preview shows card again")
	r:clickOn(c.x)
	w:advance(0.3)
	ok(not H.visible(c), "clicking x hides card")
	eq(W.db.helperCardOff, false, "clicking x does not set helperCardOff")
	eq(W.db.helperCardLaterAt, nil, "clicking x does not set helperCardLaterAt")
	eq(sentCount(w, W.myName), sent0, "zero outbound messages on close x")
	T.clean(w)
end)

-- Hovers a control as the mouse does and returns the shown tip's words: title, then its lines.
local function hoverWords(W, f)
	f:GetScript("OnEnter")(f)
	local tip = W.Theme.TipOwner() == f and f.wuberTip or {} -- the card is up for this control: its words
	f:GetScript("OnLeave")(f)
	local function words(x) return type(x) == "function" and x(f) or x end
	local text = words(tip.text)
	return tostring(words(tip.title)) .. (text and " | " .. text or "")
end

test("helper card: every button and icon on both Helper cards and the copy box says what it does on hover", function()
	local w, _, W, Bird = setup({ advanced = true })
	W.Char().helperSummons = 3
	eq(Bird.ShowGetHelper("summons"), true, "card shows")
	local c = Bird.GetHelperCard()
	eq(hoverWords(W, c.x), "Close | Hide this card. It can come back the next time you log in.", "close x")
	eq(hoverWords(W, c.notNow), "Not now | Hide this card. It can come back after 3 days.", "Not now")
	eq(hoverWords(W, c.never), "Don't show again | Hide this card. You won't see it again.", "Don't show again")
	eq(hoverWords(W, c.primary), "Get Wuber Helper | Shows the web address so you can copy it.", "Get it")
	Bird.HideGetHelper(true)

	local box = W.UI.ShowHelperCopy()
	eq(hoverWords(W, box.x), "Close", "copy box x")
	eq(hoverWords(W, box.edit), "Get Wuber Helper | Press Ctrl+C to copy, then paste in your browser.", "copy box address")
	W.UI.HideHelperCopy()
	T.clean(w)

	for status, tip in pairs({ none = "Get Wuber Helper | Shows the web address so you can copy it.",
		stale = "How to fix | Shows how to get it running again." }) do
		local w2, _, W2, Bird2 = setup({ advanced = true })
		W2.db.helperNudgeOff = false
		-- stub: W.HelperStatus returns status string
		W2.HelperStatus = function() return status end
		w2:advance(65)
		local n = Bird2.HelperCard()
		ok(n and H.visible(n), "login card shows for " .. status)
		eq(hoverWords(W2, n.primary), tip, status .. " main button")
		eq(hoverWords(W2, n.x), "Close | Hide this card. It can come back after 3 days.", status .. " close x")
		eq(hoverWords(W2, n.notNow), "Not now | Hide this card. It can come back after 3 days.", status .. " Not now")
		eq(hoverWords(W2, n.never), "Don't show again | Hide this card. You won't see it again.", status .. " Don't show again")
		T.clean(w2)
	end
end)

test("helper card: only shows when HelperStatus is none (never ok, stale, nolist, elsewhere, mac)", function()
	for _, status in ipairs({ "ok", "stale", "nolist", "elsewhere", "mac" }) do
		local w, _, W, Bird = setup({ advanced = true })
		W.Char().helperSummons = 3
		-- stub: W.HelperStatus returns status string; test sweeps all 5 non-"none" values
		W.HelperStatus = function() return status end
		eq(W.HelperStatus(), status, "status stubbed to " .. status)
		eq(Bird.GetHelperWhy("summons"), "helper", "blocked when status is " .. status)
		eq(Bird.ShowGetHelper("summons"), false, "ShowGetHelper refuses when status is " .. status)
		eq(Bird.ShowGetHelper(nil, true), false, "force preview also refuses when status is " .. status)
		T.clean(w)
	end

	-- Real IsMacClient() path
	do
		local w, _, W, Bird = setup({ advanced = true, isMac = true })
		W.Char().helperSummons = 3
		eq(W.HelperStatus(), "mac", "HelperStatus returns mac on Mac client")
		eq(Bird.GetHelperWhy("summons"), "helper", "blocked on Mac client")
		eq(Bird.ShowGetHelper("summons"), false, "never shows on Mac client")
		T.clean(w)
	end

	-- Real ok and stale HelperData paths
	do
		local w, r, W, Bird = setup({ advanced = true })
		local now = r.env.time()
		r.env.WuberHelperData = mkHelperData(W, now, 600, 60)
		W.Mod("Net.Discovery").loadHelperList()
		W.Char().helperSummons = 3
		eq(W.HelperStatus(), "ok", "real ok status")
		eq(Bird.ShowGetHelper("summons"), false, "never shows for ok")
		r.env.WuberHelperData = mkHelperData(W, now, 10800, 3 * 3600 + 60)
		W.Mod("Net.Discovery").loadHelperList()
		eq(W.HelperStatus(), "stale", "real stale status")
		eq(Bird.ShowGetHelper("summons"), false, "never shows for stale")
		T.clean(w)
	end
end)

test("helper card: driver 3rd completed summon trigger (DRIVE_PAID, DRIVE_RAID_DONE, crew/part/tip guards, per-char)", function()
	-- 1. DRIVE_PAID increments only mine and non-crew; shows on 3rd summon (even in Simple mode, 0 rides)
	do
		local w, r, W, Bird = setup({ advanced = false })
		-- non-mine payment ignored
		W.Fire("DRIVE_PAID", "RiderA", 5000, 0, "other", false, "t", 5000)
		eq(W.Char().helperSummons, 0, "other driver's DRIVE_PAID not counted")
		-- crewRide ignored
		W.Drive.customers = W.Drive.customers or {}
		local nowT = r.env.GetTime()
		W.Drive.customers["crewrider"] = { key = "crewrider", name = "CrewRider", state = "arrived", at = nowT, crewRide = true, paid = 5000, price = 5000 }
		W.Fire("DRIVE_PAID", "CrewRider", 5000, 0, W.myKey, true, "t", 5000)
		eq(W.Char().helperSummons, 0, "crewRide not counted")
		-- partial payment ignored until full fare, and extra tip trade not double-counted
		W.Drive.customers["partrider"] = { key = "partrider", name = "PartRider", state = "arrived", at = nowT, paid = 2000, price = 5000 }
		W.Fire("DRIVE_PAID", "PartRider", 2000, 0, W.myKey, true, "t", 5000)
		eq(W.Char().helperSummons, 0, "partial payment not counted yet")
		W.Drive.customers["partrider"].paid = 5000
		W.Fire("DRIVE_PAID", "PartRider", 3000, 0, W.myKey, true, "t", 5000)
		eq(W.Char().helperSummons, 1, "completing partial payment counts once")
		W.Drive.customers["partrider"].paid = 5500
		W.Fire("DRIVE_PAID", "PartRider", 500, 500, W.myKey, true, "t", 5000)
		eq(W.Char().helperSummons, 1, "second tip trade not double-counted")
		W.Drive.customers["crewrider"] = nil
		W.Drive.customers["partrider"] = nil
		-- Dismiss any rank/celebration card triggered by summon #1
		w:advance(10)
		if W.UI.state and W.UI.state.rankCard and W.UI.state.rankCard:IsShown() then W.UI.state.rankCard:Hide() end
		eq(Bird.GetHelperWhy("summons"), "summons count", "1 summon blocked")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "hidden after 1st summon")

		-- 2nd summon
		W.Fire("DRIVE_PAID", "RiderTwo", 5000, 0, W.myKey, true, "t", 5000)
		w:advance(10)
		if W.UI.state and W.UI.state.rankCard and W.UI.state.rankCard:IsShown() then W.UI.state.rankCard:Hide() end
		eq(W.Char().helperSummons, 2, "2nd summon counted")
		eq(Bird.GetHelperWhy("summons"), "summons count", "2 summons blocked")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "hidden after 2nd summon")

		-- 3rd summon while a transient blocker (TradeFrame) holds it: retries and shows once clear (even in Simple mode, 0 rides)
		local tf = r.env.CreateFrame("Frame", "TradeFrame", r.env.UIParent)
		tf:Show()
		local sentBefore3 = sentCount(w, W.myName)
		W.Fire("DRIVE_PAID", "RiderThree", 5000, 0, W.myKey, true, "t", 5000)
		eq(W.Char().helperSummons, 3, "3rd summon counted")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "held while TradeFrame open")
		tf:Hide()
		if W.UI.state and W.UI.state.rankCard and W.UI.state.rankCard:IsShown() then W.UI.state.rankCard:Hide() end
		-- Payment toast from DRIVE_PAID holds the card briefly (UI.ToastMatters); advancing lets retry show once clear
		w:advance(10)
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "retries and shows on 3rd completed summon once clear")
		eq(sentCount(w, W.myName), sentBefore3, "zero outbound messages on DRIVE_PAID trigger and show")
		T.clean(w)
	end

	-- 2. DRIVE_RAID_DONE counts only own claim (or unclaimed nil) and triggers on 3rd
	do
		local w, _, W, Bird = setup({ advanced = false })
		W.Fire("DRIVE_RAID_DONE", "Raider0", "SomeoneElse")
		eq(W.Char().helperSummons, 0, "another claimer's raid summon ignored")
		W.Fire("DRIVE_RAID_DONE", "Raider1", W.myName)
		W.Fire("DRIVE_RAID_DONE", "Raider2", nil)
		eq(W.Char().helperSummons, 2, "2 raid summons counted")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "not shown after 2 raid summons")
		W.Fire("DRIVE_RAID_DONE", "Raider3", W.myName)
		eq(W.Char().helperSummons, 3, "3rd raid summon counted")
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "shown on 3rd raid summon")
		T.clean(w)
	end

	-- 3. Summon count is per character (W.Char)
	do
		local w, _, W, Bird = setup({ advanced = true })
		W.Char().helperSummons = 3
		eq(Bird.GetHelperWhy("summons"), nil, "char 1 has 3 summons")
		W.myName, W.myKey = "AltLock", "altlock"
		eq(W.Char().helperSummons, 0, "alt character starts at 0 summons")
		eq(Bird.GetHelperWhy("summons"), "summons count", "alt character blocked")
		T.clean(w)
	end
end)

test("helper card: driver open + quiet server trigger (0-1 bars vs 2-4 bars, closed vs open, DRIVE_MODE & SETTINGS)", function()
	-- Closed + quiet -> blocked
	do
		local w, _, W, Bird = setup({ advanced = false })
		setSelling(W, false)
		setSignalBars(W, 0)
		eq(Bird.GetHelperWhy("quiet"), "not open", "closed driver blocked even at 0 bars")
		W.Fire("DRIVE_MODE", "sell")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "DRIVE_MODE closed does not show")
		T.clean(w)
	end

	-- Open + 2, 3, 4 bars, or nil -> blocked
	for _, bars in ipairs({ 2, 3, 4 }) do
		local w, _, W, Bird = setup({ advanced = false })
		setSelling(W, true)
		setSignalBars(W, bars)
		eq(Bird.GetHelperWhy("quiet"), "not quiet", "blocked at " .. bars .. " bars")
		W.Fire("SETTINGS", "drive")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "not shown at " .. bars .. " bars")
		T.clean(w)
	end
	do
		local w, _, W, Bird = setup({ advanced = false })
		setSelling(W, true)
		setSignalBars(W, nil)
		eq(Bird.GetHelperWhy("quiet"), "not quiet", "blocked when signal bars unknown")
		T.clean(w)
	end

	-- Open + 1 bar via DRIVE_MODE -> shows (zero messages)
	do
		local w, _, W, Bird = setup({ advanced = false })
		local sent0 = sentCount(w, W.myName)
		setSelling(W, true)
		setSignalBars(W, 1)
		eq(Bird.GetHelperWhy("quiet"), nil, "eligible when open and 1 bar")
		W.Fire("DRIVE_MODE", "sell")
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "DRIVE_MODE open + 1 bar shows card")
		eq(sentCount(w, W.myName), sent0, "zero outbound messages on DRIVE_MODE trigger")
		T.clean(w)
	end

	-- Open + 0 bars via SETTINGS "drive" -> shows
	do
		local w, _, W, Bird = setup({ advanced = false })
		setSelling(W, true)
		setSignalBars(W, 0)
		W.Fire("SETTINGS", "drive")
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "SETTINGS drive open + 0 bars shows card")
		T.clean(w)
	end

	-- Unrelated SETTINGS key does not trigger
	do
		local w, _, W, Bird = setup({ advanced = false })
		setSelling(W, true)
		setSignalBars(W, 0)
		W.Fire("SETTINGS", "sound")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "unrelated SETTINGS key does not trigger")
		T.clean(w)
	end
end)

test("helper card: rider 2nd completed ride trigger and Simple mode first-ride guard", function()
	-- Advanced mode: 0 -> blocked, 1 -> blocked, 2 -> shows
	do
		local w, _, W, Bird = setup({ advanced = true })
		local sent0 = sentCount(w, W.myName)
		eq(Bird.GetHelperWhy("rider"), "rider count", "0 rides blocked in Advanced")
		eq(Bird.GetHelperWhy(), "rider count", "auto trigger at 0 rides blocked in Advanced")
		addPaidRides(W, 1)
		W.Fire("RIDE", { state = "done" })
		eq(Bird.GetHelperWhy("rider"), "rider count", "1 ride blocked in Advanced")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "not shown after 1st ride in Advanced")
		-- unpaid and crewRide ignored even with 2 paid rides
		addPaidRides(W, 1, 2000000)
		W.Fire("RIDE", { state = "done", unpaid = true })
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "unpaid RIDE does not trigger")
		W.Fire("RIDE", { state = "done", crewRide = true })
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "crewRide RIDE does not trigger")
		-- real 2nd paid ride completion
		W.Fire("RIDE", { state = "done" })
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "shown after 2nd completed ride in Advanced")
		eq(sentCount(w, W.myName), sent0, "zero outbound messages on RIDE trigger")
		T.clean(w)
	end

	-- Simple mode: explicit guard blocks 0 and 1st ride ("simple first ride"), allows 2nd ride
	do
		local w, _, W, Bird = setup({ advanced = false })
		eq(W.Advanced(), false, "in Simple mode")
		eq(Bird.GetHelperWhy("rider"), "simple first ride", "0 rides blocked by simple first ride guard")
		eq(Bird.GetHelperWhy(), "simple first ride", "auto trigger blocked by simple first ride guard")
		addPaidRides(W, 1)
		W.Fire("RIDE", { state = "done" })
		eq(Bird.GetHelperWhy("rider"), "simple first ride", "1st ride blocked by explicit simple first ride guard")
		ok(not (Bird.GetHelperCard() and H.visible(Bird.GetHelperCard())), "never shown on Simple mode first ride")
		-- Driver with 3 summons taking their own 1st rider ride in Simple mode -> still blocked on rider trigger
		W.Char().helperSummons = 3
		eq(Bird.GetHelperWhy("rider"), "simple first ride", "Simple mode first ride blocks rider trigger even with 3 summons")
		W.Char().helperSummons = 0
		addPaidRides(W, 1, 2000000)
		W.Fire("RIDE", { state = "done" })
		ok(Bird.GetHelperCard() and H.visible(Bird.GetHelperCard()), "shown after 2nd completed ride in Simple mode")
		T.clean(w)
	end
end)

test("helper card: suppression rules (session, combat, instance/BG/raid, ride/booking/trade/summon/invite/screens/cards/MayOpen)", function()
	-- Session cap: once per login session even if DB cleared
	do
		local w, _, W, Bird = setup({ advanced = true })
		W.Char().helperSummons = 3
		eq(Bird.ShowGetHelper("summons"), true, "first show succeeds")
		Bird.HideGetHelper(true)
		W.db.helperCardLaterAt = nil
		W.db.helperCardOff = false
		eq(Bird.GetHelperWhy("summons"), "session", "second show same session blocked")
		eq(Bird.ShowGetHelper("summons"), false, "ShowGetHelper refuses second show in same session")
		T.clean(w)
	end

	-- Combat, instance, battleground, raid
	do
		local w, r, W, Bird = setup({ advanced = true })
		W.Char().helperSummons = 3

		r.env.InCombatLockdown = function() return true end
		eq(Bird.GetHelperWhy("summons"), "combat", "blocked in combat")
		r.env.InCombatLockdown = function() return false end

		local origInCombat = W.InCombat
		-- stub: W.InCombat returns bool; test checks W.InCombat path separately from InCombatLockdown
		W.InCombat = function() return true end
		eq(Bird.GetHelperWhy("summons"), "combat", "blocked in W.InCombat")
		W.InCombat = origInCombat

		for _, kind in ipairs({ "party", "pvp", "raid", "arena" }) do
			r.env.IsInInstance = function() return true, kind end
			eq(Bird.GetHelperWhy("summons"), "instance", "blocked in " .. kind .. " instance")
		end
		r.env.IsInInstance = function() return false, "none" end

		r.env.IsInRaid = function() return true end
		eq(Bird.GetHelperWhy("summons"), "instance", "blocked in raid group")
		r.env.IsInRaid = function() return false end

		eq(Bird.GetHelperWhy("summons"), nil, "allowed once combat/instance/raid clear")
		T.clean(w)
	end

	-- Active ride, booking, TradeFrame, summon confirm (timer & popup), party invite popup
	do
		local w, r, W, Bird = setup({ advanced = true })
		W.Char().helperSummons = 3

		for _, st in ipairs({ "requesting", "accepted", "summoning", "portal", "arrived", "paying" }) do
			W.ride = { state = st, driver = "Anita", dest = "Orgrimmar", price = 5000 }
			eq(Bird.GetHelperWhy("summons"), "ride", "blocked during active ride state " .. st)
		end
		W.ride = { state = "done" }
		eq(Bird.GetHelperWhy("summons"), nil, "ended ride does not block")
		W.ride = nil

		local origBooking = W.Booking
		W.Booking = { State = function() return { active = true } end }
		eq(Bird.GetHelperWhy("summons"), "booking", "blocked during active booking")
		W.Booking = origBooking

		local tf = r.env.CreateFrame("Frame", "TradeFrame", r.env.UIParent)
		tf:Show()
		eq(Bird.GetHelperWhy("summons"), "trade", "blocked while TradeFrame is shown")
		tf:Hide()

		r.env.GetSummonConfirmTimeLeft = function() return 60 end
		eq(Bird.GetHelperWhy("summons"), "summon", "blocked while summon confirm timer active")
		r.env.GetSummonConfirmTimeLeft = function() return 0 end

		local origFind = r.env.StaticPopup_FindVisible
		r.env.StaticPopup_FindVisible = function(which)
			if which == "CONFIRM_SUMMON" then return {} end
			return nil
		end
		eq(Bird.GetHelperWhy("summons"), "summon", "blocked while CONFIRM_SUMMON popup visible")
		r.env.StaticPopup_FindVisible = function(which)
			if which == "PARTY_INVITE" then return {} end
			return nil
		end
		eq(Bird.GetHelperWhy("summons"), "invite", "blocked while PARTY_INVITE popup visible")
		r.env.StaticPopup_FindVisible = origFind

		eq(Bird.GetHelperWhy("summons"), nil, "allowed once ride/trade/summon/invite clear")
		T.clean(w)
	end

	-- Click-requiring Wuber screens (found / confirm / finding), other cards, MayOpen (login, map, cinematic), MAYOPEN_CLOSED & PAGE hide
	do
		local w, r, W, Bird = setup({ advanced = true, settle = false })
		W.Char().helperSummons = 3
		eq(Bird.GetHelperWhy("summons"), "login", "blocked in first seconds after login")
		w:advance(5)

		local prevIsShown = W.UI.IsShown
		-- stub: UI.IsShown returns bool; test isolates screen state without opening full window
		W.UI.IsShown = function() return true end
		local st = W.UI.state
		local prevTab, prevScreen, prevSet = st.tab, st.screen, st.settingsOpen
		st.tab, st.settingsOpen = "Ride", false
		for _, scr in ipairs({ "found", "confirm", "finding", "pay", "arrived", "place" }) do
			st.screen = scr
			eq(Bird.GetHelperWhy("summons"), "clickScreen", "blocked on Ride/" .. scr)
		end
		st.screen = "done"
		eq(Bird.GetHelperWhy("summons"), nil, "allowed on Ride/done")
		st.tab = "Drive"
		eq(Bird.GetHelperWhy("summons"), nil, "allowed on Drive tab")
		st.tab, st.screen, st.settingsOpen = prevTab, prevScreen, prevSet
		W.UI.IsShown = prevIsShown

		local prevEats = W.UI.EatsLive
		-- stub: UI.EatsLive returns bool; test checks live Wuber Eats suppression directly
		W.UI.EatsLive = function() return true end
		eq(Bird.GetHelperWhy("summons"), "clickScreen", "blocked when Wuber Eats is live")
		W.UI.EatsLive = prevEats

		local prevToast = W.UI.ToastMatters
		-- stub: UI.ToastMatters returns bool; test checks active non-news toast suppression directly
		W.UI.ToastMatters = function() return true end
		eq(Bird.GetHelperWhy("summons"), "clickScreen", "blocked when an important toast is up")
		W.UI.ToastMatters = prevToast

		local origQuiet = W.QuietWhy
		-- stub: W.QuietWhy returns reason|nil; test checks GATE.calm quiet-state suppression
		W.QuietWhy = function() return "away" end
		eq(Bird.GetHelperWhy("summons"), "away", "blocked by GATE.calm when away/loading")
		W.QuietWhy = origQuiet

		local other = r.env.CreateFrame("Frame", "WuberWeeklyCard", r.env.UIParent)
		other:Show()
		eq(Bird.GetHelperWhy("summons"), "card", "blocked when another self-card is shown")
		other:Hide()

		local map = r.env.CreateFrame("Frame", "WorldMapFrame", r.env.UIParent)
		map:Show()
		eq(Bird.GetHelperWhy("summons"), "map", "blocked when WorldMapFrame is open")
		map:Hide()

		r:fire("CINEMATIC_START")
		eq(Bird.GetHelperWhy("summons"), "cinematic", "blocked during cinematic")
		r:fire("CINEMATIC_STOP")

		eq(Bird.ShowGetHelper("summons"), true, "shows when clear")
		local c = Bird.GetHelperCard()
		ok(H.visible(c), "visible before MAYOPEN_CLOSED")
		W.Fire("MAYOPEN_CLOSED", "combat")
		ok(not H.visible(c), "MAYOPEN_CLOSED hides shown card")

		eq(Bird.ShowGetHelper(nil, true), true, "preview shows card again")
		-- stub: UI.IsShown returns bool; test checks PAGE hide while window is shown
		W.UI.IsShown = function() return true end
		st.tab, st.settingsOpen, st.screen = "Ride", false, "found"
		W.Fire("PAGE", "found")
		ok(not H.visible(c), "PAGE moving to pay/found hides shown card")
		st.tab, st.screen, st.settingsOpen = prevTab, prevScreen, prevSet
		W.UI.IsShown = prevIsShown
		T.clean(w)
	end
end)

test("helper card: Not now hides for 3 days, Don't show again hides forever on account, zero outbound messages", function()
	-- Not now: 3 * 86400 s cooldown
	do
		local w, r, W, Bird = setup({ advanced = true })
		local sent0 = sentCount(w, W.myName)
		W.Char().helperSummons = 3
		eq(Bird.ShowGetHelper("summons"), true, "card shows")
		local c = Bird.GetHelperCard()
		local clickedAt = r.env.time()
		r:clickOn(c.notNow)
		w:advance(0.3)
		ok(not H.visible(c), "Not now hides card")
		eq(W.db.helperCardLaterAt, clickedAt, "Not now saves timestamp in W.db.helperCardLaterAt")
		eq(sentCount(w, W.myName), sent0, "zero outbound messages on Not now")

		-- Simulate fresh login sessions by checking GetHelperWhy(nil, false) vs force=false
		-- Use a second world with saved helperCardLaterAt for true fresh-session checks:
		do
			local w2, r2, W2, Bird2 = setup({ advanced = true })
			W2.Char().helperSummons = 3
			W2.db.helperCardLaterAt = r2.env.time() - (THREE_DAYS - 1)
			eq(Bird2.GetHelperWhy("summons"), "later", "blocked 1 s before 3 days")
			eq(Bird2.ShowGetHelper("summons"), false, "ShowGetHelper refuses within 3 days")
			W2.db.helperCardLaterAt = r2.env.time() - THREE_DAYS
			eq(Bird2.GetHelperWhy("summons"), nil, "allowed once 3 full days have passed")
			eq(Bird2.ShowGetHelper("summons"), true, "shows again after 3 full days")
			T.clean(w2)
		end
		T.clean(w)
	end

	-- Don't show again: account-wide boolean
	do
		local w, r, W, Bird = setup({ advanced = true })
		local sent0 = sentCount(w, W.myName)
		W.Char().helperSummons = 3
		eq(Bird.ShowGetHelper("summons"), true, "card shows")
		local c = Bird.GetHelperCard()
		r:clickOn(c.never)
		w:advance(0.3)
		ok(not H.visible(c), "Don't show again hides card")
		eq(W.db.helperCardOff, true, "Don't show again saves W.db.helperCardOff = true")
		eq(sentCount(w, W.myName), sent0, "zero outbound messages on Don't show again")

		-- Fresh session, even 30 days later and on another character: stays blocked
		do
			local w2, r2, W2, Bird2 = setup({ advanced = true, char = "AltLock" })
			W2.Char().helperSummons = 10
			W2.db.helperCardOff = true
			W2.db.helperCardLaterAt = r2.env.time() - (30 * DAY)
			eq(Bird2.GetHelperWhy("summons"), "off", "blocked permanently after Don't show again")
			eq(Bird2.ShowGetHelper("summons"), false, "ShowGetHelper refuses after Don't show again")
			T.clean(w2)
		end
		T.clean(w)
	end
end)
