-- Module: Drive.Glow
-- Purpose: GLOW UP (2.9.0): riders' tips light up their driver. Counts the tipped rides of this window (DRIVE_PAID),
--   keeps the bars and the road clocks (W.Char().glow), fires DRIVE_GLOW. No UI here: no frames, no textures.
--   And on every client, what tips put over other heads: the tier the paying rider already knows of (W.GlowSeen), when a driver's
--   tier rose (W.GlowRose), and who wears the BALLER shades (W.BallerMark).
-- API: DR.GlowInfo, DR.GlowWire, DR.GlowTick, DR.GlowName, DR.GlowNext, DR.GlowProgress, DR.GlowTierNow, W.GlowSeen,
--   W.GlowAhead, W.GlowRose, W.BallerMark, W.BallerMarked, W.BallerMarkLeft, W.BallerAny, W.BallerRestore, W.BALLER_OLD_SECS
-- Internals: Mod.rides (the tips per ride in memory), Mod.reset (tests), forecast, shades, saveHeard
-- Uses: (none)
-- Later: Net.Beacons (W.GlowOf, glowRow: is this driver known), Drive.Service (DR.Selling), Drive.Core (DR.Role, DR.IsCaptain, DR.IsCrewKey), Drive.Book (DR.BookOwn),
--   Drive.Queue (DR.Find, DR.owing, DR.leftUnpaid, DR.recentLeft), Drive.Net (DR.NetCheck; its 5 s clock calls
--   DR.GlowTick) (all through the W / DR tables at run time)
-- Events: listens Listen DRIVE_PAID, Listen SETTINGS, Listen DRIVE, Listen RIDE_GLOW, Listen DRIVERS, login;
--   fires DRIVE_GLOW (tier, wasTier, why; after a payment also who paid and how much), BALLER_MARK (key, true | false)
-- Standalone: no
-- Test: tests/drive/glow_count_test.lua, tests/drive/glow_clock_test.lua, tests/net/glow_wire_test.lua
-- From: new in 2.9.0
--
-- The sums (brief section 2; every number from W.GLOW in Core/Base.lua):
--   a counted ride: bars + 1 (a BALLER one: + BALLER_BARS and at least the next tier), road clock 0; reaching MAX
--     starts SUPERNOVA (NOVA_SECS). In SUPERNOVA a counted ride adds NOVA_ADD (BALLER: NOVA_ADD_BALLER), never over
--     NOVA_MAX.
--   bars never fade below SUPERNOVA: LIT, GLOWING and BLAZING are kept (on the road, closed or logged off) until the
--     driver reaches SUPERNOVA.
--   SUPERNOVA runs out (its clock counts road time only): bars NOVA_BACK ("burnout"), and it builds again.
-- "On the road" is the beacon's own condition on the glow's window: selling (DR.Selling; raid summons never beacon)
-- on the runner's window (Role "driver" and captain). Crew windows get no glow of their own: every crew window hears
-- the same PAID fact (Drive.Queue applyPaid fires DRIVE_PAID once per window), only the runner's counts it.
-- The clocks run on Drive.Net's existing 5 s clock: with no glow saved, one nil check and nothing else.
--
local _, W = ...
local Mod = W.Module("Drive.Glow", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local G = W.GLOW
local MAX_RIDES = 100 -- tips remembered per ride (oldest out, as countedIds in Drive/Rank.lua)
local rides, order = {}, {} -- [customer key] = { tip = summed copper over the fare, bars = bars it gave, from = tier before }
local onRoad = false -- (memory) the last clock tick was on the road: the next one adds road time
local mineWas -- (memory) "Show my GLOW UP" as last seen, for the "setting" event
local roadWas -- (memory) onTheRoad() as last seen, for the "state" event

local function wall()
	local ok, t = pcall(time)
	return ok and tonumber(t) or 0
end

local function tierOf(bars)
	bars = tonumber(bars) or 0
	for i = #G.TIERS, 1, -1 do
		if bars >= G.TIERS[i] then return i end
	end
	return 0
end

-- the saved state's tier (SUPERNOVA while its clock runs)
local function tierNow(g)
	if type(g) ~= "table" then return 0 end
	if g.nova then return #G.TIERS end
	return tierOf(g.bars)
end

local function mineOn()
	local db = W.db
	return not (type(db) == "table" and db.glowMine == false)
end

local function ask(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
	return nil
end

-- the window whose beacon riders hear for this crew: the runner's (a solo driver is their own runner)
local function owner()
	return ask("Role") == "driver" and ask("IsCaptain") == true
end

local function onTheRoad()
	return owner() and ask("Selling") == true
end

local function saved()
	if type(W.Char) ~= "function" then return nil end
	local c = W.Char()
	return type(c) == "table" and c.glow or nil
end

-- one of the player's own characters (the saved data, the crew, the own-characters book), as Eats/Titles.lua
local function ownCharacter(key)
	if key == W.myKey then return true end
	local db = W.db
	if type(db) == "table" and type(db.chars) == "table" and db.chars[key] ~= nil then return true end
	return ask("IsCrewKey", key) == true or ask("BookOwn", key) == true
end

-- the ride row the payment was for (Drive.Queue applyPaid looks in the same places)
local function customer(name, key)
	local c = ask("Find", name)
	if type(c) == "table" then return c end
	for _, list in ipairs({ DR.owing, DR.leftUnpaid, DR.recentLeft }) do
		local e = type(list) == "table" and list[key] or nil
		if type(e) == "table" and type(e.c) == "table" then return e.c end
	end
	return nil
end

local function remember(key, r)
	if rides[key] == nil then
		order[#order + 1] = key
		if #order > MAX_RIDES then rides[table.remove(order, 1)] = nil end
	end
	rides[key] = r
end

local function changed(tier, was, why, from, copper)
	if mineOn() then W.Fire("DRIVE_GLOW", tier, was, why, from, copper) end
	if tier ~= was then
		if type(DR.NetCheck) == "function" then W.Safe("glow beacon", DR.NetCheck) end
		if type(W.CheckMilestones) == "function" and W.loggedIn then W.Safe("milestones", W.CheckMilestones) end
	end
end

-- One counted ride (baller: its tip reached W.BALLER_TIP; upgrade: the ride had counted 1 bar, now the missing ones).
local function count(baller, upgrade, fromTier, from, copper)
	local c = W.Char()
	local g = c.glow
	if type(g) ~= "table" then
		g = { bars = 0, road = 0, seen = wall(), top = 0, novas = 0 }
		c.glow = g
	end
	local was = tierNow(g)
	if g.nova then
		local add = G.NOVA_ADD
		if baller then add = upgrade and (G.NOVA_ADD_BALLER - G.NOVA_ADD) or G.NOVA_ADD_BALLER end
		if upgrade and (tonumber(fromTier) or 0) < #G.TIERS then add = 0 end -- (3.0.0: this ride's first part lit it, with its whole time)
		g.nova = math.min(G.NOVA_MAX, (tonumber(g.nova) or 0) + add)
	else
		local bars = tonumber(g.bars) or 0
		if baller then
			local base = upgrade and (fromTier or was) or was
			local add = upgrade and (G.BALLER_BARS - 1) or G.BALLER_BARS
			bars = math.max(bars + add, G.TIERS[base + 1] or G.MAX)
		else
			bars = bars + 1
		end
		g.bars = math.min(G.MAX, bars)
		g.road = 0
		if g.bars >= G.MAX then
			g.nova = G.NOVA_SECS
			g.novas = (tonumber(g.novas) or 0) + 1
		end
	end
	local tier = tierNow(g)
	if tier > (tonumber(g.top) or 0) then g.top = tier end
	changed(tier, was, baller and "baller" or "tip", from, copper)
end

-- DRIVE_PAID: name, copper, tip (this payment's part over the fare), cashierKey, mine, how ("t" | "m"), price
W.Listen("DRIVE_PAID", function(name, copper, tip, _, _, how, price)
	if how == "m" then return end -- paid by hand: no trade, no tip
	price = tonumber(price) or 0
	if price <= 0 then return end -- (a payment with no customer row has price 0 too)
	if not owner() then return end
	local key = W.Str(name) and W.Key(name)
	if not key or ownCharacter(key) then return end
	local c = customer(name, key)
	if type(c) == "table" and c.crewRide then return end
	local r = rides[key]
	-- the first payment of a ride (nothing paid before it): a new ride, whatever this rider paid before
	if type(c) == "table" and (tonumber(c.paid) or 0) - (tonumber(copper) or 0) <= 0 then r = nil end
	if not r then
		r = { tip = 0 }
		remember(key, r)
	end
	r.tip = r.tip + math.max(0, math.floor(tonumber(tip) or 0))
	local ballerNeed = (type(c) == "table" and c.wuberHour and (tonumber(c.ballerTip) or W.BALLER_HOUR_TIP or 25000))
		or (tonumber(W.BALLER_TIP) or math.huge)
	local baller = r.tip >= ballerNeed
	if not r.bars then
		if r.tip < math.max(1, math.ceil(price * G.MIN_PCT / 100)) then return end
		r.from = tierNow(saved())
		r.bars = baller and G.BALLER_BARS or 1
		count(baller, false, nil, name, copper)
	elseif baller and r.bars < G.BALLER_BARS then
		r.bars = G.BALLER_BARS
		count(true, true, r.from, name, copper)
	end
end)

-- The SUPERNOVA clock (Drive.Net's 5 s clock). Road time only: closed, logged off or another window adds nothing.
-- Below SUPERNOVA nothing runs down: the bars wait for the next tipped ride however long it takes.
-- (3.0.0) Paused, by hand or by itself, is no road time either; the glow itself stays.
function DR.GlowTick()
	local g = saved()
	if g == nil then return end
	if not onTheRoad() or ask("IsPaused") == true or ask("AutoPauseReason") ~= nil then
		onRoad = false
		return
	end
	local t = wall()
	local last = tonumber(g.seen) or t
	if not onRoad then
		-- the first road tick after a break: no road time for the break
		onRoad = true
		g.seen = t
		return
	end
	g.seen = t
	if t <= last then return end -- (a clock set back: only seen moves)
	local dt = math.min(t - last, G.TICK_CAP)
	if g.nova then
		g.nova = (tonumber(g.nova) or 0) - dt
		if g.nova <= 0 then
			g.nova, g.bars, g.road = nil, G.NOVA_BACK, 0
			changed(tierOf(g.bars), #G.TIERS, "burnout")
		end
	end
end

-- tier, bars as shown: 0 when nothing is lit, "Show my GLOW UP" is off, or not open as a driver on this glow's window
function DR.GlowTierNow()
	local g = saved()
	if g == nil or not mineOn() or not onTheRoad() then return 0, 0 end
	return tierNow(g), g.nova and G.MAX or (tonumber(g.bars) or 0)
end

-- DR.GlowInfo() -> { tier = 0..4, bars = 0..10, toNext = <bars to next tier | nil at top>,
--   left = <SUPERNOVA's road secs left | nil below it>, nova = true|nil }
function DR.GlowInfo()
	local tier, bars = DR.GlowTierNow()
	local g = saved()
	local info = { tier = tier, bars = bars }
	if tier >= #G.TIERS then
		info.nova = true
		info.left = math.max(0, tonumber(g.nova) or 0)
	else
		info.toNext = G.TIERS[tier + 1] - bars
	end
	return info
end

-- DR.GlowWire() -> nil (not on the road, or nothing to say), "0" (the setting is off), "1".."9" (bars), "X" (SUPERNOVA)
function DR.GlowWire()
	if not onTheRoad() then return nil end
	if not mineOn() then return "0" end
	local g = saved()
	if g == nil then return nil end
	if g.nova then return "X" end
	local bars = math.floor(tonumber(g.bars) or 0)
	if bars <= 0 then return nil end
	if bars >= G.MAX then return "X" end
	return tostring(bars)
end

-- DR.GlowName(tier) -> "LIT" / "GLOWING" / "BLAZING" / "SUPERNOVA" (nil for 0)
function DR.GlowName(tier)
	local n = G.NAMES[tonumber(tier) or 0]
	return n and W.L[n] or nil
end

local function minutes(secs)
	return math.max(0, math.ceil((tonumber(secs) or 0) / 60))
end

-- DR.GlowNext(info) -> "4 more tipped rides to SUPERNOVA" / "1 more tipped ride to GLOWING";
--   at the top: "You're SUPERNOVA: 30 min on the road. Each tipped ride adds 10."; nil when off
function DR.GlowNext(info)
	if type(info) ~= "table" or (tonumber(info.tier) or 0) < 1 then return nil end
	if info.nova or info.tier >= #G.TIERS then
		return W.Lf("You're SUPERNOVA: %d min on the road. Each tipped ride adds %d.", minutes(info.left), G.NOVA_ADD / 60)
	end
	local n, to = tonumber(info.toNext) or 1, DR.GlowName(info.tier + 1)
	if n == 1 then return W.Lf("1 more tipped ride to %s", to) end
	return W.Lf("%d more tipped rides to %s", n, to)
end

-- DR.GlowProgress(info) -> "You're GLOWING: 2 more tipped rides to BLAZING"; at the top the SUPERNOVA line alone;
--   nil when off
function DR.GlowProgress(info)
	local line = DR.GlowNext(info)
	if not line then return nil end
	if info.nova or info.tier >= #G.TIERS then return line end
	return W.Lf("You're %s: %s", DR.GlowName(info.tier), line)
end

-- Opening/closing/mode changes show or hide the own glow at once with a non-tip why ("state"),
-- and closing stops the road clock immediately so closed seconds between ticks never count toward SUPERNOVA.
local function syncRoad()
	local road = onTheRoad()
	if not road then onRoad = false end
	if roadWas == nil then roadWas = road return end
	if road == roadWas then return end
	roadWas = road
	if not mineOn() then return end
	local g = saved()
	local real = g ~= nil and tierNow(g) or 0
	if real < 1 then return end
	if road then
		W.Fire("DRIVE_GLOW", real, 0, "state")
	else
		W.Fire("DRIVE_GLOW", 0, real, "state")
	end
end

-- "Show my GLOW UP" switched: every screen hears it once (tier as shown now, tier as shown before)
W.OnLogin(function()
	if mineWas == nil then mineWas = mineOn() end
	if roadWas == nil then roadWas = onTheRoad() end
end)
W.Listen("DRIVE", syncRoad)
W.Listen("SETTINGS", function(key)
	local on = mineOn()
	if mineWas == nil then mineWas = on
	elseif on ~= mineWas then
		mineWas = on
		local g = saved()
		local real = onTheRoad() and tierNow(g) or 0
		if on then changed(real, 0, "setting") else
			W.Fire("DRIVE_GLOW", 0, real, "setting")
			if type(DR.NetCheck) == "function" then W.Safe("glow beacon", DR.NetCheck) end
		end
	end
	if key == nil or key == "drive" then syncRoad() end
end)

---------------------------------------------------------------------------
-- What everybody sees over heads (FX.Nameplates draws it): the GLOW UP a rider already knows of
---------------------------------------------------------------------------

-- real time (time()): the same after a /reload or a restart
local function wallNow() return type(W.WallNow) == "function" and W.WallNow() or W.Now() end

-- The GLOW UP a rider has just paid for (RIDE_GLOW, their own ride) is known before the driver's beacon says it: the forecast,
-- FORECAST s at most
local FORECAST = 20
local function heardRow(key) return W.Mod("Net.Beacons").glowRow(key) end
local forecast = {} -- [driver key] = { tier, untilAt = wallNow() value }

-- W.GlowSeen(key) -> the tier to show over this driver's head: W.GlowOf's, or the forecast while that is higher (0: none, or no such
-- driver)
function W.GlowSeen(key)
	if key == nil or (key ~= W.myKey and not heardRow(key)) then return 0 end
	local tier = tonumber((W.GlowOf(key))) or 0
	local f = forecast[key]
	return f and f.tier > tier and wallNow() < f.untilAt and f.tier or tier
end

-- W.GlowAhead() -> true while a GLOW UP that was just paid for waits for its driver's beacon
function W.GlowAhead() return next(forecast) ~= nil end

-- W.GlowRose(key) -> when this driver's beacon last said a higher tier than the one before (W.Now()), or nil
function W.GlowRose(key)
	local d = key ~= nil and heardRow(key)
	return d and d.glowRoseAt or nil
end

W.Listen("RIDE_GLOW", function(r)
	local g = type(r) == "table" and r.glow
	if type(g) ~= "table" or not g.up then return end
	local key = W.Str(r.driverKey) or W.Key(W.Str(r.driver))
	local tier = tonumber(g.tier) or 0
	if key and tier >= 1 and heardRow(key) then forecast[key] = { tier = tier, untilAt = wallNow() + FORECAST } end
end)
-- over: the driver is gone, the time is up, or the beacon says it now
W.Listen("DRIVERS", function()
	for key, f in pairs(forecast) do
		if not heardRow(key) or wallNow() >= f.untilAt or (tonumber((W.GlowOf(key))) or 0) >= f.tier then forecast[key] = nil end
	end
end)
Mod.forecast = forecast

---------------------------------------------------------------------------
-- BALLER MODE: who wears the Gold Aviator Shades (2.8.1; 2.8.2: 3 days). Heard from other players' "U" and set for this player by
-- Net.Rides; FX.Nameplates draws them. The ends are time() values: a heard "2"/"4" is saved (W.db.ballerHeard) so a /reload
-- keeps showing them.
---------------------------------------------------------------------------

local BALLER_RIDE_TTL = 1200 -- s: a BALLER ride under way ("1") counts at most this long without news
W.BALLER_OLD_SECS = 600       -- s: a 2.8.1 sender's "2" carries no time left: its own 10 minutes
local BALLER_HEARD_MAX = 200 -- heard shades kept over a /reload, at most
local shades = {}            -- [key] = { untilAt = wallNow() value, ride = bool }

local function myKeyNow() return W.myKey or (W.Me and W.Key(W.Me())) end

-- W.BallerMarked(name or key) -> true while that player wears the shades
function W.BallerMarked(nameOrKey)
	local key = W.Key(W.Str(nameOrKey))
	local e = key and shades[key]
	return e ~= nil and wallNow() < (e.untilAt or 0)
end

-- seconds left on a key's shades (any key), or nil
function W.BallerMarkLeft(nameOrKey)
	local key = W.Key(W.Str(nameOrKey))
	local e = key and shades[key]
	if not e or not W.BallerMarked(key) then return nil end
	return math.max(0, (e.untilAt or 0) - wallNow())
end

-- W.BallerAny(but) -> true while anybody (but this key) wears them
function W.BallerAny(but)
	local t = wallNow()
	for k, e in pairs(shades) do
		if k ~= but and t < (e.untilAt or 0) then return true end
	end
	return false
end

-- the heard shades kept for a /reload: W.db.ballerHeard[key] = end (time()); never my own (Net.Rides keeps those)
local function saveHeard(key, untilAt)
	local db = W.db
	if type(db) ~= "table" or not key or key == myKeyNow() then return end
	if type(db.ballerHeard) ~= "table" then
		if not untilAt then return end
		db.ballerHeard = {}
	end
	local list = db.ballerHeard
	if not untilAt then list[key] = nil return end
	if list[key] == nil then
		local n, t = 0, wallNow()
		for k, v in pairs(list) do
			if (tonumber(v) or 0) <= t then list[k] = nil else n = n + 1 end
		end
		if n >= BALLER_HEARD_MAX then return end
	end
	list[key] = untilAt
end

-- Marks a key's shades. flag "1": a BALLER ride under way (at most BALLER_RIDE_TTL); "2" (paid) and "4" (still wearing
-- them): until expiresAt (a time() value; "2" without one: W.BALLER_SHADES_SECS from now); "0" (undone) and "3"
-- (hidden by their owner): gone. Says BALLER_MARK (key, true | false).
function W.BallerMark(nameOrKey, flag, expiresAt)
	local key = W.Key(W.Str(nameOrKey))
	if not key or key == "" then return false end
	if flag == "0" or flag == "3" or flag == false or flag == nil then
		shades[key] = nil
		saveHeard(key, nil)
		W.Fire("BALLER_MARK", key, false)
		return true
	end
	local t = wallNow()
	for k, e in pairs(shades) do -- (what has run out goes here: asking about it changes nothing)
		if t >= (e.untilAt or 0) then shades[k] = nil end
	end
	expiresAt = W.Num(expiresAt)
	if flag == "2" or flag == "4" then
		local untilAt = expiresAt or (t + (W.BALLER_SHADES_SECS or 259200))
		shades[key] = { untilAt = untilAt, ride = false }
		saveHeard(key, untilAt)
	else
		shades[key] = { untilAt = expiresAt or (t + BALLER_RIDE_TTL), ride = true }
	end
	W.Fire("BALLER_MARK", key, true)
	return true
end

-- W.BallerRestore() -> how many heard shades came back after a /reload or a login: those that have not ended yet
function W.BallerRestore()
	local db = W.db
	local list = type(db) == "table" and type(db.ballerHeard) == "table" and db.ballerHeard or nil
	if not list then return 0 end
	local t, n = wallNow(), 0
	for k, v in pairs(list) do
		local untilAt = tonumber(v)
		if type(k) ~= "string" or not untilAt or untilAt <= t or k == myKeyNow() then
			list[k] = nil
		elseif not shades[k] then
			shades[k] = { untilAt = untilAt, ride = false }
			n = n + 1
		end
	end
	return n
end
W.OnLogin(function() W.Safe("baller restore", W.BallerRestore) end)

Mod.rides = rides
Mod.GlowInfo = DR.GlowInfo
function Mod.reset()
	for k in pairs(rides) do rides[k] = nil end
	for i = #order, 1, -1 do order[i] = nil end
	onRoad, mineWas, roadWas = false, nil, nil
end
