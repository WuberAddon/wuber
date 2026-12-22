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
	eq(times, 1, "the name once: " .. table.concat(E.words(card), " / "))
	ok(E.text(sh.status):find(MAGE, 1, true) and H.visible(sh.status), "in the headline")
	local rank = b.W.Eats.Couriers()[1].rank
	ok(H.visible(sh.headSub) and E.text(sh.headSub):find(b.W.Eats.TitleName(rank), 1, true), "the title: " .. E.text(sh.headSub))
	local function room(a, c) local p, q = H.rect(a), H.rect(c) return p.b - (q.b + q.h) end
	local tr = card.shopHolder.wuberEatsTracker
	local under = room(sh.headSub, sh.what)
	ok(room(sh.status, sh.headSub) < 6, "the title close under the name")
	for name, gap in pairs({ head = room(card.brand, sh.status), wares = under, map = room(sh.what, tr.panel) }) do
		ok(gap >= 6 and gap <= 12, ("%s: %.1f"):format(name, gap))
	end
	done(w)
end)

-- the word in gold inside the words on this frame, against what is really drawn behind it, in every look and theme, over night and over
-- snow (Drawn's own measure takes the words' first colour, not the one inside them) -> how often it was measured
local Wear = dofile(T.dir .. "/gallery/wear.lua")
local function gold(c, frame, what, bad)
	local W, n = c.W, 0
	for _, look in ipairs(Wear.looks(W)) do
		for _, theme in ipairs(Wear.themes(W)) do
			Wear.put(W, { look = look, theme = theme })
			c.world:advance(0.2)
			for behind = 0, 1 do
				Drawn.behind(behind)
				for _, t in ipairs(Drawn.wordsOn(c, frame)) do
					local r, g, b = t[1]:match("Wuber |cff(%x%x)(%x%x)(%x%x)Eats|r")
					if r then
						n = n + 1
						local on = W.Theme.Contrast({ tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }, t[4])
						if on < 4.5 then bad[#bad + 1] = ("%s, %s, %s, over %s: %.2f"):format(what, look, theme, behind == 1 and "snow" or "night", on) end
					end
				end
			end
			Drawn.behind(0)
		end
	end
	return n
end

test("v3 eats name: the gold of \"Eats\" reads at 4.5 to 1 in every look and theme, over night and over snow", function()
	local bad = {}
	do -- on Ride home: the first look and the order screen
		local w = T.newWorld()
		local m, b = E.mage(w, MAGE), T.rider(w, BUYER, { class = "PRIEST" })
		b.W.db.helperNudgeOff = true
		T.settle(w)
		m:setBag(5350, 40)
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
		w:advance(5)
		b.W.UI.Show("home")
		w:advance(3)
		local home = b.W.UI.state.screens.home
		local card = home.content.wuberEatsCard or home.eatsCard
		eq(gold(b, card, "first look", bad), 144, "measured in four looks and 18 themes")
		b:clickOn(card.orderWater)
		w:advance(0.5)
		eq(gold(b, card, "order screen", bad), 144, "measured")
		done(w)
	end
	do -- the card in the game's world that tells a Mage about it
		local w = T.newWorld()
		local m = E.mage(w, MAGE, { level = 60, spells = { 5504 } })
		m.W.db.helperNudgeOff = true
		T.settle(w)
		w:advance(60)
		local Bird = m.W.Mod("UI.Bird")
		ok(Bird.TryMageTip(true), "the card shows: " .. tostring(Bird.MageTipWhy(true)))
		w:advance(0.5)
		eq(gold(m, Bird.MageTipCard(), "in the world", bad), 144, "measured")
		done(w)
	end
	eq(#bad, 0, #bad .. " times it does not read: " .. table.concat(bad, "; ", 1, math.min(#bad, 30)))
end)
