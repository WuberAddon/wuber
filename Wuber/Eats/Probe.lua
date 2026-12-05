-- Module: Eats.Probe
-- Purpose: The Wuber Eats login probe (the Eats design, "Answer 1" B): at PLAYER_LOGIN + Eats.TUNE.probeDelay seconds it
--   checks type() of each call Eats needs and pcalls the read-only ones once, every answer through W.Plain (a secret or
--   missing value counts as missing). A core call failing (addon messages, GetItemCount, UnitClass) makes Eats
--   unavailable on this client; a non-core one sets its fallback flag false for the later Eats modules. Kept for the
--   session only (Eats.probe), never saved. No protected call, nothing sent.
-- API: Eats.probe, Eats.probeRun, Eats.PROBE_ITEM
-- Internals: CHECKS, look, call, record
-- Uses: Eats.Core, Eats.Switch
-- Later: UI.Eats.Card (shows Eats.probe under Details)
-- Events: listens login; fires EATS ("off" when a core call fails)
-- Standalone: no
-- Test: tests/eats/probe_test.lua
-- From: new in Wuber 2.6.0
--
-- Eats.probe = { ran = true, state = "on" | "unavailable", reason = nil | "addon" | "item" | "class",
--   results = { { name, result }, ... } (result: "ok", "nil", "missing", "error", "secret"),
--   itemNames, position, tradeRead, distance = true | false (false: that item's fallback, design table C) }
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Probe", { "Eats.Core", "Eats.Switch" })
if not Eats.ENABLED then return end

Eats.PROBE_ITEM = 5350 -- Conjured Water (UNVERIFIED id: design section 1)

-- a function of the game by name ("GetItemCount" or "C_Map.GetBestMapForUnit"), or nil
local function look(name)
	local ns, fname = name:match("^([%w_]+)%.([%w_]+)$")
	if ns then
		local t = W.Plain(rawget(_G, ns))
		local f = type(t) == "table" and W.Plain(t[fname]) or nil
		return type(f) == "function" and f or nil
	end
	local f = W.Plain(rawget(_G, name))
	return type(f) == "function" and f or nil
end

-- the item calls: C_Item's when the client has it, else the global
local function itemCall(fname)
	local ci = W.Plain(rawget(_G, "C_Item"))
	local f = type(ci) == "table" and W.Plain(ci[fname]) or nil
	if type(f) == "function" then return f end
	return look(fname)
end

-- one pcall: "ok", "nil" (no answer), "error" or "secret"; pick(...) chooses the value that matters
local function call(fn, pick, ...)
	local res = { pcall(fn, ...) }
	if not res[1] then return "error" end
	local v = pick(unpack(res, 2, 4))
	if v == nil then return "nil" end
	if W.Plain(v) == nil then return "secret" end
	return "ok"
end
local function first(a) return a end
local function second(_, b) return b end

-- one probe; returns the table it fills (Eats.probe)
function Eats.probeRun()
	local p = { ran = true, state = "on", results = {}, itemNames = true, position = true, tradeRead = true, distance = true }
	local function record(name, result) p.results[#p.results + 1] = { name, result } return result end
	local function core(name, result, reason)
		record(name, result)
		if result ~= "ok" and p.state ~= "unavailable" then p.state, p.reason = "unavailable", reason end
	end
	-- core: addon messages (present), the item count (a number), the player's class (a class file name)
	core("C_ChatInfo.SendAddonMessage", look("C_ChatInfo.SendAddonMessage") and "ok" or "missing", "addon")
	local count = itemCall("GetItemCount")
	local cr = count and call(count, first, Eats.PROBE_ITEM) or "missing"
	if cr == "ok" then
		local _, n = pcall(count, Eats.PROBE_ITEM)
		if type(W.Plain(n)) ~= "number" then cr = "nil" end
	end
	core("GetItemCount", cr, "item")
	local unitClass = look("UnitClass")
	local cl = unitClass and call(unitClass, second, "player") or "missing"
	if cl == "ok" then
		local _, _, file = pcall(unitClass, "player")
		if type(W.Plain(file)) ~= "string" then cl = "nil" end
	end
	core("UnitClass", cl, "class")
	-- non-core: item names (nil is normal: the name comes with GET_ITEM_INFO_RECEIVED), positions, the trade read, distance
	local info = itemCall("GetItemInfo")
	local ir = record("GetItemInfo", info and call(info, first, Eats.PROBE_ITEM) or "missing")
	if ir ~= "ok" and ir ~= "nil" then p.itemNames = false end
	local best = look("C_Map.GetBestMapForUnit")
	local br = record("C_Map.GetBestMapForUnit", best and call(best, first, "player") or "missing")
	if br ~= "ok" and br ~= "nil" then p.position = false end
	local pos = look("C_Map.GetPlayerMapPosition")
	if not pos then
		record("C_Map.GetPlayerMapPosition", "missing")
		p.position = false
	elseif br == "ok" then
		local _, map = pcall(best, "player")
		local pr = record("C_Map.GetPlayerMapPosition", call(pos, first, W.Plain(map), "player"))
		if pr ~= "ok" and pr ~= "nil" then p.position = false end
	end
	if not look("GetTradePlayerItemInfo") then p.tradeRead = false end
	record("GetTradePlayerItemInfo", p.tradeRead and "ok" or "missing")
	if not look("CheckInteractDistance") then p.distance = false end
	record("CheckInteractDistance", p.distance and "ok" or "missing")
	return p
end

W.OnLogin(function()
	W.After(Eats.TUNE.probeDelay, function()
		Eats.Safe("probe", function()
			local was = Eats.IsOn()
			Eats.probe = Eats.probeRun()
			if was and not Eats.IsOn() then W.Fire("EATS", "off") end
			if type(Eats.RefreshCard) == "function" then Eats.RefreshCard() end
		end)
	end)
end)
