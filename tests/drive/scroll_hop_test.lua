-- Tests of Drive.ScrollHop: Scroll of Liminal Passage (item 213548, spell 434752)
-- anti-abuse protection for Warlock summon drivers.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SCROLL_ITEM = 213548
local SCROLL_SPELL = 434752

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(w, name, spot)
	local d = w:addClient(name or "Keldorn", { spot = spot or "Orgrimmar", class = "WARLOCK" })
	local DR = d.W.Drive
	DR.SetOpen(true)
	w:advance(2)
	return d, DR
end

local function makeMage(w, name, spot)
	local m = w:addClient(name or "Jaina", { spot = spot or "Stormwind", class = "MAGE" })
	return m
end

test("drive.scrollhop: contract and defaults", function()
	local W, w, r, Mod = T.contract("Drive.ScrollHop", "tests/drive/scroll_hop_test.lua", {
		["W.Drive.SCROLL_ITEM_ID"] = "number",
		["W.Drive.SCROLL_SPELL_ID"] = "number",
		["W.Drive.SCROLL_HOP_DEFAULT_FEE"] = "number",
		["W.Drive.SCROLL_ABUSE_REASON"] = "string",
		["W.Drive.hops"] = "table",
		["W.Drive.OnPartySpellcast"] = "function",
		["W.Drive.OnArrivalWithoutSummon"] = "function",
		["W.Drive.CanScrollHop"] = "function",
		["W.Drive.BookScrollHop"] = "function",
		["W.Drive.ScrollHopTick"] = "function",
		["W.Drive.Unblock"] = "function",
		["W.SCROLL_HOP_ON"] = "boolean",
		["W.SCROLL_HOP_GAP"] = "number",
		["W.RequestScrollHop"] = "function",
		["W.ClearScrollHop"] = "function",
	})
	ok(Mod, "W.Mod(\"Drive.ScrollHop\")")
	eq(W.Drive.SCROLL_ITEM_ID, SCROLL_ITEM, "itemId 213548")
	eq(W.Drive.SCROLL_SPELL_ID, SCROLL_SPELL, "spellId 434752")
	eq(W.Drive.SCROLL_HOP_DEFAULT_FEE, 5000, "default hop fee 50s")
	eq(W.SCROLL_HOP_ON, false, "hop route switch off by default")
	eq(W.SCROLL_HOP_GAP, 15, "hop ask gap is 15s")
	eq(W.Drive.Opt("scrollProtection"), true, "anti-abuse protection on by default")
	eq(W.Drive.Opt("allowScrollHop"), false, "driver hop opt-in off by default")
	eq(W.Drive.Opt("scrollHopFee"), 5000, "default fee 50s")
	T.clean(w)
end)

