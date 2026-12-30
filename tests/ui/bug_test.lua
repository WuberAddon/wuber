-- Tests of UI.Bug (2.3.2, R3): /wuber bug makes a report to copy. Loaded by tests/run.lua with
-- its helper table T.
--   The contract; the report has every field (version, build, scale, folded, role, open, the
--   errors, the inner events); other players' names become "driver1", "rider1", "player1" (the same
--   name the same label); nothing from chat; nothing is sent; /wuber bug and the one row in Settings
--   open it; every control has a tooltip. (What the text says about faults: v3_shell/bugtext_test.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

local function sent(w)
	return #w.addonLog + #w.whispers + #(w.chatPosts or {})
end

test("ui.bug: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("UI.Bug", "tests/ui/bug_test.lua", {
		["UI.Bug"] = "table", ["UI.Bug.Open"] = "function", ["UI.Bug.Close"] = "function",
		["UI.Bug.Shown"] = "function", ["UI.Bug.Report"] = "function",
		["W.errorLog"] = "table", ["W.eventLog"] = "table",
	})
	ok(W, "loaded")
	T.clean(w)
end)

test("ui.bug: the report has every field, the last errors and events, and what happened", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	for i = 1, 12 do W.Error("test", "boom " .. i) end
	W.Error("test", "boom 12")
	for i = 1, 25 do W.Fire("BUG_TEST_" .. i) end
	W.Fire("BUG_TEST_25")
	local text = W.UI.Bug.Report()
	for _, part in ipairs({ "Wuber " .. W.VERSION, "\nGame: ", "UI scale ", "Wuber closed and folded",
		"\nRole: rider", "\nMe: ", "\nError ", "\nInner events: ", "\nLog (" }) do
		ok(has(text, part), "the report has " .. part .. "\n" .. text)
	end
	ok(text:find("\nError [^\n]*%(x2%): test: boom 12\n"), "a repeat only counts")
	eq(select(2, text:gsub("\nError ", "")), 3, "the last three stand in the head")
	ok(has(text, "error test boom 3\n"), "the 10th last error is in the log")
	ok(has(text, "BUG_TEST_25 (x2)") and has(text, "BUG_TEST_7 "), "the last 20 events")
	ok(not has(text, "BUG_TEST_5 "), "only the last 20 events")
	-- a driver's report says driver and whether the service is open
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local dt = d.W.UI.Bug.Report("")
	ok(has(dt, "Role: driver"), "a Warlock is a driver: " .. dt)
	ok(dt:find("\nRole: driver[^\n]*, closed") or dt:find("\nRole: driver[^\n]*, open"), "open or closed")
	W.lastError = nil
	T.clean(w)
end)

test("ui.bug: other players' names become driver1, rider1 and so on; nothing from chat", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	local b = T.driver(w, T.BOB)
	T.settle(w)
	d.W.Char().drive = true
	b.W.Char().drive = true
	w:advance(40)
	local W = r.W
	ok(W.drivers and next(W.drivers), "drivers heard")
	W.Error("RIDE", "Anita Lift's ride: no reply from Bob Stone")
	W.Error("RIDE", "again Anita-Lift")
	w:chatFrom(T.CAL, "WTB summon to Ratchet zebrafish", "CHANNEL", "Trade")
	W.Debug("advert", "posted in Trade: summons to Ratchet aardvark")
	w:advance(2)
	W.Error("RIDE", "Anita Lift invited me, then Bob left. I am Wuber TestCharacter.")
	local text = W.UI.Bug.Report()
	for _, name in ipairs({ "Anita", "Bob", "Stone", "TestCharacter", "Lift" }) do
		ok(not has(text, name), "no " .. name .. " in the report:\n" .. text)
	end
	local one, two = text:match("(driver%d)'s ride: no reply from (driver%d)")
	ok(one and one ~= two, "each name a label")
	ok(has(text, "again " .. one), "the same name, the same label")
	ok(has(text, one .. " invited me, then " .. two .. " left"), "by the first name too")
	ok(has(text, "I am me."), "your own name is me")
	ok(not has(text, "zebrafish") and not has(text, "aardvark") and not has(text, "WTB"), "nothing from chat")
	W.lastError = nil
	-- a driver's riders (DR.customers) are left out too
	d.W.Drive.customers["cal brown"] = { key = "cal brown", name = T.CAL }
	d.W.Error("trade", "Cal Brown paid twice")
	local dt = d.W.UI.Bug.Report("")
	ok(not has(dt, "Cal") and has(dt, "rider1 paid twice"), "a rider's name is left out: " .. dt)
	d.W.Drive.customers["cal brown"] = nil
	d.W.lastError = nil
	T.clean(w)
end)

test("ui.bug: a driver left out of the lists (2.9.6) has a label too", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.hiddenDrivers["dan driver"] = { key = "dan driver", name = "Dan Driver", addr = "Dan Driver" }
	W.Error("test", "Dan Driver's row is broken")
	W.Error("test", "Dan Driver left")
	local text = W.UI.Bug.Report()
	ok(not has(text, "Dan") and has(text, "player1's row is broken") and has(text, "player1 left"), text)
	W.lastError = nil
	T.clean(w)
end)

