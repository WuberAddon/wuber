-- 3.0.0: what a crew window knows about the group is about this group. A captain met in the last one is a player like any other in the
-- next; and the end of a battleground's group, while my own goes on, ends nothing.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DEE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function window(w, n, crew, captain)
	return w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(n)] = {
		crew = crew, captain = captain or "", wizard = true, price = 10000 } } } } })
end

test("v300 another group: a captain met in the last group is asked into the crew in the next, once they lead nobody", function()
	local w = H.NewWorld({})
	w.helperEvents = false
	local a = window(w, ANA, {})
	local b = window(w, BEA, { { name = CAL, role = "helper", app = true } })
	for _, n in ipairs({ CAL, DEE }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:group({ ANA, BEA, CAL })
	w:advance(20)
	local A = a.W.Drive
	b.W.Drive.SendCrew() -- (as when somebody joins or leaves hers)
	w:advance(2)
	ok(A.CaptainToo(key(BEA)), "control: Bea leads a crew of her own")
	w:leave(ANA)
	w:advance(3)
	b.W.Drive.RemoveCrew(CAL)
	w:advance(3)
	eq(A.CaptainToo(key(BEA)), false, "the group is over")
	a.W.Char().crew = { { name = BEA, role = "lock", app = false } } -- (she is on Ana's list, taken without a word from her Wuber)
	w:group({ ANA, BEA, DEE })
	w:advance(20)
	ok(b.W.Drive.pendingOffers[key(ANA)], "now her window has the question")
	T.clean(w)
end)

test("v300 another group: a battleground's group that ends leaves the crew as it is", function()
	local w = H.NewWorld({})
	w.helperEvents = false
	local mates = { { name = BEA, role = "lock", app = true }, { name = CAL, role = "helper", app = false }, { name = DEE, role = "helper", app = false } }
	local a = window(w, ANA, mates)
	window(w, BEA, { { name = ANA, role = "lock", app = true } }, ANA)
	for _, n in ipairs({ CAL, DEE }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	w:group({ ANA, BEA, CAL, DEE })
	w:advance(15)
	local A = a.W.Drive
	ok(A.SetOpen(true)) w:advance(6)
	A.SetOpen(false) w:advance(6)
	local at = A.OpenClickAt()
	ok(at > 0 and a.W.Char().shut == true, "control: Ana closed in this group")
	a:fire("GROUP_LEFT", 2, "Party-2-2")
	w:advance(1)
	eq(A.OpenClickAt(), at, "when she closed")
	eq(a.W.Char().shut, true, "and that she did")
	w:leave(ANA)
	w:advance(1)
	eq(A.OpenClickAt(), 0, "her own group is over: afresh")
	eq(a.W.Char().shut, nil)
	T.clean(w)
end)
