local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

test("r47 e3: audit C27r-6: the empty Home's ring pulse runs again after a search is cleared", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false, openMapHint = true } } })
	w:advance(15)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(3)
	-- (3.0.0: the portal stands where the disc and its rings were; it has a place in the turning list while it moves)
	local portal = W.UI.state.screens.home.parts.empty.portal
	ok(H.visible(portal), "control: the empty state and its portal show")
	ok(portal.turningAt, "control: the portal turns on the fresh empty Home")
	W.UI.SetSearch("Gadgetzan")
	w:advance(2)
	ok(H.visible(W.UI.state.screens.home.bounty), "(search: the bounty layout; its portal is as large as the words leave it room, or not there)")
	W.UI.SetSearch("")
	w:advance(3)
	ok(H.visible(portal), "the portal is back after clearing the search")
	ok(portal.turningAt, "the portal is back on the empty Home but never turned again (the player sees a still one)")
	T.clean(w)
end)
