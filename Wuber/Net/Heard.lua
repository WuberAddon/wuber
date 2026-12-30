-- Module: Net.Heard
-- Purpose: Sellers heard in public chat (setting heardSellers, off by default): a short-lived list in memory for the rider's
--   "Heard in chat" block. Not drivers: nothing here reaches W.drivers, a map, a count or a ride record.
-- API: W.Heard (On, List, Line, Whisper, CapLeft, Whispered, WasWhispered, Hide, Clear, Card, SayThanks, CardDone, DropCard, THANKS),
--   NETK.{HEARD_TTL, HEARD_MAX, HEARD_WHISPER_GAP, HEARD_WHISPER_CAP, HEARD_LINE_MAX, HEARD_READ_RATE, THANKS_TTL, THANKS_LAND,
--   THANKS_MAX, HEARD_INVITE_FOR}
-- Internals: (none)
-- Uses: Net.Base, Net.Beacons, Net.Rides
-- Later: Drive.Careful (DR.SellerLine at run time, through W.Drive, with a nil check), Drive.Book (DR.HasWuber), Drive.Chat
--   (DR.ChatMode, DR.ChatBox), the same way
-- Events: listens On CHAT_MSG_CHANNEL, On CHAT_MSG_SAY, On CHAT_MSG_YELL, On CHAT_MSG_WHISPER_INFORM, On CONFIRM_SUMMON,
--   On PARTY_INVITE_REQUEST (from the first whisper with acceptSeller on), On CANCEL_SUMMON, On ZONE_CHANGED, On ZONE_CHANGED_INDOORS, On ZONE_CHANGED_NEW_AREA, On PLAYER_ENTERING_WORLD,
--   On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, Listen SETTINGS, Listen RIDE, login (hooks ConfirmSummon); fires HEARD, HEARD_THANKS
-- Standalone: no
-- Test: tests/heard/b_list_test.lua, tests/heard/e_thanks_test.lua, tests/heard/f_invite_test.lua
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
--
-- "Say thanks" (setting thankSellers, on by default): a seller the rider whispered from here, who is not on Wuber, summoned them.
-- The whisper is remembered NETK.THANKS_TTL seconds, in memory (a /reload forgets it). The card is made only when all of it is
-- true: no Wuber ride is on, the summon box named that seller or someone in the seller's group, the player accepted the box, and
-- now stands at the place the seller sold (W.DestHere, as a ride's arrival). UI.Rider.Done draws it on the Ride tab.
-- Wuber NEVER sends this thank you: Blizzard's add-on policy does not let an add-on advertise or bother other players. The button
-- puts Heard.THANKS in the player's own chat box (DR.ChatBox); the player reads it and presses Enter, or does not.
-- "Accept the invite of a seller I whispered" (setting acceptSeller, OFF by default, apart from W.db.autoAccept): the group invite is
-- accepted for the rider, only from the player whispered from here in the last NETK.HEARD_INVITE_FOR seconds, once per whisper, never
-- in a group, with a Wuber ride or booking on, in combat, in an instance or while driving. Wuber cannot check a seller, so it is the
-- player's own choice. In memory only. Off, nothing waits and no invite event is listened to.
-- The one thing saved: W.db.sellersThanked[key] = time, for sellers already thanked or answered with Done, so nobody is asked
-- about twice (at most NETK.THANKS_MAX, the oldest goes first).

local _, W = ...
local Mod = W.Module("Net.Heard", { "Net.Base", "Net.Beacons", "Net.Rides" })
local BaseMod = W.Mod("Net.Base")
local NETK, address, isOurChannel, myKey, now = BaseMod.NETK, BaseMod.address, BaseMod.isOurChannel, BaseMod.myKey, BaseMod.now
local str = W.Str
local RidesMod = W.Mod("Net.Rides")

NETK.HEARD_TTL = 300
NETK.HEARD_MAX = 8
NETK.HEARD_WHISPER_GAP = 300
NETK.HEARD_WHISPER_CAP = 3
NETK.HEARD_LINE_MAX = 160
NETK.HEARD_READ_RATE = 5
NETK.THANKS_TTL = 1800 -- how long a whisper, and then the card, is remembered
NETK.THANKS_LAND = 120 -- from accepting the summon box to standing there (a long loading screen counts)
NETK.THANKS_MAX = 200
NETK.HEARD_INVITE_FOR = 300 -- an invite from the seller whispered this recently is accepted for the rider (once)

local Heard = {}
W.Heard = Heard

local rows = {}        -- newest first
local hidden = {}      -- keys hidden this session
local whispered = {}   -- key -> time of the last click's whisper
local sentAt = {}      -- the times of the last whispers (for the cap)
local asked = {}       -- key -> { key, name, place, at }: the sellers whispered from here ("Say thanks")
local box = nil        -- the summon box that is up, or was just accepted: { by, seller, accepted }
local waiting = nil    -- key -> time of the whisper: the sellers whose invite is accepted (acceptSeller); nil while there is none
local listening = false -- the invite event is listened to
local waitInvite       -- (below)
local card = nil       -- the card: { key, name, place, zone, at, clicked }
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
	if waiting then waiting[key] = nil end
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

-- Seconds until the next whisper may go when HEARD_WHISPER_CAP went in the last minute; nil: one may go now.
function Heard.CapLeft()
	local t = now()
	local recent = {}
	for _, at in ipairs(sentAt) do
		if t - at < 60 then recent[#recent + 1] = at end
	end
	local frees = recent[#recent - NETK.HEARD_WHISPER_CAP + 1]
	return frees and 60 - (t - frees) or nil
end

-- The whisper a click may send for this seller: its words and the name to whisper, or nil and why ("gone", "gap", "cap", "off").
-- Nothing is booked here: the click's PostClick calls Heard.Whispered.
local function words(key)
	if not Heard.On() then return nil, "off" end
	prune()
	local row
	for _, r in ipairs(rows) do
		if r.key == key then row = r end
	end
	if not row then return nil, "gone" end
	local t = now()
	if whispered[key] and t - whispered[key] < NETK.HEARD_WHISPER_GAP then return nil, "gap" end
	if Heard.CapLeft() then return nil, "cap" end
	local to = W.MacroName(row.name)
	if not to then return nil, "gone" end
	local line = "WTB summon to " .. row.place
	if row.price then line = line .. " for " .. W.Money(row.price) end
	return line, to
end
function Heard.Whisper(key)
	local line, to = words(key)
	W.LogState("seller.whisper", line and "ready-for-a-click" or "not-now-" .. tostring(to), key, nil, "seller")
	return line, to
end

-- The click's whisper went: book it (one per seller per HEARD_WHISPER_GAP, three in a minute).
function Heard.Whispered(key)
	local t = now()
	W.Log("seller.whisper", "sent-by-my-click", key)
	whispered[key] = t
	for _, r in ipairs(rows) do
		if r.key == key then asked[key] = { key = key, name = r.name, place = r.place, at = t } end
	end
	if W.db.acceptSeller == true then waitInvite(key, t) end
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
	if key == "heardSellers" and not Heard.On() then
		Heard.Clear()
		asked, box, waiting = {}, nil, nil
		Heard.DropCard()
	elseif key == "acceptSeller" and W.db.acceptSeller ~= true then
		waiting = nil
	elseif key == "hidden" and waiting then
		for k in pairs(waiting) do
			if W.HiddenByMe(k) then waiting[k] = nil end
		end
	end
end)

---------------------------------------------------------------------------
-- The whispered seller's group invite (setting acceptSeller, off by default)
---------------------------------------------------------------------------

-- The player drives: open, or closed with a rider still on the way (when in doubt: yes, and the invite is theirs to answer).
local function driving()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.IsOpen) ~= "function" or type(DR.Busy) ~= "function" then return false end
	local okO, open = pcall(DR.IsOpen)
	local okB, busy = pcall(DR.Busy)
	return not (okO and okB) or open == true or busy == true
end

-- (Net.Rides' handler ran first: it has declined an invite the rider moved on from.)
local function invited(inviter)
	if not waiting then return end
	local key = W.Key(W.CleanName(inviter))
	local at = key and waiting[key]
	if not at then return end
	if W.db.acceptSeller ~= true or now() - at > NETK.HEARD_INVITE_FOR or W.HiddenByMe(key) then
		W.Log("seller.invite", W.db.acceptSeller ~= true and "accepting-by-itself-is-off" or W.HiddenByMe(key) and "on-my-hidden-list" or "came-too-late", key)
		waiting[key] = nil
		return
	end
	if W.RideActive() or W.Booking.State().active or W.InCombat() or W.InInstance() or driving() then
		W.Log("seller.invite", W.InCombat() and "in-a-fight" or W.InInstance() and "in-an-instance" or driving() and "i-am-driving" or "a-ride-is-on", key)
		return
	end
	local ok = RidesMod.acceptInvite()
	W.Log("seller.invite", ok and "accepted-by-itself" or "could-not-accept", key)
	if ok then waiting[key] = nil end
end

-- A whisper went with the setting on: this seller's next invite is accepted.
function waitInvite(key, t)
	waiting = waiting or {}
	waiting[key] = t
	if listening then return end
	listening = true
	W.On("PARTY_INVITE_REQUEST", invited)
end

---------------------------------------------------------------------------
-- "Say thanks": the seller's summon worked
---------------------------------------------------------------------------

-- The player's own words (they press Enter): a thank you, never an advert. English, as the request whisper above.
Heard.THANKS = "Thanks for the summon! I found you with the Wuber addon."

local function changed() W.Fire("HEARD_THANKS") end

-- Whether Wuber knows this player as a user (when in doubt: yes, and no card).
local function onWuber(key, name)
	if W.HeardDriver(key) then return true end
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.HasWuber) ~= "function" then return false end
	local okH, why = pcall(DR.HasWuber, name)
	return not okH or why ~= nil
end

local function thanked()
	local t = type(W.db) == "table" and W.db.sellersThanked or nil
	return type(t) == "table" and t or {}
end

local function remember(key)
	if type(W.db) ~= "table" then return end
	local t = thanked()
	W.db.sellersThanked = t
	t[key] = time()
	local n, oldest = 0, nil
	for k, at in pairs(t) do
		n = n + 1
		if k ~= key and (not oldest or (tonumber(at) or 0) < (tonumber(t[oldest]) or 0)) then oldest = k end
	end
	if n > NETK.THANKS_MAX and oldest then t[oldest] = nil end
end

-- The whispered seller this summon is from: the caster, else the one whispered last who is in the caster's group (which is
-- ours: only a group member can summon). nil for anyone else, and for a caster who is a Wuber user: that is no seller's summon.
local function sellerOf(by)
	local t = now()
	for k, a in pairs(asked) do
		if t - a.at >= NETK.THANKS_TTL then asked[k] = nil end
	end
	if onWuber(by, by) then return nil end
	if asked[by] then return asked[by] end
	if not W.InGroupWith(by) then return nil end
	local best
	for k, a in pairs(asked) do
		if (not best or a.at > best.at) and W.InGroupWith(k) then best = a end
	end
	return best
