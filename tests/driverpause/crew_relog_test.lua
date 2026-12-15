-- (2.5.1) A professional summoner logs a clicker out and back in (to move them to another zone, or to switch
-- accounts). The game keeps an offline member in the group, so the crew rule (2.4.8: never list with fewer than 3 who
-- can click the portal) pauses the open driver for the gap, and the queue timer opens again by itself the second they
-- are back. Before, the Drive screen said "invite them from Crew" during that gap although they were still in the group,
-- so the pause looked like a hard stop that needed the player. Now it says whom it waits for and that it goes on by
-- itself. Tests 1, 5 fail on 2.5.0; 2, 3, 4 and 6 are guards for what already worked (open survives the runner's own
-- relog, a ride going on keeps its driver, the 2.4.8 safety rule).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock runner with BEA and CAL (plus any more) on the crew list, all of the group's in one group, the crew rule on
local function setup(more)
	local crew = { { name = BEA, role = "lock", app = false }, { name = CAL, role = "lock", app = false } }
	for _, n in ipairs(more or {}) do crew[#crew + 1] = { name = n, role = "lock", app = false } end
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", crewRule = true, saved = { Wuber = { coach = true, chars = chars } } })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "WARLOCK" }) end
	for _, n in ipairs(more or {}) do w:addBot(n, { spot = "Orgrimmar", class = "WARLOCK" }) end
	T.settle(w)
	local g = w:group({ ANA, BEA, CAL })
	w:advance(2)
	return w, a, a.W.Drive, g
end

local function hasText(a, want)
	for t in pairs(H.drawnTextSet(a)) do
		if type(t) == "string" and t:find(want, 1, true) then return true end
	end
	return false
end

local function redraw(a)
	a.W.UI.ShowDrive("crew")
	a.world:advance(0.5)
	a.W.UI.ShowDrive("console")
	a.world:advance(1)
end

local function readyHas(DR, text)
	for _, l in ipairs(DR.Readiness()) do if l.text == text then return true end end
	return false
end

-- opened by a click on the Drive screen's Open pill, as the player does
local function openByClick(w, a, DR)
	T.openDrive(a)
	T.clickGo(a)
	w:advance(2)
	ok(DR.IsOpen(), "the Open click opened the driver")
	eq(DR.AutoPauseReason(), nil, "control: the crew is complete, not paused")
end

test("crew relog 1: a clicker logs out to relog: the Drive screen says whom it waits for, then goes on by itself", function()
	local w, a, DR, g = setup()
	openByClick(w, a, DR)
	w:player(CAL).online = false -- logged out: the game keeps them in the group, offline
	w:rosterChanged(g)
	w:advance(2)
	eq(DR.AutoPauseReason(), "crew", "paused for the crew while only two can click (the 2.4.8 rule)")
	local want = "Waiting for Cal Brown to come back online: driving goes on by itself."
	eq(DR.Plan().sub, want, "the plan names who it waits for")
	redraw(a)
	ok(hasText(a, want), "the Drive screen says so")
	ok(not hasText(a, LINE), "and does not tell the player to invite someone already in the group")
	ok(readyHas(DR, want) and not readyHas(DR, LINE), "the Ready checklist agrees")
	-- back in (no roster event needed: the queue timer looks every second)
	w:player(CAL).online = true
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "back online: the pause lifts by itself")
	ok(DR.IsOpen(), "still open: no click needed")
	eq(DR.Plan().title, "Open · waiting for riders", "the Drive screen is back to open")
	T.clean(w)
end)

test("crew relog 2: a clicker who left the group still gets the invite line (they need an invite)", function()
	local w, a, DR = setup()
	openByClick(w, a, DR)
	w:leave(CAL)
	w:advance(2)
	eq(DR.AutoPauseReason(), "crew", "paused for the crew")
	eq(DR.CrewWaitLine(), nil, "no waiting line: they are not in the group")
	eq(DR.Plan().sub, LINE, "the plan says to invite them")
	T.clean(w)
end)

test("crew relog 3: the runner logs out and back in: still open, and taking riders again by itself", function()
	local w, a, DR, g = setup()
	openByClick(w, a, DR)
	local saved = w:logout(a)
	w:rosterChanged(g)
	w:advance(30)
	w:player(ANA).online = true
	local a2 = w:addClient(ANA, { saved = saved, spot = SPOT, class = "WARLOCK", crewRule = true, allowMissing = true })
	w:rosterChanged(g)
	w:advance(3)
	local DR2 = a2.W.Drive
	ok(DR2.IsOpen(), "Open (GO ONLINE) survives the relog")
	eq(DR2.AutoPauseReason(), nil, "not paused once the group is read")
	local b = DR2.NetBeacon()
	eq(b and b.state, "open", "riders see the driver open again")
	T.clean(w)
end)

test("crew relog 4: a clicker relogs mid-ride: the rider keeps the driver (paused) and the ride goes on after", function()
	local w, a, DR, g = setup()
	openByClick(w, a, DR)
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	local ride = r.W.RequestRide(key(ANA))
	ok(ride ~= nil, "the rider asks")
	w:advance(10)
	local rk = next(DR.customers)
	local c = rk and DR.customers[rk]
	eq(c and c.state, "joined", "the rider is in the group")
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(10)
	eq(DR.customers[rk] and DR.customers[rk].state, "joined", "the ride is kept during the gap")
	local d = r.W.drivers[key(ANA)]
	eq(d and d.state, "paused", "the rider sees the driver paused, not gone")
	w:player(CAL).online = true
	w:rosterChanged(g)
	w:advance(10)
	eq(DR.AutoPauseReason(), nil, "back: not paused")
	eq(DR.customers[rk] and DR.customers[rk].state, "joined", "the ride is still on")
	T.clean(w)
end)

test("crew relog 5: eight Warlocks in split groups: the waiting line names only the clicker of this group who is offline", function()
	local w, a, DR, g = setup({ "Dan Gray", "Eve Black", "Fay White", "Gus Green", "Hal Stone" })
	openByClick(w, a, DR)
	w:group({ "Dan Gray", "Eve Black", "Fay White", "Gus Green", "Hal Stone" })
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "the other group's Warlocks change nothing here")
	w:player(BEA).online = false
	w:rosterChanged(g)
	w:advance(2)
	eq(DR.AutoPauseReason(), "crew", "paused: only two here can click")
	eq(DR.Plan().sub, "Waiting for Bea Jones to come back online: driving goes on by itself.", "names only Bea")
	w:player(BEA).online = true
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "back: goes on by itself")
	T.clean(w)
end)

test("crew relog 6: during the gap riders who ask are still refused (never listed with too few to click)", function()
	local w, a, DR, g = setup()
	openByClick(w, a, DR)
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	w:player(CAL).online = false
	w:rosterChanged(g)
	w:advance(2)
	ok(DR.CrewWaitLine() ~= nil, "the waiting line shows")
	eq(DR.NetBeacon(), nil, "not listed to new riders (no ride going on)")
	r.W.Ping()
	w:advance(8)
	local d = r.W.drivers[key(ANA)]
	ok(d == nil or d.state ~= "open", "the rider does not see the driver open")
	T.clean(w)
end)
