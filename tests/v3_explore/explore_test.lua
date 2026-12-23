-- Version 3, UI.Rider.FlightMap: Explore. What the data half says, what each click does, and what stands where on the page.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local M = assert(loadfile(T.dir .. "/v3_explore/made_up.lua"))()

-- a rider with Wuber open. o: known (which flight paths), seen (continents), spots, drivers, stowOff
local function rider(o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if o.stowOff then W.db.stowOff = true end
	M.spots(W, o.spots or {})
	M.flights(W, o.known or 3, o.seen)
	M.drivers(W, o.drivers or {})
	W.UI.Toggle(true)
	w:advance(1)
	return w, r, W, W.Mod("UI.Rider.FlightMap")
end
local function page(w, W)
	W.UI.Show("flightmap")
	w:advance(1)
	return W.UI.state.screens.flightmap
end
local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function tip(frame)
	local t = frame.wuberTip
	local function say(v) if type(v) == "function" then return v(frame) end return v end
	return say(t.title), say(t.text)
end
local function inside(part, view) return part:GetTop() <= view:GetTop() + 0.5 and part:GetBottom() >= view:GetBottom() - 0.5 end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 explore data: every lacked flight path is on the page once, with a driver, with a creature, or as a name", function()
	local w, _, W, Mod = rider({ drivers = M.PRICES, spots = M.day() })
	local d = Mod.Data()
	local lacked, seen = 0, {}
	for _, c in pairs(W.FlightKnown.Gaps().perContinent) do lacked = lacked + #c.missing end
	ok(lacked > 10)
	for _, list in ipairs({ d.open, d.none, d.names }) do
		for i, it in ipairs(list) do
			ok(not seen[it.id], "once: " .. it.title)
			seen[it.id] = true
			if list ~= d.names then eq(it.first, i == 1) end
			if list == d.open then ok(it.price and (it.place or it.key), it.title .. " has a fare and a click") end
			if list == d.none then ok(it.both and it.creature and not (it.place or it.key), it.title .. " is worth two") end
			if list == d.names then ok(not it.both and not (it.place or it.key)) end
		end
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	eq(n, lacked)
	eq(#d.goals, 2)
	for _, g in ipairs(d.goals) do ok(g.share > 0 and g.share < 1) end
	eq(d.note, nil, "both continents are counted")
	done(w)
end)

test("v3 explore data: nothing counted, one continent, all learned", function()
	local w, _, W, Mod = rider({ seen = {} })
	local d = Mod.Data()
	eq(#d.goals + #d.open + #d.none + #d.names, 0)
	eq(d.big, "Open any flight map once.")
	M.flights(W, 3, { [1] = 1 })
	d = Mod.Data()
	eq(#d.goals, 1)
	eq(d.note, "Eastern Kingdoms: not counted yet")
	M.flights(W, "all")
	d = Mod.Data()
	ok(d.complete and d.big:find("Nice one!", 1, true))
	eq(d.goals[1].share, 1)
	eq(d.small, nil)
	done(w)
end)

test("v3 explore data: reading it saves nothing and sends nothing", function()
	local w, r, W, Mod = rider({ drivers = M.PRICES, spots = M.day() })
	local function sent() return #(w.addonLog or {}) + #(w.whispers or {}) + #(w.chatPosts or {}) end
	W.db.explore, W.db.hints = nil, nil
	local before = sent()
	for _, arg in ipairs({ "page", "row", "chip", { card = true } }) do Mod.Data(arg ~= "page" and arg or nil) end
	eq(W.db.explore, nil)
	eq(W.db.hints, nil)
	eq(sent(), before)
	ok(r)
	done(w)
end)

test("v3 explore: a click on a path with a driver says so before the page is drawn, then opens it", function()
	local w, r, W = rider({ drivers = M.PRICES })
	local s = page(w, W)
	local order, picked, show = {}, W.UI.Picked, W.UI.Show
	W.UI.Picked = function(what, ...) order[#order + 1] = "picked " .. tostring(what) return picked(what, ...) end
	W.UI.Show = function(name, a, ...) order[#order + 1] = "show " .. name return show(name, a, ...) end
	s.column:Reveal(s.open.rows[1])
	w:advance(1)
	r:clickOn(s.open.rows[1])
	w:advance(1)
	eq(order[1], "picked request")
	ok(order[2] == "show place" or order[2] == "show confirm", tostring(order[2]))
	ok(W.UI.state.screen ~= "flightmap")
	done(w)
end)

test("v3 explore: a path nobody drives to does nothing when it is clicked", function()
	local w, r, W = rider({ spots = M.day() })
	local s = page(w, W)
	eq(#s.open.rows, 0)
	ok(#s.none.rows > 0)
	s.column:Reveal(s.none.rows[1])
	w:advance(1)
	r:clickOn(s.none.rows[1])
	s.column:Reveal(s.names.cells[1])
	w:advance(1)
	r:clickOn(s.names.cells[1])
	w:advance(1)
	eq(W.UI.state.screen, "flightmap")
	done(w)
end)

test("v3 explore: rows are all as tall as the tallest, and no word leaves its room", function()
	local w, _, W = rider({ drivers = M.PRICES, spots = M.day() })
	local s = page(w, W)
	local rows = s.open.rows
	ok(#rows >= 3, #rows .. " rows")
	for i, row in ipairs(rows) do
		eq(row:GetHeight(), rows[1]:GetHeight(), "row " .. i)
		ok(row.sub:GetBottom() >= row:GetBottom(), "the words of row " .. i .. " stand in it")
		if words(row.price) ~= "" then ok(row.title:GetLeft() + row.title:GetWidth() <= row.price:GetLeft() + 0.5, "the name leaves the fare alone") end
	end
	done(w)
end)

test("v3 explore: the page scrolls to its last word, and the portal rests while it is out of view", function()
	local w, r, W = rider({ drivers = M.PRICES, spots = M.day() })
	local s = page(w, W)
	local c = s.column
	ok(c.scroll.max > 0, "there is more below")
	local calls, portal = {}, c.sleeper.portal
	local play, stop = portal.Play, portal.Stop
	portal.Play = function(...) calls[#calls + 1] = "play" return play(...) end
	portal.Stop = function(...) calls[#calls + 1] = "stop" return stop(...) end
	c.scroll:ScrollTo(c.scroll.max, true)
	w:advance(0.5)
	ok(inside(s.foot, s.view), "the last line is whole")
	eq(table.concat(calls, ","), "stop")
	c.scroll:ScrollTo(0, true)
	w:advance(0.5)
	eq(table.concat(calls, ","), "stop,play")
	ok(r)
	done(w)
end)

test("v3 explore: with Stowaways off the flight map stands alone, the portal its own", function()
	local w, r, W = rider({ stowOff = true })
	local s = page(w, W)
	ok(s.top:IsShown() and s.top.portal:IsVisible())
	eq(s.shelf, nil)
	eq(words(s.head), "")
	for _, t in ipairs(r:visibleTexts()) do ok(not t:find("Stowaway"), t) end
	W.db.stowOff = nil
	M.spots(W, M.day())
	W.UI.Show("home")
	s = page(w, W)
	ok(s.shelf and s.shelf:IsVisible() and not s.top:IsShown(), "switched on: they are there")
	done(w)
end)

test("v3 explore: a name nobody drives to tells the rest in its tooltip", function()
	local w, r, W = rider({ spots = {} })
	local s = page(w, W)
	local cell = s.names.cells[1]
	s.column:Reveal(cell)
	w:advance(1)
	eq(r:hoverOn(cell), cell)
	local title, text = tip(cell)
	eq(title, words(cell.name))
	ok(text:find("Nobody summons there right now", 1, true), text)
	done(w)
end)

test("v3 explore card: once, never in a fight, and its button opens the page", function()
	local w, r, W, Mod = rider({})
	W.db.explore, W.db.hints, W.db.coach = {}, nil, true
	local FM = W.UI.FlightMap
	local d = Mod.Data({ card = true })
	ok(d.big:find(" in ", 1, true), d.big)
	W.UI.Toggle(false)
	local stand = FM.StandIn()
	ok(FM.TryCard(stand), "it shows")
	w:advance(1)
	r:clickText("Show me")
	w:advance(1)
	eq(W.UI.state.screen, "flightmap")
	ok(W.db.hints.flightPaths, "seen")
	FM.HideCard()
	ok(not FM.TryCard(stand), "never again")
	done(w)
end)

test("v3 explore blocks: the row stands in one place of Ride, where the page wants it or where 2.9.5 has it", function()
	local w, _, W = rider({ spots = M.day({ [1] = { from = 3, to = 4 } }) })
	W.db.explore = { opened = true }
	local UI = W.UI
	local host = W.UI.state.win or UI.GetTab("Ride")
	local ids = { "explore_top", "explore_under", "explore_tail" }
	local function where(arg)
		UI.BlockArg("home", arg)
		local shown = {}
		for _, id in ipairs(ids) do
			local part = UI.BlockPart("home", id, host)
			if part and part:IsShown() then shown[#shown + 1] = id end
		end
		return table.concat(shown, " ")
	end
	eq(where(nil), "explore_under", "a flight map counted")
	eq(where({ explore = "top" }), "explore_top")
	eq(where({ explore = "tail" }), "explore_tail")
	eq(where({ explore = false }), "")
	W.Char().fly = nil
	eq(where(nil), "explore_tail", "Stowaways alone")
	M.spots(W, M.day({ [2] = { here = M.HERE } }))
	eq(where(nil), "explore_top", "one is here")
	UI.BlockArg("home", nil)
	local chip = UI.BlockPart("where", "explore_chip", host)
	ok(chip:IsShown() and chip.kind == "here")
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
for _, view in ipairs({ "list", "where" }) do
	test("v3 explore row: Wuber opens on Home: no solid light over the row's words, a soft one under the mouse (" .. view .. ")", function()
		local w, r, W = rider({ spots = M.day() })
		W.UI.Toggle(false)
		w:advance(1)
		W.SetAdvanced(view == "list")
		W.UI.HomeView(view)
		W.UI.Toggle(true)
		local row
		local function walk(f)
			for _, c in ipairs({ f:GetChildren() }) do
				if c.wash and c.tag and c:IsVisible() then row = c end
				walk(c)
			end
		end
		w:advance(0.05)
		walk(W.UI.state.win)
		if row then r:hoverOn(row) end -- (the mouse waits there while the window still fades in)
		w:advance(3)
		walk(W.UI.state.win)
		ok(row, "control: the row is there")
		ok(light(row) < 0.1, "the mouse was there while the window faded in: " .. light(row))
		r:moveMouse(1, 1)
		local on = r:hoverOn(row)
		ok(on == row, "control: nothing lies over it: " .. tostring(on))
		w:advance(0.2)
		ok(light(row) > 0 and light(row) < 0.1, "under the mouse: " .. light(row))
		r:moveMouse(1, 1)
		w:advance(0.2)
		eq(light(row), 0, "at rest")
		done(w)
	end)
end
