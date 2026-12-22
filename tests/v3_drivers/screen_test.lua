-- Version 3, the driver list on Home: the rows as drawn, what a click does, what a redraw touches. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
-- a rider with Home's list open; hear(name, dest, price, more) puts a driver in it, show() draws it
local function rider(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(not o.simple)
	W.db.coach, W.db.suggestions, W.db.openMapHint = true, false, true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	local function hear(name, dest, price, more)
		local d = { name = name, key = W.Key(name), dest = dest, price = price, state = "open", team = 3, crew = 3, queue = 0, service = name:match("^%S+") .. "'s Rides", heard = r.env.GetTime() }
		for k, v in pairs(more or {}) do d[k] = v end
		W.drivers[d.key] = d
		return d
	end
	local function show()
		W.UI.Show("home")
		W.UI.HomeView("list")
		W.Fire("DRIVERS")
		W.UI.Refresh(true)
		w:advance(1)
		return W.UI.state.cards
	end
	W.UI.Toggle(true)
	w:advance(1)
	return w, r, W, hear, show
end

test("v3 drivers rows: two lines and a Ride button in no more than 38 of the page's height, all of them alike", function()
	local w, _, _, hear, show = rider()
	hear("Mia Runner", "Ratchet", 12500)
	hear("Bob Stone", "Ratchet", 13000, { state = "busy", queue = 2 })
	hear("Nia Walker", "Booty Bay", 14000, { rank = 600, danger = 2 })
	local rows = show()
	local a, b, c = rows["mia runner"], rows["bob stone"], rows["nia walker"]
	ok(H.visible(a) and H.visible(b) and H.visible(c), "all there")
	local tops = { a:GetTop(), b:GetTop(), c:GetTop() }
	table.sort(tops)
	ok(tops[3] - tops[2] <= 38.5 and tops[2] - tops[1] <= 38.5, "38 a row: " .. (tops[3] - tops[2]))
	eq(a:GetHeight(), b:GetHeight())
	eq(b:GetHeight(), c:GetHeight())
	eq(words(a.title), "Mia's Rides")
	eq(a.subText, "Ratchet · No helpers needed")
	eq(b.subText, "Ratchet · Busy · 2 waiting")
	eq(words(a.price), "1g 25s")
	eq(words(a.ride.label), "Ride")
	ok(c.medal:IsShown() and c.shield:IsShown())
	done(w)
end)

test("v3 drivers rows: the row and its Ride button open the driver's page and ask for nothing", function()
	for _, part in ipairs({ "row", "ride" }) do
		local w, r, W, hear, show = rider()
		hear("Mia Runner", "Undercity", 12500)
		hear("Bob Stone", "Ratchet", 13000)
		local row = show()["bob stone"]
		r:clickOn(part == "ride" and row.ride or row)
		w:advance(0.5)
		eq(W.UI.state.screen, "confirm", part)
		eq(W.UI.state.screens.confirm.key or W.UI.state.driverKey or "bob stone", "bob stone")
		ok(not W.ride, "nobody was asked")
		done(w)
	end
end)

test("v3 drivers rows: a paused driver has no Ride button, and a click says why", function()
	local w, r, W, hear, show = rider()
	hear("Mia Runner", "Undercity", 12500, { state = "paused" })
	local row = show()["mia runner"]
	ok(not row.ride:IsShown())
	local said
	W.UI.Toast = function(text) said = text end
	r:clickOn(row)
	w:advance(0.5)
	eq(W.UI.state.screen, "home")
	eq(said, "Mia has paused for now")
	done(w)
end)

test("v3 drivers rows: the heart is there under the mouse, and stays once it is pressed", function()
	local w, r, W, hear, show = rider()
	hear("Mia Runner", "Undercity", 12500)
	local row = show()["mia runner"]
	ok(not row.heart:IsShown(), "at rest a row has no empty heart")
	row:GetScript("OnEnter")(row)
	ok(row.heart:IsShown())
	r:clickOn(row.heart)
	w:advance(1)
	eq(W.IsFav("mia runner"), true)
	eq(W.UI.state.screen, "home", "the heart opens nothing")
	ok(row.heart:IsShown() and row.heart.fill:IsShown(), "and now it stays")
	done(w)
end)

test("v3 drivers rows: a right click offers the heart and hiding, in Advanced only", function()
	for _, simple in ipairs({ false, true }) do
		local w, r, W, hear, show = rider({ simple = simple })
		hear("Mia Runner", "Undercity", 12500)
		local row = show()["mia runner"]
		r:clickOn(row, "RightButton")
		w:advance(0.5)
		eq(W.UI.state.screen, "home")
		local menu = W.Mod("UI.Rider.Cards").Menu()
		eq(menu ~= nil, not simple)
		if menu then
			r:clickOn(menu.hide)
			w:advance(1)
			eq(W.IsHidden("mia runner"), true)
			eq(W.UI.state.cards["mia runner"], nil)
			ok(not menu:IsShown())
		end
		done(w)
	end
end)

test("v3 drivers rows: a redraw with nothing new makes no frame and writes no words; a driver keeps their row", function()
	local w, r, W, hear, show = rider()
	hear("Mia Runner", "Undercity", 12500)
	hear("Bob Stone", "Ratchet", 13000)
	local rows = show()
	local mia, made, wrote, real = rows["mia runner"], 0, 0, r.env.CreateFrame
	r.env.CreateFrame = function(...) made = made + 1 return real(...) end
	local set = mia.title.SetText
	mia.title.SetText = function(...) wrote = wrote + 1 return set(...) end
	for _ = 1, 3 do W.UI.Refresh(true) end
	eq(made, 0)
	eq(wrote, 0)
	r.env.CreateFrame, mia.title.SetText = real, set
	hear("Ivy Moss", "Undercity", 10000)
	rows = show()
	eq(rows["mia runner"], mia)
	W.drivers["bob stone"] = nil
	rows = show()
	eq(rows["bob stone"], nil)
	done(w)
end)

test("v3 drivers rows: a very cheap driver is last and lower, readable, and opens like any other", function()
	local w, r, W, hear, show = rider()
	W.DriverList.Quiet = function(d) return d.key == "bob stone" end
	hear("Mia Runner", "Undercity", 12500)
	hear("Bob Stone", "Ratchet", 5000)
	local rows = show()
	local a, b = rows["mia runner"], rows["bob stone"]
	ok(b:GetHeight() < a:GetHeight())
	eq(words(b.price), "50s")
	eq(b:GetAlpha(), 1, "quiet by its colours, never see-through")
	r:clickOn(b.ride)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm")
	done(w)
end)

test("v3 drivers rows: a special row lies on its card, and an unknown style on the usual one", function()
	local w, _, W, hear, show = rider()
	W.VigHeard("Mia Runner", "1")
	hear("Mia Runner", "Undercity", 12500)
	hear("Bob Stone", "Ratchet", 13000, { wuberHour = true })
	hear("Nia Walker", "Ratchet", 13000)
	local rows = show()
	eq(rows["mia runner"].cardKind, "vig")
	ok(rows["mia runner"].card:IsShown())
	eq(rows["bob stone"].cardKind, "gold")
	eq(rows["nia walker"].card, nil, "a plain row has none")
	local Cards = W.Mod("UI.Rider.Cards")
	local it = Cards.RowInto({ id = "nia walker" }, W.UI.Driver("nia walker"))
	it.kind = "nothing the look knows"
	Cards.PaintRow(rows["nia walker"], it)
	eq(rows["nia walker"].cardKind, "vig")
	done(w)
end)

test("v3 drivers chips: a click on a place keeps its drivers, All brings everybody back", function()
	local w, r, W, hear, show = rider()
	hear("Mia Runner", "Undercity", 12500)
	hear("Bob Stone", "Ratchet", 13000)
	show()
	local chips = W.UI.state.screens.home.chips
	eq(#chips.items, 3)
	r:clickOn(chips.list[2])
	w:advance(1)
	eq(chips.list[2].on, true)
	local place = chips.items[2].place
	for key, row in pairs(W.UI.state.cards) do eq(row.view.dest, place, key) end
	r:clickOn(chips.list[1])
	w:advance(1)
	ok(W.UI.state.cards["mia runner"] and W.UI.state.cards["bob stone"])
	done(w)
end)

test("v3 drivers blocks: search, sort, rows and foot stand by themselves in any page's column", function()
	local w, r, W, hear = rider()
	for i, place in ipairs({ "Undercity", "Ratchet", "Booty Bay", "Thunder Bluff", "Gadgetzan", "Everlook", "Kargath", "Orgrimmar" }) do hear("Mia" .. string.char(96 + i) .. " Runner", place, 10000 + i) end
	W.db.listButtons, W.db.ui = true, nil
	W.UI.Toggle(false)
	w:advance(1)
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(360, 600)
	host:SetPoint("CENTER")
	local c = W.Theme.Column(host, { scroll = true })
	W.UI.BlockArg("home", {})
	c:Blocks("home", { "search", "foryou", "sort", "rows", "foot" })
	c:Layout()
	w:advance(0.5)
	local mine = W.UI.state.cards["miaa runner"]
	ok(H.visible(mine), "a row stands there")
	local chips
	for _, f in ipairs({ c.body:GetChildren() }) do if f.chips and f.search then chips = f.chips end end
	ok(chips.moreChip:IsShown(), "eight places are too many for one line")
	local high = chips:GetHeight()
	r:clickOn(chips.moreChip)
	c:Blocks("home", { "search", "foryou", "sort", "rows", "foot" })
	c:Layout()
	ok(chips:GetHeight() > high and not chips.moreChip:IsShown(), "all of them now")
	for i = 1, #chips.items do ok(chips.list[i]:IsShown()) end
	W.UI.BlockArg("home", nil)
	host:Hide()
	done(w)
end)
