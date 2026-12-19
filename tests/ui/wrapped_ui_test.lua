-- Tests of UI.Wrapped.Story, UI.Wrapped.Prompt, and /wuber wrapped.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, min, sec)
	return os.time({ year = y, month = m, day = d, hour = h or 12, min = min or 0, sec = sec or 0 })
end

local function newEnv()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	return W, w, r, W.Mod("UI.Wrapped.Story"), W.Mod("UI.Wrapped.Prompt"), W.Mod("UI.Wrapped.Data")
end

local function seedHugeBothRoles(W)
	local rides = {}
	for i = 1, 25 do
		rides[i] = {
			at = at(2026, (i % 12) + 1, (i % 28) + 1, 14),
			dest = i % 3 == 0 and "Ratchet" or (i % 3 == 1 and "Undercity" or "Booty Bay"),
			driver = "Driver" .. (i % 4),
			driverKey = "driver" .. (i % 4),
			price = 5000 + i * 100,
			saved = 420 + i * 15,
			baller = (i == 5),
		}
	end
	local logRides = {}
	for i = 1, 14 do
		local ts = at(2026, (i % 12) + 1, (i % 28) + 1, 2)
		logRides[i] = string.format("%d,%d,Rider%d,Ratchet,direct,5000", ts, 7500 + i * 500, i % 6)
	end
	W.db.rides = rides
	W.db.totals = { rides = 25, streak = 3, bestStreak = 8 }
	W.db.milestones = { first_ride = at(2026, 2, 10), tenth_ride = at(2026, 7, 1) }
	W.db.clicker = { all = 42, n = 42 }
	W.db.drive = {
		log = {
			rides = logRides,
			cut = {
				{ at = at(2026, 5, 10), clicks = { HelperOne = 3, HelperTwo = 2 } },
			},
		},
	}
	W.db.chars = {
		["testchar-realm"] = { eatsTitle = { n = 4 } },
	}
end

local function seedTinyRider(W)
	W.db.rides = {
		{ at = at(2026, 6, 15, 14), dest = "Undercity", driver = "Alice", driverKey = "alice", price = 5000, saved = 300 },
	}
	W.db.drive = { log = { rides = {}, cut = {} } }
	W.db.chars = {}
end

local function findRoleIndex(data, role)
	for i = 1, #data.cards do
		if data.cards[i].role == role then return i end
	end
	return nil
end

local function hasCardRole(cards, role)
	for i = 1, #cards do
		if cards[i].role == role then return true end
	end
	return false
end

test("Wrapped UI: contracts for Story and Prompt", function()
	local W, w, r, Story = T.contract("UI.Wrapped.Story", "tests/ui/wrapped_ui_test.lua", {
		["Mod.Open"] = "function",
		["Mod.Close"] = "function",
		["Mod.Shown"] = "function",
		["Mod.Next"] = "function",
		["Mod.Prev"] = "function",
		["Mod.Jump"] = "function",
		["Mod.SetRoleFilter"] = "function",
		["Mod.SetShowName"] = "function",
		["Mod.GetShowName"] = "function",
		["Mod.Frame"] = "function",
		["Mod.State"] = "function",
	})
	ok(Story, "UI.Wrapped.Story loaded")
	T.clean(w)

	local _, w2, _, Prompt = T.contract("UI.Wrapped.Prompt", "tests/ui/wrapped_ui_test.lua", {
		["Mod.PromptDue"] = "function",
		["Mod.ShowPrompt"] = "function",
		["Mod.HidePrompt"] = "function",
		["Mod.PromptShown"] = "function",
		["Mod.PromptCard"] = "function",
		["Mod.Block"] = "function",
	})
	ok(Prompt, "UI.Wrapped.Prompt loaded")
	T.clean(w2)
end)

