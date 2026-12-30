-- Module: Net.Clickers
-- Purpose: a driver whose crew is short asks for clickers, and any player can say "I can click" (kind H, as 2.5 to 2.9 speak it: old and
--   new versions find each other). Never a driver: nothing here writes W.drivers, the rider's list, the map, a count or a ride record.
-- API: W.Clickers (Built, CanDrive, CanAsk, Ask, Asking, Missing, MinutesLeft, List, Offer, Offered, Offers, DropOffer, CanAvail,
--   Available, IsAvailable, AvailLeft, AvailList, Holds, Here, LIMITS)
-- Internals: CL, BUILD_ON, ask, avail, asks, avails, offers, offerHeard, offeredAt, lastSendAt, endPending,
--   availEnd, driver, short, askState, availState, place, splitWire, readSplit, due, sendAsk, flushEnd, sendEnd, finish,
--   finishAvail, trySend, trySendAvail, ignored, newBoard, put, dropRow, pruneRows, heardPlace, placeLabel, heardAsk, heardAvail, heard, tick
-- Uses: Net.Base, Net.Transport
-- Later: Drive.Service, Drive.Queue, Drive.Net (DR.CrewShort, DR.CrewHere, DR.Busy, DR.NetBeacon at run time), Net.ChannelSlots (asks Holds)
-- Events: listens login; fires CLICKERS
-- Standalone: no
-- Test: tests/v3_find_clickers/core_test.lua
-- From: new in Wuber 2.5.0
--
-- The build switch BUILD_ON (below) turns the whole feature off for a hotfix: no message kind is registered, no clock runs, no button shows.
--
-- Kind H (a channel kind; an offer comes by whisper from the player who offers):
--   ask   H~1~A~<place <=32>~<mapID>~<need 1-2>~<faction H|A>~<minutes left 1-30>~<split>   (channel, <= 60 bytes)
--         split (2.6.0, last field): the driver's suggested split, "e" (equal shares) or "c<0-100>" (Warlocks share that percent by
--         summons, clickers the rest by clicks: Drive.Cut's rule). Always "suggested": Wuber never moves gold.
--   end   H~1~E~<faction>                                                             (channel: the ask is over)
--   offer H~1~O~<faction>                                                             (whisper, clicker -> driver)
--   avail H~1~V~<place <=32>~<mapID>~<faction>                                         (channel: "I can click", 2.5.3)
--   gone  H~1~W~<faction>                                                             (channel: no longer available)
-- The ask: only for the captain, in sell mode, while the crew is short, no ride is going on, nothing is beaconed (DR.NetBeacon() nil) and
-- the send queue is empty (W.QueueLength() 0), so an H never replaces, reorders or delays anything of a summon. Sent on the tick, then
-- every 5 minutes, at most 6 sends, never more than one a minute. It ends when enough clickers are here, with the switch, or after 30
-- minutes; an end message follows when one ask went out. In memory only (a /reload ends it).
-- What is heard (session, 20 rows at most each, a row goes 6 minutes after its last message) is counted per sender (the event's sender,
-- never a name in the payload), at most one a minute; the other faction, hidden and blocked senders are dropped, also when they were
-- hidden or blocked since. The place shown is one Wuber or the game knows (heardPlace), in the reader's language, else "Unknown".
-- Offer: W.Clickers.Offer(key) from a click: one whisper, at most one a minute per driver. The driver keeps at most 10 offers while
-- asking; inviting one is the driver's own click (UI.Driver.FindClickers).
-- "I can click": W.Clickers.Available(true) from a click, any class, not in a crew and not in a group with a Warlock. The same limits as
-- the ask; it ends with the switch, on joining a crew or a group with a Warlock, and a W follows when one V went out.
-- (3.0.0) No tab and no setting: who presses neither button sends nothing. The channel is kept while one of the two is on (Holds), also
-- with the window shut, as an open driver of 2.9 kept it.

local _, W = ...
local Mod = W.Module("Net.Clickers", { "Net.Base", "Net.Transport" })
local BaseMod = W.Mod("Net.Base")
local clamp, myKey, netInt, now = BaseMod.clamp, BaseMod.myKey, BaseMod.netInt, BaseMod.now
local str = W.Str

