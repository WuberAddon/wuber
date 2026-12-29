-- Module: Eats.Mage
-- Purpose: The Mage's side of Wuber Eats (2.6.0) and the beacon both ways: sign-up (Mages only, by UnitClass), Delivering
--   on/off (off by default, never saved: off after every login; nothing is ever posted when it goes on), the courier
--   beacon E while Delivering is on (stock, fee in copper, zone map id, title rank 0-6), the fee (one per order, 50s by
--   default), and on the buyer's side the Mages heard (Eats.Couriers), dropped like drivers some time after their last
--   beacon. A Mage is never a driver: nothing here touches W.drivers, the driver map or a driver count.
-- API: Eats.DEFAULT_FEE, Eats.IsMage, Eats.SignedUp, Eats.SignUp, Eats.Delivering, Eats.SetDelivering, Eats.Fee,
--   Eats.SetFee, Eats.BeaconFee, Eats.Couriers, Eats.OpenCourierCount, Eats.PauseReason, Eats.CanDeliver,
--   Eats.ForgetCourier, Eats.AskMages, Eats.BeaconPortalFee, Eats.Working
-- Internals: delivering, nextAt, lastBeaconFee, paused, couriers, courierCount, char, myMap, rank, availStock, readyBits, noPortals,
--   beacon, sendBeacon, tick, heardBeacon, prune, stop, askAt, askToken, answeredAt, askWhy, heardAsk
-- (2.8.3) The ask: a buyer who opens Wuber Eats sends one "any Mages?" (Eats.AskMages, at most once in EATS.ASK_EVERY s)
-- over the channel, and a Delivering Mage answers it with her normal beacon at once (heardAsk, at most once in
-- EATS.ASK_ANSWER_GAP s; her once-a-minute rhythm starts again from it). No whisper, nothing to any one player.
-- (2.8.2) Paused like a driver (Drive.Service's DR.AutoPauseReason): while the game marks the Mage Away, Delivering stays
-- on but the beacon says "on 0" (buyers drop her row at once, old versions too) and an order is answered "busy"; the
-- once-a-second tick sees Away start and end (no event of its own), and sends "on 1" at once when it ends.
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Portals, Eats.Net
-- Later: Net.Counts (W.CountBelieved: the rank heard), Eats.Titles (Eats.TitleRank, looked up guarded), UI.Eats.Console, UI.Eats.Shop (the list on screen)
-- Events: listens login, Listen EATS; fires EATS ("mage": sign-up or fee changed, "delivering", "couriers")
-- Standalone: no
-- Test: tests/eats/mage_test.lua
-- From: new in Wuber 2.6.0
--
-- Saved (this character, W.Char()): eatsCourier (signed up) and eatsFee (copper, only when not the default). Nothing else:
-- not Delivering, not the stock, never a position (the beacon carries the zone's map id only).
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Mage", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Portals", "Eats.Net" })
if not Eats.ENABLED then return end
local EATS = Eats.EATS

