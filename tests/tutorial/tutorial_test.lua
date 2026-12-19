-- Fake-game tests for the First Ride Tutorial (UI.Tutorial.{Data,Practice,Overlay,Core}).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "tutorial"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function copyTable(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do
		out[k] = copyTable(v)
	end
	return out
end

-- Clear other login/first-open overlays so the tutorial's own guards are isolated.
local function quietOthers(W)
	if type(W.db) == "table" then
		W.db.coach = true
		W.db.tipsOn = false
		W.db.helperNudgeOff = true
	end
	local okc, Coach = pcall(W.Mod, "UI.Coach")
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then
		pcall(Coach.stopCoachForNow)
	end
end

local function newRider(opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, opts.name or T.TESTCHAR, opts.client)
	T.settle(w)
	w:advance(10)
	if not opts.keepOthers then
		quietOthers(r.W)
	end
	return w, r, r.W
end

local function newDriver(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = T.driver(w, opts.name or T.ANITA, opts.client or { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(10)
	if not opts.keepOthers then
		quietOthers(d.W)
	end
	return w, d, d.W
end

local function sentCounts(w, c)
	local addonN = #(w.sentAddon or {})
	local chatN = #(w.sentChat or {})
	local whisperN = 0
	if type(w.chat) == "table" then
		chatN = chatN + #w.chat
	end
	if type(w.log) == "table" then
		for _, e in ipairs(w.log) do
			if e and (e.kind == "addon" or e.type == "addon") then
				addonN = addonN + 1
			elseif e and (e.kind == "whisper" or e.type == "whisper") then
				whisperN = whisperN + 1
			end
		end
	end
	if type(c) == "table" then
		if type(c.sent) == "table" then addonN = addonN + #c.sent end
		if type(c.addonSent) == "table" then addonN = addonN + #c.addonSent end
		if type(c.chatSent) == "table" then chatN = chatN + #c.chatSent end
		if type(c.whispersSent) == "table" then whisperN = whisperN + #c.whispersSent end
	end
	return addonN, chatN, whisperN
end

---------------------------------------------------------------------------
-- Contracts & module loading
---------------------------------------------------------------------------

test("tutorial: contracts for Data, Practice, Overlay, and Core", function()
	local W1, w1 = T.contract("UI.Tutorial.Data", "tests/tutorial/tutorial_test.lua", {})
	ok(W1, "Data loaded")
	local Data = W1.Mod("UI.Tutorial.Data")
	eq(type(Data.DB), "function", "Data.DB")
	eq(type(Data.HasExistingRides), "function", "Data.HasExistingRides")
	eq(type(Data.PlayerClass), "function", "Data.PlayerClass")
	eq(type(Data.Steps), "function", "Data.Steps")
	eq(type(Data.Celebrate), "function", "Data.Celebrate")
	eq(type(Data.ValidPath), "function", "Data.ValidPath")
	T.clean(w1)

	local W2, w2 = T.contract("UI.Tutorial.Practice", "tests/tutorial/tutorial_test.lua", {})
	ok(W2, "Practice loaded")
	local Practice = W2.Mod("UI.Tutorial.Practice")
	eq(type(Practice.Start), "function", "Practice.Start")
	eq(type(Practice.Stop), "function", "Practice.Stop")
	eq(type(Practice.Advance), "function", "Practice.Advance")
	eq(type(Practice.State), "function", "Practice.State")
	eq(type(Practice.Card), "function", "Practice.Card")
	T.clean(w2)

	local W3, w3 = T.contract("UI.Tutorial.Overlay", "tests/tutorial/tutorial_test.lua", {})
	ok(W3, "Overlay loaded")
	local Overlay = W3.Mod("UI.Tutorial.Overlay")
	eq(type(Overlay.ShowStep), "function", "Overlay.ShowStep")
	eq(type(Overlay.ShowCelebrate), "function", "Overlay.ShowCelebrate")
	eq(type(Overlay.HideAll), "function", "Overlay.HideAll")
	eq(type(Overlay.ResolveTarget), "function", "Overlay.ResolveTarget")
	eq(type(Overlay.Frames), "function", "Overlay.Frames")
	T.clean(w3)

	local W4, w4 = T.contract("UI.Tutorial.Core", "tests/tutorial/tutorial_test.lua", {
		["W.UI.Tutorial"] = "table",
	})
	ok(W4, "Core loaded")
	local Core = W4.Mod("UI.Tutorial.Core")
	eq(type(Core.Why), "function", "Core.Why")
	eq(type(W4.UI.Tutorial.Start), "function", "Tutorial.Start")
	eq(type(W4.UI.Tutorial.Skip), "function", "Tutorial.Skip")
	eq(type(W4.UI.Tutorial.Replay), "function", "Tutorial.Replay")
	eq(type(W4.UI.Tutorial.Next), "function", "Tutorial.Next")
	eq(type(W4.UI.Tutorial.Stop), "function", "Tutorial.Stop")
	eq(type(W4.UI.Tutorial.StartPractice), "function", "Tutorial.StartPractice")
	eq(type(W4.UI.Tutorial.StopPractice), "function", "Tutorial.StopPractice")
	eq(type(W4.UI.Tutorial.State), "function", "Tutorial.State")
	eq(type(W4.UI.Tutorial.Command), "function", "Tutorial.Command")
	eq(type(W4.UI.Tutorial.OnRealRideDone), "function", "Tutorial.OnRealRideDone")
	T.clean(w4)
end)

test("tutorial: W.MissingParts returns empty table with full TOC loaded", function()
	local w, _, W = newRider()
	local missing = W.MissingParts()
	eq(type(missing), "table", "missing is a table")
	eq(#missing, 0, "expected 0 missing parts, got: " .. table.concat(missing, ", "))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Auto-start
---------------------------------------------------------------------------

test("tutorial: auto-starts on step 1 for new player with 0 rides", function()
	local w, _, W = newRider()
	W.db.rides = {}
	W.db.totals = { rides = 0 }
	W.db.drive = W.db.drive or {}
	W.db.drive.log = {}
	W.db.tutorial = nil

	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, true, "tutorial active")
	eq(st.path, "rider", "starts on rider path")
	eq(st.step, 1, "starts on step 1")

	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	ok(frames.card and frames.card:IsShown(), "tutorial card is shown")
	eq(frames.title and frames.title:GetText() or frames.card.title:GetText(), "Pick where you want to go", "step 1 title")
	eq(frames.card.step:GetText(), "1 / 4", "step counter")
	T.clean(w)
end)

test("tutorial: does NOT auto-start with existing rides in W.db.rides", function()
	local w, _, W = newRider()
	W.db.rides = { { dest = "Stormwind", price = 5000 } }
	W.db.tutorial = nil

	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, false, "tutorial must not auto-start with W.db.rides")
	T.clean(w)
end)

test("tutorial: does NOT auto-start with existing W.db.totals.rides", function()
	local w, _, W = newRider()
	W.db.rides = {}
	W.db.totals = { rides = 1 }
	W.db.tutorial = nil

	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, false, "tutorial must not auto-start with W.db.totals.rides = 1")
	T.clean(w)
end)

test("tutorial: does NOT auto-start with non-empty W.db.drive.log", function()
	local w, _, W = newRider()
	W.db.rides = {}
	W.db.totals = { rides = 0 }
	W.db.drive = { log = { { dest = "Orgrimmar", paid = 10000 } } }
	W.db.tutorial = nil

	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, false, "tutorial must not auto-start with W.db.drive.log entries")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Rider path (4 steps + celebration)
---------------------------------------------------------------------------

test("tutorial: rider path advances all 4 steps on real events and celebrates", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local frames = Overlay.Frames()

	-- Step 1
	eq(W.UI.Tutorial.State().step, 1, "step 1")
	eq(frames.card.title:GetText(), "Pick where you want to go", "step 1 title")

	-- Step 2 via PAGE -> confirm
	W.Fire("PAGE", "confirm")
	eq(W.UI.Tutorial.State().step, 2, "step 2 after PAGE confirm")
	eq(frames.card.title:GetText(), "Press Summon me", "step 2 title")

	-- Step 3 via RIDE -> requested
	W.Fire("RIDE", "requested")
	eq(W.UI.Tutorial.State().step, 3, "step 3 after RIDE requested")
	eq(frames.card.title:GetText(), "Click the portal when it appears", "step 3 title")

	-- Step 4 via RIDE -> arrived (also verify paying works)
	W.Fire("RIDE", "arrived")
	eq(W.UI.Tutorial.State().step, 4, "step 4 after RIDE arrived")
	eq(frames.card.title:GetText(), "Trade the driver when you arrive", "step 4 title")

	-- Celebration via RIDE -> paid
	W.Fire("RIDE", "paid")
	local st = W.UI.Tutorial.State()
	eq(st.celebrating, true, "celebrating after RIDE paid")
	eq(st.celebrated, true, "celebrated saved")
	ok(frames.celebrate and frames.celebrate:IsShown(), "celebration card shown")
	eq(frames.celebrate.title:GetText(), "First ride done!", "celebration title")

	-- Finish celebration
	W.UI.Tutorial.Next()
	st = W.UI.Tutorial.State()
	eq(st.done, true, "marked done")
	eq(st.active, false, "no longer active")
	eq(st.celebrating, false, "no longer celebrating")
	ok(not frames.celebrate:IsShown(), "celebration hidden")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Warlock Driver path (4 steps)
---------------------------------------------------------------------------

test("tutorial: driver path walks all 4 steps via DRIVE_MODE, SETTINGS, DRIVE_QUEUE, and Next", function()
	local w, _, W = newDriver()
	W.UI.Toggle(true)
	w:advance(1)

	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local frames = Overlay.Frames()
	local Data = W.Mod("UI.Tutorial.Data")
	local steps = Data.Steps("driver")
	eq(#steps, 4, "driver path has 4 steps")

	eq(W.UI.Tutorial.Start("driver", 1), true, "start driver path")
	eq(W.UI.Tutorial.State().path, "driver", "driver path active")
	eq(W.UI.Tutorial.State().step, 1, "driver step 1")
	eq(frames.card.title:GetText(), "Go open for riders", "driver step 1 title")

	-- Step 2 via DRIVE_MODE
	W.Char().drive = true
	W.Fire("DRIVE_MODE", true)
	eq(W.UI.Tutorial.State().step, 2, "driver step 2 after DRIVE_MODE")
	eq(frames.card.title:GetText(), "Set a price", "driver step 2 title")

	-- Step 3 via SETTINGS
	W.Fire("SETTINGS", "price")
	eq(W.UI.Tutorial.State().step, 3, "driver step 3 after SETTINGS")
	eq(frames.card.title:GetText(), "Accept a request", "driver step 3 title")

	-- Step 4 via DRIVE_QUEUE
	W.Fire("DRIVE_QUEUE")
	eq(W.UI.Tutorial.State().step, 4, "driver step 4 after DRIVE_QUEUE")
	eq(frames.card.title:GetText(), "Cast the summon", "driver step 4 title")

	-- Complete via Next
	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().celebrating, true, "celebrating after driver step 4")
	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().done, true, "driver tutorial done")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Mage Eats path (3 steps)
---------------------------------------------------------------------------

test("tutorial: mage eats path walks all 3 steps", function()
	local w, _, W = newRider({ client = { class = "MAGE" } })
	W.UI.Toggle(true)
	w:advance(1)

	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local frames = Overlay.Frames()
	local Data = W.Mod("UI.Tutorial.Data")
	local steps = Data.Steps("eats")
	eq(#steps, 3, "eats path has 3 steps")

	eq(W.UI.Tutorial.Start("eats", 1), true, "start eats path")
	eq(W.UI.Tutorial.State().path, "eats", "eats path active")
	eq(W.UI.Tutorial.State().step, 1, "eats step 1")
	eq(frames.card.title:GetText(), "Open Wuber Eats", "eats step 1 title")

	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().step, 2, "eats step 2")
	eq(frames.card.title:GetText(), "Pick what you make", "eats step 2 title")

	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().step, 3, "eats step 3")
	eq(frames.card.title:GetText(), "Go open for orders", "eats step 3 title")

	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().celebrating, true, "celebrating after eats step 3")
	W.UI.Tutorial.Next()
	eq(W.UI.Tutorial.State().done, true, "eats tutorial done")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Practice mode (local only: zero network, zero chat, zero saved rides/drivers)
---------------------------------------------------------------------------

test("tutorial: practice mode runs ready -> portal -> trade -> complete with zero network or DB side effects", function()
	local w, r, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	local driversBefore = 0
	for _ in pairs(W.drivers or {}) do driversBefore = driversBefore + 1 end
	local ridesBefore = #(W.db.rides or {})
	local addonBefore, chatBefore, whisperBefore = sentCounts(w, r)

	local Practice = W.Mod("UI.Tutorial.Practice")
	local stage = W.UI.Tutorial.StartPractice()
	eq(stage, "ready", "starts at ready")
	local card = Practice.Card()
	ok(card and card:IsShown(), "practice card visible")

	-- Click action button through ready -> portal -> trade -> complete
	local click = card.action:GetScript("OnClick") -- direct-click: practice card action button
	ok(type(click) == "function", "practice action has OnClick")

	click(card.action, "LeftButton")
	eq(Practice.State().stage, "portal", "advanced to portal")
	eq(W.UI.Tutorial.State().step, 3, "tutorial synced to step 3")

	click(card.action, "LeftButton")
	eq(Practice.State().stage, "trade", "advanced to trade")
	eq(W.UI.Tutorial.State().step, 4, "tutorial synced to step 4")

	click(card.action, "LeftButton")
	-- finishTutorial() stops practice (resetting stage to ready) and triggers celebration.
	eq(Practice.State().active, false, "practice closed on complete")
	eq(W.UI.Tutorial.State().celebrating, true, "celebration triggered after practice complete")

	-- Also verify standalone Practice.Start reaches stage "complete" explicitly.
	local stages = {}
	local completed = false
	eq(Practice.Start(function(s) stages[#stages + 1] = s end, function() completed = true end), "ready", "standalone starts at ready")
	eq(Practice.Advance(), "portal", "standalone advances to portal")
	eq(Practice.Advance(), "trade", "standalone advances to trade")
	eq(Practice.Advance(), "complete", "standalone advances to complete")
	eq(Practice.State().stage, "complete", "standalone stage is complete")
	eq(completed, true, "standalone onComplete fired")
	eq(table.concat(stages, ","), "ready,portal,trade,complete", "all four stages fired in order")
	Practice.Stop()

	-- Zero side effects
	local addonAfter, chatAfter, whisperAfter = sentCounts(w, r)
	eq(addonAfter, addonBefore, "ZERO addon messages sent")
	eq(chatAfter, chatBefore, "ZERO chat messages sent")
	eq(whisperAfter, whisperBefore, "ZERO whispers sent")

	local driversAfter = 0
	for _ in pairs(W.drivers or {}) do driversAfter = driversAfter + 1 end
	eq(driversAfter, driversBefore, "ZERO entries added to W.drivers")
	eq(#(W.db.rides or {}), ridesBefore, "ZERO entries added to W.db.rides")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Skip at any time
---------------------------------------------------------------------------

test("tutorial: skip marks skipped, hides frames, and never auto-starts again", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local frames = Overlay.Frames()
	ok(frames.card and frames.card:IsShown(), "card shown before skip")

	eq(W.UI.Tutorial.Skip(), true, "Skip returns true")
	eq(W.db.tutorial.skipped, true, "W.db.tutorial.skipped set")
	eq(W.UI.Tutorial.State().active, false, "inactive after skip")
	ok(not frames.card:IsShown(), "card hidden after skip")
	ok(not frames.ring:IsShown(), "ring hidden after skip")
	ok(not frames.pointer:IsShown(), "pointer hidden after skip")

	-- Reopen window: must NOT auto-start
	W.UI.Toggle(false)
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(1)
	eq(W.UI.Tutorial.State().active, false, "does not restart on window reopen")

	-- New session with same saved DB: must NOT auto-start
	local savedDB = copyTable(W.db)
	T.clean(w)

	local w2, _, W2 = newRider({ client = { saved = { Wuber = savedDB } } })
	W2.UI.Toggle(true)
	w2:advance(1)
	eq(W2.db.tutorial.skipped, true, "skipped persisted in new session")
	eq(W2.UI.Tutorial.State().active, false, "does not restart in new session with skipped DB")
	T.clean(w2)
end)

---------------------------------------------------------------------------
-- Replay via /wuber tutorial
---------------------------------------------------------------------------

test("tutorial: /wuber tutorial resets done/skipped, opens WuberFrame, and starts again", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Tutorial.Skip()
	W.db.tutorial.done = true
	W.db.tutorial.skipped = true
	W.UI.Toggle(false)
	w:advance(1)

	W.SlashCommand("tutorial")
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, true, "replayed tutorial is active")
	eq(st.done, false, "done reset")
	eq(st.skipped, false, "skipped reset")
	eq(st.path, "rider", "replay defaults to rider")
	eq(st.step, 1, "replay starts at step 1")
	ok(W.UI.state.win and W.UI.state.win:IsShown(), "WuberFrame opened by /wuber tutorial")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- /reload mid-tutorial persistence
---------------------------------------------------------------------------

test("tutorial: reload mid-tutorial resumes at saved path and step", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	W.UI.Tutorial.Start("driver", 3)
	eq(W.db.tutorial.path, "driver", "saved path driver")
	eq(W.db.tutorial.step, 3, "saved step 3")

	local savedDB = copyTable(W.db)
	T.clean(w)

	local w2, _, W2 = newRider({ client = { saved = { Wuber = savedDB } } })
	W2.UI.Toggle(true)
	w2:advance(1)

	local st = W2.UI.Tutorial.State()
	eq(st.active, true, "resumed active after reload")
	eq(st.path, "driver", "resumed saved path driver")
	eq(st.step, 3, "resumed saved step 3")
	local frames = W2.Mod("UI.Tutorial.Overlay").Frames()
	eq(frames.card.title:GetText(), "Accept a request", "resumed step 3 card text")
	T.clean(w2)
end)

---------------------------------------------------------------------------
-- Combat pause / resume
---------------------------------------------------------------------------

test("tutorial: combat hides overlay without marking done/skipped and resumes after combat", function()
	local w, r, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local frames = Overlay.Frames()
	ok(frames.card:IsShown(), "card shown before combat")

	-- Enter combat
	w:enterCombat(r)
	local st = W.UI.Tutorial.State()
	eq(st.pausedCombat, true, "paused in combat")
	eq(st.done, false, "not marked done in combat")
	eq(st.skipped, false, "not marked skipped in combat")
	ok(not frames.card:IsShown(), "card hidden during combat")

	-- Leave combat
	w:leaveCombat(r)
	st = W.UI.Tutorial.State()
	eq(st.pausedCombat, false, "resumed after combat")
	eq(st.active, true, "still active after combat")
	ok(frames.card:IsShown(), "card shown again after combat")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Reduce motion
---------------------------------------------------------------------------

test("tutorial: reduce motion shows overlay cleanly without error", function()
	local w, _, W = newRider()
	W.db.reduceMotion = true
	eq(W.Theme.ReduceMotion(), true, "T.ReduceMotion is true")

	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.active, true, "tutorial active with reduceMotion")
	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	ok(frames.card and frames.card:IsShown(), "card shown with reduceMotion")
	ok(frames.ring and frames.ring:IsShown(), "ring shown with reduceMotion")
	ok(frames.pointer and frames.pointer:IsShown(), "pointer shown with reduceMotion")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Bad saved values & combat during celebration/practice
---------------------------------------------------------------------------

test("tutorial: bogus path and out-of-range or NaN step clamp to step 1 instead of auto-completing", function()
	local w, _, W = newRider({
		saved = { tutorial = { done = false, skipped = false, path = "bogus", step = 999 } },
	})
	W.UI.Toggle(true)
	w:advance(1)

	local st = W.UI.Tutorial.State()
	eq(st.path, "rider", "bogus path sanitized to rider")
	eq(st.step, 1, "step 999 clamped to 1")
	eq(st.done, false, "not marked done")
	eq(st.celebrating, false, "not celebrating")

	-- NaN step
	W.db.tutorial.step = 0 / 0
	local db = W.Mod("UI.Tutorial.Data").DB()
	eq(db.step, 1, "NaN step sanitized to 1")
	T.clean(w)
end)

test("tutorial: combat hides practice card and resumes celebration (not step 4) on exit", function()
	local w, r, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)

	-- Practice card hides when combat starts
	eq(W.UI.Tutorial.StartPractice(), "ready", "start practice")
	local pcard = W.Mod("UI.Tutorial.Practice").Card()
	ok(pcard and pcard:IsShown(), "practice card shown")
	w:enterCombat(r)
	eq(pcard:IsShown(), false, "practice card hidden in combat")
	w:leaveCombat(r)

	-- Celebration pauses in combat and resumes celebration (not step 4) after combat
	W.UI.Tutorial.OnRealRideDone()
	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	ok(frames.celebrate and frames.celebrate:IsShown(), "celebration shown")
	w:enterCombat(r)
	eq(frames.celebrate:IsShown(), false, "celebration hidden in combat")
	w:leaveCombat(r)
	eq(W.UI.Tutorial.State().celebrating, true, "still celebrating after combat")
	ok(frames.celebrate:IsShown(), "celebration re-shown after combat")
	eq(frames.card:IsShown(), false, "step card stays hidden")
	T.clean(w)
end)
