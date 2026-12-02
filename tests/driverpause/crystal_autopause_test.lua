-- (2.4.8.1) The soul-shard crystal beside the shard count turns only while the driver is open and not paused. The
-- automatic pause (the crew is not complete, away, in an instance, on a flight) is a pause too: the Drive screen says
-- "Paused: crew not complete" or "Paused: away", so the crystal must not keep turning as if the driver took riders.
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

local function shown(g) return g.crystalBox ~= nil and g.crystalBox:IsShown() and true or false end

test("crystal autopause 1: the crew leaves while open: the Drive screen says paused and the crystal stops", function()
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
	eq(shown(g), true, "control: open with the crew, the crystal turns")
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	eq(DR.Plan().title, "Paused: crew not complete", "the Drive screen says paused")
	g = gauge(a)
	eq(shown(g), false, "paused for the crew: the crystal does not turn")
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "the crew is back")
	g = gauge(a)
	eq(shown(g), true, "open again: the crystal is back")
	T.clean(w)
end)

test("crystal autopause 2: away (AFK) while open: paused, and the crystal stops", function()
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
	eq(shown(g), true, "control: open, the crystal turns")
	afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), "away", "away")
	eq(DR.Plan().title, "Paused: away", "the Drive screen says paused")
	g = gauge(a)
	eq(shown(g), false, "paused while away: the crystal does not turn")
	afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	g = gauge(a)
	eq(shown(g), true, "back: the crystal is back")
	T.clean(w)
end)
