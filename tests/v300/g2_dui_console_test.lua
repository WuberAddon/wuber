-- The driver's page and the small driving window: an invisible button never takes a click its drawn button does not; what is on the page is
-- where and what it was last drawn to be. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local S = X.scene

local function mages(...)
	local s = X.console({ open = true })
	s:guests(...)
	return s
end

test("driver page: a kick button that has just changed its name takes no click, the invisible one neither", function()
	local s = mages("Cora", "Dora")
	s:warn("casting", "Cora")
	s:redraw(1.2)
	ok(s.D.ScrollKickTarget(), "setup: there for the first")
	s.DR.scrollAbuse = {}
	s:warn("casting", "Dora")
	s:redraw(0.1)
	local bar = s.D.ui.console.kickBar
	ok(bar:IsVisible(), "setup: the button is drawn for the second")
	eq(s.D.ScrollKickTarget(), nil, "not yet")
	s.w:advance(1.2)
	eq(select(2, s.D.ScrollKickTarget()), "Dora", "a moment later")
	-- the one it named is gone, and right after it stands there for another one
	s.DR.scrollAbuse = {}
	s:redraw(0.1)
	eq(s.D.ScrollKickTarget(), nil, "nobody to kick")
	s:warn("casting", "Cora")
	s:redraw(0.1)
	eq(s.D.ScrollKickTarget(), nil, "not yet")
	s.w:advance(1.2)
	eq(select(2, s.D.ScrollKickTarget()), "Cora", "a moment later")
	s:done()
end)

test("driver page: Open and Advertise that have just changed post nothing, the invisible one neither", function()
	local s = X.console()
	s.D.SetOnline(true)
	s:redraw(1.2)
	s.D.SetOnline(false)
	s:redraw(0.05)
	local v = s.D.ui.console
	ok(v.open:IsVisible(), "setup: Open is drawn")
	local D = s.D
	local Draw = s.W.Mod("UI.Driver.Draw")
	if Draw.Rest and not Draw.Rest(v.open) then Draw.Shows("open", v.open, "other") Draw.Shows("open", v.open, "open") end
	ok(v.open.wuberRest and v.open.wuberRest:IsShown(), "setup: it rests")
	eq(D.AdvertTarget("go"), nil, "not yet")
	s:redraw(1.2)
	eq(D.AdvertTarget("go"), v.open, "a moment later")
	s:done()
end)

test("driver page: raid summons and back: every rider's row stands where it stood", function()
	local ride = { next = S.rider("Dan Rider", "joined") }
	local s = X.drawn(ride)
	local function row() for _, r in ipairs(s.D.ui.console.rows) do if r:IsVisible() then return r end end end
	local top = row() and row():GetTop()
	ok(top, "setup: a row")
	s:draw({ raid = { run = true, queue = { S.raider("Lou Raidera"), S.raider("Lou Raiderb") } } })
	ok(row() and row():GetTop() ~= top, "setup: the raider's row stands elsewhere")
	s:draw(ride)
	eq(row():GetTop(), top, "as before")
	s:done()
end)

test("driver page: the clocks of waiting raiders and of ten more minutes run on: a redraw each second", function()
	local function draws(s)
		local n, D = 0, s.D
		local was = D.SyncDock
		D.SyncDock = function(...) n = n + 1 return was(...) end
		s.w:advance(6)
		D.SyncDock = was
		return n
	end
	local s = X.drawn({})
	s.w:advance(3)
	local idle = draws(s)
	s.DR.raidRows["lou raidera"] = { key = "lou raidera", name = "Lou Raidera", order = 1, state = "queued", asked = s.env.GetTime(), at = s.env.GetTime(), tries = 0 }
	s.DR.units["lou raidera"] = s.DR.units["lou raidera"] or "party4" -- (in the raid, far away)
	s:draw({ raid = { run = true, queue = { S.raider("Lou Raidera") } } })
	local raid = draws(s)
	s.DR.raidRows["lou raidera"] = nil
	ok(raid >= idle + 3, "raiders wait: " .. raid .. ", idle: " .. idle)
	s:draw({})
	s.w:advance(2)
	ok(s.D.StartTenMore(), "setup: ten more minutes")
	s.w:advance(2)
	local ten = draws(s)
	ok(ten >= idle + 3, "ten more minutes: " .. ten .. ", idle: " .. idle)
	s:done()
end)

test("driver page: the line about where riders are goes when there is none any more", function()
	local s = X.drawn({})
	local Dem, v = s.W.Mod("UI.Driver.Demand"), s.D.ui.console

	v.whereLine = v.whereLine or s.env.CreateFrame("Frame", nil, v.scroll.content)
	local line = v.whereLine
	line:Show()
	v.where = v.demand -- (the bounty line says it itself)
	Dem.hideBusy(v)
	eq(line:IsShown(), false)
	s:done()
end)

