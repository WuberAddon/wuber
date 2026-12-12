-- Proof tests for 2.6.5 step 02: Tonight's goal (Earnings goal row, console thin bar, mini console bar, Shift complete card line).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t)
	return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function countText(c, exact)
	local n = 0
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t) == exact then n = n + 1 end
	end
	return n
end

local function seedRide(c, at, copper, name, team)
	local l = c.W.db.drive.log
	if team then
		l.team[#l.team + 1] = string.format("%d,%d,%s,Undercity,Lock1,Lock1", at, copper, name or "Rider")
	else
		l.rides[#l.rides + 1] = string.format("%d,%d,%s,Undercity,t,%d", at, copper, name or "Rider", copper)
	end
end

local function clearLog(c)
	c.W.db.drive.log = { rides = {}, team = {}, asks = {}, open = {}, seen = {}, wreq = {}, wdec = {}, rivals = {}, raid = {}, ratings = {}, shift = {} }
end

test("tonights_goal: Earnings Set goal cycles per-character goal in Simple and Advanced, and no goal hides bar and card line", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver

	ok(type(D.GoalCopper) == "function", "D.GoalCopper helper exists")
	ok(type(D.SetGoalCopper) == "function", "D.SetGoalCopper helper exists")
	eq(D.GoalCopper(), 0, "default goal is 0 (off)")
	eq(DR.char().goal, nil, "DR.char().goal starts unset")

	-- Open console with no goal: no goal bar shown
	T.openDrive(d)
	W.UI.ShowDrive("console")
	T.goOnline(d)
	D.RefreshNow()
	local v = D.ui.console
	ok(v.goalBar ~= nil, "console builds v.goalBar")
	eq(v.goalBar:IsShown(), false, "no goal: console goal bar is hidden")
	eq(hasText(d, "Goal reached"), false, "no goal: no Goal reached text")

	-- Shift complete card with no goal: no goal line shown
	local nowSec = d.env.time()
	seedRide(d, nowSec, 20000, "RiderOne")
	D.SetOnline(false, nil, true)
	w:advance(1)
	local sh = W.UI.drive.screens.shift
	ok(sh and sh.frame and sh.frame.open == true, "shift card opened on close")
	ok(sh.goal ~= nil, "shift card has s.goal")
	eq(sh.goal:IsShown(), false, "no goal: shift card goal line is hidden")
	sh.frame:Close(true)

	-- Earnings page in Simple mode: goal card is visible and clickable via topmost frame
	W.SetAdvanced(false)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	ok(e and e.goalRow and e.goalRow:IsShown(), "Simple Earnings shows goalRow")
	ok(hasText(d, "Tonight's goal"), "Simple Earnings shows Tonight's goal heading")
	ok(hasText(d, "Tonight: off"), "Simple Earnings shows Tonight: off when unset")

	-- Click Set goal button through topmost frame clickOn: steps 2g -> 5g -> 10g -> 20g -> 50g -> off
	d:clickOn(e.goalRow.btn)
	w:advance(1)
	eq(DR.char().goal, 20000, "1st click sets 2g (20000 copper)")
	ok(hasText(d, "Tonight: 2g"), "Earnings updates to Tonight: 2g")

	d:clickOn(e.goalRow.btn)
	w:advance(1)
	eq(DR.char().goal, 50000, "2nd click sets 5g (50000 copper)")
	ok(hasText(d, "Tonight: 5g"), "Earnings updates to Tonight: 5g")

	-- Right-click clears straight back to off
	d:clickOn(e.goalRow.btn, "RightButton")
	w:advance(1)
	eq(D.GoalCopper(), 0, "right-click clears goal to 0")
	ok(hasText(d, "Tonight: off"), "Earnings shows Tonight: off after right-click")

	-- Cycle all presets back around to off via left-clicks
	local expected = { 20000, 50000, 100000, 200000, 500000, 0 }
	for i, want in ipairs(expected) do
		d:clickOn(e.goalRow.btn)
		w:advance(1)
		eq(D.GoalCopper(), want, "preset step " .. i .. " sets " .. want)
	end

	-- Advanced mode (folded and unfolded) also shows goalRow for captain, hides for helper
	W.SetAdvanced(true)
	e.update()
	ok(e.goalRow:IsShown(), "Advanced folded Earnings shows goalRow")
	d.wide = true
	W.db.coach = true
	W.UI.WindowWide(true)
	w:advance(1)
	e.update()
	ok(e.goalRow:IsShown(), "Advanced unfolded Earnings shows goalRow")
	W.UI.WindowWide(false)

	local origIsCap = DR.IsCaptain
	DR.IsCaptain = function() return false end
	e.update()
	eq(e.goalRow:IsShown(), false, "helper (IsCaptain == false) hides goalRow on Earnings")
	DR.IsCaptain = origIsCap
	e.update()
	eq(e.goalRow:IsShown(), true, "driver (IsCaptain ~= false) shows goalRow on Earnings")

	T.clean(w)
end)

test("tonights_goal: 5g goal with 1g, 2g, 2g fares fills bar fraction, shows Goal reached once beside streak line, and matches shift card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver

	clearLog(d)
	local srvNow = d.env.GetServerTime()
	-- Seed 3 prior consecutive days so 2.6.3's day streak line will appear alongside Tonight's goal
	seedRide(d, srvNow - 86400, 5000, "Prev1")
	seedRide(d, srvNow - 2 * 86400, 5000, "Prev2")
	seedRide(d, srvNow - 3 * 86400, 5000, "Prev3")

	D.SetGoalCopper(50000) -- 5g
	eq(DR.char().goal, 50000, "goal stored on DR.char().goal in copper")

	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(5)
	T.goOnline(d)
	D.RefreshNow()

	local v = D.ui.console
	ok(v.goalBar and v.goalBar:IsShown(), "open shift with 5g goal shows console goal bar")
	eq(v.goalBar.fraction, 0, "empty shift starts bar fraction at 0")
	eq(v.goalBar.fill:IsShown(), false, "0 fraction hides bar fill")
	eq(plain(v.goalBar.left:GetText()), "Tonight: 5g", "bar left shows Tonight: 5g")
	eq(plain(v.goalBar.right:GetText()), "0g of 5g", "bar right starts at 0g of 5g (never 'free')")

	-- Fare 1: 1g (10000) -> 0.2
	w:advance(10)
	seedRide(d, d.env.time(), 10000, "FareOne")
	W.Fire("DRIVE_LOG")
	D.RefreshNow()
	ok(math.abs((v.goalBar.fraction or 0) - 0.2) < 1e-6, "after 1g fare: fraction is 0.2")
	eq(v.goalBar.fill:IsShown(), true, "non-zero fraction shows bar fill")
	eq(plain(v.goalBar.right:GetText()), "1g of 5g", "after 1g fare: 1g of 5g")
	eq(hasText(d, "Goal reached"), false, "under goal: Goal reached is not shown")
	-- Day 4 streak line is drawn BESIDE the goal bar, never replaced by it
	ok(hasText(d, "Day 4 of your streak."), "2.6.3 day streak line shows beside the goal bar")
	ok(not plain(v.goalBar.left:GetText()):find("streak", 1, true) and not plain(v.goalBar.right:GetText()):find("streak", 1, true),
		"goal bar itself carries no streak wording (265-D7)")

	-- Fare 2: 2g (20000) -> 3g total -> 0.6
	w:advance(10)
	seedRide(d, d.env.time(), 20000, "FareTwo")
	W.Fire("DRIVE_LOG")
	D.RefreshNow()
	ok(math.abs((v.goalBar.fraction or 0) - 0.6) < 1e-6, "after 1g + 2g fares: fraction is 0.6")
	eq(plain(v.goalBar.right:GetText()), "3g of 5g", "after 3g: 3g of 5g")

	-- Helper role hides the goal bar; driver role shows it (without leaving the open selling shift)
	local origRole = D.Role
	D.Role = function() return "helper" end
	D.RefreshNow()
	eq(v.goalBar:IsShown(), false, "helper role hides console goal bar")
	D.Role = origRole
	D.RefreshNow()
	eq(v.goalBar:IsShown(), true, "driver role shows console goal bar")

	-- Fare 3: 2g (20000) -> 5g total -> 1.0 ("Goal reached" once)
	w:advance(10)
	seedRide(d, d.env.time(), 20000, "FareThree")
	W.Fire("DRIVE_LOG")
	D.RefreshNow()
	eq(v.goalBar.fraction, 1, "at 5g of 5g: fraction is 1")
	eq(plain(v.goalBar.right:GetText()), "Goal reached", "at 5g: bar says Goal reached")
	eq(countText(d, "Goal reached"), 1, "Goal reached appears once on the console")

	-- Extra fare above goal (6g of 5g): capped at 1, still says Goal reached once
	w:advance(10)
	seedRide(d, d.env.time(), 10000, "FareFour")
	W.Fire("DRIVE_LOG")
	D.RefreshNow()
	eq(v.goalBar.fraction, 1, "above goal (6g of 5g): fraction capped at 1")
	eq(countText(d, "Goal reached"), 1, "above goal: Goal reached still appears once")
	local barEarned = v.goalBar.earnedCopper

	-- Close shift: Shift complete card agrees with bar's gold and says Goal reached
	D.SetOnline(false, nil, true)
	w:advance(1)
	local sh = W.UI.drive.screens.shift
	ok(sh and sh.frame and sh.frame.open == true, "shift card opens on shift close")
	eq(barEarned, 60000, "bar earned copper is 60000 (6g)")
	eq(plain(sh.gold:GetText()), plain(W.Money(barEarned)), "shift card gold and bar gold agree on the same log")
	ok(sh.goal and sh.goal:IsShown(), "shift card goal line is shown")
	eq(plain(sh.goal:GetText()), "Goal reached", "shift card says Goal reached")
	sh.frame:Close(true)

	-- Raid mode hides the goal bar; sell mode restores it
	DR.SetMode("raid")
	D.RefreshNow()
	eq(v.goalBar:IsShown(), false, "raid mode hides goal bar")
	DR.SetMode("sell")
	D.RefreshNow()
	eq(v.goalBar:IsShown(), true, "sell mode shows goal bar")

	T.clean(w)
end)

test("tonights_goal: goal survives /reload, new shift starts bar at 0 with same goal, and crewCopper counts equally on bar and shift card", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)

	clearLog(d)
	d.W.Driver.SetGoalCopper(50000) -- 5g
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	T.goOnline(d)
	w:advance(10)
	-- Mix of driver's own rides (2g 20s = 22000) and crew takings (1g = 10000) -> 3g 20s (32000)
	seedRide(d, d.env.time(), 22000, "OwnRider", false)
	seedRide(d, d.env.time(), 10000, "CrewRider", true)
	d.W.Fire("DRIVE_LOG")
	d.W.Driver.RefreshNow()

	local v = d.W.Driver.ui.console
	eq(v.goalBar.earnedCopper, 32000, "bar counts copper + crewCopper (32000)")
	ok(math.abs((v.goalBar.fraction or 0) - 0.64) < 1e-6, "bar fraction is 32000 / 50000 = 0.64")
	eq(plain(v.goalBar.right:GetText()), "3g 20s of 5g", "bar shows 3g 20s of 5g")

	-- Close shift under goal: shift card shows 3g 20s headline AND "3g 20s of 5g" line
	d.W.Driver.SetOnline(false, nil, true)
	w:advance(1)
	local sh = d.W.UI.drive.screens.shift
	ok(sh and sh.frame and sh.frame.open == true, "shift card opens")
	eq(plain(sh.gold:GetText()), plain(d.W.Money(32000)), "shift card headline equals copper + crewCopper (3g 20s)")
	ok(sh.goal and sh.goal:IsShown(), "shift card goal line shows when under goal")
	eq(plain(sh.goal:GetText()), "3g 20s of 5g", "shift card shows 3g 20s of 5g when under goal")
	sh.frame:Close(true)

	-- /reload: goal survives on DR.char().goal
	d = w:reload(d)
	T.settle(w)
	eq(d.W.Drive.char().goal, 50000, "5g goal survives /reload in DR.char().goal")
	eq(d.W.Driver.GoalCopper(), 50000, "D.GoalCopper() returns 50000 after /reload")

	-- Open a new shift: bar starts at 0 with the same 5g goal
	w:advance(15)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	T.goOnline(d)
	d.W.Driver.RefreshNow()
	local v2 = d.W.Driver.ui.console
	ok(v2.goalBar and v2.goalBar:IsShown(), "new shift after /reload shows console goal bar")
	eq(v2.goalBar.earnedCopper, 0, "new shift starts earnedCopper at 0")
	eq(v2.goalBar.fraction, 0, "new shift starts bar fraction at 0")
	eq(plain(v2.goalBar.left:GetText()), "Tonight: 5g", "new shift keeps same 5g goal")
	eq(plain(v2.goalBar.right:GetText()), "0g of 5g", "new shift starts at 0g of 5g")

	-- Mini console shows goalBar when open with room, and hides it when room is too tight or goal is cleared
	d.W.UI.Dismiss(true)
	w:advance(1)
	local DR2, D2 = d.W.Drive, d.W.Driver
	DR2.Button = DR2.Button or {}
	DR2.Button.Floating = function() return true end
	DR2.Button.docked = nil
	DR2.button = DR2.button or d.env.WuberDriveButton
	T.H.state[DR2.button].shown = true
	D2.UpdateMini()
	local mini = d.W.UI.drive.mini
	ok(mini and mini:IsShown(), "mini console shows while floating")
	ok(mini.goalBar and mini.goalBar:IsShown(), "mini console shows goalBar when open with a goal and room")
	local origPlace = DR2.button.GetBottom
	DR2.button.GetBottom = function() return 40 end
	mini.placed = nil
	mini.dirty = true
	D2.UpdateMini()
	eq(mini.goalBar:IsShown(), false, "mini console hides goalBar when vertical room is too tight")
	DR2.button.GetBottom = origPlace
	mini.placed = nil
	D2.SetGoalCopper(0)
	mini.dirty = true
	D2.UpdateMini()
	eq(mini.goalBar:IsShown(), false, "mini console hides goalBar when goal is cleared")

	T.clean(w)
end)

test("tonights_goal: unfolded Earnings places goalRow in side pane, bottom-scrolled heatmap resize stays at max, and DRIVE_LOG marks mini dirty without synchronous Sorted crash", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver

	clearLog(d)
	local nowSec = d.env.time()
	-- Seed enough open minutes + rides on one weekday/hour so tapping that heatmap square has numbers
	W.db.drive.log.open[#W.db.drive.log.open + 1] = string.format("%d,60", nowSec - 3600)
	seedRide(d, nowSec - 1800, 30000, "HeatRider", false)
	D.SetGoalCopper(50000)

	W.SetAdvanced(true)
	T.openDrive(d)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	e.range = "week"
	e.update()
	ok(e.goalRow and e.goalRow:IsShown(), "folded Advanced Earnings shows goalRow")
	eq(e.goalRow:GetParent(), e.content, "folded Earnings parents goalRow to left content")
	eq(math.floor(e.goalRow:GetWidth() + 0.5), 340, "folded Earnings sizes goalRow to INNER (340)")

	-- Scroll folded Earnings to bottom, then simulate heatmap growing by +16 px (two-line tapped pill) and firing onResize
	e.scroll:ScrollTo(e.scroll.max or 9999, true)
	local beforeMax = e.scroll.max or 0
	ok(beforeMax > 0, "folded Advanced Earnings scrolls")
	eq(math.floor((e.scroll.max or 0) - (e.scroll.offset or 0) + 0.5), 0, "starts scrolled to bottom")
	e.heat:SetHeight((e.heat:GetHeight() or 212) + 16)
	local origPaintHm = D.PaintHeatmap
	D.PaintHeatmap = function() return true end
	e.heat.onResize()
	D.PaintHeatmap = origPaintHm
	ok((e.scroll.max or 0) > beforeMax, "growing heatmap increases scroll.max")
	eq(math.floor((e.scroll.max or 0) - (e.scroll.offset or 0) + 0.5), 0, "bottom-scrolled Earnings stays at new scroll.max on heatmap resize")

	-- Unfold Earnings: goalRow moves to side.content (324 wide), leaving left pane unshifted; folding back restores content (340)
	d.wide = true
	W.db.coach = true
	W.UI.WindowWide(true)
	w:advance(1)
	e.update()
	ok(e.side and e.goalRow:GetParent() == e.side.content, "unfolded Earnings parents goalRow to side.content")
	eq(math.floor(e.goalRow:GetWidth() + 0.5), 324, "unfolded Earnings sizes goalRow to SIDE_W (324)")
	W.UI.WindowWide(false)
	w:advance(1)
	e.update()
	eq(e.goalRow:GetParent(), e.content, "folding Earnings back parents goalRow to left content")
	eq(math.floor(e.goalRow:GetWidth() + 0.5), 340, "folding Earnings back restores INNER (340) width")

	-- Floating mini console: DRIVE_LOG marks mini.dirty for next ticker pass without synchronous Sorted() crash inside DR.Oops
	W.UI.ShowDrive("console")
	T.goOnline(d)
	W.UI.Dismiss(true)
	w:advance(1)
	DR.Button = DR.Button or {}
	DR.Button.Floating = function() return true end
	DR.Button.docked = nil
	DR.button = DR.button or d.env.WuberDriveButton
	T.H.state[DR.button].shown = true
	D.SyncMini()
	D.UpdateMini()
	local mini = W.UI.drive.mini
	ok(mini and mini:IsShown(), "mini console is shown while floating")
	eq(plain(mini.goalBar.right:GetText()), "0g of 5g", "mini goalBar starts at 0g of 5g")

	-- Insert two customers where the second lacks .order (as in v24/oopsbug_test.lua) and call DR.Oops
	DR.customers["bob stone"] = { key = "bob stone", name = T.BOB, state = "invited", order = 1, auto = "whisper", autoMsg = "summon me pls" }
	DR.customers["cal brown"] = { key = "cal brown", name = T.CAL, state = "invited", auto = "whisper", autoMsg = "summon Cal please" }
	ok(DR.Oops(DR.customers["cal brown"]), "DR.Oops succeeds while mini is shown")
	eq(W.lastError, nil, "DRIVE_LOG inside DR.Oops does not synchronously run Sorted() and set W.lastError")
	eq(mini.dirty, true, "DRIVE_LOG marks mini.dirty = true")
	DR.customers["bob stone"] = nil
	DR.customers["cal brown"] = nil

	-- Crew fare logged via DRIVE_LOG updates mini.goalBar on the next mini ticker tick
	seedRide(d, d.env.time(), 20000, "CrewPaid", true)
	W.Fire("DRIVE_LOG")
	eq(mini.dirty, true, "DRIVE_LOG sets mini.dirty")
	w:advance(0.5)
	eq(plain(mini.goalBar.right:GetText()), "2g of 5g", "mini ticker repaints goalBar after DRIVE_LOG")

	T.clean(w)
end)
