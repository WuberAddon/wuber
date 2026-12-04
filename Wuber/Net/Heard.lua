-- Module: Net.Heard
-- Purpose: Sellers heard in public chat (setting heardSellers, off by default): a short-lived list in memory for the rider's
--   "Heard in chat" block. Not drivers: nothing here reaches W.drivers, a map, a count or a ride record.
-- API: W.Heard (On, List, Line, Whisper, Whispered, WasWhispered, Hide, Clear), NETK.{HEARD_TTL, HEARD_MAX, HEARD_WHISPER_GAP,
--   HEARD_WHISPER_CAP, HEARD_LINE_MAX, HEARD_READ_RATE}
-- Internals: (none)
-- Uses: Net.Base, Net.Beacons
-- Later: Drive.Careful (DR.SellerLine at run time, through W.Drive, with a nil check)
-- Events: listens On CHAT_MSG_CHANNEL, On CHAT_MSG_SAY, On CHAT_MSG_YELL, Listen SETTINGS; fires HEARD
-- Standalone: no
-- Test: tests/heard/b_list_test.lua
-- From: new in Wuber 2.4.7
--
-- What it keeps: one row per sender { key, name, place, price, at, where, text }, newest first, at most NETK.HEARD_MAX, each for
-- NETK.HEARD_TTL seconds after the sender's last line. The rows live in this file's own table: never in W.db, never sent to anyone,
-- gone at a /reload or logout. "Hide" is the same (this session only).
-- What it sends: nothing. No addon message of any kind. The one thing that can leave is a whisper from the rider's own real click
-- (UI.Secure's WuberHeardButton): W.Heard.Whisper(key) gives its words and the name, built from the event's sender, Wuber's own
-- place table and W.Money only; no character of the seller's text is in it. W.Heard.Whispered(key) books the click.
-- With the switch off no line is read at all; with it on a line is read only when it holds "sum" or "taxi", at most
-- NETK.HEARD_READ_RATE lines a second, and a line over NETK.HEARD_LINE_MAX bytes is not read.

local _, W = ...
local Mod = W.Module("Net.Heard", { "Net.Base", "Net.Beacons" })
local BaseMod = W.Mod("Net.Base")
local NETK, address, isOurChannel, myKey, now = BaseMod.NETK, BaseMod.address, BaseMod.isOurChannel, BaseMod.myKey, BaseMod.now
local str = W.Str

NETK.HEARD_TTL = 300
NETK.HEARD_MAX = 8
NETK.HEARD_WHISPER_GAP = 300
NETK.HEARD_WHISPER_CAP = 3
NETK.HEARD_LINE_MAX = 160
NETK.HEARD_READ_RATE = 5

local Heard = {}
W.Heard = Heard

local rows = {}        -- newest first
local hidden = {}      -- keys hidden this session
local whispered = {}   -- key -> time of the last click's whisper
local sentAt = {}      -- the times of the last whispers (for the cap)
local readSecond, readCount = -1, 0
local lastFire, firePending = -1000, false

function Heard.On()
	return type(W.db) == "table" and W.db.heardSellers == true
end

local function fire()
	local t = now()
	if t - lastFire >= 1 then
		lastFire = t
		W.Fire("HEARD")
	elseif not firePending and type(W.After) == "function" then
		firePending = true
		W.After(1, function()
			firePending = false
			lastFire = now()
			W.Fire("HEARD")
		end)
	end
end

local function prune()
	local t = now()
	local changed = false
	for i = #rows, 1, -1 do
		local r = rows[i]
		if t - r.at >= NETK.HEARD_TTL or W.drivers[r.key] or W.IsHidden(r.key) or hidden[r.key] then
			table.remove(rows, i)
			changed = true
		end
	end
	return changed
end

-- The rows now (newest first); the ones past their time, or whose sender became a Wuber driver, are dropped first.
function Heard.List()
	if not Heard.On() then return {} end
	prune()
	local out = {}
	for i, r in ipairs(rows) do out[i] = r end
	return out
end

function Heard.Clear()
	local had = #rows > 0
	rows = {}
	if had then fire() end
end

function Heard.Hide(key)
	if type(key) ~= "string" then return end
	hidden[key] = true
	for i = #rows, 1, -1 do
		if rows[i].key == key then table.remove(rows, i) end
	end
	fire()
end

-- A public line. Returns the row it made or refreshed, or nil.
function Heard.Line(text, sender, guid, chanName, chanBase)
	if not Heard.On() then return nil end
	text = str(text)
	if not text or #text > NETK.HEARD_LINE_MAX then return nil end
	local low = text:lower()
	-- (#337) "tp" as a whole word reads like "summon" ("WTS tp to Undercity"), never inside "http" or "setup"
	if not (low:find("sum", 1, true) or low:find("taxi", 1, true) or (" " .. low:gsub("[^%a%d']+", " ") .. " "):find(" tp ", 1, true)) then return nil end
	if low:find("[wuber]", 1, true) then return nil end
	local DR = W.Drive
	if not (type(DR) == "table" and type(DR.SellerLine) == "function") then return nil end
	guid = str(guid)
	if not (guid and guid:find("^Player%-")) then return nil end
	if isOurChannel(chanName) or isOurChannel(chanBase) then return nil end
	local t = now()
	local second = math.floor(t)
	if second ~= readSecond then readSecond, readCount = second, 0 end
	if readCount >= NETK.HEARD_READ_RATE then return nil end
	readCount = readCount + 1
	local name = W.CleanName(address(sender))
	local key = name and W.Key(name)
	if not key or key == "?" or key == myKey() then return nil end
	if W.drivers[key] or W.IsHidden(key) or hidden[key] then return nil end
	local ok, place, price = pcall(DR.SellerLine, text)
	if not ok or type(place) ~= "string" then return nil end
	local row = { key = key, name = name, place = place, price = price, at = t,
		where = str(chanBase) or str(chanName) or "chat", text = W.Clean(W.Plain(text) or "", 120) }
	for i = #rows, 1, -1 do
		if rows[i].key == key then table.remove(rows, i) end
	end
	table.insert(rows, 1, row)
	while #rows > NETK.HEARD_MAX do table.remove(rows) end
	fire()
	return row
end

-- The whisper a click may send for this seller: its words and the name to whisper, or nil and why ("gone", "gap", "cap", "off").
-- Nothing is booked here: the click's PostClick calls Heard.Whispered.
function Heard.Whisper(key)
	if not Heard.On() then return nil, "off" end
	prune()
	local row
	for _, r in ipairs(rows) do
		if r.key == key then row = r end
	end
	if not row then return nil, "gone" end
	local t = now()
	if whispered[key] and t - whispered[key] < NETK.HEARD_WHISPER_GAP then return nil, "gap" end
	local n = 0
	for _, at in ipairs(sentAt) do
		if t - at < 60 then n = n + 1 end
	end
	if n >= NETK.HEARD_WHISPER_CAP then return nil, "cap" end
	local to = W.MacroName(row.name)
	if not to then return nil, "gone" end
	local line = "WTB summon to " .. row.place
	if row.price then line = line .. " for " .. W.Money(row.price) end
	return line, to
end

-- The click's whisper went: book it (one per seller per HEARD_WHISPER_GAP, three in a minute).
function Heard.Whispered(key)
	local t = now()
	whispered[key] = t
	sentAt[#sentAt + 1] = t
	while #sentAt > 8 do table.remove(sentAt, 1) end
	fire()
end

-- Whether this seller was whispered lately (the row says so).
function Heard.WasWhispered(key)
	local at = whispered[key]
	return at ~= nil and now() - at < NETK.HEARD_WHISPER_GAP
end

W.On("CHAT_MSG_CHANNEL", function(text, sender, _, chanName, _, _, _, _, chanBase, _, _, guid)
	Heard.Line(text, sender, guid, chanName, chanBase)
end)
W.On("CHAT_MSG_SAY", function(text, sender, _, _, _, _, _, _, _, _, _, guid) Heard.Line(text, sender, guid, nil, "say") end)
W.On("CHAT_MSG_YELL", function(text, sender, _, _, _, _, _, _, _, _, _, guid) Heard.Line(text, sender, guid, nil, "yell") end)

-- The switch went off: nothing stays in memory.
W.Listen("SETTINGS", function(key)
	if key == "heardSellers" and not Heard.On() then Heard.Clear() end
end)
