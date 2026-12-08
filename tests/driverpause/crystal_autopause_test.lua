-- (2.4.9, 2.6.0) The automatic pause (the crew is not complete, away, in an instance, on a flight) is a pause too: the Drive
-- screen says "Paused: crew not complete" or "Paused: away". The soul shard picture beside the shard count is the count's label
-- since 2.6.0 (still, never turning), so it stays through the pause: only the Drive screen's words say paused.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the console's shard gauge, painted now
local function gauge(a)
	local D = a.W.Driver
	T.openDrive(a)
	D.ShowScreen("console")
	D.RefreshNow()
	return D.ui.console.status.fuel
end

local function shown(g) return g.crystal ~= nil and g.crystal:IsShown() and true or false end

test("crystal autopause 1: the crew leaves while open: the Drive screen says paused and the shard picture stays", function()
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true,
		crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } } } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local W, DR = a.W, a.W.Drive
	W.db.fx, W.db.reduceMotion = nil, false
	ok(DR.SetOpen(true), "crew of 3: open")
	w:advance(2)
	local g = gauge(a)
	eq(shown(g), true, "control: open with the crew, the picture shows")
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	eq(DR.Plan().title, "Paused: crew not complete", "the Drive screen says paused")
	g = gauge(a)
	eq(shown(g), true, "paused for the crew: the picture is still the count's label")
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "the crew is back")
	g = gauge(a)
	eq(shown(g), true, "open again: the picture is there")
	T.clean(w)
end)

test("crystal autopause 2: away (AFK) while open: paused, and the shard picture stays", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = SPOT })
	T.settle(w)
	local afk = false
	a.env.UnitIsAFK = function() return afk end
	local W, DR = a.W, a.W.Drive
	W.db.fx, W.db.reduceMotion = nil, false
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	local g = gauge(a)
	eq(shown(g), true, "control: open, the picture shows")
	afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), "away", "away")
	eq(DR.Plan().title, "Paused: away", "the Drive screen says paused")
	g = gauge(a)
	eq(shown(g), true, "paused while away: the picture is still the count's label")
	afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	g = gauge(a)
	eq(shown(g), true, "back: the picture is there")
	T.clean(w)
end)

test("crystal autopause 3: all 4 auto-pause reasons use heading size in plan and docked slot, then restore display size; sub is full white", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = SPOT })
	T.settle(w)
	local afk, taxi, inst = false, false, false
	a.env.UnitIsAFK = function() return afk end
	a.env.UnitOnTaxi = function() return taxi end
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.InInstance = function() return inst end
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	T.openDrive(a)
	D.ShowScreen("console")
	D.RefreshNow()
	local slot = D.ui.console.slot
	local wr, wg, wb, wa = W.Theme.RGB("white")
	local sr, sg, sb, sa = slot.sub:GetTextColor()
	eq(sa, wa or 1, "slot.sub alpha is full 1")
	ok(math.abs(sr - wr) < 0.02 and math.abs(sg - wg) < 0.02 and math.abs(sb - wb) < 0.02, "slot.sub is full white")
	eq(slot.title.wuberBase, 28, "control: slot.title starts at display (28)")

	for _, case in ipairs({
		{ name = "away", set = function(on) afk = on; a:fire("PLAYER_FLAGS_CHANGED", "player") end },
		{ name = "instance", set = function(on) inst = on; D.RefreshNow() end },
		{ name = "flight", set = function(on) taxi = on; D.RefreshNow() end },
	}) do
		case.set(true)
		local plan = DR.Plan()
		eq(DR.AutoPauseReason(), case.name, case.name .. ": reason")
		eq(plan.titleSize, "heading", case.name .. ": plan.titleSize is heading")
		D.RefreshNow()
		eq(slot.title.wuberBase, 17, case.name .. ": slot.title wuberBase is 17")
		eq(slot.title.wuberPx, 17, case.name .. ": slot.title wuberPx is 17")
		case.set(false)
		eq(DR.Plan().titleSize, nil, case.name .. " ended: plan.titleSize is nil")
		D.RefreshNow()
		eq(slot.title.wuberBase, 28, case.name .. " ended: slot.title wuberBase back to 28")
		ok(slot.title.wuberPx > 17, case.name .. " ended: slot.title wuberPx back above 17")
	end
	T.clean(w)
end)
