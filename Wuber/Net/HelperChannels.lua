-- Module: Net.HelperChannels
-- Purpose: What the Wuber Helper's file says about the hidden channel of this character's world (2.6.5): the name other
--   players last found working. One voice for where the channel walk starts, never a verdict.
-- API: W.HelperChannelHint
-- Internals: K, ownWorld, fresh, walkName, ownDead
-- Uses: (none: Core via W)
-- Events: (none)
-- Standalone: yes
-- Test: tests/net/helper_channels_265_test.lua
-- From: new in Wuber 2.6.5
--
-- The file (WuberHelperData, written by the Helper beside the v=1 driver list, which old readers keep reading):
--   channels["EU-PvE"]["H"] = { live = "WuberNet", dead = { ... }, made = <time> }
-- Only live and made are read. The dead list is not: a name is dead only by this client's own test.
--
-- W.HelperChannelHint(world) -> name or nil. world is Net.Channels' key, "ruleset|H" or "ruleset|A"; without one, this
-- character's. A name comes back only when the entry is at most K.MAX_AGE old, the name has the shape of that faction's
-- walk (WuberNet, or Wuber + letters + the faction letter + an optional number) and this client has not itself saved
-- it as dead in that world (WuberDB.chanCycle.worlds[world].dead). Read only: nothing is saved or sent. Without the
-- Helper it is always nil.
-- For the caller: a driver starts no lower than this name's place in her walk (beside her own saved name); a rider
-- uses it only when she has no saved name of her own.

local _, W = ...
W.Module("Net.HelperChannels", {})

local K = {
	MAX_AGE = 86400, -- the file's news is good for a day
	SKEW = 3600, -- a "made" further ahead of this PC's clock than this is not believed
	NAME_MAX = 16,
}

local function ownWorld()
	local rs = type(W.Ruleset) == "function" and W.Ruleset() or nil
	local f = type(W.Faction) == "function" and W.Faction() or nil
	if type(rs) ~= "string" or type(f) ~= "string" then return nil end
	return rs .. "|" .. f
end

local function fresh(made)
	if type(made) ~= "number" or made <= 0 then return false end
	local age = time() - made
	return age <= K.MAX_AGE and age >= -K.SKEW -- (false for a "not a number" too)
end

local function walkName(name, faction)
	if type(name) ~= "string" or #name > K.NAME_MAX then return false end
	local low = name:lower()
	return low == "wubernet" or low:match("^wuber%a+" .. faction:lower() .. "%d*$") ~= nil
end

local function ownDead(world, name)
	local t = type(W.db) == "table" and W.db.chanCycle
	t = type(t) == "table" and t.worlds
	t = type(t) == "table" and t[world]
	t = type(t) == "table" and t.dead
	return type(t) == "table" and t[name:lower()] ~= nil
end

function W.HelperChannelHint(world)
	if world == nil then world = ownWorld() end
	if type(world) ~= "string" then return nil end
	local ruleset, faction = world:match("^([^|]+)|([HA])$")
	if not ruleset then return nil end
	local t = rawget(_G, "WuberHelperData")
	t = type(t) == "table" and t.channels
	t = type(t) == "table" and t[ruleset]
	t = type(t) == "table" and t[faction]
	if type(t) ~= "table" or not fresh(t.made) then return nil end
	local name = t.live
	if not walkName(name, faction) or ownDead(world, name) then return nil end
	return name
end
