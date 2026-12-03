-- A driver whom Wuber has paused by itself (away, on a flight path, inside an instance: "Pause driving when I am
-- away, in an instance or on a flight", on by default) invites and whispers nobody, and the Drive screen says
-- "Paused: ...". Riders must hear the same: the driver's beacon says "paused", so the rider's list and map show the
-- driver muted and the rider's Request is refused at once ("paused"). Before, the beacon still said "open": riders
-- saw an open driver who never invited anyone, and on a flight the driver's pin crossed the whole map.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- an open driver (AFK flag and flight set by the test: state.afk, state.taxi) and a rider who hears them
local function world()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	local r = T.rider(w, nil, { spot = "Orgrimmar" })
	T.settle(w)
	local state = { afk = false, taxi = false }
	a.env.UnitIsAFK = function() return state.afk end
	a.env.UnitOnTaxi = function() return state.taxi end
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	r.W.Ping()
	w:advance(8)
	return w, a, r, DR, state
end

local function heard(r)
	return r.W.drivers[key(T.ANITA)]
end

test("autopause beacon 1: on a flight the driver's beacon says paused, and open again after landing", function()
	local w, a, r, DR, st = world()
	local d = heard(r)
	ok(d ~= nil, "the rider hears the driver")
	eq(d and d.state, "open", "control: open")
	st.taxi = true
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "flight", "the driver is paused by the flight")
	eq(DR.NetBeacon() and DR.NetBeacon().state, "paused", "the beacon says paused")
	w:advance(8)
	d = heard(r)
	eq(d and d.state, "paused", "the rider hears paused")
	local ride, why = r.W.RequestRide(key(T.ANITA))
	eq(ride, nil, "no ride while the driver flies")
	eq(why, "paused", "refused as paused")
	st.taxi = false
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "landed")
	w:advance(8)
	d = heard(r)
	eq(d and d.state, "open", "landed: the rider hears open again")
	T.clean(w)
end)

test("autopause beacon 2: away (AFK) and inside an instance the beacon says paused", function()
	local w, a, r, DR, st = world()
	st.afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), "away", "away")
	w:advance(8)
	eq(heard(r) and heard(r).state, "paused", "away: the rider hears paused")
	st.afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(8)
	eq(heard(r) and heard(r).state, "open", "back: open")
	a.player.instance = "party"
	a:fire("PLAYER_ENTERING_WORLD", false, false)
	eq(DR.AutoPauseReason(), "instance", "instance")
	eq(DR.NetBeacon() and DR.NetBeacon().state, "paused", "instance: the beacon says paused")
	T.clean(w)
end)

test("autopause beacon 3: with the setting off the driver stays open on a flight", function()
	local w, a, r, DR, st = world()
	DR.SetOpt("autoPause", false)
	st.taxi = true
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "setting off: no pause")
	eq(DR.NetBeacon() and DR.NetBeacon().state, "open", "setting off: the beacon stays open")
	T.clean(w)
end)
