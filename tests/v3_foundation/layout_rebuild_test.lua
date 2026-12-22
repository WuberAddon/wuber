-- tests/v3_foundation/layout_rebuild_test.lua: a page that takes its T.Column apart with Clear and builds it up again for another
-- state (Theme/Stack.lua, Theme/Flow.lua): what is left out never shows, each part has its own size again, no frame is made
-- twice, and a column that has to wait in a fight keeps its parts on screen.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function world(width, height)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -100)
	page:SetSize(width or 300, height or 500)
	return w, c, c.W.Theme, page
end
local function box(c, w, h)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(w or 50, h or 20)
	return f
end
-- a part's place from the top left of f: left, top, width, height
local function at(f, part)
	local a, b = H.rect(f), H.rect(part)
	if not b then return "nowhere" end
	local function r(x) return math.floor(x + 0.5) end
	return ("%d %d %d %d"):format(r(b.l - a.l), r(a.b + a.h - b.b - b.h), r(b.w), r(b.h))
end
-- how many frames fn makes
local function framesMade(c, fn)
	local n, make = 0, c.env.CreateFrame
	c.env.CreateFrame = function(...) n = n + 1 return make(...) end
	local went, err = pcall(fn)
	c.env.CreateFrame = make
	if not went then error(err, 0) end
	return n
end

test("v3 rebuild: a part left out after Clear stays away, also when its page shows it at every redraw", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local list, note = box(c, 10, 30), Th.Text(col.body, "body", "white")
	local card = box(c, 10, 25)
	note:SetText("Your driver is on the way")
	-- the usual paint: the data says whether there is a note, the state whether it has a place
	local function redraw(place, data)
		note:SetShown(data)
		card:SetShown(data)
		col:Clear()
		if place then
			col:Add(note)
			col:Add(card)
		end
		col:Add(list)
		return (col:Layout(300))
	end
	local with = redraw(true, true)
	ok(note:IsVisible() and card:IsVisible(), "in their places")
	for i = 1, 3 do
		eq(redraw(false, true), 30, "redraw " .. i .. " without them: only the list")
		ok(not note:IsVisible() and not card:IsVisible(), "redraw " .. i .. ": they are not on screen, although the page shows them")
	end
	note:Show()
	col:Layout(300)
	ok(not note:IsVisible(), "nor at a Layout without a Clear")
	eq(redraw(true, true), with, "back in the column")
	ok(note:IsVisible() and card:IsVisible(), "and on screen again")
	T.clean(w)
end)

test("v3 rebuild: what the page hid while a part was left out stays hidden when the part comes back", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local list, note = box(c, 10, 30), Th.Text(col.body, "body", "white")
	note:SetText("Old words")
	col:Add(note)
	col:Add(list)
	col:Layout(300)
	col:Clear()
	col:Add(list)
	col:Layout(300)
	note:SetShown(false) -- (no data any more)
	col:Clear()
	col:Add(note)
	col:Add(list)
	eq(col:Layout(300), 30, "it takes no room")
	ok(not note:IsVisible(), "and its old words are not on screen")
	note:SetShown(true)
	ok(col:Layout(300) > 30 and note:IsVisible(), "until the page shows it")
	T.clean(w)
end)

test("v3 rebuild: a part its page took out itself, into a frame of its own, is left alone", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local a, b, own = box(c, 10, 30), box(c, 10, 30), box(c, 100, 100)
	own:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	col:Add(a)
	col:Add(b)
	col:Layout(300)
	col:Clear()
	col:Add(a)
	b:SetParent(own)
	b:ClearAllPoints()
	b:SetPoint("CENTER", own, "CENTER", 0, 0)
	col:Layout(300)
	eq(b:GetParent(), own, "where the page put it")
	ok(b:IsVisible(), "and on screen")
	T.clean(w)
end)

