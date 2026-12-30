-- Design round 2, group G (items 9 and 10): the Ride screen. Drivers are rows of ONE card with thin dividers (the
-- driver's picture, the name and the Founder badge, the second line with the state words, the price, the heart, a
-- chevron); Home has one main button at the foot ("Ride again ·
-- <place> · <price>", "Ping drivers", "Ask for a summon · <price>", or none); your bounty is a plain row with "Remove" as a link;
-- the OpenMap line is the last row of the list.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: Home's parts by their old names)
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
	c.player.money = 5000000 -- (3.0.0: a fare the rider can't pay is grey, and there is no button for it)
	T.settle(w)
	local UI = c.W.UI
	local list = make and make(c.env) or {}
	UI.Drivers = function() return list end
	UI.Driver = function(key)
		for _, d in ipairs(list) do if d.key == key then return d end end
	end
	c.W.Usual = function() return usual end
	c.W.AlreadyAt = function() return nil end
	c.W.db.coach = true -- (no tip card over the foot)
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
	local page = home.frame -- (units of the window, as tests/d2/d2_f_main_test.lua)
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
	dofile(T.dir .. "/v3_home/named.lua")(c.W) -- (what the parts of the list are called)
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

test("d2 g: Ride again is the main button at the foot, and it books the usual ride", function()
	local w, c, home = world(three, { dest = "Thunder Bluff", driverKey = "mia" })
	local UI = c.W.UI
	local b = home.main
	ok(b and H.visible(b), "the main button shows")
	eq(#(c:findText("Ride again", true, true) or {}), 1, "Ride again is said once on the page")
	eq(b.label:GetText(), "Ride again · Thunder Bluff · " .. c.W.Money(1234567), "its words")
	ok(home.data.main.tip:find("with Mia's Rides", 1, true), "with whom is in its tooltip")
	atFoot(home, b, "Ride again")
	-- the list ends above it
	ok(home.clip:GetBottom() >= b:GetTop(), "the list ends above the main button")
	eq(#primaries(home), 1, "one main button on Home")
	local shownFor = {}
	local real = UI.Show
	UI.Show = function(screen, key) shownFor[#shownFor + 1] = screen .. ":" .. tostring(key) end
	b:Click()
	UI.Show = real
	eq(shownFor[1], "confirm:mia", "the main button books the usual")
	T.clean(w)
end)

test("d2 g: drivers listed and no usual: no main button, the list uses the room", function()
	local w, c, home = world(three, nil)
	eq(#primaries(home), 0, "no main button")
	ok(not (home.main and H.visible(home.main)), "Ride again is hidden")
	ok(home.clip:GetBottom() - home.frame:GetBottom() <= 8.01, "the list runs to the page's foot")
	T.clean(w)
end)

test("d2 g: nobody online: Tell me when a driver opens is the one main button; Ping drivers is under More", function()
	local w, c, home = world(nil, nil)
	local e = parts(c.env)(home)
	ok(H.visible(e.page) and H.visible(e.watch), "the empty screen and its main button")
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
	local pin = c:button("Ask for a summon · " .. c.W.Money(10000)) -- (3.0.0: the page's block "ask"; it said "Pin 1g")
	ok(pin and H.visible(pin), "the bounty set-up and its button: Ask for a summon and the price")
	atFoot(home, pin, "Pin")
	local P = primaries(home)
	eq(#P, 1, "one main button on Home")
	eq(P[1], pin, "it is Pin")
	local pinned, cancelled
	local mine = nil
	UI.PinBounty = function(place, copper) pinned = { place, copper } end
	UI.CancelBounty = function() cancelled = true end
	UI.BountyMine = function() return mine end
	w:advance(0.5)
	c:clickOn(pin)
	eq(pinned and pinned[1], "Gadgetzan", "it pins the place")
	eq(pinned and pinned[2], 10000, "for the price")
	-- the bounty is up
	mine = { place = "Gadgetzan", copper = 10000, at = c.env.time(), left = 24 * 60 }
	UI.Refresh(true)
	w:advance(1)
	local row = home.parts.bounty
	local down = row.controls[1].frame
	ok(H.visible(row), "your bounty is a row")
	eq(row.title:GetText(), "You asked for Gadgetzan · " .. c.W.Money(10000), "its words")
	ok(row.lead.icon and H.visible(row.lead.icon), "the coin")
	ok(row.sub:GetText():find("24 min", 1, true), "the minutes left")
	eq(down.label:GetText(), "Remove", "Remove")
	ok(H.visible(down) and down.style ~= "primary", "a quiet button in the row")
	ok(not H.visible(pin), "no Pin while it is up")
	for _, b in ipairs(primaries(home)) do ok(b == home.main and b.mode == "tell", "no other main button than the bell") end
	down:Click()
	ok(cancelled, "Take down takes it down")
	T.clean(w)
end)

test("d2 g: no line about the OpenMap addon under the drivers", function()
	local w, c, home, list = world(three)
	ok(H.visible(c.W.UI.state.cards[list[1].key]), "control: the drivers show")
	eq(home.parts.openmap, nil, "(3.0.0) the page is about rides; the Map page of Settings names the addon")
	eq(#c:findText("OpenMap", false, true), 0)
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

test("d2 p1: the empty Home has room: its lines stand one under the other, clear of the heading and of the main button", function()
	for _, usual in ipairs({ { dest = "Undercity", driverKey = "mia" }, false }) do
		local w, c, home = world(function() return {} end, usual or nil)
		local e = parts(c.env)(home)
		local what = usual and "with a usual place" or "plain"
		c:clickOn(e.more)
		w:advance(1)
		eq(#c:findText("Your usual"), 0, what .. ": no Your usual line while nobody is listed (the word rule)")
		local lines = { home.header, e.title, e.line, e.more, e.bountyGo, e.ping, e.why }
		for i = 1, #lines - 1 do
			ok(H.visible(lines[i]) and H.visible(lines[i + 1]), what .. ": line " .. i .. " and the next show")
			local a, b = H.rect(lines[i]), H.rect(lines[i + 1])
			ok(a.b >= b.b + b.h - 0.01, what .. ": line " .. i .. " ends above line " .. (i + 1))
		end
		ok(home.clip:GetBottom() >= e.watch:GetTop() + 7.5, what .. ": and room between the list and the main button (" .. home.clip:GetBottom() - e.watch:GetTop() .. ")")
		T.clean(w)
	end
end)
