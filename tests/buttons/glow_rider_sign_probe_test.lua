-- Probes for 2.9.0 GLOW UP's new hover targets on the rider's screens, in the real parent window of the button walk's
-- world (tests/buttons/lib.lua Lib.newWorld; the scenes' demo rows need the Lab's tour, so the rows are put in here):
--   the pay card's roof-light sign: a tooltip only. It is no control (no click script: Lib.controls does not list it, so the
--     button gates need no row for it), the topmost frame at its place is the sign, hovering shows its tooltip, and a real
--     click changes nothing on the screen and sends nothing.
--   a row's GLOW UP badge: its tooltip on hover; a real click on it is the row's click (the request card opens for that
--     driver), as the row's Founder and rank badges do. It IS a control ("[glow_up] <Frame> @Pay.lua", made by
--     UI.GlowBadgeFrame) wherever a lit driver's row shows.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function lit(W, c, name, wire, price, dest)
	local k = W.Key(name)
	W.drivers[k] = { name = name, key = k, dest = dest or "Undercity", price = price or 5000, state = "open", team = 3, service = name,
		heard = c.env.GetTime(), queue = 0, ver = "2.9.0", glow = wire, glowTier = wire and W.GlowTier(wire) or nil }
	return k
end

test("buttons glow rider: the pay card's GLOW UP sign is a hover target: tooltip on hover, a click does nothing", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	local k = lit(W, c, "Mia Runner", "2")
	local wall = c.env.time()
	W.ride = { id = "glowprobe", driver = "Mia Runner", addr = "Mia Runner", driverKey = k, service = "Mia's Rides", dest = "Undercity",
		price = 5000, state = "arrived", at = wall, acceptedAt = wall - 60, arrivedAt = wall - 5 }
	W.db.tipPct = 10
	W.Fire("RIDE", W.ride)
	W.UI.Toggle(true)
	W.UI.Show("found")
	W.UI.RefreshNow()
	w:advance(1.5)
	local sign = W.UI.state.screens.found.glowSign
	ok(sign and sign:IsVisible(), "the sign shows")
	eq(sign.state, "lit", "lit at 10 %")
	for _, ctl in ipairs(Lib.controls(ctx)) do
		ok(ctl.f ~= sign, "the sign is no control (it has no click script): " .. ctl.id)
	end
	eq(c:topAt(sign), sign, "the topmost frame at the sign's place is the sign")
	c:hoverOn(sign)
	w:advance(0.2)
	eq(W.Theme.TipOwner(), sign, "hovering shows the sign's tooltip")
	ok(table.concat(c:visibleTexts(), " | "):find("GLOW UP", 1, true), "the tooltip's title is GLOW UP")
	w:advance(3) -- (the arrival's own rings and pulses settle first: the time alone must not change the look)
	local before, sent, pct, baller = Lib.signature(ctx), c.sent or 0, W.db.tipPct, W.UI.BallerOn()
	c:clickOn(sign)
	w:advance(1)
	eq(Lib.signature(ctx), before, "a click on the sign changes nothing on the screen")
	eq(c.sent or 0, sent, "and sends nothing")
	eq(W.db.tipPct, pct, "the tip is as it was")
	eq(W.UI.BallerOn(), baller, "BALLER MODE is as it was")
	eq(#w.errors, ctx.errors0, "no Lua error")
end)

test("buttons glow rider: a row's GLOW UP badge shows its tooltip, and a click on it is the row's click", function()
	local ctx = Lib.newWorld()
	local W, w, c = ctx.W, ctx.w, ctx.c
	W.ride = nil
	W.db.coach, W.db.advanced = true, true
	W.UI.Toggle(true)
	W.UI.Show("home")
	W.UI.RefreshNow()
	w:advance(1.5)
	-- (a hand-made row ages out of the fake world's list in a second or so: put it in after the page has settled)
	local k = lit(W, c, "Ivy Moss", "7", 7500, "Ratchet")
	W.UI.RefreshNow()
	w:advance(0.1)
	local card = W.UI.state.cards[k]
	local badge = card and card.glow
	ok(badge and badge:IsVisible(), "the BLAZING row's badge shows")
	local found
	for _, ctl in ipairs(Lib.controls(ctx)) do if ctl.f == badge then found = ctl end end
	ok(found, "the badge is a control of the walk")
	eq(found and found.id, "[glow_up] <Frame> @Pay.lua", "its id in the button gates")
	eq(c:topAt(badge), badge, "the topmost frame at the badge's place is the badge")
	c:hoverOn(badge)
	w:advance(0.2)
	eq(W.Theme.TipOwner(), badge, "hovering shows the badge's tooltip")
	ok(table.concat(c:visibleTexts(), " | "):find("Riders have been tipping this driver.", 1, true), "its one line")
	c:clickOn(badge)
	w:advance(1)
	eq(W.UI.state.confirmKey, k, "the click opened that driver's request card, as a click on the row does")
	eq(#w.errors, ctx.errors0, "no Lua error")
end)
