-- A warning under an open trade comes once, not again with every word about the ride; and nobody stays paused for a setup that found no
-- room on the screen.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 said once: the warning about somebody else's trade comes once while that trade is open", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	W.ride = { id = "r6", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived", at = r.env.GetTime(),
		payee = "Mia Runner", payto = "Mia", summoner = "Mia Runner", service = "Mia's Rides" }
	W.OutsideRideGroup = function() return false end
	local n, toast = 0, W.UI.Toast
	W.UI.Toast = function(words, ...) if tostring(words):find("Don't pay this trade", 1, true) then n = n + 1 end return toast(words, ...) end
	local function trade()
		if not w:player("Sly Fox") then w:addBot("Sly Fox", { spot = "Orgrimmar" }) end
		T.H.state[r.env.TradeFrame].shown = true
		ok(w:openTrade(w:player("Sly Fox"), r.player), "control: a trade") w:advance(1.5)
	end
	trade()
	eq(n, 1, "control: said")
	for _ = 1, 3 do w:advance(3) W.Fire("RIDE", W.ride) end
	eq(n, 1, "and not again")
	w:tradeCancel(w:player("Sly Fox")) w:advance(1)
	trade()
	eq(n, 2, "another trade: said again")
	T.clean(w)
end)

test("v300 said once: a driver is never paused for the setup, also not when it finds no room on the screen", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.openDrive(d)
	T.goOnline(d, { price = 20000 }) w:advance(2)
	local DR, D = d.W.Drive, d.W.Driver
	eq(DR.IsPaused(), false, "control: takes riders")
	ok(D.ShowSetup("again"), "control: it opens")
	eq(DR.IsPaused(), false, "takes riders while it stands there")
	D.SetupDone() w:advance(1)
	eq(DR.IsPaused(), false, "control: over")
	local c = d.env.WuberYouDecide
	c.Open = function() return false, "room" end
	eq(D.ShowSetup("again"), false) eq(D.SetupShown(), false)
	eq(DR.IsPaused(), false, "nothing asks: takes riders")
	eq(d.W.Char().youDecideHeld, nil)
	T.clean(w)
end)
