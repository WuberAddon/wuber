-- 2.7.1 player report: "I am on the PvE ruleset but am seemingly only shown groups from the PvP ruleset".
-- Build 71037 names no realm, so the realm type comes from saved memory: it must be this server's, never a
-- same-named character's on another one; and nothing from another ruleset is listed or asked.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local PVP_REALM = "CAMWOW EU4 Realm 7 PvP"
local PVE_REALM = "CAMWOW EU1 Realm 1 PvE"

-- A client on server id `server`; realm = false: the game names none. saved: the account's WuberDB.
local function add(w, name, server, realm, db, opts)
	opts = opts or {}
	local c = w:addClient(name, { spot = opts.spot or "Orgrimmar", class = opts.driver and "WARLOCK" or "MAGE",
		money = 100000, realm = realm, saved = db and { Wuber = db } or nil })
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
		return old(unit)
	end
	return c
end

test("ruleset mix-up: a same-named PvP character's named realm does not reach the PvE one (founders' server)", function()
	local w = newWorld()
	local pvp = add(w, "Twin Name", 7001, PVP_REALM)
	settle(w)
	eq(pvp.W.Ruleset(), "EU-PvP")
	local db = pvp.W.db
	w:logout(pvp)
	local pve = add(w, "Twin Name", 6945, false, db)
	settle(w)
	eq(pve.W.Ruleset(), "EU-PvE", "this server's realm type, not the other character's")
	eq(pve.W.db.serverRuleset[7001], "EU-PvP", "the other server keeps its own")
	clean(w)
end)

test("ruleset mix-up: a same-named PvP character's memory does not beat what is known of this server", function()
	local w = newWorld()
	local first = add(w, "Other Alt", 7002, PVE_REALM)
	settle(w)
	local db = first.W.db
	w:logout(first)
	local pvp = add(w, "Twin Name", 7001, PVP_REALM, db)
	settle(w)
	db = pvp.W.db
	w:logout(pvp)
	local pve = add(w, "Twin Name", 7002, false, db)
	settle(w)
	eq(pve.W.Ruleset(), "EU-PvE")
	clean(w)
end)

test("ruleset mix-up: a same-named PvP character's Settings choice does not stick to the PvE one", function()
	local w = newWorld()
	local pvp = add(w, "Twin Name", 7001, false)
	settle(w)
	eq(pvp.W.SetRuleset("EU-PvP"), true)
	local db = pvp.W.db
	w:logout(pvp)
	local pve = add(w, "Twin Name", 6945, false, db)
	settle(w)
	eq(pve.W.Ruleset(), "EU-PvE")
	eq(pve.W.RulesetChosen(), false, "not shown as set by the player")
	local db2 = pve.W.db
	w:logout(pve)
	local back = add(w, "Twin Name", 7001, false, db2)
	settle(w)
	eq(back.W.Ruleset(), "EU-PvP", "the PvP character keeps its choice")
	eq(back.W.RulesetChosen(), true)
	clean(w)
end)

test("ruleset mix-up: an unknown server takes no realm type from a memory made on another server", function()
	local w = newWorld()
	local pvp = add(w, "Twin Name", 7001, PVP_REALM)
	settle(w)
	local db = pvp.W.db
	w:logout(pvp)
	local c = add(w, "Twin Name", 7003, false, db)
	settle(w)
	eq(c.W.Ruleset(), nil, "not known: the player is asked")
	eq(c.W.db.serverRuleset[7003], nil, "and nothing is saved for this server")
	clean(w)
end)

test("ruleset mix-up: with no realm named, Settings always offers Change, and the choice wins", function()
	local w = newWorld()
	local c = add(w, "Stuck Player", 6945, false)
	settle(w)
	c.W.UI.OpenSettings("window")
	w:advance(0.5)
	local st = c.W.UI.settings
	ok(st.controls.realmTypeBtn:IsShown(), "Change is offered for a realm type Wuber worked out itself")
	eq(c.W.SetRuleset("EU-RP"), true)
	eq(c.W.Ruleset(), "EU-RP")
	clean(w)
end)

test("ruleset mix-up: a driver whose named realm is another ruleset is never listed", function()
	local w = newWorld()
	local pvpD = add(w, "Pvp Driver", 7001, PVP_REALM, nil, { driver = true, spot = "Ratchet" })
	local pveD = add(w, "Pve Driver", 7004, "CAMWOW EU2 Realm 2 PvE", nil, { driver = true, spot = "Ratchet" })
	local rider = add(w, "Pve Rider", 7002, PVE_REALM)
	settle(w)
	pvpD.W.SetDriving(true)
	pveD.W.SetDriving(true)
	w:advance(90)
	rider.W.Ping()
	w:advance(30)
	ok(rider.W.drivers[rider.W.Key("Pve Driver")], "a PvE driver of another internal realm is listed")
	eq(rider.W.drivers[rider.W.Key("Pvp Driver")], nil, "the PvP driver is not")
	for _, e in ipairs(rider.W.KnownDrivers()) do
		ok(e.key ~= rider.W.Key("Pvp Driver"), "nor known to ask later")
	end
	clean(w)
end)