Eats.DEFAULT_FEE = 5000 -- 50s (the maintainer's Q8: one fee per order)

local delivering = false -- Delivering: on (session only)
local nextAt = nil       -- GetTime() the next beacon is due
local lastBeaconFee = nil -- the fee carried by the last sent beacon
local lastPortalFee = nil -- the fee per portal carried by the last sent beacon
local paused = false     -- (2.8.2) the "on 0" beacon went out for Eats.PauseReason(); Delivering itself stays on (tick)
local tick
local couriers, courierCount = {}, 0 -- buyer: senderKey -> { key, name, addr, map, water, food, fee, rank, maxWater, maxFood, readyWater, readyFood, at }
local courierCache, courierCacheMap = nil, nil
local OFF_NET_RETRY = 12 -- seconds between off-network beacon retries (avoids 1 Hz rebuild/encode churn)
local function sortCouriers(a, b)
	if a.at ~= b.at then return a.at > b.at end
	return a.key < b.key
end
local function courierOffers(c, kind)
	if type(Eats.CourierOffers) == "function" then return Eats.CourierOffers(c, kind) end
	local v = kind == "water" and c.water or c.food
	if v == "r" or (tonumber(v) or 0) >= (Eats.TUNE.stackSize or 20) then return true end
	local mx = kind == "water" and c.maxWater or c.maxFood
	return Eats.RANKS and (tonumber(mx) or 0) > 0 or false
end

local function clock() return W.Num(GetTime and GetTime()) or 0 end

local function char()
	local ok, c = pcall(W.Char)
	return ok and type(c) == "table" and c or nil
end

-- this character is a Mage (UnitClass's class file; a missing or secret answer is no)
function Eats.IsMage()
	if type(UnitClass) ~= "function" then return false end
	local ok, _, cls = pcall(UnitClass, "player")
	return ok and W.Plain(cls) == "MAGE"
end

function Eats.SignedUp()
	local c = char()
	return Eats.IsMage() and c ~= nil and c.eatsCourier == true
end

-- Eats.SignUp() -> true, or false and why: "off" (Eats is not on), "class" (not a Mage), "combat"
function Eats.SignUp()
	if not Eats.IsOn() then return false, "off" end
	if not Eats.IsMage() then return false, "class" end
	if W.InCombat() then return false, "combat" end
	local c = char()
	if not c then return false, "off" end
	if c.eatsCourier ~= true then
		c.eatsCourier = true
		W.Fire("EATS", "mage")
	end
	return true
end

-- the fee for one order, in copper (50s unless the Mage changed it)
function Eats.Fee()
	local c = char()
	local f = c and tonumber(W.Plain(c.eatsFee))
	if f and f >= 1 and f <= EATS.MAX_FEE then return math.floor(f) end
	return Eats.DEFAULT_FEE
end

-- the fee carried by the last sent beacon (or Eats.Fee() before any beacon)
function Eats.BeaconFee()
	return lastBeaconFee or Eats.Fee()
end

function Eats.BeaconPortalFee()
	return lastPortalFee or Eats.PortalFee()
end

-- the next beacon goes within 2 s (the portal switch or fee changed; several changes in a row are one beacon)
function Mod.beaconSoon()
	if Eats.Working() then nextAt = math.min(nextAt or math.huge, clock() + 2) end
end

-- Eats.SetFee(copper) -> true, or false for no fee, a negative one or one over the limit
function Eats.SetFee(copper)
	copper = tonumber(copper)
	if not copper or copper < 1 or copper > EATS.MAX_FEE then return false end
	local c = char()
	if not c then return false end
	copper = math.floor(copper)
	local prev = Eats.Fee()
	c.eatsFee = copper ~= Eats.DEFAULT_FEE and copper or nil
	W.Fire("EATS", "mage")
	if copper ~= prev and delivering and Eats.IsOn() and Eats.SignedUp() then
		nextAt = nil
		tick()
	end
	return true
end

function Eats.Delivering() return delivering end

-- Eats.Working() -> true while this Mage takes orders of either kind: food and water (Delivering) or portals
-- (Eats.PortalsOn, switched on Drive). The beacon goes for either and offers only what is on.
function Eats.Working() return delivering or Eats.PortalsOn() == true end

-- (2.8.2) Eats.PauseReason() -> "away" while the game marks this character Away (UnitIsAFK), else nil. As a driver's
-- automatic pause: Delivering stays on, buyers do not see her and an order is answered "busy".
function Eats.PauseReason()
	local f = W.Plain(rawget(_G, "UnitIsAFK"))
	if type(f) ~= "function" then return nil end
	local ok, v = pcall(f, "player")
	if ok and W.Plain(v) == true then return "away" end
	return nil
end

-- (2.8.2) Eats.CanDeliver() -> true, or false and "spell": a Mage who knows no Conjure Water or Conjure Food spell and
-- carries no conjured water or food cannot be offered to anyone (her beacon would say she makes nothing), so the screens'
-- Start delivering is off with the reason. While the spellbook is still loading (Eats.CanMake says nil) it is a yes.
function Eats.CanDeliver()
	if type(Eats.CanMake) ~= "function" then return true end
	local w, f = Eats.CanMake("water"), Eats.CanMake("food")
	if w == 0 and f == 0 then return false, "spell" end
	return true
end

-- the zone's map id (nil when the game does not say)
local function myMap()
	local ok, m = pcall(W.MyPosition)
	m = ok and W.Plain(m) or nil
	return type(m) == "number" and m or nil
end

-- the title rank 0-6 (Eats.Titles, when it is there; else 0)
local function rank()
	local fn = Eats.TitleRank
	if type(fn) ~= "function" then return 0 end
	local ok, r = pcall(fn)
	r = ok and tonumber(W.Plain(r)) or nil
	if not r then return 0 end
	return math.max(0, math.min(6, math.floor(r)))
end

local function availStock(kind)
	local v = Eats.StockField(kind)
	if type(v) ~= "number" then return v end
	local res = type(Eats.Reserved) == "function" and Eats.Reserved(kind) or 0
	return math.max(0, v - res)
end

local function readyBits(rows, kind)
	local mask, stack = 0, Eats.TUNE.stackSize or 20
	for _, row in ipairs(rows or {}) do
		local res = type(Eats.Reserved) == "function" and Eats.Reserved(kind, row.id) or 0
		if row.kind == kind and ((row.count or 0) - res) >= stack then
			local r = Eats.RankOf(row.id)
			if r then mask = mask + (2 ^ (r - 1)) end
		end
	end
	return mask
end

local function beacon(on)
	if not delivering then -- (only portals: nothing to eat or drink from her, in older versions' lists either)
		return { claim = W.RealmClaimTag and W.RealmClaimTag() or nil, on = on, faction = W.Faction(), water = 0, food = 0,
			fee = Eats.Fee(), map = myMap() or 0, rank = rank(), maxWater = 0, maxFood = 0, readyWater = 0, readyFood = 0,
			portals = Eats.PortalsReady(), portalFee = Eats.PortalFee() }
	end
	local s = Eats.Stock()
	local mw = Eats.CanMake("water")
	local mf = Eats.CanMake("food")
	return { claim = W.RealmClaimTag and W.RealmClaimTag() or nil, on = on, faction = W.Faction(), water = availStock("water"), food = availStock("food"),
		fee = Eats.Fee(), map = myMap() or 0, rank = rank(),
		maxWater = mw, maxFood = mf, readyWater = readyBits(s.rows, "water"), readyFood = readyBits(s.rows, "food"),
		portals = Eats.PortalsReady(), portalFee = Eats.PortalFee() }
end

local function noPortals()
	local fn = W.modules["Eats.Portals"] and W.Mod("Eats.Portals").reset or nil
	if type(fn) == "function" then fn() end
end

local function sendBeacon(on)
	local t = beacon(on)
	if t.faction ~= "H" and t.faction ~= "A" then return false end
	local okSend = Eats.SendBeacon(t)
	if okSend and on then lastBeaconFee, lastPortalFee = t.fee, t.portalFee end
	return okSend
end

-- once a second: the beacon when it is due (off the network it backs off to OFF_NET_RETRY s)
tick = function()
	if not Eats.Working() then return end
	if not (Eats.IsOn() and Eats.SignedUp()) then
		noPortals()
		delivering, nextAt, lastBeaconFee, paused = false, nil, nil, false
		W.Fire("EATS", "delivering")
		return
	end
	-- (2.8.2) Away: one "on 0" beacon (only when an "on 1" went out), then quiet until Away ends
	if Eats.PauseReason() then
		if not paused then
			paused = true
			if lastBeaconFee then sendBeacon(false) end
			nextAt, lastBeaconFee = nil, nil
			W.Fire("EATS", "delivering")
		end
		return
	end
	if paused then
		paused, nextAt = false, nil
		W.Fire("EATS", "delivering")
	end
	local t = clock()
	if nextAt and t < nextAt then return end
	if sendBeacon(true) then
		-- (on time: the next one a whole period after this one was due, so the rhythm does not drift by the tick)
		if nextAt and t - nextAt < EATS.BEACON_EVERY then nextAt = nextAt + EATS.BEACON_EVERY else nextAt = t + EATS.BEACON_EVERY end
		return true
	else
		nextAt = t + OFF_NET_RETRY
		return false
	end
end
Mod.tick = tick

-- Delivering ends (a click, Eats switched off): no more beacons; the "on 0" beacon tells the buyers at once
local function stop()
	if not delivering then return end
	delivering = false
	Mod.portalsChanged()
	W.Fire("EATS", "delivering")
end

-- one of the two switches moved: the buyers hear at once what is offered now, or that nothing is
function Mod.portalsChanged()
	nextAt = nil
	if Eats.Working() then
		tick()
		return
	end
	lastBeaconFee, paused = nil, false
	sendBeacon(false)
end

-- Eats.SetDelivering(on) -> true, or false and why: "off" (Eats is not on), "class", "signup" (not signed up), "combat".
-- Going off always works.
function Eats.SetDelivering(on)
	if not on then
		stop()
		return true
	end
	if delivering then return true end
	if not Eats.IsOn() then return false, "off" end
	if not Eats.IsMage() then return false, "class" end
	if not Eats.SignedUp() then return false, "signup" end
	if W.InCombat() then return false, "combat" end
	delivering, nextAt = true, nil
	tick()
	W.Fire("EATS", "delivering")
	return true
end

-- buyer: drop couriers whose last beacon is older than EATS.COURIER_TTL
local function prune()
	local t, dropped = clock(), false
	for k, c in pairs(couriers) do
		if t - c.at > EATS.COURIER_TTL then
			couriers[k] = nil
			courierCount = courierCount - 1
			dropped = true
		end
	end
	if dropped then courierCache = nil end
end

-- (2.9.24) buyer: Mages no whisper got to: key -> { n, till }. The channel carries players of other realm types, whom nothing of
-- mine reaches. A Mage whose word does not say that she plays on mine (every version before this one says nothing) is asked once,
-- by the silent question drivers get (Net.Beacons Reach), while I look at Wuber Eats; "No player named" takes her row away.
-- She may only have logged off: she is listed again by her next word after CHECK_AGAIN.
local gone = {}
local CHECK_AGAIN = { 60, 600, 1800 } -- seconds she stays off after the 1st, 2nd, 3rd (and any later) bounce
local CHECK_EVERY, CHECK_MAX = 2, 10  -- one question in this many seconds, at most so many each time Wuber Eats opens
local checkOn, checkLeft = false, 0
local askedMages = {} -- key -> clock() of that question: one a session is enough, unless she bounced
Mod.gone = gone

-- buyer: a beacon heard (Eats.Net checked it; sender as the game reported it)
local function heardBeacon(b, sender)
	local key = sender and sender.key
	if not key or key == W.Key(W.Me()) then return end
	local fac = W.Faction()
	if fac ~= "" and b.faction ~= fac then return end
	local B = W.Mod("Net.Beacons")
	local _, other = B.claimType(b.claim)
	if other then Eats.ForgetCourier(key) return end -- (2.9.24: she plays on another realm type)
	if gone[key] and b.chan ~= "WHISPER" and not B.fromMyServer(b.claim) then
		if clock() < gone[key].till then return end -- (no whisper got to her a moment ago)
	end
	if not b.on then
		if couriers[key] then
			couriers[key] = nil
			courierCount = courierCount - 1
			courierCache = nil
			W.Fire("EATS", "couriers")
		end
		return
	end
	if not couriers[key] then
		prune()
		if courierCount >= EATS.MAX_COURIERS then return end
		courierCount = courierCount + 1
	end
	-- (over the community's channel, which crosses worlds, somebody else may have this name: the rank from there counts for nothing)
	local rank = couriers[key] and couriers[key].rank or 0
	if not sender.viaComm then rank = W.CountBelieved and W.CountBelieved(key, b.rank, "E") or b.rank end
	couriers[key] = { sure = b.chan == "WHISPER" or B.fromMyServer(b.claim) or (b.claim ~= nil and W.RulesetSure() ~= nil), key = key, name = sender.name, addr = sender.addr, map = b.map, water = b.water, food = b.food,
		fee = b.fee, rank = rank, maxWater = b.maxWater, maxFood = b.maxFood, readyWater = b.readyWater, readyFood = b.readyFood,
		portals = b.portals, portalFee = b.portalFee, at = clock() }
	courierCache = nil
	if checkLeft > 0 and not checkOn and not couriers[key].sure and not askedMages[key] then
		checkOn = true
		W.After(CHECK_EVERY, function() Eats.Safe("check", Mod.checkNext) end)
	end
	W.Fire("EATS", "couriers")
end
Eats.On("E", heardBeacon)

-- (2.8.2) buyer: a Mage known to be gone (her name bounced: "No player named"): her row goes at once, not 150 s later
function Eats.ForgetCourier(key)
	if not (key and couriers[key]) then return false end
	couriers[key] = nil
	courierCount = courierCount - 1
	courierCache = nil
	W.Fire("EATS", "couriers")
	return true
end

-- the game says that nobody of this name plays, after a whisper of mine
W.On("CHAT_MSG_SYSTEM", function(text)
	local key = type(W.NotFoundKey) == "function" and W.NotFoundKey(text) or nil
	if not key or not couriers[key] then return end
	local n = (gone[key] and gone[key].n or 0) + 1
	askedMages[key] = nil
	gone[key] = { n = n, till = clock() + CHECK_AGAIN[math.min(n, #CHECK_AGAIN)] }
	Eats.ForgetCourier(key)
end)

local function checkNext()
	checkOn = false
	local why = Mod.askWhy()
	if checkLeft <= 0 or why and why ~= "minute" or not Mod.windowOpen() then return end
	local B, best = W.Mod("Net.Beacons"), nil
	prune()
	for key, c in pairs(couriers) do
		if not c.sure and not askedMages[key] and not B.gotThrough(key) and (not best or c.at > best.at or c.at == best.at and key < best.key) then best = c end
	end
	if not best then return end -- (the next Mage heard looks again: heardBeacon)
	if B.askMage(best.key, best.addr) then
		checkLeft = checkLeft - 1
		askedMages[best.key] = clock()
	end
	checkOn = true
	W.After(CHECK_EVERY, function() Eats.Safe("check", checkNext) end)
end
Mod.checkNext = checkNext
-- Wuber Eats is on my screen: its Mages are looked at
function Mod.checkMages()
	checkLeft = CHECK_MAX
	if not checkOn then Eats.Safe("check", checkNext) end
end

-- Eats.Couriers() -> the Mages heard, newest first: { { key, name, map, sameZone, water, food (count or "r"), fee, rank,
-- maxWater, maxFood, readyWater, readyFood, portals (letters), portalFee, age } }. Empty while Eats is not on. (Positions are never in a beacon: sameZone is the rough distance there is.)
function Eats.Couriers()
	if not Eats.IsOn() then return {} end
	prune()
	local t, here = clock(), myMap()
	if not courierCache or courierCacheMap ~= here then
		local out = {}
		for _, c in pairs(couriers) do
			out[#out + 1] = { key = c.key, name = c.name, map = c.map, sameZone = c.map ~= nil and c.map == here,
				water = c.water, food = c.food, fee = c.fee, rank = c.rank, maxWater = c.maxWater, maxFood = c.maxFood,
				readyWater = c.readyWater, readyFood = c.readyFood, portals = c.portals, portalFee = c.portalFee, at = c.at, age = math.max(0, t - c.at) }
		end
		table.sort(out, sortCouriers)
		courierCache, courierCacheMap = out, here
	else
		for i = 1, #courierCache do
			local row = courierCache[i]
			row.age = math.max(0, t - row.at)
		end
	end
	return courierCache
end

-- Zero-alloc count of open couriers who can bring water or food (matches Eats.OpenCouriers()).
function Eats.OpenCourierCount()
	if not Eats.IsOn() then return 0 end
	prune()
	local n = 0
	for _, c in pairs(couriers) do
		if courierOffers(c, "water") or courierOffers(c, "food") then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- (2.8.3) The ask
---------------------------------------------------------------------------

local askAt = nil      -- buyer: clock() her last ask went
local askToken = nil   -- buyer: the try that waits for her channel name (Wuber Eats opened before it was joined)
local answeredAt = nil -- Mage: clock() her beacon last answered an ask

-- nil when this player may ask now, else the first rule that says no
local function askWhy()
	if not Eats.IsOn() then return "off" end
	if Eats.Working() or Eats.IsMage() then return "mage" end -- (a Mage conjures her own)
	if W.db and W.db.eatsCard == false then return "card" end -- (no Eats card: Wuber Eats is hidden for this player)
	if W.InInstance() then return "instance" end
	local o = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	if type(o) == "table" and (o.state == "waiting" or o.state == "accepted") then return "order" end -- (her Mage is known)
	if askAt and clock() - askAt < EATS.ASK_EVERY then return "minute" end
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return "faction" end
	return nil
end
Mod.askWhy = askWhy

function Mod.windowOpen()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- Eats.AskMages() -> true when the ask went now. Called when a buyer opens Wuber Eats (UI.Eats.Card: the order screen, or
-- Ride home placing the Eats card with the window open). At most once in EATS.ASK_EVERY s; never for a Mage, in an
-- instance, with an order on the go or with the Eats card hidden. While her channel name is still being joined (the
-- window just opened) it is tried every 2 s for EATS.ASK_TRY s, as long as the window stays open.
function Eats.AskMages()
	Mod.checkMages()
	if askWhy() then return false end
	if Eats.SendAsk(W.Faction()) then
		askAt, askToken = clock(), nil
		return true
	end
	if askToken then return false end
	local token, deadline = {}, clock() + EATS.ASK_TRY
	askToken = token
	local again
	again = function()
		if askToken ~= token then return end
		if not Mod.windowOpen() or clock() >= deadline or askWhy() then
			askToken = nil
			return
		end
		if Eats.SendAsk(W.Faction()) then
			askAt, askToken = clock(), nil
			return
		end
		W.After(2, function() Eats.Safe("ask", again) end)
	end
	W.After(2, function() Eats.Safe("ask", again) end)
	return false
end

-- Mage: an ask heard on the channel. Her normal beacon goes at once (over the channel, as every minute), at most once in
-- EATS.ASK_ANSWER_GAP s; never while she is not Delivering or is paused (Away), never for the other faction.
local function heardAsk(a, sender)
	if not Eats.Working() or paused or Eats.PauseReason() or not (Eats.IsOn() and Eats.SignedUp()) then return end
	if not (sender and sender.key) or sender.key == W.Key(W.Me()) then return end
	if a.faction ~= W.Faction() then return end
	local t = clock()
	if answeredAt and t - answeredAt < EATS.ASK_ANSWER_GAP then return end
	nextAt = nil
	if tick() then answeredAt = t end
end
Mod.heardAsk = heardAsk
Eats.On("ask", heardAsk)

W.Listen("EATS", function(what)
	if what ~= "off" then return end
	-- (Eats is off now: Eats.Safe may refuse to run once the error budget is spent, so this is W.Safe)
	W.Safe("eats off", function()
		couriers, courierCount, courierCache, courierCacheMap = {}, 0, nil, nil
		if Eats.Working() then
			noPortals()
			delivering, nextAt, lastBeaconFee, paused = false, nil, nil, false
			if not Eats.broken then sendBeacon(false) end
			W.Fire("EATS", "delivering")
		end
	end)
end)

W.OnLogin(function() W.Every(1, function() Eats.Safe("beacon", tick) end) end)