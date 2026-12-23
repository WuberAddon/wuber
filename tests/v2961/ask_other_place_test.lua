-- 2.9.8, a crew that summons to two places: a rider whose summon is out (or did not reach them) and who asks for the crew's other
-- place goes to that place, on the row they have, in every window of the crew. (tests/v2961/ask_again_test.lua: the same place.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "298 other place"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function saved(me, other)
	return { Wuber = { chars = { [key(me)] = { wizard = true, captain = me == ANA and "" or ANA, crew = { { name = other, role = "lock", app = true } } } } } }
end

-- Ana leads in Orgrimmar, Bea summons to Undercity; Dan rides to Orgrimmar and their summon is out
local function setup()
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = saved(ANA, BEA) })
	local b = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = saved(BEA, ANA) })
	w:addBot(DAN, { spot = "Ratchet", class = "MAGE" })
	w:group({ ANA, BEA })
	w:advance(10)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "setup: open")
	w:advance(5)
	eq(DR.MultiStation(), true, "setup: two places")
	local price = a.W.Char().price
	local function ask(id, dest)
		w:inject(DAN, "R~" .. a.W.PROTO .. "~" .. id .. "~" .. dest .. "~" .. price .. "~0~0~2.9.6", "WHISPER", a)
		w:advance(4)
	end
	ask("abcdeA", "Orgrimmar")
	w:advance(5)
	local c = DR.customers[key(DAN)]
	ok(c and c.state == "joined", "setup: Dan is in the group")
	eq(c.station, "Orgrimmar", "setup: for Orgrimmar")
	DR.Do("CAST", DAN)
	w:advance(0.1)
	DR.Do("END", DAN, 1)
	w:advance(0.5)
	return w, a, b, DR, c, ask
end

test("298 other place: asked for after a cancel or a summon that did not reach them, the ride goes there", function()
	for _, how in ipairs({ "cancelled", "failed" }) do
		for _, dest in ipairs({ "Undercity", "Orgrimmar" }) do
			local w, a, b, DR, c, ask = setup()
			if how == "failed" then DR.Do("FAIL", DAN) else w:inject(DAN, "C~" .. a.W.PROTO .. "~abcdeA", "WHISPER", a) end
			w:advance(0.5)
			ask("abcdeB", dest)
			local tag = how .. ", " .. dest .. ": "
			ok(DR.customers[key(DAN)] == c, tag .. "the same row")
			eq(c.wuberRide, "abcdeB", tag .. "with the new ride")
			eq(c.station, dest, tag .. "for the place they asked for")
			eq(c.forPlace, dest, tag .. "and it is remembered")
			eq(b.W.Drive.customers[key(DAN)].station, dest, tag .. "in the other window too")
			eq(c.state, "joined", tag .. "ready to be summoned")
			ok(DR.Due(c) > 0 and c.tries >= 1, tag .. "the fare stays due")
			T.clean(w)
		end
	end
end)
