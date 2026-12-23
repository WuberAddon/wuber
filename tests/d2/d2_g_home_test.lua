-- Design round 2, group G (items 9 and 10): the Ride screen. Drivers are rows of ONE card with thin dividers (the
-- driver's picture, the name and the Founder badge, the second line with the state words, the price, the heart, a
-- chevron); "Your usual" is one flat card without a button; Home has one main button at the foot ("Ride again ·
-- <place> · <price>", "Ping drivers", "Pin <price>", or none); your bounty is a plain row with "Take down" as a link;
-- the OpenMap line is the last row of the list.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local function toBox(r) return { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } end

local function drv(env, name, dest, price, extra)
	local d = { name = name, key = name:lower(), short = name, dest = dest, price = price, state = "open", team = 3,
		service = name .. "'s Rides", heard = env.GetTime(), queue = 0 }
	for k, v in pairs(extra or {}) do d[k] = v end
	return d
end

-- a rider with Home open and the drivers given (UI.Drivers / UI.Driver answer from the list); usual: { dest, driverKey }
local function world(make, usual)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local UI = c.W.UI
	local list = make and make(c.env) or {}
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return usual end
	c.W.AlreadyAt = function() return nil end
	UI.Toggle(true)
	w:advance(3)
	UI.Refresh(true)
	w:advance(2)
	return w, c, UI.state.screens.home, list
end

local function three(env)
	return {
		drv(env, "Anita", "Undercity", 5000, { creator = true, service = "Anita's Portals" }),
		drv(env, "Mia", "Thunder Bluff", 1234567),
		drv(env, "Zed", "Feathermoon Stronghold", 7500, { state = "busy", queue = 40, seats = 0, team = 1 }),
	}
end

-- the primary pills that show anywhere under Home
local function primaries(home)
	local out, seen = {}, {}
	local function walk(f)
		if seen[f] then return end
		seen[f] = true
		if f.style == "primary" and type(f.SetLabel) == "function" and H.visible(f) then out[#out + 1] = f end
		if f.GetChildren then for _, ch in ipairs({ f:GetChildren() }) do walk(ch) end end
	end
	walk(home.frame)
	return out
end

local function atFoot(home, b, what, Th)
	local page = home.sheet -- the page body's bottom is the sheet's (units of the window, as tests/d2/d2_f_main_test.lua)
	eq(b.style, "primary", what .. ": the main kind")
	if Th and Th.MAIN then
		ok(math.abs(b:GetHeight() - Th.MAIN.h) <= Fit.SLOP, what .. ": T.MAIN.h high, is " .. tostring(b:GetHeight()))
	else
		ok(b:GetHeight() >= Fit.MIN_HIT, what .. ": readable main button height, is " .. tostring(b:GetHeight()))
	end
	ok(b:GetBottom() >= page:GetBottom() - Fit.SLOP and b:GetLeft() >= page:GetLeft() - Fit.SLOP and b:GetRight() <= page:GetRight() + Fit.SLOP, what .. ": inside the page at the foot")
	ok(b.label and b.label:IsTruncated() ~= true, what .. ": label not truncated")
end

-- (words wrap as the game draws them: the shipped fonts' own widths)
local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
local function wrapping(fn)
	return function()
		H.textMetrics = TL
		local ran, err = pcall(fn)
		H.textMetrics = nil
		if not ran then error(err, 0) end
	end
end

test("d2 g: drivers are rows with a thin line between two plain ones, and no row's words are cut", wrapping(function()
	local w, c, home, list = world(three)
	local cards = c.W.UI.state.cards
	local rows = home.rows and home.rows.rows
	ok(rows and H.visible(home.rows), "the drivers' rows show")
	eq(#rows, 3, "three drivers")
	local G = H.rect(home.rows)
	for i, d in ipairs(list) do
		local row = cards[d.key]
		ok(row and H.visible(row), d.name .. ": a row")
		eq(row.line:IsShown(), rows[1] ~= row, d.name .. ": a line above every row but the first")
		local R = H.rect(row)
		ok(E.inside(toBox(R), toBox(G), E.K.SLOP), d.name .. ": inside the list")
		eq(row.title:GetText(), d.service, d.name .. ": the whole name")
		ok(not row.subText:find("...", 1, true) and H.truncation(row.title) == nil and H.truncation(row.sub) == nil, d.name .. ": no dots")
		eq(row.subText:find(d.dest, 1, true), 1, d.name .. ": the second line says the place: " .. row.subText)
		ok(R.h >= row.title:GetHeight() + row.sub:GetHeight(), d.name .. ": the row is as tall as its words")
		ok(H.visible(row.avatar) and row.avatar:GetWidth() == 28, d.name .. ": a round picture at the left")
		ok(H.visible(row.price) and H.visible(row.ride), d.name .. ": the price and Ride")
		local P, B = H.rect(row.price), H.rect(row.ride)
		ok(P.l + P.w <= B.l + 0.01 and B.l + B.w <= R.l + R.w + 0.01, d.name .. ": in that order")
	end
	-- the busy, full driver: the state is said also when it takes a line of its own, and the row grew
	local zed = cards.zed
	ok(zed.subText:find("Busy · 40 waiting · Group full", 1, true), "the state words are in the second line: " .. zed.subText)
	ok(zed:GetHeight() > cards.mia:GetHeight(), "a row with three lines of words is taller than a two-line row")
	-- the founder: the word after the name, the crown as the picture (r54 B); the crown's words are in the tooltip
	local an = cards.anita
	ok(H.visible(an.tag) and an.tag:GetText() == "Founder", "the Founder word")
	local Tt, Cc = H.rect(an.title), H.rect(an.tag)
	ok(Cc.l > Tt.l and Cc.l + Cc.w <= H.rect(an.price).l, "after the name, before the price")
	ok(H.visible(an.avatar.crown) and not H.visible(an.avatar.initial), "no badge of their own: the crown")
	T.clean(w)
end))

test("d2 g: a driver's own badge is their picture; what a click and the heart do stays", function()
	local shownFor
	local w, c, home = world(function(env) return { drv(env, "Mia", "Undercity", 5000) } end)
	local UI = c.W.UI
	local id = type(c.W.BADGES) == "table" and c.W.BADGES[1] and c.W.BADGES[1].id
	local row = UI.state.cards.mia
	ok(row and row.avatar, "the row has a picture")
	if id and row and row.avatar then
		row.view.badge = id
		UI.Refresh(true)
		w:advance(1)
		ok(row.mark and H.visible(row.mark) and row.mark:GetParent() == row.avatar, "the badge is inside the picture")
		eq(row.mark:GetWidth(), 28, "at the picture's size")
		ok(not H.visible(row.avatar.initial), "no initial under it")
	end
	local real = UI.Show
	UI.Show = function(screen, key) shownFor = { screen, key } end
	row:Click("LeftButton")
	UI.Show = real
	eq(shownFor and shownFor[1], "confirm", "a click books")
	eq(shownFor and shownFor[2], "mia", "this driver")
	ok(row.heart and row.heart.key == "mia", "the heart is this driver's")
	T.clean(w)
end)

test("d2 g: Your usual is one flat card without a button; Ride again is the main button at the foot", function()
	local w, c, home = world(three, { dest = "Thunder Bluff", driverKey = "mia" })
	local UI = c.W.UI
	local u = home.usual
	ok(H.visible(u), "the usual card shows")
	eq(u.go, nil, "no button inside the card")
	local inside = 0
	for _, fs in ipairs(c:findText("Ride again", true, true) or {}) do
		local p = fs:GetParent()
		while p do
			if p == u then inside = inside + 1 end
			p = p.GetParent and p:GetParent() or nil
		end
	end
	eq(inside, 0, "no 'Ride again' inside the card")
	eq(u.title:GetText(), "Thunder Bluff", "the place")
	ok(u.sub:GetText():find("with Mia's Rides", 1, true), "with the driver")
	local b = home.main
	ok(b and H.visible(b), "the main button shows")
	eq(b.label:GetText(), "Ride again · Thunder Bluff · " .. c.W.Money(1234567), "its words")
	atFoot(home, b, "Ride again")
	-- the list ends above it
	ok(home.clip:GetBottom() >= b:GetTop(), "the list ends above the main button")
	eq(#primaries(home), 1, "one main button on Home")
	local shownFor = {}
	local real = UI.Show
	UI.Show = function(screen, key) shownFor[#shownFor + 1] = screen .. ":" .. tostring(key) end
	b:Click()
	u:Click()
	UI.Show = real
	eq(shownFor[1], "confirm:mia", "the main button books the usual")
	eq(shownFor[2], "confirm:mia", "the whole card still opens the booking")
	T.clean(w)
end)

test("d2 g: drivers listed and no usual: no main button, the list uses the room", function()
	local w, c, home = world(three, nil)
	eq(#primaries(home), 0, "no main button")
	ok(not (home.main and H.visible(home.main)), "Ride again is hidden")
	ok(home.clip:GetBottom() - home.sheet:GetBottom() <= 8.01, "the list runs to the page's foot")
	T.clean(w)
end)

test("d2 g: nobody online: Tell me when a driver opens is the one main button; Ping drivers is under More", function()
	local w, c, home = world(nil, nil)
	local e = home.empty
	ok(H.visible(e) and H.visible(e.watch), "the empty screen and its main button")
	eq(e.watch.label:GetText(), "Tell me when a driver opens", "the words")
	local P = primaries(home)
	eq(#P, 1, "one main button on Home")
	eq(P[1], e.watch, "it is Tell me when a driver opens")
	ok(H.visible(e.more), "More link is shown")
	if c.W.UI.EndCoach then c.W.UI.EndCoach(); w:advance(0.5) end
	c:clickOn(e.more)
	w:advance(0.5)
	ok(H.visible(e.ping), "Ping drivers shows under More")
	local pinged = 0
	c.W.Ping = function() pinged = pinged + 1 return true end
	c:clickOn(e.ping)
	eq(pinged, 1, "it pings")
	T.clean(w)
end)

test("d2 g: setting a bounty: Pin is the main button; your bounty is a plain row with Take down as a link", function()
	local w, c, home = world(nil, nil)
	local UI = c.W.UI
	UI.SetSearch("Gadgetzan")
	w:advance(1)
	local bb = home.empty.bounty
	ok(H.visible(bb) and H.visible(bb.pin), "the bounty set-up and its button")
	eq(bb.pin.label:GetText(), "Pin " .. c.W.Money(10000), "Pin and the price")
	atFoot(home, bb.pin, "Pin")
	local P = primaries(home)
	eq(#P, 1, "one main button on Home")
	eq(P[1], bb.pin, "it is Pin")
	local pinned, cancelled
	local mine = nil
	UI.PinBounty = function(place, copper) pinned = { place, copper } end
	UI.CancelBounty = function() cancelled = true end
	UI.BountyMine = function() return mine end
	bb.pin:Click()
	eq(pinned and pinned[1], "Gadgetzan", "it pins the place")
	eq(pinned and pinned[2], 10000, "for the price")
	-- the bounty is up
	mine = { place = "Gadgetzan", copper = 10000, at = c.env.time(), left = 24 * 60 }
	UI.Refresh(true)
	w:advance(1)
	local row = home.bountyChip
	ok(H.visible(row) and row.row and type(row.Row) == "function", "your bounty is a row of a card")
	eq(row.text:GetText(), "Your bounty: " .. c.W.Money(10000) .. " for Gadgetzan", "its words")
	ok(row.row.icon and H.visible(row.row.icon), "the coin")
	ok(row.row.sub:GetText():find("24 min", 1, true), "the minutes left")
	eq(row.close.label:GetText(), "Take down", "Take down")
	eq(row.close.style, "ghost", "as a link")
	eq(row.close.x, nil, "no x")
	ok(not H.visible(bb.pin), "no Pin while it is up")
	eq(#primaries(home), 0, "and no other main button")
	row.close:Click()
	ok(cancelled, "Take down takes it down")
	T.clean(w)
end)

test("d2 g: the OpenMap line is the last row of the drivers list, with its x", function()
	local w, c, home, list = world(three)
	-- the first-open tips cover the x: the player skips them first
	if c.W.UI.state.coaching then
		c:clickText("Skip tips")
		w:advance(1)
	end
	local hint = home.mapHint
	ok(hint and H.visible(hint), "the line shows")
	eq(hint.group and hint.group:GetParent(), home.rows, "it stands under the drivers' rows")
	eq(hint.title:GetText(), "Get OpenMap to see drivers on your world map", "its words")
	local lowest = H.rect(hint).b
	for _, d in ipairs(list) do
		ok(H.rect(c.W.UI.state.cards[d.key]).b > lowest, d.name .. " is above it")
	end
	ok(not hint.divider:IsShown(), "the last row has no divider")
	-- it no longer floats over the map: it stands under the list's top
	ok(hint:GetTop() <= home.clip:GetTop() + 0.01, "inside the list, not over the map")
	ok(hint.close and H.visible(hint.close), "its x")
	-- (driver list) the Sort and Open now bar above the list puts the last row under the fold of this window: the player scrolls to it
	c:scrollIntoView(hint.close)
	c:click(hint.close)
	w:advance(1)
	ok(not H.visible(hint), "the x hides it")
	eq(c.W.db.openMapHint, true, "for good")
	T.clean(w)
end)

test("d2 p1: every driver's row shows its price, in gold, right of the name, left of Ride, inside the row", function()
	local w, c, home, list = world(three)
	local cards = c.W.UI.state.cards
	local Th = c.W.Theme
	local gold = Th.C.fare
	for _, d in ipairs(list) do
		local row = cards[d.key]
		eq(row.price:GetText(), c.W.Money(d.price), d.name .. ": the price words are on the row")
		ok(H.visible(row.price), d.name .. ": the price shows")
		local r, g = row.price:GetTextColor()
		ok(math.abs(r - gold[1]) < 0.01 and math.abs(g - gold[2]) < 0.01, d.name .. ": in gold")
		local R, P, Ch, Tt = H.rect(row), H.rect(row.price), H.rect(row.ride), H.rect(row.title)
		ok(P.w > 4, d.name .. ": the price has room: " .. P.w)
		ok(E.inside(toBox(P), toBox(R), E.K.SLOP), d.name .. ": inside the row")
		ok(row.price:IsTruncated() ~= true, d.name .. ": price not truncated")
		ok(P.l + P.w <= Ch.l + 0.01, d.name .. ": left of Ride")
		ok(P.l >= Tt.l + 20, d.name .. ": right of the name's start")
		local pw = math.ceil(Th.MeasureText(c.W.Money(d.price), row.price.wuberBase, "bold"))
		ok(P.w >= pw, d.name .. ": wide enough for its words (" .. P.w .. " for " .. pw .. ")")
	end
	T.clean(w)
end)

test("d2 p1: the main button of Home and of the empty Home use the bold font", function()
	local function bold(home, what)
		local ps = primaries(home)
		ok(#ps >= 1, what .. ": a main button shows")
		for _, b in ipairs(ps) do
			ok(b.label.wuberWeight == "bold" and tostring(b.label:GetFont()):find("Bold", 1, true), what .. ": bold words (" .. tostring(b.label:GetFont()) .. ")")
		end
	end
	local w, c, home = world(three, { dest = "Thunder Bluff", driverKey = "mia" })
	bold(home, "home")
	T.clean(w)
	w, c, home = world(function() return {} end)
	bold(home, "empty home")
	T.clean(w)
end)

test("d2 p1: the empty Home has room: 12 under the heading, 12 above the main button, no line on another", function()
	for _, usual in ipairs({ { dest = "Undercity", driverKey = "mia" }, false }) do
		local w, c, home = world(function() return {} end, usual or nil)
		local e = home.empty
		local ping = H.rect(e.ping)
		local u = ping.h / c.W.Theme.MAIN.h -- rects are in screen units: one window unit is this many
		local what = usual and "with a usual place" or "plain"
		local hd = H.rect(home.header)
		local tt = H.rect(e.title)
		ok(hd.b - (tt.b + tt.h) >= 12 * u - 0.5, what .. ": 12 between the heading and the first line (" .. (hd.b - (tt.b + tt.h)) / u .. ")")
		local note = home.usualNote
		local lines = { e.title, e.sub, e.watch, e.bountyGo, e.why, note }
		local shown = {}
		for _, f in ipairs(lines) do if f and f:IsShown() and H.visible(f) then shown[#shown + 1] = f end end
		if usual then ok(not note:IsShown(), what .. ": no Your usual line while nobody is listed (the word rule)") end
		for i = 1, #shown - 1 do
			local a, b = H.rect(shown[i]), H.rect(shown[i + 1])
			ok(a.b >= b.b + b.h - 0.01, what .. ": line " .. i .. " ends above line " .. (i + 1))
		end
		local last = H.rect(shown[#shown])
		ok(last.b - (ping.b + ping.h) >= 12 * u - 0.5, what .. ": at least 12 between the last line and the main button (" .. (last.b - (ping.b + ping.h)) / u .. ")")
		T.clean(w)
	end
end)