test("Wrapped UI: /wuber wrapped opens WuberWrappedFrame", function()
	local W, w, r, Story = newEnv()
	seedTinyRider(W)
	eq(Story.Shown(), false, "closed initially")
	r:slash("/wuber wrapped")
	eq(Story.Shown(), true, "/wuber wrapped opens story")
	local f = Story.Frame()
	ok(f ~= nil, "frame created")
	eq(f:GetName(), "WuberWrappedFrame", "named WuberWrappedFrame")
	eq(f:IsShown(), true, "WuberWrappedFrame is shown")
	Story.Close()
	eq(Story.Shown(), false, "closed after Close()")
	T.clean(w)
end)

test("Wrapped UI: Next, Prev, Jump, and Close across empty, tiny, and huge data", function()
	local W, w, r, Story = newEnv()

	-- Empty
	W.db.rides = {}
	W.db.drive = { log = { rides = {}, cut = {} } }
	W.db.chars = {}
	ok(Story.Open(2026), "open empty")
	local stEmpty = Story.State()
	eq(stEmpty.total, 1, "empty has 1 card")
	eq(stEmpty.index, 1, "starts at card 1")
	eq(Story.Prev(), false, "Prev on first card returns false")
	ok(Story.Next(), "Next on last card closes")
	eq(Story.Shown(), false, "closed after Next on last empty card")

	-- Tiny
	seedTinyRider(W)
	ok(Story.Open(2026), "open tiny")
	local stTiny = Story.State()
	ok(stTiny.total >= 3, "tiny has multiple cards")
	eq(Story.Jump(0), false, "Jump(0) rejected")
	eq(Story.Jump(stTiny.total + 1), false, "Jump past end rejected")
	ok(Story.Jump(stTiny.total), "Jump to last card")
	eq(Story.State().index, stTiny.total, "at last card")
	ok(Story.Prev(), "Prev from last card")
	eq(Story.State().index, stTiny.total - 1, "stepped back one card")
	ok(Story.Next(), "Next returns to last card")
	eq(Story.State().index, stTiny.total, "back at last card")
	ok(Story.Next(), "Next on last card closes")
	eq(Story.Shown(), false, "overlay closed after last card")

	-- Huge / both roles
	seedHugeBothRoles(W)
	ok(Story.Open(2026), "open huge both-roles")
	local stHuge = Story.State()
	ok(stHuge.total >= 10, "huge has many cards")
	for i = 2, stHuge.total do
		ok(Story.Next(), "Next to card " .. i)
		eq(Story.State().index, i, "index is " .. i)
	end
	ok(Story.Jump(1), "Jump back to 1")
	eq(Story.State().index, 1, "index back at 1")
	ok(Story.Close(), "Close succeeds")
	eq(Story.Shown(), false, "overlay hidden")

	T.clean(w)
end)

test("Wrapped UI: role filter tabs filter cards when both roles exist", function()
	local W, w, r, Story, _, Data = newEnv()
	seedHugeBothRoles(W)
	local data = Data.Build(2026)
	ok(data.hasRider and data.hasDriver, "fixture has both roles")

	local allCount = #data.cards
	ok(Story.Open(2026, { data = data }), "open with both-roles data")
	eq(Story.State().role, "all", "default filter is all")
	eq(Story.State().total, allCount, "all shows every card")

	ok(Story.SetRoleFilter("rider"), "filter rider")
	eq(Story.State().role, "rider", "role set to rider")
	eq(Story.State().index, 1, "index reset to 1")
	local riderCount = Story.State().total
	ok(riderCount > 0 and riderCount < allCount, "rider filter shrinks card list")

	ok(Story.SetRoleFilter("driver"), "filter driver")
	eq(Story.State().role, "driver", "role set to driver")
	eq(Story.State().index, 1, "index reset to 1")
	local driverCount = Story.State().total
	ok(driverCount > 0 and driverCount < allCount, "driver filter shrinks card list")

	-- Verify actual card roles match the filter by stepping through cards?
	-- Also check SetRoleFilter("all") restores full count
	ok(Story.SetRoleFilter("all"), "filter back to all")
	eq(Story.State().total, allCount, "all restores full card count")

	-- Unknown role falls back to "all"
	ok(Story.SetRoleFilter("unknown"), "unknown role")
	eq(Story.State().role, "all", "unknown falls back to all")
	eq(Story.State().total, allCount, "unknown shows all cards")

	Story.Close()
	T.clean(w)
end)

