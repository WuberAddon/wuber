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
--   (3.0.0) "refused": every name it may try refused the player (Net.ChannelSlots shutOut). Only a full log out clears them, so the
--   line says that, and the clock says it once in chat too: a driver may have only the big button on the screen.
-- API: W.FreeChannelSlots, W.ChannelNote
-- Internals: SLOTS (the constants)
-- Uses: Core.Base, Core.Runtime
-- Later: Net.Base (isOurChannel), Net.Channels (mayJoin), Net.ChannelSlots (on, inUse, tester, shutOut): read only, on the clock
-- Events: listens CHAT_MSG_SYSTEM (the game's own channel limit line, by the client's own string), PLAYER_ENTERING_WORLD
--   (a login or /reload starts the quiet time again); W.OnLogin, W.AfterCombat
-- Standalone: no
-- Test: tests/net/slot_words_265_test.lua, tests/net/channel_note_test.lua, tests/net/channel_stuck_300_test.lua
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
local toldRefused = false    -- "refused" was said in chat since the login or /reload
local lookedAt               -- when the clock last looked

W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	if isInitialLogin or isReloadingUi then quietFrom, offSince, fullSince, note = GetTime(), nil, nil, nil end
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
		offSince, fullSince = nil, nil
		return nil
	end
	offSince = offSince or t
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

local function refusedLine()
	return W.L["The game won't let you into Wuber's channels. Log out to the character screen and back in."]
end

-- The clock: every second while something is amiss, every LOOK s while all is well. The line never comes up in a fight, and a
-- fight that starts while it is up does not take it away and bring it back.
local function follow()
	local t = GetTime()
	if not offSince and lookedAt and t - lookedAt < SLOTS.LOOK then return end
	lookedAt = t
	local why = trouble()
	if why and not note and W.InCombat() then return end
	note = why
	if why == "refused" and not toldRefused then
		toldRefused = true
		W.Print(refusedLine())
	end
end

W.OnLogin(function() W.Every(1, follow) end)

-- The line, in the player's language, or nil (nearly always). Every screen that shows it asks here; asking changes nothing.
function W.ChannelNote()
	if note == "full" then return W.L["Too many chat channels for Wuber. Leave one: type /leave and its number."], note end
	if note == "refused" then return refusedLine(), note end
	if note == "kept" then return W.L["Wuber isn't on its channel. It keeps trying; whispers still work."], note end
	return nil
end
