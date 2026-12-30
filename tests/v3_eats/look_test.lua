-- Version 3, the part "eats": an order on its way (its map, its words), and the gold of the name "Wuber Eats". Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
local MAGE, BUYER = T.ANA, T.BEA
local ORG = { mapID = 1454, x = 0.25, y = 0.75, zone = "Orgrimmar", sub = "" }

-- a buyer in the middle of Orgrimmar whose order a Mage has accepted
local function accepted()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = ORG })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = { mapID = 1454, x = 0.5, y = 0.5, zone = "Orgrimmar", sub = "" } })
	b.W.db.helperNudgeOff = true
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	return w, m, b
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function holder(b)
	local f = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	f:SetSize(300, 400)
	f:SetPoint("CENTER")
	return f
end

test("v3 eats map: the line to a courier at any edge ends under the face, inside the map", function()
	local w, _, b = accepted()
	local h, map, line = holder(b), b.W.Map, nil
	local real = map.RouteOnPanel
	map.RouteOnPanel = function(...) line = real(...) return line end
	for _, at in ipairs({ { 0.5, 0.01 }, { 0.5, 0.99 }, { 0.01, 0.5 }, { 0.99, 0.5 }, { 0.01, 0.01 }, { 0.99, 0.99 } }) do
		b.W.Eats.PinView = function() return { state = "shown", map = 1454, x = at[1], y = at[2], alpha = 1 } end
		b.W.Eats.TrackerDraw(h, 300, 0)
		local tr = h.wuberEatsTracker
		local on, pin, rings, where = H.rect(tr.panel), H.rect(tr.pin), 0, at[1] .. ", " .. at[2]
		local x, y = pin.l + pin.w / 2, pin.b + pin.h / 2
		ok(line and H.visible(line.frame), where .. ": the line is drawn")
		for _, t in ipairs({ line.frame:GetRegions() }) do -- (its end: a ring and the glow round it)
			local r = H.rect(t)
			if H.visible(t) and r then
				rings = rings + 1
				ok(math.abs(r.l + r.w / 2 - x) < 1 and math.abs(r.b + r.h / 2 - y) < 1, where .. ": the line's end is under the face, not beside it")
				ok(r.l >= on.l - 0.1 and r.b >= on.b - 0.1 and r.l + r.w <= on.l + on.w + 0.1 and r.b + r.h <= on.b + on.h + 0.1, where .. ": and whole")
			end
		end
		eq(rings, 3, where .. ": one ring, on its dark ground, in one glow")
	end
	done(w)
end)

test("v3 eats map: a map panel without shades (the new Ride home's) is drawn like any other", function()
	local w, _, b = accepted()
	local HM = b.W.Mod("UI.Rider.HomeMap")
	local real = HM.NewPanel
	HM.NewPanel = function(...)
		local m = real(...)
		if m.shade then m.shade:Hide() end
		m.shade, m.shadeBottom = nil, nil
		return m
	end
	local h = holder(b)
	local y = b.W.Eats.TrackerDraw(h, 300, 0)
	ok(y > 96 and H.visible(h.wuberEatsTracker.panel) and H.visible(h.wuberEatsTracker.pin), "the map and the face on it")
	done(w)
end)

test("v3 eats order: accepted: the Mage's name once, the title under it, and even room between the parts", function()
	local w, m, b = accepted()
	local card = E.card(b, 324)
	w:advance(1)
	local sh, times = card.shop, 0
	for _, s in ipairs(E.words(card)) do if s:find(MAGE:match("%a+"), 1, true) then times = times + 1 end end
	-- (3.0.0: and once more over the Mage's side of the picture of the trade, as the game's own trade window has it)
	eq(E.text(sh.strip.deal.mage), MAGE, "the name on the Mage's side of the trade")
	eq(times - 1, 1, "else the name once: " .. table.concat(E.words(card), " / "))
	ok(E.text(sh.status):find(MAGE, 1, true) and H.visible(sh.status), "in the headline")
	local rank = b.W.Eats.Couriers()[1].rank
	ok(H.visible(sh.title) and E.text(sh.title):find(b.W.Eats.TitleName(rank), 1, true), "the title: " .. E.text(sh.title))
	local function room(a, c) local p, q = H.rect(a), H.rect(c) return p.b - (q.b + q.h) end
	local tr = sh.track.wuberEatsTracker
	local under = room(sh.face, tr.panel) -- (3.0.0: the courier beside the headline; the wares are in the picture of the trade)
	ok(room(sh.status, sh.title) < 6, "the title close under the name")
	for name, gap in pairs({ head = room(card.brand, sh.face), map = under, pay = room(sh.track, sh.strip.typeLine), wares = room(sh.strip.typeLine, sh.strip.deal) }) do
		ok(gap >= 6 and gap <= 12, ("%s: %.1f"):format(name, gap))
	end
	done(w)
end)

test("v3 eats name: no gold \"Eats\" of its own is drawn on the Eats tab or on Ride home, where light grounds would swallow it", function()
	-- (until 24 Dec the first look on Ride home had the gold word, and this measured it in every look and theme: that card is gone, the
	-- tab's title is in the heading's own colour, which tests/v3_shell measures for every page)
	local w = T.newWorld()
	local m, b = E.mage(w, MAGE), T.rider(w, BUYER, { class = "PRIEST" })
	b.W.db.helperNudgeOff = true
	T.settle(w)
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(5)
	local function none(c, frame, what)
		local list = Drawn.wordsOn(c, frame)
		ok(#list > 0, "control: " .. what .. " has words")
		for _, t in ipairs(list) do ok(not t[1]:find("Wuber |cff%x+Eats"), what .. ": " .. t[1]) end
	end
	b.W.UI.Show("home")
	w:advance(3)
	none(b, b.W.UI.state.screens.home.content, "Ride home")
	b.W.UI.Show("Eats")
	w:advance(1)
	none(b, E.home(b), "the list")
	b.W.Eats.OpenOrder({ water = true })
	w:advance(1)
	none(b, E.home(b), "the order screen")
	m.W.Eats.OpenMage()
	w:advance(2)
	none(m, E.home(m), "the Mage's page")
	done(w)
end)
