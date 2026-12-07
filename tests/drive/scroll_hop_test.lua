-- Tests of Drive.ScrollHop: Scroll of Liminal Passage (item 213548, spell 434752)
-- anti-abuse protection and opt-in Wuber-to-Wuber hop route.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SCROLL_ITEM = 213548
local SCROLL_SPELL = 434752

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(w, name, spot)
	local d = w:addClient(name or "Keldorn", { spot = spot or "Orgrimmar", class = "WARLOCK" })
	d.env.IsResting = function() return true end
	local DR = d.W.Drive
	DR.SetOpen(true)
	w:advance(2)
	return d, DR
end

local function makeMage(w, name, spot)
	local m = w:addClient(name or "Jaina", { spot = spot or "Stormwind", class = "MAGE" })
	m.env.IsResting = function() return true end
	m.env.GetItemCooldown = function() return 0, 0, 1 end
	m:setBag(SCROLL_ITEM, 1)
	return m
end

test("drive.scrollhop: contract and defaults", function()
	local W, w, r, Mod = T.contract("Drive.ScrollHop", "tests/drive/scroll_hop_test.lua", {
		["W.Drive.SCROLL_ITEM_ID"] = "number",
		["W.Drive.SCROLL_SPELL_ID"] = "number",
		["W.Drive.SCROLL_HOP_DEFAULT_FEE"] = "number",
		["W.Drive.OnPartySpellcast"] = "function",
		["W.Drive.OnArrivalWithoutSummon"] = "function",
		["W.Drive.CanScrollHop"] = "function",
		["W.Drive.BookScrollHop"] = "function",
		["W.Drive.ScrollHopTick"] = "function",
		["W.Drive.Unblock"] = "function",
		["Mod.heard"] = "function",
	})
	ok(Mod, "W.Mod(\"Drive.ScrollHop\")")
	eq(W.Drive.SCROLL_ITEM_ID, SCROLL_ITEM, "itemId 213548")
	eq(W.Drive.SCROLL_SPELL_ID, SCROLL_SPELL, "spellId 434752")
	eq(W.Drive.SCROLL_HOP_DEFAULT_FEE, 5000, "default hop fee 50s")
	eq(W.SCROLL_HOP_ON, false, "hop route gated off by default")
	eq(W.Drive.Opt("scrollProtection"), true, "anti-abuse protection on by default")
	eq(W.Drive.Opt("allowScrollHop"), false, "opt-in hop off by default")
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
	ok(d.env.UnitInParty("party1") or DR.units[key("Mageabuser")], "Mage in party")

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
	T.clean(w)
end)

test("drive.scrollhop: seen scroll cast succeeded marks hopped with a scroll and requests hop fee", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Magehopper", "Stormwind")

	local c = DR.Request("Magehopper", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	local unit = DR.units[key("Magehopper")] or "party1"
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-2", SCROLL_SPELL)
	w:advance(0.2)

	local abuse = DR.scrollAbuse and DR.scrollAbuse[key("Magehopper")]
	ok(abuse, "scroll abuse record created")
	eq(abuse.status, "hopped with a scroll", "marked hopped with a scroll")
	eq(abuse.hopFeeDue, 5000, "default 50s hop fee due")
	ok(DR.BlockEntry(key("Magehopper")), "auto-blocked on seen scroll cast")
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

test("drive.scrollhop: one-click Unblock removes automatic block entry", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Blockedmage", "Stormwind")

	DR.Request("Blockedmage", "Orgrimmar", 10000, "whisper")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	local unit = DR.units[key("Blockedmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-3", SCROLL_SPELL)
	w:advance(0.2)
	ok(DR.BlockEntry(key("Blockedmage")), "blocked first")

	local removed = DR.Unblock("Blockedmage")
	eq(removed, 1, "Unblock removed 1 entry")
	eq(DR.BlockEntry(key("Blockedmage")), nil, "block entry cleared")
	eq(DR.scrollAbuse[key("Blockedmage")], nil, "scrollAbuse cleared on Unblock")

	-- Unblocked player later casting scroll while NOT a customer must not re-block
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-3b", SCROLL_SPELL)
	w:advance(0.1)
	eq(DR.BlockEntry(key("Blockedmage")), nil, "unblocked non-customer not re-blocked")
	T.clean(w)
end)

test("drive.scrollhop: authorized Wuber-to-Wuber hop does not trigger abuse, enforces preconditions, blocks non-payer", function()
	local w = T.newWorld()
	local d, DR = makeDriver(w, "Keldorn", "Orgrimmar")
	local m = makeMage(w, "Hopmage", "Stormwind")
	d.W.SCROLL_HOP_ON = true
	m.W.SCROLL_HOP_ON = true
	DR.SetOpt("allowScrollHop", true)
	DR.SetOpt("scrollHopFee", 7500)

	-- Preconditions: both resting + scroll in bag + off cooldown
	d.env.IsResting = function() return false end
	local okHop, why = DR.CanScrollHop(m)
	eq(okHop, false, "denied when driver not resting")

	d.env.IsResting = function() return true end
	m.env.IsResting = function() return false end
	okHop, why = DR.CanScrollHop(m)
	eq(okHop, false, "denied when mage not resting")

	m.env.IsResting = function() return true end
	m:setBag(SCROLL_ITEM, 0)
	okHop, why = DR.CanScrollHop(m)
	eq(okHop, false, "denied when mage has no scroll")

	m:setBag(SCROLL_ITEM, 1)
	okHop, why = DR.CanScrollHop()
	eq(okHop, true, "allowed when driver resting + opted in")

	-- Book authorized hop
	local hop = DR.BookScrollHop("Hopmage", 7500)
	ok(hop, "hop booked")
	eq(hop.scrollHop, true, "marked as authorized scrollHop")
	w:group({ d.player.name, m.player.name })
	w:advance(1)

	-- Mage casts scroll: must NOT trigger abuse detection or kick
	local unit = DR.units[key("Hopmage")] or "party1"
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-4", SCROLL_SPELL)
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-4", SCROLL_SPELL)
	w:advance(0.2)
	eq(DR.BlockEntry(key("Hopmage")), nil, "authorized hop not blocked on cast")
	ok(m.player.group ~= nil, "authorized hop not kicked on cast")

	-- Mage lands and leaves without paying -> auto-block!
	w:placePlayer(m.player, "Orgrimmar")
	m:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(2)
	m.env.LeaveParty()
	w:advance(12)
	ok(DR.BlockEntry(key("Hopmage")), "auto-blocked when leaving without paying agreed hop fee")
	T.clean(w)
end)
