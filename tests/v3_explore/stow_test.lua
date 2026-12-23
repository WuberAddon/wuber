-- Version 3, UI.Stow.Card and UI.Stow.List: the day's Stowaways and the album. What the data half says and what each click does.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local M = assert(loadfile(T.dir .. "/v3_explore/made_up.lua"))()

local function rider(spots, o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if o.album then M.album(W, o.album) end
	M.spots(W, spots or {})
	M.drivers(W, o.drivers or {})
	W.UI.Toggle(true)
	w:advance(1)
	return w, r, W, W.Mod("UI.Stow.Card")
end
local function shelf(w, W)
	ok(W.Stow.OpenShelf())
	w:advance(1)
	local s = W.UI.state.screens.stow
	return s.shelf, s
end
local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 stowaways data: the one that is here is the portal's, then the rare one, the picked up ones last; none twice", function()
	local w, _, _, Mod = rider(M.day({ [2] = { here = M.HERE } }), { drivers = M.PRICES })
	local d = Mod.Data()
	eq(d.hero.state, "here")
	eq(d.hero.spot.id, "c2")
	eq(d.hero.pick.act, "pick")
	eq(d.hero.pick.arg, "c2")
	eq(d.head, "4 Stowaways out today")
	local order = {}
	for i, it in ipairs(d.spots) do order[i] = it.id end
	eq(table.concat(order, " "), "c1 c3 c4 c5")
	eq(d.spots[1].rare, "Rare")
	ok(d.spots[1].price and d.spots[1].bars == 3)
	ok(d.spots[2].far and not d.spots[2].bars, "another continent: no signal")
	ok(d.spots[4].done and not d.spots[4].price, "picked up: no fare")
	done(w)
end)