test("driver page: a fight that begins while the window is dragged: the big button's words stand there once", function()
	local s = X.console({ open = true })
	s:docked("before")
	local win = s.UI.state.win
	local l, t = win:GetLeft(), win:GetTop()
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", s.env.UIParent, "BOTTOMLEFT", l + 120, t - 60)
	s.UI.state.moving = true
	s.DR.Button.Place()
	s.w:enterCombat(s.d)
	s:redraw(0.2)
	local slot, b = H.rect(s.D.ui.console.slot), H.rect(s:big())
	ok(math.abs(slot.l - b.l) < 3 and math.abs(slot.b - b.b) < 3, ("slot %.0f %.0f, button %.0f %.0f"):format(slot.l, slot.b, b.l, b.b))
	eq(s.D.ui.console.slot.title:IsShown(), false, "the words under the button")
	s.UI.state.moving = nil
	s.w:leaveCombat(s.d)
	s.w:advance(1)
	s:done()
end)

-- the small driving window
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local function small(closed)
	local w, a, W, DR = C.driver({ crew = { { "Dan Pike", "helper", false }, { "Eve Moss", "helper", false } }, group = { "Dan Pike", "Eve Moss", "Hal Reed" } })
	W.db.dragTipSeen = true
	W.SetAdvanced(true)
	ok(DR.SetOpen(true) ~= false)
	w:advance(5)
	if closed then -- (with a rider still on the list the window stays, and says Open)
		DR.SetOpen(false)
		w:advance(2)
		DR.customers["hal reed"] = { name = "Hal Reed", key = "hal reed", state = "arrived", source = "whisper", at = a.env.GetTime(), order = 1, price = 20000, paid = 0, tries = 0 }
	end
	local m = a.env.WuberDriveMini
	m.dirty = true
	W.Driver.UpdateMini()
	return w, a, W, DR, m
end
for _, gap in ipairs({ 0.15, 0.3 }) do
	test("small driving window: a double click on Open opens, and does not ask to close (" .. gap .. " s)", function()
		local w, _, W, DR, m = small(true)
		local closes, was = 0, W.Driver.SetOnline
		W.Driver.SetOnline = function(on, ...)
			if not on then closes = closes + 1 end
			return was(on, ...)
		end
		local function press()
			ok(m.close:IsVisible(), "setup: the button is there")
			H.runScript(m.close, "OnMouseDown", "LeftButton")
			H.runScript(m.close, "OnClick", "LeftButton")
		end
		eq(m.close.act, "open", "setup: it says Open")
		press()
		w:advance(gap)
		eq(m.close.act, "close", "setup: now it says Close")
		press()
		w:advance(0.1)
		eq(DR.IsOpen(), true)
		eq(closes, 0, "Close was not pressed")
		w:advance(1)
		press()
		w:advance(0.1)
		eq(closes, 1, "Close a moment later works")
		T.clean(w)
	end)
end

test("small driving window: its line says Paused while riders see another window of the crew", function()
	local w, _, W, DR = small()
	local open = W.UI.DriveSummary()
	ok(open:find("Open", 1, true), "setup: " .. open)
	DR.AloneWhy = function() return "crew" end
	ok(W.UI.DriveSummary():find("Paused", 1, true), W.UI.DriveSummary())
	T.clean(w)
end)

test("crew card: answered on the page during a fight, it does not come back after it", function()
	for _, answered in ipairs({ true, false }) do
		local w = T.newWorld()
		local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
		w:advance(15)
		c.W.Drive.pendingOffers["ana smith"] = { from = T.ANA, service = "Orgrimmar", at = c.env.GetTime() }
		c.W.UI.CrewOffer(T.ANA, "Orgrimmar")
		w:advance(0.3)
		local card = c.env.WuberCrewOffer
		ok(card:IsShown(), "setup: the card")
		w:enterCombat(c)
		w:advance(1)
		ok(not card:IsShown(), "setup: put away")
		if answered then c.W.Drive.pendingOffers["ana smith"] = nil end
		w:leaveCombat(c)
		w:advance(3)
		eq(card:IsShown(), not answered, answered and "answered" or "still waiting")
		T.clean(w)
	end
end)

test("crew card: \"don't show again\" hides that driver at once, as in the drivers' list", function()
	local w = T.newWorld()
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local W = c.W
	W.drivers["ana smith"] = { name = T.ANA, key = "ana smith" }
	W.Drive.pendingOffers["ana smith"] = { from = T.ANA, service = "", at = c.env.GetTime() }
	W.UI.Act(W.Mod("UI.Driver.Mini"), "answer", { from = T.ANA, yes = false, hide = true })
	eq(W.db.hidden["ana smith"], true)
	eq(W.drivers["ana smith"], nil, "gone from the list")
	T.clean(w)
end)
