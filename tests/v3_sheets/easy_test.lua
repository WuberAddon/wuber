-- Version 3, UI.Driver.Sheets: a new driver sets price, place and key on one sheet with single clicks and nothing typed: - and +, the
-- place by its name with "Another place", the places of this map, what riders would see instead, and the big button's key.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = o.spot or "Undercity" })
	w:advance(15)
	local W = a.W
	W.SetAdvanced(o.simple ~= true)
	W.UI.WindowWide(false)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local g = { w = w, a = a, W = W, DR = W.Drive, D = W.Driver, c = W.Char() }
	function g.open()
		ok(g.D.ShowSheet("sheet"), "the sheet opens")
		w:advance(1)
		g.s = W.UI.drive.screens.sheet
		return g.s
	end
	function g.click(b)
		a:clickOn(b)
		w:advance(0.5)
	end
	return g
end
local function data(g, form)
	local f = { price = "1g", mode = "here", place = "", also = "", name = "" }
	for k, v in pairs(form or {}) do f[k] = v end
	return g.W.Mod("UI.Driver.Sheets").Data({ view = "price", form = f })
end
local function names(d)
	local out = {}
	for i, h in ipairs(d.hits) do out[i] = h.place end
	return table.concat(out, ", ")
end

test("v3 sheets easy: + and - set the price with single clicks, and - rests at the lowest fare and says so", function()
	local g = driver({ simple = true })
	local W, c = g.W, g.c
	c.price = 10000
	local s = g.open()
	eq(s.price:Text(), W.Money(10000))
	local lowest = W.Lf("Wuber's lowest fare is %s", W.Money(W.MIN_PRICE))
	ok(s.less.inactive, "nothing goes under the lowest fare") eq(s.less.why, lowest)
	eq(s.priceNote:IsShown(), false, "Simple: no words about it")
	g.click(s.more)
	eq(s.price:Text(), W.Money(12500)) ok(not s.less.inactive, "now - works")
	eq(c.price, 10000, "nothing is saved before Save")
	g.click(s.more) g.click(s.less)
	eq(s.price:Text(), W.Money(12500))
	g.click(s.save)
	eq(c.price, 12500, "two clicks and Save") ok(not s.frame.open)
	T.clean(g.w)
end)

