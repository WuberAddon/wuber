-- Module: Net.ForYou
-- Purpose: local-only "For you" suggestions (2.6.3): Hearthstone on cooldown -> bind city, and
--   quest counts per zone matched to Wuber places/drivers. Never sends anything; never keeps quest titles.
-- API: W.ForYou, W.ForYouInvalidate, W.PolestarHandins, W.PolestarState
-- Internals: HEARTH_ITEM_ID, CACHE_TTL, MAX_ITEMS, MAX_QUESTS, MAX_ENDS, MAX_SPAWNS,
--   hearthOnCooldown, homeSuggestion, resolveZone, questSuggestions, handinSuggestion,
--   bestOpenDriver, openDriverForPlace, buildSuggestions, invalidate, polestar, placeOf, spawnOf
-- Uses: Core.Places, Net.Base, Net.Beacons, Net.DriverList
-- Later: UI.Rider.Home (05a/05b)
-- Events: listens QUEST_LOG_UPDATE, BAG_UPDATE_COOLDOWN, DRIVERS; fires (none)
-- Standalone: no
-- Test: tests/net/for_you_test.lua
-- From: new in Wuber 2.6.3

local _, W = ...
local Mod = W.Module("Net.ForYou", { "Core.Places", "Net.Base", "Net.Beacons", "Net.DriverList" })

local plain, str, num = W.Plain, W.Str, W.Num

local HEARTH_ITEM_ID = 6948
local CACHE_TTL = 10
local MAX_ITEMS = 3
local MAX_QUESTS, MAX_ENDS, MAX_SPAWNS = 30, 3, 8

local cache = {}
local lastBuildAt = -1000
local dirty = true
local polestarBroken = false
local polestarCache = {}

local function now()
	if type(GetTime) == "function" then
		return num(GetTime()) or 0
	end
	return 0
end

-- (3.0.0) The driver a suggestion shows: never one with a very low fare (W.DriverList.Quiet), as if nobody drove there.
local function bestOpenDriver(matchFn)
	if W.DriverList and type(W.DriverList.Sorted) == "function" then
		local list = W.DriverList.Sorted("best", {
			match = function(d)
				return type(d) == "table" and d.state == "open" and not W.DriverList.Quiet(d) and matchFn(d)
			end,
		})
		return list[1]
	end
	if type(W.DriversSorted) == "function" then
		for _, d in ipairs(W.DriversSorted()) do
			if type(d) == "table" and d.state == "open" and matchFn(d) then
				return d
			end
		end
	end
	return nil
end

local function hearthOnCooldown()
	local getCd
	if type(GetItemCooldown) == "function" then
		getCd = GetItemCooldown
	elseif type(C_Container) == "table" and type(C_Container.GetItemCooldown) == "function" then
		getCd = C_Container.GetItemCooldown
	elseif type(C_Item) == "table" and type(C_Item.GetItemCooldown) == "function" then
		getCd = C_Item.GetItemCooldown
	end
	if type(getCd) ~= "function" then return false end
	local ok, s, d = pcall(getCd, HEARTH_ITEM_ID)
	if not ok then return false end
	local start, dur = num(s), num(d)
	if not start or not dur then return false end
	local t = now()
	return start > 0 and dur > 1.5 and (start + dur) > t
end

local function homeSuggestion()
	if type(GetBindLocation) ~= "function" then return nil end
	local ok, rawBind = pcall(GetBindLocation)
	local bind = ok and str(rawBind) or nil
	if not bind then return nil end
	local place = type(W.ExactPlace) == "function" and W.ExactPlace(bind) or nil
	if not place then return nil end
	if type(W.AlreadyAt) == "function" and W.AlreadyAt(place.name) then return nil end
	if not hearthOnCooldown() then return nil end
	local driver = bestOpenDriver(function(d)
		if d.dest == place.name then return true end
		return type(W.ExactPlace) == "function" and W.ExactPlace(d.dest) == place
	end)
	return {
		kind = "home",
		place = place.name,
		count = 1,
		driver = driver,
	}
end

-- Resolves a quest log header name to { name, norm, mapID } if W.PLACES knows that zone,
-- or nil if the zone is unknown.
local function resolveZone(headerName)
	if type(W.NormPlace) ~= "function" or type(W.PLACES) ~= "table" then return nil end
	local normH = W.NormPlace(headerName)
	if normH == "" then return nil end
	local zp = type(W.ExactPlace) == "function" and W.ExactPlace(headerName) or nil
	if zp then
		if zp.kind == "zone" or zp.kind == "city" then
			return { name = zp.name, norm = W.NormPlace(zp.name), mapID = zp.mapID }
		end
		if zp.zone then
			return { name = zp.zone, norm = W.NormPlace(zp.zone), mapID = zp.mapID }
		end
		return { name = zp.name, norm = W.NormPlace(zp.name), mapID = zp.mapID }
	end
	for _, p in ipairs(W.PLACES) do
		if p.zone and W.NormPlace(p.zone) == normH then
			return { name = p.zone, norm = normH, mapID = nil }
		end
	end
	return nil
