-- Wuber Eats 2.8.0, two things a break test found (lua tests/run.lua "eats break"):
--   1. a ride or booking that starts takes the Eats card and its order sheet off Ride home, as the other cards give way
--      (the card comes back, closed, when the ride or booking is over and an order or Mage is still there);
--   2. the Mage hand-over's "Open trade" is the main action of its screen, so it is gold ("primary") when lit and "dark"
--      when not, never violet.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function button(f, text)
	local found
	local function walk(x)
		if found or type(x) ~= "table" or type(x.GetChildren) ~= "function" then return end
		if H.visible(x) and type(x.label) == "table" and E.text(x.label) == text then found = x return end
		for _, kid in ipairs({ x:GetChildren() }) do walk(kid) end
	end
	walk(f)
	return found
end

local function eatsWorld()
	local w = T.newWorld({ tradeOrder = "real" })
	local m = w:addClient("Ana", { spot = "Orgrimmar", class = "MAGE", money = 100000, level = 60, spells = { 5504, 587 } })
	local d = w:addClient("Zed", { spot = { mapID = 1452, x = 0.61, y = 0.38, zone = "Winterspring", sub = "Everlook" }, class = "WARLOCK", money = 100000, level = 60 })
	local b = w:addClient("Bea", { spot = "Orgrimmar", class = "PRIEST", money = 100000, level = 60,
		saved = { Wuber = { coach = true, helperNudgeOff = true, newsSeen = "2.8.0" } } })
	w:advance(0.1)
	w:advance(2.5)
	T.settle(w) -- wait for network join before the Mage sends its first beacon (off-net retry is 12s since 2.8.1)
	b.W.Char().frontDoor = true
	b.W.Char().eatsOffer = { bought = true }
	d:setBag(6265, 10)
	d.W.Drive.SetDest("Winterspring")
	d.W.Drive.SetPrice(10000)
	d.W.Drive.SetOpen(true)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(5)
	return w, m, d, b
end

test("eats break: a booking that starts takes the Eats card and its order sheet off Ride home", function()
	if not T.HAVE_UI then ok(true, "no UI in this run") return end
	local w, m, d, b = eatsWorld()
	b.W.UI.Toggle(true)
	b.W.UI.Show("home")
	w:advance(0.5)
	local card = b.W.UI.state.screens.home.content.wuberEatsCard
	ok(card and H.visible(card), "the Eats card shows before the booking")
	if not card then T.clean(w) return end
	local ow = button(card, b.W.L["Order water"])
	ok(ow, "Order water shows")
	if ow then
		b:scrollIntoView(ow)
		b:clickOn(ow)
		w:advance(0.5)
	end
	eq(card.isOpen, true, "the order sheet is open")
	local started, why = b.W.Booking.Start("Winterspring", 10000)
	ok(started ~= nil, "the booking starts: " .. tostring(why))
	w:advance(0.5)
	b.W.UI.Show("home")
	w:advance(0.5)
	eq(card:IsShown(), false, "the card is gone while the booking runs")
	ok(not card.isOpen, "and its order sheet is closed")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats break: the card comes back, closed, when the booking is over", function()
	if not T.HAVE_UI then ok(true, "no UI in this run") return end
	local w, m, d, b = eatsWorld()
	b.W.UI.Toggle(true)
	b.W.UI.Show("home")
	w:advance(0.5)
	local card = b.W.UI.state.screens.home.content.wuberEatsCard
	if not card then ok(false, "the card is made") T.clean(w) return end
	ok(b.W.Booking.Start("Winterspring", 10000) ~= nil, "the booking starts")
	w:advance(0.5)
	b.W.UI.Show("home")
	w:advance(0.5)
	eq(card:IsShown(), false, "gone during the booking")
	b.W.Booking.Cancel()
	w:advance(1)
	b.W.UI.Show("home")
	w:advance(0.5)
	eq(card:IsShown(), true, "back after the booking")
	ok(not card.isOpen, "closed (the first look, not the order sheet)")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("eats break: Open trade is gold (primary) when lit and dark when not", function()
	local w, m, b, id = E.accepted()
	if not (id and T.HAVE_UI and type(m.W.Eats.TradeOpenable) == "function") then ok(T.HAVE_UI ~= true or false, "Eats.TradeOpenable is there") T.clean(w) return end
	local W = m.W
	W.db.provenBuild = W.db.provenBuild or {}
	W.db.provenBuild[W.Build()] = { ["trade-open"] = true }
	m:fire("PLAYER_TARGET_CHANGED")
	w:advance(0.1)
	local con = E.console(m)
	local h = con and con.handover and con.handover.wuberHandover
	ok(h and h.open and H.visible(h.open), "Open trade shows")
	if not (h and h.open) then T.clean(w) return end
	eq(h.lit, false, "not lit: no target")
	eq(h.open.style, "dark", "not lit: dark")
	m.player.target = b.player
	m:fire("PLAYER_TARGET_CHANGED")
	w:advance(0.1)
	con = E.console(m)
	h = con and con.handover and con.handover.wuberHandover
	eq(h and h.lit, true, "lit: the order's buyer is the target")
	eq(h and h.open.style, "primary", "lit: gold, the main action of the screen")
	T.clean(w)
end)
