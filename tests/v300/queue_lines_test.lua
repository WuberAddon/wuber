-- 3.0.0: small places of the driver's queue, one test each.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives; Bea is her second Warlock, Cal clicks (a Mage with Wuber); Dan waits
local function crew()
	local w = H.NewWorld({})
	w.helperEvents = false
	local names, class, cs = { ANA, BEA, CAL }, { "WARLOCK", "WARLOCK", "MAGE" }, {}
	for i, n in ipairs(names) do
		local list = {}
		for j, m in ipairs(names) do if m ~= n then list[#list + 1] = { name = m, role = class[j] == "MAGE" and "helper" or "lock", app = true } end end
		cs[i] = w:addClient(n, { spot = SPOT, class = class[i], shards = 10, saved = { Wuber = { chars = { [key(n)] = { crew = list, captain = n == ANA and "" or ANA, wizard = true } } } } })
	end
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, CAL, DAN })
	w:advance(1)
	ok(cs[1].W.Drive.SetOpen(true))
	w:advance(3)
	cs[1].W.Drive.Do("ADD", DAN)
	w:advance(3)
	return w, cs[1], cs[2], cs[3]
end

test("v300 queue: the lead is handed over after the fight, not in it", function()
	local w, ana, bea, cal = crew()
	local C, n = cal.W.Drive, 0
	C.LeadTarget = function() return "party1", ANA end
	cal.env.C_PartyInfo.PromoteToLeader = function() n = n + 1 end
	cal.W.InCombat = function() return true end
	eq(C.HandLead(true), nil) eq(n, 0, "in a fight: not asked")
	cal.W.InCombat = function() return false end
	eq(C.HandLead(true), ANA) eq(n, 1, "after it")
	T.clean(w)
end)

test("v300 queue: a request below the price that was answered first leaves no row for the same rider's chat line", function()
	local w = T.newWorld()
	local d = P.driver(w)
	local r = P.rider(w, P.RIDER)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.SetOpt("skipLowOffers", false)
	DR.SetPrice(20000)
	w:advance(200)
	w:inject(P.RIDER, r.W.Encode("R", "AbCdEf", d.W.Char().dest, 10000, nil, nil, "3.0.0"), "WHISPER", d)
	w:advance(1)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to " .. d.W.Char().dest .. " for 1g", P.RIDER, "", "", "", "", 0, 0, "", 0, 1, "Player-1-1")
	w:advance(1)
	eq(DR.customers[d.W.Key(P.RIDER)], nil)
	T.clean(w)
end)

test("v300 queue: two Warlocks at once: the cast that gave way is no try, and the rider's next summon is told", function()
	local w, ana, bea = crew()
	local A, k = ana.W.Drive, key(DAN)
	A.Do("CAST", DAN)
	eq(A.customers[k].tries, 1) eq(A.customers[k].state, "summoning")
	A.Do("END", DAN, 0, "", "y")
	eq(A.customers[k].state, "joined")
	eq(A.customers[k].tries or 0, 0, "no try") eq(A.customers[k].caster, nil)
	T.clean(w)
end)

test("v300 queue: a rider who paid first lands after another window has thanked them: the ride is done", function()
	local w, ana = crew()
	local A, k = ana.W.Drive, key(DAN)
	A.Do("CAST", DAN)
	local c = A.customers[k]
	c.prepaid, c.paid, c.thanked = true, A.Price and A.Price() or 10000, true -- (the whole list came from a window that had thanked them)
	w:move(DAN, SPOT)
	w:advance(3)
	eq(c.prepaid, nil, "control: landed, and the fare counts")
	eq(c.state, "done")
	T.clean(w)
end)