-- each case: how the parts stood first, then how they are built up again. make() gives new parts, so that the same second
-- state can also be built fresh.
local SIZES = {
	{ "a row whose bar filled, with one part more", 300,
		function(c) return { box(c, 40), box(c, 40), box(c, 40) } end,
		function(col, p) col:Row({ p[1], p[2] }, { fill = p[2] }) end,
		function(col, p) col:Row({ p[1], p[2], p[3] }, { fill = p[2] }) end },
	{ "two under each other, then side by side", 300,
		function(c) return { box(c, 40), box(c, 60) } end,
		function(col, p) col:Add(p[1]) col:Add(p[2]) end,
		function(col, p) col:Row({ p[1], p[2] }) end },
	{ "a low cell that stood beside a tall one", 300,
		function(c) return { box(c, 40, 20), box(c, 40, 60), box(c, 40, 20) } end,
		function(col, p) col:Grid({ p[1], p[2] }) end,
		function(col, p) col:Grid({ p[1], p[3] }) end },
	{ "a grid's cells, then a row", 300,
		function(c) return { box(c, 40, 20), box(c, 40, 60) } end,
		function(col, p) col:Grid({ p[1], p[2] }) end,
		function(col, p) col:Row({ p[1] }) end },
	{ "one with a height by its name, then without", 300,
		function(c) return { box(c, 40, 20) } end,
		function(col, p) col:Add(p[1], { h = "row.h" }) end,
		function(col, p) col:Add(p[1]) end },
	{ "one that filled, then not", 300,
		function(c) return { box(c, 40, 80), box(c, 40, 20) } end,
		function(col, p) col:Add(p[1], { fill = true }) col:Add(p[2]) end,
		function(col, p) col:Add(p[1]) col:Add(p[2]) end },
	{ "a card that was stretched beside a taller one, then alone at the same width", 146,
		function(c, Th)
			local card = Th.Card(c.env.UIParent, 10, 10)
			local inner = Th.Column(card)
			inner:Add(box(c, 10, 20))
			return { card, box(c, 40, 100), box(c, 40, 20) }
		end,
		function(col, p) col:Grid({ p[1], p[2] }) end,
		function(col, p) col:Add(p[1]) col:Add(p[3]) end, 300 },
	{ "a card that filled, then not", 300,
		function(c, Th)
			local card = Th.Card(c.env.UIParent, 10, 10)
			local inner = Th.Column(card)
			inner:Add(box(c, 10, 20))
			return { card, box(c, 40, 20) }
		end,
		function(col, p) col:Add(p[1], { fill = true }) col:Add(p[2]) end,
		function(col, p) col:Add(p[1]) col:Add(p[2]) end },
	{ "a switch that measures itself, under others, then in a row", 300,
		function(c)
			local s = box(c, 50, 24)
			function s.Fit(self, width) self:SetWidth(width) return 24 end
			return { s, box(c, 40, 20) }
		end,
		function(col, p) col:Add(p[1]) col:Add(p[2]) end,
		function(col, p) col:Row({ p[1], p[2] }) end },
}
test("v3 rebuild: a size a column, row or grid gave a part is never taken for its own: rebuilt is the same as built fresh", function()
	for _, case in ipairs(SIZES) do
		local name, width, make, first, second, before = unpack(case)
		for _, opts in ipairs({ { pad = 0 }, { pad = 0, scroll = true } }) do
			local w, c, Th, page = world()
			local col, p = Th.Column(page, opts), make(c, Th)
			first(col, p)
			col:Layout(before or width)
			col:Layout(before or width)
			col:Clear()
			second(col, p)
			local shown, full = col:Layout(width)
			local page2 = box(c, 300, 500)
			page2:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 500, -100)
			local fresh, q = Th.Column(page2, opts), make(c, Th)
			second(fresh, q)
			local shown2, full2 = fresh:Layout(width)
			local what = name .. (opts.scroll and " (scrolling)" or "") .. ": "
			eq(shown .. "/" .. full, shown2 .. "/" .. full2, what .. "as tall as a fresh one")
			for i, part in ipairs(p) do
				if q[i].wuberIn then eq(at(page, part), at(page2, q[i]), what .. "part " .. i) end
			end
			T.clean(w)
		end
	end
end)

