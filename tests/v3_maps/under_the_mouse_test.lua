-- (3.0.0) The world map and the flight map under the player's mouse: a click opens the driver and the price that the card says, never what
-- changed too late to be read; the buttons and cards keep out of each other's way; what must not move does not.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local BARRENS = 1413
local function world(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.fx = "full"
	return w, r
end
local function driver(r, key, o)
	o = o or {}
	local d = { key = key, name = key, dest = o.dest or "Ratchet", price = o.price or 5000, state = o.state or "open", team = 3, seats = 4,
		mapID = BARRENS, x = o.x or 0.5, y = o.y or 0.5, rank = o.rank, heard = r.env.GetTime() }
	r.W.drivers[key] = d
	return d
end
local function pins(r) return r.W.Mod("UI.Map.Base").pins end
local function pinOf(r, key) for _, p in ipairs(pins(r)) do if p.key == key and p:IsShown() then return p end end end
local function open(w, r) r.W.Map.Open(BARRENS) w:advance(1) end
-- the words of the card that is up
local function card(r)
	local out, o = {}, r.W.Theme.TipOwner()
	if not o then return "" end
	for _, f in ipairs(r.widgets) do
		if f.owner == o and f.title and f.lines and f.shown then for _, s in ipairs(f.shown) do out[#out + 1] = s.words end end
	end
	return table.concat(out, " / ")
end
-- what a click did: log = { "picked", "bob stone" } (the page that opens says "picked" once more: not counted), and the words that were said
local function watch(r)
	local UI, log, said = r.W.UI, {}, {}
	local show, picked, toast = UI.Show, UI.Picked, UI.Toast
	UI.Show = function(a, b, ...) if a == "confirm" then log[#log + 1] = b end return show(a, b, ...) end
	UI.Picked = function(...) if #log == 0 then log[1] = "picked" end return picked(...) end
	UI.Toast = function(words, ...) said[#said + 1] = words return toast(words, ...) end
	return log, said
end
local function has(s, words) return s:find(words, 1, true) ~= nil end
local ROWS = {
	{ name = "Orgrimmar, Durotar", type = "CURRENT", x = 0.63, y = 0.56 },
	{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 60, x = 0.52, y = 0.46 },
	{ name = "Ratchet, The Barrens", type = "REACHABLE", cost = 90, x = 0.61, y = 0.43 },
}
local function tagOf(r, node)
	for _, p in ipairs(r.W.Mod("UI.FlightPins").Pins()) do if has(p.node, node) then return p.tag, p end end
end

---------------------------------------------------------------------------
-- The click and the card
---------------------------------------------------------------------------

test("v3 maps mouse: a click on a pin opens the driver its card names, also when the list changed order under the mouse", function()
	local w, r = world()
	driver(r, "bob stone", { price = 50000, x = 0.500 }) driver(r, "mia runner", { price = 90000, x = 0.503, dest = "Crossroads" }) -- (3.0.2: one place would be the list's click)
	open(w, r)
	r:hoverOn(pinOf(r, "mia runner")) w:advance(0.5)
	local at, log = r.mouseAt, watch(r)
	ok(has(card(r), "mia runner"), "control: the card names Mia")
	r.W.drivers["mia runner"].price = 40000 r.W.Fire("DRIVERS") w:advance(1)
	ok(has(card(r), "mia runner") and has(card(r), r.W.Money(40000)), "it is still Mia's, with her new price: " .. card(r))
	r:clickAt(at.x, at.y) w:advance(0.2)
	eq(table.concat(log, ", "), "picked, mia runner")
	T.clean(w)
end)

test("v3 maps mouse: in a stack of drivers with random changes a click opens what the card says, or nothing", function()
	local opened, looks, lists, blank = 0, 0, 0, 0
	for seed = 1, 6 do
		local rnd = seed * 7919
		local function pick(n) rnd = (rnd * 16807) % 2147483647 return rnd % n + 1 end
		local w, r = world()
		local many = seed % 2 == 1 and 8 or 3 -- (3.0.2: with few of them each place often has one driver, whose page the click opens)
		for i = 1, many do driver(r, "driver " .. i, { price = 1000 * i, x = 0.5 + i * 0.002 }) end
		open(w, r)
		local log = watch(r)
		local list -- (3.0.2) several drivers to one place under the mouse: the click opened that place's list
		local show = r.W.UI.Show
		r.W.UI.Show = function(a, b, ...) if a == "book" then list = b end return show(a, b, ...) end
		r:hoverOn(pinOf(r, "driver " .. pick(many)))
		for step = 1, 20 do
			local key = "driver " .. pick(many)
			local d, what = r.W.drivers[key], pick(5)
			if what == 1 then r.W.drivers[key] = not d and driver(r, key, { price = 1000 * pick(30) }) or nil
			elseif d and what == 2 then d.state = d.state == "open" and "busy" or "open"
			elseif d and what == 3 then d.dest = d.dest == "Ratchet" and "Crossroads" or "Ratchet"
			elseif d then d.price = 1000 * pick(30) end
			r.W.Fire("DRIVERS")
			w:advance(({ 0.02, 0.3, 0.9 })[pick(3)])
			r:moveMouse(r.mouseAt.x, r.mouseAt.y) -- (the game looks again what lies under a mouse that has not moved)
			local says = card(r)
			for i = #log, 1, -1 do log[i] = nil end
			local f = r:clickAt(r.mouseAt.x, r.mouseAt.y)
			looks = looks + 1
			local got = log[2]
			if list then
				lists = lists + 1
				if says == "" then blank = blank + 1 end
				ok(says == "" or has(says, "To " .. list) and has(says, "Click to see every driver here."), ("seed %d, step %d: %q, and the list of %s opened"):format(seed, step, says, list))
				eq(got, nil, "nobody was picked")
				list = nil
				r.W.UI.Toggle(false) w:advance(1)
				r.W.Map.Open(BARRENS) w:advance(1)
				local on = {}
				for _, p in ipairs(pins(r)) do if p:IsVisible() then on[#on + 1] = p end end
				r:moveMouse(5, 5) if #on > 0 then r:hoverOn(on[pick(#on)]) end w:advance(0.5) -- (the map is opened anew: the mouse comes onto a pin again)
			end
			if got then
				opened = opened + 1
				local g = r.W.drivers[got]
				-- (after a click the card is gone, and the mouse still on the pin: the price is then the page's to say)
				ok(says == "" or has(says, got), ("seed %d, step %d: the card says %q, the click opened %s"):format(seed, step, says, got))
				ok(says == "" or has(says, r.W.Money(g.price)) and has(says, "To " .. g.dest), ("seed %d, step %d: %q, and it is %d to %s"):format(seed, step, says, g.price, g.dest))
				r.W.UI.Toggle(false) w:advance(1)
				r:moveMouse(5, 5) r:hoverOn(f:IsShown() and f or pins(r)[1])
			end
		end
		T.clean(w)
	end
	ok(opened >= 3 and lists - blank >= 10, ("control: some clicks opened a page (%d) and some a list (%d, %d of them with no card up), of %d"):format(opened, lists, blank, looks))
end)

test("v3 maps mouse: a price that rose a moment before the click opens nothing; read, it opens", function()
	local w, r = world()
	local d = driver(r, "bob stone", { price = 10000 })
	open(w, r)
	r:hoverOn(pinOf(r, "bob stone")) w:advance(1)
	local log, said = watch(r)
	d.price = 90000 r.W.Fire("DRIVERS") w:advance(0.1)
	ok(has(card(r), r.W.Money(90000)), "the card says the new price: " .. card(r))
	r:clickOn(pinOf(r, "bob stone"))
	eq(#log, 0, "nobody can have read it: nothing opens, nothing counts as picked")
	eq(said[1], r.W.L["Their price has just changed."], "and the player is told why")
	w:advance(0.6)
	r:clickOn(pinOf(r, "bob stone"))
	eq(table.concat(log, ", "), "picked, bob stone", "half a second later it opens")
	T.clean(w)
end)

test("v3 maps mouse: a change the map has not drawn yet counts too: the click opens nothing and the card is filled again", function()
	for _, c in ipairs({
		{ "price", function(d) d.price = 90000 end, "Their price has just changed." },
		{ "place", function(d) d.dest = "Crossroads" end, "They have just moved to another place." },
		{ "paused", function(d) d.state = "paused" end, "That driver has paused for now" },
		{ "gone", function(_, r) r.W.drivers["bob stone"] = nil end, "That driver has gone offline" },
	}) do
		local w, r = world()
		local d = driver(r, "bob stone", { price = 10000 })
		open(w, r)
		local pin = pinOf(r, "bob stone")
		r:hoverOn(pin) w:advance(1)
		local log, said = watch(r)
		c[2](d, r) -- (no DRIVERS yet)
		r:clickOn(pin)
		eq(#log, 0, c[1] .. ": nothing opens")
		eq(said[1], r.W.L[c[3]], c[1] .. ": the player is told")
		if c[1] == "price" then ok(has(card(r), r.W.Money(90000)), "the card says the new price at once: " .. card(r)) end
		if c[1] == "place" then ok(has(card(r), "To Crossroads"), "and the new place: " .. card(r)) end
		if c[1] == "gone" then eq(card(r), "", "a driver who has gone has no card") end
		T.clean(w)
	end
end)

test("v3 maps mouse: a price that fell needs no wait", function()
	local w, r = world()
	local d = driver(r, "bob stone", { price = 90000 })
	open(w, r)
	r:hoverOn(pinOf(r, "bob stone")) w:advance(1)
	local log = watch(r)
	d.price = 10000
	r:clickOn(pinOf(r, "bob stone"))
	eq(table.concat(log, ", "), "picked, bob stone", "cheaper than the card says: it opens at once")
	T.clean(w)
end)

test("v3 maps mouse: a pin that came to a still mouse opens nothing until it can be read; one the mouse came to does at once", function()
	local w, r = world()
	driver(r, "bob stone", { x = 0.500 }) driver(r, "mia runner", { x = 0.503 }) driver(r, "zed north", { x = 0.7 })
	open(w, r)
	r:hoverOn(pinOf(r, "zed north")) w:advance(1)
	local log, said = watch(r)
	local first = r:hoverOn(pinOf(r, "mia runner"))
	w:advance(1)
	r.W.drivers[first.key] = nil r.W.Fire("DRIVERS") w:advance(0.02)
	local at = r.mouseAt
	local now = r:moveMouse(at.x, at.y)
	ok(now and now.key and now ~= first, "control: another pin is under the mouse now")
	r:clickAt(at.x, at.y)
	eq(#log, 0, "it opens nothing yet")
	eq(said[1], r.W.L["That has just changed. Look again."])
	w:advance(0.6)
	ok(has(card(r), now.key), "its card is up")
	r:clickAt(at.x, at.y)
	eq(table.concat(log, ", "), "picked, " .. now.key, "read, it opens")
	r.W.UI.Toggle(false) w:advance(1)
	r.W.Fire("DRIVERS") w:advance(0.02)
	for i = #log, 1, -1 do log[i] = nil end
	r:hoverOn(pinOf(r, "zed north"))
	r:clickOn(pinOf(r, "zed north"))
	eq(table.concat(log, ", "), "picked, zed north", "the player moved there: at once, also just after a redraw")
	T.clean(w)
end)

test("v3 maps mouse: every driver keeps their pin, and the pin of one who has gone is not handed on under the mouse", function()
	local w, r = world()
	for i = 1, 6 do driver(r, "driver " .. i, { price = 1000 * i, x = 0.2 + i * 0.05 }) end
	open(w, r)
	local was = {}
	for i = 1, 6 do was["driver " .. i] = pinOf(r, "driver " .. i) end
	for i = 1, 6 do r.W.drivers["driver " .. i].price = 9000 - 1000 * i end
	r.W.Fire("DRIVERS") w:advance(1)
	for key, pin in pairs(was) do eq(pinOf(r, key), pin, key .. ": the same pin after a new order") end
	r:hoverOn(was["driver 3"]) w:advance(0.5)
	r.W.drivers["driver 3"] = nil driver(r, "newcomer", { x = 0.35 })
	r.W.Fire("DRIVERS") w:advance(0.02)
	ok(pinOf(r, "newcomer") ~= was["driver 3"], "the newcomer does not get the pin under the mouse")
	eq(card(r), "", "whose card is gone")
	local n = #pins(r)
	for round = 1, 5 do
		for i = 1, 6 do r.W.drivers["driver " .. i] = nil end
		for i = 1, 6 do r.W.drivers["other " .. i] = nil end
		for i = 1, 6 do driver(r, (round % 2 == 0 and "driver " or "other ") .. i, { x = 0.2 + i * 0.05 }) end
		r.W.Fire("DRIVERS") w:advance(1)
	end
	eq(#pins(r), n, "and pins are used again: no new ones for new drivers")
	T.clean(w)
end)

test("v3 maps mouse: the card of a flight price names the driver and the price a click opens", function()
	local w, r = world()
	driver(r, "bob stone", { price = 5000 })
	w:openTaxiMap(r, ROWS) w:advance(1.5)
	local tag = tagOf(r, "Ratchet")
	r:hoverOn(tag) w:advance(0.6)
	ok(has(card(r), "bob stone"), "control: the card names Bob")
	local log, said = watch(r)
	driver(r, "mia runner", { price = 4000 }) driver(r, "ann lee", { price = 9000, dest = "Crossroads" }) r.W.Fire("DRIVERS") w:advance(0.55)
	eq(tagOf(r, "Ratchet"), tag, "the flight point keeps its tag, also with another point before it")
	eq(tag.driverKey, "mia runner", "control: the price is Mia's now")
	ok(has(card(r), "mia runner") and has(card(r), r.W.Money(4000)), "the open card says so: " .. card(r))
	r:clickAt(H.rect(tag).l + 3, H.rect(tag).b + 3)
	eq(#log, 0, "a moment later nobody can have read it")
	eq(said[1], r.W.L["That has just changed. Look again."])
	w:advance(0.6)
	r:clickOn(tag)
	eq(table.concat(log, ", "), "picked, mia runner")
	T.clean(w)
end)

test("v3 maps mouse: a flight price that rises just before the click opens nothing, drawn or not, with the mouse on it or just arriving", function()
	local w, r = world()
	local d = driver(r, "bob stone", { price = 5000 })
	w:openTaxiMap(r, ROWS) w:advance(1.5)
	local tag = tagOf(r, "Ratchet")
	local log, said = watch(r)
	d.price = 7000 r.W.Fire("DRIVERS") w:advance(0.55)
	eq(r.W.Plain(tag.text:GetText()), r.W.Money(7000), "control: it is drawn")
	r:hoverOn(tag) -- (its price can be read from afar, and that was the old one)
	r:clickOn(tag)
	eq(#log, 0, "drawn a moment ago")
	eq(said[1], r.W.L["Their price has just changed."])
	w:advance(1)
	d.price = 9000
	r:clickOn(tag)
	eq(#log, 0, "not drawn yet")
	eq(r.W.Plain(tag.text:GetText()), r.W.Money(9000), "the tag says it at once")
	w:advance(0.6)
	r:clickOn(tag)
	eq(table.concat(log, ", "), "picked, bob stone")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The buttons and the cards
---------------------------------------------------------------------------

local function overMap(w, r, x, y)
	r.mouseOver = r.env.WorldMapFrame.ScrollContainer
	r.mapCursorX, r.mapCursorY = x, y
	w:advance(0.5)
end

test("v3 maps mouse: Ride here keeps its place while the mouse is on it", function()
	local function over(change)
		local w, r = world()
		if change then change(r) end
		open(w, r)
		overMap(w, r, 0.6380, 0.3875)
		return w, r, r.W.Mod("UI.Map.Map").hover
	end
	local w, r, h = over()
	local q, z = H.rect(r.env.WorldMapFrame.ScrollContainer), H.rect(h.button)
	local x, y = (z.l + z.w / 2 - q.l) / q.w, 1 - (z.b + z.h / 2 - q.b) / q.h
	T.clean(w)
	w, r, h = over(function(r2) for _, p in ipairs(r2.W.PLACES) do if p.name == "Crossroads" then p.x, p.y = x, y end end end)
	local b = h.button
	eq(b.place and b.place.name, "Ratchet", "control: the button is for Ratchet")
	r.mouseOver = b
	b.IsMouseOver = function() return true end
	r.env.WorldMapFrame.ScrollContainer.IsMouseOver = function() return true end
	r.mapCursorX, r.mapCursorY = x, y w:advance(5)
	eq(b.place and b.place.name, "Ratchet", "and still is when the mouse has reached it")
	ok(H.visible(b), "it stays as long as the mouse is on it")
	ok(not H.visible(h.tag), "with no card for the place under the button")
	b.IsMouseOver, r.mouseOver = nil, r.env.WorldMapFrame.ScrollContainer
	w:advance(0.3)
	eq(b.place and b.place.name, "Crossroads", "off the button the map counts again")
	T.clean(w)
end)

test("v3 maps mouse: no place card over the pin under the mouse, and it is back beside it", function()
	local w, r = world()
	driver(r, "bob stone", { x = 0.6380, y = 0.3875, dest = "Orgrimmar" })
	open(w, r)
	local pin = pinOf(r, "bob stone")
	r:hoverOn(pin)
	r.mapCursorX, r.mapCursorY = 0.6380, 0.3875 w:advance(0.6)
	local h = r.W.Mod("UI.Map.Map").hover
	ok(has(card(r), "bob stone"), "control: the driver's card is up")
	ok(not (h.tag and H.visible(h.tag)), "the place card does not lie over the pin")
	ok(h.button and H.visible(h.button) and h.button.place.name == "Ratchet", "the button in the corner still offers the place")
	local q = H.rect(r.env.WorldMapFrame.ScrollContainer)
	r:moveMouse(q.l + 5, q.b + q.h - 5)
	overMap(w, r, 0.6380, 0.3875)
	ok(h.tag and H.visible(h.tag), "off the pin the place has its card")
	T.clean(w)
end)

test("v3 maps mouse: a driver's card stands clear of the ring round the pin, and only the pin itself takes the mouse", function()
	local w, r = world()
	driver(r, "bob stone", { x = 0.3 }) driver(r, "ann lee", { x = 0.6, state = "busy" })
	open(w, r)
	local pin = pinOf(r, "bob stone")
	r:hoverOn(pin) w:advance(1)
	local a, c = H.rect(pin.auraRing.frame), H.rect(r.env.WuberTip)
	ok(c.l >= a.l + a.w + 4 or c.l + c.w <= a.l - 4, ("ring %.1f to %.1f, card %.1f to %.1f"):format(a.l, a.l + a.w, c.l, c.l + c.w))
	local b = H.rect(pin.body)
	eq(r:frameAt(b.l + b.w / 2, b.b + b.h / 2), pin, "its middle takes the mouse")
	ok(r:frameAt(a.l + 3, a.b + a.h / 2) ~= pin, "its ring does not")
	local busy = pinOf(r, "ann lee")
	r:hoverOn(busy) w:advance(1)
	b, c = H.rect(busy.body), H.rect(r.env.WuberTip)
	ok(c.l - (b.l + b.w) < 12, "no ring: the card is close by")
	T.clean(w)
end)

-- where "Wuber only" stands, and whether anything lies over it
local function pillAt(r)
	local p, q = H.rect(r.W.Map.OnlyPill()), H.rect(r.env.WorldMapFrame.ScrollContainer)
	return (p.b < q.b + q.h / 2 and "lower " or "upper ") .. (p.l < q.l + q.w / 2 and "left" or "right"), p
end
local function meet(a, b) return a.l < b.l + b.w and b.l < a.l + a.w and a.b < b.b + b.h and b.b < a.b + a.h end

test("v3 maps mouse: Wuber only takes the first free corner of the map, and Ride here goes with it", function()
	local w, r = world()
	driver(r, "bob stone", { x = 0.2, y = 0.2 })
	open(w, r)
	local sc = r.env.WorldMapFrame.ScrollContainer
	local win = r.env.WuberFrame
	r.W.UI.Toggle(true) w:advance(2)
	local function cover(point, relative, wide, high)
		win:SetScale(1) win:ClearAllPoints() win:SetSize(wide, high)
		win:SetPoint(point, sc, relative or point, 0, 0)
		w:advance(0.3)
		overMap(w, r, 0.6380, 0.3875)
		local where, p = pillAt(r)
		ok(not meet(p, H.rect(win)), "the window does not lie over it: " .. where)
		local ride = r.W.Mod("UI.Map.Map").hover.button
		ok(H.visible(ride) and math.abs(H.rect(ride).b - p.b) < 0.01 and not meet(H.rect(ride), p), "Ride here stands beside it: " .. where)
		return where
	end
	eq(cover("TOPLEFT", nil, 300, 300), "lower right")
	eq(cover("BOTTOMRIGHT", nil, 300, 300), "lower left")
	eq(cover("BOTTOM", nil, 1100, 300), "upper right")
	-- the game's own button in that corner
	local mine = r.env.CreateFrame("Button", nil, r.env.UIParent)
	mine:SetSize(32, 32) mine:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -4, -2)
	r.env.WorldMapFrame.overlayFrames = { mine }
	eq(cover("BOTTOM", nil, 1100, 300), "upper left")
	mine:Hide()
	eq(cover("BOTTOM", nil, 1100, 300), "upper right", "a hidden one takes no room")
	win:Hide() w:advance(0.3)
	eq((pillAt(r)), "lower right", "the window shut: home again")
	T.clean(w)
end)

test("v3 maps mouse: with Wuber's window at its largest size a click still reaches Wuber only", function()
	local w, r = world({ spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	driver(r, "bob stone", { x = 0.2, y = 0.2 })
	r.W.db.scale, r.W.db.scaleV = 2.2, 2
	r.W.UI.Toggle(true) w:advance(3)
	open(w, r)
	local where, p = pillAt(r)
	ok(not meet(p, H.rect(r.env.WuberFrame)), "clear of the window: " .. where)
	r:clickOn(r.W.Map.OnlyPill()) w:advance(0.3)
	eq(r.W.db.mapOnly, true, "the click turns it on")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What moves, what tells the states apart, what a redraw costs
---------------------------------------------------------------------------

test("v3 maps mouse: a new theme wakes no pin that is put away", function()
	local w, r = world()
	for i = 1, 20 do driver(r, ("driver %02d"):format(i), { x = 0.2 + i * 0.03 }) end
	open(w, r)
	for i = 2, 20 do r.W.drivers[("driver %02d"):format(i)] = nil end
	r.W.Fire("DRIVERS") w:advance(1)
	r.W.Theme.ApplyTheme("frost", true) w:advance(1)
	r:fire("PLAYER_REGEN_ENABLED") w:advance(0.2)
	local n, away = 0, 0
	for _, p in ipairs(pins(r)) do
		if not p:IsShown() then
			away = away + 1
			if p.auraRing.turning or p.pulsing or p.alive or p.portal.turningAt then n = n + 1 end
		end
	end
	eq(away, 19, "control: pins put away")
	eq(n, 0, "put-away pins on which something moves")
	T.clean(w)
end)

test("v3 maps mouse: the open card of a pin takes a new theme's colours at once", function()
	local w, r = world()
	driver(r, "bob stone")
	open(w, r)
	r:hoverOn(pinOf(r, "bob stone")) w:advance(0.5)
	local Th, title = r.W.Theme, r.env.WuberTip.title
	local function colour() return ("%.2f %.2f %.2f"):format(title:GetTextColor()) end
	local function want() return ("%.2f %.2f %.2f"):format(Th.RGB("white")) end
	local before = colour()
	eq(before, want(), "control: the title is written in the theme's ink")
	Th.ApplyTheme("daylight", true)
	ok(want() ~= before, "control: Daylight's ink is another")
	eq(colour(), want(), "the title has it at once")
	T.clean(w)
end)

test("v3 maps mouse: the creator's glow and the soft ring stand still with effects off, with Reduce motion and in a fight", function()
	local w, r = world()
	r.W.IsCreator = function(k) return k == "bob stone" end
	driver(r, "bob stone")
	open(w, r)
	local pin = pinOf(r, "bob stone")
	local function moves(want, when)
		w:advance(0.3)
		eq(pin.breathe:IsPlaying() and true or false, want, "the glow breathes " .. when)
		for i, g in ipairs(pin.glints) do eq(g.anim:IsPlaying() and H.visible(g) or false, want, "glint " .. i .. " " .. when) end
		eq(pin.pulseAnim:IsPlaying() and H.visible(pin.pulse) or false, want, "the soft ring runs " .. when)
		ok(H.visible(pin.goldRing) and H.visible(pin.auraGlow) and pin.crown, "gold ring, glow and crown are there " .. when)
	end
	local function set(key, value) r.W.db[key] = value r.W.Fire("SETTINGS", key) end
	moves(true, "at first")
	set("reduceMotion", true) moves(false, "with Reduce motion")
	r.W.Fire("DRIVERS") moves(false, "with Reduce motion, after a redraw")
	set("reduceMotion", false) moves(true, "again")
	set("fx", "off") moves(false, "with effects off")
	set("fx", "full") moves(true, "again with effects")
	w:enterCombat(r) moves(false, "in a fight")
	r.W.Fire("DRIVERS") moves(false, "in a fight, after a redraw")
	w:leaveCombat(r) moves(true, "after the fight")
	T.clean(w)
end)

test("v3 maps mouse: open, busy, paused and very cheap are told apart without colour", function()
	local w, r = world()
	r.W.DriverList = r.W.DriverList or {}
	r.W.DriverList.Quiet = function(d) return d.price < 1000 end
	driver(r, "open one", { x = 0.2 }) driver(r, "busy one", { x = 0.3, state = "busy" }) driver(r, "paused one", { x = 0.4, state = "paused" })
	driver(r, "cheap one", { x = 0.5, price = 200 }) driver(r, "busy gold one", { x = 0.6, state = "busy", rank = 60000 })
	open(w, r)
	local function shape(key)
		local p, out = pinOf(r, key), {}
		if H.visible(p.auraRing.line) then out[1] = "ring" end
		for name, f in pairs(p.signs or {}) do if H.visible(f) then out[#out + 1] = name end end
		return table.concat(out, " ")
	end
	eq(shape("open one"), "ring") eq(shape("busy one"), "clock") eq(shape("paused one"), "bars") eq(shape("cheap one"), "")
	eq(shape("busy gold one"), "clock", "gold hides nothing")
	r.W.drivers["busy one"].state, r.W.drivers["open one"].state = "open", "paused"
	r.W.Fire("DRIVERS") w:advance(1)
	eq(shape("busy one"), "ring", "free again: no sign") eq(shape("open one"), "bars")
	T.clean(w)
end)

test("v3 maps mouse: the way of a ride ends clear of the ring round the driver's pin", function()
	for _, creator in ipairs({ false, true }) do
		local w, r = world()
		if creator then r.W.IsCreator = function(k) return k == "bob stone" end end
		driver(r, "bob stone", { x = 0.62, y = 0.38 })
		r.W.MyPosition = function() return BARRENS, 0.36, 0.60 end
		r.W.ride = { id = "m1", driver = "Bob", driverKey = "bob stone", dest = "Ratchet", price = 5000, state = "accepted", at = r.env.GetTime() }
		open(w, r)
		local pin = pinOf(r, "bob stone")
		local ring = H.rect(pin.auraRing.frame)
		local x, y, far = ring.l + ring.w / 2, ring.b + ring.h / 2, ring.w / 2
		local near, n, moved = math.huge, 0, 0
		for _, f in ipairs(r.widgets) do
			if f.under and f.k and H.visible(f) then
				local q = H.rect(f.under)
				n = n + 1
				local ag = f:GetParent():GetAnimationGroups()
				local dx, dy = 0, 0
				for _, a in ipairs({ ag:GetAnimations() }) do if a.GetOffset then dx, dy = a:GetOffset() end end
				moved = math.max(moved, math.abs(dx) + math.abs(dy))
				-- (where it stands, and where it has flowed to before it jumps back)
				for _, step in ipairs({ 0, 1 }) do
					near = math.min(near, math.sqrt((q.l + q.w / 2 + dx * step - x) ^ 2 + (q.b + q.h / 2 + dy * step - y) ^ 2) - q.w / 2)
				end
			end
		end
		ok(n > 5 and moved > 0, "control: a way of dots that flow (" .. n .. ")")
		ok(near >= far, ("the nearest dot ends %.1f from the middle, the ring reaches %.1f"):format(near, far))
		ok(near < far + 40, "and it does not end far from it")
		T.clean(w)
	end
end)

test("v3 maps mouse: the flight map gives the prices new places only when something changed", function()
	local w, r = world()
	local F = r.W.Mod("UI.FlightPins")
	local d = driver(r, "bob stone", { price = 5000 })
	driver(r, "ann lee", { price = 6000, dest = "Crossroads" })
	w:openTaxiMap(r, ROWS) w:advance(2)
	local function placed(what, want, change)
		local n = F.placings
		change()
		r.W.Fire("DRIVERS") w:advance(1)
		eq(F.placings > n, want, what)
	end
	local tag = tagOf(r, "Ratchet")
	local at = H.rect(tag)
	placed("nothing changed: no work", false, function() end)
	ok(H.visible(tag) and H.rect(tag).l == at.l, "and the price stands where it was")
	eq(F.Refresh(), 2, "the count is still told")
	placed("another price", true, function() d.price = 125000 end)
	placed("a driver closes", true, function() r.W.drivers["ann lee"] = nil end)
	placed("another theme", true, function() r.W.Theme.ApplyTheme("frost", true) end)
	placed("Wuber's window opens", true, function() r.W.UI.Toggle(true) end)
	r.W.UI.Toggle(false) w:advance(1)
	w:closeTaxiMap(r) w:advance(1)
	ok(not H.visible(tag), "control: the map is shut")
	w:openTaxiMap(r, ROWS) w:advance(1)
	ok(H.visible(tagOf(r, "Ratchet")), "opened again, the prices are back")
	T.clean(w)
end)