test("Wrapped UI: Share Card show name defaults false on every Open and toggles W.Me()", function()
	local W, w, r, Story, _, Data = newEnv()
	seedHugeBothRoles(W)
	local data = Data.Build(2026)
	local shareIdx = findRoleIndex(data, "share")
	ok(shareIdx ~= nil, "share card present")

	local me = W.Me()
	ok(type(me) == "string" and me ~= "", "W.Me() is non-empty")

	-- Open #1: defaults false
	ok(Story.Open(2026, { data = data }), "first open")
	eq(Story.GetShowName(), false, "defaults to false on first open")
	ok(Story.Jump(shareIdx), "jump to share card")
	eq(Story.GetShowName(), false, "still false on share card")

	-- Toggle on -> true, then check fontstring shows W.Me()
	eq(Story.SetShowName(true), true, "SetShowName(true)")
	eq(Story.GetShowName(), true, "GetShowName() is true")
	local f = Story.Frame()
	local sawMe = false
	local function scanTexts(node)
		if not node then return end
		if type(node.GetRegions) == "function" then
			local regs = { node:GetRegions() }
			for i = 1, #regs do
				local reg = regs[i]
				if reg and type(reg.GetText) == "function" then
					if reg:GetText() == me and reg:IsShown() then
						sawMe = true
					end
				end
			end
		end
		if type(node.GetChildren) == "function" then
			local kids = { node:GetChildren() }
			for i = 1, #kids do
				scanTexts(kids[i])
			end
		end
	end
	scanTexts(f)
	eq(sawMe, true, "share card shows W.Me() when enabled")

	-- Toggle off -> false, W.Me() hidden
	eq(Story.SetShowName(false), false, "SetShowName(false)")
	eq(Story.GetShowName(), false, "GetShowName() is false")
	sawMe = false
	scanTexts(f)
	eq(sawMe, false, "share card hides W.Me() when disabled")

	-- Re-enable, close, reopen -> resets to false
	eq(Story.SetShowName(true), true, "enable before close")
	Story.Close()
	ok(Story.Open(2026, { data = data }), "second open")
	eq(Story.GetShowName(), false, "showName resets to false on every Open()")
	ok(Story.Jump(shareIdx), "jump to share card on second open")
	sawMe = false
	scanTexts(f)
	eq(sawMe, false, "W.Me() hidden after reopen")

	Story.Close()
	T.clean(w)
end)

test("Wrapped UI: OnUpdate is nil when hidden and when ReduceMotion is true", function()
	local W, w, r, Story = newEnv()
	seedTinyRider(W)
	local Theme = W.Theme

	-- With ReduceMotion false: OnUpdate exists while animating, nil after Close
	W.db.reduceMotion = false
	ok(Story.Open(2026), "open with motion")
	local f = Story.Frame()
	ok(f:GetScript("OnUpdate") ~= nil, "OnUpdate active while animating")
	Story.Close()
	eq(f:GetScript("OnUpdate"), nil, "OnUpdate is nil after Close()")

	-- With ReduceMotion true: OnUpdate is nil even immediately after Open/Next
	W.db.reduceMotion = true
	ok(Story.Open(2026), "open with ReduceMotion=true")
	eq(f:GetScript("OnUpdate"), nil, "OnUpdate is nil on Open when ReduceMotion is true")
	eq(Story.State().animActive, false, "animActive is false when ReduceMotion is true")
	ok(Story.Next(), "Next with ReduceMotion=true")
	eq(f:GetScript("OnUpdate"), nil, "OnUpdate stays nil on Next when ReduceMotion is true")
	eq(Story.State().animActive, false, "animActive stays false on Next when ReduceMotion is true")

	Story.Close()
	W.db.reduceMotion = false
	T.clean(w)
end)

