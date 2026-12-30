-- 3.0.0: with "remove at once" on, a rider who landed and whose ride is a gift goes from the group once the gift can no longer be taken back.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

local function removes(DR)
	local plan = DR.Plan()
	for _, m in ipairs(plan.marks or {}) do if m.kind == "kick" then return m.c.name end end
end

test("v300 gift with remove at once: no removal on the button while the gift can be taken back, then it is there", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	DR.SetOpt("kickNow", true)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	local dan = P.row(d, DAN)
	eq(removes(DR), nil, "control: Dan owes and stays")
	ok(DR.GiftRide(dan, true), "the driver's click on Gift")
	ok(dan.giftHeld, "control: it can be taken back")
	eq(removes(DR), nil, "Dan stays meanwhile")
	ok(DR.GiftUndo(dan), "taken back")
	eq(removes(DR), nil, "Dan owes again and stays")
	ok(DR.GiftRide(dan, true), "the click again")
	w:advance(DR.GIFT_UNDO + 0.5)
	eq(removes(DR), DAN, "the gift stands: the button removes Dan")
	T.clean(w)
end)