end

local function placeMatchesZone(dest, zone)
	if type(dest) ~= "string" then return false end
	if W.NormPlace(dest) == zone.norm then return true end
	local dp = type(W.ExactPlace) == "function" and W.ExactPlace(dest) or nil
	if not dp then return false end
	if dp.kind ~= "zone" and dp.kind ~= "town" and dp.kind ~= "city" then return false end
	if zone.mapID and dp.mapID and dp.mapID == zone.mapID then return true end
	if dp.zone and W.NormPlace(dp.zone) == zone.norm then return true end
	return W.NormPlace(dp.name) == zone.norm
end

local function questSuggestions()
	if type(C_QuestLog) ~= "table" then return {}, {} end
	local nfn, ifn = C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo
	if type(nfn) ~= "function" or type(ifn) ~= "function" then return {}, {} end
	local okN, rawEntries = pcall(nfn)
	local entries = okN and num(rawEntries) or nil
	if not entries or entries <= 0 then return {}, {} end

	local byZone = {}
	local ids = {}
	local currentHeader = nil
	for i = 1, math.min(entries, 200) do
		local okI, rawInfo = pcall(ifn, i)
		local info = okI and plain(rawInfo) or nil
		if type(info) == "table" then
			if plain(info.isHeader) == true then
				currentHeader = str(info.title)
			else
				local qid = num(plain(info.questID))
				if qid then ids[#ids + 1] = qid end
				if currentHeader then
					local zone = resolveZone(currentHeader)
					if zone then
						local entry = byZone[zone.name]
						if not entry then
							entry = { zone = zone, count = 0 }
							byZone[zone.name] = entry
						end
						entry.count = entry.count + 1
					end
				end
			end
		end
	end

	local out = {}
	for _, entry in pairs(byZone) do
		local z = entry.zone
		local driver = bestOpenDriver(function(d)
			return placeMatchesZone(d.dest, z)
		end)
		local place = driver and driver.dest or z.name
		out[#out + 1] = {
			kind = "quests",
			place = place,
			count = entry.count,
			driver = driver,
		}
	end

	table.sort(out, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		local da, db = a.driver ~= nil, b.driver ~= nil
		if da ~= db then return da end
		return tostring(a.place) < tostring(b.place)
	end)
	return out, ids
end

local function addonLoaded(name)
	local f = (type(C_AddOns) == "table" and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if type(f) ~= "function" then return false end
	local ok, a, b = pcall(f, name)
	if not ok then return false end
	if b ~= nil then return plain(a) == true and plain(b) == true end
	return plain(a) == true
end

local function polestar()
	if polestarBroken or W.InCombat() then return nil end
	if not addonLoaded("Polestar") then return nil end
	local P = rawget(_G, "Polestar")
	if type(P) ~= "table" then return nil end
	local api, compat = P.API, P.Compat
	if type(api) ~= "table" or api.version ~= 1 then return nil end
	if type(compat) ~= "table" or type(compat.IsQuestReadyForTurnIn) ~= "function" then return nil end
	return P
end

local function failPolestar()
	polestarBroken = true
	polestarCache = {}
end

local function boundedNumber(v, lo, hi)
	if type(v) ~= "number" or v ~= v or v < lo or v > hi then return nil end
	return v
end

local function spawnOf(rec, side, here)
	if type(rec) ~= "table" or type(rec.spawns) ~= "table" then return nil end
	local fac = rec.faction
	if type(fac) == "string" and fac ~= "AH" and side and not fac:find(side, 1, true) then return nil end
	local best
	for i = 1, math.min(#rec.spawns, MAX_SPAWNS) do
		local s = rec.spawns[i]
		if type(s) == "table" and s.f == nil then
			local map = boundedNumber(s.map, 1, 1e6)
			local x = boundedNumber(s.x, 0, 100)
			local y = boundedNumber(s.y, 0, 100)
			if map and x and y and (not best or (here and map == here and best[1] ~= here)) then
				best = { map, x / 100, y / 100 }
			end
		end
	end
	if best then return best[1], best[2], best[3] end
end

local function placeOf(P, id, side, here)
	local C = P.Codex
	if type(C) ~= "table" or type(C.IsLoaded) ~= "function" or C.IsLoaded() ~= true then return nil end
	local q = C.Quest(id)
	local ends = type(q) == "table" and q["end"]
	if type(ends) ~= "table" then return nil end
	local npcs = type(ends.npc) == "table" and ends.npc or nil
	if npcs then
		for i = 1, math.min(#npcs, MAX_ENDS) do
			local map, x, y = spawnOf(C.Npc(npcs[i]), side, here)
			if map then return map, x, y end
		end
	end
	local objs = type(ends.object) == "table" and ends.object or nil
	if objs then
		for i = 1, math.min(#objs, MAX_ENDS) do
			local map, x, y = spawnOf(C.Object(objs[i]), side, here)
			if map then return map, x, y end
		end
	end
end

-- Ready quest hand-in places read from Polestar's Codex when already loaded (never triggers a load).
function W.PolestarHandins(ids)
	local out = {}
	local P = polestar()
	if not (P and type(ids) == "table") then return out end
	local side = W.Faction()
	if side == "" then side = nil end
	local here = W.MyPosition()
	local ok = pcall(function()
		for i = 1, math.min(#ids, MAX_QUESTS) do
			local id = ids[i]
			if type(id) == "number" and P.Compat.IsQuestReadyForTurnIn(id) == true then
				local hit = polestarCache[id]
				if hit == nil then
					local map, x, y = placeOf(P, id, side, here)
					if map then
						hit = { map, x, y }
						polestarCache[id] = hit
					end
				end
				if hit then
					local p = W.PlaceAt(hit[1], hit[2], hit[3])
					if p then
						out[#out + 1] = { id = id, place = p.name, map = hit[1], x = hit[2], y = hit[3] }
					end
				end
			end
		end
	end)
	if not ok then
		failPolestar()
		return {}
	end
	return out
end

-- Read-only Polestar availability check (no side effects).
function W.PolestarState()
	local P = polestar()
	if not P then return { present = addonLoaded("Polestar"), usable = false } end
	local C = P.Codex
	local codex = type(C) == "table" and type(C.IsLoaded) == "function" and C.IsLoaded() == true
	return { present = true, usable = true, version = P.API.version, codex = codex }
end

local function handinSuggestion(ids)
	local handins = W.PolestarHandins(ids)
	if #handins == 0 then return nil end
	local groups = {}
	for i = 1, #handins do
		local pName = handins[i].place
		local found
		for j = 1, #groups do
			if W.SamePlace(groups[j].place, pName) then
				found = groups[j]
				break
			end
		end
		if found then
			found.count = found.count + 1
		else
			groups[#groups + 1] = { place = pName, count = 1 }
		end
	end
	local best = groups[1]
	for i = 2, #groups do
		if groups[i].count > best.count then
			best = groups[i]
		end
	end
	local driver = bestOpenDriver(function(d)
		return W.SamePlace(d.dest, best.place)
	end)
	return {
		kind = "handin",
		place = best.place,
		count = best.count,
		driver = driver,
	}
end

local function openDriverForPlace(place)
	if type(place) ~= "string" or place == "" then return nil end
	local target = type(W.ExactPlace) == "function" and W.ExactPlace(place) or nil
	return bestOpenDriver(function(d)
		if d.dest == place then return true end
		return target ~= nil and type(W.ExactPlace) == "function" and W.ExactPlace(d.dest) == target
	end)
end

local function buildSuggestions()
	local out = {}
	local quests, ids = questSuggestions()
	local handin = handinSuggestion(ids)
	if handin then out[#out + 1] = handin end
	local t = W.Heading and type(W.Heading.Best) == "function" and W.Heading.Best(openDriverForPlace) or nil
	if t then
		local merged = false
		for i = 1, #out do
			if out[i].kind == "handin" and W.SamePlace(out[i].place, t.place) then
				out[i].next = true
				merged = true
				break
			end
		end
		if not merged and #out < MAX_ITEMS then
			out[#out + 1] = {
				kind = "next",
				place = t.place,
				driver = openDriverForPlace(t.place),
				handin = t.handin == true,
				source = t.source,
			}
		end
	end
	for i = 1, #quests do
		if #out >= MAX_ITEMS then break end
		out[#out + 1] = quests[i]
	end
	if #out < MAX_ITEMS then
		local home = homeSuggestion()
		if home then out[#out + 1] = home end
	end
	return out
end

local function invalidate()
	dirty = true
end

W.ForYouInvalidate = invalidate

W.On("QUEST_LOG_UPDATE", invalidate)
W.On("BAG_UPDATE_COOLDOWN", invalidate)
W.Listen("DRIVERS", invalidate)

-- Up to three local-only ride suggestions: quests (per zone) then home (Hearthstone on cooldown).
-- Cached for 10 s and invalidated on QUEST_LOG_UPDATE, BAG_UPDATE_COOLDOWN, DRIVERS, and Heading changes; never rebuilt in combat.
function W.ForYou()
	if W.InCombat() then return cache end
	local t = now()
	if not dirty and (t - lastBuildAt) < CACHE_TTL then return cache end
	cache = buildSuggestions()
	lastBuildAt = t
	dirty = false
	return cache
end
