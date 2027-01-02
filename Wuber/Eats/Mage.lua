-- Module: Eats.Mage
-- Purpose: The Mage's side of Wuber Eats (2.6.0) and the beacon both ways: sign-up (Mages only, by UnitClass), Delivering
--   on/off (off by default, never saved: off after every login; nothing is ever posted when it goes on), the courier
--   beacon E while Delivering is on (stock, fee in copper, zone map id, title rank 0-6), the fee (one per order, 50s by
--   default), and on the buyer's side the Mages heard (Eats.Couriers), dropped like drivers some time after their last
--   beacon. A Mage is never a driver: nothing here touches W.drivers, the driver map or a driver count.
-- API: Eats.DEFAULT_FEE, Eats.IsMage, Eats.SignedUp, Eats.SignUp, Eats.Delivering, Eats.SetDelivering, Eats.Fee,
--   Eats.SetFee, Eats.BeaconFee, Eats.Couriers, Eats.OpenCourierCount, Eats.PauseReason, Eats.CanDeliver,
--   Eats.ForgetCourier, Eats.AskMages, Eats.CourierOffers, Eats.OpenCouriers, Eats.Sitting, Eats.Low, Eats.Listening,
--   Eats.Unheard
-- (3.0.0) The buyer's list follows by itself: once a second old rows go and the screens are told (follow). A Mage who let the last ask on the
-- channel pass, or missed a beacon, is asked by whisper in the direct ask's next round (doubted): the game says when that name is not playing, and a Mage who
-- does not answer within EATS.SILENT_AFTER s leaves the list. Whoever let an order run out, or whose name bounced, stays off it for a while (held).
-- Internals: Mod.eatingNow, bagsHave, hasMana, lowHealth, lowMana, conjured, orderLive, inRaidOrInstance; delivering, nextAt, lastBeaconFee, paused, couriers, courierCount, char, myMap, rank, availStock, readyBits,
--   beacon, sendBeacon, tick, heardBeacon, drop, prune, doubted, follow, checked, held, lost, stop, askAt, askToken, due, asked, saidAt, before, justSaid, askWhy, heardAsk, remember, askDirect,
--   directTick, askers, tell, tellAskers, heardDirectAsk, answered, answerOne, ON_ITS_WAY, unheardWhy, lookHeard
-- (2.8.3) The ask: a buyer who comes to the Eats tab or presses something there, or whose window opens on it with no Mage listed (UI.Eats.Card, ASK),
-- sends one "any Mages?" (Eats.AskMages, at most once in EATS.ASK_EVERY s)
-- over the channel, and a Delivering Mage answers it with her normal beacon (heardAsk; her once-a-minute rhythm starts again
-- from it). (3.0.0) A dozen Mages who all answered every ask at once were two thirds of what a channel name carried, and then all of them
-- were quiet together until the next minute. So the EATS.ASK_TOP who have been silent there longest answer, however many deliver: the
-- first over the channel, for all to hear, the others there too when they have been silent for EATS.ASK_CALM s. Whoever of them has
-- spoken too lately for that whispers her beacon to the asker alone (answerOne).
-- The direct ask (a player's report on 2.9.5: "my mage did not appear in list", for days): the beacon went by one channel
-- name only, so a Mage who is alone on another name (a ban, a password, a full chat list), in another copy of the channel
-- (Net.Base: a relog can do that) or kicked from it was listed by nobody. Now, EATS.DIRECT_AFTER s after the first ask of this
-- opening of the window, a buyer also asks by whisper the Mages she knows (W.db.eatsMages, those not heard on the channel now) and once in
-- EATS.MATES_EVERY s her guild and group (Settings: groupShare). A Delivering Mage answers that buyer by whisper, and tells
-- her when she starts and stops for EATS.ASKER_KEEP s. No channel is joined for any of it.
-- The waits are saved, so that a /reload does not ask once more. (Tests of both: tests/eats/mage_listed_test.lua.) The truth: Eats.Unheard gives the
-- console's line while nobody can hear the Mage on the channel (off it, refused by every name, or no beacon came back).
-- Being in a copy of the channel of her own cannot be seen from here: her echo comes back there.
-- (4.2.1) The quiet listen of 2.8.3, told below, joins no channel any more (Mod.role in Net.ChannelSlots): players who only sat down to eat took places
-- there from riders and drivers. The mark at the minimap shows the Mages that were heard while Wuber was in use. How it was until then:
-- (2.8.3) The quiet listen, Eats.Listening: while the player is low (sitting down to eat or drink
-- bought food; health under half with no food, or mana under half with no drink, nothing conjured of that kind)
-- Net.ChannelSlots holds the faction's channel name as for a rider, window shut too, so the mark at the minimap can find the
-- Mages' beacons. It sends nothing. It ends LISTEN_TAIL s after the player is no longer low; it never starts in a fight, and
-- never runs in an instance or a raid, for a Mage, with an order on the go or with that mark off.
-- (2.8.2) Paused like a driver (Drive.Service's DR.AutoPauseReason): while the game marks the Mage Away, or the Mage is inside a
-- dungeon, raid or battleground (nobody can be served from there, and the game gives no zone), Delivering stays on but the
-- beacon says "on 0" (buyers drop the row at once, old versions too) and an order is answered "busy"; an order already
-- accepted goes on. The once-a-second tick sees it start and end (no event of its own), and sends "on 1" at once when it ends.
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net
-- Later: Net.Base (away, clock, fb), Net.Channels (state, clock, mayJoin), Net.ChannelSlots (shutOut), Net.Slots (refused), Net.Counts (W.CountBelieved: the rank heard), Drive.Team (DR.GroupChannel), Eats.Titles (Eats.TitleRank, looked up guarded), UI.Eats.Console, UI.Eats.Shop (the list on screen)
-- Events: listens login, On PLAYER_LOGOUT, On PLAYER_ENTERING_WORLD, UNIT_AURA, BAG_UPDATE_DELAYED, Listen EATS; fires EATS ("mage": sign-up or fee changed, "delivering", "couriers", "heard")
-- Standalone: no
-- Test: tests/eats/mage_test.lua
-- From: new in Wuber 2.6.0
--
-- Saved (account): W.db.eatsMages[key] = { name, addr, at (server time), faction, ruleset }, the Mages heard delivering, at
-- most EATS.MAGES_KEPT, NETK.SEEN_KEEP at longest.
-- Saved (this character, W.Char()): eatsCourier (signed up), eatsFee (copper, only when not the default) and eatsAsked (when she last
-- asked directly, server time: { at = the last round of whispers, GUILD, GROUP, mages = { [key] = the last whisper to her } }), and through a
-- /reload eatsOn (true: she was delivering, and goes on). Nothing else: not the stock, never a position (the beacon carries the zone's map id only).
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Mage", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net" })
if not Eats.ENABLED then return end
local EATS = Eats.EATS

Eats.DEFAULT_FEE = 5000 -- 50s (the maintainer's Q8: one fee per order)

local delivering = false -- Delivering: on (session only)
local nextAt = nil       -- GetTime() the next beacon is due
local saidAt = nil       -- GetTime() her last "I deliver" went on the channel
local lastBeaconFee = nil -- the fee carried by the last sent beacon
local paused = false     -- (2.8.2) the "on 0" beacon went out for Eats.PauseReason(); Delivering itself stays on (tick)
local tick
local tellAskers -- (below, "The direct ask")
local sent = { waitFrom = nil, waitAt = nil, offAt = nil, why = nil } -- Eats.Unheard: the first beacon with no echo yet, off the channel since
local couriers, courierCount = {}, 0 -- buyer: senderKey -> { key, name, addr, map, water, food, fee, rank, maxWater, maxFood, readyWater, readyFood, at, said (heard on the channel) }
local courierCache, courierCacheMap = nil, nil
local untold = false -- buyer: a row went while something was drawn, and the screens have not been told
local checked = {}   -- buyer: key -> clock() a listed Mage was last asked by whisper
local held = {}      -- buyer: key -> clock() until which a Mage who let an order run out, or whose name bounced, is not listed
local lost = {}      -- buyer: key -> clock() of the last word of a held Mage whose name bounced
local wanted = false -- buyer: the Mages were asked in this opening of the window, by a press or by the Ride page (the direct ask may run)
local OFF_NET_RETRY = 12 -- seconds between off-network beacon retries (avoids 1 Hz rebuild/encode churn)
local function sortCouriers(a, b)
	if a.at ~= b.at then return a.at > b.at end
	return a.key < b.key
end
-- (2.7.7) Eats.CourierOffers(c, kind) -> true when one Mage heard (an Eats.Couriers row) offers that kind ("water" | "food"):
-- ready by the stack, or (2.6.1 Mages) made to order. The one rule for "a Mage can bring it": the count, the order screen's
-- list and the mark at the minimap all ask it.
function Eats.CourierOffers(c, kind)
	if type(c) ~= "table" then return false end
	local v = kind == "water" and c.water or c.food
	if v == "r" or (tonumber(v) or 0) >= (Eats.TUNE.stackSize or 20) then return true end
	local mx = kind == "water" and c.maxWater or c.maxFood
	return Eats.RANKS and (tonumber(mx) or 0) > 0 or false
end

local function clock() return W.Num(GetTime and GetTime()) or 0 end

local BaseMod = W.Mod("Net.Base")
local function netMod(name) return W.modules[name] and W.Mod(name) or {} end -- (after an update with only a /reload a file may be missing)
local function serverClock()
	local C = netMod("Net.Channels")
	return type(C.clock) == "function" and C.clock() or BaseMod.clock()
end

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

-- (2.8.2) Eats.PauseReason() -> "instance" inside a dungeon, raid or battleground, "away" while the game marks this
-- character Away (UnitIsAFK), else nil. As a driver's automatic pause: Delivering stays on, buyers do not see her and an
-- order is answered "busy".
function Eats.PauseReason()
	if W.InInstance() then return "instance" end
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
	local all = availStock(kind) -- (what is left of all of it: an order for any water or any food names none)
	if type(all) == "number" and all < stack then return 0 end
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
	local s = Eats.Stock()
	local mw = Eats.CanMake("water")
	local mf = Eats.CanMake("food")
	return { claim = W.RealmClaimTag() or "-", on = on, faction = W.Faction(), water = availStock("water"), food = availStock("food"),
		fee = Eats.Fee(), map = myMap() or 0, rank = rank(),
		maxWater = mw, maxFood = mf, readyWater = readyBits(s.rows, "water"), readyFood = readyBits(s.rows, "food") }
end

local function sendBeacon(on)
	local t = beacon(on)
	if t.faction ~= "H" and t.faction ~= "A" then return false end
	local okSend = Eats.SendBeacon(t)
	if okSend and on then
		lastBeaconFee, saidAt = t.fee, clock()
		if not sent.waitFrom then sent.waitFrom, sent.waitAt, sent.waitOn = serverClock(), clock(), W.CHANNEL end
	end
	return okSend
end

-- once a second: the beacon when it is due (off the network it backs off to OFF_NET_RETRY s)
tick = function()
	if not delivering then return end
	if not (Eats.IsOn() and Eats.SignedUp()) then
		delivering, nextAt, lastBeaconFee, paused = false, nil, nil, false
		W.Fire("EATS", "delivering")
		return
	end
	-- (2.8.2) Away: one "on 0" beacon (only when an "on 1" went out), then quiet until Away ends
	if Eats.PauseReason() then
		if not paused then
			paused = true
			W.Log("eats.delivering", "paused-" .. tostring(Eats.PauseReason()))
			if lastBeaconFee then sendBeacon(false) end
			nextAt, lastBeaconFee = nil, nil
			tellAskers(false)
			W.Fire("EATS", "delivering")
		end
		return
	end
	if paused then
		paused, nextAt = false, nil
		W.Log("eats.delivering", "on-again")
		tellAskers(true)
		W.Fire("EATS", "delivering")
	end
	local t = clock()
	if nextAt and t < nextAt then return end
	-- (3.0.0) the channel takes no more from this player for now (six messages a minute, a rider's questions included): it goes as soon as
	-- it can, not a minute later as if it had been said
	local C = W.Mod("Net.Channels")
	if C.room and W.OnNetwork() and not C.room() then return false end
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
	W.Log("eats.delivering", "off")
	delivering, nextAt, lastBeaconFee, paused = false, nil, nil, false
	sendBeacon(false)
	tellAskers(false)
	W.Fire("EATS", "delivering")
end

-- Eats.SetDelivering(on) -> true, or false and why: "off" (Eats is not on), "class", "signup" (not signed up), "combat".
-- Going off always works.
function Eats.SetDelivering(on)
	if not on then
		local c = char()
		if c then c.eatsOn = nil end
		stop()
		return true
	end
	if delivering then return true end
	local no = not Eats.IsOn() and "off" or not Eats.IsMage() and "class" or not Eats.SignedUp() and "signup" or W.InCombat() and "combat" or nil
	if no then
		W.Log("eats.delivering", "refused-" .. no)
		return false, no
	end
	W.Log("eats.delivering", "on")
	delivering, nextAt = true, nil
	sent.waitFrom, sent.waitAt, sent.offAt, sent.why = nil, nil, nil, nil
	tick()
	if not paused then tellAskers(true) end
	W.Fire("EATS", "delivering")
	return true
end

-- buyer: one row goes (true: there was one)
local function drop(key)
	checked[key] = nil
	if not couriers[key] then return false end
	couriers[key] = nil
	courierCount = courierCount - 1
	courierCache = nil
	return true
end

-- buyer: the couriers go whose last beacon is older than EATS.COURIER_TTL (EATS.HEARD_LATELY while nobody asks after those who miss one),
-- and those who left a whisper of ours without an answer
local function prune()
	local t, most = clock(), wanted and EATS.COURIER_TTL or EATS.HEARD_LATELY
	for k, c in pairs(couriers) do
		local asked = checked[k]
		if t - c.at > most or asked and asked > c.at and t - asked >= EATS.SILENT_AFTER then
			W.Log("eats.mage-off", asked and asked > c.at and "did-not-answer" or "not-heard-for-too-long", k)
			drop(k)
			untold = true
		end
	end
end

-- buyer, once a second: a row that is too old goes without anybody asking for the list, and the screens hear of it
local function follow()
	if courierCount > 0 then prune() end
	if not untold then return end
	untold = false
	W.Fire("EATS", "couriers")
end

-- buyer: the Mages this client knows (saved), newest kept
local function remember(key, sender)
	if type(W.db) ~= "table" then return end
	if type(W.db.eatsMages) ~= "table" then W.db.eatsMages = {} end
	local list, t = W.db.eatsMages, serverClock()
	local e = type(list[key]) == "table" and list[key] or {}
	list[key] = e
	e.name, e.addr, e.at, e.faction, e.ruleset = sender.name, sender.addr, t, W.Faction(), W.Ruleset()
	local n, oldKey = 0, nil
	for k, m in pairs(list) do
		local at = type(m) == "table" and tonumber(m.at) or nil
		if not at or t - at > BaseMod.NETK.SEEN_KEEP then
			list[k] = nil
		else
			n = n + 1
			if not oldKey or at < list[oldKey].at or (at == list[oldKey].at and k < oldKey) then oldKey = k end
		end
	end
	if n > EATS.MAGES_KEPT and oldKey ~= key then list[oldKey] = nil end
end

-- buyer: a beacon heard (Eats.Net checked it; sender as the game reported it)
local strangers = {} -- key -> true: a listed Mage whose word does not say that she plays on my realm type; false: asked (askDirect)
local function heardBeacon(b, sender)
	local key = sender and sender.key
	if not key or key == W.Key(W.Me()) then return end
	local fac = W.Faction()
	if fac ~= "" and b.faction ~= fac then return end -- (the other side's Mages: heard all the time, never of use)
	-- sure: she has said that she plays where I do. The channel is heard on several servers, and each may have one of this name: what does
	-- not say as much then is no word of hers
	local listed, near = couriers[key], b.claim and b.claim ~= "-" and not sender.viaComm and (W.RulesetSure() or W.Mod("Net.Beacons").fromMyServer(b.claim))
	local sure = listed ~= nil and listed.sure
	if select(2, W.Mod("Net.Beacons").claimType(b.claim)) then -- (2.9.24: she plays on another realm type, where no whisper of mine gets)
		if strangers[key] ~= nil and not sure and drop(key) then W.Fire("EATS", "couriers") end
		return
	end
	if sure and not near and b.chan ~= "WHISPER" then return end
	if not b.on then
		if couriers[key] then W.Log("eats.mage-off", "says-she-stopped", key) end
		held[key], lost[key] = nil, nil -- (she stopped herself: when she starts again she is there)
		if drop(key) then W.Fire("EATS", "couriers") end
		return
	end
	-- (3.0.0) her name bounced: a word by whisper, or the first after a silence, is of somebody who is there again. Who speaks on as if
	-- nothing had happened never left: no whisper gets there (as with drivers of another server: Net.Beacons, Reach), so no order does either
	if lost[key] and (b.chan == "WHISPER" or clock() - lost[key] > EATS.MISSED_AFTER) then held[key], lost[key] = nil, nil end
	if held[key] then
		if clock() < held[key] then
			if lost[key] then lost[key] = clock() end
			W.LogState("eats.mage-left-out", lost[key] and "whispers-to-them-bounce" or "did-not-answer-a-while-ago", key, nil, "mage:" .. key)
			return
		end
		held[key], lost[key] = nil, nil
	end
	if not couriers[key] then
		prune()
		if courierCount >= EATS.MAX_COURIERS then return W.LogState("eats.mage-left-out", "list-is-full", key, nil, "mage:" .. key) end
		W.LogState("eats.mage-left-out", false, nil, nil, "mage:" .. key)
		W.Log("eats.mage-on", b.chan == "WHISPER" and "answered-by-whisper" or "heard-on-" .. tostring(b.chan or "channel"):lower(), key)
		courierCount = courierCount + 1
	end
	local said = b.chan == "WHISPER" and couriers[key] and couriers[key].said or nil
	if b.chan ~= "WHISPER" then said = clock() end
	-- (over the community's channel, which crosses worlds, somebody else may have this name: the rank from there counts for nothing)
	local rank = couriers[key] and couriers[key].rank or 0
	if not sender.viaComm then rank = W.CountBelieved and W.CountBelieved(key, b.rank, "E") or b.rank end
	couriers[key] = { key = key, name = sender.name, addr = sender.addr, map = b.map, water = b.water, food = b.food,
		fee = b.fee, rank = rank, maxWater = b.maxWater, maxFood = b.maxFood, readyWater = b.readyWater, readyFood = b.readyFood,
		at = clock(), said = said, direct = b.chan == "WHISPER", comm = sender.viaComm == true, sure = sure or near and true or false }
	courierCache = nil
	-- (2.9.24: every version before says nothing of it; she is whispered once, and "No player named" takes her row away: Mod.bounced)
	if b.chan == "WHISPER" or b.claim and (b.claim == "-" or W.RulesetSure() or W.Mod("Net.Beacons").fromMyServer(b.claim)) then strangers[key] = nil
	elseif strangers[key] == nil then strangers[key] = true end
	-- (the community's channel spans the worlds: a name heard there may be another world's, and a whisper would reach a stranger)
	if not sender.viaComm then remember(key, sender) end
	W.Fire("EATS", "couriers")
end
Eats.On("E", heardBeacon)

-- (2.8.2) buyer: a Mage known to be gone: her row goes at once, not 150 s later. Her next beacon lists her again; secs (3.0.0): not before
-- that many seconds are over (0: at once), unless she stops and starts by herself
function Eats.ForgetCourier(key, secs)
	if not key then return false end
	if secs then held[key], lost[key] = secs > 0 and clock() + secs or nil, nil end
	if not drop(key) then return false end
	W.Log("eats.mage-off", secs == 0 and "asked-again" or secs and "did-not-answer" or "gone-or-busy", key)
	W.Fire("EATS", "couriers")
	return true
end

-- (3.0.0) buyer: a listed Mage's name bounced ("No player named"): off the list, and see heardBeacon for the way back
function Mod.bounced(key)
	local c = couriers[key]
	if not c then return end
	local at = c.at
	Eats.ForgetCourier(key, EATS.UNANSWERED_KEEP)
	strangers[key] = nil -- (heard again later: asked again)
	lost[key] = at
end

-- Eats.Couriers() -> the Mages heard, newest first: { { key, name, map, sameZone, water, food (count or "r"), fee, rank,
-- maxWater, maxFood, readyWater, readyFood, age, comm (heard over the community's channel) } }. Empty while Eats is not on. (Positions are never in a beacon: sameZone is the rough distance there is.)
function Eats.Couriers()
	if not Eats.IsOn() then return {} end
	prune()
	local t, here = clock(), myMap()
	if not courierCache or courierCacheMap ~= here then
		local out = {}
		for _, c in pairs(couriers) do
			out[#out + 1] = { key = c.key, name = c.name, map = c.map, sameZone = c.map ~= nil and c.map == here,
				water = c.water, food = c.food, fee = c.fee, rank = c.rank, maxWater = c.maxWater, maxFood = c.maxFood,
				readyWater = c.readyWater, readyFood = c.readyFood, comm = c.comm, at = c.at, age = math.max(0, t - c.at) }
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

-- Eats.OpenCouriers() -> the Mages open for Wuber Eats who can bring this player something (the "%d Mages delivering" count)
function Eats.OpenCouriers()
	local out = {}
	for _, c in ipairs(Eats.Couriers()) do
		if Eats.CourierOffers(c, "water") or Eats.CourierOffers(c, "food") then out[#out + 1] = c end
	end
	return out
end

-- Zero-alloc count of open couriers who can bring water or food (matches Eats.OpenCouriers()).
function Eats.OpenCourierCount()
	if not Eats.IsOn() then return 0 end
	prune()
	local n = 0
	for _, c in pairs(couriers) do
		if Eats.CourierOffers(c, "water") or Eats.CourierOffers(c, "food") then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- (2.8.3) The ask
---------------------------------------------------------------------------

local askAt = nil      -- buyer: clock() her last ask went
local askToken = nil   -- buyer: the try that waits for her channel name (asked before it was joined)
local due = {}         -- buyer: the listed Mages who should answer that ask: key -> true

local wantedAt = nil   -- buyer: clock() when the Mages were asked in this opening of the window (wanted)

-- buyer: when she last asked directly (saved with the character, see the top), or nil
local function askedTimes()
	local c = char()
	if not c then return nil end
	if type(c.eatsAsked) ~= "table" then c.eatsAsked = {} end
	if type(c.eatsAsked.mages) ~= "table" then c.eatsAsked.mages = {} end
	return c.eatsAsked
end

-- is `at` (server time) less than `every` seconds ago? (a time ahead of the clock is broken: it holds nobody back)
local function lately(at, every)
	local gone = serverClock() - (tonumber(at) or -math.huge)
	return gone >= 0 and gone < every
end

-- nil when this player may ask now, else the first rule that says no (direct: the channel ask's minute does not count)
local function askWhy(direct)
	if not Eats.IsOn() then return "off" end
	if delivering or Eats.IsMage() then return "mage" end -- (a Mage conjures her own)
	if W.db and W.db.eatsCard == false then return "card" end -- (no Eats card: Wuber Eats is hidden for this player)
	if W.InInstance() then return "instance" end
	local o = type(Eats.MyOrder) == "function" and Eats.MyOrder() or nil
	if type(o) == "table" and (o.state == "waiting" or o.state == "accepted") then return "order" end -- (her Mage is known)
	if not direct and askAt and clock() - askAt < EATS.ASK_EVERY then return "minute" end
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return "faction" end
	return nil
end
Mod.askWhy = askWhy

local function windowOpen()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- How many of the Mages heard on the channel come before this one at an ask: those silent for longer. Two who spoke in the same moment
-- (within EATS.ASK_TIE s: each hears the other a little later than herself) go by name, or they would speak together ever after. One
-- who missed a beacon does not count. key, at: whose turn it is, and when her last word went out.
local function before(key, at)
	local t, n = clock(), 0
	for k, c in pairs(couriers) do
		if k ~= key and c.said and not c.comm and t - c.said <= EATS.MISSED_AFTER then
			if c.said < at - EATS.ASK_TIE or c.said <= at + EATS.ASK_TIE and k < key then n = n + 1 end
		end
	end
	return n
end

-- Mage: whether another Mage's word went over the channel a moment ago (EATS.ASK_HUSH): whoever listens has just heard one
local function justSaid()
	local t = clock()
	for _, c in pairs(couriers) do
		if c.said and not c.comm and t - c.said < EATS.ASK_HUSH then return true end
	end
	return false
end

-- buyer: the ask went over the channel now
local function asked()
	askAt, askToken, due = clock(), nil, {}
	for k, c in pairs(couriers) do
		if c.said and not c.comm and before(k, c.said) < EATS.ASK_TOP then due[k] = true end
	end
end

-- Eats.AskMages() -> true when the ask went now. Called by UI.Eats.Card: at a press on something of Wuber Eats, the
-- tab too, and for a window that opens on the Eats tab while no Mage is listed. The direct ask follows either (directTick). At most once in EATS.ASK_EVERY s; never for a Mage, in an
-- instance, with an order on the go or with the Eats card hidden. While her channel name is still being joined (the
-- window just opened) it is tried every 2 s for EATS.ASK_TRY s, as long as the window stays open.
function Eats.AskMages()
	if not wanted and not askWhy(true) then wanted, wantedAt = true, clock() end
	local no = askWhy()
	W.LogState("eats.ask-mages", no and "not-asked-" .. no or "asked", nil, nil, "eats-ask")
	if no then return false end
	if Eats.SendAsk(W.Faction()) then
		asked()
		return true
	end
	if askToken then return false end
	local token, deadline = {}, clock() + EATS.ASK_TRY
	askToken = token
	local again
	again = function()
		if askToken ~= token then return end
		if not windowOpen() or clock() >= deadline or askWhy() then
			askToken = nil
			return
		end
		if Eats.SendAsk(W.Faction()) then return asked() end
		W.After(2, function() Eats.Safe("ask", again) end)
	end
	W.After(2, function() Eats.Safe("ask", again) end)
	return false
end

---------------------------------------------------------------------------
-- The direct ask: known Mages by whisper, the guild and the group
---------------------------------------------------------------------------

local function inGuild()
	local fn = rawget(_G, "IsInGuild")
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and W.Plain(yes) == true
end

-- buyer: one ask on route's chat, once in EATS.MATES_EVERY s
local function askMates(route, chan)
	local asked = askedTimes()
	if not chan or not asked or lately(asked[route], EATS.MATES_EVERY) then return end
	asked[route] = serverClock() -- (a send the outbox refused is not tried again every second)
	Eats.SendAsk(W.Faction(), nil, chan)
end

-- buyer: is it time to ask this listed Mage whether she is still there? A row heard by whisper before it runs out: nothing else renews it. One
-- heard on the channel when she missed a beacon, or was one of those who answer the last ask there (due) and did not (an older version
-- does not when she had just said it before the ask: EATS.ASK_ANSWER_GAP)
local function doubted(key, c)
	local t = clock()
	if c.comm or checked[key] and checked[key] > c.at then return false end
	if c.direct then return t - c.at >= EATS.DIRECT_EVERY end
	return t - c.at >= EATS.MISSED_AFTER or askAt ~= nil and t - askAt >= EATS.DIRECT_AFTER and due[key] == true and c.at < askAt - EATS.ASK_ANSWER_GAP
end

-- buyer: one round of whispers to the Mages she lists and doubts, then to those she knows and does not hear on the channel now, the newest first
local function askDirect()
	local t, list, out, asked = clock(), W.db and W.db.eatsMages, {}, askedTimes()
	if type(list) ~= "table" or not asked or lately(asked.at, EATS.DIRECT_EVERY) then return end
	prune()
	for key, at in pairs(asked.mages) do if not lately(at, EATS.MATES_EVERY) then asked.mages[key] = nil end end
	for key, c in pairs(couriers) do
		local doubt = doubted(key, c)
		if c.addr and (doubt or strangers[key] and not c.comm) then out[#out + 1] = { key = key, addr = c.addr, at = c.at, listed = true, doubt = doubt } end
	end
	for key, m in pairs(list) do
		-- (a Mage who did not answer is asked again only after EATS.MATES_EVERY s: she tells who asked her when she starts, for longer than that)
		local need = not couriers[key] and not asked.mages[key] and not (held[key] and t < held[key])
		if need and type(m) == "table" and m.addr and m.faction == W.Faction() and (not m.ruleset or m.ruleset == W.Ruleset())
			and serverClock() - (tonumber(m.at) or 0) <= BaseMod.NETK.SEEN_KEEP and not BaseMod.away(key, BaseMod.now()) then
			out[#out + 1] = { key = key, addr = m.addr, at = m.at }
		end
	end
	if #out == 0 then return end
	table.sort(out, function(a, b)
		if a.listed ~= b.listed then return a.listed == true end
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	asked.at = serverClock()
	for i = 1, math.min(#out, EATS.DIRECT_MAX) do
		if not out[i].listed then asked.mages[out[i].key] = asked.at end -- (a listed one who does not answer is asked once more when she has gone)
		if Eats.SendAsk(W.Faction(), out[i].addr) and out[i].listed then
			strangers[out[i].key] = false
			if out[i].doubt then checked[out[i].key] = t end -- (one who still speaks need not answer: older versions do not)
		end
	end
end

-- once a second, while the window in which the Mages were asked is still open
local function directTick()
	if not wanted then return end
	if not windowOpen() then
		wanted, wantedAt = false, nil
		return
	end
	if clock() - wantedAt < EATS.DIRECT_AFTER or W.InCombat() or W.net.cantSend or askWhy(true) then return end
	askDirect()
	if W.db.groupShare == false then return end
	askMates("GUILD", inGuild() and "GUILD" or nil)
	local DR = W.Drive
	askMates("GROUP", type(DR) == "table" and type(DR.GroupChannel) == "function" and DR.GroupChannel() or nil)
end

-- Mage: the players who asked her directly: key -> { addr, at, told (clock() of the last whispered beacon), on }
local askers = {}
local tells = {} -- clock() of each whispered beacon in the last 60 s

-- one whispered beacon to one asker; "on 0" only to a player who was told "on 1"
local function tell(a, on)
	local t = clock()
	if not on and not a.on then return end
	for i = #tells, 1, -1 do if t - tells[i] >= 60 then table.remove(tells, i) end end
	if on and #tells >= EATS.ANSWERS_PER_MIN then return end
	local b = beacon(on)
	if b.faction ~= "H" and b.faction ~= "A" then return end
	if Eats.SendBeacon(b, a.addr) then
		tells[#tells + 1] = t
		a.told, a.on = t, on
	end
end

tellAskers = function(on)
	for key, a in pairs(askers) do
		if clock() - a.at > EATS.ASKER_KEEP then askers[key] = nil else tell(a, on) end
	end
end

local function heardDirectAsk(sender)
	local t, n, oldKey = clock(), 0, nil
	local a = askers[sender.key]
	if not a then
		for key, e in pairs(askers) do
			if t - e.at > EATS.ASKER_KEEP then
				askers[key] = nil
			else
				n = n + 1
				if not oldKey or e.at < askers[oldKey].at then oldKey = key end
			end
		end
		if n >= EATS.ASKERS_MAX then askers[oldKey] = nil end
		a = {}
		askers[sender.key] = a
	end
	a.addr, a.at = sender.addr, t
	if not delivering or paused or Eats.PauseReason() then -- (told when she starts: tellAskers)
		W.Log("eats.asked-me", delivering and "but-i-am-paused" or "but-i-am-not-delivering", sender.key)
		return
	end
	if a.on and a.told and t - a.told < EATS.ASK_ANSWER_GAP then return end
	tell(a, true)
end

---------------------------------------------------------------------------
-- Whether anybody can hear the Mage on the channel
---------------------------------------------------------------------------

local OFF_WAIT, ECHO_WAIT = 20, 20 -- s off the channel, s without her beacon coming back, before the console says so

local function unheardWhy()
	if not delivering or paused then return nil end
	if W.net.cantSend then return "account" end
	local t, C = clock(), netMod("Net.Channels")
	if not W.OnNetwork() then
		sent.offAt = sent.offAt or t
		if t - sent.offAt < OFF_WAIT then return sent.why end
		if type(C.mayJoin) == "function" and not C.mayJoin() then return "full" end
		local CS = netMod("Net.ChannelSlots")
		return CS.shutOut and CS.shutOut() and "refused" or "off" -- (3.0.0: no name is left to try; 4.2.1: only for the log and the bug report, Eats.Unheard)
	end
	sent.offAt = nil
	if sent.waitOn ~= W.CHANNEL then sent.waitFrom, sent.waitAt = nil, nil end -- (she moved: her next beacon tells)
	if not sent.waitFrom then return nil end
	local back
	if W.CHANNEL_CYCLE_ON and type(C.state) == "function" then
		back = (tonumber(C.state().echoed[W.CHANNEL:lower()]) or -1) >= sent.waitFrom
	else
		back = (BaseMod.fb.echoAt or -1) >= sent.waitAt
	end
	if back then
		sent.waitFrom, sent.waitAt = nil, nil -- (the next beacon is looked for afresh)
		return nil
	end
	return t - sent.waitAt >= ECHO_WAIT and "off" or sent.why
end

local function lookHeard()
	local why = unheardWhy()
	if why == sent.why then return end
	sent.why = why
	W.Log("eats.riders-hear-me", why and "no-" .. why or "yes")
	W.Fire("EATS", "heard")
end

-- Eats.Unheard() -> the line that says why nobody hears this Delivering Mage on the channel (words and why), or nil. (4.2.1) Where the game refuses
-- Wuber's channel names there are no words, only the why: the old line told the Mage to log out, and that mends nothing. Buyers still find the Mage by
-- whisper, and Wuber keeps trying.
function Eats.Unheard()
	local why = delivering and not paused and sent.why or nil
	if why == "account" then return W.L["This account can't send addon messages: listening only."], why end -- drawn by the console's status T.Para line (wraps; the console grows)
	if why == "full" then return W.L["Too many chat channels for Wuber. Leave one: type /leave and its number."], why end -- drawn by the console's status T.Para line (wraps; the console grows)
	-- (4.2.1: the channel was refused, now or since the Mage has been off it: no words)
	local refused = netMod("Net.Slots").refused
	if why == "refused" or why == "off" and not W.OnNetwork() and refused and refused() then return nil, why end
	if why then return W.L["Wuber isn't on its channel. It keeps trying; whispers still work."], why end -- drawn by the console's status T.Para line (wraps; the console grows)
	return nil
end

-- Mage: her beacon to one player who asked on the channel, by whisper, at most once in EATS.ASK_ANSWER_GAP s. (That player is not told
-- when she stops, as one who asked her directly is: the channel says it.)
local answered = {} -- key -> clock()
local ON_ITS_WAY = 0.5 -- s: her word on the channel left this lately: whoever asks there now hears it
local function answerOne(sender)
	local t = clock()
	for k, at in pairs(answered) do if t - at >= EATS.ASK_ANSWER_GAP then answered[k] = nil end end
	if answered[sender.key] then return end
	answered[sender.key] = t
	tell({ addr = sender.addr }, true)
end

-- Mage: an ask heard on the channel. The EATS.ASK_TOP who have been silent there longest answer at once with their normal beacon, as every
-- minute: the first over the channel when her last word there is EATS.ASK_ANSWER_GAP s old, the others when theirs is EATS.ASK_CALM s old,
-- and none right after another Mage's (justSaid); else to the asker alone (never one of the community's channel: that name may be a
-- stranger's here). Never while she is not Delivering or is paused (Away), never for the other faction. An ask by whisper, guild or group
-- is answered to that player alone (heardDirectAsk).
local function heardAsk(a, sender)
	if sender and sender.key and sender.addr and sender.chan and sender.chan ~= "CHANNEL" then
		if sender.key ~= W.Key(W.Me()) and a.faction == W.Faction() and Eats.IsOn() and Eats.SignedUp() then heardDirectAsk(sender) end
		return
	end
	if not delivering or paused or Eats.PauseReason() or not (Eats.IsOn() and Eats.SignedUp()) then return end
	if not (sender and sender.key) or sender.key == W.Key(W.Me()) then return end
	if a.faction ~= W.Faction() then return end
	if saidAt and clock() - saidAt < ON_ITS_WAY then return end
	local turn = saidAt and before(W.Key(W.Me()), saidAt) or 0
	if turn >= EATS.ASK_TOP then return end
	if not justSaid() and (not saidAt or clock() - saidAt >= (turn == 0 and EATS.ASK_ANSWER_GAP or EATS.ASK_CALM)) then
		nextAt = nil
		if tick() then return end
	end
	if sender.addr and not sender.viaComm then answerOne(sender) end
end
Mod.heardAsk = heardAsk
Eats.On("ask", heardAsk)

---------------------------------------------------------------------------
-- (2.8.3) The quiet listen
---------------------------------------------------------------------------

local LISTEN_TAIL = 30    -- seconds the quiet listen goes on after the player is no longer low (a health bar near half does
                          -- not join, leave and join the channel name again)
local LISTEN_LOOK = 1     -- seconds one answer of Eats.Listening is kept (Net.ChannelSlots asks it often)
local BAGS_KEEP = 10      -- seconds a look at the bags for food and drink is kept (a bag change clears it)
local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true, HUNTER = true }

-- sitting: eating or drinking now; conj: conjured food and water in the bags, bags: anything to eat or drink in them (both read
-- when first asked for after a bag change)
local low = { sitting = false, listening = false, listenAt = nil, lowAt = nil, conj = nil, bags = nil, bagsAt = nil }

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	return nil
end
local function num(v)
	v = W.Plain(v)
	return type(v) == "number" and v or nil
end

-- the game's own names of the Food and Drink buffs (the buff of bread from a vendor, spell 433, and of water, 430;
-- UNVERIFIED ids), English when the game does not say
local function buffNames()
	local cs = rawget(_G, "C_Spell")
	local get = type(cs) == "table" and cs.GetSpellName or nil
	local f, d = W.Plain(call(get, 433)), W.Plain(call(get, 430))
	return (type(f) == "string" and f ~= "") and f or "Food", (type(d) == "string" and d ~= "") and d or "Drink"
end

-- sitting with the Food buff, the Drink buff (a missing or secret answer: no)
function Mod.eatingNow()
	local ua = rawget(_G, "C_UnitAuras")
	local get = type(ua) == "table" and ua.GetBuffDataByIndex or nil
	if type(get) ~= "function" then return false, false end
	local food, drink = buffNames()
	local f, d = false, false
	for i = 1, 40 do
		local a = W.Plain(call(get, "player", i))
		if type(a) ~= "table" then break end
		local n = W.Plain(a.name)
		if n == food then f = true elseif n == drink then d = true end
	end
	return f, d
end

-- anything to eat, anything to drink in the bags (an item whose use spell is Food or Drink); nil, nil when the game cannot say
function Mod.bagsHave()
	local cc, ci = rawget(_G, "C_Container"), rawget(_G, "C_Item")
	local slots = type(cc) == "table" and cc.GetContainerNumSlots or nil
	local idAt = type(cc) == "table" and cc.GetContainerItemID or nil
	local spell = type(ci) == "table" and ci.GetItemSpell or nil
	if type(slots) ~= "function" or type(idAt) ~= "function" or type(spell) ~= "function" then return nil, nil end
	local food, drink = buffNames()
	local f, d = false, false
	for bag = 0, 4 do
		for slot = 1, num(call(slots, bag)) or 0 do
			local id = num(call(idAt, bag, slot))
			if id then
				local n = W.Plain(call(spell, id))
				if n == food then f = true elseif n == drink then d = true end
			end
		end
	end
	return f, d
end

function Mod.hasMana()
	local _, cls = call(UnitClass, "player")
	return MANA[W.Plain(cls)] == true
end

local function share(cur, max)
	cur, max = num(cur), num(max)
	if not (cur and max and max > 0) then return nil end
	return cur / max
end
function Mod.lowHealth()
	local s = share(call(rawget(_G, "UnitHealth"), "player"), call(rawget(_G, "UnitHealthMax"), "player"))
	return s ~= nil and s < 0.5
end
function Mod.lowMana()
	local s = share(call(rawget(_G, "UnitPower"), "player", 0), call(rawget(_G, "UnitPowerMax"), "player", 0))
	return s ~= nil and s < 0.5
end

-- conjured food and water in the bags now
function Mod.conjured()
	local s = Eats.Stock()
	return { water = tonumber(s.water) or 0, food = tonumber(s.food) or 0 }
end

-- an order of this player's is on the go (Eats.Order loads after this file)
function Mod.orderLive()
	local o = type(Eats.MyOrder) == "function" and call(Eats.MyOrder) or nil
	return type(o) == "table" and (o.state == "waiting" or o.state == "accepted")
end

function Mod.inRaidOrInstance()
	if W.InInstance() then return true end
	return W.Plain(call(rawget(_G, "IsInRaid"))) == true
end

-- food, drink in the bags (Mod.bagsHave), kept BAGS_KEEP s: the quiet listen asks it only while health or mana is low
local function bagsKept()
	local t = clock()
	if not low.bags or not low.bagsAt or t - low.bagsAt >= BAGS_KEEP then
		local f, d = Mod.bagsHave()
		low.bags, low.bagsAt = { f, d }, t
	end
	return low.bags[1], low.bags[2]
end

-- Eats.Sitting() -> true while the player sits and eats or drinks, as the game last said it (UNIT_AURA)
function Eats.Sitting() return low.sitting end

-- Eats.Low() -> true while the player is low the way the food and water cards read it, whether or not a Mage is known:
-- sitting down to eat or drink (the Food or Drink buff), or health under half with no food in the bags and nothing
-- conjured to eat, or (the classes with mana) mana under half with no drink and nothing conjured to drink.
function Eats.Low()
	if low.sitting then return true end
	low.conj = low.conj or Mod.conjured()
	local have = low.conj
	if have.food <= 0 and Mod.lowHealth() then
		local f = bagsKept()
		if f == false then return true end
	end
	if have.water <= 0 and Mod.hasMana() and Mod.lowMana() then
		local _, d = bagsKept()
		if d == false then return true end
	end
	return false
end

-- Eats.Listening() -> true while the player is low and could use a Mage. last: the answer as it was last given, no new look.
-- (4.2.1) Nothing is joined for it any more, and nothing is sent: see the top of this file.
function Eats.Listening(last)
	local t = clock()
	if last or low.listenAt and t >= low.listenAt and t - low.listenAt < LISTEN_LOOK then return low.listening end
	low.listenAt = t
	local on = false
	if W.db and W.db.eatsMark ~= false and Eats.IsOn() and call(Eats.IsMage) ~= true
		and not Mod.inRaidOrInstance() and not Mod.orderLive()
		and W.Plain(call(rawget(_G, "UnitIsDeadOrGhost"), "player")) ~= true then
		-- (never starts in a fight; one that is on already goes on)
		if (low.listening or not W.InCombat()) and Eats.Low() then low.lowAt = t end
		on = low.lowAt ~= nil and t >= low.lowAt and t - low.lowAt <= LISTEN_TAIL
	end
	if not on then low.lowAt = nil end
	low.listening = on
	return on
end

local function noteSitting()
	local f, d = Mod.eatingNow()
	low.sitting = f or d
end
W.On("UNIT_AURA", function(unit) if W.Plain(unit) == "player" then Eats.Safe("listen-aura", noteSitting) end end)
W.On("BAG_UPDATE_DELAYED", function() low.conj, low.bags, low.bagsAt = nil, nil, nil end)

W.Listen("EATS", function(what)
	if what ~= "off" then return end
	-- (Eats is off now: Eats.Safe may refuse to run once the error budget is spent, so this is W.Safe)
	W.Safe("eats off", function()
		couriers, courierCount, courierCache, courierCacheMap = {}, 0, nil, nil
		checked, held, lost, untold = {}, {}, {}, false
		if delivering then
			delivering, nextAt, lastBeaconFee, paused = false, nil, nil, false
			if not Eats.broken then
				sendBeacon(false)
				tellAskers(false)
			end
			W.Fire("EATS", "delivering")
		end
	end)
end)

-- (3.0.0) Delivering goes on after a /reload (in a fight: after it); a new login begins with it off. When it cannot go on, one line in her chat says so
local RESUME = 3 -- s: her bags, her class and the channels are known by then
local function resume()
	local c = char()
	if not (c and c.eatsOn) then return end
	if W.InCombat() then W.AfterCombat(resume) return end
	c.eatsOn = nil
	if not delivering and not Eats.SetDelivering(true) then W.Print(W.L["Delivering: off"]) end
end
W.On("PLAYER_LOGOUT", function()
	local c = char()
	if c then c.eatsOn = delivering or c.eatsOn end -- (reloaded again before it went on: it still does)
end)
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	local c = (isInitialLogin or isReloadingUi) and char() or nil
	if not (c and c.eatsOn) then return end
	if isReloadingUi then W.After(RESUME, function() W.Safe("eats goes on", resume) end) else c.eatsOn = nil end
end)

W.OnLogin(function()
	W.Every(1, function()
		Eats.Safe("beacon", tick)
		if delivering or sent.why then Eats.Safe("heard", lookHeard) end
		if wanted then Eats.Safe("direct ask", directTick) end
		if courierCount > 0 or untold then Eats.Safe("follow", follow) end
	end)
end)