-- The hotfix switch: false turns "Clickers wanted" off entirely (one line).
local BUILD_ON = true

local CL = {
	LIFE = 1800,        -- an ask lasts 30 minutes
	EVERY = 300,        -- sent again every 5 minutes
	SENDS = 6,          -- at most this many sends
	GAP = 60,           -- never more than one send a minute
	ROW_KEEP = 360,     -- a board row goes 6 minutes after the Warlock's last message
	MAX_ROWS = 20,      -- rows on the board
	SENDER_GAP = 60,    -- one counted ask per sender a minute
	OFFER_GAP = 60,     -- one offer per Warlock a minute (both sides)
	MAX_OFFERS = 10,    -- offers a Warlock keeps
	END_TRY = 60,       -- an end message waits this long at most for an empty queue
	PLACE = 32,         -- bytes of a place name
}

local Clickers = { LIMITS = CL }
W.Clickers = Clickers

local ask = nil          -- Warlock: { at, sends, lastAt } while asking
local avail = nil        -- clicker: { at, sends, lastAt } while "I can click" is on
local endPending = nil   -- Warlock: GetTime() an end message became due (sent when the queue is empty)
local availEnd = nil     -- clicker: GetTime() a W became due (sent when the queue is empty)
local lastSendAt = nil   -- GetTime() of the last H that went out (asks and availability share the minute)

-- A board: rows by sender key, their count and the time of each sender's last counted message.
local function newBoard() return { rows = {}, count = 0, heard = {} } end
local asks = newBoard()   -- Warlocks asking: senderKey -> { key, name, addr, place, mapID, need, at, untilAt }
local avails = newBoard() -- clickers available: senderKey -> { key, name, addr, place, mapID, at, untilAt }
local offeredAt = {}     -- board: Warlock key -> GetTime() of our last offer
local offers = {}        -- Warlock: list of { key, name, addr, at }
local offerHeard = {}    -- Warlock: senderKey -> GetTime() of the last counted offer

function Clickers.Built() return BUILD_ON end

local function driver()
	local DR = W.Drive
	if type(DR) ~= "table" then return nil end
	return DR
end

local function call(DR, name, ...)
	local fn = DR and DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
	return nil
end

-- (3.0.0) Whether this player can run summons: a Warlock who knows the spell, or any class with a Warlock in the crew.
function Clickers.CanDrive()
	local DR = driver()
	if call(DR, "IsWarlock") == true then return call(DR, "CantSummon", myKey()) ~= true end
	local locks = call(DR, "Role") == "driver" and call(DR, "Summoners")
	return type(locks) == "table" and #locks > 0
end

