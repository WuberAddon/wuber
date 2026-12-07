-- Module: Drive.ScrollHop
-- Purpose: Scroll of Liminal Passage (item 213548, spell 434752) anti-abuse protection
--   for Warlock summon drivers (on by default) and opt-in Wuber-to-Wuber hop route
--   behind W.SCROLL_HOP_ON.
-- API: W.Drive, DR.SCROLL_ITEM_ID, DR.SCROLL_SPELL_ID, DR.SCROLL_HOP_DEFAULT_FEE,
--   DR.SCROLL_ABUSE_REASON, DR.scrollAbuse, DR.hops, DR.Unblock, DR.OnPartySpellcast,
--   DR.OnArrivalWithoutSummon, DR.CanScrollHop, DR.BookScrollHop, DR.ScrollHopTick,
--   W.RequestScrollHop
-- Internals: Mod.heard (kind J, called by Net.Base's W.NetKind handler)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires DRIVE_ALERT, DRIVE
-- Standalone: no
-- Test: tests/drive/scroll_hop_test.lua
-- From: new in Wuber 2.6.1
--
local _, W = ...
local Mod = W.Module("Drive.ScrollHop", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str, num = W.Plain, W.Str, W.Num

DR.SCROLL_ITEM_ID = 213548
DR.SCROLL_SPELL_ID = 434752
DR.SCROLL_HOP_DEFAULT_FEE = 5000 -- 50s in copper
DR.SCROLL_ABUSE_REASON = "abused Scroll of Liminal Passage"

DR.scrollAbuse = DR.scrollAbuse or {} -- [key] = { key, name, status, hopFeeDue, at }
DR.hops = DR.hops or {}               -- [key] = { key, name, addr, rideId, fee, wuberVerified, at }

local function now() return W.Now() end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

local function opt(key, def)
	if type(DR.Opt) == "function" then
		local v = DR.Opt(key)
		if v ~= nil then return v end
	end
	return def
end

local function isPartyOrRaidUnit(unit)
	local u = plain(unit)
	return type(u) == "string" and (u:match("^party%d+$") ~= nil or u:match("^raid%d+$") ~= nil)
end

local function tryKick(name)
	if not name or (W.InCombat and W.InCombat()) then return false end
	local fn = rawget(_G, "UninviteUnit")
	if type(fn) ~= "function" and type(C_PartyInfo) == "table" then
		fn = C_PartyInfo.UninviteUnit
	end
	if type(fn) ~= "function" then return false end
	local ok = pcall(fn, name)
	return ok == true
end

local function isResting(env)
	local fn = env and env.IsResting or rawget(_G, "IsResting")
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and plain(yes) == true
end

local function hasScrollReady(env)
	local getCount = env and env.GetItemCount or rawget(_G, "GetItemCount")
	if type(getCount) ~= "function" and type(C_Item) == "table" then getCount = C_Item.GetItemCount end
	if type(getCount) ~= "function" then return false, "no item api" end
	local okC, count = pcall(getCount, DR.SCROLL_ITEM_ID)
	count = okC and num(count) or 0
	if count <= 0 then return false, "no scroll" end
	local getCd = env and env.GetItemCooldown or rawget(_G, "GetItemCooldown")
	if type(getCd) == "function" then
		local okCd, start, dur = pcall(getCd, DR.SCROLL_ITEM_ID)
		start, dur = okCd and num(start) or 0, okCd and num(dur) or 0
		if dur > 0 and start > 0 then return false, "cooldown" end
	end
	return true
end

local function playerClass(env)
	local fn = env and env.UnitClass or rawget(_G, "UnitClass")
	if type(fn) ~= "function" then return nil end
	local ok, _, cls = pcall(fn, "player")
	return ok and str(cls) or nil
end

-- One-click Unblock wrapper for the driver blocklist.
function DR.Unblock(name)
	if type(DR.Unblacklist) == "function" then
		return DR.Unblacklist(name)
	end
	return 0
end

-- Anti-abuse spellcast watcher for party/raid members casting Scroll of Liminal Passage (434752).
function DR.OnPartySpellcast(event, unit, _, spellID)
	if opt("scrollProtection", true) == false then return false end
	if not isPartyOrRaidUnit(unit) then return false end
	if num(spellID) ~= DR.SCROLL_SPELL_ID then return false end
	local name = W.UnitName and W.UnitName(unit)
	local key = name and W.Key and W.Key(name)
	if not key or (DR.IsCrewKey and DR.IsCrewKey(key)) then return false end

	local c = DR.customers and DR.customers[key]
	if not c or c.scrollHop then return false end

	c.scrollCastSeen = true
	c.scrollCastAt = now()
	local fee = tonumber(opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE)) or DR.SCROLL_HOP_DEFAULT_FEE

	if event == "UNIT_SPELLCAST_START" then
		local kicked = tryKick(c.name)
		if not kicked then c.scrollKickPending = true end
		call("Blacklist", c.name, DR.SCROLL_ABUSE_REASON, false, nil, true)
		call("Alert", W.Lf("%s cast Scroll of Liminal Passage and was blocked.", W.Short(c.name)), "scrollabuse")
		return true
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		DR.scrollAbuse[key] = {
			key = key,
			name = c.name,
			status = "hopped with a scroll",
			hopFeeDue = fee,
			at = now(),
		}
		c.scrollHopped = true
		c.hopFeeDue = fee
		call("Blacklist", c.name, DR.SCROLL_ABUSE_REASON, false, nil, true)
		call("Alert", W.Lf("%s hopped with a scroll (%s due).", W.Short(c.name), W.Money(fee)), "scrollabuse")
		return true
	end
	return false
end

-- Arrival-before-summon without a seen scroll cast: warn-only, NEVER auto-block.
function DR.OnArrivalWithoutSummon(c)
	if type(c) ~= "table" or c.scrollHop or c.scrollCastSeen then return false end
	c.arrivedWithoutSummon = true
	c.arrivedWarn = "this Mage arrived without a summon"
	if not c.arrivedWarnSent then
		c.arrivedWarnSent = true
		call("Alert", c.arrivedWarn, "scrollwarn")
		call("Changed")
	end
	return true
end

-- Checks preconditions for an opt-in Wuber-to-Wuber Scroll Hop.
-- Optional mageClient table (for tests) supplies .env for Mage-side checks.
function DR.CanScrollHop(mageClient)
	if W.SCROLL_HOP_ON ~= true then return false, "disabled" end
	if opt("allowScrollHop", false) ~= true then return false, "opt-out" end
	if not isResting(nil) then return false, "driver not resting" end
	if type(mageClient) == "table" and mageClient.env then
		local env = mageClient.env
		if playerClass(env) ~= "MAGE" then return false, "not mage" end
		if not isResting(env) then return false, "mage not resting" end
		local ready, why = hasScrollReady(env)
		if not ready then return false, why end
	end
	return true
end

-- Books an authorized Wuber-to-Wuber hop customer so abuse detection allows their scroll cast.
function DR.BookScrollHop(name, fee)
	if W.SCROLL_HOP_ON ~= true then return nil, "disabled" end
	local key = W.Key and W.Key(name)
	if not key then return nil, "bad name" end
	fee = tonumber(fee) or opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE) or DR.SCROLL_HOP_DEFAULT_FEE
	if fee < (W.MIN_PRICE or 5000) then fee = W.MIN_PRICE or 5000 end
	local c = DR.customers and DR.customers[key]
	if not c and type(DR.Create) == "function" then
		c = DR.Create(name, "queued", "wuber")
		if c then c.dest = "Scroll Hop" end
	end
	if type(c) ~= "table" then return nil, "no customer" end
	c.scrollHop = true
	c.hopFee = fee
	c.price = fee
	c.tries = math.max(c.tries or 0, 1)
	if DR.hops[key] then DR.hops[key].booked = true end
	call("Changed")
	return c
