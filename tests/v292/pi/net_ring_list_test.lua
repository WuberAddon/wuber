-- 20261219-074918-H-Wuber-Net-RingList-lua
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("pitrickle parseI counts a single short '=' code field as one bad entry, not two", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local RL = c.W.Mod("Net.RingList")

	local m, err = RL.parseI({ "1", "cA1", "Orgrimmar", "=ab" }, {})
	ok(m ~= nil, "parseI returns a message table: " .. tostring(err))
	eq(m.bad, 1, "one short '=' field should count as 1 bad entry")

	local m2, err2 = RL.parseI({ "1", "cA1", "Orgrimmar", "=a" }, {})
	ok(m2 ~= nil, "parseI returns a message table: " .. tostring(err2))
	eq(m2.bad, 1, "one 2-byte '=' field should count as 1 bad entry")

	T.clean(w)
end)