test("v3 stowaways data: nobody here, one left, all picked up, nothing said yet, switched off", function()
	local w, _, W, Mod = rider(M.day())
	local d = Mod.Data()
	eq(d.hero.state, "out")
	eq(d.hero.title, "4 Stowaways out today")
	eq(d.hero.pick, nil)
	eq(d.head, nil, "the count is said once")
	eq(#d.spots, 5)
	local got = {}
	for i = 1, 5 do got[i] = { got = true } end
	M.spots(W, M.day(got))
	d = Mod.Data()
	eq(d.hero.state, "done")
	ok(d.hero.line:find("Next spot at", 1, true))
	W.Stow.Side = function() return nil end
	d = Mod.Data()
	eq(d.hero.state, "wait")
	eq(#d.spots, 0)
	eq(#d.crew, 8)
	W.db.stowOff = true
	eq(Mod.Data(), nil)
	done(w)
end)

test("v3 stowaways data: two at one spot: the second is in the portal once the first is picked up", function()
	local w, _, _, Mod = rider(M.day({ [2] = { got = true }, [3] = { here = M.HERE, place = "The Barrens", surprise = true, after = "c2" } }))
	local d = Mod.Data()
	eq(d.hero.spot.id, "c3")
	eq(d.hero.title, "Wait. There is another one.")
	done(w)
end)

test("v3 stowaways: Pick it up starts that spot's game; a row opens its place, said as the player's own click first", function()
	local w, r, W = rider(M.day({ [2] = { here = M.HERE } }), { drivers = M.PRICES })
	shelf(w, W)
	local opened, real = nil, W.Stow.OpenStage
	W.Stow.OpenStage = function(spot, ...) opened = spot.id return real(spot, ...) end
	r:clickText("Pick it up")
	w:advance(1)
	eq(opened, "c2")
	eq(W.UI.state.screen, "stowGame")
	shelf(w, W)
	local order, picked, show = {}, W.UI.Picked, W.UI.Show
	W.UI.Picked = function(what, ...) order[#order + 1] = "picked " .. tostring(what) return picked(what, ...) end
	W.UI.Show = function(name, a, ...) order[#order + 1] = "show " .. name .. " " .. tostring(a) return show(name, a, ...) end
	r:clickText("Jetlag")
	w:advance(1)
	eq(order[1], "picked request")
	eq(order[2], "show place Gadgetzan")
	done(w)
end)

test("v3 stowaways: a picked up one is dimmed and a click on it goes nowhere", function()
	local w, r, W = rider(M.day({ [1] = { got = true } }))
	local s, own = shelf(w, W)
	local row = s.rows[#s.rows]
	ok(row.spot and W.Stow.Got(0, row.spot.id), "the last row is a picked up one")
	own.column:Reveal(row)
	w:advance(1)
	r:clickOn(row)
	w:advance(1)
	eq(W.UI.state.screen, "stow")
	ok(row.check:IsShown() and not row.chevron:IsShown())
	done(w)
end)

test("v3 stowaways: the rows are all as tall as the tallest, and the Lab finds each spot by its row", function()
	local w, _, W = rider(M.day({ [2] = { here = M.HERE } }), { drivers = M.PRICES })
	local s = shelf(w, W)
	eq(#s.rows, 5)
	eq(s.rows[1].spot.id, "c2")
	ok(s.rows[1].pick:IsShown())
	for i = 2, #s.rows do
		eq(s.rows[i]:GetHeight(), s.rows[2]:GetHeight())
		ok(s.rows[i].spot and not s.rows[i].pick:IsShown())
	end
	done(w)
end)

test("v3 passenger list: the album strip opens it, a click shows each one, and back returns to the day", function()
	local w, r, W = rider(M.day({ [1] = { got = true }, [2] = { got = true }, [3] = { got = true }, [4] = { got = true } }), { album = M.albumCopy() })
	local _, own = shelf(w, W)
	own.column.scroll:ScrollTo(own.column.scroll.max, true)
	w:advance(0.5)
	r:clickText("Passenger list")
	w:advance(1)
	eq(W.UI.state.screen, "stowList")
	local list = W.UI.state.screens.stowList
	eq(words(list.frame.small), "3 of 8 picked up")
	for i, c in ipairs(W.Stow.CREATURES) do
		r:clickOn(list.cells[i])
		w:advance(0.3)
		local got = M.ALBUM[c.id] ~= nil
		local seen = table.concat(r:visibleTexts(), "\n")
		ok(seen:find(got and W.Stow.Bio(c.id) or W.Stow.Hint(c.id), 1, true), "the words of " .. c.id)
		eq(seen:find("Not picked up yet", 1, true) ~= nil, not got)
	end
	r:clickOn(list.frame.back)
	w:advance(1)
	eq(W.UI.state.screen, "stow")
	done(w)
end)

-- counts how often a page's column is laid out again
local function counted(column)
	local n, real = { times = 0 }, column.Redrawn
	column.Redrawn = function(...) n.times = n.times + 1 return real(...) end
	return n
end

for _, where in ipairs({ "stow", "flightmap" }) do
	test("v3 stowaways: the page is laid out again only when something in it moved: " .. where, function()
		local day = M.day()
		local w, r, W = rider(day, { drivers = M.PRICES })
		if where == "stow" then W.Stow.OpenShelf() else W.UI.Show(where) end
		w:advance(3)
		local s = W.UI.state.screens[where]
		local part = s.shelf
		ok(part and part:IsVisible(), "Stowaways' part")
		local n = counted(s.column)
		w:advance(9)
		W.Stow.RefreshShelf()
		eq(n.times, 0, "nothing changed in nine seconds")
		-- another fare: the new words, the old places
		local row = part.rows[2]
		local was = words(row.price)
		for _, d in pairs(W.drivers) do if d.dest == "Gadgetzan" then d.price = 40000 end end
		w:advance(3)
		ok(words(row.price) ~= was, "the new fare: " .. words(row.price))
		eq(n.times, 0, "a fare moves nothing")
		-- one appears where you stand: its button moves all under it, and each row is where the page thinks it is
		W.Stow.Here = function(spot) return spot.id == "c2" and M.HERE or { here = false, bars = 3 } end
		w:advance(3)
		ok(part.hero.pick:IsVisible() and n.times > 0, "laid out again")
		local c = s.column
		for _, p in ipairs(c.soft) do
			if p:IsVisible() and p.softTop then ok(math.abs(c.body:GetTop() - p:GetTop() - p.softTop) < 0.5, "a part stands elsewhere") end
		end
		local after = n.times
		w:advance(5)
		eq(n.times, after, "and then not again")
		ok(r)
		done(w)
	end)
end

test("v3 stowaways: words and buttons stand over the portal's lights, on the day's page and in the album", function()
	local w, _, W = rider(M.day({ [2] = { here = M.HERE } }), { album = M.albumCopy() })
	local s = shelf(w, W)
	local function over(rows, portal)
		ok(#rows >= 4)
		for i, part in ipairs(rows) do ok(part:GetFrameLevel() > portal:GetFrameLevel(), "row " .. i .. ": " .. part:GetFrameLevel() .. ", the portal " .. portal:GetFrameLevel()) end
	end
	over(s.hero.rows, s.hero.portal)
	W.Stow.OpenList()
	w:advance(1)
	local list = W.UI.state.screens.stowList
	over(list.hero.rows, list.hero.portal)
	done(w)
end)

test("v3 passenger list: the ring of the second row keeps clear of the names above it, and a missing one is quieter than one you own", function()
	local all = {}
	for i = 1, 8 do all["s" .. i] = { n = 1, where = "Ratchet", best = 30 } end
	all.s7 = nil
	local w, r, W = rider(M.day(), { album = all })
	W.Stow.OpenList()
	w:advance(1)
	local list = W.UI.state.screens.stowList
	for i = 5, 8 do
		list.column:Reveal(list.cells[i])
		w:advance(0.5)
		r:clickOn(list.cells[i])
		w:advance(0.5)
		ok(list.cells[i].ring:IsShown(), "chosen")
		for k = 1, 4 do
			local gap = list.cells[k].name:GetBottom() - list.cells[i].ring:GetTop()
			ok(gap >= 4, "between the name " .. k .. " and the ring " .. i .. ": " .. gap)
		end
	end
	local function strength(slot) return select(4, slot.bed:GetVertexColor()) end
	local own, missing = list.cells[1].slot, list.cells[7].slot
	ok(strength(missing) < strength(own), "the bed: " .. strength(missing) .. ", owned " .. strength(own))
	W.Theme.SetTheme("daylight")
	w:advance(0.5)
	ok(strength(missing) < strength(own) and missing.creature:GetAlpha() < own.creature:GetAlpha(), "in a light theme the dark shadow too")
	done(w)
end)

-- the strongest part of the light that a row has under the mouse (none is made before the first hover)
local function light(row)
	local most = 0
	for _, p in pairs(row.wash.parts) do
		if p:IsShown() then most = math.max(most, math.min(p:GetAlpha(), (select(4, p:GetVertexColor())) or 1)) end
	end
	return most
end
test("v3 stowaways: Wuber opens on this page: no solid light over a row or the album strip, a soft one under the mouse, none on one picked up", function()
	local w, r, W = rider(M.day(), { drivers = M.PRICES, album = M.ALBUM })
	shelf(w, W)
	W.UI.Toggle(false)
	w:advance(1)
	W.UI.Toggle(true)
	ok(W.Stow.OpenShelf())
	w:advance(0.05)
	local found = {}
	local function walk(f)
		for _, c in ipairs({ f:GetChildren() }) do
			if c.wash and c:IsVisible() then found[#found + 1] = c end
			walk(c)
		end
	end
	walk(W.UI.state.win)
	ok(#found >= 5, "control: rows and the strip: " .. #found)
	w:advance(3)
	local soft = 0
	for i, row in ipairs(found) do
		eq(light(row), 0, i .. " at rest")
		row:GetScript("OnEnter")(row)
		w:advance(0.2)
		local off = row.wuberShown and row.wuberShown.done
		if off then eq(light(row), 0, i .. " is picked up: nothing to click") else
			soft = soft + 1
			ok(light(row) > 0 and light(row) < 0.1, i .. " under the mouse: " .. light(row))
		end
		row:GetScript("OnLeave")(row)
		w:advance(0.2)
		eq(light(row), 0, i .. " at rest again")
	end
	ok(soft >= 4, "control: " .. soft)
	done(w)
end)
