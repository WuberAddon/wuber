-- Settings pages from their data (UI.Settings.Rows, Mod.Page): every kind of row, what a click does, what the page does after it, and
-- the page in another width.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a small file with a page: what stands in `saved` is what it shows
local function toy()
	local M = { saved = { a = true, c = "two", s = 5, t = "hello" }, heard = {}, Acts = {} }
	function M.Data()
		local v = M.saved
		return { groups = {
			{ id = "top", rows = {
				{ id = "toy.a", kind = "switch", title = "First", sub = "Its line.", tip = "Its tooltip.", on = v.a, off = v.why,
					extra = { found = true, id = "toy.again", label = "Again", tip = "Once more.", act = "again", hidden = v.noExtra } },
				{ id = "toy.gone", kind = "switch", title = "Seldom", on = false, hidden = not v.seldom },
			} },
			{ id = "more", title = "More", rows = {
				{ id = "toy.c", kind = "choice", title = "Choice", value = v.c, choices = { { value = "one", label = "One" }, { value = "two", label = "Two" } } },
				{ id = "toy.s", kind = "slider", title = "Slider", big = true, unit = "a day", min = 1, max = 9, step = 1, value = v.s, format = function(x) return x .. " gold" end },
				{ id = "toy.t", kind = "field", title = "Field", sub = "Say it.", value = v.t, max = 20, extra = { id = "toy.reset", label = "Reset", act = "reset" } },
				{ id = "toy.b", kind = "button", title = "Button", label = "Do it", act = "doit", sure = "Sure?" },
				{ id = "toy.w", kind = "text", title = "Words", sub = "Only words.", note = v.note, mark = v.mark },
				{ id = "toy.own", kind = "own", title = "Own" },
			} },
		} }
	end
	function M.Acts.set(a)
		M.heard[#M.heard + 1] = a
		if a.value == "bad" then return false, "refused", "Not that word." end
		local key = a.id:match("%.(.+)$")
		if a.on ~= nil then M.saved[key] = a.on else M.saved[key] = a.value end
	end
	function M.Acts.again() M.heard[#M.heard + 1] = "again" end
	function M.Acts.reset() M.saved.t = "hello" end
	function M.Acts.doit(a) M.heard[#M.heard + 1] = a.id end
	return M
end

local function open()
	local w = T.newWorld()
	local c = T.rider(w)
	T.settle(w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("riding")
	w:advance(1)
	local Rows, st, M = c.W.Mod("UI.Settings.Rows"), c.W.UI.settings, toy()
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(360, 400)
	f:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 20, -20)
	f:SetFrameStrata("TOOLTIP")
	local owned = {}
	local p = Rows.Page(f, M, nil, { own = function(r)
		local part = c.env.CreateFrame("Frame", nil, r)
		function part.Fit(self, width) owned.w = width self:SetSize(width, 77) return 77 end
		return part
	end })
	return w, c, p, M, st, Rows, owned
end

test("setrows toolkit: every kind of row is drawn from the data, with its control under its name", function()
	local w, c, p, M, st, _, owned = open()
	eq(st.controls["toy.a"].on, true, "the switch stands as the data says")
	ok(st.controls["toy.a"]:GetParent() == p.rows["toy.a"] and st.controls["toy.a"].row == p.rows["toy.a"], "and is the row's")
	eq(st.controls["toy.c"].value, "two", "the choice")
	eq(st.controls["toy.s"].value, 5, "the slider")
	eq(st.controls["toy.s"].big:GetText(), "5 gold", "its value, big")
	eq(st.controls["toy.t"]:Text(), "hello", "the field")
	eq(st.controls["toy.b"].label:GetText(), "Do it", "the button")
	eq(p.rows["toy.w"].sub:GetText(), "Only words.", "the words")
	ok(owned.w and owned.w > 200, "the file's own part got the width of the row")
	ok(p.rows["toy.own"]:GetHeight() > 77, "and the row its height")
	eq(p.rows["toy.gone"], nil, "a hidden row is made when it first shows")
	-- nothing of a row lies on the next one, and the page is as tall as all of it
	local last
	for _, box in ipairs(p.order) do
		if last then ok(last - box:GetTop() >= 24, "air between two cards") end
		for _, r in ipairs(box.rows) do
			if r:IsShown() and r.part and r.part.GetBottom then
				ok(r.part:GetTop() <= r.title:GetBottom() + 0.5, r.id .. ": the control is under the name")
				ok(r.part:GetBottom() >= r:GetBottom() - 0.5, r.id .. ": and inside the row")
			end
		end
		last = box:GetBottom()
	end
	ok(p.frame.baseH >= p.frame:GetTop() - last, "the page is tall enough")
	eq(p:RowTop("toy.c"), p.boxes.more.topY, "where a row begins")
	T.clean(w)
end)

test("setrows toolkit: a click is one act, and the page shows what is saved after it", function()
	local w, c, p, M, st = open()
	c:clickOn(st.controls["toy.a"])
	eq(M.saved.a, false, "off") eq(#M.heard, 1, "one act")
	c:clickOn(st.controls["toy.c"].buttons[1])
	eq(M.saved.c, "one") eq(#M.heard, 2)
	st.controls["toy.s"]:SetValue(7)
	w:advance(1)
	eq(M.saved.s, 7) eq(st.controls["toy.s"].big:GetText(), "7 gold")
	c:clickOn(st.controls["toy.again"])
	eq(M.heard[#M.heard], "again", "the small button of a row has its own act")
	-- a button with a question asks first
	local n = #M.heard
	c:clickOn(st.controls["toy.b"])
	eq(#M.heard, n, "the first click asks")
	eq(st.controls["toy.b"].label:GetText(), "Sure?")
	c:clickOn(st.controls["toy.b"])
	eq(#M.heard, n, "a double click does not say yes")
	w:advance(0.5)
	c:clickOn(st.controls["toy.b"])
	eq(M.heard[#M.heard], "toy.b", "the second does it")
	-- saved somewhere else: the page follows
	M.saved.a, M.saved.c, M.saved.s, M.saved.t = true, "two", 3, "other"
	c.W.Mod("UI.Settings.Rows").SyncPages()
	eq(st.controls["toy.a"].on, true) eq(st.controls["toy.c"].value, "two") eq(st.controls["toy.s"].value, 3) eq(st.controls["toy.t"]:Text(), "other")
	eq(#M.heard, n + 1, "and nobody was told")
	-- the older callers' way
	st.controls["toy.a"].put(false)
	eq(M.saved.a, false) eq(st.controls["toy.a"].get(), false)
	T.clean(w)
end)

test("setrows toolkit: a refused value goes back and the row says why until it goes well", function()
	local w, c, p, M, st = open()
	local f = st.controls["toy.t"]
	local function typed(text)
		f.edit:GetScript("OnEditFocusGained")(f.edit)
		f.edit:SetText(text)
		f.edit:GetScript("OnEditFocusLost")(f.edit)
	end
	typed("bad")
	eq(M.saved.t, "hello", "not saved")
	eq(f:Text(), "hello", "the box shows what is saved")
	eq(p.rows["toy.t"].sub:GetText(), "Not that word.", "the reason in the row")
	typed("good")
	eq(M.saved.t, "good")
	eq(p.rows["toy.t"].sub:GetText(), "Say it.", "its own line again")
	-- what is being typed is never taken away
	f.edit:GetScript("OnEditFocusGained")(f.edit)
	f.edit:SetText("half a wo")
	p:Sync()
	eq(f:Text(), "half a wo", "a redraw leaves the box alone while it has the keyboard")
	c:clickOn(st.controls["toy.reset"])
	eq(M.saved.t, "hello", "Reset")
	T.clean(w)
end)

test("setrows toolkit: rows come and go, and the page is as tall as what stands", function()
	local w, c, p, M, st = open()
	local tall, at = p.frame.baseH, p:RowTop("toy.c")
	M.saved.seldom = true
	p:Sync()
	ok(p.rows["toy.gone"]:IsShown() and p.frame.baseH > tall and p:RowTop("toy.c") > at, "a row more")
	M.saved.seldom, M.saved.noExtra = nil, true
	p:Sync()
	ok(not st.controls["toy.again"]:IsShown() and p.frame.baseH < tall, "without the small button the row is lower")
	M.saved.note, M.saved.mark = nil, "Gold words"
	p:Sync()
	eq(p.rows["toy.w"].markLine:GetText(), "Gold words")
	M.saved.why = "Not in a fight"
	p:Sync()
	c:clickOn(st.controls["toy.a"])
	eq(M.saved.a, true, "a switch that is off can't be turned")
	T.clean(w)
end)

test("setrows toolkit: a redraw nobody sees lays out only the cards with something new, and the page is right when it shows", function()
	local w, _, p, M = open()
	p.frame:Hide()
	local laid = {}
	for id, box in pairs(p.boxes) do
		local real = box.LayoutNow
		box.LayoutNow = function(...) laid[id] = (laid[id] or 0) + 1 return real(...) end
	end
	local function redraw(what, change, top, more)
		laid = {}
		change(M.saved)
		p:Sync()
		eq((laid.top or 0) > 0, top, what .. ": the first card is laid out")
		eq((laid.more or 0) > 0, more, what .. ": the second card is laid out")
		-- what stands now is what a page laid out from nothing has
		local h, at = p.frame.baseH, p:RowTop("toy.t")
		p:Fit(p.width)
		eq(p.frame.baseH, h, what .. ": the page's height") eq(p:RowTop("toy.t"), at, what .. ": where a row stands")
	end
	redraw("nothing new", function() end, false, false)
	redraw("another value", function(v) v.a, v.s = false, 7 end, false, false)
	redraw("a row more", function(v) v.seldom = true end, true, false)
	redraw("a row less", function(v) v.seldom = nil end, true, false)
	redraw("no small button", function(v) v.noExtra = true end, true, false)
	redraw("a note under a row", function(v) v.note = "A quiet line." end, false, true)
	local data = M.Data
	M.Data = function() local d = data() table.remove(d.groups[2].rows, 1) return d end
	redraw("a row the data has no more", function() end, false, true)
	laid = {}
	p.frame:Show()
	p:Sync()
	ok(laid.top and laid.more, "a page that shows is laid out whole")
	T.clean(w)
end)

test("setrows toolkit: another width, wider and narrower, and nothing hangs over", function()
	local w, c, p, M, st, Rows, owned = open()
	for _, width in ipairs({ 460, 300, 360 }) do
		local h = p:Fit(width)
		eq(h, p.frame.baseH, "its height at " .. width)
		eq(owned.w, width - 32 - p.rows["toy.own"].textX - c.W.Theme.ROW.pad, "the file's own part follows")
		for id, r in pairs(p.rows) do
			if r:IsShown() then
				for _, x in ipairs({ r.part or r, r.switch or r, r.button or r, r.extra or r, r.title, r.sub }) do
					ok(not H.visible(x) or x:GetRight() <= r:GetRight() + 0.5, id .. " stays in its card at " .. width)
				end
				ok(math.abs(r:GetWidth() - (width - 32)) < 0.01, "the row is as wide as the page allows")
			end
		end
	end
	T.clean(w)
end)

test("setrows toolkit: the search knows the rows, by name, line, tooltip and small button", function()
	local w, _, p, _, st = open()
	local seen = {}
	for _, rec in ipairs(st.index) do seen[rec.label] = rec end
	eq(seen.First and seen.First.frame, p.rows["toy.a"]) eq(seen.First.desc, "Its line.") eq(seen.First.tip, "Its tooltip.")
	eq(seen.Again and seen.Again.frame, p.rows["toy.a"], "the small button leads to its row")
	eq(seen.Reset, nil, "one with no name of its own is not in the search")
	T.clean(w)
end)