test("ui.bug: two-letter names, whole and capitalised only; Name-Realm in errors (review)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB)   -- (the default rider is the test character, whose first name "Wuber" the report would hide inside "Wuber/UI/Bug.lua")
	T.settle(w)
	local W = r.W
	W.db.hidden["Al"] = true
	W.Error("RIDE", "Al left; an alpaca, al dente, Halo, Al")
	W.Error("net", "whisper to Zed-Argent failed; Zed-Argent again; DRIVE-STATE; Wuber/UI/Bug.lua")
	W.Error("RIDE", "Al said hi to all at Algalon")
	local text = W.UI.Bug.Report()
	ok(has(text, "player1 left; an alpaca, al dente, Halo, player1"), "only the whole, capitalised Al:\n" .. text)
	ok(has(text, "player1 said hi to all at Algalon"), "there too")
	ok(has(text, "whisper to player2 failed; player2 again; DRIVE-STATE; Wuber/UI/Bug.lua"), "Name-Realm is a player, the same label:\n" .. text)
	ok(not has(text, "Zed") and not has(text, "Argent"), "no Zed-Argent")
	W.db.hidden["Al"] = nil
	W.lastError = nil
	T.clean(w)
end)

test("ui.bug: W.Fire's repeats only count (no new entry)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	W.Fire("BUG_REPEAT")
	local log = W.eventLog
	local last, n = log[#log], #log
	for _ = 1, 50 do W.Fire("BUG_REPEAT") end
	eq(#log, n, "no new entries")
	ok(log[#log] == last and last.n == 51, "the same entry counts: " .. tostring(last.n))
	T.clean(w)
end)

test("ui.bug: /wuber bug opens it, the box holds the report, it says where to paste it, nothing is sent", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W, UI = r.W, r.W.UI
	local before = sent(w)
	W.SlashCommand("bug")
	ok(UI.Bug.Shown(), "/wuber bug opens it")
	w:advance(3) -- the sheet rises before the player can reach its buttons
	local f = UI.Bug.frame
	ok(f and H.visible(f), "the window shows")
	ok(#r:findText("2. Paste it at " .. UI.Bug.PAGE, true, true) > 0, "it says where to paste it")
	eq(UI.Bug.PAGE, "wuber.io/bug", "the one place")
	ok(#r:findText("iscord", true, true) == 0, "and no other")
	ok(has(f.copy:Text(), "Wuber " .. W.VERSION), "the copy box holds the report")
	ok(f.copy.edit:HasFocus(), "the copy box has the focus (Ctrl+C)")
	local all
	local real = f.copy.edit.HighlightText
	f.copy.edit.HighlightText = function(self, ...) all = select("#", ...) == 0 return real(self, ...) end
	-- the copy box is read-only: typing puts the report back, selected again
	r:type(f.copy.edit, "rubbish", false)
	ok(has(f.copy:Text(), "Wuber " .. W.VERSION) and not has(f.copy:Text(), "rubbish"), "read-only")
	ok(all, "all of it is selected again")
	eq(sent(w), before, "nothing sent (no addon message, whisper or chat)")
	for _, c in ipairs({ f.copy.edit, f.close }) do
		ok(c.wuberTip and c.wuberTip.title, "every control has a tooltip")
	end
	r:click(f.close)
	ok(not UI.Bug.Shown(), "Close closes it")
	W.Error("test", "a new one")
	W.SlashCommand("bug")
	ok(UI.Bug.Shown(), "opens again")
	ok(has(f.copy:Text(), "test: a new one"), "a fresh report each time")
	r:pressEscape()
	ok(not UI.Bug.Shown(), "Escape closes it")
	eq(sent(w), before, "still nothing sent")
	W.lastError = nil
	T.clean(w)
end)

test("ui.bug: Bug report, the first row of Settings, opens it; Help and This window have none", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	r.W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	-- (the Settings diet) the row on This window left; the one on the folded home stays
	UI.OpenSettings("window")
	w:advance(1)
	ok(UI.settings.controls.bug == nil, "no row for it on This window any more")
	UI.settings.view = "home"
	UI.LayoutSettings()
	local b = UI.settings.find and UI.settings.find.bug
	ok(b and H.visible(b), "Bug report on the Settings home")
	ok(b.wuberTip, "it has a tooltip")
	r:clickOn(b) -- (in sight without a scroll: the click goes where the mouse is)
	ok(UI.Bug.Shown(), "the row opens it")
	UI.Bug.Close()
	UI.OpenHelp("settings")
	w:advance(1)
	eq(UI.settings.help.bug, nil, "(3.0.0) one way in: none in Help")
	eq(#r:findText("ug report", false, true) + #r:findText("Report a bug", false, true) + #r:findText("netreport", false, true), 0, "and no word of it there")
	T.clean(w)
end)

test("ui.bug: #952 Bug and Improve sheets draw strictly above driver status strip, fare button, and docked Drive button", function()
	local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local function z(fr)
		return (STRATA[fr:GetFrameStrata()] or 0) * 100000 + (fr:GetFrameLevel() or 0)
	end
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, UI = d.W, d.W.UI
	W.Char().wizard = true
	W.Driver.SetOnline(true)
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(3)
	local v = W.Driver.ui and W.Driver.ui.console
	local btn = d.env.WuberDriveButton
	ok(v and v.statusBox and H.visible(v.statusBox), "control: driver statusBox is visible")
	ok(v.fare and H.visible(v.fare), "control: driver fare button is visible")
	ok(W.Drive.Button.Docked() and btn and btn:IsShown(), "control: big Drive button is docked over the slot")

	local function assertAboveAll(sheet, label)
		for _, fr in ipairs({ sheet.holder, sheet, sheet.card }) do
			ok(z(fr) > z(v.statusBox), label .. ": sheet above statusBox (" .. fr:GetFrameStrata() .. " " .. fr:GetFrameLevel() .. " vs " .. v.statusBox:GetFrameStrata() .. " " .. v.statusBox:GetFrameLevel() .. ")")
			ok(z(fr) > z(v.fare), label .. ": sheet above fare button (" .. fr:GetFrameStrata() .. " " .. fr:GetFrameLevel() .. " vs " .. v.fare:GetFrameStrata() .. " " .. v.fare:GetFrameLevel() .. ")")
			ok(z(fr) > z(btn), label .. ": sheet above docked Drive button (" .. fr:GetFrameStrata() .. " " .. fr:GetFrameLevel() .. " vs " .. btn:GetFrameStrata() .. " " .. btn:GetFrameLevel() .. ")")
		end
		if UI.state.close and UI.state.close:IsShown() then
			ok(z(UI.state.close) > z(sheet), label .. ": lifted header close button stays above sheet")
		end
	end

	ok(UI.Bug.Open(), "Report a bug opens on Drive tab")
	w:advance(2)
	ok(UI.Bug.Shown(), "Report a bug is shown")
	assertAboveAll(UI.Bug.frame, "Report a bug")

	ok(UI.Bug.OpenImprove(), "Improve Wuber opens on Drive tab")
	w:advance(2)
	ok(UI.Bug.ImproveShown(), "Improve Wuber is shown")
	assertAboveAll(UI.Bug.frame, "Improve Wuber")

	ok(UI.Bug.OpenFeedback(), "Send feedback opens on Drive tab")
	w:advance(2)
	ok(UI.Bug.FeedbackShown(), "Send feedback is shown")
	assertAboveAll(UI.Bug.feedbackFrame, "Send feedback")

	-- Guard (other side of the check): when the Drive button is not docked, the sheet drops back to DIALOG (under FULLSCREEN_DIALOG)
	UI.Bug.CloseFeedback(true)
	UI.SelectTab("Ride")
	w:advance(2)
	ok(not W.Drive.Button.Docked(), "control: Drive button is not docked on Ride tab")
	ok(UI.Bug.Open(), "Report a bug opens on Ride tab")
	w:advance(2)
	eq(UI.Bug.frame.holder:GetFrameStrata(), "DIALOG", "undocked sheet stays at DIALOG under floating Drive button")
	ok(z(UI.Bug.frame.holder) > z(UI.state.win), "undocked sheet is still above WuberFrame")
	T.clean(w)
end)

-- (3.0.0) The window folded while the sheet slid in: the sheet's parts had been measured for the room the card had one step
-- before, so the box to type in stayed 128 wide in a sheet of 360 and cut its own question.
test("ui.bug: the window folds while the sheet slides in, and the boxes are as wide as the sheet", function()
	local w = T.newWorld()
	local c = T.rider(w, nil, { screenW = 2560, screenH = 1440 })
	T.settle(w)
	local W, UI = c.W, c.W.UI
	W.db.coach, W.db.fold = true, { v = 1, pages = {}, narrow = false }
	UI.Toggle(true)
	UI.SelectTab("Trips")
	w:advance(2)
	ok(UI.Fold.IsUnfolded(), "control: the window is wide")
	local f = function() return UI.Bug.frame end
	for _, unfolded in ipairs({ false, true }) do
		local wide = UI.state.win:GetWidth()
		ok(UI.Bug.Open(), "the sheet opens")
		w:advance(0.05)
		UI.Fold.Toggle()
		w:advance(2)
		eq(UI.Fold.IsUnfolded(), unfolded, "control: folded or not")
		ok(math.abs(UI.state.win:GetWidth() - wide) > 100, "control: the window has another width")
		ok(UI.Bug.Shown(), "control: the sheet stays")
		eq(math.floor(f().step2:GetWidth() + 0.5), math.floor(f().card:GetWidth() - 32 + 0.5), "the second step, unfolded " .. tostring(unfolded))
		eq(math.floor(f().copy:GetWidth() + 0.5), math.floor(f().card:GetWidth() - 32 + 0.5), "the box with the report, unfolded " .. tostring(unfolded))
		UI.Bug.Close(true)
		w:advance(1)
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
