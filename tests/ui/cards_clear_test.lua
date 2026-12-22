-- The offer cards keep clear of what lies over them (UI.Bird): the "Next stop" card moves clear of the driver's big round
-- button (WuberDriveButton) and its console (WuberDriveMini) wherever the driver dragged them, as the dock card does; and a
-- Wuber toast (UI.Toast, FULLSCREEN_DIALOG, it takes clicks) never lies over a card's x or buttons: the card is drawn above it.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "cards clear"
local T = ...
local test, ok, H = T.test, T.ok, T.H

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function overlaps(a, b)
	if not (a and b) then return false end
	return not (a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5)
end

local function onScreen(r, sw, sh)
	return r.l >= -0.5 and r.b >= -0.5 and r.l + r.w <= sw + 0.5 and r.b + r.h <= sh + 0.5
end

-- a Warlock driver gone online, with one open driver to Tarren Mill; settle: seconds after going online
local function driver(sw, settle)
	local w = T.newWorld()
	local d = w:addClient("D1", { spot = "Orgrimmar", class = "WARLOCK", screenW = sw, screenH = 768, saved = { Wuber = { tipsOn = false } } })
	d.W.Char().frontDoor = true
	w:advance(15)
	d.W.Driver.SetOnline(true)
	w:advance(settle)
	local W = d.W
	W.drivers = W.drivers or {}
	W.drivers["mia"] = { name = "Mia", key = "mia", dest = "Tarren Mill", price = 5000, state = "open", team = 3, service = "Mia",
		heard = d.env.GetTime() }
	return w, d, W
end

-- the driver Shift-drags the big button so its top is 'down' below the screen's top, x from the middle
local function dragButton(d, x, down)
	local btn = d.env.WuberDriveButton
	local shift = d.env.IsShiftKeyDown
	d.env.IsShiftKeyDown = function() return true end
	local st = H.state[btn]
	if st and st.scripts and st.scripts.OnDragStart then st.scripts.OnDragStart(btn) end
	btn:ClearAllPoints()
	btn:SetPoint("TOP", d.env.UIParent, "TOP", x / (btn:GetScale() or 1), -down / (btn:GetScale() or 1))
	if st and st.scripts and st.scripts.OnDragStop then st.scripts.OnDragStop(btn) end
	d.env.IsShiftKeyDown = shift
end

-- the Next stop card, forced up for Tarren Mill
local function nextStop(W)
	W.Booking = W.Booking or {}
	W.Booking.ON = true
	W.Booking.Plan = function() return { drivers = { { driver = W.drivers["mia"] } } } end -- stub: one open driver for the place
	W.Heading = W.Heading or {}
	W.Heading.Best = function() return { place = "Tarren Mill", since = GetTime and GetTime() or 0 } end -- stub: the player heads for Tarren Mill
	local Bd = W.Mod("UI.Bird")
	return Bd.TryNextStop(true), Bd.NextStopCard()
end

local function clearOfBig(d, c, sw, what)
	local cr = H.rect(c)
	for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini" }) do
		local f = d.env[name]
		if f and H.visible(f) then
			local fr = H.rect(f)
			ok(not overlaps(cr, fr), string.format("%s: the card (%.1f,%.1f %.1fx%.1f) is clear of %s (%.1f,%.1f %.1fx%.1f)", what,
				cr.l, cr.b, cr.w, cr.h, name, fr.l, fr.b, fr.w, fr.h))
		end
	end
	ok(onScreen(cr, sw, 768), what .. ": the card is on screen")
end

test("cards clear: the Next stop card is clear of the big button dragged to the top middle (Google's case)", function()
	local w, d, W = driver(1366, 10)
	dragButton(d, 0, 140)
	w:advance(0.5)
	local shown, c = nextStop(W)
	ok(shown and c and H.visible(c), "the Next stop card shows")
	clearOfBig(d, c, 1366, "button at the top middle")
	T.clean(w)
end)

test("cards clear: the big button dragged onto a Next stop card that shows: the card moves clear within a second or so", function()
	local w, d, W = driver(1366, 10)
	dragButton(d, -500, 500)
	w:advance(0.5)
	local shown, c = nextStop(W)
	ok(shown and c and H.visible(c), "the Next stop card shows")
	local cr = H.rect(c)
	dragButton(d, 0, 768 - (cr.b + cr.h) + 10)
	w:advance(1.5)
	ok(H.visible(c), "the card still shows")
	clearOfBig(d, c, 1366, "button dragged onto the card")
	T.clean(w)
end)

test("cards clear: the offer card's x closes it while the going-online toast is still up (Google's case)", function()
	local w, d, W = driver(1365, 2)
	W.FlightCost = function() return 2300, 1 end -- stub: a known flight price, so the summon beats flying
	W.FlightTime = function() return 540, "est" end -- stub: a known flight time (9 min)
	w:openTaxiMap(d, NODES)
	w:advance(0.5)
	local c = W.Mod("UI.Bird").Card()
	ok(c and H.visible(c), "the offer card shows")
	local hit = d:clickOn(c.x)
	w:advance(0.5)
	ok(hit == c.x, "the click reached the x, not the toast over it")
	ok(not H.visible(c), "clicking the x closed the offer card")
	T.clean(w)
end)

test("cards clear: a tall toast over the Next stop card: its Not now button still takes the click", function()
	local w, d, W = driver(1366, 10)
	local shown, c = nextStop(W)
	ok(shown and c and H.visible(c), "the Next stop card shows")
	-- one toast at a time shows; a long one grows tall enough to reach down over the card (3.0.0: a toast steps aside for Wuber's cards,
	-- so for this case it is not told of any, and it does not reach as far as the big button: what a card does under a toast that found no other place)
	W.UI.SELF_CARDS = {}
	W.UI.Toast(string.rep("A long warning that wraps. ", 8), "warn")
	w:advance(1.5)
	local cr, under, seen = H.rect(c), false, {}
	for _, t in ipairs(W.UI.ToastFrames()) do
		local tr = H.rect(t)
		seen[#seen + 1] = string.format("(%.0f,%.0f %.0fx%.0f)", tr.l, tr.b, tr.w, tr.h)
		local nr = H.rect(c.notNow)
		local x, y = nr.l + nr.w / 2, nr.b + nr.h / 2
		if H.visible(t) and x >= tr.l and x <= tr.l + tr.w and y >= tr.b and y <= tr.b + tr.h then under = true end
	end
	ok(under, string.format("a toast lies over the Not now button (the case is real): card (%.0f,%.0f %.0fx%.0f), toasts %s", cr.l, cr.b, cr.w, cr.h,
		table.concat(seen, " ")))
	-- (a toast that takes the click opens the Wuber window, which hides the card too: so the frame hit is what counts)
	local hit = d:clickOn(c.notNow)
	w:advance(0.5)
	ok(hit == c.notNow, "the click reached Not now, not the toast over it")
	ok(not H.visible(c), "Not now closed the card")
	T.clean(w)
end)