test("ruleset mix-up: a driver saved untagged on a server of unknown type is not used on another ruleset", function()
	local w = newWorld()
	local d = add(w, "Far Driver", 7005, false, nil, { driver = true, spot = "Ratchet" })
	local alt = add(w, "Unknown Alt", 7005, false)
	settle(w)
	d.W.SetDriving(true)
	w:advance(90)
	alt.W.Ping()
	w:advance(30)
	local key = alt.W.Key("Far Driver")
	ok(alt.W.db.seenDrivers[key], "the alt heard the driver")
	eq(alt.W.db.seenDrivers[key].ruleset, nil, "with no realm type to tag")
	eq(alt.W.SeenHere(alt.W.db.seenDrivers[key]), true, "usable on its own server")
	local db = alt.W.db
	w:logout(alt)
	w:logout(d)
	local pve = add(w, "Main Char", 6945, false, db)
	settle(w)
	eq(pve.W.Ruleset(), "EU-PvE")
	eq(pve.W.SeenHere(pve.W.db.seenDrivers[key]), false, "not proven to be of our ruleset")
	for _, e in ipairs(pve.W.KnownDrivers()) do ok(e.key ~= key, "not asked") end
	-- once that server's type is learnt and it is ours, the entry counts again
	pve.W.db.serverRuleset[7005] = "EU-PvE"
	eq(pve.W.SeenHere(pve.W.db.seenDrivers[key]), true)
	clean(w)
end)

-- Saved data as 2.7.1 wrote it: a name's memory with no server beside it (only .server, the last one logged).
local function old271(entry, servers)
	return { chars = { ["twin name"] = entry }, serverRuleset = servers or {}, serverRulesetChosen = {} }
end

test("ruleset mix-up: 2.7.1's wrong server memory does not beat the founders' list", function()
	local w = newWorld()
	local c = add(w, "Twin Name", 6945, false, old271({ ruleset = "EU-PvP", server = 6945 }, { [6945] = "EU-PvP" }))
	settle(w)
	eq(c.W.Ruleset(), "EU-PvE")
	eq(c.W.db.serverRuleset[6945], "EU-PvE", "and the wrong memory is put right")
	clean(w)
end)

test("ruleset mix-up: 2.7.1's memory last logged on another server is not copied to this one", function()
	local w = newWorld()
	local c = add(w, "Twin Name", 7003, false, old271({ ruleset = "EU-PvP", server = 7001 }))
	settle(w)
	eq(c.W.Ruleset(), nil, "not known: the player is asked")
	eq(c.W.db.serverRuleset[7003], nil, "and nothing is saved for this server")
	w:advance(1)
	eq(c.W.Ruleset(), nil, "also on the next ask")
	clean(w)
end)

test("ruleset mix-up: a choice wins over the founders' list (should a listed server be another type)", function()
	local w = newWorld()
	local c = add(w, "First Char", 6945, false)
	settle(w)
	eq(c.W.SetRuleset("EU-PvP"), true)
	eq(c.W.Ruleset(), "EU-PvP")
	local db = c.W.db
	w:logout(c)
	local other = add(w, "Second Char", 6945, false, db)
	settle(w)
	eq(other.W.Ruleset(), "EU-PvP", "every character of that server number")
	clean(w)
end)

test("ruleset mix-up: saved PvP drivers, contacts and rides never reach a PvE character's lists", function()
	local w = newWorld()
	local c = add(w, "Pve Rider", 6945, false)
	settle(w)
	local at, db = c.env.time(), c.W.db
	db.seenDrivers["seen pvp"] = { name = "Seen Pvp", at = at, ruleset = "EU-PvP" }
	db.seenDrivers["seen pve"] = { name = "Seen Pve", at = at, ruleset = "EU-PvE" }
	db.peers = db.peers or {}
	db.peers["peer pvp"] = { name = "Peer Pvp", at = at, ruleset = "EU-PvP" }
	db.rides[#db.rides + 1] = { driver = "Ride Pvp", at = at, ruleset = "EU-PvP" }
	local known = {}
	for _, e in ipairs(c.W.KnownDrivers()) do known[e.key] = true end
	ok(known["seen pve"], "the PvE one is known")
	ok(not known["seen pvp"], "not the PvP driver")
	ok(not known["peer pvp"], "not the PvP contact")
	ok(not known["ride pvp"], "not the PvP ride's driver")
	clean(w)
end)

test("ruleset mix-up: choosing PvE puts a wrong remembered PvP right: list, row, relog, drivers heard again", function()
	local w = newWorld()
	local d = add(w, "Near Driver", 7003, false, nil, { driver = true, spot = "Ratchet" })
	local c = add(w, "Twin Name", 7003, false,
		old271({ ruleset = "EU-PvP", server = 7003 }, { [7003] = "EU-PvP" }))
	settle(w)
	eq(c.W.Ruleset(), "EU-PvP", "not told apart from a true memory on an unlisted server")
	d.W.SetDriving(true)
	w:advance(90)
	c.W.Ping()
	w:advance(30)
	local key = c.W.Key("Near Driver")
	eq(c.W.db.seenDrivers[key].ruleset, "EU-PvP", "tagged with the wrong type while it held")
	c.W.UI.OpenSettings("window")
	w:advance(0.5)
	local row = c.W.UI.settings.realmTypeRow
	ok((row.sub:GetText() or ""):find("EU PvP", 1, true), "the row says what Wuber believes")
	eq(c.W.SetRuleset("EU-PvE"), true)
	-- (2.9.6: the tag was this player's own type, not the driver's word, so the new type goes on it at once)
	eq(c.W.db.seenDrivers[key].ruleset, "EU-PvE", "saved under PvP with no word of the driver's: the new type at once")
	eq(c.W.SeenHere(c.W.db.seenDrivers[key]), true, "and it counts")
	w:advance(1)
	eq(c.W.Ruleset(), "EU-PvE")
	ok((row.sub:GetText() or ""):find("EU PvE", 1, true), "and what was chosen")
	w:advance(90)
	c.W.Ping()
	w:advance(30)
	eq(c.W.db.seenDrivers[key].ruleset, "EU-PvE", "heard again: tagged PvE")
	local db = c.W.db
	w:logout(c)
	local again = add(w, "Twin Name", 7003, false, db)
	settle(w)
	eq(again.W.Ruleset(), "EU-PvE", "kept after a relog")
	clean(w)
end)
