local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
test("r27 AUD-09: no fare can be read while a stranger's trade is warned about, and it is back after it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local MIA, SLY = "Mia Runner", "Sly Fox"
	r.W.ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = "Bea Jones", payto = "Bea", summoner = "Bea Jones", service = "Mia's Rides" }
	r.W.db.tipPct = 0
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	local s = r.W.UI.state.screens.found
	ok(H.visible(s.card.big) and #r:findText("to pay now") > 0, "control: before the stranger the page shows its fare")
	w:addBot(SLY, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(SLY), r.player), "the stranger opens trade")
	w:advance(1.5)
	-- (3.0.0: the fare was dimmed; now it is not there, so nobody types it into the wrong trade)
	ok(H.visible(s.alert), "the warning shows")
	ok(not H.visible(s.card) and not H.visible(s.tips) and not H.visible(s.ballerBtn), "no fare, no tips")
	eq(#r:findText("to pay now"), 0, "nothing says what to type")
	w:tradeCancel(r.player)
	w:advance(1.5)
	ok(not H.visible(s.alert) and H.visible(s.card.big) and #r:findText("to pay now") > 0, "the stranger left: the fare is back")
	T.clean(w)
end)
