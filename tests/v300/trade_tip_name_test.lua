-- 3.0.0: "Streaming: hide names" is on: the big button names nobody during a trade either, in its title, its lines and its tooltip.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

test("v300 hidden names: the big button's words for a trade that is ready", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local W, DR = d.W, d.W.Drive
	DR.SetOpt("autoTrade", false)
	local dan = w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	W.db.streamHide = true
	W.Fire("SETTINGS", "streamHide")
	ok(w:openTrade(dan, d), "control: the trade is open")
	w:typeTradeMoney(dan, 1, 0, 0)
	w:tradeAccept(dan)
	w:advance(1)
	local plan = DR.Plan()
	ok(plan.acceptTrade and plan.say, "control: the button accepts the trade")
	for _, k in ipairs({ "title", "sub", "say" }) do
		ok(not tostring(plan[k]):find("Dan", 1, true), k .. ": " .. tostring(plan[k]))
	end
	eq(DR.trade.name, DAN, "control: the trade itself knows them")
	T.clean(w)
end)
