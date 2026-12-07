-- Module: Drive.ScrollHop
-- Purpose: Scroll of Liminal Passage (item 213548, spell 434752) anti-abuse protection
--   for Warlock summon drivers (on by default).
-- API: W.Drive, DR.SCROLL_ITEM_ID, DR.SCROLL_SPELL_ID, DR.SCROLL_HOP_DEFAULT_FEE,
--   DR.SCROLL_ABUSE_REASON, DR.scrollAbuse, DR.Unblock, DR.OnPartySpellcast,
--   DR.OnArrivalWithoutSummon, DR.ScrollHopTick
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires DRIVE_SCROLL_ABUSE, DRIVE_SCROLL_WARN, DRIVE
-- Standalone: no
-- Test: tests/drive/scroll_hop_test.lua
-- From: new in Wuber 2.6.1
--
local _, W = ...
W.Module("Drive.ScrollHop", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, num = W.Plain, W.Num

DR.SCROLL_ITEM_ID = 213548
DR.SCROLL_SPELL_ID = 434752
DR.SCROLL_HOP_DEFAULT_FEE = 5000 -- 50s in copper
-- Internal blocklist reason string (same pattern as DR.NONPAY_REASON in Drive.Ready).
DR.SCROLL_ABUSE_REASON = "abused Scroll of Liminal Passage"

DR.scrollAbuse = DR.scrollAbuse or {} -- [key] = { key, name, status, kickPending, hopFeeDue, at }

-- Active unpaid summon states eligible for Scroll of Liminal Passage anti-abuse detection.
-- Never includes paid, done, lead, or queued customers (and prepaid customers are excluded below).
local ACTIVE_UNPAID_STATES = {
	invited = true,
	joined = true,
	summoning = true,
	waiting = true,
}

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

local function abuseReason()
	return type(W.Lf) == "function" and W.Lf("abused Scroll of Liminal Passage") or DR.SCROLL_ABUSE_REASON
end

local function isPartyOrRaidUnit(unit)
	local u = plain(unit)
	return type(u) == "string" and (u:match("^party%d+$") ~= nil or u:match("^raid%d+$") ~= nil)
end

local function customerClass(c)
	if type(c) ~= "table" then return nil end
	if type(c.class) == "string" and c.class ~= "" then return c.class:upper() end
	if c.key and type(DR.UnitClassKey) == "function" then
		return DR.UnitClassKey(c.key)
	end
	return nil
end

local function isActiveUnpaidSummon(c)
	if type(c) ~= "table" then return false end
	if c.scrollHop or c.prepaid or c.voucher or c.cameWith or (tonumber(c.paid) or 0) > 0 then return false end
	return ACTIVE_UNPAID_STATES[c.state] == true
end

-- One-click Unblock wrapper for the driver blocklist.
function DR.Unblock(name)
	local key = W.Key and W.Key(name)
	if key and DR.scrollAbuse then DR.scrollAbuse[key] = nil end
	if type(DR.Unblacklist) == "function" then
		return DR.Unblacklist(name)
	end
	return 0
end

-- Anti-abuse spellcast watcher for party/raid members casting Scroll of Liminal Passage (434752).
-- UninviteUnit is hardware-required (hr=true), so event handlers flag kickPending for a secure-button click.
function DR.OnPartySpellcast(event, unit, _, spellID)
	if opt("scrollProtection", true) == false then return false end
	local u = plain(unit)
	if not isPartyOrRaidUnit(u) then return false end
	if num(spellID) ~= DR.SCROLL_SPELL_ID then return false end
	local name = W.UnitName and W.UnitName(u)
	local key = name and W.Key and W.Key(name)
	if not key or (DR.IsCrewKey and DR.IsCrewKey(key)) then return false end

	local c = DR.customers and DR.customers[key]
	local existing = DR.scrollAbuse[key]
	if existing and (existing.status ~= "casting scroll" or now() - (existing.at or 0) > 60) then
		existing = nil
	end
	if c then
		if not isActiveUnpaidSummon(c) then return false end
	elseif not (event == "UNIT_SPELLCAST_SUCCEEDED" and existing) then
		return false
	end

	local custName = (c and c.name) or (existing and existing.name) or name
	local fee = tonumber(opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE)) or DR.SCROLL_HOP_DEFAULT_FEE
	if c then
		c.scrollCastSeen = true
		c.scrollCastAt = now()
	end

	if event == "UNIT_SPELLCAST_START" then
		if c then c.scrollKickPending = true end
		DR.scrollAbuse[key] = {
			key = key,
			name = custName,
			status = "casting scroll",
			kickPending = true,
			hopFeeDue = fee,
			at = now(),
		}
		call("Blacklist", custName, abuseReason(), false, nil, false)
		W.Fire("DRIVE_SCROLL_ABUSE", custName, "start", fee)
		return true
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local kickPending = true
		if existing and existing.kickPending ~= nil then
			kickPending = existing.kickPending
		end
		DR.scrollAbuse[key] = {
			key = key,
			name = custName,
			status = "hopped with a scroll",
			kickPending = kickPending,
			hopFeeDue = fee,
			at = now(),
		}
		if c then
			c.scrollHopped = true
			c.hopFeeDue = fee
			c.scrollKickPending = kickPending
		end
		if not (DR.BlockEntry and DR.BlockEntry(key)) then
			call("Blacklist", custName, abuseReason(), false, nil, false)
		else
			call("Changed")
		end
		W.Fire("DRIVE_SCROLL_ABUSE", custName, "succeeded", fee)
		return true
	end
	return false
end

-- Arrival-before-summon without a seen scroll cast (Mages only): warn-only, NEVER auto-block.
-- Sets internal state + DRIVE_SCROLL_WARN payload (no UI screen renders arrivedWarn yet; locales follow with UI).
function DR.OnArrivalWithoutSummon(c)
	if opt("scrollProtection", true) == false then return false end
	if type(c) ~= "table" or c.scrollHop or c.scrollCastSeen then return false end
	if customerClass(c) ~= "MAGE" then return false end
	c.arrivedWithoutSummon = true
	c.arrivedWarn = "this Mage arrived without a summon"
	if not c.arrivedWarnSent then
		c.arrivedWarnSent = true
		W.Fire("DRIVE_SCROLL_WARN", c.name, c.arrivedWarn)
		call("Changed")
	end
	return true
end

function DR.ScrollHopTick(t)
	t = t or now()
	for k, a in pairs(DR.scrollAbuse) do
		if t - (a.at or t) > 1800 then
			DR.scrollAbuse[k] = nil
		end
	end
end
