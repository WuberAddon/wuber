-- Module: Net.Slots
-- Purpose: How many of the game's chat channel slots this character has free (2.6.5), and the one-time chat tip when
--   fewer than 3 are free (the maintainer's approved words, 13 Dec 2026). Free is the game's limit (20, or the number of
--   the game's own "you can only be in N channels" line once seen) less the channels that are not Wuber's own: Wuber's
--   never count against the player. Reads the game's channel list and that one system line only: nothing is joined,
--   left or sent. The tip waits for the login to settle (the game's channels and Wuber's own come in late), never
--   shows in a fight, shows at most once per character (the saved flag `slotTipShown`). (3.0.0) It is a line in chat, no
--   card: it also comes to a player whose saved data say "tips off" (2.9.10 wrote that for everyone; there is no switch any more).
--   (2.8) W.ChannelNote: the one calm line the window shows while Wuber cannot get on its own channel (the chat list is
--   full, or it is kept off longer than the normal wait). (3.0) A clock follows it, asking changes nothing; nothing is joined or left.
--   (4.2.1) "refused": the game refuses the player Wuber's names (Mod.refused). No words for it, in the window or in chat: the old line told the player to
--   log out, which mended nothing and cost a driver every other channel held. Those channels, whispers and the lists that others pass on still bring
--   riders and drivers together, and Wuber keeps trying by itself.
-- API: W.FreeChannelSlots, W.ChannelNote, Mod.refused
-- Internals: SLOTS (the constants)
-- Uses: Core.Base, Core.Runtime
-- Later: Net.Base (isOurChannel, turnedAway), Net.Channels (mayJoin, isName, Names, state), Net.ChannelSlots (on, inUse, tester, shutOut):
--   read only, on the clock and for UI.Driver.Reach
-- Events: listens CHAT_MSG_SYSTEM (the game's own channel limit line, by the client's own string), PLAYER_ENTERING_WORLD
--   (a login or /reload starts the quiet time again); W.OnLogin, W.AfterCombat
-- Standalone: no
-- Test: tests/net/slot_words_265_test.lua, tests/net/channel_note_test.lua, tests/net/channel_stuck_300_test.lua,
--   tests/v304/no_red_box_test.lua
-- From: new in Wuber 2.6.5
--
local _, W = ...
local Mod = W.Module("Net.Slots", { "Core.Base", "Core.Runtime" })

local SLOTS = {
	TOTAL = 20,  -- chat channels one character can be in (measured in game, 13 Dec 2026)
	-- the GlobalStrings name(s) of the game's "you can only be in N channels" line
	LIMIT_GLOBALS = { "ERR_TOO_MANY_CHAT_CHANNELS" },
	ENGLISH_LINE = "^You can only be in (%d+) channels at a time%.$", -- for a client without the global
	WANTED = 3,  -- free slots Wuber works best with
	SETTLE = 90, -- s after login: past the 60 s the channel join waits for the game's own channels
	LOOK = 5,    -- s between two looks while Wuber is on its channel
	FULL_FOR = 10, -- s the chat list has to stay full before the window says so (a join or a leave is on its way)
}
Mod.SLOTS = SLOTS

local limitSeen -- N of the game's own limit line, once seen this session

local function netMod(name) return type(W.modules) == "table" and W.modules[name] and W.Mod(name) or {} end

-- Wuber's own channels: WuberNet, its other names (Net.Base.isOurChannel) and the Wuber community's.
local function ours(name)
	name = name:lower():gsub("^%d+%.%s*", "")
	if W.IsCommunityChannel ~= nil and W.IsCommunityChannel(nil, name) == true then return true end
	if name:find("^wubernet%d*$") then return true end
	local isOurs = netMod("Net.Base").isOurChannel
	if isOurs then return isOurs(name) == true end
	return name:find("^wuber") ~= nil
end

-- Free chat channel slots: the limit less the channels in the game's list that are not Wuber's own. nil when the game
-- gives no list.
function W.FreeChannelSlots()
	if type(GetChannelList) ~= "function" then return nil end
	local res = { pcall(GetChannelList) }
	if not res[1] then return nil end
	local others = 0
	for i = 2, table.maxn(res), 3 do -- (ok, then id, name, disabled for each channel)
		local name = res[i + 1]
		if type(name) == "string" and not ours(name) then others = others + 1 end
	end
	return math.max(0, (limitSeen or SLOTS.TOTAL) - others)
end

-- The N of the game's limit line in this client's language, else nil. The client's string has the number as %d or
-- written into it; with no string at all, the English line measured in game is matched.
local function limitIn(text, fmt)
	if type(fmt) ~= "string" then return tonumber(text:match(SLOTS.ENGLISH_LINE)) end
	local p = fmt:gsub("%%%d%$([ds])", "%%%1") -- (positional forms: %1$d)
	local formatted = p:find("%d", 1, true)
	p = p:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	if formatted then
		p = p:gsub("%%d", "(%%d+)"):gsub("%%s", ".-")
	else
		p = p:gsub("%d+", "(%%d+)")
	end
	return tonumber(text:match("^" .. p .. "$"))
end

W.On("CHAT_MSG_SYSTEM", function(text)
	text = W.Str(text) -- (a line the client keeps secret is no limit line)
	if not text then return end
	for _, g in ipairs(SLOTS.LIMIT_GLOBALS) do
		local n = limitIn(text, _G[g])
		if n and n > 0 then limitSeen = n return end
	end
end)

local function tip()
	if W.InCombat() then
		W.AfterCombat(tip)
		return
	end
	local c = W.Char()
	-- (with the name still unknown W.Char() is not saved: the flag would be lost and the tip repeat)
	if not W.myKey or W.myKey == "?" or c.slotTipShown then return end
	local free = W.FreeChannelSlots()
	if not free or free >= SLOTS.WANTED then return end
	c.slotTipShown = true
	W.Print(W.Lf("Wuber works best with 3 free chat channel slots. You have %d free: leave a channel you don't use (type /leave and its number) for faster driver updates.", free))
end

W.OnLogin(function() W.After(SLOTS.SETTLE, tip) end)

---------------------------------------------------------------------------
-- The window's line while Wuber cannot get on its own channel
---------------------------------------------------------------------------

local quietFrom              -- the login or /reload the quiet time counts from
local offSince, fullSince    -- since when Wuber wants its channel and is not on it; since when the list is full as well
local note                   -- what the window says now: "full", "refused", "kept" or nil (the clock below)
local refusedOff = false     -- (4.2.1) the game refused the player a name since Wuber has been off its channel
local lookedAt               -- when the clock last looked

W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	if isInitialLogin or isReloadingUi then quietFrom, offSince, fullSince, note, refusedOff = GetTime(), nil, nil, nil, false end -- (4.2.1, refusedOff: a new start)
end)

-- Whether Wuber is where it wants to be: on the channel it speaks on, or (a rider) on any of Wuber's own names.
local function onChannel(CS)
	if W.OnNetwork() then return true end
	if CS.tester and CS.tester() then return false end -- (riders look for an open driver on that one name)
	local isOurs = netMod("Net.Base").isOurChannel or ours -- (a channel of the player's own that only starts with "Wuber" is none)
	local res = { pcall(GetChannelList) }
	for i = 2, table.maxn(res), 3 do
		local name = res[1] and res[i + 1]
		if type(name) == "string" and isOurs(name) then return true end
	end
	return false
end

-- (4.2.1) The names Wuber's channel can have for the player's faction, in small letters. They never change, so they are written down once: the question
-- below is asked every few seconds while a driver is open, and a new list each time was memory thrown away for nothing.
local walkNames = {} -- faction -> { [name] = true }
local function namesOf(C)
	local f = W.Faction() or ""
	if not walkNames[f] then
		walkNames[f] = {}
		for _, name in ipairs(C.Names()) do walkNames[f][name:lower()] = true end
	end
	return walkNames[f]
end

-- (4.2.1) Whether one of Wuber's names stands refused in the game's own channel list. The list comes as number, name, mark, number, name, mark and so
-- on, and is read just as it comes, without a table being made of it. A name with no mark that never refused a join can't be one: it is passed over.
local function listRefuses(B, C, got, ...)
	for i = 2, got and select("#", ...) or 0, 3 do
		local name, mark = select(i, ...)
		if (W.Plain(mark) == true or B.mayTurn(name)) and C.isName(name) and B.turnedAway(name) then return true end
	end
	return false
end

-- (4.2.1) Whether the game refuses the player one of Wuber's channel names now: it said so to the last join of one, one stands refused in the channel
-- list, or a refusal is written down. (A join that the game does not answer at all is another trouble: that one keeps its words.)
local function refusedNow()
	local B, C, CS = netMod("Net.Base"), netMod("Net.Channels"), netMod("Net.ChannelSlots")
	if CS.shutOut and CS.shutOut() then return true end
	if not (B.turnedAway and B.anyTurned and C.isName and C.Names and C.state) then return false end
	if listRefuses(B, C, pcall(GetChannelList)) then return true end
	local names = namesOf(C) -- (not gone through: hardly ever does one of them refuse anybody)
	for name in pairs(C.state().refused) do if names[name] then return true end end
	return B.anyTurned(names)
end

-- (4.2.1) The answer for everybody else (UI.Driver.Reach, UI.BugText, Eats.Mage): refused now, or once since Wuber has been off its channel. Between two
-- tries no name stands refused for a moment, and nothing has changed for the player.
function Mod.refused() return refusedOff or refusedNow() end

-- "full" (no room in the chat list for Wuber's channel), "refused" (every name it may try refused the player), "kept" (off it for
-- longer than the normal wait) or nil. Quiet for SETTLE s after a login or /reload, and it never comes up in a fight.
local function trouble()
	local t, CS = GetTime(), netMod("Net.ChannelSlots")
	quietFrom = quietFrom or t
	local walk = W.CHANNEL_CYCLE_ON == true
	-- (no channel list, no faction yet, or Wuber not in use: no channel is wanted, so none is missing)
	local wanted = type(GetChannelList) == "function" and (W.Faction() or "") ~= ""
		and not (walk and CS.on and CS.on() and not CS.inUse())
	local shut = wanted and CS.shutOut and CS.shutOut() -- (before onChannel: a rider's list holds the names that refused them too)
	if not wanted or not shut and onChannel(CS) then
		offSince, fullSince, refusedOff = nil, nil, false -- (4.2.1, refusedOff: on a channel again, or none is wanted: the refusal is over)
		return nil
	end
	offSince = offSince or t
	refusedOff = refusedOff or refusedNow() -- (4.2.1: remembered until Wuber is on a channel again)
	local C, full = netMod("Net.Channels"), false
	if walk and C.mayJoin then full = not C.mayJoin() else full = W.FreeChannelSlots() == 0 end
	if full then
		fullSince = fullSince or t
	elseif fullSince then
		offSince, fullSince = t, nil -- (a slot came free: the join is on its way, and gets the normal wait again)
	end
	if t - quietFrom < SLOTS.SETTLE then return nil end
	if full then return t - fullSince >= SLOTS.FULL_FOR and "full" or nil end
	if shut then return t - offSince >= SLOTS.FULL_FOR and "refused" or nil end
	return t - offSince >= SLOTS.SETTLE and "kept" or nil
end

-- The clock: every second while something is amiss, every LOOK s while all is well. The line never comes up in a fight, and a
-- fight that starts while it is up does not take it away and bring it back.
local function follow()
	local t = GetTime()
	if not offSince and lookedAt and t - lookedAt < SLOTS.LOOK then return end
	lookedAt = t
	local why = trouble()
	if why and not note and W.InCombat() then return end
	note = why -- (4.2.1: and nothing is said in chat any more: where the game refuses Wuber's names there is nothing that the player could do)
end

W.OnLogin(function() W.Every(1, follow) end)

-- The line, in the player's language, or nil (nearly always), and why Wuber is off its channel. Every screen that shows it asks here; asking
-- changes nothing. (4.2.1) "refused" has no line any more, only the reason: nothing there is the player's to mend.
function W.ChannelNote()
	if note == "full" then return W.L["Too many chat channels for Wuber. Leave one: type /leave and its number."], note end
	if note == "refused" or note == "kept" and refusedOff then return nil, "refused" end
	if note == "kept" then return W.L["Wuber isn't on its channel. It keeps trying; whispers still work."], note end
	return nil
end
