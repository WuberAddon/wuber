-- 2.9.9, on a server the game does not name: what other players say about its realm type is a suggestion, never the answer.
-- The question "Which server type are you on?" lights a region and marks a type only when three or more players here say so and
-- more than twice as many as say anything else; one player's word lights nothing. The player answers it in any order. And such
-- a guess takes nothing away from a new rider: she keeps the starter names to ask, and the question while nobody is listed.
-- (Learning the type, and what a guess is never used for: tests/ruleset/zero_setup_282_test.lua.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 server type"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

-- a new rider on server id `server`, past the first minute, the window still shut
local function add(w, name, server, db, seeds)
	local c = w:addClient(name, { spot = "Orgrimmar", class = "MAGE", money = 100000, realm = "", saved = db and { Wuber = db } or nil, allowMissing = true, seeds = seeds })
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
		return old(unit)
	end
	settle(w)
	c.W.db.coach = true -- (the first-open tips were read)
	w:advance(61)
	return c
end

local function say(c, server, code, ...)
	for _, name in ipairs({ ... }) do c.W.HeardRealmClaim(c.W.Key(name), code .. server) end
end

local function open(w, c)
	c.W.UI.Toggle(true)
	w:advance(2)
	local card = c.W.Mod("UI.Bird").RealmAskCard()
	ok(card and card:IsShown(), "the question shows")
	return card
end

-- the region lit on the card (nil: none) and the types marked, as "EU" and "PvP"
local function lit(card)
	local marked = {}
	for id, b in pairs(card.types) do if b.markColour == "accent" then marked[#marked + 1] = id end end
	table.sort(marked)
	return card.region.value, table.concat(marked, " ")
end

local function starters(c)
	local n = 0
	for _, e in ipairs(c.W.KnownDrivers()) do if e.seed then n = n + 1 end end
	return n
end

for _, who in ipairs({ { "nobody" }, { "one player", "Dorna Vale" }, { "two players", "Dorna Vale", "Elsbet Moor" } }) do
	test("2961 server type: the word of " .. who[1] .. " lights no region and marks no type; the player answers in any order", function()
		local w = newWorld({ realm = "" })
		local c = add(w, "Asked Rider", 7901)
		say(c, 7901, "G", select(2, unpack(who)))
		local region, types = lit(open(w, c))
		eq(region, nil, "no region is lit")
		eq(types, "", "no type is marked")
		ok(c:clickText("PvE"), "the type first")
		w:advance(0.5)
		eq(c.W.RulesetKnown(), nil, "nothing is set by half an answer")
		eq(select(2, lit(c.W.Mod("UI.Bird").RealmAskCard())), "PvE", "the type tapped is marked")
		ok(c:clickText("EU"), "then the region")
		w:advance(1)
		eq(c.W.RulesetKnown(), "EU-PvE", "set as the player said")
		eq(c.W.RulesetChosen(), true, "as their own pick")

		local u = add(w, "Second Rider", 7902)
		open(w, u)
		ok(u:clickText("US"), "the region first")
		w:advance(0.5)
		eq(u.W.RulesetKnown(), nil, "nothing is set by half an answer")
		ok(u:clickText("RP"), "then the type")
		w:advance(1)
		eq(u.W.RulesetKnown(), "US-RP", "set as the player said")
		clean(w)
	end)
end

test("2961 server type: three players who say the same are a suggestion, and one tap answers", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Helped Rider", 7911)
	say(c, 7911, "G", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	local region, types = lit(open(w, c))
	eq(region, "US", "their region is lit")
	eq(types, "PvP", "their type is marked")
	ok(c:clickText("PvP"), "one tap")
	w:advance(1)
	eq(c.W.RulesetKnown(), "US-PvP", "answered")
	clean(w)
end)

test("2961 server type: the player answers something else than three players said, and theirs counts", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Firm Rider", 7912)
	say(c, 7912, "G", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	open(w, c)
	ok(c:clickText("EU"), "another region")
	w:advance(0.5)
	eq(c.W.RulesetKnown(), nil, "a region alone is no answer")
	ok(c:clickText("PvE"), "another type")
	w:advance(1)
	eq(c.W.RulesetKnown(), "EU-PvE", "the player's own word")
	clean(w)
end)

test("2961 server type: players who do not agree light nothing", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Torn Rider", 7913)
	say(c, 7913, "G", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	c.W.db.serverRulesetHeard = nil
	c.W.ResetRealmClaims()
	say(c, 7913, "A", "Hester Quill", "Imra Stone")
	say(c, 7913, "G", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	local region, types = lit(open(w, c))
	eq(region, nil, "no region is lit") eq(types, "", "no type is marked")
	clean(w)
end)

test("2961 server type: a new rider keeps her starter names, whatever other players say, now and after the next login", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Fresh Rider", 7921, nil, true)
	local before = starters(c)
	ok(before >= 5, "setup: starter names on a server nobody knows (" .. before .. ")")
	say(c, 7921, "G", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	eq(c.W.Ruleset(), "US-PvP", "setup: their word is the guess")
	eq(starters(c), before, "as many starter names as before")
	local db = c.W.db
	w:logout(c)
	c = add(w, "Fresh Rider", 7921, db, true)
	eq(c.W.RulesetSource(), "peers", "setup: the guess is still there at the next login")
	eq(starters(c), before, "and so are the starter names")
	open(w, c)
	clean(w)
end)

test("2961 server type: with a driver listed the guess is enough and nobody is asked", function()
	local w = newWorld({ realm = "" })
	local V = dofile(T.dir .. "/lib/hear.lua")
	local c = add(w, "Served Rider", 7922)
	say(c, 7922, "B", "Dorna Vale", "Elsbet Moor", "Mirelle Thorn")
	V.hear(w, c, "Hester Quill", { rs = "B", chat = "WHISPER" })
	eq(#c.W.DriversSorted(), 1, "setup: a driver is listed")
	c.W.UI.Toggle(true)
	w:advance(2)
	local card = c.W.Mod("UI.Bird").RealmAskCard()
	ok(not (card and card:IsShown()), "no question")
	clean(w)
end)
