-- Module: UI.Kit
-- Purpose: Rider app shared kit: window constants, the ui state table (UI.state), small helpers, driver and
--   ride views (UI.Drivers, UI.Driver, UI.Ride, UI.Prominence), flight-cost lines, UI.HabitLine,
--   group/network checks.
-- API: W.UI, UI.DEFAULT_SCALE, UI.PHONE, UI.LIST_PAD, UI.state, UI.Duration, UI.SummonWait, UI.Ordinal,
--   UI.Prominence, UI.Drivers, UI.Driver, UI.Ride, UI.HabitLine, UI.MayOpen, UI.PlaceCardTop, UI.LiftCardOverToasts, UI.CardCoveredByBig,
--   UI.Gate, UI.Act, UI.Block, UI.BlockArg, UI.BlockPart, UI.BlockParts, UI.HomeView, UI.RiderPlaces, UI.Float,
--   UI.ItemAt, UI.CutAfter (a list of data filled again by id), UI.Still (no click on a row that has just moved),
--   UI.NeedsRestart (the files every page stands on are not loaded),
--   UI.ListenWords (3.0.0: the Ride page's line where Wuber can only listen)
--   MayOpen(what): the one "may I open now?" answer for everything that opens by itself. what: "bird", "inflight",
--   "tip", "coach" or "milestone". Returns true, or false and the first common rule that says no: "combat",
--   "cinematic" (a cinematic or movie plays), "login" (the first 2 s after login), "other" (with the name of the
--   self-opening thing already up that it waits for). Read-only. Each thing keeps its own extra rules.
-- Internals: BEZEL, BODY_H, CARD_GAP, CARD_H, ENDED, HOME_H, INNER, ISLAND_H, ISLAND_W, LIST_TOP, MAP_H, N,
--   Calm, PAD, PHONE_H, PHONE_W, REFRESH_GAP, REQUEST_TIMEOUT, RIDE_RANK, S, SEARCH_H, CHIP_ROW_H, CHIP_H, SHEET_HIDDEN, SHEET_TOP, STATUS_H, TOP_H, WIN_H,
--   WIN_W, call, cancellable, clamp, driverView, duration, inCombat, inGroup, inGroupWith, macroSafe,
--   money, myKey, now, onNetwork, ordinal, prominence, rideActive, rideView, safeScript, setShown, ui,
--   WIDE_W, inRaid, threeSlice (the Fold's 3-slice backgrounds: UI.Phone, UI.Settings.Panel), WinH, BodyH, PhoneH, SetWinH;
--   ReadPrice (the price a button may ask for: UI.Secure, UI.Eats.Shop);
--   the self-appearing cards: DOCK_TOP_Y, CARD_SHIFT, aboveStrata, strataRank, lowerStrata, rectOf, hits, bigPieces, coveredByBig,
--   liftOverToasts, placeTop, inRaidOrInstance, summonWaiting, raidSummonActive, drivingNow
-- Uses: (none: Core via W)
-- Later: UI.Bird (Card: is the Skip the bird card up, for UI.MayOpen), UI.Toasts (UI.ToastFrames, UI.ChatBox, UI.HudBoxes,
--   UI.ClearOfHud), UI.Rider.Home (UI.RaidHere), Theme.Stack (T.Column, for UI.Float), UI.Secure (UI.Cover, UI.SlotButtons),
--   UI.Driver.Mini (UI.DriveSlot), UI.Rider.ListBar (Order: the rider's sort) and Net.DriverList (W.DriverList.Sorted), for UI.Drivers
-- Events: listens login (the moment UI.MayOpen counts from), PAGE, WINDOW_DRAG (UI.Float); fires MAYOPEN_CLOSED, RESIZE
-- Standalone: yes
-- Test: tests/ui/kit_test.lua
-- From: UI.lua 1-421 (Wuber 2.2.1)
--
-- Wuber: the rider's app window (Home, Confirm, Finding, Driver found, Done, Sorry), its
-- tabs (Ride; Trips from UI_Trips.lua; Drive from Driver.lua), Settings (UI_Settings.lua,
-- the cog), the splash, toasts (one at a time), the milestone / level-up pop card, the
-- first-open coach marks and the minimap button. Round two: prominence (W.Prominence: the
-- cheaper the open driver, the stronger the glow; the founder's card brightest, with a
-- gold-violet edge, crown, shimmer and Founder chip), favourites, "Your usual", the watch
-- bell, time saved, queue place + countdown, the "book" screen (UI.Show("book", place),
-- UI.SetSearch), the route on the map strips, how to pay and combat requests.
-- Reads the network only through W.drivers / W.DriversSorted(), W.ride and Net's
-- functions, each guarded, so a missing piece never raises an error.
--
-- The Request and Cancel chat whispers need a hardware click on a secure macro button.
-- Those buttons (WuberRequestButton, WuberCancelButton) are parented to UIParent and laid
-- over the visible pill out of combat, never parented or anchored to the window: a
-- protected child would lock the window in combat.

local _, W = ...
local Mod = W.Module("UI.Kit", {})
local T = W.Theme
local A = T.Animate
local Try = T.Try

local UI = {}
W.UI = UI

local WIN_W, WIN_H, TOP_H = 360, 600, 56
-- The phone round the window (WuberFrame is the app's screen; the handset is drawn round it):
-- the status bar above it, the home indicator below, a bezel all round.
local STATUS_H, HOME_H, BEZEL = 26, 15, 8
local PHONE_W, PHONE_H = WIN_W + BEZEL * 2, WIN_H + STATUS_H + HOME_H + BEZEL * 2
local ISLAND_W, ISLAND_H = 92, 20
-- (2.9.0) the window's size when the player picked none: 100% (it was 1.15 from 17 Nov; the maintainer, 19 Dec: 90 is probably
-- too small for most people). A smaller screen still draws it smaller (UI.WantedScale). A size a player saved (W.db.scale)
-- is never changed.
UI.DEFAULT_SCALE = 1.0
UI.PHONE = { w = PHONE_W, h = PHONE_H, status = STATUS_H, home = HOME_H, bezel = BEZEL }
local BODY_H = WIN_H - TOP_H
local PAD = 18
local INNER = WIN_W - PAD * 2
local CARD_H, CARD_GAP = 64, 8 -- calm two-line rows (the author's pick, 01 v2)
-- (2.8.1) Ride home: a smaller map (the sheet starts at 120, was 170) and a handle that pulls the sheet up over it.
-- SHEET_HIDDEN: the sheet's top while the map is hidden: the window's drag strip takes the mouse over the page's top 56
-- (UI.Window HEAD.h; the place pill and the round header buttons sit in it), and the handle's 32 high target starts 14 over
-- the sheet's edge, so 70 keeps all of it clear of the strip. The map panel keeps the 42 it always had under the sheet's top.
local SHEET_TOP, SHEET_HIDDEN = 120, 70
local MAP_H = SHEET_TOP + 42
local LIST_TOP = 114 -- the list's clip starts here; its content is inset by UI.LIST_PAD so glows fit (2.8.1: was 128)
local SEARCH_H, CHIP_ROW_H, CHIP_H = 38, 32, 26 -- (2.8.1) "Where to?" 38 high (was 46); place chips drawn 26 (was 30) in a 32 high hit row
UI.LIST_PAD = 14
local REQUEST_TIMEOUT = 40
local REFRESH_GAP = 0.25 -- at most 4 refreshes a second

local ui = {
	screen = nil, manual = "home", confirmKey = nil, dismissed = {}, toasted = {},
	tabs = {}, pendingTabs = {}, dirty = true, lastRefresh = 0, animUntil = 0,
	cards = {}, cardPool = {}, filter = nil, scroll = 0, scrollTarget = 0,
}
UI.state = ui -- for tests and /dump

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function S(v) return W.Str(v) end
local function N(v) return W.Num(v) end

local function ret(ok, ...)
	if not ok then
		W.Error("UI", (...))
		return nil
	end
	return ...
end

-- Calls another file's function if it is there; errors are reported, never raised.
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	return ret(pcall(fn, ...))
end

local function now() return N(call(GetTime)) or 0 end
local function inCombat()
	if type(W.InCombat) == "function" then return call(W.InCombat) == true end
	return type(InCombatLockdown) == "function" and W.Plain(call(InCombatLockdown)) == true
end

local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error(script, err) end
	end)
end

-- Calm(gap, fn) -> ask: something that comes many times a second (a driver heard, a rider asking) is looked at once in gap seconds. The
-- first ask runs fn at once, those of the next gap seconds run it together, once, when the gap is over.
local function Calm(gap, fn)
	local last, due = nil, false
	local function run()
		due, last = false, now()
		fn()
	end
	return function()
		if due then return end
		local t = now()
		if not last or t < last or t - last >= gap then return run() end
		due = true
		W.After(gap - (t - last), run)
	end
end

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

local function money(c) return W.MoneyShown(c or 0) end

---------------------------------------------------------------------------
-- (3.0.0) A /reload after an update from a Wuber older than 2.6.0: the game loads a new file only when it starts, so Theme/Flow.lua
-- and Theme/Stack.lua, which every page stands on, are not there yet. Then the window does not open and says so instead, and no
-- card comes by itself. What stands outside the window (that message, the big button's console, the marks on the map) goes on, and
-- is measured in the plain way below until the game has been restarted.
---------------------------------------------------------------------------
local whole = type(T.Column) == "function" and type(T.FlowPlan) == "function"
if not whole then
	function T.TextHeight(fs, lines)
		local px = type(fs) == "table" and (fs.wuberPx or fs.wuberBase) or "body"
		lines = math.max(1, N(lines) or N(Try(fs, "GetNumLines")) or 1)
		return lines * T.DrawnSize(px) + (lines - 1) * T.Spacing(px)
	end
	function T.LineExtra() return 0 end
	function T.FitPart(part) return N(Try(part, "GetHeight")) or 0 end
	function T.Changed() return true end
	function T.Forget() end
end

-- UI.NeedsRestart([tell]) -> true while those two are missing. tell: the player asked for a page, so the message comes (again).
function UI.NeedsRestart(tell)
	if whole then return false end
	if tell and type(UI.Toast) == "function" then call(UI.Toast, W.L["Restart the game to finish updating Wuber."], "info") end
	return true
end

-- One line for a macro: no line breaks or pipes, at most `max` bytes.
local function macroSafe(text, max)
	text = S(text)
	if not text then return nil end
	text = text:gsub("[\r\n|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if text == "" then return nil end
	return W.Clean(text, max or 200)
end

local function setShown(region, shown)
	if shown then region:Show() else region:Hide() end
end

-- "14 min", "1 h 20 min", "3 h", "under a minute"
local function duration(sec)
	sec = N(sec) or 0
	if sec < 60 then return W.L["under a minute"] end
	local m = math.floor(sec / 60 + 0.5)
	if m < 60 then return W.Lf("%d min", m) end
	local h = math.floor(m / 60)
	m = m - h * 60
	if m == 0 then return W.Lf("%d h", h) end
	return W.Lf("%d h %d min", h, m)
end
UI.Duration = duration

-- A ready driver's summon wait in seconds: (3.0.0) the shared W.SUMMON_SECS (30) for every driver alike.
function UI.SummonWait() return W.SUMMON_SECS or 30 end

-- 1st, 2nd, 3rd, 4th, 11th, 22nd. The one place an ordinal is made: the English rule picks one of four keys, so a
-- language writes its own ("%d." for all four in German).
local function ordinal(n)
	n = math.floor(N(n) or 0)
	local tens, ones = n % 100, n % 10
	if tens < 11 or tens > 13 then
		if ones == 1 then return W.Lf("%dst", n) end
		if ones == 2 then return W.Lf("%dnd", n) end
		if ones == 3 then return W.Lf("%drd", n) end
	end
	return W.Lf("%dth", n)
end
UI.Ordinal = ordinal

---------------------------------------------------------------------------
-- Reading the network's data (plain values only)
---------------------------------------------------------------------------

local STATE_ORDER = { open = 1, busy = 2, paused = 3 }

local function driverView(d)
	if type(d) ~= "table" then return nil end
	local name = S(d.name)
	local key = S(d.key) or (name and W.Key(name))
	if not (name and key) then return nil end
	local x, y = N(d.x), N(d.y)
	if x and x > 1 then x = x / 1000 end
	if y and y > 1 then y = y / 1000 end
	local state = S(d.state)
	if not STATE_ORDER[state or ""] then state = "paused" end
	-- (3.0.0) a row passed on by others says what its driver said themselves earlier. To look at only
	local rank, team, badge, titled = N(d.rank), N(d.team), S(d.badge), S(d.service)
	local facts
	if W.RINGS_ON and d.told == true then facts = W.Mod("Net.RingRider").facts end -- rings
	if facts then
		local r, c, b, s = call(facts, d)
		rank, team, badge, titled = rank or N(r), team or N(c), badge or S(b), S(s) or titled
	end
	-- (team nil: unknown, no helpers line either way)
	if team then team = clamp(math.floor(team), 1, 3) end
	local service, searched = W.ShowService(titled, name) -- (searched: only where it is not the service that is drawn)
	local queue = N(d.queue)
	if queue then queue = clamp(math.floor(queue), 0, 40) end
	local creator = type(W.IsCreator) == "function" and call(W.IsCreator, key) == true
	local vig = type(W.IsVig) == "function" and call(W.IsVig, key) == true
	-- 2.4: the driver's verified summons (D field 22), 1..99999 or nil
	if rank and (rank < 1 or rank > 99999) then rank = nil end
	return {
		key = key, name = name, short = W.ShowName(name, "driver"), who = W.ShowName(name, "driver", "as"), dest = S(d.dest) or "Unknown",
		price = math.max(0, N(d.price) or 0), service = service, searched = searched, state = state,
		team = team, seats = N(d.seats), heard = N(d.heard), mapID = N(d.mapID), x = x, y = y,
		ahead = N(d.ahead), -- (3.0.0) riders before you with an open driver, 1 or 2 (D field 28)
		badge = badge, queue = queue, creator = creator, vig = vig, raw = d,
		rank = rank and math.floor(rank) or nil,
		onCall = W.Plain(d.onCall) == true or nil,
		wuberHour = W.Plain(d.wuberHour) == true or nil,
		-- the Warlock who casts, when the one riders talk to isn't one
		summoner = (S(d.summoner) and W.Key(S(d.summoner)) ~= key) and W.ShowName(S(d.summoner), "driver") or nil,
	}
end

-- How strongly a driver glows (0..1) and whether it is the creator. W.Prominence (NET) when
-- it is there; else the same rule here: open drivers by price rank, cheapest brightest,
-- capped at 0.7; the creator always 1.
local function prominence(d, list)
	if type(W.Prominence) == "function" then
		local ok, glow, isCreator = pcall(W.Prominence, d.raw or d)
		glow = ok and N(glow) or nil
		if glow then
			if isCreator ~= nil then d.creator = W.Plain(isCreator) == true end
			return clamp(glow, 0, 1), d.creator
		end
	end
	if d.creator then return 1, true end
	if d.state ~= "open" then return 0, false end
	local cheaper, n = 0, 0
	for _, o in ipairs(list or {}) do
		if o.state == "open" then
			n = n + 1
			if o.price < d.price then cheaper = cheaper + 1 end
		end
	end
	if n <= 1 then return 0.7, false end
	return 0.7 - 0.55 * cheaper / (n - 1), false
end
UI.Prominence = prominence

local function sortDrivers(list)
	-- (2.9.15) d.letDown also: known from others alone and not asked yet whether a whisper gets there
	for _, d in ipairs(list) do d.letDown, d.orderPrice = W.LetDown(d.key) or d.raw.told == true and W.Unchecked(d.key), W.OrderPrice(d) end
	table.sort(list, function(a, b)
		-- (2.9.6) known only from others' tables: below every open driver heard first-hand
		if (a.raw.told == true) ~= (b.raw.told == true) then return W.RowStanding(a) < W.RowStanding(b) end
		local oa, ob = STATE_ORDER[a.state] or 3, STATE_ORDER[b.state] or 3
		if oa ~= ob then return oa < ob end
		-- (2.9.6) who let this player down (no answer, a refusal) after the others in the same state
		if a.letDown ~= b.letDown then return b.letDown == true end
		if (a.wuberHour == true) ~= (b.wuberHour == true) then return a.wuberHour == true end
		if a.orderPrice ~= b.orderPrice then return a.orderPrice < b.orderPrice end -- (2.9.6: a lowered price settles first)
		-- the creator first among drivers of the same price
		if a.creator ~= b.creator then return a.creator == true end
		local ta, tb = W.TieRank(a.key), W.TieRank(b.key)
		if ta ~= tb then return ta < tb end
		return a.key < b.key
	end)
	return list
end

-- Every driver heard, in the order the rider has for the driver list (UI.Rider.ListBar), or the one asked for. "list" (3.0.0, the
-- usual one) is W.DriverList's: who can summon now first, then the price, and a very low fare behind everybody who is as
-- ready, so it leads no page. "best" is W.DriverList's too: whom Wuber picks by itself. Any
-- other: open first, then busy, then paused; within each the cheapest first, and there a very low fare stands where it
-- belongs. "any": all of them in no order that means something, for a count or a yes or no (sorting forty drivers is most of what
-- this costs).
-- "rows" (3.0.3): the engine's own rows, read only, no view made of any: for what is asked again and again and draws no name (the
-- minimap button's lights: the views of 120 drivers are 170 KB of garbage).
-- UI.Drivers(1): just the first one that has a view, in no order (what "is anyone heard" needs: the signal bars ask it at
-- every redraw, and a view of all forty is a lot to make for a yes or a no); the list is empty exactly when the full list is.
function UI.Drivers(atMost, order)
	local src
	if not (order or atMost) then
		local bar = W.Mod("UI.Rider.ListBar")
		order = type(bar) == "table" and type(bar.Order) == "function" and call(bar.Order) or nil
		if order == "best" then order = "list" end -- (the player's "best" is the list to look through)
	end
	local engine = type(W.DriversSorted) == "function"
	local best = (order == "list" or order == "best") and engine and not atMost and type(W.DriverList) == "table" and call(W.DriverList.Sorted, order)
	if type(best) == "table" then
		src = best
	elseif engine then
		local list = call(W.DriversSorted)
		if type(list) == "table" then src = list end
	end
	if not src then
		src = {}
		if type(W.drivers) == "table" then
			for _, d in pairs(W.drivers) do src[#src + 1] = d end
		end
	end
	if order == "rows" then return src end
	local out, seen = {}, {}
	for _, d in ipairs(src) do
		local v = driverView(d)
		if v and not seen[v.key] then
			seen[v.key] = true
			out[#out + 1] = v
			if atMost and #out >= atMost then return out end
		end
	end
	return (src == best or order == "any") and out or sortDrivers(out)
end

function UI.Driver(key)
	if not key or type(W.drivers) ~= "table" then return nil end
	local d = W.drivers[key]
	if not d and W.Key then d = W.drivers[W.Key(key) or ""] end
	return driverView(d)
end

local RIDE_RANK = { requesting = 1, accepted = 2, invited = 3, ingroup = 4, summoning = 5, portal = 6, arrived = 7, paying = 8, done = 9 }
local ENDED = { done = true, declined = true, cancelled = true, timeout = true, failed = true }

local function rideView()
	local r = W.ride
	if type(r) ~= "table" then return nil end
	local v = {
		id = S(r.id) or tostring(r), driver = S(r.driver) or W.L["your driver"], driverKey = S(r.driverKey),
		dest = S(r.dest) or W.L["your destination"], price = N(r.price), state = S(r.state) or "requesting",
		wuberHour = W.Plain(r.wuberHour) == true or nil,
		at = N(r.at), eta = N(r.eta), etaAt = N(r.etaAt), stage = S(r.stage), reason = S(r.reason), unreached = W.Plain(r.unreached) == true,
		service = S(r.service) and W.ShowService(S(r.service), S(r.driver)) or nil, summonUp = W.Plain(r.summonUp) == true,
		finishing = W.Plain(r.finishing) == true,
		unheard = r.toldNoSummon ~= nil and r.toldNoSummon == r.stage, summonFailed = W.Plain(r.summonFailed) == true, grouped = W.Plain(r.grouped) == true,
		stars = N(r.stars), rated = W.Plain(r.rated) == true, raw = r,
		position = N(W.RidePlace(r)), saved = N(r.saved),
		-- who to pay: the summoner who cast you; who casts, when not the driver
		-- (2.7.1 W.ShowName: a name drawn is shown by it; the payee, not the short word saved with it, so one player is one number)
		payto = (S(r.payto) or S(r.payee)) and (S(r.payee) and W.ShowName(S(r.payee), "driver") or W.ShowName(S(r.payto), "driver")) or nil,
		summoner = S(r.summoner),
	}
	v.short = S(r.driver) and W.ShowName(S(r.driver), "driver") or W.Short(v.driver)
	v.who = S(r.driver) and W.ShowName(S(r.driver), "driver", "as") or v.driver -- the driver's whole name as drawn
	if v.summoner and W.Key(v.summoner) == (v.driverKey or W.Key(v.driver)) then v.summoner = nil end
	if v.summoner then v.summoner = W.ShowName(v.summoner, "driver") end
	v.rank = RIDE_RANK[v.state] or 0
	-- the summon is up and waiting to be accepted
	v.portalUp = v.state == "portal" or (v.state == "summoning" and v.summonUp)
	return v
end
UI.Ride = rideView

local function rideActive(rv)
	rv = rv or rideView()
	return rv ~= nil and not ENDED[rv.state]
end

-- What flying costs, against the summon (the author, 18 Nov: "money saved vs flight paths"):
-- "Flying here costs 23s · this summon really costs 27s" (really = fare + tip - cost).
-- A's W.FlightCost(from, to) -> copper, exact (1 = what a flight master showed on this account;
-- anything else is never shown; from nil = where the player stands); the ride carries
-- flightCost / flightExact from request time; W.Stats().flightSaved is the lifetime. No number
-- we can't back: no cost, no line. (W.db.uiFlight* only stand in while the engine has none.)
do
	local function isExact(e) return e == true or e == 1 end
	local function costTo(dest)
		if type(W.FlightCost) ~= "function" or not S(dest) then return nil end
		local c, exact, _, via = call(W.FlightCost, nil, dest)
		c = N(c)
		if not c or c <= 0 or not isExact(exact) then return nil end
		-- (round 13, I14) by zeppelin or boat the trip is free: no flight price unless the priced
		-- route has the crossing on it (Confirm compares the same way)
		if via ~= "boat" and type(W.TravelSaved) == "function" then
			local _, how = call(W.TravelSaved, dest)
			if how == "by zeppelin" or how == "by boat" then return nil end
		end
		return math.floor(c + 0.5), true
	end
	UI.FlightCostTo = costTo

	local function qdb()
		if type(W.db) ~= "table" then return nil end
		return W.db
	end

	-- The cost from where the rider stood when booking: the ride's own (the engine's, at
	-- request time), else quoted here once before the summon and kept.
	function UI.FlightQuote(rv)
		rv = rv or rideView()
		if not rv then return nil end
		local r = rv.raw or {}
		local own = N(r.flightCost)
		if own and own > 0 then
			if not isExact(W.Plain(r.flightExact)) then return nil end
			return math.floor(own + 0.5), true
		end
		local db = qdb()
		if not db then return nil end
		local q = db.uiFlightQuote
		if type(q) == "table" and q.id == rv.id then
			if N(q.cost) and q.cost > 0 and q.exact == true then return q.cost, true end
			return nil
		end
		if (RIDE_RANK[rv.state] or 0) > RIDE_RANK.ingroup then return nil end
		local cost, exact = costTo(rv.dest)
		db.uiFlightQuote = { id = rv.id, cost = cost, exact = exact or nil }
		return cost, exact
	end

	-- The line. rvOrDest: a ride view (its quote; pays fare + tip) or a place name (Confirm:
	-- a fresh quote) with price = what the rider would pay. done: past tense.
	-- coins (round 9, S18): kept as a flag for the callers that sit next to times (the pay card, Done's pills);
	-- design 1 H: the amounts are letters like everywhere ("23s", W.Money), not coin icons
	-- brief (with done): Done's pill, "Flying: 23s · this summon really cost 37s" (each form is its own whole key)
	function UI.FlightLine(rvOrDest, done, price, coins, brief)
		local cost, exact
		if type(rvOrDest) == "table" then
			cost, exact = UI.FlightQuote(rvOrDest)
			local paid = done and rvOrDest.raw and N(rvOrDest.raw.paid)
			price = price or (paid and paid > 0 and paid) or (UI.PayTotal and UI.PayTotal(rvOrDest)) or rvOrDest.price
			-- a part payment: PayTotal is only what is left, so add back the part already paid (the whole cost)
			local so = rvOrDest.raw and N(rvOrDest.raw.paidSoFar) or 0
			local fare = N(rvOrDest.price) or 0
			if not done and so > 0 and so < fare and price == (UI.PayTotal and UI.PayTotal(rvOrDest)) then price = price + so end
		else
			cost, exact = costTo(rvOrDest)
		end
		price = N(price)
		if not cost or not price or price <= 0 then return nil end
		-- (design 1 P) beside a time the amount is gold letters, so "23s" is never read as seconds
		local function amt(c) return coins and (T.Code("gold") .. money(c) .. "|r") or money(c) end
		if price > cost then
			if done and brief then return W.Lf("Flying: %s · this summon really cost %s", amt(cost), amt(price - cost)), cost, exact end
			if done then return W.Lf("Flying here would cost %s · this summon really cost %s", amt(cost), amt(price - cost)), cost, exact end
			return W.Lf("Flying here costs %s · this summon really costs %s", amt(cost), amt(price - cost)), cost, exact
		end
		if price == cost then
			if done and brief then return W.Lf("Flying: %s · the summon cost the same", amt(cost)), cost, exact end
			if done then return W.Lf("Flying here would cost %s · the summon cost the same", amt(cost)), cost, exact end
			return W.Lf("Flying here costs %s · the summon costs the same", amt(cost)), cost, exact
		end
		-- never a negative: the summon is the cheaper way
		if done and brief then return W.Lf("Flying: %s · this summon saved you %s", amt(cost), amt(cost - price)), cost, exact end
		if done then return W.Lf("Flying here would cost %s · this summon saved you %s", amt(cost), amt(cost - price)), cost, exact end
		return W.Lf("Flying here costs %s · this summon saves you %s", amt(cost), amt(cost - price)), cost, exact
	end

	-- A paid ride adds what flying would have cost to the stand-in lifetime total, once (only
	-- used while W.Stats() has no flightSaved).
	function UI.CountFlightSaved(rv)
		local db = qdb()
		if not (rv and db and rv.state == "done") or (rv.raw and rv.raw.unpaid) then return false end
		local cost, exact = UI.FlightQuote(rv)
		local t = type(db.uiFlightSaved) == "table" and db.uiFlightSaved or { copper = 0, ids = {} }
		t.ids = type(t.ids) == "table" and t.ids or {}
		if not cost or t.ids[rv.id] then return false end
		t.ids[rv.id] = true
		t.copper = (N(t.copper) or 0) + cost
		db.uiFlightSaved = t
		return true
	end

	-- Lifetime: "Saved 4g 12s of flight costs" (exact costs only), else nil.
	function UI.FlightSavedLine(stats)
		stats = stats or (type(W.Stats) == "function" and call(W.Stats)) or {}
		local copper = N(stats.flightSaved)
		if not copper then
			local db = qdb()
			local t = db and db.uiFlightSaved
			if type(t) == "table" then copper = N(t.copper) end
		end
		if not copper or copper <= 0 then return nil end
		return W.Lf("Saved %s of flight costs", money(copper)), copper
	end
end

-- The rider's habits in one line (review #19, Done and Trips): "4-day ride streak · 5 rides
-- with Anita · 3g 20s in all". driverKey: only name the favourite when it is this ride's driver
-- (nil: always). noSum (3.0.0): without what was spent. nil when there is nothing worth saying yet.
function UI.HabitLine(driverKey, stats, noSum)
	stats = stats or (type(W.Stats) == "function" and call(W.Stats)) or nil
	if type(stats) ~= "table" then return nil end
	local parts = {}
	local streak = N(stats.streakDays) or 0
	if streak >= 2 then parts[#parts + 1] = W.Lf("%s-day ride streak", streak) end
	local favN = N(stats.favouriteCount) or 0
	local fav = S(stats.favouriteDriver)
	if fav and favN >= 2 and (not driverKey or W.Key(fav) == driverKey or S(stats.favouriteKey) == driverKey) then
		parts[#parts + 1] = W.Lf("%s rides with %s", favN, W.ShowName(fav, "driver"))
	end
	local spent = N(stats.spent) or 0
	if not noSum and spent > 0 and (N(stats.rides) or 0) >= 2 then parts[#parts + 1] = W.Lf("%s in all", money(spent)) end
	if #parts == 0 then return nil end
	return table.concat(parts, " · ")
end

local function myKey() return W.myKey or (W.Key and W.Key(call(W.UnitName, "player"))) end

local function inGroup() return call(W.InGroup) == true end
local function inGroupWith(key)
	if type(W.InGroupWith) ~= "function" then return false end
	return call(W.InGroupWith, key) == true
end

-- On the network (2.6.5) = this client can whisper: in the channel, or logged in with the whisper path open (the whisper
-- rounds' own test, Net.Discovery W.WhisperRound: saved data loaded and the account not "can't send"). Not the channel
-- state: a channel being joined, refused and repaired, given up, or tried again after a wait (Net.Base) is still the
-- network, because whispers carry it. Offline only before login or when no addon message can be sent.
-- (W.OnNetwork keeps its exact meaning, in the channel, for the Net code and the diagnostics.)
local function onNetwork()
	if type(W.OnNetwork) ~= "function" then return true end
	if call(W.OnNetwork) ~= false then return true end
	return W.loggedIn == true and W.db ~= nil and not (type(W.net) == "table" and W.net.cantSend)
end

-- (3.0.0) What the Ride page says to a player whose Wuber only hears the others (W.ListenOnly), quietly and once a session: while the
-- window is open on it for the first time. nil for everybody else, and from the next opening on.
local listenOpen
function UI.ListenWords()
	if not W.ListenOnly() then return nil end
	if listenOpen == nil and ui.screen == "home" and ui.win and ui.win:IsShown() then listenOpen = ui.opens or 0 end
	if listenOpen ~= nil and listenOpen ~= (ui.opens or 0) then return nil end
	return W.L["You may not see every driver here. Try asking a driver by whisper."]
end

local function cancellable(rv)
	return rv and not ENDED[rv.state] and rv.rank < RIDE_RANK.arrived
end

local function inRaid()
	return type(IsInRaid) == "function" and W.Plain(call(IsInRaid)) == true
end

---------------------------------------------------------------------------
-- UI.Act: a click on a screen becomes a named action (Mod.Acts) of the file that owns the screen
---------------------------------------------------------------------------

local function actAnswer(ran, ...)
	if ran then return ... end
	return false, "error"
end

-- (for the log) the player's own click, and why it did nothing (an act's reason word)
local function clicked(name, ok, why, ...)
	local no = ok == false and (type(why) == "string" and why:match("^%l[%l%-]*$") or "no") or nil
	W.Log("click", tostring(name), nil, no and "refused-" .. no)
	return ok, why, ...
end

-- UI.Act(mod, name, arg) -> ok, why: runs mod.Acts[name](arg) and hands its answer on: true, or false and a reason word.
-- An act that breaks is reported and answers false, "error"; a name nobody made is reported and answers false, "unknown".
-- Both reach the player (W.Error) and fail a test, but never break the click that asked.
function UI.Act(mod, name, arg)
	local acts = type(mod) == "table" and mod.Acts
	local fn = type(acts) == "table" and acts[name]
	if type(fn) ~= "function" then
		W.Error("UI.Act", "there is no act called " .. tostring(name))
		return false, "unknown"
	end
	return clicked(name, actAnswer(W.Safe("UI.Act " .. tostring(name), fn, arg)))
end

---------------------------------------------------------------------------
-- A list of data that is filled again at each redraw: UI.ItemAt, UI.CutAfter
---------------------------------------------------------------------------
-- UI.ItemAt(list, i, id) -> the table of the thing called id, now at place i: the one it had last time, wherever it stood in the list,
-- else a new { id = id }. So a row, a pin or a chip keeps its table (and what T.Changed knows of it) while the order changes, and a redraw
-- makes no new tables. Fill places 1, 2, 3 ... in turn, then UI.CutAfter(list, n) -> list: it ends after n.
-- What is in the table from last time stays in it: write every field, also with nil.
function UI.ItemAt(list, i, id)
	for j = i, #list do
		local it = list[j]
		if it.id == id then
			list[i], list[j] = it, list[i]
			return it
		end
	end
	local it = { id = id }
	table.insert(list, i, it)
	return it
end
function UI.CutAfter(list, n)
	for i = #list, n + 1, -1 do list[i] = nil end
	return list
end

-- UI.Still(mod) -> still: for a list whose rows go or move while the mouse stays where it is. After that no row of it takes a click for
-- half a second, so the second half of a double click never does the same to the next player. (The slots and the toasts have their own.)
--   still                      stands in for mod: T.ItemRow(host, { mod = still }), b:Offer(offer, still), UI.Act(still, name, arg).
--                              An act that comes too soon does nothing and answers false, "soon"
--   still:Drawn(list, ...)     at each redraw, the lists of items ({ id =, offer = }) the page shows, from the top down: a row that went,
--                              moved, came in between, or whose button says something else is one nobody can have read yet
--   still:Moved()              anything else that puts other buttons under the mouse: the page opened
--   UI.Still(mod2, still)      another file's acts on the same page: the two wait together
do
	local UNREAD = 0.45 -- (the rows are drawn a frame after the click: who clicks again half a second later always means it)
	local Still = {}
	local function note(s, v)
		s.n = s.n + 1
		if s.seen[s.n] == v then return end
		s.seen[s.n], s.at = v, GetTime()
	end
	function Still.Moved(self) self.state.at = GetTime() end
	function Still.Drawn(self, ...)
		local s = self.state
		local before = s.n
		s.n = 0
		for i = 1, select("#", ...) do
			for _, it in ipairs((select(i, ...)) or {}) do
				note(s, it.id)
				note(s, it.offer and it.offer.label or false)
			end
			note(s, "") -- (where a list ends)
		end
		for i = s.n + 1, before do s.seen[i], s.at = nil, GetTime() end
	end
	function UI.Still(mod, other)
		local state = other and other.state or { seen = {}, n = 0 }
		local still = { state = state, Drawn = Still.Drawn, Moved = Still.Moved }
		still.Acts = setmetatable({}, { __index = function(_, name)
			local act = mod.Acts[name]
			return act and function(arg)
				if state.at and GetTime() - state.at < UNREAD then return false, "soon" end
				return act(arg)
			end
		end })
		return still
	end
end

---------------------------------------------------------------------------
-- UI.Block: one file puts a block on another file's page without touching it
---------------------------------------------------------------------------
-- The file that draws it:   UI.Block("home", "eats", { Data = fn(arg, out) -> out or nil, Build = fn(parent) -> part,
--                               Paint = fn(part, data, foot), Foot = fn(parent) -> part })
-- The page, at each redraw: UI.BlockArg("home", { place =, text = })   what the page shows now, handed to every Data
--                           column:Blocks("home", { "search", "eats", ... })   (T.Column asks UI.BlockParts), or
--                           UI.BlockPart("home", "chip", parent)   for a block that stands beside something.
-- Data gives nil: the block is hidden and takes no room. Foot (optional) is a part for the page's own pinned foot; only the
-- first block in the page's order that shows and has one gets it, and only then does Paint get it as foot.
-- Part and foot are on screen before Paint gets them, so it can lay a slot on its button; what Paint hides stays hidden till
-- the next redraw, and a foot it hid (a button without an offer) leaves the page's foot to the next block.
-- A block is built when it is first shown. An error in one hides that block alone, and is reported.
do
	-- blocks[page][id] = { def =, on = { [parent] = { part =, foot =, out =, bad =, listed = } } }; listed: shown by a list of ids
	local blocks, args = {}, {}

	local function name(page, id) return "UI.Block " .. tostring(page) .. "/" .. tostring(id) end

	function UI.Block(page, id, block)
		local why
		if type(page) ~= "string" or type(id) ~= "string" then why = "a page and an id are needed"
		elseif type(block) ~= "table" or type(block.Data) ~= "function" or type(block.Build) ~= "function" or type(block.Paint) ~= "function" then
			why = "Data, Build and Paint are needed"
		elseif block.Foot ~= nil and type(block.Foot) ~= "function" then why = "Foot must be a function"
		elseif blocks[page] and blocks[page][id] then why = "it is there already" end
		if why then
			W.Error(name(page, id), why)
			return false
		end
		blocks[page] = blocks[page] or {}
		blocks[page][id] = { def = block, on = {} }
		return true
	end

	function UI.BlockArg(page, arg) args[page] = arg end

	local function off(b)
		if not b then return end
		if b.part then b.part:Hide() end
		if b.foot then b.foot:Hide() end
	end

	-- calls a block's function; ok is false after an error, which is reported
	local function run(page, id, fn, ...)
		local ok, got = pcall(fn, ...)
		if not ok then W.Error(name(page, id), got) end
		return ok, got
	end

	-- makes a part once. One that can't be made is not tried again: each try would leave another frame behind.
	local function make(page, id, b, field, fn, parent)
		if b[field] then return b[field] end
		local ok, part = run(page, id, fn, parent)
		if ok and not (type(part) == "table" and type(part.Hide) == "function") then
			ok = false
			W.Error(name(page, id), "it made no part that can be shown and hidden")
		end
		if not ok then
			b.bad = true
			return nil
		end
		part:Hide()
		b[field] = part
		return part
	end

	-- one block, brought up to date -> its part and (when footParent is given and the block has one) its foot, or nil: not shown
	local function bring(page, id, parent, footParent, listed)
		local e = blocks[page] and blocks[page][id]
		if not e then
			W.Error(name(page, id), "nobody made this block")
			return nil
		end
		local b, def = e.on[parent], e.def
		if not b then
			b = {}
			e.on[parent] = b
		end
		b.listed = listed
		local ok, data, part, foot
		if not b.bad then ok, data = run(page, id, def.Data, args[page], b.out) end
		if ok and type(data) == "table" then
			b.out = data
			part = make(page, id, b, "part", def.Build, parent)
			if part and footParent and def.Foot then
				foot = make(page, id, b, "foot", def.Foot, footParent)
				if not foot then part = nil end
			end
			if part then
				part:Show()
				if b.foot then setShown(b.foot, foot ~= nil) end
				if not run(page, id, def.Paint, part, data, foot) then part = nil end
			end
		end
		if not part then
			off(b)
			return nil
		end
		return part, foot and foot:IsShown() and foot or nil
	end

	-- UI.BlockPart(page, id, parent) -> part or nil. The page gives it its place, and hides it when it stops asking for it: a list
	-- of blocks in the same parent leaves it alone.
	function UI.BlockPart(page, id, parent) return (bring(page, id, parent)) end

	-- UI.BlockParts(page, ids, parent, footParent) -> parts, foot: what T.Column's Blocks asks at each redraw: the parts to show
	-- now, in this order (one list for each parent, filled again by the next call), and the one foot to pin lowest (nil: none).
	-- What was in the page's list for this parent and is no longer named is hidden. One list of ids for each parent.
	local lists = {}
	function UI.BlockParts(page, ids, parent, footParent)
		local l = lists[parent]
		if not l then
			l = { parts = {}, named = {} }
			lists[parent] = l
		end
		local parts, named = l.parts, l.named
		for i = #parts, 1, -1 do parts[i] = nil end
		for id in pairs(named) do named[id] = nil end
		local foot
		for _, id in ipairs(ids) do
			if not named[id] then
				named[id] = true
				local part, own = bring(page, id, parent, not foot and footParent or nil, true)
				parts[#parts + 1] = part
				foot = foot or own
			end
		end
		for id, e in pairs(blocks[page] or {}) do
			local b = e.on[parent]
			if b and b.listed and not named[id] then
				b.listed = nil
				off(b)
			end
		end
		return parts, foot
	end
end

---------------------------------------------------------------------------
-- UI.HomeView: which half of Ride home shows
---------------------------------------------------------------------------

-- UI.HomeView() -> "where" ("Where to?") or "list" (the driver list). The list also shows by itself: in Advanced, during a
-- search, with booking off, and in a raid whose summoner takes riders.
-- UI.HomeView("list") opens the list; UI.HomeView("where") goes back to "Where to?" as a click on Back does: the search and its
-- cursor go, the empty list's menu shuts, the scroll starts at the top. Both ask for a redraw and answer what shows now, which
-- is still "list" where the list shows by itself.
-- ui.homeList is the player's choice; other files read it, but only this writes it once every screen has moved.
function UI.HomeView(view)
	if view == "list" or view == "where" then
		local list = view == "list"
		local was = ui.homeList and true or false
		ui.homeList = list
		if not list and UI.SetSearch then UI.SetSearch("") end
		if was ~= list and UI.Refresh then UI.Refresh(true) end
	elseif view ~= nil then
		W.Error("UI.HomeView", "there is no view called " .. tostring(view))
	end
	if ui.homeList or ui.filter or W.Advanced() then return "list" end
	if not (type(W.Booking) == "table" and W.Booking.ON == true) then return "list" end
	if UI.RaidHere and UI.RaidHere() then return "list" end
	return "where"
end

---------------------------------------------------------------------------
-- What the rider is looking at (for ring discovery): one answer, so the engine never reads a screen
---------------------------------------------------------------------------

local places = {}

-- The "Where to?" view as it stands on the page (nil when it is not up). A page that drew its places but whose view or
-- places can't be found any more (it was rebuilt or renamed) is said out loud: riders would otherwise just find fewer drivers.
local function whereUp()
	if ui.filter or ui.homeList or W.Advanced() then return false end
	local home = type(ui.screens) == "table" and rawget(ui.screens, "home") or nil -- (rawget: asking never builds the page)
	local view = type(home) == "table" and home.where or nil
	local drawn = type(ui.whereTiles) == "table"
	if type(view) ~= "table" or type(view.IsVisible) ~= "function" then
		if drawn then W.Error("UI.RiderPlaces", "\"Where to?\" showed its places, but its view is not where this looks for it") end
		return false
	end
	if W.Plain(view:IsVisible()) ~= true then return false end
	if W.RINGS_ON and not drawn then W.Error("UI.RiderPlaces", "\"Where to?\" is up, but it never said which places it shows") end -- rings
	return drawn
end

-- UI.RiderPlaces() -> { picked =, tiles = { { place =, served = } }, open = }: the places the rider is looking at now.
-- picked: the place her driver list is narrowed to; nil when she looks at every place. A tile chosen on "Where to?" is NOT
-- picked (all its tiles are looked at together) but chosen, as is a place that was typed (3.0.0). tiles: up to three places of "Where to?" (served: an open driver she heard
-- herself goes there within her limit), open: how many such drivers it counted; both nil when "Where to?" is not up.
-- Never nil and never an error; what is wrong is reported through W.Error. Read only: it is one table, filled again by the
-- next call, and tiles is the page's own list.
function UI.RiderPlaces()
	local f = ui.filter
	places.picked = type(f) == "table" and S(f.place) or nil
	places.chosen = S(ui.wherePlace)
	local up = whereUp()
	places.tiles = up and ui.whereTiles or nil
	places.open = up and (N(ui.whereOpen) or 0) or nil
	return places
end

---------------------------------------------------------------------------
-- The Fold: unfolded, the window is two panes of WIN_W side by side (the primary pane
-- on the left keeps every folded page and every secure pill; the side pane opens to its right)
---------------------------------------------------------------------------

local WIDE_W = WIN_W * 2
local SLICE_CAP = 126 -- the rounded horizontal ends of a sliced background (window units)
local SLICE_VCAP = 126 -- the rounded vertical ends of a sliced background (window units)

-- A background cut into 3x3 pieces (top/middle/bottom bands x left/mid/right caps) from one
-- stretched texture, so the window can widen (Fold) or grow taller (Tall) without stretching
-- the art's rounded corners. tex: the texture that covered the whole area (it becomes top-left);
-- path: its art; u1, v0, v1: its texcoords over WIN_W x baseH (default WIN_H + top - bottom);
-- top, bottom: its y offsets from the frame's top and bottom. At WIN_W x baseH it draws
-- pixel-for-pixel as before. Returns { left, mid, right, top, middle, bottom }.
local function threeSlice(tex, frame, path, layer, sub, u1, v0, v1, top, bottom, baseH)
	top, bottom = top or 0, bottom or 0
	baseH = baseH or (WIN_H + top - bottom)
	local ku = u1 / WIN_W -- horizontal texcoord per window unit
	local ua, ub = SLICE_CAP * ku, (WIN_W - SLICE_CAP) * ku
	local kv = (v1 - v0) / baseH -- vertical texcoord per window unit
	local va, vb = v0 + SLICE_VCAP * kv, v1 - SLICE_VCAP * kv
	local function piece(existing)
		local t = existing or frame:CreateTexture(nil, layer, nil, sub)
		t:SetTexture(path)
		t:ClearAllPoints()
		return t
	end
	local tl, tm, tr = piece(tex), piece(), piece()
	local ml, mm, mr = piece(), piece(), piece()
	local bl, bm, br = piece(), piece(), piece()
	-- top band (fixed SLICE_VCAP height)
	tl:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, top)
	tl:SetSize(SLICE_CAP, SLICE_VCAP)
	tl:SetTexCoord(0, ua, v0, va)
	tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, top)
	tr:SetSize(SLICE_CAP, SLICE_VCAP)
	tr:SetTexCoord(ub, u1, v0, va)
	tm:SetPoint("TOPLEFT", tl, "TOPRIGHT", 0, 0)
	tm:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT", 0, 0)
	tm:SetTexCoord(ua, ub, v0, va)
	-- bottom band (fixed SLICE_VCAP height)
	bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, bottom)
	bl:SetSize(SLICE_CAP, SLICE_VCAP)
	bl:SetTexCoord(0, ua, vb, v1)
	br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, bottom)
	br:SetSize(SLICE_CAP, SLICE_VCAP)
	br:SetTexCoord(ub, u1, vb, v1)
	bm:SetPoint("TOPLEFT", bl, "TOPRIGHT", 0, 0)
	bm:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT", 0, 0)
	bm:SetTexCoord(ua, ub, vb, v1)
	-- middle band (stretches vertically between top and bottom bands)
	ml:SetPoint("TOPLEFT", tl, "BOTTOMLEFT", 0, 0)
	ml:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT", 0, 0)
	ml:SetTexCoord(0, ua, va, vb)
	mr:SetPoint("TOPLEFT", tr, "BOTTOMLEFT", 0, 0)
	mr:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT", 0, 0)
	mr:SetTexCoord(ub, u1, va, vb)
	mm:SetPoint("TOPLEFT", tm, "BOTTOMLEFT", 0, 0)
	mm:SetPoint("BOTTOMRIGHT", bm, "TOPRIGHT", 0, 0)
	mm:SetTexCoord(ua, ub, va, vb)
	if type(T.RegisterBackdrop) == "function" then
		-- (2.9.0) round = the handset's inner corners (as the home sheet's end in UI.Phone): a theme's own screen
		-- colour keeps the phone's rounded corners
		T.RegisterBackdrop(frame, { art = { tl, tm, tr, ml, mm, mr, bl, bm, br }, top = top, bottom = bottom, layer = layer, sub = sub, round = { 43, 0.25 } })
	end
	return { left = tl, mid = tm, right = tr, top = { tl, tm, tr }, middle = { ml, mm, mr }, bottom = { bl, bm, br } }
end

-- internals other modules use (bound at load by later modules, or called late)
Mod.BEZEL = BEZEL
Mod.BODY_H = BODY_H
Mod.CARD_GAP = CARD_GAP
Mod.CARD_H = CARD_H
Mod.ENDED = ENDED
Mod.HOME_H = HOME_H
Mod.INNER = INNER
Mod.ISLAND_H = ISLAND_H
Mod.ISLAND_W = ISLAND_W
Mod.LIST_TOP = LIST_TOP
Mod.MAP_H = MAP_H
Mod.N = N

-- (the map in front) A frame that has to be drawn over the game's open world map: given the strata and level it wants, the
-- strata and level that also beat the map where the map is shown (a map raised to the top of FULLSCREEN_DIALOG, say, by the
-- game opening it after the frame was placed), plus a key for the layout signature so a place is redone when the map's layer
-- changes. Levels stop at 10000. Layer changes of a secure frame are the caller's, out of combat only.
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local STRATA_BY_RANK = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
function Mod.StrataRank(strata)
	return STRATA_RANK[strata] or 0
end
function Mod.OverMap(strata, level, needKey)
	local map = type(WorldMapFrame) == "table" and WorldMapFrame or nil
	if not (map and type(map.IsShown) == "function" and type(map.GetFrameStrata) == "function" and type(map.GetFrameLevel) == "function") then
		if needKey == false then return strata, level end
		return strata, level, ""
	end
	local okS, shown = pcall(map.IsShown, map)
	if not okS or W.Plain(shown) ~= true then
		if needKey == false then return strata, level end
		return strata, level, ""
	end
	local okA, ms = pcall(map.GetFrameStrata, map)
	local okL, ml = pcall(map.GetFrameLevel, map)
	ms, ml = okA and W.Plain(ms) or nil, okL and N(ml) or nil
	local mr, sr = STRATA_RANK[ms or ""], STRATA_RANK[strata] or 0
	if not (mr and ml) then
		if needKey == false then return strata, level end
		return strata, level, ""
	end
	if mr > sr then strata, sr = ms, mr end
	if mr == sr and level <= ml then
		level = math.min(10000, ml + 100)
		if level <= ml and sr < #STRATA_BY_RANK then
			sr = sr + 1
			strata = STRATA_BY_RANK[sr]
		end
	end
	if needKey == false then return strata, level end
	return strata, level, ("M%s:%d"):format(tostring(ms), ml)
end
-- (2.9.1) Where UIParent's bottom-left corner is on the screen, in screen units (its GetLeft/GetBottom times its effective
-- scale). The game puts it at 0,0, but a UI addon may move or shrink UIParent (the middle screen of three, a 16:9 frame on an
-- ultrawide screen): a frame laid over another by that one's GetLeft/GetBottom from UIParent's BOTTOMLEFT then lands that far to
-- the side. Callers take it off their offsets (UI.Secure's overlays, the Drive button's dock).
function Mod.ScreenOrigin()
	local up = UIParent
	if not up then return 0, 0 end
	local ue = N(up:GetEffectiveScale())
	if not (ue and ue > 0) then return 0, 0 end
	local l, bt
	if type(up.GetRect) == "function" then
		l, bt = up:GetRect()
	else
		l, bt = up:GetLeft(), up:GetBottom()
	end
	return (N(l) or 0) * ue, (N(bt) or 0) * ue
end
Mod.PAD = PAD
Mod.PHONE_H = PHONE_H
Mod.PHONE_W = PHONE_W
Mod.REFRESH_GAP = REFRESH_GAP
Mod.REQUEST_TIMEOUT = REQUEST_TIMEOUT
---------------------------------------------------------------------------
-- UI.MayOpen: one rule for everything that opens by itself (what is left of it in 3.0: Skip the bird beside the open flight map, a crew
-- invitation, the pay window, toasts), and for the tip and the guide the player asks for. The common rules are answered
-- here once; each thing adds its own (a ride, a flight, room).
---------------------------------------------------------------------------

-- the order they give way in: a thing waits for anything already up that stands before it (or beside it: the tip
-- and the guide wait for each other). Skip the bird comes first (the player's own journey).
-- A name not listed waits for all of them.
local GATE = {
	LOGIN = 2, -- seconds after login before anything opens by itself (a thing with a longer delay keeps its own)
	order = { "bird", "splash", "bug", "wrapped", "tip", "coach", "crew", "rank", "toast" },
	-- (bug and wrapped never open by themselves; they only must not be covered, so every self-opening thing but the journey waits for them.
	-- milestone: nobody waits for it; GLOW UP asks by that name whether it may play)
	rank = { bird = 1, splash = 3, bug = 3, wrapped = 3, pay = 3, tip = 4, coach = 4, rank = 4, crew = 5, milestone = 6, toast = 8 },
	-- the rules a thing does not ask: Skip the bird lives on the flight map; the
	-- pay window asks only for combat, a cinematic and the map (money is owed); a toast has no login wait; a ride toast ("toastnow", the
	-- player must act at once) waits for a cinematic only
	skip = {
		bird = { map = true },
		alertAsk = { map = true, other = true }, -- (2.9.9) the alert character's question (Drive.Bell), a popup of the game's own: that window is often left alone with a card or the map open
		mini = { login = true, map = true, other = true, npc = true }, -- the console's Main window pill (a real click): refused in a fight or a cinematic only
		pay = { login = true, other = true, npc = true }, toast = { login = true }, toastnow = { combat = true, login = true, map = true, other = true, npc = true },
	},
	loginAt = nil,
	-- what asks the quiet rules too (W.QuietWhy: a loading screen, a dungeon, away): news and celebrations
	calm = { toast = true, milestone = true },
	-- what the player's switch "No pop-ups" keeps away (UI.OnlyWhenOpened). Never a ride, a payment, the crew, a warning, or a card inside
	-- the window the player opened
	offers = { bird = true },
	-- lets[name][what] = true: what does not wait for name although name stands before it (it never covers what). A crew offer waits for no
	-- card that stands there until the player closes it: their captain is waiting
	lets = { tip = { crew = true }, coach = { crew = true } },
	cinematicAt = nil, -- set by CINEMATIC_START, cleared by CINEMATIC_STOP (a stop that never came ends by itself; a movie is read from MovieFrame)
	CINEMATIC_MAX = 600,
}

local function frameUp(f)
	return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true
end
local function namedUp(name) return frameUp(rawget(_G, name)) end
local function visibleUp(f)
	if type(f) ~= "table" then return false end
	if type(f.IsVisible) == "function" then return W.Plain(call(f.IsVisible, f)) == true end
	return frameUp(f)
end

-- is that thing on screen now (the frames by their names: asking a module for its card could build it)
GATE.up = {
	bird = function()
		local m = W.Mod("UI.Bird")
		return type(m) == "table" and type(m.Card) == "function" and frameUp(call(m.Card)) or false
	end,
	splash = function() return ui.splashing and true or false end,
	tip = function() return namedUp("WuberTipCard") end,
	coach = function() return ui.coaching and true or false end,
	-- (frames asked by name or by what a module says it shows: asking a module for its card could build it; IsVisible, because the
	-- report sits inside the window)
	rank = function() return visibleUp(ui.rankCard) end,
	crew = function() return visibleUp(rawget(_G, "WuberCrewOffer")) end,
	bug = function() return visibleUp(rawget(_G, "WuberBug")) or visibleUp(rawget(_G, "WuberFeedback")) or visibleUp(rawget(_G, "WuberClaim")) end,
	wrapped = function()
		local m = W.Mod("UI.Rider.Wrapped")
		return type(m) == "table" and type(m.Shown) == "function" and call(m.Shown) == true or false
	end,
}

-- a cinematic or a movie plays (the game hides the whole interface for it)
local function inCinematic()
	local at = GATE.cinematicAt
	if at and now() - at < GATE.CINEMATIC_MAX then return true end
	if namedUp("CinematicFrame") or namedUp("MovieFrame") then return true end
	for _, name in ipairs({ "InCinematic", "IsInCinematicScene" }) do
		local fn = rawget(_G, name)
		if type(fn) == "function" and W.Plain(call(fn)) == true then return true end
	end
	return false
end

-- the player has the world map open (read only: never shown, hidden, moved or given another map from here)
local function mapUp()
	local m = rawget(_G, "WorldMapFrame")
	return frameUp(m)
end

function UI.InCinematic() return inCinematic() end

-- (2.9.5) the Dialogue UI addon's window for talking to an NPC is open: it hides the game's interface, and with it every card of
-- ours. UI.MayOpen holds what opens by itself until it closes ("other", "npc"). Never held: ride and driver notes the player must
-- act on ("toastnow": a paying rider, a summon), the pay window and the player's own click. False without that addon.
function UI.NpcWindowUp()
	local f = rawget(_G, "DUIQuestFrame")
	if type(f) ~= "table" or type(f.IsShown) ~= "function" then return false end
	local fine, shown = pcall(f.IsShown, f) -- (plain pcall: another addon's error is not written down as ours)
	return fine and W.Plain(shown) == true
end

-- (2.9.5) UI.OnlyWhenOpened() -> true while the player's switch "No pop-ups" is on ("Only when I open it" until 3.0)
function UI.OnlyWhenOpened() return type(W.db) == "table" and W.db.onlyWhenOpened == true end

-- UI.MayOpen(what) -> true | false, reason, who. reason: "quiet" (No pop-ups) | "combat" | "cinematic" | "loading" | "instance" | "away" | "login" | "map" | "restart" (UI.NeedsRestart) | "other" (who: the thing it waits for).
-- Read only: it asks, it never shows or hides anything, so it is safe in a fight and around secure frames.
function UI.MayOpen(what)
	if not whole and what ~= "toast" and what ~= "toastnow" and what ~= "mini" then return false, "restart" end -- (mini: a click, and UI.Show answers it)
	local skip = GATE.skip[what] or {}
	if GATE.offers[what] and UI.OnlyWhenOpened() then return false, "quiet" end
	-- (2.8.2) the guide lies over the window's lower half: it waits while a Wuber Eats offer or order is live (its Order, Accept and
	-- status are there; 45 s to answer)
	if what == "coach" and UI.EatsLive() then return false, "other", "eats" end
	if not skip.combat and inCombat() then return false, "combat" end
	if inCinematic() then return false, "cinematic" end
	if not skip.npc and UI.NpcWindowUp() then return false, "other", "npc" end
	local quiet = GATE.calm[what] and W.QuietWhy()
	if quiet then return false, quiet end
	if not skip.login and (not GATE.loginAt or now() - GATE.loginAt < GATE.LOGIN) then return false, "login" end
	if not skip.map and mapUp() then return false, "map" end
	if skip.other then return true end
	-- news never pushes a toast that is not news off the screen ("Accept the summon"): it waits until that one has gone
	if what == "toast" and UI.ToastMatters and UI.ToastMatters() then return false, "other", "toast" end
	local mine = GATE.rank[what] or (#GATE.order + 1)
	for _, name in ipairs(GATE.order) do
		local up = GATE.up[name] -- (2.6.0) a name with no "is it up" answer (the toast) is skipped
		local lets = GATE.lets[name]
		if name ~= what and GATE.rank[name] <= mine and not (lets and lets[what]) and up and up() then return false, "other", name end
	end
	return true
end
W.OnLogin(function() GATE.loginAt = now() end)

-- (2.8.2) UI.EatsLive() -> true while this client has a Wuber Eats order waiting or accepted: the Mage's offers
-- (Eats.Offers lists only live ones) or the buyer's own order. Read only; false when Eats is not built.
function UI.EatsLive()
	local E = W.Eats
	if type(E) ~= "table" then return false end
	if type(E.Offers) == "function" then
		local okO, list = pcall(E.Offers)
		if okO and type(list) == "table" and #list > 0 then return true end
	end
	if type(E.MyOrder) == "function" then
		local okM, o = pcall(E.MyOrder)
		if okM and type(o) == "table" and (o.state == "waiting" or o.state == "accepted") then return true end
	end
	return false
end

-- UI.Gate(what, { rank =, up = fn, skip =, calm =, offer = }) -> true | false: a new name for UI.MayOpen, told by the file that
-- draws the thing. rank: it waits for every name of its own or a smaller rank that is up (none given: last in line). up() -> is
-- it on screen now; an error in it is reported and counts as no. skip: { combat =, login =, map =, npc =, other = }, the rules it
-- does not ask. calm: it asks the quiet rules too. offer: "No pop-ups" keeps it away.
-- A name that is already there keeps its place and its rules for good: only how to ask for it (up) can be told anew.
do
	local SKIPS = { combat = true, login = true, map = true, npc = true, other = true }
	local function wrong(what, why)
		W.Error("UI.Gate", ("%s: %s"):format(tostring(what), why))
		return false
	end
	function UI.Gate(what, opts)
		opts = type(opts) == "table" and opts or {}
		local up, skip = opts.up, opts.skip
		if type(what) ~= "string" or what == "" then return wrong(what, "a name is needed") end
		if type(up) ~= "function" then return wrong(what, "up must be a function that says whether it is on screen") end
		if skip ~= nil and type(skip) ~= "table" then return wrong(what, "skip must be a list of rules") end
		for rule in pairs(skip or {}) do
			if not SKIPS[rule] then return wrong(what, "no rule called " .. tostring(rule)) end
		end
		local function ask() return call(up) and true or false end
		if GATE.rank[what] or GATE.skip[what] then
			if not GATE.up[what] then return wrong(what, "it is there already, and nothing waits for it") end
			if opts.rank ~= nil or skip ~= nil or opts.calm ~= nil or opts.offer ~= nil then
				return wrong(what, "it is there already: its rank and rules stay as they are")
			end
			GATE.up[what] = ask
			return true
		end
		local rank = opts.rank
		if rank == nil then
			rank = 0
			for _, r in pairs(GATE.rank) do rank = math.max(rank, r) end
			rank = rank + 1
		elseif not N(rank) then
			return wrong(what, "rank must be a number")
		end
		GATE.order[#GATE.order + 1] = what
		GATE.rank[what], GATE.up[what], GATE.skip[what] = rank, ask, skip
		GATE.calm[what], GATE.offers[what] = opts.calm == true or nil, opts.offer == true or nil
		return true
	end
end

-- (2.7.7) the one list of Wuber's cards that stand outside its window, by their frame names (asking a module for its card could
-- build it): a toast and another card keep clear of them. UI.OtherCardUp(except) -> the name of one that is on screen (never the except
-- one), or nil. (3.0.0) One of them comes by itself, from another person: the crew invitation.
UI.SELF_CARDS = { "WuberHelperCopyBox", "WuberTitleCard", "WuberWeeklyCard", "WuberCrewOffer", "WuberTipCard" }
function UI.OtherCardUp(except)
	for _, name in ipairs(UI.SELF_CARDS) do
		if name ~= except and namedUp(name) then return name end
	end
	if except ~= "bird" and GATE.up.bird() then return "bird" end -- the flight map card
	return nil
end

-- UI.WhenMayOpen(what, fn, opts): calls fn() as soon as UI.MayOpen(what) says yes (at once when it already does), looking again every
-- opts.every seconds (1). opts.max: give up after that many seconds (nil: never). opts.key: a newer call with the same key (default: what)
-- replaces the older one, so two timers never race. opts.override(reason, waited): true to go ahead anyway (the pay window after 20 s
-- of an open map). Returns a token table; token.cancelled = true stops it.
local waits = {}
function UI.WhenMayOpen(what, fn, opts)
	opts = type(opts) == "table" and opts or {}
	local key = opts.key or what
	local w = { since = now(), what = what, held = waits[key] and waits[key].held } -- (a newer one in its place: that one has been held back so far)
	waits[key] = w
	local function step()
		if waits[key] ~= w then return end
		if w.cancelled then
			waits[key] = nil
			if w.held then W.Log("card.given-up", what, nil, math.floor(now() - w.since)) end
			return
		end
		local okNow, why, who = UI.MayOpen(what)
		if who == "npc" then w.since = w.since + (opts.every or 1) end -- (a long talk with an NPC does not use up the wait)
		local waited = now() - w.since
		local go = okNow
		if not go and type(opts.override) == "function" then go = call(opts.override, why, waited) == true end
		if go then
			waits[key] = nil
			if w.held then W.Log("card.opened", what, nil, math.floor(waited)) end
			fn()
			return
		end
		w.held = who or why or "?"
		W.LogState("card.waits", ("%s-because-%s"):format(what, who or why or "?"), nil, nil, w)
		if opts.max and waited >= opts.max then
			waits[key] = nil
			W.Log("card.given-up", what, nil, math.floor(waited))
			return
		end
		W.After(opts.every or 1, step)
	end
	step()
	return w
end

-- UI.WaitingCards() -> { { what, held, since } }: the cards held back now, and by what (for the bug report)
function UI.WaitingCards()
	local out = {}
	for _, w in pairs(waits) do if w.held and not w.cancelled then out[#out + 1] = w end end
	table.sort(out, function(a, b) return a.since < b.since end)
	return out
end

-- what the game does that puts a self-opening thing away without the player: a fight, a cinematic, a movie. Each thing that opens by
-- itself listens to W.Listen("MAYOPEN_CLOSED", fn(reason)) and puts itself away NOT SEEN, then asks again through UI.WhenMayOpen.
function UI.GameClosed(reason) W.Fire("MAYOPEN_CLOSED", reason) end
W.On("PLAYER_REGEN_DISABLED", function() UI.GameClosed("combat") end)
for _, ev in ipairs({ "CINEMATIC_START" }) do
	W.On(ev, function()
		GATE.cinematicAt = now()
		UI.GameClosed("cinematic")
	end)
end
for _, ev in ipairs({ "CINEMATIC_STOP" }) do
	W.On(ev, function() GATE.cinematicAt = nil end)
end

---------------------------------------------------------------------------
-- Cards outside the window: where they stand, and the four
-- questions they ask before they come (in a raid or instance, a summon waiting, a raid summon, driving)
---------------------------------------------------------------------------
do
	local DOCK_TOP_Y = -140 -- the top edge of a card at the top middle
	local SHIFT = 24 -- how far a card slides, step by step, to get clear of the big button
	local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
	local STRATA_UP = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
		FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP", TOOLTIP = "TOOLTIP" }
	local function aboveStrata(strata) return STRATA_UP[strata] or "TOOLTIP" end

	local function strataRank(strata)
		for i, s in ipairs(STRATA) do
			if s == strata then return i end
		end
		return 0
	end

	local function lowerStrata(strata)
		for i, s in ipairs(STRATA) do
			if s == strata then return STRATA[math.max(1, i - 1)] end
		end
		return "MEDIUM"
	end

	-- a frame's rectangle in UIParent units (l, r, t, b) or nil when it has none. out: a table of the caller's to write it in (one who
	-- asks several times a second)
	local function rectOf(f, out)
		if type(f) ~= "table" or type(f.GetLeft) ~= "function" then return nil end
		local l, r, t, b = N(call(f.GetLeft, f)), N(call(f.GetRight, f)), N(call(f.GetTop, f)), N(call(f.GetBottom, f))
		if not (l and r and t and b) then return nil end
		local fs, us = N(call(f.GetEffectiveScale, f)) or 1, N(call(UIParent.GetEffectiveScale, UIParent)) or 1
		local k = us > 0 and fs / us or 1
		out = out or {}
		out.l, out.r, out.t, out.b = l * k, r * k, t * k, b * k
		return out
	end

	local function hits(x, y)
		return x.l < y.r and y.l < x.r and x.b < y.t and y.b < x.t
	end

	-- the big round button (the driver's WuberDriveButton) and its console, while they show: { frame, rect } for each.
	-- Whatever the player dragged them onto, no part of the card may lie under them.
	local BIG_PIECES = { "WuberDriveButton", "WuberDriveMini" }
	local function bigPieces()
		local out = {}
		for _, name in ipairs(BIG_PIECES) do
			local f = rawget(_G, name)
			if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then
				local r = rectOf(f)
				if r then out[#out + 1] = { frame = f, rect = r } end
			end
		end
		return out
	end

	-- true when the big button or its console lies over any part of the card
	local function coveredByBig(c)
		local cr = rectOf(c)
		if not cr then return false end
		for _, o in ipairs(bigPieces()) do
			if hits(cr, o.rect) then return true end
		end
		return false
	end

	-- (cards clear) a Wuber toast (UI.Toast: FULLSCREEN_DIALOG, and it takes clicks) lying over the card, as one does just after
	-- the driver goes online: the card is drawn above it, so its x and its buttons still take the click. Called where the card is
	-- placed and from each card's once-a-second check (a toast that comes after the card). The card is not moved for a toast: a
	-- toast is gone in seconds, the card's place is not.
	local function liftOverToasts(c)
		local list = type(UI.ToastFrames) == "function" and UI.ToastFrames() or nil
		if type(list) ~= "table" then return end
		local cr -- (asked once a second for as long as a card is open: with no toast up nothing is measured)
		for _, t in ipairs(list) do
			local r = type(t) == "table" and type(t.IsShown) == "function" and W.Plain(call(t.IsShown, t)) == true and rectOf(t)
			if r then cr = cr or rectOf(c) end
			if r and cr and hits(cr, r) then
				local up = aboveStrata(S(call(t.GetFrameStrata, t)) or "FULLSCREEN_DIALOG")
				local level = (N(call(t.GetFrameLevel, t)) or 1) + 20
				local cs = S(call(c.GetFrameStrata, c)) or "HIGH"
				if strataRank(up) > strataRank(cs) then
					c:SetFrameStrata(up)
					c:SetFrameLevel(level)
				elseif up == cs and (N(call(c.GetFrameLevel, c)) or 0) < level then
					c:SetFrameLevel(level)
				end
			end
		end
	end

	-- where the dock card goes: top middle, else the nearest place on the screen clear of the big button and its console
	-- (offsets from UIParent's TOP; nil when nothing is under the button or the screen's size is not known)
	local function dockOffset(cw, ch)
		local bigs = bigPieces()
		local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
		if #bigs == 0 or sw <= 0 or sh <= 0 then return nil end
		local function free(x, y)
			local b = { l = sw / 2 + x - cw / 2, r = sw / 2 + x + cw / 2, t = sh + y, b = sh + y - ch }
			if b.l < 0 or b.r > sw or b.t > sh or b.b < 0 then return false end
			for _, o in ipairs(bigs) do if hits(b, o.rect) then return false end end
			return true
		end
		if free(0, DOCK_TOP_Y) then return nil end
		local best, bestD
		local maxX, minY = (sw - cw) / 2, ch - sh
		local x = -maxX
		while x <= maxX + 0.01 do
			local y = DOCK_TOP_Y
			while y >= minY - 0.01 do
				local d = x * x + (y - DOCK_TOP_Y) * (y - DOCK_TOP_Y)
				if (not bestD or d < bestD) and free(x, y) then best, bestD = { x, y }, d end
				y = y - SHIFT
			end
			y = DOCK_TOP_Y + SHIFT
			while y <= 0 do
				local d = x * x + (y - DOCK_TOP_Y) * (y - DOCK_TOP_Y)
				if (not bestD or d < bestD) and free(x, y) then best, bestD = { x, y }, d end
				y = y + SHIFT
			end
			x = x + SHIFT
		end
		return best
	end

	-- a card of cw x ch at the top middle (the dock card, the Next stop card): clear of the big button and its console (dockOffset), drawn
	-- above the window, the big pieces and a toast where it still lies under them
	local function placeTop(c, cw, ch)
		local off = dockOffset(cw, ch)
		c:ClearAllPoints()
		c:SetPoint("TOP", UIParent, "TOP", off and off[1] or 0, off and off[2] or DOCK_TOP_Y)
		c:SetFrameStrata("HIGH")
		local cr = rectOf(c)
		if not cr then return end
		local strata, level
		for _, fr in ipairs({ UI.state and UI.state.win or false, bigPieces()[1] and bigPieces()[1].frame or false, bigPieces()[2] and bigPieces()[2].frame or false }) do
			if type(fr) == "table" and type(fr.IsShown) == "function" and W.Plain(call(fr.IsShown, fr)) == true then
				local r = rectOf(fr)
				if r and hits(cr, r) then
					local s = S(call(fr.GetFrameStrata, fr)) or "FULLSCREEN_DIALOG"
					local up = aboveStrata(s)
					if not strata or strataRank(up) > strataRank(strata) then strata = up end
					level = math.max(level or 0, (N(call(fr.GetFrameLevel, fr)) or 1) + 20)
				end
			end
		end
		if strata then
			c:SetFrameStrata(strata)
			c:SetFrameLevel(level)
		end
		liftOverToasts(c)
	end

	-- (2.7.7) the same top-middle place for another module's card: clear of the big round button
	-- and its console, drawn above the window and a toast; and its once-a-second checks
	function UI.PlaceCardTop(c, cw, ch) placeTop(c, cw, ch) end
	function UI.LiftCardOverToasts(c) liftOverToasts(c) end
	function UI.CardCoveredByBig(c) return coveredByBig(c) end

	local function inRaidOrInstance()
		if W.InInstance() then return true end
		local isi = rawget(_G, "IsInInstance")
		if type(isi) == "function" then
			local ok, inside, kind = pcall(isi)
			if ok then
				inside, kind = W.Plain(inside), W.Plain(kind)
				if inside == true or kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" or kind == "scenario" then
					return true
				end
			end
		end
		local fn = rawget(_G, "IsInRaid")
		return type(fn) == "function" and W.Plain(call(fn)) == true
	end

	local function summonWaiting()
		local SI = rawget(_G, "C_SummonInfo")
		local fn = type(SI) == "table" and SI.GetSummonConfirmTimeLeft or rawget(_G, "GetSummonConfirmTimeLeft")
		return (N(call(fn)) or 0) > 0
	end

	local function raidSummonActive()
		if type(UI.RaidHere) == "function" and type(call(UI.RaidHere)) == "table" then return true end
		local DR = W.Drive
		return type(DR) == "table" and type(DR.RaidHere) == "function" and type(call(DR.RaidHere)) == "table"
	end

	local function drivingNow()
		local b = type(W.DriverBeacon) == "function" and call(W.DriverBeacon) or nil
		if type(b) == "table" and not b.only and b.state ~= "off" then return true end
		local DR = W.Drive
		if type(DR) ~= "table" then return false end
		if DR.active == true or DR.open == true then return true end
		if type(DR.IsOpen) == "function" and W.Plain(call(DR.IsOpen)) == true then return true end
		if type(DR.Selling) == "function" and W.Plain(call(DR.Selling)) == true then return true end
		if type(DR.RaidOn) == "function" and W.Plain(call(DR.RaidOn)) == true then return true end
		if type(DR.State) == "function" then
			local st = W.Plain(call(DR.State))
			if st == "open" or st == "busy" or st == "paused" then return true end
		end
		return false
	end

	Mod.DOCK_TOP_Y, Mod.CARD_SHIFT = DOCK_TOP_Y, SHIFT
	Mod.aboveStrata, Mod.strataRank, Mod.lowerStrata = aboveStrata, strataRank, lowerStrata
	Mod.rectOf, Mod.hits, Mod.bigPieces = rectOf, hits, bigPieces
	Mod.coveredByBig, Mod.liftOverToasts, Mod.placeTop = coveredByBig, liftOverToasts, placeTop
	Mod.inRaidOrInstance, Mod.summonWaiting = inRaidOrInstance, summonWaiting
	Mod.raidSummonActive, Mod.drivingNow = raidSummonActive, drivingNow
end

---------------------------------------------------------------------------
-- UI.Float: a card outside the window (tips, news, the flight card, offers): one frame, one place finder, one way to close
---------------------------------------------------------------------------
-- UI.Float(frameName, opts) -> card, the frame of that name (made once, hidden). opts:
--   what      its name for UI.MayOpen; none: only a click of the player opens it
--   near      "window": beside Wuber's window and moving with it (at the top middle while it is shut); "top": the top middle of
--             the screen; or a function that gives the frame to stand beside, never over (the flight map)
--   at        fn(card) -> left, bottom: the place the player dragged it to (from UIParent's lower left corner, in its units);
--             used as it is while the whole card is on the screen there
--   width     320 when none is given
--   title     its words; card:SetTitle(text) changes them
--   never     an offer: the "Don't show again" link under everything; mod: the module whose Acts it runs (needed with it). The
--             card closes after it, unless the act answers false
--   closeTip  what the x does, for its tooltip
--   layer     the lowest layer it is drawn on ("FULLSCREEN_DIALOG"); without it as low as "HIGH"
--   solid     true: nothing shows through (over a page with words)
--   edge      a colour: a line of that colour all round, as strong at the foot as at the top
--   room      a number, or fn(card): the height it looks for a place for, when its tallest page is taller than this one. Its upper left
--             corner then stays where it is while the pages change
--   drag      true, or fn(left, top) told where the player left it: it can be dragged, out of a fight. card.put = { left, top } is that
--             place (set it before Open for one that was saved): used before any other, whole on the screen, its top kept whatever is in it
--   follow    true: a place from `at` belongs to the window: the card goes along while the window is dragged
--   onClose   fn(byPlayer), once each time it goes away: true for the x and the link
-- card.column (a T.Column) takes the content. The card is as tall as that; a column that changes its height moves the card.
-- card:Open(asked) -> true | false, why, who: asks UI.MayOpen first, but not for the player's own click (asked = true); why "room":
--   there is no place beside its frame. card:Close(byPlayer) fades it out. card:Why() -> what holds it back now (nil: nothing).
--   Never card:Show(): it is taken for Open(true), and reported.
-- Its place: clear of every button that asks, spends or casts and of the big button, in a fight too; as far as there is room also
-- of the small console, the window, toasts, the minimap, other cards, the chat and the bars. What it can't stand clear of, the open world
-- map too, it is drawn over, and UI.Cover is told: on from its opening until it is off the screen, the fade included. It looks again once a
-- second and when the window moves. While the mouse is on it only its size may change. A fight or a cinematic doesn't close it:
-- a card that must go then listens to MAYOPEN_CLOSED.
do
	local GAP_WINDOW, GAP_FRAME, GAP = 12, 8, 8
	local LINK_H = 28 -- the "Don't show again" line: lower than a button, for it is only words
	-- The card keeps clear of the button a page draws: that one stays where it is when the card covers it and the invisible one
	-- goes away. UI.SlotButtons() (UI.Secure) names them all, in a fight too. Until it is there: .pill of the invisible buttons,
	-- the drawn one each was last laid over, and by name the Request and Cancel buttons of the pages, because in a fight nothing
	-- is laid over anything, and those two work in a fight.
	local SLOTS = { "WuberRequestButton", "WuberCancelButton", "WuberGoButton", "WuberAdvertButton", "WuberEatsAdvertButton",
		"WuberEatsTargetButton", "WuberHeardButton", "WuberScrollHopButton", "WuberScrollKickButton", "WuberShareButton" }
	local DRAWN = { { "confirm", "request" }, { "finding", "cancel" }, { "found", "cancel" } }
	-- how hard it tries to stand clear of a thing: a smaller number is given up later
	local TIER = { slot = 1, big = 1, console = 2, window = 3, other = 4, bars = 5 }
	local made, open = {}, {}
	local dock -- the big button's place on the Drive page, as last told (under a cover UI.DriveSlot says nil)

	-- where UIParent's own corner is, in its units (Mod.ScreenOrigin): every place here is counted from that corner
	local function origin()
		local ox, oy = Mod.ScreenOrigin()
		local ue = N(call(UIParent.GetEffectiveScale, UIParent)) or 1
		if ue <= 0 then ue = 1 end
		return ox / ue, oy / ue
	end

	-- a frame's edges in UIParent units from its lower left corner, nil when it is not on the screen
	local function edges(f)
		if not visibleUp(f) then return nil end
		local l, r, t, b = N(call(f.GetLeft, f)), N(call(f.GetRight, f)), N(call(f.GetTop, f)), N(call(f.GetBottom, f))
		if not (l and r and t and b) then return nil end
		local fs, us = N(call(f.GetEffectiveScale, f)) or 0, N(call(UIParent.GetEffectiveScale, UIParent)) or 0
		local k = fs > 0 and us > 0 and fs / us or 1 -- (a scale that can't be read, or reads 0, is taken for UIParent's)
		local ox, oy = origin()
		return l * k - ox, r * k - ox, t * k - oy, b * k - oy
	end

	local function within(f, card)
		for _ = 1, 20 do
			if f == card then return true end
			f = type(f) == "table" and type(f.GetParent) == "function" and f:GetParent() or nil
			if not f then return false end
		end
		return false
	end

	-- what stands on the screen now: box[1..n] = { l, r, b, t, tier, gap, frame }, filled again at every look
	local box, n = {}, 0
	local function put(l, r, b, t, tier, gap, frame)
		n = n + 1
		local x = box[n]
		if not x then
			x = {}
			box[n] = x
		end
		x[1], x[2], x[3], x[4], x[5], x[6], x[7] = l, r, b, t, tier, gap, frame
	end
	local function add(card, f, tier, gap)
		if type(f) ~= "table" or within(f, card) then return end
		local l, r, t, b = edges(f)
		if l and r > l and t > b then put(l, r, b, t, tier, gap or GAP, f) end
	end

	-- the frame the card stands beside, or nil
	local function beside(card)
		local f
		if card.near == "window" then f = visibleUp(ui.win) and (ui.phone or ui.win) or nil
		elseif type(card.near) == "function" then f = call(card.near) end
		return visibleUp(f) and f or nil
	end

	local function slots(card)
		local all = type(UI.SlotButtons) == "function" and call(UI.SlotButtons) or nil
		if type(all) == "table" then
			for _, b in pairs(all) do add(card, b, TIER.slot) end
			return
		end
		for _, name in ipairs(SLOTS) do
			local b = rawget(_G, name)
			if type(b) == "table" then add(card, b.pill, TIER.slot) end
		end
		if type(ui.armedPlace) == "table" then add(card, ui.armedPlace.button, TIER.slot) end
		for _, d in ipairs(DRAWN) do
			local page = type(ui.screens) == "table" and rawget(ui.screens, d[1]) or nil -- (rawget: asking never builds a page)
			if type(page) == "table" then add(card, page[d[2]], TIER.slot) end
		end
	end

	-- the things that move or come and go with a click: the first box is always the frame it stands beside (or an empty one)
	local function movers(card)
		n = 0
		local f = beside(card)
		local tier = card.near == "window" and TIER.window or 1
		if f then add(card, f, tier) end
		if n == 0 then put(0, 0, 0, 0, tier, 0, nil) end
		slots(card)
		dock = type(UI.DriveSlot) == "function" and call(UI.DriveSlot) or dock
		add(card, dock, TIER.slot)
		add(card, rawget(_G, "WuberDriveButton"), TIER.big)
		add(card, rawget(_G, "WuberDriveMini"), TIER.console)
		if card.near ~= "window" then add(card, ui.phone or ui.win, TIER.window) end
	end
	local function others(card)
		for _, f in ipairs(type(UI.ToastFrames) == "function" and UI.ToastFrames() or {}) do add(card, f, TIER.other) end
		for _, name in ipairs(UI.SELF_CARDS) do add(card, rawget(_G, name), TIER.other) end
		for f in pairs(open) do add(card, f, TIER.other) end
		add(card, rawget(_G, "MinimapCluster"), TIER.other)
		local chat = type(UI.ChatBox) == "function" and UI.ChatBox() or nil
		local ox, oy = origin()
		local function bar(q, gap) put(q[1] - ox, q[2] - ox, q[3] - oy, q[4] - oy, TIER.bars, gap, nil) end
		if chat then bar(chat, 14) end
		for _, q in ipairs(type(UI.HudBoxes) == "function" and UI.HudBoxes() or {}) do bar(q, 10) end
	end

	-- is a w x h card at l, b clear of every box up to this tier (bars: of the chat and the bars too)
	local function free(l, b, w, h, tier, bars, tight)
		for i = 1, n do
			local x = box[i]
			if x[5] <= tier or (bars and x[5] == TIER.bars) then
				local g = tight and 0 or x[6]
				if l < x[2] + g - 0.01 and l + w > x[1] - g + 0.01 and b < x[4] + g - 0.01 and b + h > x[3] - g + 0.01 then return false end
			end
		end
		return true
	end

	-- the places it likes, best first: spot[1..count] = { left, bottom }, only those that are whole on the screen
	local spot = { {}, {}, {}, {}, {} }
	local function spots(card, f, w, h, sw, sh)
		local count = 0
		local function like(l, b)
			if l >= 0 and l + w <= sw + 0.01 and b >= 0 and b + h <= sh + 0.01 then
				count = count + 1
				spot[count][1], spot[count][2] = l, b
			end
		end
		if f then
			local x = box[1]
			local g = card.near == "window" and GAP_WINDOW or GAP_FRAME
			local high = math.max(0, math.min(x[4], sh) - h)
			if card.near == "window" then
				local low = math.max(x[3], 0)
				like(x[2] + g, high) like(x[2] + g, low) like(x[1] - g - w, high) like(x[1] - g - w, low)
			else
				like(x[2] + g, high) like(x[1] - g - w, high) like(clamp(x[1], 0, math.max(0, sw - w)), x[3] - g - h)
				return count
			end
		end
		like((sw - w) / 2, math.max(0, math.min(sh - h, sh + Mod.DOCK_TOP_Y - h)))
		return count
	end

	-- the best place there is: left, bottom, or nil (only for a card that must stand beside a frame)
	local avoid = {}
	local function find(card, f, w, h, sw, sh)
		local count = spots(card, f, w, h, sw, sh)
		local l0, b0 = spot[1][1], spot[1][2]
		if count == 0 then l0, b0 = clamp(box[1][2] + GAP_FRAME, 0, math.max(0, sw - w)), clamp(box[1][4] - h, 0, math.max(0, sh - h)) end
		for tier = TIER.other, 1, -1 do
			for i = 1, count do
				if free(spot[i][1], spot[i][2], w, h, tier, true) then return spot[i][1], spot[i][2] end
			end
			if type(UI.ClearOfHud) == "function" then
				-- the nearest place clear of them, and of the chat and the bars as far as that goes
				local k = 0
				for i = 1, n do
					if box[i][5] <= tier then
						k = k + 1
						avoid[k] = box[i]
					end
				end
				for i = #avoid, k + 1, -1 do avoid[i] = nil end
				local l, b = UI.ClearOfHud(l0, b0, w, h, avoid)
				if l and b and l >= 0 and b >= 0 and l + w <= sw + 0.01 and b + h <= sh + 0.01 and free(l, b, w, h, tier) then return l, b end
			end
		end
		if count > 0 then return l0, b0 end
		return nil
	end

	-- over the open world map where it lies on it (the game raises a map that opens later), and over a toast
	local function lift(card, l, r, b, t)
		if not l then l, r, t, b = edges(card) end
		local ml, mr, mt, mb = edges(rawget(_G, "WorldMapFrame"))
		if l and ml and l < mr and r > ml and b < mt and t > mb then
			local was, at = S(call(card.GetFrameStrata, card)) or "HIGH", N(call(card.GetFrameLevel, card)) or 1
			local strata, level = Mod.OverMap(was, at)
			if strata ~= was then card:SetFrameStrata(strata) end
			if strata ~= was or level ~= at then card:SetFrameLevel(level) end
		end
		Mod.liftOverToasts(card)
	end

	-- drawn above whatever it still lies over (the strata above theirs: a click raises a window's level, not its strata)
	local function raise(card, f, l, r, b, t)
		local base = type(card.near) == "function" and f and Mod.lowerStrata(S(call(f.GetFrameStrata, f)) or "HIGH") or "HIGH"
		local strata, level = base, nil
		if card.layer and Mod.strataRank(card.layer) > Mod.strataRank(strata) then strata = card.layer end
		for i = 1, n do
			local x = box[i]
			local fr = x[7]
			if fr and l < x[2] and r > x[1] and b < x[4] and t > x[3] then
				local up = Mod.aboveStrata(S(call(fr.GetFrameStrata, fr)) or "FULLSCREEN_DIALOG")
				if Mod.strataRank(up) > Mod.strataRank(strata) then strata = up end
				level = math.max(level or 0, (N(call(fr.GetFrameLevel, fr)) or 1) + 20)
			end
		end
		card:SetFrameStrata(strata)
		if level then card:SetFrameLevel(math.min(level, 10000)) end
		lift(card, l, r, b, t)
	end

	-- the movers as they were when the card was last placed or found to be fine: card.seen = their edges in one list
	local function remember(card)
		local seen = card.seen
		for i = 1, n do
			for j = 1, 4 do seen[(i - 1) * 4 + j] = box[i][j] end
		end
		for i = #seen, n * 4 + 1, -1 do seen[i] = nil end
	end
	local function changed(card, from, to)
		local seen = card.seen
		for i = from, to do
			for j = 1, 4 do
				local was = seen[(i - 1) * 4 + j]
				if not was or math.abs(was - box[i][j]) > 0.5 then return true end
			end
		end
		return false
	end

	local function cover(card, on)
		if type(UI.Cover) == "function" then W.Safe("UI.Float", UI.Cover, card, on) end
	end

	local function underMouse(card) return W.Plain(card:IsVisible()) == true and W.Plain(card:IsMouseOver()) == true end

	-- puts the card where it belongs; false when there is no place beside its frame. With the mouse on it it stays where it is, for
	-- a click must land; then card.due is set, and look() puts it where it belongs when the mouse has left.
	local function place(card)
		local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
		local w, h = card.wide, card.tall
		local room = card.room
		if type(room) == "function" then room = call(room, card) end
		room = card.put and h or math.max(h, N(room) or 0)
		movers(card)
		card.due = underMouse(card) or nil
		if card.due then
			others(card)
			local l, r, t, b = edges(card)
			if l then raise(card, box[1][7], l, r, b, t) end -- (it may have grown over something)
			return true
		end
		remember(card)
		if sw <= 0 or sh <= 0 then
			card:ClearAllPoints()
			card:SetPoint("TOP", UIParent, "TOP", 0, Mod.DOCK_TOP_Y)
			return true
		end
		others(card)
		local f = box[1][7]
		local l, b
		if card.put and N(card.put[1]) and N(card.put[2]) then
			l, b, f = clamp(card.put[1], 0, math.max(0, sw - w)), clamp(card.put[2] - h, 0, math.max(0, sh - h)), nil
		elseif card.at then
			local ok, x, y = pcall(card.at, card)
			x, y = ok and N(x) or nil, ok and N(y) or nil
			if x and y and x >= 0 and y >= 0 and x + w <= sw and y + h <= sh then l, b, f = x, y, card.follow and f or nil end
		end
		if not l then
			l, b = find(card, f, w, math.min(room, math.max(h, sh)), sw, sh)
			if l then b = b + math.min(room, math.max(h, sh)) - h end -- (its top is where the tallest page's would be)
		end
		if not l then return false end
		card:ClearAllPoints()
		if f then
			card:SetPoint("TOPLEFT", f, "TOPLEFT", l - box[1][1], b + h - box[1][4]) -- (it moves along when that frame is dragged)
		else
			card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, b + h)
		end
		raise(card, f, l, l + w, b, b + h) -- (told: it is still hidden when it opens)
		return true
	end

	-- once a second and when the window moved: still clear of everything that moves?
	local function look(card)
		if W.Plain(card:IsVisible()) ~= true or card.dragging then return end
		movers(card)
		if not card.due and n * 4 == #card.seen and not changed(card, 1, n) then return lift(card) end
		if underMouse(card) then return end -- (it looks again in a second)
		local l, r, t, b = edges(card)
		if l and not card.due and not changed(card, 1, 1) and free(l, b, r - l, t - b, TIER.window, false, true) then
			remember(card)
			return lift(card)
		end
		if place(card) then cover(card, true) end
	end
	local function lookAll()
		for card in pairs(open) do W.Safe("UI.Float", look, card) end
	end
	W.Listen("PAGE", lookAll)
	W.Listen("WINDOW_DRAG", function(on) if not on then lookAll() end end)
	local hooked
	local function hookWindow()
		if hooked or type(ui.win) ~= "table" or type(ui.win.HookScript) ~= "function" then return end
		hooked = true
		for _, script in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do call(ui.win.HookScript, ui.win, script, lookAll) end
	end

	local function size(name, fallback) return type(T.Look) == "function" and N(T.Look(name)) or fallback end

	-- the height by what is in it: title and x, the column (its own pad is the room round the content), the link
	local function layout(card)
		if card.laying then return end
		card.laying = true
		local pad = size("pad.card", 14)
		local y = pad
		local th = card.title.words and N(card.title:SetPara(card.title.words)) or 0
		pcall(card.title.SetShown, card.title, card.title.words ~= nil)
		card.title:ClearAllPoints()
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -y)
		y = y + math.max(th, card.x:GetHeight() - 4)
		card.hold:ClearAllPoints()
		card.hold:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -y)
		card.hold:SetWidth(card.wide)
		local ok, shown = W.Safe("UI.Float " .. tostring(card.name), card.column.Layout, card.column, card.wide)
		shown = ok and N(shown) or 0
		card.hold:SetHeight(math.max(1, shown))
		y = y + shown
		if card.link then
			-- (half the usual room above and below: the link brings the other half, the air round its words)
			local half = math.floor(pad / 2)
			if shown > 0 then y = y - (pad - half) end
			if type(card.link.Fit) == "function" then card.link:Fit(card.wide - 2 * pad) end
			card.link:ClearAllPoints()
			card.link:SetPoint("TOP", card, "TOP", 0, -y)
			y = y + card.link:GetHeight() + half
		elseif shown == 0 then
			y = y + pad
		end
		card.tall = math.ceil(y)
		card:SetSize(card.wide, card.tall)
		card.card:SetSize(card.wide, card.tall)
		card.laying = nil
	end

	local Card = {}

	function Card.SetTitle(self, text)
		self.title.words = S(text)
		layout(self)
		if self.open and place(self) then cover(self, true) end
	end

	-- closed, however that came: the last word to its owner, once. UI.Cover hears it when the card is off the screen (OnHide):
	-- while it fades it still lies over what it covers, and the second click of a double click on its x must not go through it.
	local function gone(self, byPlayer)
		if not self.open then return false end
		self.open, self.token, open[self] = nil, nil, nil
		if self.onClose then W.Safe("UI.Float " .. self.name, self.onClose, byPlayer == true) end
		return true
	end

	function Card.Open(self, asked)
		if not asked and not self.open then
			local ok, why, who = true, nil, nil
			if self.what then ok, why, who = UI.MayOpen(self.what) end
			W.LogState("card.waits", not ok and ("%s-because-%s"):format(self.what, who or why or "?"), nil, nil, self)
			if not ok then
				self.heldBack = true
				return false, why, who
			end
		end
		hookWindow()
		layout(self)
		self.noRoom = not place(self) or nil
		if self.noRoom then
			W.LogState("card.waits", ("%s-because-no-room-on-the-screen"):format(self.what or "card"), nil, nil, self)
			if gone(self) then self:Hide() end
			return false, "room"
		end
		if self.open then
			cover(self, true)
			return true
		end
		self.open, open[self], self.leaving = true, true, nil
		if self.heldBack then W.Log("card.opened", self.what) end
		self.heldBack = nil
		A.FadeIn(self, 0.2)
		cover(self, true)
		local token = {}
		self.token = token
		local ticker -- (one for as long as it is open: a card can stand for hours, and a new timer every second is a new function every second)
		ticker = W.Every(1, function()
			if self.token ~= token then return ticker:Cancel() end
			W.Safe("UI.Float", look, self)
		end)
		return true
	end

	-- the card is off the screen, however that came
	local function away(self)
		self.leaving = nil
		if self.dragging then -- (gone in the middle of a drag: the game says no OnDragStop then)
			self.dragging = nil
			pcall(self.StopMovingOrSizing, self)
		end
		gone(self)
		if not self.open then cover(self, false) end
	end

	-- While the whole interface is hidden (Alt-Z, a cinematic) the game sends no OnHide for a card that is hidden then, so Hide says
	-- it itself: whoever hides the card, and whenever, it is closed and may open again.
	local function hides(card)
		local hide = card.Hide
		function card.Hide(self)
			hide(self)
			if (self.open or self.leaving) and W.Plain(self:IsShown()) ~= true then away(self) end
		end
	end

	function Card.Close(self, byPlayer)
		if not gone(self, byPlayer) then return false end
		if self.open then return true end -- (its owner opened it again on the spot)
		self.leaving = true
		if W.Plain(self:IsVisible()) == true then A.FadeOut(self, 0.2) else self:Hide() end -- (nobody would see it fade)
		return true
	end

	function Card.Why(self)
		if self.open then return nil end
		if self.what then
			local ok, why, who = UI.MayOpen(self.what)
			if not ok then return why, who end
		end
		return self.noRoom and "room" or nil
	end

	-- the "Don't show again" link: the offer as it was given, but its act also closes the card
	local function link(card, offer, mod)
		local act = offer.act
		if type(mod) ~= "table" or type(mod.Acts) ~= "table" or type(mod.Acts[act]) ~= "function" then
			W.Error("UI.Float", card.name .. ": never needs mod, whose Acts has " .. tostring(act))
		end
		local acts = { Acts = { never = function(arg)
			local ok, why = UI.Act(mod, act, arg)
			if ok ~= false then card:Close(true) end
			return ok, why
		end } }
		local own = {}
		for k, v in pairs(offer) do own[k] = v end
		own.act = "never"
		local b = T.Pill(card.card, own.label, "ghost", card.wide - 2 * size("pad.card", 14), LINK_H)
		if type(b.Offer) == "function" then
			b:Offer(own, acts)
		else -- (until the shared buttons take offers: no small line, and no second question)
			if own.sure or own.foot then W.Error("UI.Float", card.name .. ": never can't show sure or foot yet") end
			T.Tip(b, own.label, own.off or own.tip)
			safeScript(b, "OnClick", function()
				if own.off then return UI.Toast(own.off) end
				UI.Act(acts, "never", own.arg)
			end)
		end
		return b
	end

	-- (opts.drag) the player's own place for it
	local function drags(c, told)
		c:SetMovable(true)
		c:RegisterForDrag("LeftButton")
		safeScript(c, "OnDragStart", function(self)
			if W.InCombat() then return end -- (what lies under it could not be put away then)
			self.dragging = true
			self:StartMoving()
		end)
		safeScript(c, "OnDragStop", function(self)
			if not self.dragging then return end
			self.dragging = nil
			self:StopMovingOrSizing()
			local l, _, t = edges(self)
			if not l then return end
			self.put = { l, t }
			if place(self) then cover(self, true) end
			if type(told) == "function" then W.Safe("UI.Float " .. self.name, told, l, t) end
		end)
	end

	function UI.Float(frameName, opts)
		if made[frameName] then
			if opts then W.Error("UI.Float", tostring(frameName) .. " is there already") end
			return made[frameName]
		end
		opts = opts or {}
		if opts.near ~= "window" and opts.near ~= "top" and type(opts.near) ~= "function" then
			W.Error("UI.Float", tostring(frameName) .. ": near must be window, top or a function")
		end
		local c = CreateFrame("Frame", frameName, UIParent)
		made[frameName] = c
		c.name, c.what, c.near, c.at, c.onClose, c.wide, c.seen = frameName, opts.what, opts.near, opts.at, opts.onClose, N(opts.width) or 320, {}
		c.tall, c.layer, c.room, c.follow = 100, S(opts.layer), opts.room, opts.follow == true
		c:SetSize(c.wide, c.tall)
		c:SetClampedToScreen(true)
		c:EnableMouse(true)
		c.card = T.Card(c, c.wide, c.tall, { kind = "float", colour = "card", border = "accent", solid = true })
		c.card:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
		if opts.solid and type(T.Wash) == "function" then -- (a full fill under the look's own, which lets a little through)
			c.under = T.Wash(c.card, "card", "float.radius", "BACKGROUND", -8)
			local function paint() c.under:SetColor(T.Look("float.fill"), 1) end
			paint()
			T.OnTheme(c.under, paint)
		end
		local border = c.card.border
		if opts.edge and type(border) == "table" then
			if border.Even then border:Even(opts.edge, 1) else border:SetColor(opts.edge, 1) end
		end
		if opts.drag then drags(c, opts.drag) end
		local pad = size("pad.card", 14)
		c.x = T.RoundButton(c.card, "close", 24, "card")
		c.x:SetPoint("TOPRIGHT", c, "TOPRIGHT", -8, -8)
		safeScript(c.x, "OnClick", function() c:Close(true) end)
		T.Tip(c.x, W.L["Close"], opts.closeTip)
		c.title = T.Para(c.card, "body", "white", c.wide - pad * 2 - 28, "bold")
		c.title.words = S(opts.title)
		c.hold = CreateFrame("Frame", nil, c.card)
		c.hold:SetSize(c.wide, 1)
		local sh = N(call(UIParent.GetHeight, UIParent)) or 0
		c.column = T.Column(c.hold, { width = c.wide, pad = "pad.card", scroll = true, foot = true, maxHeight = math.floor((sh > 0 and sh or 768) * 0.7) })
		c.column.onHeight = function()
			if c.laying then return end
			layout(c)
			if c.open and place(c) then cover(c, true) end
		end
		if opts.never then c.link = link(c, opts.never, opts.mod) end
		for name, fn in pairs(Card) do c[name] = fn end
		hides(c)
		c:Hide()
		-- off the screen: faded out, or hidden by anybody else (the old names, a test), which closes it all the same
		safeScript(c, "OnHide", function(self)
			if W.Plain(self:IsShown()) == true then return end -- (the whole interface is hidden, not the card)
			away(self)
		end)
		safeScript(c, "OnShow", function(self)
			if self.open then return end -- (Open does it, or the whole interface is back)
			if self.leaving then return self:Hide() end -- (it was on its way out when the interface was hidden)
			W.Error("UI.Float", self.name .. " was shown with Show: it opens with card:Open()")
			if not self:Open(true) then self:Hide() end
		end)
		return c
	end
end

-- (2.9.9) The most a click on a button with a price agrees to. A list changes under the player's hand, and a dearer price that
-- was drawn a moment ago has not been read yet: it counts once it has stood on the button for READ_TIME. A lower one counts
-- at once, and so does the first price of a page or a choice the player has just opened. ReadPrice(same) is one button's
-- memory (same(a, b): do two names mean one place or Mage; default: equal):
--   Say(what, copper)   the button is drawn with this price for this place or Mage; copper nil: it says no price now
--   Pick(most, till)    the player opened the page or picked another choice: that one's price counts at once. The one the
--                       button already had keeps its memory, and a rise still too new starts to count from now. most: what the
--                       player has read of it where it was picked (a tile); a price above that is one that has only just risen.
--                       till (3.0.0): when the page went off the screen, if it did: nobody read anything after that.
--   Read(what)          the most a click agrees to; nil: this one was never drawn with a price
--   Forget()            the player has just been told that the price is another one: the next one drawn counts at once
-- Opening the window is a Pick. What was not drawn for READ_KEEP is forgotten.
local READ_TIME, READ_KEEP = 2, 300
function Mod.ReadPrice(same)
	local P, r, picked, opens, upTo = {}, nil, true, ui.opens, nil -- upTo: Pick's most; r = { what, copper, high, since, at }: high since `since` waits to count
	local function settle(t)
		if r and r.since and t - r.since >= READ_TIME then r.copper, r.since = r.high, nil end
	end
	local function known(what) return r ~= nil and what ~= nil and (r.what == what or (same ~= nil and same(r.what, what) == true)) end
	function P.Pick(most, till)
		settle(till or now())
		picked, upTo, opens = true, N(most), ui.opens -- (3.0.0: the pick that opened the window is no older than the window)
		if r then r.since = nil end
	end
	function P.Say(what, copper)
		local t = now()
		if opens ~= ui.opens then opens = ui.opens P.Pick() end
		copper = N(copper)
		if not (what and copper) then
			if r then settle(t) r.since = nil end
			return
		end
		if r and t - r.at > READ_KEEP then r = nil end
		if not r or (picked and not known(what)) then
			if picked and upTo and copper > upTo then
				r = { what = what, copper = upTo, high = copper, since = t }
			else
				r = { what = what, copper = copper }
			end
		elseif not known(what) then -- (the button went on to another one by itself: nothing of it has been read)
			r = { what = what, copper = -1, high = copper, since = t }
		else
			settle(t)
			if picked and upTo and r.copper > upTo then r.copper, r.since = upTo, nil end -- (read since then: the lower price of the tile)
			if copper <= r.copper then
				r.copper, r.since = copper, nil
			elseif not r.since or copper > r.high then
				r.high, r.since = copper, t
			else
				r.high = copper
			end
		end
		r.at, picked, upTo = t, false, nil
	end
	function P.Read(what)
		if not known(what) then return nil end
		settle(now())
		return r.copper
	end
	function P.Forget() r, picked, upTo = nil, true, nil end
	return P
end

Mod.RIDE_RANK = RIDE_RANK
Mod.S = S
Mod.SHEET_TOP = SHEET_TOP
Mod.SHEET_HIDDEN = SHEET_HIDDEN
Mod.SEARCH_H, Mod.CHIP_ROW_H, Mod.CHIP_H = SEARCH_H, CHIP_ROW_H, CHIP_H
Mod.STATUS_H = STATUS_H
Mod.TOP_H = TOP_H
Mod.WIN_H = WIN_H
Mod.WIN_W = WIN_W
Mod.WIDE_W = WIDE_W

-- One height source for the app window (default 600; BodyH 544; PhoneH 657).
-- SetWinH(h) updates winH and UI.PHONE.h before firing "RESIZE" (no-op when unchanged or below WIN_H).
local winH = WIN_H
function Mod.WinH() return winH end
function Mod.BodyH() return winH - TOP_H end
function Mod.PhoneH() return winH + STATUS_H + HOME_H + BEZEL * 2 end
function Mod.SetWinH(h)
	h = N(h)
	if not h or h < WIN_H or h == winH then return false end
	local prev = winH
	winH = h
	UI.PHONE.h = Mod.PhoneH()
	W.Fire("RESIZE", winH, prev)
	return true
end
Mod.call = call
Mod.cancellable = cancellable
Mod.clamp = clamp
Mod.Calm = Calm
Mod.driverView = driverView
Mod.duration = duration
Mod.inCombat = inCombat
Mod.inGroup = inGroup
Mod.inGroupWith = inGroupWith
Mod.inRaid = inRaid
Mod.macroSafe = macroSafe
Mod.money = money
Mod.myKey = myKey
Mod.now = now
Mod.onNetwork = onNetwork
Mod.ordinal = ordinal
Mod.prominence = prominence
Mod.rideActive = rideActive
Mod.rideView = rideView
Mod.safeScript = safeScript
Mod.setShown = setShown
Mod.threeSlice = threeSlice
Mod.ui = ui