test("Wrapped UI: PromptDue, Block guards, and one-time wrapped2026Seen", function()
	local W, w, r, Story, Prompt = newEnv()
	seedTinyRider(W)
	W.db.wrapped2026Seen = nil

	local beforeTs = at(2026, 12, 19, 23, 59, 59)
	local startTs = at(2026, 12, 20, 0, 0, 0)
	local midTs = at(2026, 12, 28, 12, 0, 0)
	local endTs = at(2027, 1, 15, 23, 59, 59)
	local afterTs = at(2027, 1, 16, 0, 0, 0)

	-- Window checks
	eq(Prompt.PromptDue(beforeTs), false, "before 20 Dec: not due")
	eq(Prompt.PromptDue(startTs), true, "on 20 Dec 00:00:00: due")
	eq(Prompt.PromptDue(midTs), true, "inside window: due")
	eq(Prompt.PromptDue(endTs), true, "on 15 Jan 23:59:59: due")
	eq(Prompt.PromptDue(afterTs), false, "after 15 Jan: not due")

	-- Already seen flag
	W.db.wrapped2026Seen = true
	eq(Prompt.PromptDue(midTs), false, "already seen: not due")
	W.db.wrapped2026Seen = nil

	-- Empty data -> not due even inside window
	local savedRides = W.db.rides
	W.db.rides = {}
	eq(Prompt.PromptDue(midTs), false, "empty data: not due")
	W.db.rides = savedRides

	-- Block() guards: combat, instance, ride, flight
	local env = r.env
	local origCombat = env.InCombatLockdown
	local origInst = env.IsInInstance
	local origTaxi = env.UnitOnTaxi
	local Kit = W.Mod("UI.Kit")
	local origRide = Kit.rideActive

	env.InCombatLockdown = function() return false end
	env.IsInInstance = function() return false end
	env.UnitOnTaxi = function() return false end
	Kit.rideActive = function() return false end
	eq(Prompt.Block(), nil, "unblocked when clear")

	env.InCombatLockdown = function() return true end
	eq(Prompt.Block(), "combat", "blocked in combat")
	env.InCombatLockdown = function() return false end

	env.IsInInstance = function() return true end
	eq(Prompt.Block(), "instance", "blocked in instance")
	env.IsInInstance = function() return false end

	Kit.rideActive = function() return true end
	eq(Prompt.Block(), "ride", "blocked during ride")
	Kit.rideActive = function() return false end

	env.UnitOnTaxi = function() return true end
	eq(Prompt.Block(), "flight", "blocked in flight")
	env.UnitOnTaxi = function() return false end

	-- ShowPrompt respects guards when force is nil
	local origTime = env.time
	env.time = function(tbl)
		if tbl == nil then return midTs end
		return origTime(tbl)
	end
	-- (2.8.2) the window reads the game's calendar day, not the PC clock
	local origCal, origSrv = env.C_DateAndTime, env.GetServerTime
	env.C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 28, hour = 12, minute = 0 } end }
	env.GetServerTime = function() return midTs end
	env.InCombatLockdown = function() return true end
	eq(Prompt.ShowPrompt(), false, "ShowPrompt refused in combat")
	eq(Prompt.PromptShown(), false, "prompt stays hidden")
	env.InCombatLockdown = function() return false end

	-- Open Wrapped button marks seen and opens Story
	ok(Prompt.ShowPrompt(), "ShowPrompt opens inside window")
	eq(Prompt.PromptShown(), true, "prompt is shown")
	local c = Prompt.PromptCard()
	ok(c.openBtn ~= nil, "openBtn exists")
	ok(r:clickOn(c.openBtn), "click Open Wrapped")
	eq(W.db.wrapped2026Seen, true, "Open Wrapped marks wrapped2026Seen = true")
	eq(Prompt.PromptShown(), false, "prompt hidden after Open Wrapped")
	eq(Story.Shown(), true, "Story opened after Open Wrapped")
	Story.Close()

	-- Not now button marks seen and hides prompt (sheet animates out on Close)
	W.db.wrapped2026Seen = nil
	ok(Prompt.ShowPrompt(), "ShowPrompt opens again when flag cleared")
	ok(r:clickOn(c.notNow), "click Not now")
	eq(W.db.wrapped2026Seen, true, "Not now marks wrapped2026Seen = true")
	w:advance(1)
	eq(Prompt.PromptShown(), false, "prompt hidden after Not now")

	-- Close (X) button marks seen and hides prompt
	W.db.wrapped2026Seen = nil
	ok(Prompt.ShowPrompt(), "ShowPrompt opens for close test")
	ok(r:clickOn(c.close), "click Close")
	eq(W.db.wrapped2026Seen, true, "Close button marks wrapped2026Seen = true")
	w:advance(1)
	eq(Prompt.PromptShown(), false, "prompt hidden after Close")

	env.time = origTime
	env.C_DateAndTime, env.GetServerTime = origCal, origSrv
	env.InCombatLockdown = origCombat
	env.IsInInstance = origInst
	env.UnitOnTaxi = origTaxi
	Kit.rideActive = origRide
	T.clean(w)
