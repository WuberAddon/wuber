-- Module: UI.Tutorial.Core
-- Purpose: Controller for the First Ride Tutorial: auto-start guards, event advancement, combat pause/resume, and /wuber tutorial.
-- API: W.UI.Tutorial (Start, Skip, Replay, Next, Stop, StartPractice, StopPractice, State, Command, OnRealRideDone), Mod.Why,
--   Mod.AutoStartOn
-- Internals: canAutoStart, gameTutorialUp, scheduleRetry, showCurrent, showCelebration, celebrateDone, finishTutorial,
--   secondaryForStep, hookWindow
-- Uses: UI.Kit, UI.Window, UI.Tutorial.Data, UI.Tutorial.Practice, UI.Tutorial.Overlay
-- Later: UI.Tips (WuberTipCard frame name), UI.Coach (ui.coaching), Net.Rides (W.RIDE_RANK, W.RIDE_ENDED)
-- Events: listens PAGE, RIDE (the ride table), SETTINGS ("drive" and the driver's price keys), DRIVE_REQUEST, DRIVE_PAID,
--   PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED, login
-- Standalone: no
-- Test: tests/tutorial/tutorial_test.lua
-- From: new in Wuber 2.9.0
--
local _, W = ...
local Mod = W.Module("UI.Tutorial.Core", { "UI.Kit", "UI.Window", "UI.Tutorial.Data", "UI.Tutorial.Practice", "UI.Tutorial.Overlay" })
local KitMod = W.Mod("UI.Kit")
local DataMod = W.Mod("UI.Tutorial.Data")
local PracticeMod = W.Mod("UI.Tutorial.Practice")
local OverlayMod = W.Mod("UI.Tutorial.Overlay")
local ui = KitMod.ui
local UI = W.UI

local runtime = {
	active = false,
	pausedCombat = false,
	celebrating = false,
	hooked = false,
	retryPending = false,
	retries = 0,
}

-- one auto-start look every RETRY_EVERY seconds while the window shows and a passing reason holds it, at most RETRY_MAX per open
local RETRY_EVERY, RETRY_MAX = 2, 30
-- reasons that pass by themselves (a fight, the login moment, another card, a cinematic, the game's own tutorial, a dungeon)
local PASSING = { combat = true, login = true, coach = true, tip = true, other = true, cinematic = true, loading = true,
	map = true, away = true, instance = true, gametutorial = true }
-- the game's own tutorial and new-player frames, by name (read only)
local GAME_TUTORIALS = { "TutorialFrame", "NPE_TutorialMainFrame_Frame", "NPE_TutorialKeyboardMouseFrame_Frame" }

local function shownByName(name)
	local f = rawget(_G, name)
	if type(f) == "table" and type(f.IsShown) == "function" then
		local ok, sh = pcall(f.IsShown, f)
		return ok and W.Plain(sh) == true
	end
	return false
end

local function tipCardShown() return shownByName("WuberTipCard") end

local function gameTutorialUp()
	for _, name in ipairs(GAME_TUTORIALS) do
		if shownByName(name) then return true end
	end
	return false
end

local function inCombat()
	return type(W.InCombat) == "function" and W.InCombat() == true
end

local function inInstance()
	return type(W.InInstance) == "function" and W.InInstance() == true
end

local function winShown()
	return ui.win and type(ui.win.IsShown) == "function" and ui.win:IsShown() and true or false
end

local function mayOpenNow()
	if type(UI.MayOpen) == "function" then
		local ok, allowed, reason = pcall(UI.MayOpen, "tutorial")
		if ok then return allowed == true, reason end
	end
	return true, nil
end

-- Mod.AutoStartOn() -> true: the auto-start may run. (Through the module table: the fake game's older tests, whose
-- characters all look new, turn it off as they do UI.Driver's SetupDue; tests/tutorial/ opt in.)
function Mod.AutoStartOn()
	return true
end

-- Never for players with rides; never in a fight, a dungeon or while the game's own tutorial is up; only on Ride home.
local function canAutoStart()
	if not Mod.AutoStartOn() then return false, "off" end
	local db = DataMod.DB()
	if db.done then return false, "done" end
	if db.skipped then return false, "skipped" end
	if DataMod.HasExistingRides() then return false, "existing_rides" end
	if inCombat() then return false, "combat" end
	if inInstance() then return false, "instance" end
	if gameTutorialUp() then return false, "gametutorial" end
	if not winShown() then return false, "hidden" end
	if (ui.tab and ui.tab ~= "Ride") or (ui.screen and ui.screen ~= "home") or ui.settingsOpen then return false, "hidden" end
	if ui.coaching then return false, "coach" end
	if tipCardShown() then return false, "tip" end
	local okGate, reason = mayOpenNow()
	if not okGate then return false, reason or "other" end
	return true, nil
end

local showCurrent
local finishTutorial
local maybeAutoStart

local function secondaryForStep(path, index)
	if path ~= "rider" or index ~= 1 then return nil, nil, nil end
	local cls = DataMod.PlayerClass()
	if cls == "WARLOCK" then
		local secondaryTip = W.L["Switch to the Warlock driving guide."]
		return W.L["Drive"], secondaryTip, function()
			UI.Tutorial.Start("driver", 1)
		end
	elseif cls == "MAGE" then
		local secondaryTip = W.L["Switch to the Wuber Eats guide."]
		return W.L["Eats"], secondaryTip, function()
			UI.Tutorial.Start("eats", 1)
		end
	end
	local secondaryTip = W.L["Try a local practice ride with no messages sent."]
	return W.L["Practice"], secondaryTip, function()
		UI.Tutorial.StartPractice()
	end
end

-- the celebration is over (Done, Next, the window closed): everything hidden, nothing running
local function celebrateDone()
	local db = DataMod.DB()
	db.done = true
	runtime.active = false
	runtime.celebrating = false
	runtime.pausedCombat = false
	OverlayMod.HideAll()
end

local function showCelebration()
	return OverlayMod.ShowCelebrate(celebrateDone)
end

-- Ends the tutorial. It is saved as done at once (a /reload during the celebration never starts it again); the
-- celebration (rider path, once) waits for the end of a fight.
finishTutorial = function(celebrate)
	local db = DataMod.DB()
	PracticeMod.Stop()
	db.done = true
	if celebrate and not db.celebrated then
		db.celebrated = true
		runtime.active = true
		runtime.celebrating = true
		if inCombat() then
			runtime.pausedCombat = true
			OverlayMod.HideAll()
		else
			runtime.pausedCombat = false
			showCelebration()
		end
		return true
	end
	celebrateDone()
	return true
end

showCurrent = function()
	local db = DataMod.DB()
	local steps = DataMod.Steps(db.path)
	local total = #steps
	if total == 0 then return false end
	if db.step ~= db.step or db.step < 1 or db.step > total then
		db.step = 1
	end
	local step = steps[db.step]
	local secLabel, secTip, secFn = secondaryForStep(db.path, db.step)
	-- while the practice card shows, it is the thing to look at: the step card goes under it, with no ring or pointer
	local practicing = PracticeMod.State().active == true
	OverlayMod.ShowStep({
		step = step,
		index = db.step,
		total = total,
		practicing = practicing,
		secondaryLabel = secLabel,
		secondaryTip = secTip,
		onSecondary = secFn,
		onNext = function()
			UI.Tutorial.Next()
		end,
		onSkip = function()
			UI.Tutorial.Skip()
		end,
	})
	return true
end

local function startInternal(path, stepIndex)
	local db = DataMod.DB()
	if DataMod.ValidPath(path) then
		db.path = path
	elseif not DataMod.ValidPath(db.path) then
		db.path = "rider"
	end
	if type(stepIndex) == "number" and stepIndex >= 1 then
		db.step = math.floor(stepIndex)
	elseif type(db.step) ~= "number" or db.step < 1 then
		db.step = 1
	end
	runtime.active = true
	runtime.celebrating = false
	runtime.pausedCombat = false
	if inCombat() then
		runtime.pausedCombat = true
		OverlayMod.HideAll()
		return true
	end
	return showCurrent()
end

-- one more look shortly, while the window shows (a timer only, no OnUpdate; it stops when the window hides)
local function scheduleRetry(reason)
	if not PASSING[reason] or runtime.retryPending or runtime.retries >= RETRY_MAX then return end
	if type(W.After) ~= "function" then return end
	runtime.retryPending = true
	runtime.retries = runtime.retries + 1
	W.After(RETRY_EVERY, function()
		runtime.retryPending = false
		if winShown() then maybeAutoStart() end
	end)
end

maybeAutoStart = function()
	if runtime.active or runtime.pausedCombat then return end
	local ok, reason = canAutoStart()
	if ok then
		local db = DataMod.DB()
		startInternal(db.path, db.step)
	elseif winShown() then
		scheduleRetry(reason)
	end
end

local function hookWindow()
	if runtime.hooked or not ui.win or type(ui.win.HookScript) ~= "function" then return end
	runtime.hooked = true
	pcall(ui.win.HookScript, ui.win, "OnShow", function()
		runtime.retries = 0
		if runtime.active and not runtime.pausedCombat and not inCombat() then
			showCurrent()
		else
			maybeAutoStart()
		end
	end)
	pcall(ui.win.HookScript, ui.win, "OnHide", function()
		if runtime.celebrating then
			celebrateDone()
		else
			OverlayMod.HideAll()
		end
		PracticeMod.Stop()
	end)
end

local Tutorial = {}

function Tutorial.Start(path, stepIndex)
	local db = DataMod.DB()
	if db.done or db.skipped then
		-- Explicit Start() still respects done/skipped; use Replay() to reset.
		return false
	end
	return startInternal(path, stepIndex)
end

function Tutorial.Skip()
	local db = DataMod.DB()
	db.skipped = true
	runtime.active = false
	runtime.celebrating = false
	runtime.pausedCombat = false
	PracticeMod.Stop()
	OverlayMod.HideAll()
	return true
end

function Tutorial.Stop()
	runtime.active = false
	runtime.celebrating = false
	runtime.pausedCombat = false
	PracticeMod.Stop()
	OverlayMod.HideAll()
end

function Tutorial.Replay(path)
	local db = DataMod.DB()
	db.done = false
	db.skipped = false
	db.celebrated = false
	db.practice = false
	db.path = DataMod.ValidPath(path) and path or "rider"
	db.step = 1
	if ui.win and type(ui.win.IsShown) == "function" and not ui.win:IsShown() and type(UI.Toggle) == "function" then
		W.Safe("tutorial open", UI.Toggle)
	end
	hookWindow()
	return startInternal(db.path, 1)
end

function Tutorial.Next()
	if not runtime.active then return false end
	if runtime.celebrating then
		return finishTutorial(false)
	end
	local db = DataMod.DB()
	local steps = DataMod.Steps(db.path)
	if db.step >= #steps then
		-- the celebration says "First ride done!": only the rider path ends with it
		return finishTutorial(db.path == "rider")
	end
	db.step = db.step + 1
	if inCombat() then
		runtime.pausedCombat = true
		OverlayMod.HideAll()
		return true
	end
	return showCurrent()
end

function Tutorial.StartPractice()
	local stage0 = PracticeMod.Start(function(stage)
		local db = DataMod.DB()
		if not runtime.active or db.path ~= "rider" then return end
		if stage == "portal" and db.step < 3 then
			db.step = 3
			if not inCombat() then showCurrent() end
		elseif stage == "trade" and db.step < 4 then
			db.step = 4
			if not inCombat() then showCurrent() end
		end
	end, function()
		if runtime.active then
			finishTutorial(true)
		end
	end)
	if runtime.active and not runtime.celebrating and not runtime.pausedCombat and not inCombat() then showCurrent() end
	return stage0
end

function Tutorial.StopPractice()
	PracticeMod.Stop()
end

function Tutorial.OnRealRideDone()
	local db = DataMod.DB()
	if db.done or db.skipped then return false end
	if runtime.active and db.path == "rider" then
		return finishTutorial(true)
	end
	return false
end

function Tutorial.State()
	local db = DataMod.DB()
	return {
		active = runtime.active,
		pausedCombat = runtime.pausedCombat,
		celebrating = runtime.celebrating,
		path = db.path,
		step = db.step,
		done = db.done,
		skipped = db.skipped,
		practice = db.practice,
		celebrated = db.celebrated,
	}
end

function Tutorial.Command(rest)
	local arg = type(rest) == "string" and rest:gsub("^%s+", ""):gsub("%s+$", ""):lower() or ""
	if DataMod.ValidPath(arg) then
		return Tutorial.Replay(arg)
	end
	return Tutorial.Replay("rider")
end

UI.Tutorial = Tutorial

-- a /wuber why line: printed in chat, where it wraps (a self-sizing line for the text fit gate)
local function whyChat(line) return line end

-- Read-only reason line for /wuber why.
function Mod.Why()
	local db = DataMod.DB()
	if runtime.active or db.done or db.skipped then return nil end
	local ok, reason = canAutoStart()
	if ok then return nil end
	if reason == "existing_rides" then
		return whyChat(W.L["First ride tutorial: skipped because you already have rides."])
	elseif reason == "combat" then
		return whyChat(W.L["First ride tutorial: waits until combat ends."])
	elseif reason == "instance" then
		return whyChat(W.L["First ride tutorial: waits until you leave the instance."])
	elseif reason == "hidden" then
		return whyChat(W.L["First ride tutorial: shows when you open Wuber."])
	elseif reason == "coach" or reason == "tip" or reason == "other" or reason == "gametutorial" then
		return whyChat(W.L["First ride tutorial: waits for the card on screen to close."])
	elseif reason == "cinematic" then
		return whyChat(W.L["First ride tutorial: not during a cinematic."])
	elseif reason == "login" then
		return whyChat(W.L["First ride tutorial: shows a few seconds after login."])
	end
	return nil
end

local function setStep(n)
	local db = DataMod.DB()
	db.step = n
	if not runtime.pausedCombat and not inCombat() then showCurrent() end
end

-- PAGE (the page key of UI.Fold.Page: "ride", "confirm", "console", "settings", ... or nil) fires when the tab, the
-- screen or the window changes: a look for the auto-start, the rider's step 1 -> 2 on the request page, and the
-- marks placed again on the new page.
W.Listen("PAGE", function(key)
	hookWindow()
	if not runtime.active then
		maybeAutoStart()
		return
	end
	if runtime.pausedCombat or inCombat() then return end
	local db = DataMod.DB()
	if runtime.celebrating then
		showCelebration()
		return
	end
	if db.path == "rider" then
		if (ui.tab and ui.tab ~= "Ride") or ui.settingsOpen then
			OverlayMod.HideAll()
			PracticeMod.Stop()
			return
		end
		if db.step == 1 and key == "confirm" then
			db.step = 2
		end
	end
	showCurrent()
end)

-- RIDE fires with the ride table (Net.Rides): requesting .. portal -> step 3, arrived/paying -> step 4, done -> the
-- end; a ride that ended without a trip (declined, cancelled, timeout, failed) takes the guide back to step 1.
W.Listen("RIDE", function(r)
	if not runtime.active or runtime.celebrating then return end
	local db = DataMod.DB()
	if db.path ~= "rider" then return end
	if type(r) == "table" and W.ride ~= nil and r ~= W.ride then return end
	local st = (type(r) == "table" and r.state) or (type(r) == "string" and r) or (type(W.ride) == "table" and W.ride.state) or nil
	local RANK, ENDED = W.RIDE_RANK or {}, W.RIDE_ENDED or {}
	if st == "done" then
		finishTutorial(true)
		return
	end
	if ENDED[st] then
		if db.step > 1 then setStep(1) end
		return
	end
	local rank = RANK[st]
	if not rank then return end
	if rank >= (RANK.arrived or 7) then
		if db.step < 4 then setStep(4) end
	elseif db.step < 3 then
		setStep(3)
	end
end)

-- The driver path: "drive" with driving on (W.SetDriving) -> step 2; the price saved (SETTINGS "price" or a
-- "drive.*" key) -> step 3; a rider asks (DRIVE_REQUEST) -> step 4; a summon paid (DRIVE_PAID) -> the end.
W.Listen("SETTINGS", function(key)
	if not runtime.active or runtime.celebrating then return end
	local db = DataMod.DB()
	if db.path ~= "driver" then return end
	if db.step == 1 and key == "drive" then
		local okc, ch = pcall(W.Char)
		if okc and type(ch) == "table" and ch.drive == true then setStep(2) end
	elseif db.step == 2 and type(key) == "string" and (key == "price" or key:find("^drive%.") ~= nil) then
		setStep(3)
	end
end)

W.Listen("DRIVE_REQUEST", function()
	if not runtime.active or runtime.celebrating then return end
	local db = DataMod.DB()
	if db.path == "driver" and db.step == 3 then setStep(4) end
end)

W.Listen("DRIVE_PAID", function()
	if not runtime.active or runtime.celebrating then return end
	local db = DataMod.DB()
	if db.path == "driver" and db.step == 4 then finishTutorial(false) end
end)

-- (fires just before the combat lockdown: the plain frames hide while hiding is still allowed)
W.On("PLAYER_REGEN_DISABLED", function()
	if runtime.active or runtime.celebrating then
		runtime.pausedCombat = true
		OverlayMod.HideAll()
		PracticeMod.Stop()
	end
end)

W.On("PLAYER_REGEN_ENABLED", function()
	if runtime.pausedCombat then
		runtime.pausedCombat = false
		if not winShown() then return end
		if runtime.celebrating then
			showCelebration()
		elseif runtime.active then
			showCurrent()
		end
	elseif not runtime.active and winShown() then
		maybeAutoStart()
	end
end)

W.OnLogin(function()
	hookWindow()
	if winShown() then maybeAutoStart() end
end)
