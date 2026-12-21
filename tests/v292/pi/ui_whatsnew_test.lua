local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle WhatsNew respects newsCard=false set before retry", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local W = c.W
	local wn = W.Mod("UI.WhatsNew")
	local v = wn.Version()
	ok(v, "version is present")
	ok(wn.Show(v), "WhatsNew.Show displays the card")
	local card = c.env.WuberNewsCard
	ok(card and card:IsShown(), "card is shown")

	-- Simulate a game hide (cinematic) so st.pending stays set and a retry is scheduled.
	W.Fire("MAYOPEN_CLOSED", "cinematic")
	ok(not card:IsShown(), "card hidden when cinematic starts")
	eq(wn.Pending(), v, "version stays pending after game hide")

	-- Player turns off "Update card" in Settings before the retry runs.
	W.db.newsSeen = "2.4.4"
	W.db.newsCard = false
	eq(wn.Block(), nil, "not blocked before retry")
	w:advance(15)

	ok(not card:IsShown(), "card stays hidden when W.db.newsCard is false")
	eq(wn.Pending(), nil, "pending cleared when W.db.newsCard is false")
	eq(W.db.newsSeen, v, "version counts as seen when W.db.newsCard is false")
	T.clean(w)
end)