test("v3 rebuild: a filling part of a scrolling page has its own height again after a Clear, when there is no room left", function()
	local w, c, Th, page = world(300, 400)
	local col = Th.Column(page, { pad = 0, gap = 0, scroll = true })
	local a, empty = box(c, 10, 100), box(c, 10, 80)
	local function build()
		col:Clear()
		col:Add(a)
		col:Add(empty, { fill = true })
	end
	build()
	col:Layout(300)
	eq(at(page, empty), "0 100 300 300", "the rest of the page")
	a:SetHeight(250)
	build()
	local _, full = col:Layout(300)
	eq(at(page, empty), "0 250 300 150", "less room")
	eq(full .. " " .. col.scroll.max, "400 0", "and nothing to scroll")
	T.clean(w)
end)

test("v3 rebuild: a plain frame that says how narrow it may be is as narrow as its place in the row", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local a, b = box(c, 200, 20), box(c, 60, 20)
	a.flowMin = 50
	col:Row({ a, b })
	col:Layout(200)
	eq(at(page, a) .. ", " .. at(page, b), "0 0 132 20, 140 0 60 20", "squeezed, not over its neighbour")
	col:Layout(300)
	eq(at(page, a), "0 0 200 20", "and its own width again")
	T.clean(w)
end)

test("v3 rebuild: Clear and the same parts again make no frame: rows in rows, grids of rows, and parts that differ by state", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0, foot = true })
	local p = {}
	for i = 1, 9 do p[i] = box(c, 20 + i, 20 + i) end
	local states = {
		function()
			col:Row({ col:Row({ p[1], p[2] }), p[3] })
			col:Grid({ col:Row({ p[4], p[5] }), col:Row({ p[6], p[7] }) })
			col:Foot(col:Row({ p[8], p[9] }))
		end,
		function()
			col:Row({ col:Row({ p[1], p[2], p[4] }), p[3] })
			col:Row({ p[5] })
			col:Grid({ p[6], p[7], p[8] })
		end,
		function()
			col:Row({ p[2], p[1] })
			col:Row({ p[3], col:Grid({ p[4], p[5] }) })
			col:Foot(p[9])
		end,
		function() col:Row({}) end,
	}
	local function show(i)
		col:Clear()
		states[i]()
		return (col:Layout(300))
	end
	local tall = {}
	for _ = 1, 2 do for i = 1, #states do tall[i] = show(i) end end
	for i = 1, #states do
		eq(framesMade(c, function() for _ = 1, 10 do eq(show(i), tall[i], "state " .. i) end end), 0, "state " .. i .. ", ten times again")
	end
	eq(framesMade(c, function() for _ = 1, 10 do for i = 1, #states do eq(show(i), tall[i], "state " .. i .. " in turn") end end end), 0,
		"from state to state")
	show(1)
	eq(at(page, p[2]) .. ", " .. at(page, p[3]), "29 0 22 22, 59 0 23 23", "and every part stands where it did")
	-- a redraw that forgot the Clear
	eq(framesMade(c, function() for _ = 1, 10 do states[1]() eq(col:Layout(300), tall[1], "without Clear") end end), 0, "nor without the Clear")
	T.clean(w)
end)

test("v3 rebuild: a row used again for other parts shows, holds only those, and what it held before is off the screen", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local a, b, d = box(c, 40, 20), box(c, 40, 30), box(c, 40, 25)
	local row = col:Row({ a, b })
	col:Layout(300)
	row:Hide()
	col:Clear()
	col:Row({ a, d })
	eq(col:Layout(300), 25, "as tall as the two")
	ok(a:IsVisible() and d:IsVisible(), "both on screen, although the page had hidden the row they were in")
	ok(not b:IsVisible(), "the third is not")
	b:Show()
	col:Layout(300)
	ok(not b:IsVisible(), "nor when its page shows it")
	-- the same parts again are the same row, and a page that hid it finds it hidden
	local same = col:Row({ a, d })
	same:Hide()
	col:Clear()
	eq(col:Row({ a, d }), same, "the same row")
	eq(col:Layout(300), 0, "still hidden")
	-- a row put into one it held itself
	local x, y = box(c, 20), box(c, 20)
	col:Clear()
	local inner = col:Row({ x, y })
	local outer = col:Row({ inner, d })
	col:Layout(300)
	col:Clear()
	col:Row({ outer, x })
	ok(col:Layout(300) > 0 and x:IsVisible(), "turned inside out")
	T.clean(w)
end)

