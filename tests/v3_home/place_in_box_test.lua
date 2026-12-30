-- (3.0.0) A press on a place under "Where to?" writes that place in the box as well, in the game's own language, and Enter after it
-- changes nothing. "All" empties the box again.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

local function world(loc)
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", screenW = 1920, screenH = 1080 }
	if loc then
		w:setLocale(loc)
		opts.locale, opts.languageOn = loc, true
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach, W.db.suggestions, W.db.sizeCard, W.db.sizeAsked = true, false, true, true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	for _, d in ipairs({ { "Mia Runner", "The Barrens" }, { "Bea Rowe", "The Barrens" }, { "Zed Dear", "The Deadmines" }, { "Dee Maul", "Dire Maul" } }) do
		W.drivers[W.Key(d[1])] = { name = d[1], key = W.Key(d[1]), dest = d[2], price = 12500, state = "open", team = 3, crew = 3, queue = 0, service = "Rides", heard = r.env.GetTime() }
	end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	W.UI.HomeView("list")
	local home = W.UI.state.screens.home
	local at = {}
	function at.box() return home.search.edit:GetText() end
	function at.listed()
		W.Fire("DRIVERS") W.UI.Refresh(true) W.UI.RefreshNow()
		w:advance(1)
		local out = {}
		for key, row in pairs(W.UI.state.cards) do if H.visible(row) then out[#out + 1] = key end end
		table.sort(out)
		return table.concat(out, ", ")
	end
	function at.press(place)
		at.listed()
		for _, c in ipairs(home.chips.list) do
			if c.place == place and H.visible(c) then r:clickOn(c) return end
		end
		error("no such place under the box: " .. tostring(place))
	end
	return w, r, at, home
end

for _, loc in ipairs({ "enUS", "deDE", "ruRU", "zhCN" }) do
	test("300 place in the box, " .. loc .. ": a pressed place stands in the box, and \"All\" empties it", function()
		local w, r, at, home = world(loc ~= "enUS" and loc or nil)
		local W = r.W
		if loc ~= "enUS" then ok(W.PlaceLabel("The Barrens") ~= "The Barrens", "control: the place has its own name in " .. loc) end
		at.press("The Barrens")
		eq(at.box(), W.PlaceLabel("The Barrens"), "the box says the place")
		eq(at.listed(), "bea rowe, mia runner", "and the list holds its drivers")
		ok(not H.visible(home.search.hint), "the grey \"Where to?\" is not drawn over it")
		ok(H.visible(home.search.clear), "the cross that empties the box is there")
		eq(home.search.edit:HasFocus() and true or false, false, "the keyboard stays with the game")
		r:type(home.search.edit, at.box())
		eq(at.box(), W.PlaceLabel("The Barrens"), "Enter keeps the words")
		eq(at.listed(), "bea rowe, mia runner", "and the drivers")
		at.press(nil)
		eq(at.box(), "", "\"All\" empties the box")
		eq(at.listed(), "bea rowe, dee maul, mia runner, zed dear", "and lists every driver")
		eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
		T.clean(w)
	end)
end

test("300 place in the box: of two places \"dm\" could be, the pressed one stands in the box", function()
	local w, r, at, home = world()
	r:type(home.search.edit, "dm", false)
	eq(at.listed(), "dee maul, zed dear", "control: both places")
	at.press("The Deadmines")
	eq(at.box(), r.W.PlaceLabel("The Deadmines"), "the box says which")
	eq(at.listed(), "zed dear", "and only its driver is listed")
	T.clean(w)
end)
