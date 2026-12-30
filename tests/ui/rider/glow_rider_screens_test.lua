-- Tests of 2.9.0 GLOW UP on the rider's screens (brief section 5, 8 "tests/ui/rider"): the pay card's five-star sign,
-- the badges on the driver rows and the request card, and that the list never reads the glow. Driver rows are put in
-- W.drivers by hand (no real driver beacons over them), with the version and field 30 a 2.9.0 driver would send.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function row(W, name, ver, glow, extra, env)
	local k = W.Key(name)
	local d = {
		name = name, key = k, dest = "Undercity", price = 5000, state = "open", team = 3,
		service = name, heard = env and env.GetTime() or (W.Now and W.Now()) or 0, queue = 0, ver = ver, glow = glow,
		glowTier = glow and W.GlowTier(glow) or nil,
	}
	for kk, v in pairs(extra or {}) do d[kk] = v end
	W.drivers[k] = d
	return k, d
end

local function arrivedRide(rider, name, price)
	local W = rider.W
	local wall = (rider.env.time and rider.env.time()) or W.Now()
	W.ride = {
		id = "glow1", driver = name, addr = name, driverKey = W.Key(name), service = name, dest = "Undercity",
		price = price or 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5,
	}
	W.Fire("RIDE", W.ride)
	return W.ride
end

local function payScreen(w, rider)
	local W = rider.W
	W.db.coach = true
	W.UI.Show("found")
	W.UI.Refresh(true)
	w:advance(1) -- (the page slides in: the shots and the mouse wait for it)
	return W.Mod("UI.Kit").ui.screens.found
end

local function repaint(w, W)
	W.UI.RefreshNow()
	w:advance(0.05)
end

test("glow rider: the pay card's sign is dark at 0 %, lit at 10 and 20 %, white-gold with BALLER MODE; arrow only on a rise", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, UI = rider.W, rider.W.UI
	local k, d = row(W, BOB, "2.9.0", "2")
	arrivedRide(rider, BOB, 5000)
	W.db.tipPct = 0
	local s = payScreen(w, rider)
	ok(s and s.data.pay and s.card.big:IsVisible(), "control: the page asks for the fare")
	local sign = s.glowSign
	ok(sign, "the pay card has a GLOW UP sign")
	ok(sign:IsVisible(), "0 %: the sign shows (dark, no words)")
	eq(sign.state, "off", "0 %: dark")
	eq(sign.arrow:IsShown(), false, "0 %: no arrow")
	-- it sits at the BALLER row's right end, in the pay card, beside the button (never over it)
	local bb, sr = H.rect(s.ballerBtn), H.rect(sign)
	ok(bb and sr and sr.l >= bb.l + bb.w, "the sign is right of the BALLER MODE button")
	ok(math.abs((sr.b + sr.h / 2) - (bb.b + bb.h / 2)) < 1, "on the BALLER row, centred on it")
	eq(s.ballerBtn.label:GetText(), "BALLER MODE", "the button keeps its words")
	UI.SetTipPct(10) repaint(w, W)
	eq(sign.state, "lit", "10 %: lit")
	eq(sign.arrow:IsShown(), true, "10 % from 2 bars: 3 bars is GLOWING, a tier up: the arrow")
	local tier, up = UI.GlowWould(W.Mod("UI.Kit").rideView())
	eq(tier, 2, "UI.GlowWould: GLOWING")
	eq(up, true, "UI.GlowWould: up")
	UI.SetTipPct(20) repaint(w, W)
	eq(sign.state, "lit", "20 %: lit")
	-- bars 3 (GLOWING): one more bar stays GLOWING, so no arrow
	d.glow, d.glowTier = "3", 2
	repaint(w, W)
	eq(sign.state, "lit", "20 % on 3 bars: lit")
	eq(sign.arrow:IsShown(), false, "20 % on 3 bars: 4 bars is still GLOWING, no arrow")
	eq(select(2, UI.GlowWould(W.Mod("UI.Kit").rideView())), false, "UI.GlowWould: not up")
	UI.SetTipPct(0)
	UI.ToggleBaller() repaint(w, W)
	eq(sign.state, "baller", "BALLER MODE on: white-gold")
	eq(sign.arrow:IsShown(), true, "a BALLER tip on 3 bars lands on 6 (BLAZING): the arrow")
	-- SUPERNOVA: a counted ride keeps the tier, never an arrow
	d.glow, d.glowTier = "X", 4
	repaint(w, W)
	eq(sign.state, "baller", "SUPERNOVA, BALLER on: white-gold")
	eq(sign.arrow:IsShown(), false, "SUPERNOVA keeps the tier: no arrow")
	UI.ToggleBaller()
	UI.SetTipPct(0) repaint(w, W)
	eq(sign.state, "off", "back to 0 %: dark again")
	T.clean(w)
end)