test("v3 rebuild: a hole in the parts of a row or grid is an error, and all parts stay where they stood", function()
	local w, c, Th, page = world()
	local col = Th.Column(page, { pad = 0 })
	local a, d = box(c, 40, 20), box(c, 40, 30)
	col:Add(a)
	col:Add(d)
	eq(col:Layout(300), 58, "two parts")
	for name, parts in pairs({ ["in the middle"] = { a, nil, d }, ["at the start"] = { nil, d }, ["options among them"] = { a, d, fill = d } }) do
		for _, kind in ipairs({ "Row", "Grid" }) do
			local went, err = pcall(function() local made = col[kind](col, parts) return made end)
			ok(not went and tostring(err):find("T.Column", 1, true), kind .. ", " .. name .. ": refused: " .. tostring(err))
			ok(tostring(err):find("layout_rebuild_test", 1, true), kind .. ", " .. name .. ": the page's own line is named: " .. tostring(err))
		end
	end
	local went = pcall(col.Row, col, { a, "words" })
	eq(went, false, "and something that is no part")
	eq(col:Layout(300), 58, "nothing was moved")
	eq(at(page, d), "0 28 300 30", "each stands in its place")
	T.clean(w)
end)

test("v3 rebuild: in a fight, Clear and the same parts again leave a column that has to wait as it stands on screen", function()
	local w, c, Th, page = world(300, 400)
	local col = Th.Column(page, { pad = 0, scroll = true, foot = true })
	local a, b, r1, r2, button = box(c, 10, 30), box(c, 10, 40), box(c, 40), box(c, 40), box(c, 10, 46)
	local function build(more)
		col:Clear()
		col:Add(a)
		if more then col:Add(b) end
		col:Row({ r1, r2 })
		col:Foot(button)
		col:Layout(300)
	end
	build(true)
	c.env.CreateFrame("Button", nil, col.body, "SecureActionButtonTemplate") -- (the rules forbid it; a page may do it all the same)
	local before = {}
	for i, part in ipairs({ a, b, r2, button }) do before[i] = at(page, part) end
	w:enterCombat(c)
	for turn = 1, 2 do
		build(false)
		for i, part in ipairs({ a, b, r2, button }) do
			eq(at(page, part), before[i], "turn " .. turn .. ", part " .. i .. " stands where it was")
			ok(part:IsVisible(), "turn " .. turn .. ", part " .. i .. " is on screen")
		end
	end
	w:leaveCombat(c)
	w:advance(0.1)
	eq(at(page, r2), "48 38 40 20", "after the fight it is laid out")
	ok(not b:IsVisible(), "and what was left out is gone")
	eq(at(page, button), "0 354 300 46", "the button never moved")
	T.clean(w)
end)

