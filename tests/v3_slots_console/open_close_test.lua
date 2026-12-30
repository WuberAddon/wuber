-- tests/v3_slots_console/open_close_test.lua: Open, Close, Pause and Advertise on the Drive tab. What a button says is what the engine then
-- does; nothing is posted to public chat without a click, and never twice; a click that is refused says why. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P = X.P

local function has(text, words, what) ok(text:find(words, 1, true), what .. ": \"" .. words .. "\" (said: " .. text .. ")") end

---------------------------------------------------------------------------
-- Open
---------------------------------------------------------------------------

test("slots-console: Open opens in one click and posts one advert; the words then say Open and the button says Close", function()
	local s = X.console()
	eq(s.DR.IsOpen(), false, "control: closed")
	ok(s:says("Closed"), "the page says Closed")
	local b = s:need(s:open(), "Open")
	eq(P.go(s.d), b, "the invisible button lies on Open")
	local text, n = s:posted(function() s.d:clickOn(b) end)
	eq(s.DR.IsOpen(), true, "open")
	eq(n, 1, "one public line")
	has(text, "[Wuber]", "it says who posts it")
	s.w:advance(1)
	ok(s:says("Open"), "the page says Open")
	ok(s:close(), "the button says Close")
	eq(s:open(), nil, "and Open is no button any more")
	s:done()
end)

test("slots-console: with \"post an advert when I go online\" off, Open opens and posts nothing", function()
	local s = X.console()
	s.W.db.advertOnline = false
	s:redraw(1.2)
	local _, n = s:posted(function() s.d:clickOn(s:open()) s.w:advance(2) end)
	eq(s.DR.IsOpen(), true, "open")
	eq(n, 0, "no public line")
	s:done()
end)

test("slots-console: Open that would be refused (the crew is not in the group) opens nothing, posts nothing and says why", function()
	local s = X.bare({ crewRule = true })
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1.5)
	eq(s.DR.CrewStops(), true, "control: no crew here")
	local b = s:need(s:open(), "Open")
	eq(s.UI.SlotButtons().go, nil, "no invisible button")
	local said
	local _, n = s:posted(function() said = s:toasts(function() s.d:clickOn(b) end) s.w:advance(2) end)
	eq(s.DR.IsOpen(), false, "still closed")
	eq(n, 0, "no public line")
	ok(said ~= "" or P.sees(s.d, "click the portal"), "the player is told why (" .. said .. ")")
	s:done()
end)

-- (3.0.0: the questions stand in Settings, Driving; until then the first Open waited for them)
test("slots-console: the very first Open asks nothing: open at once, with its one public line", function()
	local s = X.console()
	local D = s.D
	local asked = 0
	D.SetupDue = function() return true end
	D.ShowSetup = function() asked = asked + 1 return true end
	s:redraw(1.2)
	local _, n = s:posted(function() s.d:clickOn(s:need(s:open(), "Open")) s.w:advance(1) end)
	eq(asked, 0, "\"You drive, you decide\" did not come up")
	eq(s.DR.IsOpen(), true, "open at once")
	eq(n, 1, "one public line")
	s:done()
end)

test("slots-console: Open pressed at the very moment a fight starts: no advert, nothing the game blocks, and the page says what then is", function()
	local s = X.console()
	local b = s:need(s:open(), "Open")
	s:stuckFight()
	local said
	local _, n = s:posted(function() said = s:toasts(function() s.d:clickOn(b) end) s.w:advance(1) end)
	eq(n, 0, "no public line")
	ok(said ~= "" or s.DR.IsOpen(), "a click that opens nothing says why")
	if not s.DR.IsOpen() then has(said, "after the fight", "it says when") end
	s.w:leaveCombat(s.d)
	s.w:advance(1.5)
	eq(s:says("Open") and s:close() ~= nil, s.DR.IsOpen(), "after the fight the page says what the engine does")
	eq(s:posts(), 0, "and nothing was posted late")
	s:done()
end)

