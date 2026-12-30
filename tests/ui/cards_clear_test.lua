-- The offer card beside the flight map (UI.Bird) keeps clear of what lies over it: it moves clear of the driver's big round button
-- (WuberDriveButton) and its console (WuberDriveMini) wherever the driver dragged them, and a Wuber toast (UI.Toast, FULLSCREEN_DIALOG, it
-- takes clicks) never lies over its x or button: the card is drawn above it.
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

-- the card beside the open flight map (at: where the map stands, else where the game puts it)
local function offer(w, d, W, at)
	W.FlightCost = function() return 2300, 1 end -- stub: a known flight price, so the summon beats flying
	W.FlightTime = function() return 540, "est" end -- stub: a known flight time (9 min)
	w:openTaxiMap(d, NODES)
	if at then
		d.env.TaxiFrame:ClearAllPoints()
		d.env.TaxiFrame:SetPoint("TOPLEFT", d.env.UIParent, "TOPLEFT", at[1], -at[2])
	end
	w:advance(0.5)
	return W.Mod("UI.Bird").Card()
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

test("cards clear: the offer card is clear of the big button that stands where it would go", function()
	local w, d, W = driver(1366, 10)
	local c = offer(w, d, W)
	ok(c and H.visible(c), "the offer card shows")
	local cr = H.rect(c)
	w:closeTaxiMap(d)
	w:advance(1)
	ok(not H.visible(c), "it went with the map")
	dragButton(d, cr.l + cr.w / 2 - 683, 768 - (cr.b + cr.h) + 10)
	w:advance(0.5)
	c = offer(w, d, W)
	ok(c and H.visible(c), "the offer card shows again")
	clearOfBig(d, c, 1366, "button where the card stood")
	T.clean(w)
end)

test("cards clear: the big button dragged onto the offer card that shows: the card moves clear within a second or so", function()
	local w, d, W = driver(1366, 10)
	local c = offer(w, d, W)
	ok(c and H.visible(c), "the offer card shows")
	local cr = H.rect(c)
	dragButton(d, cr.l + cr.w / 2 - 683, 768 - (cr.b + cr.h) + 10)
	w:advance(1.5)
	ok(H.visible(c), "the card still shows")
	clearOfBig(d, c, 1366, "button dragged onto the card")
	T.clean(w)
end)

test("cards clear: the offer card's x closes it while the going-online toast is still up (Google's case)", function()
	local w, d, W = driver(1365, 2)
	local c = offer(w, d, W)
	ok(c and H.visible(c), "the offer card shows")
	local hit = d:clickOn(c.x)
	w:advance(0.5)
	ok(hit == c.x, "the click reached the x, not the toast over it")
	ok(not H.visible(c), "clicking the x closed the offer card")
	T.clean(w)
end)

for _, name in ipairs({ "x", "book" }) do
	test("cards clear: a tall toast over the offer card: its " .. (name == "x" and "x" or "Book button") .. " still takes the click", function()
		local w, d, W = driver(1366, 10)
		local c = offer(w, d, W)
		ok(c and H.visible(c), "the offer card shows")
		-- one toast at a time shows; a long one grows tall enough to reach down over the card (3.0.0: a toast steps aside for Wuber's cards,
		-- so for this case it is not told of any, and it does not reach as far as the big button: what a card does under a toast that found no other place)
		W.UI.SELF_CARDS = {}
		W.UI.Toast(string.rep("A long warning that wraps. ", 8), "warn")
		w:advance(1.5)
		local toast
		for _, t in ipairs(W.UI.ToastFrames()) do if H.visible(t) then toast = t end end
		local tr, cr = toast and H.rect(toast), H.rect(c)
		ok(toast and overlaps(tr, cr), "the toast lies over the card (the case is real): " .. (tr and string.format("card (%.0f,%.0f %.0fx%.0f), toast (%.0f,%.0f %.0fx%.0f)",
			cr.l, cr.b, cr.w, cr.h, tr.l, tr.b, tr.w, tr.h) or "no toast"))
		-- (the card is moved along, as it is drawn now, until this part lies under the middle of the toast)
		local part = c[name]
		local pr, scale = H.rect(part), c:GetEffectiveScale() / d.env.UIParent:GetEffectiveScale()
		c:ClearAllPoints()
		c:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", (cr.l + tr.l + tr.w / 2 - pr.l - pr.w / 2) / scale, (cr.b + tr.b + tr.h / 2 - pr.b - pr.h / 2) / scale)
		pr = H.rect(part)
		local x, y = pr.l + pr.w / 2, pr.b + pr.h / 2
		ok(x > tr.l and x < tr.l + tr.w and y > tr.b and y < tr.b + tr.h, string.format("%s (%.0f,%.0f) lies under the toast (%.0f,%.0f %.0fx%.0f)", name, x, y, tr.l, tr.b, tr.w, tr.h))
		-- (a toast that takes the click opens the Wuber window, which hides the card too: so the frame hit is what counts)
		local hit = d:clickOn(part)
		w:advance(0.5)
		ok(hit == part, "the click reached " .. name .. ", not the toast over it")
		ok(not H.visible(c), name .. " closed the card")
		T.clean(w)
	end)
end
