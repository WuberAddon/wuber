-- tests/v3_slots_console/raid_test.lua: raid summons on the Drive tab (UI.Driver.Raid and the row of buttons over it). Start and Stop do what
-- they say, never post anything public, and only those with lead or assist may press them; "+" queues the raider it stands beside.
-- Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local LEAD, CAP, SECOND = "Lea Dorn", T.CAL, T.BEA
local AWAY = { "Raider Ra", "Raider Rb", "Raider Rc" }

-- a raid of ten: a Warlock with assist runs the summons, a second Warlock has Wuber too, three raiders are far away
local function scene(o)
	o = o or {}
	local w = T.newWorld()
	w:addBot(LEAD, { spot = "Blackrock Mountain", class = "WARRIOR" })
	local d = w:addClient(CAP, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	d.wide = o.wide or nil
	local e = w:addClient(SECOND, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local names = { LEAD, CAP, SECOND }
	for i = 1, o.size or 7 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = i <= (o.away or 3) and "Orgrimmar" or "Blackrock Mountain", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	if o.assist ~= false then w:setAssist(CAP, true) end
	T.settle(w)
	for _, c in ipairs({ d, e }) do
		c.W.db.coach, c.W.db.sizeAsked = true, true
		c.W.Char().wizard, c.W.Char().frontDoor = true, true
	end
	local s = X.hands({ w = w, d = d, second = e })
	if o.assist ~= false then
		ok(s.DR.SetMode("raid"), "control: raid summons")
		for _, c in ipairs({ d, e }) do
			ok(s.DR.RaidPick(c.player.name, true), "control: picked")
			w:advance(1)
			if c ~= d then ok(c.W.Drive.AnswerOffer(CAP, true) ~= false, "control: says yes") end
			w:advance(2)
		end
	end
	if o.run then ok(s.DR.SetOpen(true), "control: started") w:advance(2) end
	X.width(d, o.wide)
	T.openDrive(d)
	s.UI.ShowDrive("console")
	w:advance(1.5)
	return s
end
local function queue(c)
	local out = {}
	for _, x in ipairs(c.W.Drive.RaidQueue()) do out[#out + 1] = x.name end
	return table.concat(out, ", ")
end
local function publicNothing(s)
	eq(s:posts(), 0, "public lines")
	s:done()
end

test("slots-raid: Start starts the raid's summons, Stop stops them; nothing is ever posted in public, no advert is offered", function()
	local s = scene()
	ok(P.says(s.d, "Stopped"), "the page says Stopped")
	eq(s:button("Advertise"), nil, "no Advertise")
	eq(s.UI.SlotButtons().go, nil, "and no invisible advert on Start")
	s.d:clickOn(s:need(s:button("Start"), "Start"))
	s.w:advance(1)
	eq(s.DR.RaidOn(), true, "running")
	ok(P.says(s.d, "Running"), "the page says Running")
	s.d:clickOn(s:need(s:button("Stop"), "Stop"))
	s.w:advance(1)
	eq(s.DR.RaidOn(), false, "stopped")
	ok(P.says(s.d, "Stopped"), "the page says Stopped again")
	publicNothing(s)
end)

test("slots-raid: Start in a fight starts nothing and says when it will", function()
	local s = scene()
	s.w:enterCombat(s.d)
	s.w:advance(1)
	local said = s:toasts(function() s.d:clickOn(s:need(s:button("Start"), "Start")) end)
	eq(s.DR.RaidOn(), false, "not started")
	ok(said:find("after the fight", 1, true), "it says so: " .. said)
	publicNothing(s)
end)

test("slots-raid: without lead or assist Start starts nothing and says why", function()
	local s = scene()
	s.w:setAssist(CAP, false)
	s.w:advance(2)
	s:redraw(1)
	local b = s:button("Start")
	local said = ""
	if b then said = s:toasts(function() s.d:clickOn(b) end) end
	eq(s.DR.RaidOn(), false, "not started")
	ok(said ~= "" or P.sees(s.d, "lead or assist"), "the player reads why: " .. said)
	publicNothing(s)
end)

test("slots-raid: Pause and Resume tell the second Warlock too", function()
	local s = scene({ run = true })
	s.d:clickOn(s:need(s:button("Pause"), "Pause"))
	s.w:advance(4)
	eq(s.DR.IsPaused(), true, "paused")
	eq(s.second.W.Drive.IsPaused(), true, "the second Warlock's window knows")
	s.d:clickOn(s:need(s:button("Resume"), "Resume"))
	s.w:advance(4)
	eq(s.second.W.Drive.IsPaused(), false, "and goes on")
	publicNothing(s)
end)

test("slots-raid: the second Warlock's window can't stop the raid's summons, and says who can", function()
	local s = scene({ run = true })
	local c = s.second
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	s.w:advance(1.5)
	local b = c:button("Stop")
	local said = {}
	if b then
		local was = c.W.UI.Toast
		c.W.UI.Toast = function(text, ...) said[#said + 1] = P.plain(text) return was(text, ...) end
		c:clickOn(b)
		c.W.UI.Toast = was
		s.w:advance(3)
		ok(table.concat(said, " "):find("Your driver starts and stops", 1, true), "it says who: " .. table.concat(said, " "))
	end
	eq(s.DR.RaidOn(), true, "still running")
	publicNothing(s)
end)

test("slots-raid: the click casts on the raider the button names; the second Warlock's button names another one", function()
	local s = scene({ run = true })
	for _, n in ipairs(AWAY) do s.w:groupSay(n, "123") s.w:advance(1) end
	s.w:advance(3)
	eq(queue(s.second), queue(s.d), "both windows list the same raiders")
	local cast = {}
	for _, c in ipairs({ s.d, s.second }) do
		if c ~= s.d then T.openDrive(c) c.W.UI.ShowDrive("console") s.w:advance(1) end
		local big = c.env.WuberDriveButton
		local words
		R.wait(s.w, 40, c.player.name .. ": a summon is due", function() words = P.plain(big.title:GetText() or "") return words:find("^Summon ") end)
		c:clickOn(c.W.UI.DriveSlot())
		s.w:advance(0.3)
		local r = s.w.rituals and s.w.rituals[c.player.name]
		ok(r, c.player.name .. " casts (" .. words .. ")")
		cast[#cast + 1] = r.target.name
		ok(words:find((r.target.name:match("^%S+")), 1, true), "the words named them: " .. words .. ", " .. r.target.name)
		s.w:advance(2)
	end
	ok(cast[1] ~= cast[2], "two raiders, not one twice: " .. T.list(cast))
	publicNothing(s)
end)

---------------------------------------------------------------------------
-- "Not here": queued by hand
---------------------------------------------------------------------------

-- the list of who is not here, opened where it folds -> the "+" beside each raider, from the top down
local function plus(s)
	local head = s.d:findText("^Not here %(%d+%)$")[1]
	ok(head, "the header of who is not here")
	local out = {}
	local function find()
		out = {}
		for _, f in ipairs(s.d.widgets) do
			local st = H.state[f]
			if st.otype == "FontString" and st.text == "+" and H.visible(f) then out[#out + 1] = st.parent end
		end
		table.sort(out, function(a, b) return H.rect(a).b > H.rect(b).b end)
		return out
	end
	if #find() == 0 then
		if type(head) == "table" and H.state[head] and H.state[head].otype == "FontString" then head = H.state[head].parent end
		ok(s.d:scrollIntoView(head), "the header of who is not here can be reached")
		s.w:advance(0.6)
		-- (a header under the page's edge is not drawn; the words "Not here (3) below" stand there instead, and a click on them scrolls to it)
		for _ = 1, 3 do
			local cue = s.d:findText("^Not here %(%d+%) below$")[1] or s.d:findText("more below")[1]
			if cue then s.d:clickOn(cue) s.w:advance(1) end
			if #find() == 0 then s.d:clickOn(head) s.w:advance(1) end
			for _ = 1, 8 do
				if #find() > 0 then return out end
				local r = H.rect(s:slot())
				s.d:wheel(r.l + r.w / 2, r.b - 150, -1)
				s.w:advance(0.3)
			end
		end
	end
	return out
end

test("slots-raid: + queues the raider it stands beside, and only while the summons run", function()
	local s = scene()
	local list = plus(s)
	eq(#list, 3, "three are away")
	ok(s.d:scrollIntoView(list[2]), "the + can be reached")
	s.w:advance(0.5)
	local why = s:toasts(function() s.d:clickOn(plus(s)[2]) end)
	s.w:advance(0.5)
	eq(queue(s.d), "", "stopped: nobody is queued")
	ok(why:find("Raid summons are stopped", 1, true), "and the click says why: " .. why)
	s.DR.SetOpen(true)
	s:redraw(1)
	local b = plus(s)[2]
	ok(s.d:scrollIntoView(b), "the + can be reached") -- (the page has other words now, so the list stands elsewhere)
	s.w:advance(0.8)
	local said = s:toasts(function() s.d:clickOn(b) end)
	s.w:advance(1)
	eq(queue(s.d), AWAY[2], "the second one of the list")
	ok(said ~= "", "and it says so")
	publicNothing(s)
end)

for _, view in ipairs({ { "narrow" }, { "wide", wide = true } }) do
	test("slots-raid: a double click on + queues one raider, whoever is waiting already: nobody is queued who didn't ask, " .. view[1], function()
		local bad = {}
		for waiting = 0, 3 do
			local s = scene({ run = true, away = 6, wide = view.wide })
			for i = 1, waiting do s.w:groupSay("Raider R" .. string.char(96 + i), "123") s.w:advance(1) end
			s:redraw(1)
			for at = 1, 2 do
				local list = plus(s)
				local b = list[at] or list[#list] or error(("%d waiting, + number %d: no + on the screen (%s)"):format(waiting, at, T.list(s.d:visibleTexts())))
				ok(s.d:scrollIntoView(b), "the + can be reached")
				s.w:advance(0.8)
				local before = #s.DR.RaidQueue()
				s:twice(b, 0.3)
				s.w:advance(1)
				local more = #s.DR.RaidQueue() - before
				if more ~= 1 then bad[#bad + 1] = ("%d waiting, + number %d: %d queued"):format(waiting, at, more) end
			end
			publicNothing(s)
		end
		eq(table.concat(bad, "; "), "", "raiders queued by a double click")
	end)
end

-- With up to eight waiting, a "+" gives the page one more row, which moves the list under the mouse down by more than a row of it. With more than
-- eight only the number grows, and the next raider moves up to where the click was.
test("slots-raid: more raiders wait than the page shows: a double click on + queues one, not the one who moves up", function()
	local s = scene({ run = true, size = 14, away = 14 })
	for i = 1, 9 do s.w:groupSay("Raider R" .. string.char(96 + i), "123") s.w:advance(1) end
	s:redraw(1)
	eq(#s.DR.RaidQueue(), 9, "control: nine wait")
	local b = plus(s)[1]
	ok(b and s.d:scrollIntoView(b), "the + can be reached")
	s.w:advance(0.8)
	s:twice(b, 0.3)
	s.w:advance(1)
	eq(#s.DR.RaidQueue(), 10, "one is queued by a double click")
	publicNothing(s)
end)

---------------------------------------------------------------------------
-- The rows of who asked
---------------------------------------------------------------------------

for _, view in ipairs({ { "narrow" }, { "wide", wide = true } }) do
	test("slots-raid: a raider's row that needs a second line never lies on the next one, " .. view[1], function()
		local s = scene({ run = true, away = 6, wide = view.wide })
		for i = 1, 4 do s.w:groupSay("Raider R" .. string.char(96 + i), "123") s.w:advance(1) end
		-- (long words give a row its second line: here the first and the third are drawn as tall as that)
		local paint, tall = s.D.PaintRaidRow, 0
		s.D.PaintRaidRow = function(r, c, ...)
			local got = paint(r, c, ...)
			if c.name == "Raider Ra" or c.name == "Raider Rc" then
				tall = tall + 1
				r.paintH = 84
				r:SetHeight(84)
			end
			return got
		end
		s:redraw(1)
		ok(tall >= 2, "control: two rows are tall")
		local rows = {}
		for _, f in ipairs(s.d.widgets) do
			local st = H.state[f]
			if type(f.c) == "table" and f.paintH and st.shown ~= false and H.visible(st.parent) then rows[#rows + 1] = f end
		end
		eq(#rows, 4, "four rows")
		table.sort(rows, function(a, b) return H.rect(a).b > H.rect(b).b end)
		for i = 1, #rows - 1 do
			local a, b = H.rect(rows[i]), H.rect(rows[i + 1])
			ok(b.b + b.h <= a.b - 7.5, ("row %d ends at %.1f, row %d begins at %.1f"):format(i, a.b, i + 1, b.b + b.h))
		end
		publicNothing(s)
	end)
end

test("v3 slots console raid: the page's last line, Summoned tonight, is whole: the list's edge keeps clear of its letters' tails", function()
	for _, run in ipairs({ false, true }) do
		local s = scene({ run = run })
		local v = s.d.W.Driver.ui.console
		local line = v.raid.tonight
		ok(line:IsVisible() and line:GetText():find("Summoned tonight", 1, true), "control: the line is there")
		local top, bottom = line:GetTop(), line:GetBottom()
		local foot = (top + bottom) / 2 - line:GetStringHeight() / 2 -- (drawn in the middle of its box)
		ok(foot >= v.scroll:GetBottom(), "control: it is in view")
		local top0 = v.scroll.content:GetTop()
		local own
		for _, r in ipairs(v.scroll:Rows()) do if math.abs(top0 - bottom - r.bottom) < 0.6 then own = r end end
		ok(own, "control: it is a row of its own, where the list may end")
		-- (the list is cut at the edge of its last whole row: that edge is this row's)
		ok(foot - (top0 - own.bottom) >= 2.5, ("%s: %.1f under its letters"):format(run and "running" or "stopped", foot - (top0 - own.bottom)))
		T.clean(s.w)
	end
end)