---------------------------------------------------------------------------
-- Nothing goes to public chat without a click
---------------------------------------------------------------------------

test("slots-console: an hour of an open Drive tab, redraws, other tabs and a fight post nothing by themselves", function()
	local s = X.console({ open = true })
	local _, n = s:posted(function()
		for i = 1, 6 do
			X.R.idle(s.w, 600)
			s.D.RefreshNow()
			s.UI.SelectTab(i % 2 == 0 and "Drive" or "Ride")
			s.w:advance(1)
		end
		s.w:enterCombat(s.d)
		s.w:advance(2)
		s.w:leaveCombat(s.d)
		s.w:advance(2)
	end)
	eq(n, 0, "public lines")
	eq(#s.w.whispers, 0, "whispers")
	eq(s.DR.IsOpen(), true, "still open")
	s:done()
end)

test("slots-console: opening by a command or by the crew's words posts nothing: only the click on Open does", function()
	local s = X.console()
	local _, n = s:posted(function() ok(s.D.SetOnline(true), "opened") s.w:advance(3) end)
	eq(s.DR.IsOpen(), true, "open")
	eq(n, 0, "public lines")
	s:done()
end)

test("slots-console: Advertise posts one line; for a quarter of an hour the button says so and posts nothing more", function()
	local s = X.console({ open = true })
	local b = P.advert(s.d)
	ok(X.word(b):find("^Advertise"), "the button: " .. X.word(b)) -- ("Advertise!" while one is due)
	local _, n = s:posted(function() s:twice(b) end)
	eq(n, 1, "a double click posts one line")
	s.w:advance(1)
	b = s:need(s.d:button("Advert 15m") or s.d:button("Advert 14m"), "how long it takes")
	local said
	_, n = s:posted(function() said = s:toasts(function() s.d:clickOn(b) end) end)
	eq(n, 0, "no second line")
	has(said, "You can advertise again in", "it says when")
	s:done()
end)

test("slots-console: closed, Advertise and Pause do nothing", function()
	local s = X.console()
	local before = s:state()
	local said = s:toasts(function()
		s.d:clickOn(s:need(s:button("Advertise"), "Advertise"))
		s.w:advance(0.6)
		s.d:clickOn(s:need(s:button("Pause"), "Pause"))
		s.w:advance(0.6)
	end)
	eq(s:state(), before, "nothing changed")
	ok(s:says("Closed"), "the page still says Closed")
	has(said, "Open first, then advertise", "Advertise says why")
	s:done()
end)

---------------------------------------------------------------------------
-- Pause and Close
---------------------------------------------------------------------------

test("slots-console: Pause pauses, Resume resumes, and the page says which", function()
	local s = X.console({ open = true })
	s.d:clickOn(s:need(s:button("Pause"), "Pause"))
	s.w:advance(1)
	eq(s.DR.IsPaused(), true, "paused")
	ok(s:says("Paused"), "the page says Paused")
	eq(s:button("Pause"), nil, "no Pause any more")
	s.d:clickOn(s:need(s:button("Resume"), "Resume"))
	s.w:advance(1)
	eq(s.DR.IsPaused(), false, "going on")
	ok(s:says("Open"), "the page says Open")
	eq(s:posts(), 0, "no public line")
	s:done()
end)

test("slots-console: Close with nobody on the list closes at once, posts nothing and takes the Group Finder listing down", function()
	local s = X.console({ open = true })
	local delisted = 0
	s.W.GroupFinder.On = function() return true end
	s.W.GroupFinder.Delist = function() delisted = delisted + 1 end
	s.d:clickOn(s:need(s:close(), "Stop driving"))
	s.w:advance(1)
	eq(s.DR.IsOpen(), false, "closed")
	eq(delisted, 1, "the listing goes with the click")
	eq(s:posts(), 0, "no public line")
	ok(s:says("Closed"), "the page says Closed")
	s:done()
end)

test("slots-console: closing by itself never touches the Group Finder: the game wants a click for that", function()
	local s = X.console({ open = true })
	s.W.GroupFinder.On = function() return true end
	s.W.GroupFinder.Delist = function() error("delisted without a click") end
	ok(s.D.SetOnline(false), "closed by the clock")
	s.w:advance(1)
	eq(s.DR.IsOpen(), false, "closed")
	s:done()
end)

test("slots-console: Stop with a rider on the list closes at once; the second half of a double click does not open again", function()
	local s = X.console({ open = true })
	s:riders("Dan Miller")
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	s:twice(s:need(s:close(), "Stop driving"))
	s.w:advance(0.5)
	eq(s.DR.IsOpen(), false, "closed")
	eq(s.DR.LastRide() and true or false, false, "no last ride")
	local box = s.env.StaticPopup_FindVisible and s.env.StaticPopup_FindVisible("WUBER_CLOSE_RIDERS")
	ok(not box and not P.sees(s.d, "1 rider is still with you. Stop anyway?"), "no question")
	ok(s:row("Dan Miller"), "the rider is still on the list")
	s:done()
end)

---------------------------------------------------------------------------
-- Double clicks
---------------------------------------------------------------------------

test("slots-console: a double click on Pause leaves what the page then says", function()
	local s = X.console({ open = true })
	s:twice(s:need(s:button("Pause"), "Pause"))
	s.w:advance(1)
	local paused = s.DR.IsPaused()
	eq(s:button("Resume") ~= nil, paused, "the button says what the engine does")
	eq(s:says("Paused"), paused, "and the word on the page too")
	s:done()
end)

test("slots-console: a double click on Open opens and stays open, with one advert", function()
	local s = X.console()
	local _, n = s:posted(function() s:twice(s:need(s:open(), "Open")) end)
	s.w:advance(1)
	eq(n, 1, "control: one public line")
	eq(s.DR.IsOpen(), true, "open after a double click on Open")
	s:done()
end)

---------------------------------------------------------------------------
-- Who has which buttons
---------------------------------------------------------------------------

test("slots-console: a clicker's window has no Open, Close, Pause or Advertise, and no invisible button for them", function()
	local w = T.newWorld()
	local crew = X.R.crew(w, { X.R.DRIVER }, { X.R.CLICK1, X.R.CLICK2 })
	local c = crew[2]
	c.W.db.coach, c.W.db.sizeAsked = true, true
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	w:advance(1.5)
	eq(c.W.Driver.Role(), "helper", "control: a clicker")
	for _, word in ipairs({ "Open", "Stop driving", "Pause", "Resume", "Advertise" }) do eq(c:button(word), nil, word) end
	local on = c.W.UI.SlotButtons()
	eq(on.go, nil, "nothing on Open")
	eq(on.advert, nil, "nothing on Advertise")
	T.clean(w)
end)

-- (3.0.2: the shift timer, 15 / 30 / 60 minutes on a button, is gone)
test("slots-console: no part-time clock on the page, closed or open, in Simple or Advanced, and nothing counts down", function()
	local s = X.console({ open = true })
	for _, open in ipairs({ true, false }) do
		if not open then ok(s.D.SetOnline(false), "control: closed") end
		for _, advanced in ipairs({ true, false }) do
			local how = (open and "open" or "closed") .. (advanced and ", Advanced" or ", Simple")
			s.W.SetAdvanced(advanced)
			s.D.RefreshNow()
			s.w:advance(0.7)
			ok(s.d:button(open and "Stop driving" or "Open"), how .. ": control: the row's buttons are there")
			for _, word in ipairs({ "--", "15m", "30m", "60m" }) do eq(s.d:button(word), nil, how .. ": " .. word) end
			eq(P.tipped(s.d, "Part-time clock"), nil, how .. ": no button with its tooltip")
			ok(not P.sees(s.d, "more minute"), how .. ": nothing counts down")
		end
	end
	s:done()
end)