test("drive.scrollhop: seen scroll cast on summon-booked Mage triggers first-strike block and kick", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Mageabuser", "Stormwind")

	-- Mage books a regular summon and joins party
	local c = DR.Request("Mageabuser", "Orgrimmar", 10000, "whisper")
	ok(c, "customer created")
	w:group({ d.player.name, m.player.name })
	w:advance(1)
	ok(DR.customers[key("Mageabuser")], "Mage in customer list")
	eq(DR.customers[key("Mageabuser")].state, "joined", "Mage in active unpaid state")

	-- Mage starts casting Scroll of Liminal Passage (434752)
	local unit = DR.units[key("Mageabuser")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-1", SCROLL_SPELL)
	w:advance(0.2)

	local blk = DR.BlockEntry(key("Mageabuser"))
	ok(blk, "abuser added to DR.Blacklist on first strike")
	ok(blk.reason and blk.reason ~= "", "block stores reason")
	ok(blk.at and blk.at ~= "", "block stores date")
	eq(DR.customers[key("Mageabuser")], nil, "abuser removed from active customers")
	local ab = DR.scrollAbuse[key("Mageabuser")]
	ok(ab and ab.kickPending == true, "kickPending flagged for secure-button click")

	-- Subsequent SUCCEEDED still records hopped with a scroll even after START blacklisted customer
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-1", SCROLL_SPELL)
	w:advance(0.1)
	eq(DR.scrollAbuse[key("Mageabuser")].status, "hopped with a scroll", "SUCCEEDED updates status after START")
	eq(DR.scrollAbuse[key("Mageabuser")].kickPending, true, "kickPending remains true when not cleared")
	T.clean(w)
end)

test("drive.scrollhop: seen scroll cast succeeded marks hopped with a scroll and requests hop fee", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Magehopper", "Stormwind")

	DR.Request("Magehopper", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	local unit = DR.units[key("Magehopper")] or "party1"
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-2", SCROLL_SPELL)
	w:advance(0.2)

	local abuse = DR.scrollAbuse and DR.scrollAbuse[key("Magehopper")]
	ok(abuse, "scroll abuse record created")
	eq(abuse.status, "hopped with a scroll", "marked hopped with a scroll")
	eq(abuse.hopFeeDue, 5000, "default 50s hop fee due")
	eq(abuse.kickPending, true, "kickPending flagged when SUCCEEDED seen first")
	local blk = DR.BlockEntry(key("Magehopper"))
	ok(blk, "auto-blocked on seen scroll cast")
	ok(blk.reason and blk.reason ~= "", "block stores reason")
	ok(blk.at and blk.at ~= "", "block stores date")
	T.clean(w)
end)

test("drive.scrollhop: guards OnPartySpellcast to active unpaid states only (never blocks paid, done, prepaid, lead)", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")

	local safeCases = {
		{ name = "Paidmage", state = "paid", prepaid = false },
		{ name = "Donemage", state = "done", prepaid = false },
		{ name = "Leadmage", state = "lead", prepaid = false },
		{ name = "Prepaidmage", state = "joined", prepaid = true },
		{ name = "Vouchermage", state = "joined", voucher = true },
		{ name = "Camewithmage", state = "joined", cameWith = "Buddy" },
		{ name = "Partialpaidmage", state = "joined", paid = 5000 },
	}
	for _, sc in ipairs(safeCases) do
		local m = makeMage(w, sc.name, "Stormwind")
		local c = DR.Request(sc.name, "Orgrimmar", 10000, "whisper")
		w:group({ d.player.name, m.player.name })
		w:advance(1)
		c.state = sc.state
		c.prepaid = sc.prepaid
		c.voucher = sc.voucher
		c.cameWith = sc.cameWith
		c.paid = sc.paid
		local unit = DR.units[key(sc.name)] or "party1"
		local hitStart = DR.OnPartySpellcast("UNIT_SPELLCAST_START", unit, "Cast-safe", SCROLL_SPELL)
		local hitDone = DR.OnPartySpellcast("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-safe", SCROLL_SPELL)
		eq(hitStart, false, sc.name .. " START ignored")
		eq(hitDone, false, sc.name .. " SUCCEEDED ignored")
		eq(DR.BlockEntry(key(sc.name)), nil, sc.name .. " never blacklisted")
		eq(DR.scrollAbuse[key(sc.name)], nil, sc.name .. " no scrollAbuse entry")
	end

	-- Active unpaid states (invited, joined, summoning, waiting) DO trigger protection
	for _, st in ipairs({ "invited", "joined", "summoning", "waiting" }) do
		local who = "Active" .. st
		local m = makeMage(w, who, "Stormwind")
		local c = DR.Request(who, "Orgrimmar", 10000, "whisper")
		w:group({ d.player.name, m.player.name })
		w:advance(1)
		c.state = st
		c.prepaid = false
		local unit = DR.units[key(who)] or "party1"
		local hit = DR.OnPartySpellcast("UNIT_SPELLCAST_START", unit, "Cast-act", SCROLL_SPELL)
		eq(hit, true, st .. " state triggers protection")
		ok(DR.BlockEntry(key(who)), st .. " state blacklisted")
	end
	T.clean(w)
end)

test("drive.scrollhop: SUCCEEDED preserves kickPending = false when already cleared", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Kickedmage", "Stormwind")

	DR.Request("Kickedmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	local unit = DR.units[key("Kickedmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-k", SCROLL_SPELL)
	w:advance(0.2)
	ok(DR.scrollAbuse[key("Kickedmage")], "abuse entry created on START")
	DR.scrollAbuse[key("Kickedmage")].kickPending = false

	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-k", SCROLL_SPELL)
	w:advance(0.1)
	eq(DR.scrollAbuse[key("Kickedmage")].status, "hopped with a scroll", "status updated on SUCCEEDED")
	eq(DR.scrollAbuse[key("Kickedmage")].kickPending, false, "kickPending stays false (no Lua and/or trap)")
	T.clean(w)
end)

test("drive.scrollhop: DR.Unblacklist and DR.Unblock clear scrollAbuse so SUCCEEDED within 60s never re-blocks", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")

	-- Direct DR.Unblacklist path (existing callers)
	local m1 = makeMage(w, "Unblmage", "Stormwind")
	DR.Request("Unblmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m1.player.name })
	w:advance(1)

	local unit1 = DR.units[key("Unblmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit1, "Cast-u1", SCROLL_SPELL)
	w:advance(0.2)
	ok(DR.BlockEntry(key("Unblmage")), "blocked on START")
	ok(DR.scrollAbuse[key("Unblmage")], "scrollAbuse set on START")

	local removed1 = DR.Unblacklist("Unblmage")
	eq(removed1, 1, "DR.Unblacklist removed 1 entry")
	eq(DR.BlockEntry(key("Unblmage")), nil, "block entry cleared by DR.Unblacklist")
	eq(DR.scrollAbuse[key("Unblmage")], nil, "scrollAbuse cleared by DR.Unblacklist")

	-- SUCCEEDED within 60s must NOT re-block
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit1, "Cast-u1", SCROLL_SPELL)
	w:advance(0.1)
	eq(DR.BlockEntry(key("Unblmage")), nil, "DR.Unblacklist prevents SUCCEEDED re-block within 60s")

	-- DR.Unblock wrapper path
	local m2 = makeMage(w, "Blockedmage", "Stormwind")
	DR.Request("Blockedmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m2.player.name })
	w:advance(1)

	local unit2 = DR.units[key("Blockedmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit2, "Cast-u2", SCROLL_SPELL)
	w:advance(0.2)
	ok(DR.BlockEntry(key("Blockedmage")), "blocked first")

	local removed2 = DR.Unblock("Blockedmage")
	eq(removed2, 1, "Unblock removed 1 entry")
	eq(DR.BlockEntry(key("Blockedmage")), nil, "block entry cleared")
	eq(DR.scrollAbuse[key("Blockedmage")], nil, "scrollAbuse cleared on Unblock")

	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit2, "Cast-u2", SCROLL_SPELL)
	w:advance(0.1)
	eq(DR.BlockEntry(key("Blockedmage")), nil, "unblocked non-customer not re-blocked")
	T.clean(w)
end)

test("drive.scrollhop: arrival-before-summon without seen scroll cast is warn-only, never auto-blocks", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Flightmage", "Stormwind")

	local warns = {}
	d.W.Listen("DRIVE_SCROLL_WARN", function(who, msg) warns[#warns + 1] = { who = who, msg = msg } end)

	local c = DR.Request("Flightmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	-- Mage was far away, then arrives via flight or city portal (no scroll cast seen)
	w:placePlayer(m.player, "Orgrimmar")
	m:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)

	eq(DR.BlockEntry(key("Flightmage")), nil, "never auto-blocked without seen scroll cast")
	ok(c.arrivedWithoutSummon, "warn-only state set on customer")
	eq(c.arrivedWarn, "this Mage arrived without a summon", "warn-only message set")
	eq(#warns, 1, "warn-only event emitted for Mage")
	eq(warns[1].msg, "this Mage arrived without a summon", "warn-only message matches")

	-- Non-Mage arriving on foot must NOT trigger Mage arrival warning
	local war = w:addClient("Footwarrior", { spot = "Stormwind", class = "WARRIOR" })
	local wc = DR.Request("Footwarrior", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, war.player.name })
	w:advance(1)
	w:placePlayer(war.player, "Orgrimmar")
	war:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	eq(wc.arrivedWithoutSummon, nil, "non-Mage does not trigger Mage arrival warning")
	T.clean(w)
end)

test("drive.scrollhop: DRIVE_BLOCKED uses auto=false, avoids duplicate Blacklist on SUCCEEDED, and respects scrollProtection=false", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Dupemage", "Stormwind")

	local blockedEvents = {}
	d.W.Listen("DRIVE_BLOCKED", function(who, reason, auto)
		blockedEvents[#blockedEvents + 1] = { who = who, reason = reason, auto = auto }
	end)
	local blacklistCalls = 0
	local origBlacklist = DR.Blacklist
	DR.Blacklist = function(...)
		blacklistCalls = blacklistCalls + 1
		return origBlacklist(...)
	end

	DR.Request("Dupemage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)
	local unit = DR.units[key("Dupemage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-d1", SCROLL_SPELL)
	w:advance(0.1)
	local driveFiresAfterStart = 0
	d.W.Listen("DRIVE", function() driveFiresAfterStart = driveFiresAfterStart + 1 end)
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-d1", SCROLL_SPELL)
	w:advance(0.1)

	eq(blacklistCalls, 1, "Blacklist called once across START + SUCCEEDED")
	eq(#blockedEvents, 1, "DRIVE_BLOCKED fired once")
	ok(driveFiresAfterStart >= 1, "DRIVE fires via DR.Changed on SUCCEEDED even when Blacklist is skipped")
	eq(blockedEvents[1].auto, false, "DRIVE_BLOCKED uses auto=false so Mini toast shows scroll-abuse reason")
	eq(blockedEvents[1].reason, DR.SCROLL_ABUSE_REASON, "DRIVE_BLOCKED carries scroll-abuse reason")

	-- Disabling scrollProtection suppresses both spellcast detection and arrival warning
	DR.SetOpt("scrollProtection", false)
	local m2 = makeMage(w, "Offmage", "Stormwind")
	local warns = 0
	d.W.Listen("DRIVE_SCROLL_WARN", function() warns = warns + 1 end)
	local c2 = DR.Request("Offmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m2.player.name })
	w:advance(1)
	local unit2 = DR.units[key("Offmage")] or "party1"
	eq(DR.OnPartySpellcast("UNIT_SPELLCAST_START", unit2, "Cast-off", SCROLL_SPELL), false, "spellcast ignored when scrollProtection=false")
	eq(DR.OnArrivalWithoutSummon(c2), false, "arrival warning ignored when scrollProtection=false")
	eq(c2.arrivedWithoutSummon, nil, "no arrivedWithoutSummon flag when scrollProtection=false")
	eq(warns, 0, "no DRIVE_SCROLL_WARN when scrollProtection=false")
	T.clean(w)
end)

test("drive.scrollhop: BookScrollHop cleanly resets and transitions existing customers (lead/done/paid) to queued", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	d.W.SCROLL_HOP_ON = true

	for _, oldState in ipairs({ "lead", "done", "paid" }) do
		local who = "Reuse" .. oldState
		local c = DR.Create(who, oldState, "whisper")
		c.paid = 10000
		c.prepaid = true
		c.caster = "keldorn"
		c.dest = "Booty Bay"
		c.wuberRide = "oldRide99"
		c.voucher = true
		c.arrivedWithoutSummon = true
		c.scrollCastSeen = true
		c.walked = true

		local booked = DR.BookScrollHop(who, 7500, "hop123")
		ok(booked, oldState .. ": BookScrollHop succeeded")
		eq(booked.state, "queued", oldState .. ": transitioned to queued")
		eq(booked.scrollHop, true, oldState .. ": scrollHop = true")
		eq(booked.hopFee, 7500, oldState .. ": hopFee set")
		eq(booked.price, 7500, oldState .. ": price set to agreed fee")
		eq(booked.paid, 0, oldState .. ": stale paid cleared")
		eq(booked.tries, 1, oldState .. ": tries set to 1")
		eq(booked.dest, "Orgrimmar", oldState .. ": dest set to driver's localized place (never unlocalized Scroll Hop)")
		eq(booked.source, "wuber", oldState .. ": source set to wuber")
		eq(booked.rideId, "hop123", oldState .. ": rideId set")
		eq(booked.prepaid, nil, oldState .. ": stale prepaid cleared")
		eq(booked.caster, nil, oldState .. ": stale caster cleared")
		eq(booked.wuberRide, nil, oldState .. ": stale wuberRide cleared")
		eq(booked.voucher, nil, oldState .. ": stale voucher cleared")
		eq(booked.arrivedWithoutSummon, nil, oldState .. ": stale arrivedWithoutSummon cleared")
		eq(booked.scrollCastSeen, nil, oldState .. ": stale scrollCastSeen cleared")
		eq(booked.walked, nil, oldState .. ": stale walked cleared")
	end

	-- Queued and active in-progress riders must NEVER be overwritten or reset by BookScrollHop
	for _, actState in ipairs({ "queued", "invited", "joined", "summoning", "waiting", "arrived" }) do
		local who = "Act" .. actState
		local c = DR.Create(who, actState, "whisper")
		c.price = 15000
		c.wuberRide = "keepRide1"
		c.scrollHop = nil
		local res, why = DR.BookScrollHop(who, 5000, "hop-act")
		eq(res, nil, actState .. ": BookScrollHop refuses queued/active rider")
		eq(why, "active", actState .. ": reason is active")
		eq(c.state, actState, actState .. ": state preserved")
		eq(c.price, 15000, actState .. ": higher fare preserved")
		eq(c.wuberRide, "keepRide1", actState .. ": prior wuberRide preserved")
		eq(c.scrollHop, nil, actState .. ": scrollHop not enabled")
	end

	-- Infinite / out-of-range fee falls back to minFee in BookScrollHop (never inf)
	local infC = DR.BookScrollHop("Infmage", math.huge, "hop-inf")
	ok(infC, "BookScrollHop with math.huge clamps to minFee")
	eq(infC.price, 5000, "price is minFee, not inf")

	-- Crew / never-rider must be refused by BookScrollHop
	DR.helpers[key("Helperbot")] = true
	local hRes, hWhy = DR.BookScrollHop("Helperbot", 5000, "hop-crew")
	eq(hRes, nil, "BookScrollHop refuses NeverRider helper")
	eq(hWhy, "crew", "reason is crew")
	T.clean(w)
end)

test("drive.scrollhop: authorized hop enforces preconditions, skips abuse, and auto-blocks unpaid leave", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Hopmage", "Stormwind")

	-- Off by default behind W.SCROLL_HOP_ON
	local can0, why0 = DR.CanScrollHop(m)
	eq(can0, false, "disabled while W.SCROLL_HOP_ON is false")
	eq(why0, "disabled", "reason: disabled")

	d.W.SCROLL_HOP_ON = true
	m.W.SCROLL_HOP_ON = true
	local can1, why1 = DR.CanScrollHop(m)
	eq(can1, false, "disabled while driver opt-in is off")
	eq(why1, "opt-out", "reason: opt-out")

	DR.SetOpt("allowScrollHop", true)
	DR.SetOpt("scrollHopFee", 5000)
	d.env.IsResting = function() return false end
	m.env.IsResting = function() return true end
	m:setBag(SCROLL_ITEM, 1)
	local can2, why2 = DR.CanScrollHop(m)
	eq(can2, false, "blocked when driver not resting")
	eq(why2, "driver not resting", "reason: driver not resting")

	d.env.IsResting = function() return true end
	m.env.IsResting = function() return false end
	local can3, why3 = DR.CanScrollHop(m)
	eq(can3, false, "blocked when Mage not resting")
	eq(why3, "mage not resting", "reason: mage not resting")

	m.env.IsResting = function() return true end
	m:setBag(SCROLL_ITEM, 0)
	local can4, why4 = DR.CanScrollHop(m)
	eq(can4, false, "blocked when Mage has no scroll")
	eq(why4, "no scroll", "reason: no scroll")

	m:setBag(SCROLL_ITEM, 1)
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	eq(DR.CanScrollHop(m), true, "allowed when both resting and scroll ready")

	-- CanScrollHop(mageClient) stays strictly inside mageClient.env (never falls back to driver's _G)
	d:setBag(SCROLL_ITEM, 5)
	local strippedMage = { env = {
		UnitClass = function() return "Mage", "MAGE" end,
		IsResting = function() return true end,
	} }
	local canStrip, whyStrip = DR.CanScrollHop(strippedMage)
	eq(canStrip, false, "stripped mageClient.env does not fall back to driver _G GetItemCount")
	eq(whyStrip, "no item api", "reason: no item api")

	-- Authorized hop booking
	local c = DR.BookScrollHop("Hopmage", 5000)
	ok(c and c.scrollHop == true, "authorized hop booked")
	eq(c.price, 5000, "hop fee set on customer")

	-- Mage joins party and casts scroll: must NOT trigger abuse detection
	w:group({ d.player.name, m.player.name })
	w:advance(1)
	local unit = DR.units[key("Hopmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-auth", SCROLL_SPELL)
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-auth", SCROLL_SPELL)
	w:advance(0.5)
	eq(DR.BlockEntry(key("Hopmage")), nil, "authorized hop never triggers abuse block")
	eq(DR.scrollAbuse[key("Hopmage")], nil, "no abuse record for authorized hop")

	-- Mage arrives at driver's spot (completed hop) and leaves WITHOUT paying -> auto-blocked with reason + date
	w:placePlayer(m.player, "Orgrimmar")
	m:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	eq(c.state, "arrived", "hop Mage marked arrived")

	w:group({ d.player.name })
	w:advance(4)
	local blk = DR.BlockEntry(key("Hopmage"))
	ok(blk, "unpaid leave after completed hop auto-blocks")
	ok(blk.reason and blk.reason ~= "", "auto-block stores reason")
	ok(blk.at and blk.at ~= "", "auto-block stores date")
	T.clean(w)
end)
