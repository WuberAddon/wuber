-- Module: Drive.ScrollHop
-- Purpose: Scroll of Liminal Passage (item 213548, spell 434752) anti-abuse protection
--   for Warlock summon drivers (on by default) and opt-in Wuber-to-Wuber hop route
--   behind W.SCROLL_HOP_ON.
-- API: W.Drive, DR.SCROLL_ITEM_ID, DR.SCROLL_SPELL_ID, DR.SCROLL_HOP_DEFAULT_FEE,
--   DR.SCROLL_ABUSE_REASON, DR.scrollAbuse, DR.hops, DR.Unblock, DR.OnPartySpellcast,
--   DR.OnArrivalWithoutSummon, DR.ScrollKicked, DR.ScrollBlock, DR.ScrollDismiss (what the driver answers to a warning), DR.CanScrollHop, DR.BookScrollHop, DR.ScrollHopTick,
--   W.SCROLL_HOP_GAP, W.scrollHop, W.RequestScrollHop, W.ClearScrollHop
-- Internals: Mod.heard (kind J, called by Net.Base's W.NetKind handler), isMyEatsMage
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires DRIVE_SCROLL_ABUSE, DRIVE_SCROLL_WARN, DRIVE_SCROLL_HOP, SCROLL_HOP, DRIVE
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
-- Internal blocklist reason string (same pattern as DR.NONPAY_REASON in Drive.Ready).
DR.SCROLL_ABUSE_REASON = "abused Scroll of Liminal Passage"
W.SCROLL_HOP_GAP = 15 -- seconds between Scroll Hop asks (kind J) to the same driver

DR.scrollAbuse = DR.scrollAbuse or {} -- [key] = { key, name, status, kickPending, hopFeeDue, at }
DR.hops = DR.hops or {}               -- [key] = { key, name, addr, rideId, fee, wuberVerified, booked, at }
W.scrollHop = nil                     -- Mage-side active/last hop request: { driver, driverKey, rideId, fee, state, reason, driverAddr, at }

local lastAskAt = {} -- [driverKey] = W.Now() of last J|ask sent
local declineAt = {} -- [senderKey] = W.Now() of last J|decline sent

-- Active unpaid summon states eligible for Scroll of Liminal Passage anti-abuse detection.
-- Never includes paid, done, lead, or queued customers (and prepaid customers are excluded below).
local ACTIVE_UNPAID_STATES = {
	invited = true,
	joined = true,
	summoning = true,
	waiting = true,
}

-- Active/queued ride states that must never be clobbered or reset by a Scroll Hop ask.
local ACTIVE_RIDE_STATES = {
	queued = true,
	invited = true,
	joined = true,
	summoning = true,
	waiting = true,
	arrived = true,
}

local DECLINE_REASONS = {
	closed = true,
	blocked = true,
	busy = true,
	class = true,
	price = true,
}

local function now() return W.Now() end

local function validRideId(v)
	local netBase = type(W.Mod) == "function" and W.Mod("Net.Base")
	if type(netBase) == "table" and type(netBase.rideId) == "function" then
		return netBase.rideId(v)
	end
	v = str(v)
	if v and #v == 6 and v:match("^%a+$") then return v end
	return nil
end

local function validFee(v)
	v = tonumber(v)
	if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
	local netBase = type(W.Mod) == "function" and W.Mod("Net.Base")
	local maxFee = (type(netBase) == "table" and type(netBase.NETK) == "table" and netBase.NETK.MAX_PRICE) or 99999999
	if v < 0 or v > maxFee then return nil end
	return math.floor(v)
end

local function sendDecline(addr, key, id, reason)
	if type(W.SendTo) ~= "function" then return false end
	local t = now()
	if key and declineAt[key] and t - declineAt[key] < (W.SCROLL_HOP_GAP or 15) then
		return false
	end
	if key then declineAt[key] = t end
	return W.SendTo(addr, "J", "decline", id, reason)
end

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

local function isResting(env)
	local fn
	if type(env) == "table" then
		fn = env.IsResting
	else
		fn = rawget(_G, "IsResting")
	end
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and plain(yes) == true
end

local function hasScrollReady(env)
	local getCount, getCd, getTime
	if type(env) == "table" then
		getCount = env.GetItemCount
		if type(getCount) ~= "function" and type(env.C_Item) == "table" then
			getCount = env.C_Item.GetItemCount
		end
		getCd = env.GetItemCooldown
		if type(getCd) ~= "function" and type(env.C_Container) == "table" then
			getCd = env.C_Container.GetItemCooldown
		end
		if type(getCd) ~= "function" and type(env.C_Item) == "table" then
			getCd = env.C_Item.GetItemCooldown
		end
		getTime = type(env.GetTime) == "function" and env.GetTime or now
	else
		getCount = rawget(_G, "GetItemCount")
		if type(getCount) ~= "function" and type(C_Item) == "table" then getCount = C_Item.GetItemCount end
		getCd = rawget(_G, "GetItemCooldown")
		local cc = rawget(_G, "C_Container")
		if type(getCd) ~= "function" and type(cc) == "table" then getCd = cc.GetItemCooldown end
		if type(getCd) ~= "function" and type(C_Item) == "table" then getCd = C_Item.GetItemCooldown end
		local gt = rawget(_G, "GetTime")
		getTime = type(gt) == "function" and gt or now
	end
	if type(getCount) ~= "function" then return false, "no item api" end
	local okC, count = pcall(getCount, DR.SCROLL_ITEM_ID)
	count = okC and num(count) or 0
	if count <= 0 then return false, "no scroll" end
	if type(getCd) == "function" then
		local okCd, start, dur = pcall(getCd, DR.SCROLL_ITEM_ID)
		start, dur = okCd and num(start) or 0, okCd and num(dur) or 0
		local t = num(getTime()) or 0
		if start > 0 and dur > 1.5 and (start + dur) > t then return false, "cooldown" end
	end
	return true
end

local function playerClass(env)
	local fn
	if type(env) == "table" then
		fn = env.UnitClass
	else
		fn = rawget(_G, "UnitClass")
	end
	if type(fn) ~= "function" then return nil end
	local ok, _, cls = pcall(fn, "player")
	return ok and str(cls) or nil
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
	if c.scrollHop or c.prepaid or c.guildHouse or c.gifted or c.crewRide or c.cameWith or (tonumber(c.paid) or 0) > 0 then return false end
	return ACTIVE_UNPAID_STATES[c.state] == true
end

-- True when key is the accepted Mage of this client's live Wuber Eats order (never penalize our own Eats courier).
local function isMyEatsMage(key)
	if not key then return false end
	local eats = W.Eats
	if type(eats) ~= "table" or type(eats.MyOrder) ~= "function" then return false end
	local ok, o = pcall(eats.MyOrder)
	return ok and type(o) == "table" and o.role == "buyer" and o.state == "accepted" and o.mage == key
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
	if not key or (DR.IsCrewKey and DR.IsCrewKey(key)) or isMyEatsMage(key) then return false end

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

	-- (3.0.0) a member of the captain's guild while guild rides are on the house: the warning is there, the driver decides about a block
	local spared = c and c.spared == true or not c and existing ~= nil and existing.spared == true

	if event == "UNIT_SPELLCAST_START" then
		if c then
			c.scrollCastSeen = true
			c.scrollCastAt = now()
			c.scrollKickPending = true
		end
		DR.scrollAbuse[key] = {
			key = key,
			name = custName,
			status = "casting scroll",
			spared = spared or nil, -- (they may be off the list when the cast ends)
			kickPending = true,
			hopFeeDue = fee,
			at = now(),
		}
		if not spared then call("Blacklist", custName, abuseReason(), false, nil, false) end
		W.Fire("DRIVE_SCROLL_ABUSE", custName, "start", fee)
		return true
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if c then c.scrollCastSeen, c.scrollCastAt = true, now() end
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
		if not spared and not (DR.BlockEntry and DR.BlockEntry(key)) then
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
	if type(c) ~= "table" or c.scrollHop or c.scrollCastSeen or c.guildHouse then return false end -- (a free guild ride: nothing is owed)
	if customerClass(c) ~= "MAGE" then return false end
	local key = c.key or (c.name and W.Key and W.Key(c.name))
	if isMyEatsMage(key) then return false end
	c.arrivedWithoutSummon = true
	c.arrivedWarn = "this Mage arrived without a summon"
	if not c.arrivedWarnSent then
		c.arrivedWarnSent = true
		W.Fire("DRIVE_SCROLL_WARN", c.name, c.arrivedWarn)
		call("Changed")
	end
	return true
end

-- What the driver answers to a warning on the Drive tab. Only these write the answer down: the screen draws DR.scrollAbuse and a
-- rider's arrivedWithoutSummon and never changes them. Each: true, or false and why ("gone": no such warning any more).

-- "Dismiss": the warnings about this player are read.
function DR.ScrollDismiss(key)
	local a, c = key and DR.scrollAbuse[key], key and DR.customers and DR.customers[key]
	if a then a.dismissed = true end
	if type(c) == "table" then c.arrivedWarnDismissed = true end
	if a or c then return true end
	return false, "gone"
end

-- "Block": on the driver's blocklist, and the warning is read.
function DR.ScrollBlock(key, name)
	if not name then return false, "gone" end
	call("Blacklist", name, abuseReason(), false, nil, false)
	DR.ScrollDismiss(key)
	return true
end

-- "Kick & Block": the driver's own click has taken this player out of the group. The kick is done, and they are blocked.
function DR.ScrollKicked(name)
	local key = W.Key and W.Key(name)
	if not key then return false, "gone" end
	local a, c = DR.scrollAbuse[key], DR.customers and DR.customers[key]
	if a then a.kickPending = false end
	if type(c) == "table" then c.scrollKickPending = false end
	if not (DR.BlockEntry and DR.BlockEntry(key)) then
		call("Blacklist", name, abuseReason(), false, nil, false)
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
-- Cleanly resets and transitions non-active DR.customers[key] entries (lead/paid/done) to "queued",
-- while refusing crew/never-riders and queued/active riders (queued/invited/joined/summoning/waiting/arrived).
function DR.BookScrollHop(name, fee, rideId)
	if W.SCROLL_HOP_ON ~= true then return nil, "disabled" end
	local key = W.Key and W.Key(name)
	if not key then return nil, "bad name" end
	if (DR.NeverRider and DR.NeverRider(key)) or (DR.IsCrewKey and DR.IsCrewKey(key)) then
		return nil, "crew"
	end
	local minFee = math.max(W.MIN_PRICE_HEARD or 5000, tonumber(opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE)) or DR.SCROLL_HOP_DEFAULT_FEE)
	fee = validFee(fee) or minFee
	if fee < minFee then fee = minFee end

	local c = DR.customers and DR.customers[key]
	if type(c) == "table" then
		if ACTIVE_RIDE_STATES[c.state] then return nil, "active" end
		if type(DR.ResetRide) == "function" then DR.ResetRide(c) end
		c.agreed, c.agreedFor, c.agreedAt = nil, nil, nil
		c.wuberRide, c.wuberBuyer, c.wuberPrice, c.wuberLabel, c.wuberVer = nil, nil, nil, nil, nil
		c.source = "wuber"
		if type(DR.SetState) == "function" then
			DR.SetState(c, "queued")
		else
			c.state = "queued"
		end
		c.at = now()
	elseif type(DR.Create) == "function" then
		c = DR.Create(name, "queued", "wuber")
	end
	if type(c) ~= "table" then return nil, "no customer" end

	c.dest = type(DR.Dest) == "function" and DR.Dest() or nil
	c.class = "MAGE"
	c.scrollHop = true
	c.hopFee = fee
	c.price = fee
	c.paid = 0
	c.tries = 1
	if rideId and rideId ~= "" then c.rideId = rideId end
	if DR.scrollAbuse then DR.scrollAbuse[key] = nil end
	if DR.leftEarly then DR.leftEarly[key] = nil end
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
	local driverKey = W.Key and W.Key(driverName)
	if not driverKey then return false, "bad driver" end
	local t = now()
	if lastAskAt[driverKey] and t - lastAskAt[driverKey] < (W.SCROLL_HOP_GAP or 15) then
		return false, "rate limit"
	end
	if fee == nil then
		fee = DR.SCROLL_HOP_DEFAULT_FEE
	else
		fee = validFee(fee)
		if not fee then return false, "bad fee" end
	end
	local id = W.NewRideId and W.NewRideId() or "hopAAA"
	local okSend = W.SendTo(driverName, "J", "ask", id, fee, "MAGE")
	if not okSend then return false, "send failed" end
	lastAskAt[driverKey] = t
	W.scrollHop = {
		driver = driverName,
		driverKey = driverKey,
		rideId = id,
		fee = fee,
		state = "pending",
		reason = nil,
		driverAddr = nil,
		at = t,
	}
	W.Fire("SCROLL_HOP", W.scrollHop, "ask")
	return true, id
