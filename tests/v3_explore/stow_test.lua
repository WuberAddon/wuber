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