end

-- Mage-side Wuber-to-Wuber hop request over addon wire (kind J).
function W.RequestScrollHop(driverName, fee)
	if W.SCROLL_HOP_ON ~= true then return false, "disabled" end
	if playerClass(nil) ~= "MAGE" then return false, "not mage" end
	if not isResting(nil) then return false, "not resting" end
	local ready, why = hasScrollReady(nil)
	if not ready then return false, why end
	if type(W.SendTo) ~= "function" then return false, "no net" end
	fee = math.floor(tonumber(fee) or DR.SCROLL_HOP_DEFAULT_FEE)
	local id = W.NewRideId and W.NewRideId() or "hop001"
	return W.SendTo(driverName, "J", "ask", id, fee, "MAGE")
end

-- Addon message handler for kind J (WHISPER only, Wuber-to-Wuber handshake).
function Mod.heard(addr, name, key, f, chan)
	if W.SCROLL_HOP_ON ~= true or chan ~= "WHISPER" then return false end
	local op = type(f) == "table" and str(f[1])
	if op == "ask" then
		if opt("allowScrollHop", false) ~= true or not isResting(nil) then
			if type(W.SendTo) == "function" then W.SendTo(addr, "J", "decline", str(f[2]) or "", "closed") end
			return false
		end
		local cls = str(f[4])
		if cls ~= "MAGE" then
			if type(W.SendTo) == "function" then W.SendTo(addr, "J", "decline", str(f[2]) or "", "class") end
			return false
		end
		local id = str(f[2]) or ""
		local fee = tonumber(f[3]) or opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE) or DR.SCROLL_HOP_DEFAULT_FEE
		DR.hops[key] = {
			key = key,
			name = name,
			addr = addr,
			rideId = id,
			fee = fee,
			wuberVerified = true,
			at = now(),
		}
		if type(W.SendTo) == "function" then W.SendTo(addr, "J", "accept", id, fee) end
		call("Changed")
		return true
	end
	return false
end

function DR.ScrollHopTick(t)
	t = t or now()
	for k, h in pairs(DR.hops) do
		if not h.booked and t - (h.at or t) > 180 then
			DR.hops[k] = nil
		end
	end
end
