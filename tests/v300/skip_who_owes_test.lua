-- 3.0.0: Skip never takes a ride under way off the list while its fare is owed, also when the next whisper of the big button is for that
-- rider ("please pay").
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

test("v300 skip: a rider who landed and owes stays on the list while the button asks for the fare; a gift may go", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	local dan = P.row(d, DAN)
	P.wait(w, 90, "the button holds a whisper for Dan", function()
		DR.Button.Refresh()
		local who, kind, under = DR.SkipTarget()
		return who == dan and not under and kind
	end)
	eq(DR.Due(dan), 10000, "control: Dan owes the fare")
	eq(DR.CanSkip(), false, "Skip may not")
	eq(DR.Skip(false), nil, "and does nothing")
	ok(DR.customers[dan.key] == dan, "Dan is still on the list")
	ok(DR.GiftRide(dan), "control: a gift now")
	DR.Button.Refresh()
	eq(DR.CanSkip(), true, "nothing is owed: Skip may")
	T.clean(w)
end)

test("v300 skip: a rider who is off the list and still gets a last whisper can be skipped", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	local gone = { key = P.key(DAN), name = DAN, state = "arrived", price = 10000, paid = 0 }
	DR.button.plan = { marks = { { c = gone, kind = "mailpay" } } }
	eq(DR.CanSkip(), true, "Skip may")
	T.clean(w)
end)
