-- 3.0.0: a rider without Wuber has joined and then names another place, where nobody of the crew goes: no window of the crew offers to
-- summon them any more, until they name ours or the driver wants them all the same.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, DAN = P.DRIVER, P.SECOND, P.RIDER2

local function crew(w)
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, cs[1], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(cs[1], DAN) == "joined" and P.rowState(cs[2], DAN) == "joined" end)
	w:advance(12)
	return cs[1], cs[2]
end
local function offered(c) local n = c.W.Drive.NextSummon() return n ~= nil and n.key == P.key(DAN) end

for _, back in ipairs({ "they name ours", "the driver wants them all the same", "a reload of the other window" }) do
	test("v300 another place in a crew: no window offers the summon; then " .. back, function()
		local w = T.newWorld()
		local cap, lock = crew(w)
		for _, c in ipairs({ cap, lock }) do ok(offered(c), c.player.name .. ": control: next") end
		w:botWhisper(DAN, cap, "wait, to undercity please")
		w:advance(3)
		eq(P.row(cap, DAN).wants, "Undercity", "control: the captain's window read it")
		for _, c in ipairs({ cap, lock }) do ok(not offered(c), c.player.name .. ": would summon them here") end
		if back == "they name ours" then w:botWhisper(DAN, cap, "ok to ratchet then")
		elseif back == "a reload of the other window" then
			lock = w:reload(lock, { gap = 9 })
			w:advance(12)
			ok(not offered(lock), "after a reload, too")
			cap.W.Drive.SetPriority(P.row(cap, DAN))
		else cap.W.Drive.SetPriority(P.row(cap, DAN)) end
		w:advance(3)
		for _, c in ipairs({ cap, lock }) do ok(offered(c), c.player.name .. ": next again") end
		T.clean(w)
	end)
end