test("glow rider: the sign and the badges are absent for a driver under 2.9.0, for wire 0 and for an unknown row", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, UI = rider.W, rider.W.UI
	local k, d = row(W, BOB, "2.9.0", "6")
	arrivedRide(rider, BOB, 5000)
	W.db.tipPct = 10
	local s = payScreen(w, rider)
	local full = H.rect(s.endRide).w
	ok(s.glowSign:IsVisible(), "control: a 2.9.0 driver lit at 6 bars has the sign")
	ok(H.rect(s.ballerBtn).w < full, "control: the BALLER button gives the sign its room")
	eq(UI.GlowBadgeTier(k), 3, "control: the badge would show BLAZING")
	local cases = {
		{ "a 2.8.2 driver", function() d.ver = "2.8.2" end },
		{ "a driver who switched GLOW UP off (wire 0)", function() d.ver, d.glow, d.glowTier = "2.9.0", "0", 0 end },
		{ "a row never heard", function() W.drivers[k] = nil end },
	}
	for _, c in ipairs(cases) do
		row(W, BOB, "2.9.0", "6")
		d = W.drivers[k]
		c[2]()
		repaint(w, W)
		eq(s.glowSign:IsShown(), false, c[1] .. ": no sign")
		eq(math.floor(H.rect(s.ballerBtn).w + 0.5), math.floor(full + 0.5), c[1] .. ": the BALLER button is the 2.8.2 width")
		eq(UI.GlowSignState(W.Mod("UI.Kit").rideView()), nil, c[1] .. ": no sign state")
		eq(UI.GlowWould(W.Mod("UI.Kit").rideView()), nil, c[1] .. ": no forecast")
		eq(UI.GlowBadgeTier(k), nil, c[1] .. ": no badge")
	end
	T.clean(w)
end)

test("glow rider: a click on the sign goes to the sign and does nothing but show its tooltip", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)
	local W, UI = rider.W, rider.W.UI
	row(W, BOB, "2.9.0", "2")
	arrivedRide(rider, BOB, 5000)
	W.db.tipPct = 10
	local s = payScreen(w, rider)
	local sign = s.glowSign
	ok(sign:IsVisible(), "control: the sign shows")
	local top = rider:topAt(sign)
	ok(top == sign, "the topmost frame at the sign's place is the sign (got " .. tostring(top) .. ")")
	rider:hoverOn(sign)
	w:advance(0.1)
	eq(W.Theme.TipOwner(), sign, "hovering the sign shows its tooltip")
	local before = { pct = W.db.tipPct, baller = UI.BallerOn(), sent = rider.sent or 0, texts = table.concat(rider:visibleTexts(), "|"), ride = W.ride.state }
	rider:clickOn(sign)
	w:advance(0.2)
	eq(W.db.tipPct, before.pct, "the tip is unchanged")
	eq(UI.BallerOn(), before.baller, "BALLER MODE is unchanged")
	eq(rider.sent or 0, before.sent, "nothing was sent")
	eq(W.ride.state, before.ride, "the ride is unchanged")
	eq(table.concat(rider:visibleTexts(), "|"), before.texts, "nothing on the screen changed (the tooltip stays as it was)")
	T.clean(w)
end)

test("glow rider: badges on the driver rows and the request card; the list's order is the same with and without glows", function()
	local w = T.newWorld()
	local rider = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local W, UI = rider.W, rider.W.UI
	W.db.coach = true
	W.db.advanced = true
	local names = { "Ada Lit", "Bea Glowing", "Cy Blazing", "Di Nova", "Ed Plain", "Flo Old" }
	local prices = { 4000, 6000, 5000, 3000, 7000, 4500 }
	local function fill(withGlow)
		local wire = withGlow and { "1", "4", "7", "X", nil, "9" } or {}
		for i, n in ipairs(names) do
			row(W, n, i == 6 and "2.8.1" or "2.9.0", wire[i], { price = prices[i], dest = "Undercity" }, rider.env)
		end
	end
	local function order()
		local out = {}
		for _, d in ipairs(UI.Drivers()) do out[#out + 1] = d.key end
		return table.concat(out, ",")
	end
	fill(false)
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(0.1)
	local plain = order()
	fill(true)
	W.UI.RefreshNow()
	w:advance(0.1)
	eq(order(), plain, "UI.Drivers: the same order with glows on the rows")
	local cards = W.Mod("UI.Kit").ui.cards
	local want = { 1, 2, 3, 4, nil, nil }
	for i, n in ipairs(names) do
		local c = cards[W.Key(n)]
		ok(c, "the row of " .. n)
		local shown = c.glow ~= nil and c.glow:IsShown()
		eq(shown and c.glow.tier or nil, want[i], n .. ": the badge's tier")
		if want[i] then
			eq(math.floor(c.glow:GetWidth() + 0.5), 18, n .. ": an 18 px badge (its picture is made for 18 and more)")
			ok(type(c.glow.line) == "string" and c.glow.line:find(W.GLOW.NAMES[want[i]], 1, true), n .. ": one tooltip line naming the tier")
			-- the badge sits on the name's line, after the name (and its medal), inside the row
			local tr, gr = H.rect(c.title), H.rect(c.glow)
			ok(gr.l >= tr.l, n .. ": the badge is after the name's start")
			ok(gr.l + gr.w <= H.rect(c).l + H.rect(c).w, n .. ": inside the row")
		end
	end
	-- a click on a badge is the row's click (the badge only adds its tooltip)
	local c1 = cards[W.Key(names[1])]
	local t = rider:topAt(c1.glow)
	ok(t == c1.glow, "the badge takes the hover")
	-- the request card
	local k = W.Key(names[3])
	T.openConfirm(rider, k)
	w:advance(1)
	fill(true) -- (the hand-made rows age out of the fake world's list meanwhile: heard again)
	W.UI.RefreshNow()
	w:advance(0.05)
	local s = W.UI.state.screens.confirm
	local badge = s.glow.art
	ok(badge and badge:IsVisible(), "the request card shows the badge")
	eq(badge.tier, 3, "BLAZING on the request card")
	eq(math.floor(badge:GetWidth() + 0.5), 18, "18 px")
	ok(H.rect(badge).b + 18 <= H.rect(s.card).b + 0.5, "in the row of signs under the driver")
	W.drivers[k].ver = "2.8.2"
	W.UI.RefreshNow()
	w:advance(0.1)
	eq(badge:IsVisible(), false, "a 2.8.2 driver: no badge on the request card")
	T.clean(w)
end)
