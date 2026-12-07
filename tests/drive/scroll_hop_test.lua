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
		["W.Drive.OnPartySpellcast"] = "function",
		["W.Drive.OnArrivalWithoutSummon"] = "function",
		["W.Drive.ScrollHopTick"] = "function",
		["W.Drive.Unblock"] = "function",
	})
	ok(Mod, "W.Mod(\"Drive.ScrollHop\")")
	eq(W.Drive.SCROLL_ITEM_ID, SCROLL_ITEM, "itemId 213548")
	eq(W.Drive.SCROLL_SPELL_ID, SCROLL_SPELL, "spellId 434752")
	eq(W.Drive.SCROLL_HOP_DEFAULT_FEE, 5000, "default hop fee 50s")
	eq(W.Drive.Opt("scrollProtection"), true, "anti-abuse protection on by default")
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
