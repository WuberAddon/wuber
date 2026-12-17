-- Wuber Lab (developer only, never ship): ChanProbe.lua - why the game refuses a channel (2.6.5 J4). Wuber is untouched.
-- At every join and every refusal of WuberNet: the game's own notice word, then the member count and the owner of
-- WuberNet and of one channel that works. Once a login: a brand-new channel name, joined, noted the same way, left.
-- Counts and flags only. No character or channel name goes into the log: the owner is "one of my characters: yes/no"
-- and "changed: yes/no" (the name is held in memory for that comparison only, never saved).
-- Lines are kind "chan" and start with "cap ". New file: close the game fully and start it again once.
-- (17 Dec 2026) The game is asked (DisplayChannelOwner, ListChannelByName) about Wuber's and the Lab's own channels only:
-- asked about "General - Thunder Bluff" by its full name it answered INVALID_NAME and dropped General from the character's
-- saved channel list for good (then LocalDefense, LookingForGroup, Trade), so it never came back at login. The working
-- channel is named by its kind only. Old test channels left in the saved list (WuberSlot<letter>, WuberProbe<number>)
-- are left once a login.

local _, L = ...

local P = {}
L.ChanProbe = P
P.SNAPSHOT_AT, P.FRESH_AT, P.FRESH_STAY = 30, 90, 30 -- s after login (the first two), s in the fresh channel
P.READ_AFTER, P.LIST_WAIT, P.SILENT_AFTER = 3, 3, 5
P.MAX_CHANNELS = 9 -- with this many joined, the fresh name is not tried (the game allows 10)

local FRESH = "fresh name"
local WORKING = "working channel"
local GAME = { general = true, trade = true, localdefense = true, lookingforgroup = true, worlddefense = true }
local JOINED = { YOU_JOINED = true, YOU_CHANGED = true }
-- notices that are neither a join nor a refusal; any word in no list here counts as a refusal, so none is lost
local OTHER = { YOU_LEFT = true, SUSPENDED = true, OWNER_CHANGED = true, CHANNEL_OWNER = true, PASSWORD_CHANGED = true,
	MODE_CHANGE = true, MODERATION_ON = true, MODERATION_OFF = true, ANNOUNCEMENTS_ON = true, ANNOUNCEMENTS_OFF = true,
	PLAYER_KICKED = true, PLAYER_BANNED = true, PLAYER_UNBANNED = true, PLAYER_ALREADY_MEMBER = true,
	PLAYER_NOT_FOUND = true, INVITE = true, PLAYER_INVITED = true, SET_MODERATOR = true, UNSET_MODERATOR = true }

local pending = {}   -- lower channel name -> { owner = name or nil, listed = n }, while the game is being asked
local lastOwner = {} -- label -> owner key, this session only
local lastEvent = {} -- label -> { e, at }
local lastNotice, fresh = {}, nil

local function gfn(n) return rawget(_G, n) end
local function ci(n) local t = rawget(_G, "C_ChatInfo"); if type(t) == "table" then return t[n] end end
local function wuberName() local W = L.W(); return (W and L.str(W.CHANNEL)) or "WuberNet" end

local function indexOf(name)
	local i = L.num(L.call(gfn("GetChannelName"), name))
	if i and i > 0 then return i end
	return 0
end