-- Random pages (the same ones at every run): a dozen states each, put together, laid out, changed by the page and taken apart
-- again. After every one of them each part must stand exactly where it stands in a column built fresh with new parts.
test("v3 rebuild: whatever a column was before, rebuilt is the same as built fresh: random pages of rows, grids, cards and words", function()
	local w, c, Th, page = world(360, 500)
	local seed
	local function rnd(n)
		seed = (seed * 16807) % 2147483647
		return seed % n + 1
	end
	local WORDS = { "Ja", "Dein Fahrer wartet am Stein auf dich", "A driver is waiting for you and needs two more helpers", "", "12g 50s" }
	local SIZE, KINDS = { "body", "title", "caption" }, { "plain", "plain", "narrow", "words", "card" }
	local OPTS = { { pad = 0 }, { scroll = true }, { foot = true }, { scroll = true, foot = true }, { maxHeight = 300, foot = true } }
	local function make(p)
		local f
		if p.kind == "words" then
			f = Th.Text(c.env.UIParent, SIZE[p.size], "white")
			f:SetText(WORDS[p.text])
		elseif p.kind == "card" then
			f = Th.Card(c.env.UIParent, 10, 10)
			f.one = Th.Column(f):Add(box(c, p.w, p.h))
		else
			f = box(c, p.w, p.h)
			f.flowMin = p.kind == "narrow" and 9 or nil
		end
		f:SetShown(p.shown)
		return f
	end
	-- the page hides, shows and sizes its parts (never to the very size a part has now: nobody could tell)
	local function change(p, f)
		local what, new = rnd(5), 10 + rnd(90)
		if what == 1 then p.shown = not p.shown end
		if what <= 2 then f:SetShown(p.shown) end
		if what == 3 and p.kind == "words" then
			p.text = rnd(#WORDS)
			f:SetText(WORDS[p.text])
		elseif what == 3 and math.abs((f.one or f):GetHeight() - new) > 1 then
			p.h = new
			local sized = f.one or f
			sized:SetHeight(new)
		end
	end
	-- steps: a page as data, so that it can be built twice
	local function plan(n)
		local steps, i = {}, 1
		local first = rnd(n)
		local function nth(k) return (first + k - 2) % n + 1 end
		while i <= n do
			local kind, take = ({ "out", "foot", "row", "grid", "nest", "add" })[rnd(6)], 1
			if kind == "row" or kind == "grid" then take = rnd(4) elseif kind == "nest" then take = 3 end
			local s = { kind = kind, a = rnd(4), b = rnd(3) }
			for k = i, math.min(n, i + take - 1) do s[#s + 1] = nth(k) end
			steps[#steps + 1] = s
			i = i + take
		end
		return steps
	end
	local function build(col, f, steps)
		for _, s in ipairs(steps) do
			local parts = {}
			for i, k in ipairs(s) do parts[i] = f[k] end
			if s.kind == "foot" and col.foot then col:Foot(parts[1])
			elseif s.kind == "row" then col:Row(parts, { fill = s.a == 1 and parts[1] or nil, breaks = s.a == 2, align = ({ "LEFT", "CENTER", "RIGHT" })[s.b] })
			elseif s.kind == "grid" then col:Grid(parts, { cols = s.b })
			elseif s.kind == "nest" then col:Row({ col:Row({ parts[1], parts[2] }), parts[3] })
			elseif s.kind ~= "out" then col:Add(parts[1], ({ {}, { fill = true }, { h = "row.h" }, { fill = true, h = 30 } })[s.a]) end
		end
	end
	local function look(on, part) return part:IsVisible() and H.rect(part) and part:GetHeight() > 0 and at(on, part) or "not on screen" end
	local compared = 0
	for s = 1, 12 do
		seed = s * 7919
		local parts, f, opts = {}, {}, OPTS[s % #OPTS + 1]
		for i = 1, 4 + rnd(5) do
			parts[i] = { kind = KINDS[rnd(#KINDS)], w = 10 + rnd(150), h = 10 + rnd(90), size = rnd(3), text = rnd(#WORDS), shown = true }
			f[i] = make(parts[i])
		end
		local col = Th.Column(page, opts)
		for turn = 1, 12 do
			for i, p in ipairs(parts) do change(p, f[i]) end
			local steps, width = plan(#parts), 180 + 60 * rnd(3)
			page:SetWidth(width)
			col:Clear()
			build(col, f, steps)
			local shown, full = col:Layout(width)
			local page2, g = box(c, width, 500), {}
			page2:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 600, -100)
			for i, p in ipairs(parts) do
				g[i] = make(p)
				g[i]:SetShown(false)
			end
			for _, step in ipairs(steps) do for _, k in ipairs(step) do g[k]:SetShown(parts[k].shown and step.kind ~= "out") end end
			local fresh = Th.Column(page2, opts)
			build(fresh, g, steps)
			local shown2, full2 = fresh:Layout(width)
			local what = "page " .. s .. ", state " .. turn .. ": "
			eq(shown .. "/" .. full, shown2 .. "/" .. full2, what .. "its height")
			for i, p in ipairs(parts) do
				eq(look(page, f[i]), look(page2, g[i]), what .. p.kind .. " " .. i)
				if f[i]:IsVisible() then compared = compared + 1 end
			end
			page2:Hide()
		end
		col:Hide()
	end
	ok(compared > 300, "(enough parts on screen: " .. compared .. ")")
	T.clean(w)
end)
