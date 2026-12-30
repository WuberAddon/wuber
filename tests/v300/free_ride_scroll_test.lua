-- 3.0.0: a rider whose ride costs nothing (a gift, the crew's own) owes the driver nothing when they travel by scroll instead:
-- they are not blocked for it. Who owes a fare is, as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local MAGE = "Mira Moss"

local function scroll(set)
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	w:addBot(MAGE, { spot = "Orgrimmar", class = "MAGE", acceptsInvites = true })
	w:botWhisper(MAGE, d, "summon to Ratchet pls")
	P.wait(w, 40, "Mira joins", function() return P.rowState(d, MAGE) == "joined" end)
	local c = P.row(d, MAGE)
	if set == "gift" then ok(DR.GiftRide(c), "a gift") elseif set == "crew" then c.crewRide = true end
	d:fire("UNIT_SPELLCAST_START", DR.units[c.key], "Cast-1", DR.SCROLL_SPELL_ID)
	w:advance(1)
	return w, DR.BlockEntry(c.key)
end

for _, set in ipairs({ "gift", "crew" }) do
	test("v300 scroll on a free ride (" .. set .. "): not blocked", function()
		local w, block = scroll(set)
		eq(block, nil, "not blocked")
		T.clean(w)
	end)
end
test("v300 scroll on a ride with a fare: blocked, as before", function()
	local w, block = scroll()
	ok(block, "blocked")
	T.clean(w)
end)
