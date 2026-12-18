-- DR.NextSummon: the debug line whyNoSummonText says "nobody listed" only when nobody is listed; with a rider
-- who can be summoned and nobody passed over there is nothing to explain.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(a, { price = 5000 })
	return w, a, a.W.Drive
end

test("NextSummon: no reason line when the one listed rider can be summoned", function()
	local w, a, DR = setupDriver()
	w:addBot("Dan Miller", { spot = "Ratchet", acceptsInvites = true })
	w:botWhisper("Dan Miller", a, "summon from orgrimmar to ratchet pls")
	w:advance(5)
	w:group({ T.ANITA, "Dan Miller" })
	w:advance(1)
	local best = DR.NextSummon()
	ok(best ~= nil, "the rider is summonable")
	eq(DR.whyNoSummonText, nil, "nobody was passed over, so no reason line")
	T.clean(w)
end)

test("NextSummon: nobody listed still says so", function()
	local w, _, DR = setupDriver()
	eq(DR.NextSummon(), nil, "no rider when empty")
	eq(DR.whyNoSummonText, "nobody listed", "the empty queue is named")
	T.clean(w)
end)