end

-- The accepted summon has landed: the same sign as a ride's arrival (W.CheckArrival), we stand at the place.
local function landed()
	local b = box
	if not (b and b.accepted) then return end
	if now() - b.accepted > NETK.THANKS_LAND then
		box = nil
		return
	end
	local s = b.seller
	if not s or not W.HereIs(s.place) then return end
	box, asked[s.key] = nil, nil
	if thanked()[s.key] then return end
	card = { key = s.key, name = s.name, place = s.place, zone = W.ZoneHere(), at = now() }
	changed()
end

-- The player said yes to the box (Wuber's button or the game's own: both call ConfirmSummon).
local function accepted()
	if RidesMod.tookBox then RidesMod.tookBox() end -- (3.0.0) the ride's own summon
	if not box or box.accepted then return end
	box.accepted = now()
	W.After(2, landed)
	W.After(5, landed)
end

W.OnLogin(function()
	if type(hooksecurefunc) ~= "function" then return end
	local SI = rawget(_G, "C_SummonInfo")
	if type(SI) == "table" and type(SI.ConfirmSummon) == "function" then
		pcall(hooksecurefunc, SI, "ConfirmSummon", accepted)
	elseif type(rawget(_G, "ConfirmSummon")) == "function" then
		pcall(hooksecurefunc, "ConfirmSummon", accepted)
	end
end)

