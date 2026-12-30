-- tests/speed/speed_wins_2_test.lua: two speed wins after the memory and speed pass (December 2026), held to budgets.
--   1. The driver console's list read its whole rows (Theme/Forms.lua collectRows: every shown frame and text, where it is)
--      on every redraw, about 1.5 times a second: about a third of a driving window's work in the fake game. A snap list
--      now watches its content and reads the rows only when the layout changed (Forms.lua: newWatch, layoutChanged). The
--      tests below make each kind of change, scroll after it, and hold the stops to a reading forced at that moment; and
--      a quiet console reads its rows only a few times a minute (before: at every redraw).
--   2. The first open of the driver's Messages screen allocated 16.8 MB in the fake game: the list's view (sliceLift)
--      asked every region of the page, textures too, for its top and bottom, up to four times. It now reads the shown
--      texts once and goes over that list. The answer is held to the old walk, copied below.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Scenes = dofile(T.dir .. "/speed/scenes.lua")
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)


local function setup()
	local w = T.newWorld()
	local c = w:addClient("Anita", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	local env = c.env
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(300, 200)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	return w, c, c.W.Theme, host, env
end

local function list(t)
	if not t then return "nil" end
	local out = {}
	for _, v in ipairs(t) do
		out[#out + 1] = type(v) == "table" and (tostring(v.top) .. "-" .. tostring(v.bottom)) or tostring(v)
	end
	return table.concat(out, ",")
end

-- the stops and rows the list rests on now, and the ones a reading forced at this moment gives
local function heldToFresh(s, what)
	local stops, rows = list(s:Stops()), list(s:Rows())
	s:LayoutChanged()
	s:Snap()
	eq(list(s:Stops()), stops, what .. ": the stops are the ones a fresh reading gives")
	eq(list(s:Rows()), rows, what .. ": and the rows")
end

-- the wheel down to the end and back up: every resting place is a stop, the last is the list's last stop
local function scrollChecks(s, what)
	local stops = s:Stops() or { 0 }
	local wheel = s:GetScript("OnMouseWheel")
	local seen = { s.target }
	for _ = 1, #stops + 2 do
		wheel(s, -1)
		s:ScrollTo(s.target, true)
		seen[#seen + 1] = s.target
	end
	eq(s.target, stops[#stops], what .. ": the wheel rests on the last stop at the end")
	for _ = 1, #stops + 2 do wheel(s, 1) s:ScrollTo(s.target, true) end
	eq(s.target, 0, what .. ": and back at the top")
	local isStop = {}
	for _, y in ipairs(stops) do isStop[y] = true end
	for _, y in ipairs(seen) do ok(isStop[y], what .. ": it rests on a stop (" .. tostring(y) .. ")") end
end

test("speed: (wins 2) a snap list reads its rows again after every kind of layout change, and not after a redraw that changes nothing", function()
	local w, c, Th, host, env = setup()
	local s = Th.Scroll(host, { snap = true })
	s:SetAllPoints(host)
	local ct = s.content
	local rows, labels, pills = {}, {}, {}
	local function place(i, y) rows[i]:ClearAllPoints() rows[i]:SetPoint("TOPLEFT", ct, "TOPLEFT", 0, -y) end
	for i = 1, 8 do
		local row = env.CreateFrame("Frame", nil, ct)
		row:SetSize(280, 40)
		rows[i] = row
		place(i, (i - 1) * 50)
		local pill = row:CreateTexture(nil, "BACKGROUND")
		pill:SetSize(60, 20)
		pill:SetPoint("RIGHT", row, "RIGHT", -8, 0)
		pills[i] = pill
		local fs = Th.Text(row, "body", "white", "LEFT", "regular")
		fs:SetPoint("CENTER", pill, "CENTER", 0, 0) -- (a label centred on its pill: anchored to a texture)
		fs.themeSet = fs.SetText -- (the Theme's own setter, held before the list watches it: as a row's SetTitle holds it)
		fs:SetText("Row " .. i)
		labels[i] = fs
	end
	s:SetContentHeight(8 * 50)
	-- a redraw that sets everything again to what it was
	local function redraw()
		for i = 1, #rows do
			place(i, rows[i].y or (i - 1) * 50)
			rows[i]:SetHeight(rows[i].h or 40)
			if rows[i].off then rows[i]:Hide() else rows[i]:Show() end
			local l = labels[i]
			if l then (l.held and l.themeSet or l.SetText)(l, l.words or ("Row " .. i)) end
		end
	end
	-- (the first readings: the values a redraw sets that the watch did not know yet; 3.0.0: the watching itself begins a frame after
	-- the first)
	local function reads() return s.rowReads or 0 end
	redraw() s:Snap()
	eq(reads(), 1, "the first time the rows are read, and only that")
	local first = list(s:Stops())
	w:advance(0.1)
	eq(reads(), 2, "a frame later the list is watched")
	eq(list(s:Stops()), first, "the stops were the right ones from the first frame on")
	w:advance(5)
	eq(reads(), 2, "and nothing more happens by itself")
	redraw() s:Snap()
	local function step(what, change, read)
		change()
		redraw()
		local before = reads()
		s:Snap()
		if read then
			ok(reads() > before, what .. ": the rows are read again")
		else
			eq(reads(), before, what .. ": nothing changed, the rows are not read again")
		end
		heldToFresh(s, what)
		scrollChecks(s, what)
	end
	step("a redraw that changes nothing", function() end, false)
	step("a row hidden and shown again in one redraw", function() rows[2]:Hide() rows[2]:Show() end, false)
	step("a text set to the words it has", function() labels[3]:SetText("Row 3") end, false)
	step("a row taller", function() rows[2].h = 90 for i = 3, 8 do rows[i].y = (i - 1) * 50 + 50 end end, true)
	step("a row hidden", function() rows[4].off = true end, true)
	step("the row shown again", function() rows[4].off = nil end, true)
	step("a row moved", function() rows[8].y = 500 end, true)
	step("a row added", function()
		local row = env.CreateFrame("Frame", nil, ct)
		row:SetSize(280, 70)
		rows[9] = row
		row.y = 560
		s:SetContentHeight(640)
	end, true)
	step("a label's words gone", function() labels[5].words = "" end, true)
	step("a label's words back", function() labels[5].words = "Row 5" end, true)
	step("a label drawn twice as large (T.SetFont)", function() Th.SetFont(labels[5], 40) end, true)
	step("the texture a label is centred on moved down out of its row", function()
		pills[6]:ClearAllPoints()
		pills[6]:SetPoint("TOPRIGHT", rows[6], "BOTTOMRIGHT", -8, -30)
	end, true)
	step("a row moved in from outside the list", function()
		local out = env.CreateFrame("Frame", nil, host)
		out:SetSize(280, 40)
		out:SetParent(ct)
		out:SetPoint("TOPLEFT", ct, "TOPLEFT", 0, -700)
		s:SetContentHeight(760)
	end, true)
	local ext = env.CreateFrame("Frame", nil, host)
	ext:SetSize(10, 10)
	ext:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -20)
	step("a row hung from a frame outside the list", function()
		local row = env.CreateFrame("Frame", nil, ct)
		row:SetSize(200, 40)
		row:SetPoint("TOPLEFT", ext, "BOTTOMLEFT", 0, -800)
	end, true)
	step("that outside frame moved (the list cannot see it: it reads every time)", function()
		ext:ClearAllPoints()
		ext:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -60)
	end, true)
	step("the view made shorter", function() host:SetHeight(150) end, true)
	step("a label's words gone through a setter held from before the watch", function()
		labels[7].held = true
		labels[7].words = ""
	end, true)
	step("a method put in place of a wrapper", function()
		local real = rows[1].SetHeight
		rows[1].SetHeight = function(self, h) return real(self, h) end
		rows[1].h = 60
	end, true)
	-- the watch no longer sees that frame's heights: the list reads its rows every time, as before the watch
	step("and after it, a redraw that changes nothing (read: the watch cannot vouch for that frame)", function() end, true)
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

-- a driver online with the console open, riders whispering her
local function busyDriver(riders)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	for i = 1, riders do w:addBot("Rider" .. string.char(96 + i) .. " Lift") end
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	d.W.UI.Toggle(true)
	w:advance(1)
	d.W.UI.SelectTab("Drive")
	w:advance(3)
	return w, d
end

test("speed: (wins 2) the driver console reads its rows a few times a minute when nothing changes (it read them at every redraw)", function()
	local w, d = busyDriver(0)
	local sc = d.W.Driver.ui.console.scroll
	local snaps, real = 0, sc.Snap
	-- stub: counts the redraws that give the list its rows, and passes each on unchanged
	sc.Snap = function(self) snaps = snaps + 1 return real(self) end
	-- a reading starts by asking where the content's top is (collectRows): counted on the content itself, so the count is
	-- the same on code without the watch
	local reads, getTop = 0, sc.content.GetTop
	local FIRST_LINE = {}
	local n = 0
	for line in io.lines(T.dir .. "/../Wuber/Theme/Forms.lua") do
		n = n + 1
		if line:match("^local function collectRows%(") then FIRST_LINE[n] = true end
	end
	ok(next(FIRST_LINE) ~= nil, "control: collectRows is found in Theme/Forms.lua")
	w:advance(5)
	snaps = 0
	-- stub: counts the readings (collectRows asks the content's top first) and answers as the client does
	sc.content.GetTop = function(self, ...)
		-- (from the reading: through T.Try and its pcall, the function that starts at collectRows' first line)
		for lv = 2, 7 do
			local info = debug.getinfo(lv, "S")
			if info and info.short_src:find("Forms.lua", 1, true) and info.what == "Lua" and FIRST_LINE[info.linedefined] then
				reads = reads + 1
				break
			end
		end
		return getTop(self, ...)
	end
	for _ = 1, 60 do
		w:advance(1)
		d.W.Driver.RefreshNow()
	end
	sc.content.GetTop = getTop
	print(string.format("speed: quiet console, a minute: %d redraws gave the list its rows, %d read them", snaps, reads))
	ok(snaps >= 30, "control: the console redraws (" .. snaps .. ")")
	ok(reads <= 6, "the rows are read at most 6 times in a quiet minute (was at every redraw): " .. reads)
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("speed: (wins 2) on a busy console every redraw's stops are the ones a fresh reading gives, and the wheel rests on them", function()
	local w, d = busyDriver(6)
	local W = d.W
	local sc = W.Driver.ui.console.scroll
	local real, checks, bad = sc.Snap, 0, {}
	-- stub: the real Snap, then a reading forced at once, whose stops and rows must be the same
	sc.Snap = function(self)
		real(self)
		local stops, rows = list(self:Stops()), list(self:Rows())
		self:LayoutChanged()
		real(self)
		checks = checks + 1
		if list(self:Stops()) ~= stops or list(self:Rows()) ~= rows then bad[#bad + 1] = stops .. " / " .. list(self:Stops()) end
	end
	local proto = tostring(W.PROTO)
	for i = 1, 6 do
		w:inject("Rider" .. string.char(96 + i) .. " Lift", "Q~" .. proto .. "~0", "WHISPER", d)
		for _ = 1, 4 do w:advance(1) W.Driver.RefreshNow() end
	end
	for _ = 1, 20 do w:advance(1) W.Driver.RefreshNow() end
	sc.Snap = real
	ok(checks >= 20, "control: the console redrew while riders asked (" .. checks .. ")")
	eq(#bad, 0, "no redraw rested on stops a fresh reading would not give: " .. table.concat(bad, " | "))
	scrollChecks(sc, "the busy console")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

-- (3.0.0) the rows a view's lower edge cuts in two: the old walk lifted the Messages list's view until there was none
local function cutRows(s)
	local clip, out = s.cards.scroll.clip, {}
	for _, r in ipairs(s.rows) do
		if r:GetTop() > clip:GetBottom() + 0.5 and r:GetBottom() < clip:GetBottom() - 0.5 then out[#out + 1] = r.id end
	end
	return table.concat(out, ", ")
end

local function toMessages(H_, opts)
	local w, c = Scenes.world(H_, opts)
	for _, st in ipairs(Scenes.STEPS) do
		if st[1] == "msgs1" then break end
		st[3](c, w)
		w:advance(1)
	end
	return w, c
end

test("speed: (wins 2) the first open of the driver's Messages screen allocates under 6,000 KB (was 16,800)", function()
	local w, c = toMessages(H)
	local kb = allocKB(function() c.W.Driver.ShowScreen("messages") end)
	print(string.format("speed: Messages, first open: %.0f KB", kb))
	ok(kb < 6000, string.format("the first open allocates %.0f KB (budget 6,000; it was 16,800)", kb))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

-- guard: infra (the figure above was 2.6 to 6.6 MB for the same code, by the wrappers the shard's earlier tests had left)
test("speed: (wins 2) the KB a screen allocates is the same under wrappers other tests left on the widget maker", function()
	local function firstOpen(again)
		local w, c = toMessages(H)
		local kb = allocKB(function() c.W.Driver.ShowScreen("messages") end)
		T.clean(w)
		-- (3.0.3) Nothing is collected while it is measured, so a screen cannot give memory back: a figure below nothing is the harness's list of
		-- widgets, made smaller by Lua in the middle of it (-3240 KB, once, on a hosted machine). It has its new size now: measured once more.
		if kb < 0 and not again then return firstOpen(true) end
		return kb
	end
	local plain = firstOpen()
	local real, made = H.newWidget, 0
	-- stub: a wrapper that makes 4 KB of garbage for every widget, as a stacked tagger does, and passes the call on
	local function costly(...)
		made = made + 1
		local junk = {}
		for i = 1, 128 do junk[i] = i end
		return real(...)
	end
	H.newWidget = costly
	local ran, kb = pcall(firstOpen)
	local left = H.newWidget
	H.newWidget = real
	ok(ran, "the screen opens under the wrapper: " .. tostring(kb))
	ok(left == costly, "the wrapper is put back after the measurement")
	ok(made > 100, "control: the wrapper was in while the world was built (" .. made .. ")")
	ok(math.abs(kb - plain) < 100, string.format("the same figure: %.0f KB, under the wrapper %.0f KB", plain, kb))
end)

for _, size in ipairs({ { 1920, 1080 }, { 1365, 768 }, { 1024, 640 } }) do
	test("speed: (wins 2) the Messages list's view cuts no row, as the old walk had it (" .. size[1] .. "x" .. size[2] .. ")", function()
		local w, c = Scenes.world(H, { drivers = 0, trips = 0 })
		local W = c.W
		W.UI.Toggle(true) w:advance(1)
		W.UI.SelectTab("Drive") w:advance(1)
		if W.UI.WindowWide then W.UI.WindowWide(false) end
		W.Driver.ShowScreen("messages") w:advance(1)
		local s = W.UI.drive.screens.messages
		ok(s and s.cards, "the Messages screen is up")
		local scroll = s.cards.scroll
		ok(#scroll:Rows() == #s.rows and scroll.clip:GetHeight() > 100, "the list rests on its rows")
		eq(cutRows(s), "", "no row is cut")
		-- and after going into a message and back to the list
		s.edit("price") w:advance(1)
		s.list() w:advance(1)
		eq(cutRows(s), "", "after an edit and back: no row is cut")
		eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
		T.clean(w)
	end)
end
