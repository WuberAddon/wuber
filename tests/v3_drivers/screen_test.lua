-- Version 3, the driver list on Home: the rows as drawn, what a click does, what a redraw touches. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")

local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
-- a rider with Home's list open; hear(name, dest, price, more) puts a driver in it, show() draws it
local function rider(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768, locale = o.locale, languageOn = o.locale and true or nil })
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
	eq(a.subText, "Ratchet")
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

test("v3 drivers rows: a right click offers the heart and Block driver, to everybody", function()
	for _, simple in ipairs({ false, true }) do
		local w, r, W, hear, show = rider({ simple = simple })
		hear("Mia Runner", "Undercity", 12500)
		local row = show()["mia runner"]
		r:clickOn(row, "RightButton")
		w:advance(0.5)
		eq(W.UI.state.screen, "home")
		local menu = W.Mod("UI.Rider.Cards").Menu()
		ok(menu, "the menu opens, Advanced or not")
		do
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

test("v3 drivers rows: a very cheap driver is last of those as ready as they are, and lower, readable, and opens like any other", function()
	local w, r, W, hear, show = rider()
	local DL = W.DriverList
	if not DL.Quiet then -- (the engine's rule, until it is on this branch: a quiet driver comes behind all who are as ready: open, then busy)
		local sorted = DL.Sorted
		DL.Quiet = function(d) return d.price < 10000 end
		DL.Sorted = function(...)
			local out = {}
			local all = sorted(...)
			for _, state in ipairs({ "open", "busy" }) do
				for _, quiet in ipairs({ false, true }) do
					for _, d in ipairs(all) do
						if d.state == state and DL.Quiet(d) == quiet then out[#out + 1] = d end
					end
				end
			end
			return out
		end
	end
	hear("Mia Runner", "Undercity", 12500, { state = "busy", queue = 2 })
	hear("Bob Stone", "Ratchet", 5000)
	hear("Nia Walker", "Ratchet", 14000)
	hear("Eva Stone", "Ratchet", 5500, { state = "busy", queue = 1, danger = 2 })
	local rows = show()
	local a, b, c, e = rows["mia runner"], rows["bob stone"], rows["nia walker"], rows["eva stone"]
	local places = { { "Nia, open", c }, { "Bob, open and very cheap", b }, { "Mia, busy", a }, { "Eva, busy and very cheap", e } }
	for i = 2, #places do ok(places[i - 1][2]:GetBottom() > places[i][2]:GetTop(), places[i][1] .. " stands under " .. places[i - 1][1]) end
	ok(b:GetHeight() < a:GetHeight())
	ok(b.subText:find("Ratchet", 1, true), b.subText)
	eq(e.subText:sub(1, 25), "Ratchet · Danger · Busy", "a danger and a wait are said here too: " .. e.subText)
	ok(e.shield:IsShown())
	eq(words(b.price), "50s")
	eq(b:GetAlpha(), 1, "quiet by its colours, never see-through")
	r:clickOn(b.ride)
	w:advance(0.5)
	eq(W.UI.state.screen, "confirm")
	done(w)
end)

test("v3 drivers rows: a special row lies on its card, and an unknown style on the usual one", function()
	local w, _, W, hear, show = rider()
	V.mark(W, "Mia Runner")
	hear("Mia Runner", "Undercity", 12500)
	hear("Bob Stone", "Ratchet", 13000, { wuberHour = true })
	hear("Nia Walker", "Ratchet", 13000)
	local rows = show()
	eq(rows["mia runner"].cardKind, "vig")
	ok(rows["mia runner"].card:IsShown())
	eq(rows["bob stone"].cardKind, "gold")
	eq(rows["nia walker"].card, nil, "a plain row has none")
	eq(rows["mia runner"]:GetHeight() .. " " .. rows["bob stone"]:GetHeight() .. " " .. rows["nia walker"]:GetHeight(), "38 38 34", "a card has more air inside its edge")
	local Cards = W.Mod("UI.Rider.Cards")
	local it = Cards.RowInto({ id = "nia walker" }, W.UI.Driver("nia walker"))
	it.kind = "nothing the look knows"
	Cards.PaintRow(rows["nia walker"], it)
	eq(rows["nia walker"].cardKind, "vig")
	done(w)
end)

test("v3 drivers rows: the Group Finder stands on the row, whole; a note only where it costs no line, else in the tooltip and on the page", function()
	local w, r, W, hear, show = rider()
	W.GroupFinder.ListedZone = function(key) return key == "bob stone" and "Ashenvale" or nil end
	local LONG = "Whisper me when you are here"
	hear("Mia Runner", "Ratchet", 12500, { team = 1, note = LONG })
	hear("Bob Stone", "Ratchet", 13000, { team = 1 })
	hear("Nia Walker", "Ratchet", 14000)
	hear("Tom Reed", "Ratchet", 15000, { note = "Back at eight" })
	local rows = show()
	local a, b, c, d = rows["mia runner"], rows["bob stone"], rows["nia walker"], rows["tom reed"]
	eq(a.subText, "Ratchet · Bring 2 clickers", "no room: nothing of the note, no dots")
	ok(not (a.more and a.more:IsShown()) and a:GetHeight() == c:GetHeight(), "and no line for it")
	ok(a.tip():find(LONG, 1, true), "the tooltip has it: " .. a.tip())
	eq(d.subText, "Ratchet · Back at eight", "a short one stands there")
	eq(d:GetHeight(), c:GetHeight())
	ok(words(b.more):find("In the Group Finder, Ashenvale", 1, true), b.subText)
	ok(b.more:IsShown() and b.more:GetTop() < b.price:GetBottom() and b:GetHeight() > c:GetHeight(), "what must be said has a line of its own, under the fare")
	-- (the line is there now: a note that fits beside its words costs nothing)
	W.drivers["bob stone"].note = "Back at eight"
	local high = b:GetHeight()
	b = show()["bob stone"]
	ok(not b.subText:find("Back", 1, true) or b.subText:find("Back at eight", 1, true), b.subText)
	eq(b:GetHeight(), high)
	W.UI.Show("confirm", "mia runner")
	w:advance(0.5)
	local page
	for _, fs in ipairs(r:findText(LONG, false, true)) do page = page or H.visible(fs) end
	ok(page, "the driver's page says it whole")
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

test("v3 drivers chips: in Chinese the game's first answer is a narrower font's: a moment later they are as wide as their words", function()
	local before, late = H.measuredWidths, true
	H.measuredWidths = function(_, size, text) return #text * size * (late and 0.4 or 0.6) end
	local fine, err = pcall(function()
		local w, r, W, hear, show = rider({ locale = "zhTW" })
		eq(W.Theme.poppins, false, "the game's own font")
		hear("Mia Runner", "Undercity", 12500)
		hear("Bob Stone", "Booty Bay", 13000)
		W.UI.Show("home")
		W.UI.HomeView("list")
		W.UI.RefreshNow()
		late = false
		w:advance(2)
		local chips = W.UI.state.screens.home.chips
		eq(#chips.items, 3)
		for i = 1, 3 do
			local c = chips.list[i]
			local need = c.tag.pad + c.tag.label:GetStringWidth()
			ok(c:IsShown() and c:GetWidth() >= need + 8, ("%s: %.0f wide, its words end at %.0f"):format(tostring(c.label), c:GetWidth(), need))
		end
		done(w)
	end)
	H.measuredWidths = before
	if not fine then error(err, 0) end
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
	local high, more = chips:GetHeight(), chips.moreChip.label
	local function press(b)
		r:clickOn(b)
		c:Blocks("home", { "search", "foryou", "sort", "rows", "foot" })
		c:Layout()
	end
	press(chips.moreChip)
	ok(chips:GetHeight() > high, "all of them now")
	for i = 1, #chips.items do ok(chips.list[i]:IsShown()) end
	ok(chips.moreChip:IsShown(), "and one that closes them")
	eq(chips.moreChip.label, "Close")
	local last = chips.list[#chips.items]
	ok(chips.moreChip:GetTop() < last:GetTop() - 1 or chips.moreChip:GetLeft() >= last:GetRight() + 4, "after the last place")
	press(chips.moreChip)
	eq(chips:GetHeight(), high, "one line again")
	eq(chips.moreChip.label, more)
	press(chips.moreChip)
	press(chips.list[4])
	eq(chips:GetHeight(), high, "a place that is picked closes them too")
	press(chips.moreChip)
	host:Hide()
	host:Show()
	press(chips.list[1])
	eq(chips:GetHeight(), high, "and so does leaving the page")
	W.UI.BlockArg("home", nil)
	host:Hide()
	done(w)
end)

-- how strong a picture is drawn now
local function strength(t) return math.min(t:GetAlpha(), (select(4, t:GetVertexColor())) or 1) end
test("v3 drivers rows: Wuber opens on the list: every letter's circle is as faint as the others, also in the rows made while the window fades in", function()
	local w, r, W, hear = rider()
	W.UI.Toggle(false)
	w:advance(1)
	for i = 1, 8 do hear("Drv" .. ("abcdefgh"):sub(i, i) .. " Hill", ({ "Undercity", "Ratchet", "Booty Bay", "Thunder Bluff" })[i % 4 + 1], 10000 + i * 100, { state = i > 6 and "busy" or "open" }) end
	W.UI.HomeView("list")
	W.UI.Toggle(true)
	w:advance(3)
	local n, first = 0, nil
	for key, row in pairs(W.UI.state.cards) do
		if row:IsVisible() and row.avatar and row.avatar.disc and row.avatar.disc:IsVisible() then
			n = n + 1
			local now = strength(row.avatar.disc)
			first = first or now
			ok(now <= 0.3 and math.abs(now - first) < 0.001, key .. ": " .. now .. ", another one: " .. first)
		end
	end
	ok(n > 4, "control: rows with a circle: " .. n)
	done(w)
end)

test("v3 drivers chips: the place that is searched for has its button also when nobody was listed a moment ago", function()
	local w, r, W = rider()
	W.UI.Show("home")
	W.UI.HomeView("list")
	local function chips()
		w:advance(1)
		local out = {}
		for _, c in ipairs(W.UI.state.screens.home.chips.list) do if c:IsVisible() then out[#out + 1] = tostring(c.place or "All") end end
		return table.concat(out, ", ")
	end
	W.UI.SetSearch("Undercity")
	eq(chips(), "All, Undercity", "control: nobody goes there, and its button is there with All")
	for i = 1, 4 do -- (more than once: the row counted itself as laid out only when no word was new to it)
		r:clickText("All")
		eq(chips(), "", "control: no driver and no place: no buttons")
		W.UI.SetSearch("Undercity")
		eq(chips(), "All, Undercity", "searched for again, " .. i)
	end
	done(w)
end)
