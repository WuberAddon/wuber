-- Module: Net.Clickers
-- Purpose: "Clickers wanted" (2.5.0): a Warlock whose crew is short asks for clickers (kind H over the channel); players
--   see those Warlocks on their own board (the Clickers tab) and can offer to click (kind H by whisper). Never a
--   driver: nothing here writes W.drivers, the rider's list, the map, a count or a ride record.
-- API: W.Clickers (Built, BoardOn, CanAsk, Ask, Asking, List, Offer, Offered, Offers, DropOffer, Via, LIMITS)
-- Internals: CL, BUILD_ON, ask, rows, rowCount, lastHeard, offers, offerHeard, offeredAt, lastSendAt, endPending,
--   driver, askState, place, splitWire, readSplit, sendAsk, sendEnd, finish, trySend, ignored, pruneRows, heard, tick
-- Uses: Net.Base, Net.Transport
-- Later: Drive.Service, Drive.Queue, Drive.Net (DR.CrewShort, DR.CrewHere, DR.Busy, DR.NetBeacon at run time)
-- Events: listens SETTINGS, DRIVE_RITUAL (2.6.0, the Clicker medals); fires CLICKERS
-- Standalone: no
-- Test: tests/clickers/a_core_test.lua
-- From: new in Wuber 2.5.0
--
-- The build switch BUILD_ON (below) turns the whole feature off for a hotfix: no message kind is registered (the
-- client drops an H as 2.4.9 does), no clock runs, the tab and the Crew page rows do not exist. On by default.
--
-- Kind H (a channel kind; an offer comes by whisper from the player who offers):
--   ask   H~1~A~<place <=32>~<mapID>~<need 1-2>~<faction H|A>~<minutes left 1-30>~<split>   (channel, <= 60 bytes)
--         split (2.6.0, last field): the Warlock's suggested split, "e" (equal shares) or "c<0-100>" (casters share that
--         percent by casts, clickers the rest by clicks: Drive.Cut's rule). A 2.5.x client reads fields 1-6 only and
--         ignores it; a receiver cleans it (anything else is no split). Always "suggested": Wuber never moves gold.
--   end   H~1~E~<faction>                                                             (channel: the ask is over)
--   offer H~1~O~<faction>                                                             (whisper, clicker -> Warlock)
-- Warlock: asks only while the Warlock is driving in sell mode, is the captain, the crew is short (DR.CrewShort), no
-- ride is going on, nothing is beaconed (DR.NetBeacon() nil) and the send queue is empty (W.QueueLength() 0), so an
-- H never replaces, reorders or delays a queued D. Sent on the tick, then every 5 minutes, at most 6 sends, never
-- more than one a minute. The ask ends when the crew is complete, driving goes off, the switch goes off or after 30
-- minutes; an end message follows when one ask went out. The ask is in memory only (a /reload ends it).
-- Board: W.Clickers.List() (session, 20 rows at most, a row goes 6 minutes after its last message, with the heard split), counted per
-- sender (the event's sender, never a name in the payload), at most one counted a minute; other faction, hidden and
-- blocked senders are dropped; nothing is kept while the board is off (setting clickersBoard, on unless false).
-- Offer: W.Clickers.Offer(key) from a click: one whisper, at most one a minute per Warlock. The Warlock keeps at most
-- 10 offers while asking; adding one to the crew is the Warlock's own click on the Crew page (the usual crew offer).
-- (2.6.0) The Clicker medals: an offer that went out is remembered for W.CLICK_VIA_DAYS (W.db.clicker.via, at most
-- 20 Warlocks, saved so a /reload keeps it). A portal click counts (W.AddClick) only when this character really
-- clicked: its own HELP during a summon (Drive.Queue's DRIVE_RITUAL "h" with this character as the helper, once per
-- summon), in the crew of a Warlock it offered to: the caster or the captain. Nothing is sent for it.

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
local endPending = nil   -- Warlock: GetTime() an end message became due (sent when the queue is empty)
local lastSendAt = nil   -- Warlock: GetTime() of the last H that went out
local rows = {}          -- board: senderKey -> { key, name, addr, place, mapID, need, at, untilAt }
local rowCount = 0
local lastHeard = {}     -- board: senderKey -> GetTime() of the last counted ask
local offeredAt = {}     -- board: Warlock key -> GetTime() of our last offer
local offers = {}        -- Warlock: list of { key, name, addr, at }
local offerHeard = {}    -- Warlock: senderKey -> GetTime() of the last counted offer

function Clickers.Built() return BUILD_ON end

-- The board shows (the Clickers tab, rows kept): on unless the player switched it off.
function Clickers.BoardOn()
	if not BUILD_ON then return false end
	local db = W.db
	return not (type(db) == "table" and db.clickersBoard == false)
end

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

-- Why this Warlock may not ask now, or nil: "off" (feature or driving off, not sell mode), "class", "captain",
-- "crew" (the crew is complete), "ride" (a ride is going on), "listed" (a beacon goes out).
local function askState()
	if not BUILD_ON then return "off" end
	local DR = driver()
	if not DR or not DR.on or call(DR, "Mode") ~= "sell" then return "off" end
	if call(DR, "IsWarlock") ~= true then return "class" end
	if call(DR, "IsCaptain") == false then return "captain" end
	if call(DR, "CrewStops") ~= true then return "crew" end -- (2.5.1) parked with the clickers offline: no ask either
	if call(DR, "Busy") == true then return "ride" end
	if call(DR, "NetBeacon") ~= nil then return "listed" end
	return nil
end

-- Whether the Warlock may tick "Ask for clickers" now; false and why otherwise (askState's words).
function Clickers.CanAsk()
	local why = askState()
	if why then return false, why end
	return true
end

function Clickers.Asking() return ask ~= nil end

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

local function sendAsk()
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return false end
	local DR = driver()
	local need = clamp((tonumber(DR and DR.CREW_NEED) or 3) - (tonumber(call(DR, "CrewHere")) or 1), 1, 2)
	local name, mapID = place()
	local mins = clamp(math.ceil((ask.at + CL.LIFE - now()) / 60), 1, 30)
	if W.SendChannel("H", "A", name, mapID, need, fac, mins, splitWire(DR)) ~= true then return false end
	lastSendAt = now()
	return true
end

-- The end message: only into an empty queue (it never goes ahead of a D), given up after END_TRY seconds.
local function sendEnd()
	if not endPending then return end
	if now() - endPending > CL.END_TRY then endPending = nil return end
	if W.QueueLength() ~= 0 then return end
	local fac = W.Faction()
	if (fac == "H" or fac == "A") and W.SendChannel("H", "E", fac) == true then lastSendAt = now() end
	endPending = nil
end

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
	if W.QueueLength() ~= 0 then return false end
	local t = now()
	if lastSendAt and t - lastSendAt < CL.GAP + 1 then return false end
	if ask.sends >= CL.SENDS or (ask.sends > 0 and t - ask.lastAt < CL.EVERY) then return false end
	if not sendAsk() then return false end
	ask.sends, ask.lastAt = ask.sends + 1, t
	return true
end

-- The Warlock's "Ask for clickers" switch. Returns true, or false and why (askState's words).
function Clickers.Ask(on)
	if not on then return finish("switch") end
	if ask then return true end
	local why = askState()
	if why then return false, why end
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
	if W.IsHidden and W.IsHidden(key) then return true end
	local d = W.db and W.db.drive
	if type(d) == "table" and type(d.blocklist) == "table" and d.blocklist[key] ~= nil then return true end
	return false
end

local function dropRow(key)
	if rows[key] then
		rows[key] = nil
		rowCount = rowCount - 1
		return true
	end
	return false
end

local function pruneRows()
	local t, gone = now(), false
	for key, r in pairs(rows) do
		if r.untilAt <= t then gone = dropRow(key) or gone end
	end
	return gone
end

local function heardAsk(addr, name, key, f)
	if not Clickers.BoardOn() then return end
	local t = now()
	if f[1] == "E" then
		if dropRow(key) then W.Fire("CLICKERS", "board") end
		return
	end
	local where = str(f[2]) or ""
	where = where:gsub("[%c|~]", ""):sub(1, CL.PLACE)
	local need = netInt(f[4], 1, 2, nil)
	local mins = netInt(f[6], 1, 30, 30)
	if where == "" or not need then return end
	if lastHeard[key] and t - lastHeard[key] < CL.SENDER_GAP then return end
	lastHeard[key] = t
	if not rows[key] and rowCount >= CL.MAX_ROWS then
		local oldKey, oldAt
		for k, r in pairs(rows) do
			if not oldAt or r.at < oldAt then oldKey, oldAt = k, r.at end
		end
		if oldKey then dropRow(oldKey) end
	end
	if not rows[key] then rowCount = rowCount + 1 end
	rows[key] = { key = key, name = name, addr = addr, place = where, mapID = netInt(f[3], 0, 999999, 0) or 0,
		need = need, at = t, untilAt = t + math.min(CL.ROW_KEEP, mins * 60), split = readSplit(f[7]) }
	W.Fire("CLICKERS", "board")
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
	local fac, mine = (verb == "O" or verb == "E") and f[2] or f[5], W.Faction()
	if not (fac == "H" or fac == "A") or (mine ~= "" and fac ~= mine) then return end
	if ignored(key) then return end
	if verb == "A" or verb == "E" then
		if chan == "CHANNEL" then heardAsk(addr, name, key, f) end
	elseif verb == "O" then
		if chan == "WHISPER" then heardOffer(addr, name, key) end
	end
end

-- The board, newest first: { { key, name, place, mapID, need, age (seconds), offered (true while our offer is
-- under a minute old), split (2.6.0: the Warlock's suggested split, a copy, or nil) }, ... }. A Warlock now listed as
-- an open driver is left out.
function Clickers.List()
	pruneRows()
	local out, t = {}, now()
	if not Clickers.BoardOn() then return out end
	for key, r in pairs(rows) do
		local d = W.drivers and W.drivers[key]
		if not (type(d) == "table" and d.state == "open") then
			local sp = r.split and { rule = r.split.rule, caster = r.split.caster } or nil
			out[#out + 1] = { key = key, name = r.name, place = r.place, mapID = r.mapID, need = r.need,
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
	if not Clickers.BoardOn() then return false, "off" end
	local r = key and rows[key]
	if not r or r.untilAt <= now() then return false, "gone" end
	if Clickers.Offered(key) then return false, "wait" end
	local fac = W.Faction()
	if fac ~= "H" and fac ~= "A" then return false, "send" end
	if W.SendTo(r.addr, "H", "O", fac) ~= true then return false, "send" end
	offeredAt[key] = now()
	Mod.rememberVia(key)
	W.Fire("CLICKERS", "board")
	return true
end

-- The offers the asking Warlock heard, oldest first: copies { key, name, age }.
function Clickers.Offers()
	local out, t = {}, now()
	for _, o in ipairs(offers) do out[#out + 1] = { key = o.key, name = o.name, age = math.max(0, t - o.at) } end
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
-- (2.6.0) The Clicker medals: the Warlocks this character offered to click for, and its real portal clicks for them
---------------------------------------------------------------------------

local VIA_MAX = 20

local function stamp()
	if type(time) ~= "function" then return nil end
	local ok, v = pcall(time)
	return ok and type(v) == "number" and v or nil
end

-- W.db.clicker.via (made on the first offer), its out-of-date entries dropped
local function viaList(make)
	local db = W.db
	if type(db) ~= "table" then return nil end
	if type(db.clicker) ~= "table" then
		if not make then return nil end
		db.clicker = { n = 0, via = {} }
	end
	if type(db.clicker.via) ~= "table" then
		if not make then return nil end
		db.clicker.via = {}
	end
	return db.clicker.via
end

function Mod.rememberVia(key)
	local t = stamp()
	local via = key and t and viaList(true)
	if not via then return end
	via[key] = t
	local keep = (tonumber(W.CLICK_VIA_DAYS) or 7) * 86400
	local n, oldKey, oldAt = 0, nil, nil
	for k, at in pairs(via) do
		if type(at) ~= "number" or t - at > keep then
			via[k] = nil
		else
			n = n + 1
			if not oldAt or at < oldAt then oldKey, oldAt = k, at end
		end
	end
	if n > VIA_MAX and oldKey then via[oldKey] = nil end
end

-- Whether this character offered to click for that Warlock through the board within W.CLICK_VIA_DAYS.
function Clickers.Via(key)
	local via = key and viaList(false)
	local at = via and via[key]
	local t = stamp()
	if type(at) ~= "number" or not t then return false end
	return t - at <= (tonumber(W.CLICK_VIA_DAYS) or 7) * 86400
end

-- DRIVE_RITUAL "h": a helper's click during a rider's summon. Only this character's own click, for a crew whose
-- caster or captain it offered to through the board.
function Mod.clicked(_, phase, data)
	if phase ~= "h" or type(data) ~= "table" then return false end
	local me = myKey()
	if not me or data.helper ~= me or data.caster == me then return false end
	local DR = driver()
	local captain = call(DR, "CaptainKey")
	if not (Clickers.Via(data.caster) or Clickers.Via(captain)) then return false end
	if type(W.AddClick) == "function" then W.Safe("clicker medal", W.AddClick) end
	return true
end

---------------------------------------------------------------------------
-- The clock and the kind (only when built)
---------------------------------------------------------------------------

function Mod.tick()
	if rowCount > 0 and pruneRows() then W.Fire("CLICKERS", "board") end
	if endPending then sendEnd() end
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
	W.Listen("DRIVE_RITUAL", function(...) Mod.clicked(...) end)
	W.Listen("SETTINGS", function(key)
		if key == "clickersBoard" and not Clickers.BoardOn() and rowCount > 0 then
			rows, rowCount = {}, 0
			W.Fire("CLICKERS", "board")
		end
	end)
end
