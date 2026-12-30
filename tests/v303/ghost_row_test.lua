-- 3.0.3, the driver list: a row that had lost its strength at the edge of the page has it back wherever it stands next, also when
-- that happens while the window fades in. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- The game drops another strength (alpha) of a picture while a fade runs round it, and does not catch up later (docs/FIELD-NOTES-WOW-FOREVER.md
-- 2.2, seen in game). Of a frame's own SetAlpha nobody knows: it was never tried. Here a row's is dropped as well, the worst case.
local function dropsInFade(row)
	local set = row.SetAlpha
	row.SetAlpha = function(self, a) if not H.underAlphaAnim(self) then return set(self, a) end end
end

test("303 ghost row: a row that was faint at the page's edge is whole again after the window was shut and opened", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(false)
	W.db.coach, W.db.suggestions, W.db.openMapHint = true, false, true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	for i = 1, 14 do
		local name = "Mia" .. string.char(96 + i) .. " Runner"
		W.drivers[W.Key(name)] = { name = name, key = W.Key(name), dest = i <= 7 and "Undercity" or "Ratchet", price = 10000 + i * 100, state = "open", team = 3, crew = 3,
			queue = 0, service = name, heard = r.env.GetTime() }
	end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	W.UI.HomeView("list")
	W.UI.Refresh(true)
	w:advance(1)
	local rows, column = W.UI.state.cards, W.UI.state.screens.home.column
	local fourth = rows["miad runner"]
	for _, row in pairs(rows) do dropsInFade(row) end
	column.scroll:ScrollTo(column.body:GetTop() - fourth:GetTop() + 10)
	w:advance(2)
	eq(fourth:GetAlpha(), 0, "cut by the page's upper edge: not to be seen")
	W.UI.Toggle(false)
	w:advance(1)
	W.UI.Toggle(true)
	W.UI.SetSearch("Undercity") -- (another list: it begins at the top)
	w:advance(2)
	eq(column.scroll.offset, 0, "at the top")
	local n = 0
	for key, row in pairs(rows) do
		n = n + 1
		ok(H.visible(row), key .. " is there")
		eq(row:GetAlpha(), 1, key .. " can be seen")
	end
	eq(n, 7)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end)
