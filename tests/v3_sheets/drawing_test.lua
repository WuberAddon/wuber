-- Version 3, UI.Driver.Sheets: what a real mouse and keyboard do on the drawn sheets, and what the drawing keeps while it is redrawn.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.UI.WindowWide(false)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop the riders)
	local g = { w = w, a = a, W = W, DR = DR, D = D, did = {} }
	D.RowAction = function(c, what, why) g.did[#g.did + 1] = what .. " " .. c.name .. (why and (" " .. why) or "") return true end
	function g.rider(o)
		local c = { name = "Dan Rider", key = "dan rider", state = "waiting", source = "whisper", at = 953, price = 5000, paid = 0, order = 1 }
		for k, v in pairs(o or {}) do c[k] = v end
		DR.customers[c.key] = c
		return c
	end
	function g.menu(c)
		ok(D.ShowSheet("menu", c), "the menu opens")
		w:advance(1)
		return W.UI.drive.menu
	end
	function g.done() return table.concat(g.did, ", ") end
	return g
end

-- the scroll brings a row into sight, as the wheel does
local function reach(g, s, r)
	local view = H.rect(s.scroll)
	for _ = 1, 40 do
		if H.rect(r).b >= view.b + 12 then break end
		g.a:wheelOn(s.scroll, -1)
		g.w:advance(0.1)
	end
	g.w:advance(1)
end

test("v3 sheets draw: Block asks first; a click or Enter in the first half second blocks nobody, the next one blocks who is named", function()
	for _, how in ipairs({ "click", "enter" }) do
		local g = driver()
		local s = g.menu(g.rider())
		reach(g, s, s.items.block)
		g.a:clickOn(s.items.block)
		eq(g.done(), "", "the row only asks")
		ok(s.doBlock:IsVisible() and s.reason:IsVisible(), "the reason box and Block are there")
		local function go() if how == "click" then g.a:clickOn(s.doBlock) else g.a:type(s.reason.edit, "rude", true) end end
		go()
		eq(g.done(), "", how .. ": too early for anybody to have read it")
		ok(s.frame.open, "and the step stays")
		g.w:advance(0.6)
		if how == "click" then g.a:type(s.reason.edit, "rude", false) end
		go()
		eq(g.done(), "block Dan Rider rude", how .. ": blocks the rider named, with the reason")
		ok(not s.frame.open, "and closes")
		T.clean(g.w)
	end
end)

test("v3 sheets draw: the second click of a double click does nothing on rows that came up under a still mouse", function()
	local g = driver()
	local c = g.rider()
	local s = g.menu(c)
	g.a:hoverOn(s.items.next)
	c.state = "lead" -- the row's rider changed: Invite stands where Summon again was
	s.update()
	ok(s.items.invite:IsVisible(), "control: another button is there now")
	g.a:clickOn(s.items.invite)
	eq(g.done(), "", "nobody can have read it yet")
	g.w:advance(0.6)
	g.a:clickOn(s.items.invite)
	eq(g.done(), "invite Dan Rider", "half a second later the click is meant")
	T.clean(g.w)
end)

test("v3 sheets draw: a click on a row that no longer says what it said does nothing, and the menu shows what is true", function()
	local g = driver()
	local c = g.rider({ state = "joined" })
	local s = g.menu(c)
	eq(s.items.next.label:GetText(), "Summon next", "control")
	c.state = "waiting" -- (not redrawn yet)
	g.a:clickOn(s.items.next)
	eq(g.done(), "", "nothing was done")
	eq(s.items.next.label:GetText(), "Summon again", "the button says it now")
	g.w:advance(0.6)
	g.a:clickOn(s.items.next)
	eq(g.done(), "next Dan Rider", "and does it at the next click")
	T.clean(g.w)
end)

test("v3 sheets draw: the rider leaves the queue: the menu closes, also in the block step", function()
	for _, step in ipairs({ "rows", "block" }) do
		local g = driver()
		local c = g.rider()
		local s = g.menu(c)
		if step == "block" then s.pick("block") g.w:advance(1) end
		g.DR.customers[c.key] = nil
		s.update()
		ok(not s.frame.open, step .. ": closed")
		eq(g.done(), "", step .. ": and nothing was done")
		T.clean(g.w)
	end
end)

test("v3 sheets draw: what was typed on the price sheet stays while it is redrawn; an unreadable price is said and not saved", function()
	local g = driver()
	g.D.ShowSheet("sheet")
	g.w:advance(1)
	local s = g.W.UI.drive.screens.sheet
	local saved
	g.DR.SetPrice = function(p) saved = p end
	g.a:type(s.price.edit, "abc", false)
	g.a:type(s.service.edit, "Anita's Cab", false)
	g.D.RefreshNow()
	s.update()
	eq(s.price:Text(), "abc") eq(s.service:Text(), "Anita's Cab", "the boxes keep their words")
	ok(s.priceNote:GetText():find("Type it like", 1, true), "it says how: " .. tostring(s.priceNote:GetText()))
	g.a:clickOn(s.save)
	ok(s.frame.open and saved == nil, "nothing is saved and the sheet stays")
	g.a:type(s.price.edit, "2g", true)
	eq(saved, 20000, "Enter saves the price")
	ok(not s.frame.open, "and closes the sheet")
	T.clean(g.w)
end)

test("v3 sheets draw: a click on a place takes the place it showed when it was pressed", function()
	local g = driver()
	g.D.ShowSheet("sheet")
	g.w:advance(1)
	local s = g.W.UI.drive.screens.sheet
	s.mode = "choose" s.layout()
	g.a:type(s.search.edit, "ea", false)
	local h = s.hits[1]
	local first = h.place
	h:GetScript("OnMouseDown")(h, "LeftButton")
	g.a:type(s.search.edit, "ratch", false)
	ok(h.place and h.place ~= first, "control: another place stands there now")
	h:GetScript("OnClick")(h, "LeftButton") -- direct-click: the button came up over other words than it went down on
	eq(s.search:Text(), "ratch", "it does not take the other place")
	g.w:advance(0.5)
	g.a:clickOn(h)
	eq(s.search:Text(), h.place or s.search:Text(), "a new click does")
	ok(s.search:Text():find("Ratchet", 1, true), "Ratchet is in the box: " .. s.search:Text())
	T.clean(g.w)
end)

test("v3 sheets draw: the boxes for a place are made when one is first chosen, above the name; opened again they have the saved words in them", function()
	local g = driver()
	local c = g.W.Char()
	c.dest, c.destWords = "", "uc, under city"
	g.D.ShowSheet("sheet")
	g.w:advance(1)
	local s = g.W.UI.drive.screens.sheet
	eq(s.mode, "here")
	ok(not s.search and not s.also and #s.hits == 0, "where I stand: none of them is made")
	g.a:clickOn(s.where.buttons[2])
	g.w:advance(0.3)
	ok(s.search:IsVisible() and s.also:IsVisible(), "Choose: both are there")
	eq(s.also:Text(), "", "no place yet, so none of the other names that were saved")
	ok(H.rect(s.where).b > H.rect(s.search).b and H.rect(s.search).b > H.rect(s.also).b and H.rect(s.also).b > H.rect(s.service).b, "in their places")
	g.a:type(s.search.edit, "Ratchet", false)
	eq(s.also:Text(), "", "another place's names never go to Ratchet")
	g.a:type(s.also.edit, "ratch, port", false)
	g.a:clickOn(s.save)
	eq(c.dest .. "/" .. c.destWords, "Ratchet/ratch, port", "saved")
	-- opened again they are kept and say what is saved now
	c.dest, c.destWords = "Undercity", "uc"
	local box = s.search
	g.D.ShowSheet("sheet")
	g.w:advance(1)
	eq(s.search, box, "the same box")
	eq(s.search:Text() .. "/" .. s.also:Text(), "Undercity/uc")
	T.clean(g.w)
end)

test("v3 sheets draw: what other drivers ask is counted for another place at once, for the same one every two seconds", function()
	local g = driver()
	local n, was = 0, g.W.DriverList.PriceRange
	g.W.DriverList.PriceRange = function() n = n + 1 return 10000 + n * 100, 20000, 30000, 5 end
	g.D.ShowSheet("sheet")
	local s = g.W.UI.drive.screens.sheet
	eq(n, 1, "it opens: counted")
	for _ = 1, 5 do g.D.RefreshNow() end
	eq(n, 1, "five redraws at the same moment: not again")
	local words = s.market:GetText()
	g.w:advance(2.1)
	g.D.RefreshNow()
	ok(n >= 2 and s.market:GetText() ~= words, "two seconds later: the new numbers")
	n = 0
	s.mode = "choose" s.layout()
	s.search:SetText("Ratchet") s.update()
	ok(n >= 1 and s.market:GetText():find("Ratchet", 1, true), "another place: at once")
	g.w:advance(0.1)
	s.frame:Close(true)
	n = 0
	g.D.ShowSheet("sheet")
	eq(n, 1, "opened again: counted again")
	g.W.DriverList.PriceRange = was
	T.clean(g.w)
end)

local function shiftCard(rows)
	local g = driver()
	g.w:addBot("Vexone", { spot = "Orgrimmar" })
	g.w:group({ T.ANITA, "Vexone" })
	g.w:advance(1)
	local list = { { key = g.W.myKey, name = T.ANITA, casts = 3, clicks = 0, share = 18000 } }
	for i = 2, rows do list[i] = { key = "vex" .. i, name = "Vex" .. i, casts = 0, clicks = i, share = 1000 } end
	g.D.lastShift = { rides = 5, copper = 20000, tips = 100, open = 3600, crewRides = 2, crewCopper = 10000, at = 1, cut = { rows = list, rule = "clicks", pct = 40 } }
	return g
end

test("v3 sheets draw: the button that posts the split lies over its pill each time the card opens, not only the first time", function()
	local g = shiftCard(2)
	local b = g.a.env.WuberShareButton
	for i = 1, 3 do
		g.D.ShowSheet("shift")
		g.w:advance(0.05)
		ok(not b:IsShown() or H.rect(b).b >= H.rect(g.a.env.WuberFrame).b - 0.5, i .. ": never under the window while the card rises")
		for _ = 1, 8 do g.w:advance(0.05) end
		local s = g.W.UI.drive.screens.shift
		ok(b:IsShown(), i .. ": it is there within 0.1 s of the rise")
		ok(math.abs(H.rect(b).l - H.rect(s.post).l) < 1 and math.abs(H.rect(b).b - H.rect(s.post).b) < 1, i .. ": over the pill")
		s.frame:Close()
		ok(not b:IsShown(), i .. ": and goes with the card")
		g.w:advance(1)
	end
	T.clean(g.w)
end)

test("v3 sheets draw: a posted split takes its button away and Nice has the whole width; every row of a long split can be reached", function()
	local g = shiftCard(8)
	g.D.ShowSheet("shift")
	g.w:advance(1)
	local s = g.W.UI.drive.screens.shift
	local before = s.done:GetWidth()
	s.post.onShared()
	g.w:advance(0.1)
	ok(not s.post:IsShown(), "the pill is gone")
	ok(s.done:GetWidth() > before + 60, "Nice is wider: " .. before .. " to " .. s.done:GetWidth())
	local scroll = s.frame.column.scroll
	for _ = 1, 60 do g.a:wheelOn(scroll, -1) g.w:advance(0.1) end
	g.w:advance(1)
	local last, view = s.split.lines[8], H.rect(scroll)
	ok(last:IsShown() and H.rect(last).b >= view.b - 0.5 and H.rect(last).b + H.rect(last).h <= view.b + view.h + 0.5, "the eighth row is in sight after scrolling")
	ok(s.frame.card:GetTop() <= g.D.ui.console.statusBox:GetBottom() + 0.5, "and the card never covers the status strip")
	T.clean(g.w)
end)

-- (drawn with the real letters: in the plain rule "-" is as wide as "+")
test("v3 sheets draw: - and + are as wide as each other, so the price stands in the middle of its card", function()
	assert(loadfile("tests/v3_consolebody/page.lua"))(T).realWidths(function()
		local g = driver()
		g.D.ShowSheet("sheet")
		g.w:advance(1)
		local s = g.W.UI.drive.screens.sheet
		ok(math.abs(s.less:GetWidth() - s.more:GetWidth()) < 0.6, s.less:GetWidth() .. " and " .. s.more:GetWidth())
		ok(math.abs((s.price:GetLeft() + s.price:GetRight()) - (s.hero:GetLeft() + s.hero:GetRight())) < 1.2, "in the middle")
		T.clean(g.w)
	end)
end)

test("v3 sheets draw: the menu's own small portal keeps its colours, whatever the theme's ink is", function()
	local g = driver()
	local s = g.menu(g.rider({ source = "wuber" }))
	local row = s.items.getappwhy
	ok(row and row:IsShown(), "control: the row is there")
	local r, gr, b = row.icon:GetVertexColor()
	eq(("%.2f %.2f %.2f"):format(r, gr, b), "1.00 1.00 1.00")
	T.clean(g.w)
end)