-- (Net.Rides' own handler ran first: a ride this summon belongs to is active by now)
W.On("CONFIRM_SUMMON", function()
	box = nil
	if W.RideActive() or next(asked) == nil then return end
	local b = {}
	box = b
	local function name(n)
		if box ~= b then return end
		b.by = RidesMod.askSummoner()
		if b.by then
			b.seller = sellerOf(b.by)
		elseif n < 5 then
			W.After(1, function() name(n + 1) end)
		end
	end
	name(0)
end)
W.On("CANCEL_SUMMON", function()
	if box and not box.accepted then box = nil end
end)

-- The card to show now, or nil: { key, name, place }.
function Heard.Card()
	local c = card
	if not c then return nil end
	if now() - c.at >= NETK.THANKS_TTL then
		card = nil
		return nil
	end
	if not Heard.On() or W.db.thankSellers == false or W.InCombat() or W.InInstance() then return nil end
	if thanked()[c.key] or W.HiddenByMe(c.key) or onWuber(c.key, c.name) then return nil end
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.ChatBox) ~= "function" or (type(DR.ChatMode) == "function" and DR.ChatMode() == "off") then return nil end
	if W.ZoneHere() ~= c.zone then return nil end -- ("You're here" must be true)
	return c
end

-- The button: the words go into the player's chat box. Nothing is sent here.
function Heard.SayThanks()
	local c = Heard.Card()
	local to = c and W.MacroName(c.name)
	if not to then return false end
	c.clicked = true
	return W.Drive.ChatBox("/w " .. to .. " " .. Heard.THANKS)
end

-- Done, or thanked: never asked about this seller again.
function Heard.CardDone()
	if not card then return end
	remember(card.key)
	card = nil
	changed()
end

-- The player went somewhere else in the window, or a Wuber ride began: the card is put away, nothing is saved.
function Heard.DropCard()
	if not card then return end
	card = nil
	changed()
end

-- The player's own whisper to the seller went out after the button: thanked.
W.On("CHAT_MSG_WHISPER_INFORM", function(_, target)
	if card and card.clicked and W.Key(W.CleanName(target)) == card.key then Heard.CardDone() end
end)

local function look()
	landed()
	if card then changed() end
end
for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED",
	"PLAYER_REGEN_ENABLED" }) do
	W.On(ev, look)
end
-- a real Wuber ride always wins: over the summon under way and over the card
W.Listen("RIDE", function()
	if not W.RideActive() then return end
	box = nil
	Heard.DropCard()
end)
