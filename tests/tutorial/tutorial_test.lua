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
	r.tutorial = true -- (the fake game keeps the auto-start off for older tests: these opt in)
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
	d.tutorial = true -- (the fake game keeps the auto-start off for older tests: these opt in)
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

	-- Step 3 via RIDE (Net.Rides fires the ride table) -> requesting
	W.Fire("RIDE", { state = "requesting" })
	eq(W.UI.Tutorial.State().step, 3, "step 3 after RIDE requested")
	eq(frames.card.title:GetText(), "Click the portal when it appears", "step 3 title")

	-- Step 4 via RIDE -> arrived (also verify paying works)
	W.Fire("RIDE", { state = "arrived" })
	eq(W.UI.Tutorial.State().step, 4, "step 4 after RIDE arrived")
	eq(frames.card.title:GetText(), "Trade the driver when you arrive", "step 4 title")

	-- Celebration via RIDE -> done (the trip saved)
	W.Fire("RIDE", { state = "done" })
	local st = W.UI.Tutorial.State()
	eq(st.celebrating, true, "celebrating after RIDE paid")
	eq(st.celebrated, true, "celebrated saved")
	eq(st.done, true, "saved as done at once (a /reload during the celebration never starts it again)")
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

test("tutorial: driver path walks all 4 steps on the events Wuber really fires (SETTINGS drive, a price key, DRIVE_REQUEST, DRIVE_PAID)", function()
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

	-- DRIVE_MODE is the crew's sell/raid mode, not "driving on": it moves nothing
	W.Fire("DRIVE_MODE", "sell")
	eq(W.UI.Tutorial.State().step, 1, "DRIVE_MODE does not move the guide")
	-- "drive" with driving still off moves nothing
	W.Fire("SETTINGS", "drive")
	eq(W.UI.Tutorial.State().step, 1, "SETTINGS drive with driving off: still step 1")
	-- Step 2: W.SetDriving(true) sets W.Char().drive and fires SETTINGS "drive"
	W.Char().drive = true
	W.Fire("SETTINGS", "drive")
	eq(W.UI.Tutorial.State().step, 2, "driver step 2 after driving on")
	eq(frames.card.title:GetText(), "Set a price", "driver step 2 title")

	-- Step 3 via SETTINGS
	W.Fire("SETTINGS", "price")
	eq(W.UI.Tutorial.State().step, 3, "driver step 3 after SETTINGS")
	eq(frames.card.title:GetText(), "Accept a request", "driver step 3 title")

	-- Step 4 via DRIVE_REQUEST (a rider asked)
	W.Fire("DRIVE_REQUEST", { name = "Rider" })
	eq(W.UI.Tutorial.State().step, 4, "driver step 4 after DRIVE_REQUEST")
	eq(frames.card.title:GetText(), "Cast the summon", "driver step 4 title")

	-- Complete via a paid summon: no "First ride done!" celebration on the driver path
	W.Fire("DRIVE_PAID", "Rider", 10000)
	eq(W.UI.Tutorial.State().celebrating, false, "no rider celebration on the driver path")
	eq(W.UI.Tutorial.State().done, true, "driver tutorial done")
	eq(W.UI.Tutorial.State().active, false, "driver tutorial closed")
	ok(not frames.card:IsShown(), "card hidden")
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
	eq(W.UI.Tutorial.State().celebrating, false, "no rider celebration on the eats path")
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

---------------------------------------------------------------------------
-- Review fixes (2.9.0): guards, real ride states, secure targets, combat, words on solid panels
---------------------------------------------------------------------------

test("tutorial: never auto-starts inside an instance, says why, and starts once the player is out", function()
	local w, r, W = newRider()
	r.player.instance = "party"
	W.UI.Toggle(true)
	w:advance(1)
	eq(W.UI.Tutorial.State().active, false, "no auto-start in a dungeon")
	eq(W.Mod("UI.Tutorial.Core").Why(), "First ride tutorial: waits until you leave the instance.", "/wuber why names the instance")
	r.player.instance = nil
	w:advance(3)
	eq(W.UI.Tutorial.State().active, true, "starts on its own once out (a timer look while the window shows)")
	T.clean(w)
end)

test("tutorial: never auto-starts while the game's own tutorial frame is up", function()
	local w, r, W = newRider()
	local shown = true
	local env = r.env
	rawset(env, "TutorialFrame", { IsShown = function() return shown end })
	W.UI.Toggle(true)
	w:advance(1)
	eq(W.UI.Tutorial.State().active, false, "waits for the game's tutorial")
	shown = false
	w:advance(3)
	eq(W.UI.Tutorial.State().active, true, "starts after the game's tutorial closed")
	rawset(env, "TutorialFrame", nil)
	T.clean(w)
end)

test("tutorial: the retry look stops when the window is closed (no timer left running)", function()
	local w, r, W = newRider()
	r.player.instance = "party"
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Toggle(false)
	w:advance(1)
	r.player.instance = nil
	w:advance(10)
	eq(W.UI.Tutorial.State().active, false, "nothing starts while the window is closed")
	W.UI.Toggle(true)
	w:advance(1)
	eq(W.UI.Tutorial.State().active, true, "starts on the next open")
	T.clean(w)
end)

test("tutorial: a ride that ends without a trip takes the guide back to step 1; ride states of other rides are ignored", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	W.Fire("PAGE", "confirm")
	W.Fire("RIDE", { state = "accepted" })
	eq(W.UI.Tutorial.State().step, 3, "step 3 once a driver accepted")
	W.Fire("RIDE", { state = "declined" })
	eq(W.UI.Tutorial.State().step, 1, "back to step 1 after a declined ride")
	eq(W.UI.Tutorial.State().done, false, "not done")
	T.clean(w)
end)

test("tutorial: the marks never anchor to a secure button (request, summon)", function()
	local w, r, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	local Overlay = W.Mod("UI.Tutorial.Overlay")
	local req = rawget(r.env, "WuberRequestButton")
	ok(req == nil or Overlay.ResolveTarget("confirm_req") ~= req, "the request target is never WuberRequestButton")
	eq(Overlay.ResolveTarget("drive_cast"), W.UI.state.win, "the summon step points with words only (WuberDriveButton is secure)")
	for _, key in ipairs({ "home_search", "confirm_req", "ride_portal", "ride_pay", "drive_open", "drive_price", "drive_queue", "drive_cast", "eats_card", "eats_menu", "eats_deliver" }) do
		local f = Overlay.ResolveTarget(key)
		local okp, p = pcall(f.IsProtected, f)
		ok(not (okp and p), key .. ": target is a plain frame")
	end
	W.UI.Tutorial.Start("rider", 2)
	local frames = Overlay.Frames()
	local okp, p = pcall(frames.ring.IsProtected, frames.ring)
	ok(not (okp and p), "the ring is never protected")
	T.clean(w)
end)

test("tutorial: a ride finished in combat saves done and celebrates only after the fight", function()
	local w, r, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	w:enterCombat(r)
	W.Fire("RIDE", { state = "done" })
	local st = W.UI.Tutorial.State()
	eq(st.done, true, "done saved at once")
	eq(st.celebrating, true, "the celebration waits")
	ok(not (frames.celebrate and frames.celebrate:IsShown()), "nothing shows in combat")
	w:leaveCombat(r)
	ok(frames.celebrate and frames.celebrate:IsShown(), "the celebration shows after the fight")
	local click = frames.celebrate.done:GetScript("OnClick") -- direct-click: the celebration's Done pill
	click(frames.celebrate.done, "LeftButton")
	st = W.UI.Tutorial.State()
	eq(st.active, false, "closed")
	eq(st.done, true, "still done")
	ok(not frames.celebrate:IsShown(), "celebration hidden")
	T.clean(w)
end)

test("tutorial: closing the window during the celebration ends it (done, nothing left showing)", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Tutorial.OnRealRideDone()
	eq(W.UI.Tutorial.State().celebrating, true, "celebrating")
	W.UI.Toggle(false)
	w:advance(1)
	local st = W.UI.Tutorial.State()
	eq(st.celebrating, false, "celebration over")
	eq(st.done, true, "done")
	W.UI.Toggle(true)
	w:advance(1)
	eq(W.UI.Tutorial.State().active, false, "does not come back")
	T.clean(w)
end)

test("tutorial: celebration sparkles sit in their own row above the words and only fade", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Tutorial.OnRealRideDone()
	w:advance(0.5)
	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	local titleTop = frames.celebrate.title:GetTop()
	ok(titleTop ~= nil, "title placed")
	for i, dot in ipairs(frames.sparkles) do
		local bottom = dot:GetBottom()
		ok(bottom ~= nil and bottom >= titleTop, "sparkle " .. i .. " is above the title (" .. tostring(bottom) .. " >= " .. tostring(titleTop) .. ")")
	end
	T.clean(w)
end)

test("tutorial: older fake-game tests open Home without it (off unless the test opts in); Replay still starts it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	w:advance(10)
	local W = r.W
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	eq(W.UI.Tutorial.State().active, false, "no auto-start without opts.tutorial")
	eq(W.Mod("UI.Tutorial.Core").Why(), nil, "/wuber why says nothing about it")
	W.UI.Tutorial.Replay("rider")
	eq(W.UI.Tutorial.State().active, true, "Replay still starts it")
	T.clean(w)
end)

test("tutorial: the practice card shows each stage's words, and while it shows the step card has no ring or pointer", function()
	local w, _, W = newRider()
	W.UI.Toggle(true)
	w:advance(1)
	local P = W.Mod("UI.Tutorial.Practice")
	local frames = W.Mod("UI.Tutorial.Overlay").Frames()
	W.UI.Tutorial.StartPractice()
	local card = P.Card()
	ok(card:IsShown(), "practice card shown")
	ok(not frames.ring:IsShown() and not frames.pointer:IsShown(), "no ring or pointer while practising")
	eq(P.Advance(), "portal", "portal stage")
	eq(card.status:GetText(), "Practice portal ready", "portal words")
	eq(card.action.label:GetText(), "Click practice portal", "portal button")
	ok(card:IsShown(), "still shown at the portal")
	eq(W.UI.Tutorial.State().step, 3, "step card follows: 3")
	ok(not frames.ring:IsShown(), "no ring at step 3 while practising")
	eq(P.Advance(), "trade", "trade stage")
	eq(card.status:GetText(), "Practice arrival", "trade words")
	eq(card.action.label:GetText(), "Trade practice driver", "trade button")
	T.clean(w)
end)