end

function W.ClearScrollHop()
	W.scrollHop = nil
	W.Fire("SCROLL_HOP", nil, "clear")
end

-- Addon message handler for kind J (WHISPER only, Wuber-to-Wuber handshake).
function Mod.heard(addr, name, key, f, chan)
	if W.SCROLL_HOP_ON ~= true or chan ~= "WHISPER" then return false end
	if not key or key == W.myKey then return false end
	local op = type(f) == "table" and str(f[1])
	local id = type(f) == "table" and validRideId(f[2])
	if not id then return false end
	if op == "ask" then
		if type(DR.BlockEntry) == "function" and DR.BlockEntry(key) then
			sendDecline(addr, key, id, "blocked")
			return false
		end
		local selling
		if type(DR.Selling) == "function" then
			selling = call("Selling") == true
		else
			selling = type(DR.IsOpen) ~= "function" or call("IsOpen") == true
		end
		if not selling or call("IsPaused") == true or call("Lock") ~= nil
			or call("CrewStops") == true or call("AutoPauseReason") ~= nil then
			sendDecline(addr, key, id, "closed")
			return false
		end
		if (DR.NeverRider and DR.NeverRider(key)) or (DR.IsCrewKey and DR.IsCrewKey(key)) then
			sendDecline(addr, key, id, "closed")
			return false
		end
		if call("CanInvite") == false then
			sendDecline(addr, key, id, "busy")
			return false
		end
		local existing = DR.customers and DR.customers[key]
		if type(existing) == "table" and ACTIVE_RIDE_STATES[existing.state] then
			sendDecline(addr, key, id, "busy")
			return false
		end
		if opt("allowScrollHop", false) ~= true or not isResting(nil) then
			sendDecline(addr, key, id, "closed")
			return false
		end
		local cls = str(f[4])
		if cls ~= "MAGE" then
			sendDecline(addr, key, id, "class")
			return false
		end
		local minFee = math.max(W.MIN_PRICE_HEARD or 5000, tonumber(opt("scrollHopFee", DR.SCROLL_HOP_DEFAULT_FEE)) or DR.SCROLL_HOP_DEFAULT_FEE)
		local offered = validFee(f[3])
		if not offered or offered < minFee then
			sendDecline(addr, key, id, "price")
			return false
		end
		DR.hops[key] = {
			key = key,
			name = name,
			addr = addr,
			rideId = id,
			fee = offered,
			wuberVerified = true,
			booked = false,
			at = now(),
		}
		local c = DR.BookScrollHop(name, offered, id)
		if not c then
			DR.hops[key] = nil
			sendDecline(addr, key, id, "closed")
			return false
		end
		DR.hops[key].booked = true
		if type(W.SendTo) == "function" then W.SendTo(addr, "J", "accept", id, offered) end
		W.Fire("DRIVE_SCROLL_HOP", name, "booked", offered, id)
		call("Changed")
		return true
	elseif op == "accept" then
		local h = W.scrollHop
		if type(h) ~= "table" or h.state ~= "pending" or h.driverKey ~= key or h.rideId ~= id then
			return false
		end
		local rawFee = str(f[3])
		local fee = validFee(f[3])
		if rawFee and rawFee ~= "" and (not fee or fee <= 0 or fee > (h.fee or 0)) then
			return false
		end
		h.state = "accepted"
		h.fee = fee or h.fee
		h.reason = nil
		h.driverAddr = addr
		h.at = now()
		W.Fire("SCROLL_HOP", h, "accept")
		return true
	elseif op == "decline" then
		local h = W.scrollHop
		if type(h) ~= "table" or h.state ~= "pending" or h.driverKey ~= key or h.rideId ~= id then
			return false
		end
		local rawReason = str(f[3])
		local reason = (rawReason and DECLINE_REASONS[rawReason]) and rawReason or "closed"
		h.state = "declined"
		h.reason = reason
		h.at = now()
		W.Fire("SCROLL_HOP", h, "decline", reason)
		return true
	end
	return false
end

function DR.ScrollHopTick(t)
	t = t or now()
	for k, h in pairs(DR.hops) do
		local ttl = h.booked and 1800 or 180
		if t - (h.at or t) > ttl then
			DR.hops[k] = nil
		end
	end
	for k, a in pairs(DR.scrollAbuse) do
		if t - (a.at or t) > 1800 then
			DR.scrollAbuse[k] = nil
		end
	end
	local keep = (W.SCROLL_HOP_GAP or 15) * 2
	for k, at in pairs(lastAskAt) do
		if t - at > keep then
			lastAskAt[k] = nil
		end
	end
	for k, at in pairs(declineAt) do
		if t - at > keep then
			declineAt[k] = nil
		end
	end
end
