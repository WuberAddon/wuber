-- Module: Net.Slots
-- Purpose: How many of the game's chat channel slots this character has free (2.6.5), and the one-time chat tip when
--   fewer than 3 are free (the maintainer's approved words, 13 Dec 2026). Free is the game's limit (20, or the number of
--   the game's own "you can only be in N channels" line once seen) less the channels that are not Wuber's own: Wuber's
--   never count against the player. Reads the game's channel list and that one system line only: nothing is joined,
--   left or sent. The tip waits for the login to settle (the game's channels and Wuber's own come in late), never
--   shows in a fight, shows at most once per character (the saved flag `slotTipShown`) and not at all with tips off.
-- API: W.FreeChannelSlots
-- Internals: SLOTS (the constants)
-- Uses: Core.Base, Core.Runtime
-- Later: (none)
-- Events: listens CHAT_MSG_SYSTEM (the game's own channel limit line, by the client's own string); W.OnLogin,
--   W.AfterCombat
-- Standalone: no
-- Test: tests/net/slot_words_265_test.lua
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
}
Mod.SLOTS = SLOTS

local limitSeen -- N of the game's own limit line, once seen this session

-- Wuber's own channels: WuberNet, its other names (all start with "Wuber") and the Wuber community's.
local function ours(name)
	name = name:lower():gsub("^%d+%.%s*", "")
	if name:find("^wuber") then return true end
	return W.IsCommunityChannel ~= nil and W.IsCommunityChannel(nil, name) == true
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
	if W.db and W.db.tipsOn == false then return end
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
