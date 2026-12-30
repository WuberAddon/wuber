-- Version 3, UI.Driver.Draw on screen: the Drive tab's page as a driver meets it. Every button is pressed the way a player does
-- (c:clickOn). Above all: nothing of the page ever covers, moves or takes the click of the big button. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = assert(loadfile("tests/v3_consolebody/scene.lua"))()

-- a driver whose engine answers what d says, with the Drive tab open -> world, player, the page, redraw()
local function page(d, wide)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(10)
	a.wide = wide or nil
	a.W.db.coach = true
	a.W.UI.WindowWide(wide == true)
	S.data({ W = a.W, data = d or {} })
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	local function redraw()
		a.W.Driver.RefreshNow()
		w:advance(0.3)
	end
	redraw()
	return w, a, a.W.Driver.ui.console, redraw
end
local function box(f)
	local s = f:GetEffectiveScale()
	return { l = f:GetLeft() * s, r = f:GetRight() * s, t = f:GetTop() * s, b = f:GetBottom() * s }
end
local function inside(f, g, what)
	local x, y = box(f), box(g)
	ok(x.l >= y.l - 1 and x.r <= y.r + 1 and x.t <= y.t + 1 and x.b >= y.b - 1, what .. " stays inside")
end
local LEFT = { { key = "cal rider", name = "Cal Rider", at = 0, why = "left" }, { key = "dan hill", name = "Dan Hill", at = 0, why = "declined" } }
local LINE = { ok = false, text = "Your group is full", fix = { label = "Make room", run = function() end } }
local ALL = { left = LEFT, owing = { { key = "tom marsh", name = "Tom Marsh", due = 20000 } }, ready = { LINE }, danger = { 2, 60 }, streak = { 4, true },
	shift = 20, raidCard = true, hour = true, community = true, finder = "open", chosen = "Orgrimmar", turns = true,
	riders = { S.rider("Eve Night", "joined"), S.rider("Gus Hill", "arrived") } }

test("v3 page: with every card up at once the big button keeps its place, its size and its click", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, v, redraw = page({}, wide)
		local slot = v.slot
		local was, hit = box(slot), a:topAt(slot)
		ok(hit, "control: the big button's place takes a click")
		S.data({ W = a.W, data = ALL })
		redraw()
		redraw()
		ok(v.ready:IsShown() and v.owing:IsShown() and v.leftEarly:IsShown() and v.raidCard:IsShown() and v.gf:IsShown(), "control: the cards are up")
		local now = box(slot)
		for _, k in ipairs({ "l", "r", "t", "b" }) do ok(math.abs(now[k] - was[k]) < 0.5, "the big button did not move (" .. k .. ")") end
		-- every part of the page is a child of the list, and the list ends under the button and its row
		ok(box(v.scroll).t <= now.b + 0.5, "the list starts under it")
		for name, part in pairs(v.parts) do
			local at = part
			while at and at ~= v.scroll.content do at = at:GetParent() end
			ok(at == v.scroll.content, name .. " lies in the list")
			ok(not part:IsProtected(), name .. " is no protected frame")
		end
		-- the wheel to the end and back: still nothing over it
		for _ = 1, 40 do a:wheelOn(v.scroll, -1) end
		w:advance(1)
		ok(box(v.scroll).t <= box(slot).b + 0.5, "nor when it is scrolled")
		eq(a:topAt(slot), hit, "a click there still reaches what it reached before")
		T.clean(w)
	end
end)

test("v3 page: the page redraws in a fight without an error and without a protected call", function()
	local w, a, v, redraw = page(ALL)
	w:enterCombat(a)
	S.data({ W = a.W, data = {} })
	redraw()
	ok(not v.ready:IsShown() and not v.owing:IsShown(), "what is settled goes in a fight too")
	S.data({ W = a.W, data = ALL })
	redraw()
	ok(v.ready:IsShown(), "and comes back")
	T.clean(w)
end)

