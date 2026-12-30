-- (3.0.0) "dm" typed into "Where to?" is Dire Maul or the Deadmines: the list holds the drivers of both, and its place chips pick one.
-- Nothing asks and nothing pops up. The words themselves: place_words_old_test.lua and place_chat_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H

test("300 dm: the list holds the drivers of both places, and a press on a place chip leaves one", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach, W.db.suggestions, W.db.sizeCard, W.db.sizeAsked = true, false, true, true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	for _, d in ipairs({ { "Mia Runner", "Dire Maul" }, { "Zed Dear", "The Deadmines" }, { "Ray Hill", "Scholomance" } }) do
		W.drivers[W.Key(d[1])] = { name = d[1], key = W.Key(d[1]), dest = d[2], price = 12500, state = "open", team = 3, crew = 3, queue = 0, service = "Rides", heard = r.env.GetTime() }
	end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	W.UI.HomeView("list")
	local function listed()
		W.Fire("DRIVERS") W.UI.Refresh(true) W.UI.RefreshNow()
		w:advance(1)
		local out = {}
		for key, row in pairs(W.UI.state.cards) do if H.visible(row) then out[#out + 1] = key end end
		table.sort(out)
		return table.concat(out, ", ")
	end
	eq(listed(), "mia runner, ray hill, zed dear", "every driver")
	local s = W.UI.state.screens.home
	r:type(s.search.edit or s.search, "dm")
	eq(listed(), "mia runner, zed dear", "dm: both places, not a third")
	local chips = W.UI.state.screens.home.chips
	eq(chips.items[2].place .. ", " .. chips.items[3].place, "Dire Maul, The Deadmines", "the chips of both, side by side")
	eq(#chips.items, 3, "and no third place, or the second would hide behind \"+2 more\"")
	ok(table.concat(r:visibleTexts(), "\n"):find("Matching drivers", 1, true), "and the list is not called by one of them")
	r:clickText(W.PlaceLabel("The Deadmines"))
	eq(listed(), "zed dear", "one press picks the Deadmines")
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end)