local function joined()
	local out, fn = {}, gfn("GetChannelList")
	if type(fn) ~= "function" then return out end
	local res = { pcall(fn) }
	if not res[1] then return out end
	for i = 2, #res, 3 do
		local idx, name = L.num(res[i]), L.str(res[i + 1])
		if idx and name then out[#out + 1] = { index = idx, name = name } end
	end
	return out
end

-- One channel of the character's that is neither Wuber's nor the Lab's: a game channel first.
local function workingChannel()
	local any
	for _, c in ipairs(joined()) do
		local low = c.name:lower()
		if not low:find("^wuber") and not low:find("^wlab") and indexOf(c.name) > 0 then
			if GAME[low:match("^(%a+)") or ""] then return c.name, "game" end
			any = any or c.name
		end
	end
	return any, "custom"
end

local function ownSet()
	local set = {}
	local function add(n) local k = L.Key(n); if k then set[k] = true end end
	for n in pairs(L.CAST or {}) do add(n) end
	for n in pairs(type(L.db) == "table" and type(L.db.chars) == "table" and L.db.chars or {}) do add(n) end
	add(L.me)
	return set
end

local function isMine(name)
	local set = ownSet()
	local whole, short = L.Key(name), L.Key(name:match("^([^%-]+)"))
	return (whole and set[whole]) or (short and set[short]) or false
end

-- The display list's row for a channel number: its row index and member count (nil when the game gives none).
local function displayRow(idx)
	local info = gfn("GetChannelDisplayInfo")
	if type(info) ~= "function" then return nil end
	for i = 1, L.num(L.call(gfn("GetNumDisplayChannels"))) or 30 do
		local ok, _, header, _, number, count = pcall(info, i)
		if ok and L.plain(header) ~= true and L.num(number) == idx then
			count = L.num(count)
			return i, (count and count > 0) and count or nil
		end
	end
end

-- Member count and the roster's owner, from whichever call this client answers: count, how, owner name.
local function readMembers(idx)
	local row, count = displayRow(idx)
	local how, owner = count and "channel list" or nil, nil
	-- (17 Dec 2026) the roster and member calls only where channel tests may run (ChanGuard.lua), and only on the pane's
	-- own row for this number (a chat number given as a row named a game channel and dropped it)
	if not (L.ChanGuard and L.ChanGuard.allowed("member count", true)) or not row then return count, how, owner end
	local roster = ci("GetChannelRosterInfo") or gfn("GetChannelRosterInfo")
	if type(roster) == "function" then
		local rows = 0
		for i = 1, 1000 do
			local ok, a, b = pcall(roster, row, i)
			if not ok then break end
			local name, isOwner = L.plain(a), L.plain(b)
			if type(name) == "table" then name, isOwner = name.name, name.owner end
			if not L.str(name) then break end
			rows = rows + 1
			if isOwner == true then owner = L.str(name) end
		end
		if not count and rows > 0 then count, how = rows, "roster" end
	end
	if not count then
		local n = L.num(L.call(gfn("GetNumChannelMembers"), row))
		if n and n > 0 then count, how = n, "member call" end
	end
	return count, how, owner
end

local function ownerFlags(label, owner)
	if not owner then return "owner=none shown" end
	local key = L.Key(owner) or owner
	local before = lastOwner[label]
	lastOwner[label] = key
	local changed = before == nil and "first look" or (before ~= key and "yes" or "no")
	return string.format("owner-is-mine=%s owner-changed=%s", isMine(owner) and "yes" or "no", changed)
end

-- Whether the game may be asked about a channel: Wuber's or the Lab's own names only, never one of the player's.
local function askable(name)
	local low = type(name) == "string" and name:lower() or ""
	return low:find("^wuber") ~= nil or low:find("^wlab") ~= nil
end
P.askable = askable

-- Writes "cap <label> count=... owner-..." (the member count) for a channel, after asking the game.
local function note(label, name)
	if not askable(name) then return end
	-- (17 Dec 2026) and only where channel tests may run (ChanGuard.lua): never on the live game without /lab chantests on
	if not (L.ChanGuard and L.ChanGuard.allowed("owner ask", true)) then return end
	local low = name:lower()
	if pending[low] then return end
	local function write(count, how, owner)
		local members = count and (tostring(count) .. " (" .. how .. ")") or "unknown"
		L.Log("chan", string.format("cap %s count=%s %s", label, members, ownerFlags(label, owner)))
	end
	local function gone()
		pending[low] = nil
		L.Log("chan", "cap " .. label .. " count=unknown owner=unknown (not in it)")
	end
	if indexOf(name) == 0 then return gone() end
	local ask = { listed = 0 }
	pending[low] = ask
	L.call(gfn("DisplayChannelOwner"), name)
	L.After(P.READ_AFTER, function()
		local idx = indexOf(name)
		if idx == 0 then return gone() end
		local count, how, owner = readMembers(idx)
		if count then
			pending[low] = nil
			return write(count, how, ask.owner or owner)
		end
		L.call(gfn("ListChannelByName"), name)
		L.After(P.LIST_WAIT, function()
			pending[low] = nil
			write(ask.listed > 0 and ask.listed or nil, "name list", ask.owner or owner)
		end)
	end)
end

-- One join or refusal: its line at once, then the notes.
local function happened(label, name, what)
	local now, last = L.Now(), lastEvent[label]
	if last and last.e == what and now - last.at < 5 then return end
	lastEvent[label] = { e = what, at = now }
	L.Log("chan", "cap " .. label .. " " .. what)
	note(label, name)
	if label ~= WORKING then
		local other, kind = workingChannel()
		if other then
			L.Log("chan", "cap " .. WORKING .. " is a " .. kind .. " channel") -- (never asked about: see the top)
		else
			L.Log("chan", "cap " .. WORKING .. " none joined")
		end
	end
end

-- Which watched channel a notice is about: label, name.
local function watched(chan, base)
	local c, b = L.str(chan), L.str(base)
	local names = { { "WuberNet", wuberName() } }
	if fresh then names[#names + 1] = { FRESH, fresh } end
	for _, n in ipairs(names) do
		local want = n[2]:lower()
		local tail = c and c:lower():gsub("^%d+%.%s*", "")
		if (b and b:lower() == want) or tail == want then return n[1], n[2] end
	end
end

local function onNotice(text, who, _, chan, _, _, _, _, base)
	local word = L.str(text)
	word = (word and #word <= 40 and word:match("^[%w_]+$")) and word or "other"
	if word == "CHANNEL_OWNER" then
		local b = L.str(base) or L.str(chan)
		local ask = b and pending[b:lower():gsub("^%d+%.%s*", "")]
		if ask then ask.owner = L.str(who) end
		return
	end
	local label, name = watched(chan, base)
	if not label then return end
	lastNotice[label] = { word = word, at = L.Now() }
	if JOINED[word] then happened(label, name, "joined (" .. word .. ")")
	elseif word == "OWNER_CHANGED" then happened(label, name, "owner changed")
	elseif not OTHER[word] then happened(label, name, "refused: " .. word) end
end

local function onList(text, _, _, chan, _, _, _, _, base)
	local b = L.str(base) or L.str(chan)
	local ask = b and pending[b:lower():gsub("^%d+%.%s*", "")]
	local s = L.str(text)
	if not ask or not s then return end
	for part in s:gmatch("[^,]+") do
		if part:find("%S") then ask.listed = ask.listed + 1 end
	end
end

-- Keeps the answers to the probe's own questions, and everything about the fresh channel, out of the chat windows.
local function hide(_, event, text, _, _, chanString, _, _, _, _, chanBase)
	local b = L.str(chanBase) or L.str(chanString)
	if not b then return false end
	b = b:lower():gsub("^%d+%.%s*", "")
	if fresh and b == fresh:lower() then return true end
	if pending[b] and (event == "CHAT_MSG_CHANNEL_LIST" or L.str(text) == "CHANNEL_OWNER") then return true end
	return false
end

-- A join call that leaves no channel and no notice is a refusal too.
local function onJoinCall(channel)
	local s = L.str(channel)
	if not s then return end
	local label, name = watched(s, s)
	if not label then return end
	local at = L.Now()
	L.After(P.SILENT_AFTER, function()
		local n = lastNotice[label]
		if indexOf(name) == 0 and not (n and n.at >= at) then happened(label, name, "refused: no notice, not joined") end
	end)
end

-- Old test channels still in the saved list: left once a login by ChanGuard.lua (a test channel's name only, never
-- anything else; it also covers the Lab Bar's zzSlot / zzAutoTest / WuberCheckA and the Lab's WLabF names).
function P.leaveLeftovers() return L.ChanGuard and L.ChanGuard.cleanup() or 0 end

local function tryFresh()
	if type(gfn("JoinTemporaryChannel")) ~= "function" or type(gfn("LeaveChannelByName")) ~= "function" then return end
	local W = L.W()
	if W and type(W.InCombat) == "function" and L.call(W.InCombat) == true then L.After(30, tryFresh) return end
	if #joined() >= P.MAX_CHANNELS then L.Log("chan", "cap " .. FRESH .. " skipped: no free channel slot") return end
	-- (17 Dec 2026: never on a streaming character, and on the live game only with /lab chantests on: ChanGuard.lua)
	local G = L.ChanGuard
	if not (G and G.allowed("fresh name")) then return end
	local stamp = L.num(L.call(gfn("time"))) or math.floor(L.Now())
	fresh = "WLabF" .. tostring(stamp % 1000000) .. tostring(math.random(10, 99))
	local name = fresh
	G.join(name)
	onJoinCall(name) -- (the hook below is not there on a client without hooksecurefunc; a second look is collapsed)
	L.After(P.FRESH_STAY, function()
		G.leave(name)
		L.After(5, function() if fresh == name then fresh = nil end end)
	end)
end

L.On("CHAT_MSG_CHANNEL_NOTICE", onNotice)
L.On("CHAT_MSG_CHANNEL_NOTICE_USER", onNotice)
L.On("CHAT_MSG_CHANNEL_LIST", onList)

L.OnLogin(function()
	if type(L.KINDS) == "table" then L.KINDS.chan = L.KINDS.chan or "Wuber channel state and rejoin" end
	local add = gfn("ChatFrame_AddMessageEventFilter")
	for _, event in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_LIST" }) do
		L.call(add, event, hide)
	end
	L.Hook("JoinTemporaryChannel", onJoinCall)
	L.Hook("JoinChannelByName", onJoinCall)
	-- a join made before the Lab heard anything (or a /reload): look once
	L.After(P.SNAPSHOT_AT, function()
		local name = wuberName()
		if indexOf(name) > 0 then
			happened("WuberNet", name, "joined (there at " .. P.SNAPSHOT_AT .. " s)")
		else
			local n = lastNotice["WuberNet"]
			happened("WuberNet", name, "not joined at " .. P.SNAPSHOT_AT .. " s, last notice " .. (n and n.word or "none"))
		end
	end)
	L.After(P.FRESH_AT, tryFresh)
end)