test("v3 page: Block and Dismiss act on their own rider, once", function()
	local w, a, v, redraw = page({ left = LEFT })
	local DR, did = a.W.Drive, {}
	DR.BlockLeftEarly = function(key) did[#did + 1] = "block " .. key return true end
	DR.DismissLeftEarly = function(key) did[#did + 1] = "dismiss " .. key return true end
	eq(#v.leftEarly.rows, 2)
	a:scrollIntoView(v.leftEarly.rows[2])
	a:clickOn(v.leftEarly.rows[2].dismiss)
	a:clickOn(v.leftEarly.rows[1].block)
	w:advance(0.5)
	eq(table.concat(did, ", "), "dismiss dan hill, block cal rider")
	ok(#a:findText("won't be served again", false, true) > 0, "the block is said: " .. table.concat(a:visibleTexts(), " | "))
	T.clean(w)
end)

test("v3 page: a missing thing is put right by the button beside it", function()
	local ran = 0
	local w, a, v = page({ closed = true, ready = { { ok = false, text = "Your group is full", fixes = { { label = "Make room", run = function() ran = ran + 1 end },
		{ label = "Crew", run = function() ran = ran + 10 end } } } } })
	local line = v.ready.lines[1]
	a:scrollIntoView(line)
	a:clickOn(line.fix)
	eq(ran, 1)
	a:clickOn(line.extraFixes[1])
	eq(ran, 11)
	inside(line.fix, v.ready, "the button")
	inside(line.text, v.ready, "the words")
	T.clean(w)
end)

test("v3 page: only the riders of one place, and back to all", function()
	local w, a, v = page({ stations = { { place = "Undercity", open = true }, { place = "Orgrimmar", open = true } },
		riders = { S.rider("Eve Night", "joined", { station = "Undercity" }), S.rider("Gus Hill", "joined", { station = "Orgrimmar" }) } })
	local function shown()
		local n = 0
		for _, r in ipairs(v.rows) do if r:IsShown() then n = n + 1 end end
		return n
	end
	eq(shown(), 2)
	a:clickOn(v.fchips[3])
	w:advance(0.5)
	eq(v.stationFilter, "Orgrimmar")
	eq(shown(), 1)
	a:clickOn(v.fchips[1])
	w:advance(0.5)
	eq(shown(), 2)
	T.clean(w)
end)

test("v3 page: the portal of the empty page sleeps when nobody can see it", function()
	local w, a, v, redraw = page({ closed = true })
	ok(v.empty:IsShown(), "control: nobody there")
	eq(v.empty.pulse.running, false, "closed: it is shut and still")
	a.W.Drive.IsOpen = function() return true end
	a.W.Driver.StayLine = function() return nil end
	redraw()
	eq(v.empty.pulse.running, true, "open: it turns")
	S.data({ W = a.W, data = { riders = { S.rider("Eve Night", "joined") } } })
	redraw()
	ok(not v.empty:IsShown(), "a rider: it goes")
	eq(v.empty.pulse.running, false, "and stops")
	T.clean(w)
end)

test("v3 page: the riders lie on one card, touching, and every row can be scrolled to whole", function()
	local riders = {}
	for i = 1, 9 do riders[i] = S.rider(({ "Ada", "Bram", "Cora", "Dan", "Eve", "Finn", "Gus", "Hana", "Ike" })[i] .. " Stone", "joined") end
	local w, a, v = page({ riders = riders })
	local card = v.qcards[1]
	for i = 1, 9 do
		inside(v.rows[i], card, "row " .. i)
		if i > 1 then ok(math.abs(v.rows[i]:GetTop() - v.rows[i - 1]:GetBottom()) < 0.6, "row " .. i .. " touches the one before") end
	end
	for i = 1, 9 do
		a:scrollIntoView(v.rows[i])
		w:advance(0.6)
		local r, view = box(v.rows[i]), box(v.scroll)
		ok(r.t <= view.t + 1.5 and r.b >= view.b - 1.5, "row " .. i .. " can be seen whole")
	end
	T.clean(w)
end)

test("v3 page: the wide page has the takings, the crew and the best hours beside the riders, each once", function()
	local w, a, v = page({ today = { 14, 235000 }, rank = { 3, 60 }, turns = true, riders = { S.rider("Eve Night", "joined") } }, true)
	local p = a.W.Mod("UI.Driver.Draw").side()
	eq(p.today.gold:GetText(), "23g 50s")
	ok(p.rank:IsShown() and p.heat and p.heat:IsShown(), "the title and the best hours")
	eq(#p.chips, 3)
	ok(p.chips[2].star:IsVisible() and not p.chips[1].star:IsVisible(), "the star is at the one who casts next")
	ok(p.crewHead:IsVisible() and not (v.crewHead and v.crewHead:IsVisible()), "the crew stands beside the page, not in it as well")
	for i = 1, 3 do ok(math.abs(p.chips[i]:GetHeight() - p.chips[1]:GetHeight()) < 0.6, "the rows are as tall as each other") end
	for _, f in ipairs({ p.today, p.rank, p.crewAt }) do
		ok(box(f).l >= box(v.scroll).r - 1, "beside the riders, not over them")
	end
	T.clean(w)
end)

test("v3 page: a redraw that changes nothing builds nothing", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, v, redraw = page(ALL, wide)
		redraw()
		w:advance(1)
		redraw()
		local n = #a.frames
		for _ = 1, 5 do redraw() end
		eq(#a.frames, n)
		T.clean(w)
	end
end)

test("v3 page: the riders who asked and the busy hour are each said once", function()
	local asked = { riders = 9, asking = 5, checking = 4, zones = { { zone = "Orgrimmar", riders = 2 } } }
	local w, a, v, redraw = page({ asked = asked, soon = 12 })
	local function count(words)
		local n = 0
		for _, text in ipairs(a:visibleTexts()) do n = n + select(2, text:gsub(words, "")) end
		return n
	end
	eq(count("5 riders"), 1, "how many asked")
	eq(count("2 of them to Orgrimmar"), 1, "where to")
	eq(count("4 Wuber players checked"), 1, "how many only looked")
	eq(count("Busy hour in 12 min") + count("busy in 12 minutes"), 1, "the busy hour")
	-- without the header's count (nobody asked, some looked) the older line says it
	S.data({ W = a.W, data = { asked = { riders = 4, asking = 0, checking = 4, zones = {} } } })
	redraw()
	eq(count("4 Wuber players checked"), 1, "how many looked, once")
	T.clean(w)
end)

test("v3 page: Blocked says its number once, in its words", function()
	local w, a, v = page({ blocked = { "a", "b" } })
	local row = v.links.blocked
	a:scrollIntoView(row)
	eq(row.title.wuberText, "Blocked (2)", "the row's words")
	ok(not row.badge:IsShown() and not row.dot:IsShown(), "no second number at its picture")
	T.clean(w)
end)

-- (what stands on the page itself, without a card, starts and ends where the cards do)
test("v3 page: the header, the goal and Riders start at one line, and Whisper back stands at the middle of its heading", function()
	local w, a, v, redraw = page({ finder = "listed", left = LEFT, riders = { S.rider("Eve Night", "joined") } })
	a.W.Driver.SetGoalCopper(50000)
	redraw()
	local at, m = box(v.qhead).l, v.reachMark
	ok(v.openHeader:IsShown(), "control: the header is there")
	eq(math.abs(box(m and m:IsShown() and m.disc or v.openHeader.title).l - at) < 0.6, true, "the header")
	ok(v.goalBar:IsShown(), "control: the goal is there")
	ok(math.abs(box(v.goalBar.left).l - at) < 0.6 and math.abs(box(v.goalBar.bar).l - at) < 0.6, "the goal")
	local chip = v.replyChip
	ok(chip and chip:IsShown(), "control: the chip is there")
	ok(math.abs((box(chip).t + box(chip).b) / 2 - (box(v.qhead).t + box(v.qhead).b) / 2) < 0.6, "the middle of one is the middle of the other")
	-- one button alone is as wide as its card, and who left needs no second line to say what the heading says
	ok(v.gf.remove:IsShown() and not v.gf.list:IsShown(), "control: one button")
	ok(v.gf.remove:GetWidth() >= v.gf:GetWidth() - 40, "it fills the card: " .. v.gf.remove:GetWidth() .. " of " .. v.gf:GetWidth())
	ok(not v.leftEarly.rows[1].sub:IsShown() and v.leftEarly.rows[2].sub:GetText() == "declined", "said once")
	T.clean(w)
end)

test("v3 page: two buttons for one missing thing stay together, beside its words or under them", function()
	for _, text in ipairs({ "Make Bea the leader", "In your group but not in your crew yet: Bea Jones, Cal Brown and Eleonora Greystone of the Dawn." }) do
		local go = function() end
		local w, _, v = page({ ready = { { ok = false, text = text, fixes = { { label = "Add to crew", run = go }, { label = "Crew", run = go } } } } })
		local pills = v.ready.rows[1].pills
		if pills[2] and pills[2]:IsShown() then
			ok(math.abs(box(pills[1]).t - box(pills[2]).t) < 0.6, "on one line: " .. text)
		else
			error("control: two buttons")
		end
		T.clean(w)
	end
end)

-- (German with the real letters: "Hexenmeister" does not fit a third of the row, so the row has two lines)
test("v3 page: when Open has a line of its own, Pause and Advertise end where it ends", function()
	assert(loadfile("tests/v3_consolebody/page.lua"))(T).realWidths(function()
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = "deDE", languageOn = true })
		w:advance(10)
		T.openDrive(a)
		a.W.UI.ShowDrive("console")
		w:advance(1)
		local v = a.W.Driver.ui.console
		ok((v.rowExtra or 0) > 0, "control: two lines")
		local open, pause, advert = box(v.open), box(v.pause), box(v.advert)
		ok(math.abs(open.l - pause.l) < 0.6 and math.abs(open.r - advert.r) < 0.6, "both edges: " .. open.r .. " and " .. advert.r)
		T.clean(w)
	end)
end)

test("v3 page: the buttons of the big card stand as far from its right side as from its left", function()
	assert(loadfile("tests/v3_consolebody/page.lua"))(T).realWidths(function()
		local w, _, v = page({})
		eq(v.rowExtra, nil, "control: one line")
		local card, open, advert = box(v.hero), box(v.open), box(v.advert)
		ok(math.abs((open.l - card.l) - (card.r - advert.r)) < 0.6, "left " .. open.l - card.l .. ", right " .. card.r - advert.r)
		T.clean(w)
	end)
end)