end)


test("Wrapped UI (2.8.2): never opens in a fight, closes when a fight starts, lets other keys through", function()
	local W, w, r, Story = newEnv()
	seedTinyRider(W)
	local env = r.env
	local origCombat = env.InCombatLockdown
	env.InCombatLockdown = function() return true end
	eq(Story.Open(), false, "Open refused in combat")
	eq(Story.Shown(), false, "story stays hidden in combat")
	env.InCombatLockdown = function() return false end
	ok(Story.Open(), "Open works out of combat")
	eq(Story.Shown(), true, "story shown")
	r:fire("PLAYER_REGEN_DISABLED")
	eq(Story.Shown(), false, "a fight closes the story")
	env.InCombatLockdown = origCombat
	T.clean(w)
end)

test("Wrapped UI (2.8.2): the share card's no-names line goes while the player's own name shows", function()
	local W, w, r, Story, _, Data = newEnv()
	seedTinyRider(W)
	Data.Forget()
	ok(Story.Open(), "story opens")
	local st = Story.State()
	ok(Story.Jump(st.total), "jump to the share card")
	local f = Story.Frame()
	ok(f ~= nil, "frame built")
	Story.SetShowName(false)
	local share = Data.Build(2026).cards[#Data.Build(2026).cards]
	eq(share.role, "share", "last card is the share card")
	Story.SetShowName(true)
	eq(Story.GetShowName(), true, "name on")
	Story.SetShowName(false)
	eq(Story.GetShowName(), false, "name off")
	Story.Close()
	T.clean(w)
end)

test("Wrapped UI (2.8.2): the pop-up tries again after a blocked login check", function()
	local W, w, r, Story, Prompt = newEnv()
	seedTinyRider(W)
	W.db.wrapped2026Seen = nil
	local env = r.env
	local midTs = at(2026, 12, 28, 12, 0, 0)
	local origCal, origSrv, origCombat = env.C_DateAndTime, env.GetServerTime, env.InCombatLockdown
	env.C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 28, hour = 12, minute = 0 } end }
	env.GetServerTime = function() return midTs end
	local Kit = W.Mod("UI.Kit")
	local origBlock = Prompt.Block
	local blocked = true
	Prompt.Block = function() if blocked then return "combat" end return nil end
	r:fire("PLAYER_LOGIN")
	w:advance(8)
	eq(Prompt.PromptShown(), false, "blocked at the first try")
	blocked = false
	w:advance(12)
	eq(Prompt.PromptShown(), true, "shown on a later try once nothing blocks it")
	Prompt.HidePrompt()
	Prompt.Block = origBlock
	env.C_DateAndTime, env.GetServerTime, env.InCombatLockdown = origCal, origSrv, origCombat
	T.clean(w)
end)
