-- Module: Net.Slots
-- Purpose: How many of the game's chat channel slots this character has free (2.6.5), and the one-time chat tip when
--   fewer than 3 are free (the maintainer's approved words, 13 Dec 2026). Reads the game's channel list only: nothing is
--   joined, left or sent. The tip waits for the login to settle (the game's channels and Wuber's own come in late), never
--   shows in a fight, shows at most once per character (the saved flag `slotTipShown`) and not at all with tips off.
-- API: W.FreeChannelSlots
-- Internals: SLOTS (the constants)
-- Uses: Core.Base, Core.Runtime
-- Later: (none)
-- Events: listens (none; W.OnLogin, W.AfterCombat)
-- Standalone: no
-- Test: tests/net/channel_slots_265_test.lua
-- From: new in Wuber 2.6.5
--
local _, W = ...
local Mod = W.Module("Net.Slots", { "Core.Base", "Core.Runtime" })

local SLOTS = {
	TOTAL = 10,  -- chat channels one character can be in
	WANTED = 3,  -- free slots Wuber works best with
	SETTLE = 90, -- s after login: past the 60 s the channel join waits for the game's own channels
}
Mod.SLOTS = SLOTS

-- Free chat channel slots (0..10): 10 minus the channels in the game's list. nil when the game gives no list.
function W.FreeChannelSlots()
	if type(GetChannelList) ~= "function" then return nil end
	local res = { pcall(GetChannelList) }
	if not res[1] then return nil end
	local joined = math.floor((table.maxn(res) - 1) / 3) -- (id, name, disabled for each channel)
	return math.max(0, SLOTS.TOTAL - joined)
end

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