-- How many clickers are still missing: who stands here and is taken along by the next click on "Start" is not (DR.HelpersToTake).
local function short()
	local DR = driver()
	local here = call(DR, "HelpersToTake")
	return (tonumber(DR and DR.CREW_NEED) or 3) - (tonumber(call(DR, "CrewHere")) or 1) - (type(here) == "table" and #here or 0)
end

-- Why this driver may not ask now, or nil: "off" (feature or driving off, not sell mode), "class", "captain",
-- "crew" (enough clickers are here), "ride" (a ride is going on), "listed" (a beacon goes out).
local function askState()
	if not BUILD_ON then return "off" end
	local DR = driver()
	if not DR or not DR.on or call(DR, "Mode") ~= "sell" or call(DR, "Lock") then return "off" end
	if not Clickers.CanDrive() then return "class" end
	if call(DR, "IsCaptain") == false or call(DR, "WantedBy") then return "captain" end
	if call(DR, "CrewStops") ~= true and call(DR, "CrewOnCall") ~= true or short() < 1 then return "crew" end -- (2.5.1) parked with the clickers offline: no ask; (2.6.2) on call: allowed
	if call(DR, "Busy") == true then return "ride" end
	if call(DR, "NetBeacon") ~= nil and call(DR, "CrewOnCall") ~= true then return "listed" end
	return nil
end

-- Whether the Warlock may tick "Ask for clickers" now; false and why otherwise (askState's words).
function Clickers.CanAsk()
	local why = askState()
	if why then return false, why end
	return true
end

function Clickers.Asking() return ask ~= nil end

function Clickers.Missing() return clamp(short(), 1, 2) end

-- Minutes left of the ask or of "I can click" (1 to 30), nil: it is not on. How many are missing is what the ask says too.
local function left(rec) return rec and clamp(math.ceil((rec.at + CL.LIFE - now()) / 60), 1, 30) or nil end
function Clickers.MinutesLeft()
	if ask then return left(ask), Clickers.Missing() end
end
function Clickers.AvailLeft() return left(avail) end

-- Whether one of the two is on (Net.ChannelSlots: the channel is kept for it).
function Clickers.Holds() return ask ~= nil or avail ~= nil end

-- Why this player may not say "I can click" now, or nil: "off" (the feature), "asking" (asking for clickers),
-- "driving" (open as a driver), "crew" (in someone's crew), "group" (in a group with a Warlock).
local function availState()
	if not BUILD_ON then return "off" end
	if ask then return "asking" end
	local DR = driver()
	if not DR then return nil end
	if call(DR, "IsOpen") == true then return "driving" end
	local ch = call(DR, "char")
	if type(ch) == "table" and type(ch.captain) == "string" and ch.captain ~= "" then return "crew" end
	local roster = call(DR, "Roster")
	for _, m in ipairs(type(roster) == "table" and roster or {}) do
		if m.class == "WARLOCK" and call(DR, "CantSummon", m.key) ~= true then return "group" end -- (one too low to summon needs nobody)
	end
	return nil
end

function Clickers.CanAvail()
	local why = availState()
	if why then return false, why end
	return true
end

function Clickers.IsAvailable() return avail ~= nil end

-- Where the Warlock stands: the zone's name (cleaned, <= 32 bytes) and the map id (0 when unknown).
local function place()
	local name = ""
	if type(GetRealZoneText) == "function" then
		local ok, z = pcall(GetRealZoneText)
		name = ok and str(z) or ""
	end
	name = name:gsub("[%c|~]", ""):sub(1, CL.PLACE)
	local mapID = 0
	if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
		local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
		if ok then mapID = netInt(id, 0, 999999, 0) or 0 end
	end
	return name, mapID
end

-- (2.6.0) The ask's last field: this Warlock's suggested split (Settings > Driving, Drive.Cut's rule). "e" for equal
-- shares, else "c" and the casters' percent (whole, 0-100; 40 when unset).
local function splitWire(DR)
	if call(DR, "Opt", "cutRule") == "equal" then return "e" end
	local pct = tonumber((call(DR, "Opt", "cutCaster")))
	pct = pct and clamp(math.floor(pct + 0.5), 0, 100) or 40
	return "c" .. pct
end

-- A heard split, cleaned: { rule = "equal" } or { rule = "clicks", caster = 0-100 }; anything else (absent: a 2.5.x
-- Warlock, or junk) is nil.
local function readSplit(v)
	v = str(v)
	if not v then return nil end
	if v == "e" then return { rule = "equal" } end
	local pct = tonumber(v:match("^c(%d%d?%d?)$"))
	if pct and pct <= 100 then return { rule = "clicks", caster = pct } end
	return nil
end
Mod.readSplit = readSplit

-- Whether a send of this kind (ask or avail record) is due now: the queue is empty, no H in the last minute, fewer
-- than SENDS and EVERY seconds since the last one.
local function due(rec)
	if not W.OnNetwork() then return false end
	if W.QueueLength() ~= 0 then return false end
	local t = now()
	if lastSendAt and t - lastSendAt < CL.GAP + 1 then return false end
	if rec.sends >= CL.SENDS or (rec.sends > 0 and t - rec.lastAt < CL.EVERY) then return false end
	return true
end

local function sendAsk()
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return false end
	local DR = driver()
	local need = Clickers.Missing()
	local name, mapID = place()
	local mins = left(ask)
	if W.SendChannel("H", "A", name, mapID, need, fac, mins, splitWire(DR)) ~= true then return false end
	lastSendAt = now()
	return true
end

-- An end message (E or W): only into an empty queue (it never goes ahead of a D), given up after END_TRY seconds.
-- Returns the time it is still due since, or nil once sent or given up.
local function flushEnd(since, verb)
	if not since then return nil end
	if now() - since > CL.END_TRY then return nil end
	if W.QueueLength() ~= 0 then return since end
	local fac = W.Faction()
	if (fac == "H" or fac == "A") and W.SendChannel("H", verb, fac) == true then lastSendAt = now() end
	return nil
end

local function sendEnd() endPending = flushEnd(endPending, "E") end

local finishAvail -- (below: "I can click")

local function finish(why)
	if not ask then return false end
	local sent = ask.sends > 0
	ask = nil
	offers = {}
	if sent then
		endPending = now()
		sendEnd()
	end
	W.Fire("CLICKERS", "ask", why)
	return true
end

-- The next ask when it is due and allowed.
local function trySend()
	if not ask then return false end
	if askState() then return false end
	if not due(ask) then return false end
	if not sendAsk() then return false end
	ask.sends, ask.lastAt = ask.sends + 1, now()
	return true
end

---------------------------------------------------------------------------
-- "I can click" (2.5.3): the clicker's side
---------------------------------------------------------------------------

local function sendAvail()
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return false end
	local name, mapID = place()
	if W.SendChannel("H", "V", name, mapID, fac) ~= true then return false end
	lastSendAt = now()
	return true
end

finishAvail = function(why)
	if not avail then return false end
	local sent = avail.sends > 0
	avail = nil
	if sent then
		availEnd = now()
		availEnd = flushEnd(availEnd, "W")
	end
	W.Fire("CLICKERS", "avail", why)
	return true
end

local function trySendAvail()
	if not avail or availState() then return false end
	if not due(avail) then return false end
	if not sendAvail() then return false end
	avail.sends, avail.lastAt = avail.sends + 1, now()
	return true
end

-- "I can click" on or off (a click). Returns true, or false and why (availState's words).
function Clickers.Available(on)
	if not on then return finishAvail("switch") end
	if avail then return true end
	local why = availState()
	if why then return false, why end
	availEnd = nil
	avail = { at = now(), sends = 0, lastAt = 0 }
	trySendAvail()
	W.Fire("CLICKERS", "avail")
	return true
end

-- The Warlock's "Ask for clickers" switch. Returns true, or false and why (askState's words).
function Clickers.Ask(on)
	if not on then return finish("switch") end
	if ask then return true end
	local why = askState()
	if why then return false, why end
	if avail then finishAvail("asking") end -- (a Warlock asking is no clicker for others)
	endPending = nil
	ask = { at = now(), sends = 0, lastAt = 0 }
	offers = {}
	trySend()
	W.Fire("CLICKERS", "ask")
	return true
end

---------------------------------------------------------------------------
-- The board
---------------------------------------------------------------------------

local function ignored(key)
	if W.HiddenByMe and W.HiddenByMe(key) then return true end
	local d = W.db and W.db.drive
	if type(d) == "table" and type(d.blocklist) == "table" and d.blocklist[key] ~= nil then return true end
	return false
end

local function dropRow(b, key)
	if b.rows[key] then
		b.rows[key] = nil
		b.count = b.count - 1
		return true
	end
	return false
end

local function pruneRows(b)
	local t, gone = now(), false
	for key, r in pairs(b.rows) do
		if r.untilAt <= t then gone = dropRow(b, key) or gone end
	end
	return gone
end

-- A counted message from a sender (one a minute), into a board of at most MAX_ROWS (the oldest row goes); false
-- when it did not count.
local function put(b, key, row)
	local t = now()
	if b.heard[key] and t - b.heard[key] < CL.SENDER_GAP then return false end
	b.heard[key] = t
	if not b.rows[key] and b.count >= CL.MAX_ROWS then
		local oldKey, oldAt
		for k, r in pairs(b.rows) do
			if not oldAt or r.at < oldAt then oldKey, oldAt = k, r.at end
		end
		if oldKey then dropRow(b, oldKey) end
	end
	if not b.rows[key] then b.count = b.count + 1 end
	row.key, row.at = key, t
	b.rows[key] = row
	return true
end

-- Where a message says its sender stands: a place Wuber knows, else the game's own name (in this client's language) for the map
-- it names, else "" (not known). nil: it names no place. The words themselves are never kept: a zone comes in the sender's language.
local function heardPlace(v, mapID)
	local text = (str(v) or ""):gsub("[%c|~]", "")
	if text == "" then return nil end
	local p = W.ExactPlace(text)
	if p then return p.name end
	if mapID > 0 and type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" then
		local okI, info = pcall(C_Map.GetMapInfo, mapID)
		info = okI and W.Plain(info) or nil
		local name = type(info) == "table" and str(info.name) or nil
		if name then return W.Clean(name, 48) end
	end
	return ""
end

-- The board's words for it, in the player's language.
local function placeLabel(where)
	return where == "" and W.L["Unknown"] or W.PlaceLabel(where)
end

-- Where this player stands, in their own language
function Clickers.Here()
	return placeLabel(heardPlace(place()) or "")
end

local function heardAsk(addr, name, key, f)
	if f[1] == "E" then
		if dropRow(asks, key) then W.Fire("CLICKERS", "board") end
		return
	end
	local mapID = netInt(f[3], 0, 999999, 0) or 0
	local where = heardPlace(f[2], mapID)
	local need = netInt(f[4], 1, 2, nil)
	local mins = netInt(f[6], 1, 30, 30)
	if not where or not need then return end
	local was = asks.rows[key] ~= nil
	if put(asks, key, { name = name, addr = addr, place = where, mapID = mapID, need = need,
		untilAt = now() + math.min(CL.ROW_KEEP, mins * 60), split = readSplit(f[7]) }) then
		W.Fire("CLICKERS", "board")
		if not was then W.Fire("CLICKERS", "ask_heard", key, name) end
	end
end

local function heardAvail(addr, name, key, f)
	if f[1] == "W" then
		if dropRow(avails, key) then W.Fire("CLICKERS", "avail") end
		return
	end
	local mapID = netInt(f[3], 0, 999999, 0) or 0
	local where = heardPlace(f[2], mapID)
	if not where then return end
	if put(avails, key, { name = name, addr = addr, place = where, mapID = mapID,
		untilAt = now() + CL.ROW_KEEP }) then
		W.Fire("CLICKERS", "avail")
	end
end

local function heardOffer(addr, name, key)
	if not ask then return end
	local t = now()
	if offerHeard[key] and t - offerHeard[key] < CL.OFFER_GAP then return end
	offerHeard[key] = t
	for i, o in ipairs(offers) do
		if o.key == key then table.remove(offers, i) break end
	end
	if #offers >= CL.MAX_OFFERS then table.remove(offers, 1) end
	offers[#offers + 1] = { key = key, name = name, addr = addr, at = t }
	W.Fire("CLICKERS", "offers")
end

-- H (Net.Inbox through W.NetKind): the ask and its end over the channel, an offer by whisper.
function Mod.heard(addr, name, key, f, chan)
	if not BUILD_ON or key == myKey() or type(f) ~= "table" then return end
	local verb = f[1]
	local fac
	if verb == "O" or verb == "E" or verb == "W" then fac = f[2] elseif verb == "V" then fac = f[4] else fac = f[5] end
	local mine = W.Faction()
	if not (fac == "H" or fac == "A") or (mine ~= "" and fac ~= mine) then return end
	if ignored(key) then return end
	if verb == "A" or verb == "E" then
		if chan == "CHANNEL" then heardAsk(addr, name, key, f) end
	elseif verb == "V" or verb == "W" then
		if chan == "CHANNEL" then heardAvail(addr, name, key, f) end
	elseif verb == "O" then
		if chan == "WHISPER" then heardOffer(addr, name, key) end
	end
end

-- The board, newest first: { { key, name, place, mapID, need, age (seconds), offered (true while our offer is
-- under a minute old), split (2.6.0: the Warlock's suggested split, a copy, or nil) }, ... }. A Warlock now listed as
-- an open driver is left out.
function Clickers.List()
	pruneRows(asks)
	local out, t = {}, now()
	for key, r in pairs(asks.rows) do
		local d = W.drivers and W.drivers[key]
		if not (type(d) == "table" and d.state == "open" and not d.told) and not ignored(key) then
			local sp = r.split and { rule = r.split.rule, caster = r.split.caster } or nil
			out[#out + 1] = { key = key, name = r.name, place = placeLabel(r.place), mapID = r.mapID, need = r.need,
				age = math.max(0, t - r.at), offered = Clickers.Offered(key), split = sp }
		end
	end
	table.sort(out, function(a, b)
		if a.age ~= b.age then return a.age < b.age end
		return a.key < b.key
	end)
	return out
end

-- Whether we offered to click for this Warlock in the last minute.
function Clickers.Offered(key)
	local at = offeredAt[key]
	return at ~= nil and now() - at < CL.OFFER_GAP
end

-- Offer to click for a Warlock on the board (a click): one whisper. Returns true, or false and why: "off", "gone"
-- (not on the board), "wait" (offered in the last minute), "send".
function Clickers.Offer(key)
	if not BUILD_ON then return false, "off" end
	local r = key and asks.rows[key]
	if not r or r.untilAt <= now() then return false, "gone" end
	if Clickers.Offered(key) then return false, "wait" end
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return false, "send" end
	if W.SendTo(r.addr, "H", "O", fac) ~= true then return false, "send" end
	offeredAt[key] = now()
	W.Fire("CLICKERS", "board")
	return true
end

-- The offers the asking Warlock heard, oldest first: copies { key, name, age }.
function Clickers.Offers()
	local out, t = {}, now()
	for _, o in ipairs(offers) do if not ignored(o.key) then out[#out + 1] = { key = o.key, name = o.name, age = math.max(0, t - o.at) } end end
	return out
end

-- (2.5.3) The clickers available, for a Warlock whose crew is short (who may ask, or asks): same zone first, then
-- newest first: { { key, name, place, mapID, age, here (same zone) }, ... }. Empty for anyone else.
function Clickers.AvailList()
	pruneRows(avails)
	local out, t = {}, now()
	if not (ask or askState() == nil) then return out end
	local myPlace, myMap = place()
	myPlace = heardPlace(myPlace, myMap) or ""
	for key, r in pairs(avails.rows) do
		local here = (r.place ~= "" and r.place == myPlace) or (myMap ~= 0 and r.mapID == myMap)
		if not ignored(key) then
			out[#out + 1] = { key = key, name = r.name, place = placeLabel(r.place), mapID = r.mapID, age = math.max(0, t - r.at),
				here = here and true or false }
		end
	end
	table.sort(out, function(a, b)
		if a.here ~= b.here then return a.here end
		if a.age ~= b.age then return a.age < b.age end
		return a.key < b.key
	end)
	return out
end

function Clickers.DropOffer(key)
	for i, o in ipairs(offers) do
		if o.key == key then
			table.remove(offers, i)
			W.Fire("CLICKERS", "offers")
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- The clock and the kind (only when built)
---------------------------------------------------------------------------

-- (2.5.3) "I can click" on the clock: ends when it may no longer be on or after LIFE, else the next V when due.
local function tickAvail()
	if availEnd then availEnd = flushEnd(availEnd, "W") end
	if not avail then return end
	local why = availState()
	if why then
		finishAvail(why)
	elseif now() - avail.at >= CL.LIFE then
		finishAvail("expired")
	else
		trySendAvail()
	end
end

function Mod.tick()
	if asks.count > 0 and pruneRows(asks) then W.Fire("CLICKERS", "board") end
	if avails.count > 0 and pruneRows(avails) then W.Fire("CLICKERS", "avail") end
	if endPending then sendEnd() end
	tickAvail()
	if not ask then return end
	local why = askState()
	if why == "off" or why == "class" or why == "captain" or why == "crew" then
		finish(why)
		return
	end
	if now() - ask.at >= CL.LIFE then
		finish("expired")
		return
	end
	trySend()
end

if BUILD_ON then
	-- (at login: a module registers nothing in another file while it loads; an H heard before login is dropped)
	W.OnLogin(function()
		W.NetKind("H", { channel = true, whisperToo = true }, function(...) return Mod.heard(...) end)
		W.Every(1, function() Mod.tick() end)
	end)
end