test("v3 sheets easy: the steps of - and +: quarters, from 5g halves, from 20g whole gold; a typed price goes on to the next step", function()
	local g = driver()
	local W = g.W
	for _, r in ipairs({ { "1g", 10000, 12500 }, { "1g 10s", 10000, 12500 }, { "1g 25s", 10000, 15000 }, { "5g", 47500, 55000 }, { "5g 50s", 50000, 60000 },
		{ "20g", 195000, 210000 }, { "21g", 200000, 220000 }, { "10s", 10000, 10000 } }) do
		local d = data(g, { price = r[1] })
		eq(W.Money(d.less) .. " / " .. W.Money(d.more), W.Money(r[2]) .. " / " .. W.Money(r[3]), r[1])
	end
	g.c.price = 15000
	local d = data(g, { price = "nonsense" })
	eq(d.more, 17500, "a price nobody can read: from the saved one") eq(d.moreOff, nil)
	g.DR.PriceFrom = function() return "bea click" end -- (a crew member's window)
	d = data(g, { price = "3g" })
	eq(d.lessOff, W.L["Follows your driver's setting."]) eq(d.moreOff, d.lessOff, "the captain's price counts: both rest")
	T.clean(g.w)
end)

test("v3 sheets easy: the place is said by its name; Another place offers the places of this map before anything is typed; one click takes one", function()
	local g = driver({ simple = true })
	local W, c, a = g.W, g.c, g.a
	local s = g.open()
	local here, else_ = s.where.buttons[1], s.where.buttons[2]
	eq(s.spot:GetText(), W.PlaceLabel("Undercity"))
	ok(else_:IsVisible() and not here:IsVisible(), "one button, the way to change it")
	g.click(else_)
	ok(here:IsVisible() and not else_:IsVisible(), "and now the way back")
	ok(s.hits[1]:IsVisible(), "places to click, with an empty box")
	eq(s.keyCard, nil, "and no key for the big button under them: it is in Settings, Driving")
	for _, h in ipairs(s.hits) do
		if h:IsShown() then
			local p = W.PlaceNamed(h.place)
			ok(p and p.zone == "Tirisfal Glades" and p.kind ~= "city", "a place of the zone around the city: " .. tostring(h.place))
		end
	end
	local want = s.hits[1].place
	g.click(s.hits[1])
	eq(s.search:Text(), want) eq(s.spot:GetText(), W.PlaceLabel(want))
	ok(not s.search:IsVisible() and not s.hits[1]:IsVisible(), "its name stands once: the box is put away")
	g.click(s.save)
	eq(c.dest, want, "saved") ok(not s.frame.open)
	-- and back: the place goes with me again
	g.open()
	eq(s.spot:GetText(), W.PlaceLabel(want), "it opens on the saved place") ok(not s.search:IsVisible())
	g.click(here)
	eq(s.spot:GetText(), W.PlaceLabel("Undercity"))
	g.click(else_)
	eq(s.search:Text(), "", "another one than the last: an empty box") ok(s.search:IsVisible() and s.hits[1]:IsVisible())
	a:type(s.search.edit, "Ratchet", false)
	ok(s.search:IsVisible(), "while it is typed the box stays") eq(s.spot:GetText(), W.PlaceLabel("Ratchet"))
	g.click(here)
	g.click(s.save)
	eq(c.dest, "", "where I stand")
	T.clean(g.w)
end)

test("v3 sheets easy: out in a zone the nearest places of its map are offered, for my side only, and none that counts only at its door", function()
	local g = driver({ spot = "Ratchet" })
	local W = g.W
	local d = data(g, { mode = "choose" })
	eq(#d.hits, 3)
	local map, x, y = W.MyPosition()
	local last = 0
	for _, h in ipairs(d.hits) do
		local p = W.PlaceNamed(h.place)
		eq(p.mapID, map, h.place) ok(h.place ~= "Ratchet" and W.PlaceUsable(p) and not p.r, h.place)
		local far = x and y and (p.x - x) ^ 2 + (p.y - y) ^ 2 or 0
		ok(far >= last, h.place .. " is not nearer than the one before it")
		last = far
	end
	eq(#data(g, { mode = "choose", place = "Ratchet" }).hits, 0, "a place is chosen: nothing to pick from")
	eq(#data(g, { mode = "here" }).hits, 0)
	ok(d.spot.sub ~= nil, "Advanced: what an empty box means")
	W.SetAdvanced(false)
	eq(data(g, { mode = "choose" }).spot.sub, nil, "Simple: the button says it")
	T.clean(g.w)
end)

test("v3 sheets easy: where the map is not known, nothing is offered and typing still works", function()
	local g = driver()
	g.W.MyPosition = function() return nil end
	eq(names(data(g, { mode = "choose" })), "")
	ok(names(data(g, { mode = "choose", place = "ratch", query = "ratch" })):find("Ratchet", 1, true))
	T.clean(g.w)
end)

test("v3 sheets easy: a place where I do not stand: the sheet says before Save what riders see; the place I stand in says nothing", function()
	local g = driver()
	local W, DR, c = g.W, g.DR, g.c
	local away = W.Lf("You're in %s, so riders see %s.", W.PlaceLabel("Undercity"), W.PlaceLabel("Undercity"))
	eq(data(g, { mode = "choose", place = "Ratchet" }).spot.warn, away)
	eq(data(g, { mode = "choose", place = "Undercity" }).spot.warn, nil, "I stand there")
	eq(data(g, { mode = "choose", place = "" }).spot.warn, nil, "none chosen")
	eq(data(g, { mode = "choose", place = "ratch" }).spot.warn == nil or W.PlaceNamed("ratch") ~= nil, true, "a part of a name is no place yet")
	eq(data(g, {}).spot.warn, nil, "where I stand")
	-- the question asked about a place that is not saved leaves the saved one alone
	eq(c.dest, "") eq(DR.ChosenMismatch("Ratchet"), "Ratchet") eq(DR.ChosenMismatch("Undercity"), nil) eq(DR.ChosenMismatch(), nil)
	-- a Warlock of the crew who summons somewhere else: it is their place riders see
	local real = DR.ChosenMismatch
	DR.ChosenMismatch = function() return "Ratchet", "Orgrimmar" end
	eq(data(g, { mode = "choose", place = "Ratchet" }).spot.warn, W.Lf("Your Warlock is in %s, so riders see %s.", W.PlaceLabel("Orgrimmar"), W.PlaceLabel("Orgrimmar")))
	DR.ChosenMismatch = function() return "Ratchet" end
	eq(data(g, { mode = "choose", place = "Ratchet" }).spot.warn, W.Lf("You're listed where you stand: go to %s to be listed there", W.PlaceLabel("Ratchet")), "it is not known where")
	DR.ChosenMismatch = real
	c.dest = "Ratchet"
	eq(DR.ChosenMismatch(), "Ratchet", "the console asks about the saved one, as before") eq(DR.ChosenMismatch("Undercity"), nil)
	local s = g.open()
	ok(s.warn:IsVisible() and s.warn:GetText() == away, "it stands on the sheet")
	g.click(s.where.buttons[1])
	ok(not s.warn:IsShown(), "gone with the place")
	T.clean(g.w)
end)

test("v3 sheets easy: the other names of a place stay with it: \"uc\" never comes along to Ratchet, in Simple neither", function()
	for _, simple in ipairs({ false, true }) do
		local g = driver({ simple = simple })
		local a, c = g.a, g.c
		c.dest, c.destWords = "Undercity", "uc, under city"
		local s = g.open()
		g.click(s.save)
		eq(c.dest .. "/" .. c.destWords, "Undercity/uc, under city", "saved as it was: they stay")
		g.open()
		g.click(s.where.buttons[1])
		g.click(s.where.buttons[2])
		a:type(s.search.edit, "Undercity", false)
		if s.also then eq(s.also:Text(), "uc, under city", "the saved place again: its names are back") end
		a:type(s.search.edit, "Ratchet", false)
		if s.also then eq(s.also:Text(), "") end
		g.click(s.save)
		eq(c.dest .. "/" .. c.destWords, "Ratchet/", simple and "Simple" or "Advanced")
		T.clean(g.w)
	end
end)

test("v3 sheets easy: /wuber drive dest keeps to the same rule: the saved place keeps its other names, another one starts with none", function()
	local g = driver()
	local c = g.c
	local function typed(words) g.a:slash("/wuber drive dest " .. words) g.w:advance(0.5) return c.dest .. "/" .. c.destWords end
	c.dest, c.destWords = "Undercity", "uc, under city"
	eq(typed("undercity"), "undercity/uc, under city", "the same place")
	eq(typed("Ratchet"), "Ratchet/")
	c.dest, c.destWords = "Undercity", "uc, under city"
	eq(typed("auto"), "/", "where I stand")
	T.clean(g.w)
end)

test("v3 sheets easy: what riders are told after Save is what the sheet said", function()
	local g = driver()
	for _, place in ipairs({ "Ratchet", "Undercity", "Orgrimmar" }) do
		local warn = data(g, { mode = "choose", place = place }).spot.warn
		g.DR.SetDest(place)
		local told = g.DR.ChosenMismatch() == nil
		eq(warn == nil, told, place)
	end
	T.clean(g.w)
end)

test("v3 sheets easy: what others ask here is one short line; only Advanced says what they ask elsewhere when nobody is here", function()
	local g = driver({ simple = true })
	local W = g.W
	local lo, hi, n = 10000, 20000, 4
	W.DriverList.PriceRange = function(place) if place then return lo, 15000, hi, n end end
	eq(data(g).market, W.Lf("Others in %s ask %s to %s", W.PlaceLabel("Undercity"), W.Money(lo), W.Money(hi)))
	hi = 10000
	eq(data(g).market, W.Lf("Others in %s ask %s", W.PlaceLabel("Undercity"), W.Money(lo)))
	n = 1
	eq(data(g).market, W.Lf("One open driver in %s asks %s now", W.PlaceLabel("Undercity"), W.Money(lo)))
	eq(data(g).priceNote, nil) ok(data(g, { price = "x" }).priceNote ~= nil and data(g, { price = "10s" }).priceNote ~= nil, "a wrong price is still explained")
	W.SetAdvanced(true)
	n, hi = 4, 20000
	eq(data(g).market, W.Lf("Others in %s ask %s to %s", W.PlaceLabel("Undercity"), W.Money(lo), W.Money(hi)), "Advanced: the same")
	W.DriverList.PriceRange = function(place) if not place then return lo, 15000, hi, n end end
	ok(data(g).market:find("No other open drivers", 1, true), "Advanced: " .. tostring(data(g).market))
	W.SetAdvanced(false)
	eq(data(g).market, nil, "Simple: no words")
	T.clean(g.w)
end)

test("v3 sheets easy: price and place, and nothing else: the key of the big button is not on it, and stays as it was", function()
	local g = driver({ simple = true })
	local W = g.W
	W.db.drive.button = W.db.drive.button or {}
	W.db.drive.button.key = "F6"
	local s = g.open()
	eq(s.keyCard, nil, "no key on it") eq(s.setKey, nil)
	eq(#g.a:findText("Key for the big button"), 0, "nor its words")
	s.frame:Close(true)
	g.w:advance(1)
	eq(W.db.drive.button.key, "F6", "the key is as it was")
	T.clean(g.w)
end)

test("v3 sheets easy: Settings, Driving starts with the key", function()
	local g = driver({ simple = true })
	local page = g.W.Mod("UI.Settings.Pages").Data("driving")
	local groups = page.groups
	eq(groups[1].rows[1].id, "drive.key")
	T.clean(g.w)
end)

test("v3 sheets easy: a new driver in Simple is told nothing about writing adverts when opening", function()
	for _, simple in ipairs({ true, false }) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity" })
		w:advance(5)
		a.W.SetAdvanced(not simple)
		local seen, toast = 0, a.W.UI.Toast
		a.W.UI.Toast = function(text, ...)
			if tostring(text):find("put the word Wuber in any advert", 1, true) then seen = seen + 1 end
			return toast(text, ...)
		end
		T.goOnline(a)
		w:advance(1)
		eq(seen, simple and 0 or 1, simple and "Simple" or "Advanced")
		T.clean(w)
	end
end)

test("v3 sheets easy: the first opening makes the place and the key one frame later, also with a place chosen: every part in its order, once", function()
	local g = driver()
	ok(g.D.ShowSheet("sheet", { dest = "Undercity" }), "the sheet opens")
	local s = g.W.UI.drive.screens.sheet
	ok(not s.where and not s.search, "control: the first frame has the price, the name and Save")
	g.w:advance(1)
	local at = 1e9
	for _, part in ipairs({ "hero", "where", "alsoLabel", "also", "nameLabel", "service" }) do
		ok(s[part] and s[part]:IsVisible(), part .. " is there")
		local top = s[part]:GetTop()
		ok(top < at, part .. " stands under the part before it")
		at = top
	end
	local where = s.where
	s.frame:Close(true)
	ok(g.D.ShowSheet("sheet"), "again")
	ok(s.where:IsVisible(), "the second opening has all of it at once")
	g.w:advance(1)
	ok(s.where == where, "and makes nothing anew")
	eq(#g.w.errors, 0, "no Lua error")
	T.clean(g.w)
end)

test("v3 sheets easy: nothing jumps at the first opening: the sheet has not come up yet when the place and the key are made, then it only rises", function()
	for _, still in ipairs({ false, true }) do
		local g = driver()
		local W = g.W
		W.Theme.ReduceMotion = function() return still end
		g.w.frameStep = 0.016 -- (the game's frames, not the fake game's long ones)
		g.w:advance(0.2)
		ok(g.D.ShowSheet("sheet"), "the sheet opens")
		local s = W.UI.drive.screens.sheet
		local card, foot = s.frame.card, s.frame:GetBottom()
		ok(not s.where, "control: the place comes later")
		if still then eq(s.frame:GetAlpha(), 0, "the first frame shows nothing of it")
		else ok(card:GetTop() <= foot + 0.5, "the first frame shows nothing of it") end
		g.w:advance(0.016)
		ok(s.where ~= nil and s.service ~= nil, "the next one has every part")
		local whole, up = card:GetHeight(), s.save:GetBottom() - card:GetBottom()
		local top = card:GetTop()
		ok(still or top < foot + whole / 2, "and it has only begun to come up")
		for _ = 1, 40 do
			g.w:advance(0.016)
			eq(math.floor(card:GetHeight() + 0.5), math.floor(whole + 0.5), "its size is the last one already")
			eq(math.floor(s.save:GetBottom() - card:GetBottom() + 0.5), math.floor(up + 0.5), "Save sits still in it")
			ok(card:GetTop() >= top - 0.5, "it never goes back")
			top = card:GetTop()
		end
		ok(math.abs(card:GetBottom() - foot) < 0.5 and s.frame:GetAlpha() == 1, "and it is all there")
		T.clean(g.w)
	end
end)

test("v3 sheets easy: a sheet that gets another height while it rises goes on from where it is", function()
	local g = driver()
	ok(g.D.ShowSheet("sheet"), "the sheet opens")
	local sh = g.W.UI.drive.screens.sheet.frame
	g.w:advance(0.05)
	local p, h = sh.at, sh.sheetH
	ok(p > 0 and p < 1, "control: on its way")
	sh:SetSheetHeight(h - 100)
	ok(math.abs(sh.card:GetTop() - sh:GetBottom() - p * (h - 100)) < 0.5, "as far up as before, for its new height")
	T.clean(g.w)
end)
