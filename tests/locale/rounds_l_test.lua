-- Layout fixes from the language rounds (deDE ruRU frFR ptBR esES esMX), group L: where a longer translation
-- wraps or grows, what sits under or beside it moves with it. Each test makes a client in another language (the real
-- pack, the saved test switch on) and checks the layout follows the text; an English client keeps its old numbers.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in the given language (nil: English)
local function client(w, name, class, loc, extra)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	for k, v in pairs(extra or {}) do opts[k] = v end
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return c
end

-- the vertical offset of a widget's first anchor
local function offsetY(f) return (select(5, f:GetPoint(1))) end

---------------------------------------------------------------------------
-- 1. Confirm: a headline wrapped to two lines pushes the sheet's blocks down by a whole line
---------------------------------------------------------------------------
local function confirmProbe(loc, place)
	local w = T.newWorld()
	local c = client(w, T.TESTCHAR, "MAGE", loc)
	local W = c.W
	local UI, K = W.UI, W.Mod("UI.Kit")
	UI.Toggle(true)
	w:advance(3)
	local key = "Mia Runner-Test"
	W.drivers = W.drivers or {}
	W.drivers[key] = { name = "Mia Runner", key = key, dest = place or "Undercity", price = 5000, state = "open", team = 3, service = "Mia's Rides", heard = c.env.GetTime() }
	UI.Show("confirm", key)
	w:advance(1)
	local s = K.ui.screens.confirm
	-- (3.0.0: the headline is the title in the page's column, and the first block under it is the driver)
	local hl, H = s.title, T.H
	local px = hl.wuberPx or 22
	local lines = math.floor(hl:GetStringHeight() / W.Theme.DrawnSize(px) + 0.5)
	local title, card = H.rect(hl), H.rect(s.card)
	local out = { text = plain(hl:GetText()), wrapped = lines > 1, blockTop = card.b + card.h, bottom = title.b + title.h - hl:GetStringHeight(), whole = not hl:IsTruncated() }
	T.clean(w)
	return out
end

test("rounds l 1: the Confirm sheet's first block starts under a headline wrapped to two lines", function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, function() -- (the words wrap as in the game)
	local en = confirmProbe(nil)
	eq(en.text, "Summon to Undercity", "English: the headline")
	eq(en.wrapped, false, "English: one line")
	ok(en.blockTop <= en.bottom + 0.5, "English: the first block (the driver) starts under it")
	for _, loc in ipairs({ "deDE", "frFR" }) do
		local p = confirmProbe(loc, "Stranglethorn Vale") -- (Undercity fits on one line now)
		eq(p.wrapped, true, loc .. ": the headline wraps (" .. p.text .. ")")
		ok(p.whole and p.blockTop <= p.bottom + 0.5, loc .. ": the first block (" .. p.blockTop .. ") starts under the headline's second line (" .. p.bottom .. ")")
	end
end) end)

---------------------------------------------------------------------------
-- 2. the ride's five steps (3.0.0: short marks, their words are in the tooltip) and the big words over them
---------------------------------------------------------------------------
local function stepsProbe(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc)
	local W = r.W
	W.ride = { id = "r6", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	local s = W.UI.state.screens.found
	ok(s and #s.steps == 5, "the five steps are built")
	local out = { marks = {}, at = s.data.at, words = s.data.steps }
	for i, m in ipairs(s.steps) do out.marks[i] = { l = m:GetLeft(), r = m:GetRight() } end
	local win = W.UI.state.win
	out.l, out.r = win:GetLeft(), win:GetRight()
	for _, fs in ipairs({ s.title, s.sub }) do
		ok(fs:GetLeft() >= out.l and fs:GetRight() <= out.r, tostring(loc) .. ": inside the window: " .. plain(fs:GetText()))
		ok(not fs:IsTruncated(), tostring(loc) .. ": whole: " .. plain(fs:GetText()))
	end
	T.clean(w)
	return out
end

test("rounds l 2: the ride's steps are five marks with a gap between them inside the window, and their words are in the player's language", function()
	local en = stepsProbe(nil)
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local p = loc == "enUS" and en or stepsProbe(loc)
		eq(#p.words, 5, loc .. ": five words for the tooltip")
		ok(p.marks[1].l >= p.l + 3 and p.marks[5].r <= p.r - 3, loc .. ": inside the window")
		for n = 2, 5 do ok(p.marks[n].l - p.marks[n - 1].r >= 3, loc .. ": marks " .. (n - 1) .. " and " .. n .. " keep a gap") end
		if loc ~= "enUS" then ok(p.words[p.at] ~= en.words[en.at], loc .. ": translated: " .. tostring(p.words[p.at])) end
	end
end)

---------------------------------------------------------------------------
-- 3. Trips: a medal's name is never cut (it wraps, or the grid takes fewer columns)
---------------------------------------------------------------------------
local function medalsProbe(loc, narrow)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, { screenW = 1365, screenH = 768 })
	local W = r.W
	if W.SetAdvanced then W.SetAdvanced(true) end
	W.db.fold = { v = 1, pages = {}, narrow = narrow }
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(1)
	local tr = W.Mod("UI.Rider.Trips").view()
	local out = { wide = tr.wide or false, cols = 0, cells = {} }
	for _, c in ipairs(tr.cells) do
		if c.m and c:IsShown() then -- (3.0.0: two rows of them in the narrow page)
			local words = 0
			for word in plain(c.name:GetText()):gmatch("%S+") do
				words = math.max(words, W.Theme.MeasureText(word, "caption", "medium") * 1.06)
			end
			out.cells[#out.cells + 1] = { text = plain(c.name:GetText()), word = words, room = c.name:GetWidth(), x = c:GetLeft() / H.effScale(c), w = c:GetWidth() }
			if math.abs(c:GetTop() - tr.cells[1]:GetTop()) < 0.5 then out.cols = out.cols + 1 end
		end
	end
	T.clean(w)
	return out
end

test("rounds l 3: a milestone's name is never cut in another language, folded and unfolded; English keeps its grid", function()
	for _, narrow in ipairs({ true, false }) do
		local en = medalsProbe(nil, narrow)
		local tag = narrow and "folded" or "unfolded"
		eq(en.wide, not narrow, "English " .. tag .. ": the page")
		-- (2.6.0, text fit group 6) English goes through the same rule: the columns the longest word allows (never fewer than two)
		ok((en.cols or 0) >= 2 and (en.cols or 0) <= (narrow and 4 or 3) + 1, "English " .. tag .. ": the columns (" .. tostring(en.cols) .. ")")
		for _, c in ipairs(en.cells) do
			ok(c.word <= c.room, "English " .. tag .. ": the longest word of " .. c.text .. " (" .. math.floor(c.word) .. ") fits its name's width (" .. c.room .. ")")
			ok(c.room <= c.w + 0.5, "English " .. tag .. ": a name stays in its cell (" .. c.text .. ")")
		end
		for _, loc in ipairs({ "deDE", "esES", "ruRU" }) do
			local p = medalsProbe(loc, narrow)
			ok(#p.cells > 0, loc .. " " .. tag .. ": the medals show")
			for i, c in ipairs(p.cells) do
				ok(c.word <= c.room, loc .. " " .. tag .. ": the longest word of " .. c.text .. " (" .. math.floor(c.word) .. ") fits its name's width (" .. c.room .. ")")
				local nx = p.cells[i + 1]
				if nx and nx.x > c.x then ok(nx.x - c.x >= c.w, loc .. " " .. tag .. ": " .. c.text .. " and the next medal do not overlap") end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- 4. Wrapped, unfolded: the month list's heading stays clear of the fold button
---------------------------------------------------------------------------
local function summaryProbe(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, { screenW = 1920, screenH = 1080 })
	local W, env = r.W, r.env
	local realDate = env.date
	env.date = function(fmt, t)
		if fmt == "*t" and t == nil then return { year = 2026, month = 12, day = 3, hour = 12, min = 0, sec = 0, wday = 5 } end
		return realDate(fmt, t)
	end
	local nov = os.time({ year = 2026, month = 11, day = 10, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, 6 do W.db.rides[i] = { at = nov + i * 3600, dest = "Ratchet", driver = "Mia Runner", driverKey = "mia runner", price = 5000, saved = 600 } end
	W.RebuildTotals()
	r.wide = true
	W.db.fold = nil
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Fold.Apply()
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(1)
	local WR = W.Mod("UI.Rider.Wrapped")
	ok(WR.Open(2026, 11), "the story opens")
	w:advance(1)
	local sum = WR.Summary()
	ok(sum and sum:IsShown(), "the month list shows unfolded")
	local fold = W.Mod("UI.Kit").ui.phone.fold
	ok(fold and fold:IsShown(), "the fold button shows")
	local head = sum.head
	local text = plain(head:GetText())
	local px = head.wuberPx or 17
	local right = head.wuberWrapped and head:GetRight() or (head:GetLeft() + W.Theme.MeasureText(text, px, "bold") * 1.06)
	-- (3.0.0) the heading stands in the list's own card, under the header row: measured on the screen
	local out = { text = text, room = head:GetWidth(), right = right, cardRight = sum.card:GetRight(), wrapped = head.wuberWrapped or false,
		foldBottom = fold:GetBottom(), headTop = head:GetTop(), headBottom = head:GetTop() - W.Theme.TextHeight(head), rowTop = sum.rows[1]:GetTop() }
	T.clean(w)
	return out
end

test("rounds l 4: the unfolded Wrapped list's heading stays clear of the fold button and its rows start under it", function()
	local en = summaryProbe(nil)
	eq(en.text, "Your November in short", "English: the heading")
	eq(en.wrapped, false, "English: one line")
	for _, x in ipairs({ en, summaryProbe("deDE"), summaryProbe("ruRU") }) do
		ok(x.headTop <= x.foldBottom - 4, x.text .. ": under the fold button (" .. x.headTop .. ", " .. x.foldBottom .. ")")
		ok(x.right <= x.cardRight - 4, x.text .. ": ends inside its card (" .. x.right .. ", " .. x.cardRight .. ")")
		ok(x.rowTop <= x.headBottom - 4, x.text .. ": the rows (" .. x.rowTop .. ") start under the heading (" .. x.headBottom .. ")")
	end
end)

---------------------------------------------------------------------------
-- 6. Home: the list starts under its heading and the line under that, however long they are ("Conductores conectados")
---------------------------------------------------------------------------
local function homeProbe(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, { screenW = 1920, screenH = 1080 })
	local W = r.W
	if W.SetAdvanced then W.SetAdvanced(true) end
	W.drivers = W.drivers or {}
	local names = { "Mia Runner", "Dan Porter", "Eve Gates", "Gus Wheel" }
	for i, n in ipairs(names) do
		local key = n .. "-Test"
		W.drivers[key] = { name = n, key = key, dest = "Undercity", price = 5000, state = i < 4 and "open" or "busy", team = 3, service = n .. "'s Rides", heard = r.env.GetTime() }
	end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	w:advance(1)
	W.UI.Refresh(true)
	w:advance(1)
	local s = W.Mod("UI.Kit").ui.screens.home
	local h = s.header
	-- the top of the highest thing shown in the list (the list bar, a card), and the foot of the page's heading, from the page's top
	local top = s.frame:GetTop()
	local first
	for _, c in ipairs({ s.content:GetChildren() }) do
		if c:IsShown() and c:GetTop() then
			local y = top - c:GetTop()
			if not first or y < first then first = y end
		end
	end
	local foot = 0
	for _, words in ipairs({ h, s.count }) do if H.visible(words) then foot = math.max(foot, top - words:GetBottom()) end end
	local out = { text = plain(h:GetText()), count = plain(s.count:GetText()), headBottom = foot, listStart = first,
		whole = H.truncation(h) == nil and H.truncation(s.count) == nil }
	T.clean(w)
	return out
end

test("rounds l 6: the Home list starts under its heading, and the heading says its words whole (English, Spanish)", function()
	local en = homeProbe(nil)
	eq(en.text, "Drivers online", "English: the heading")
	ok(en.whole, "English: whole")
	ok(en.listStart >= en.headBottom, "English: the list (" .. en.listStart .. ") starts under the heading (" .. en.headBottom .. ")")
	local es = homeProbe("esES")
	eq(es.text, "Conductores conectados", "Spanish: the heading")
	ok(es.whole, "Spanish: whole (" .. es.text .. " / " .. es.count .. ")")
	ok(es.listStart >= es.headBottom, "Spanish: the list (" .. es.listStart .. ") starts under the heading (" .. es.headBottom .. ")")
end)

---------------------------------------------------------------------------
-- 7. Help: a title that needs three lines beside the window's buttons gets them, and the cards start under it
---------------------------------------------------------------------------
local function helpProbe(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, { screenW = 1920, screenH = 1080 })
	local W = r.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.UI.Toggle(true)
	w:advance(1)
	ok(W.UI.OpenHelp("home"), "Help opens")
	w:advance(1)
	local help = W.Mod("UI.Settings.Rows").st.help
	local title = help.title
	local text = plain(title:GetText())
	local room = title:GetRight() - title:GetLeft()
	local need = W.Theme.ParaLines(text, "heading", "bold", room)
	local lines = math.min(need, title.wuberMaxLines or 1)
	local out = { text = text, need = need, max = title.wuberMaxLines, room = room,
		titleTop = help.panel:GetTop() - title:GetTop(),
		titleBottom = (help.panel:GetTop() - title:GetTop()) + lines * W.Theme.DrawnSize("heading") + (lines - 1) * W.Theme.Spacing("heading"),
		clipTop = math.floor(help.panel:GetTop() - help.clip:GetTop() + 0.5) }
	T.clean(w)
	return out
end

test("rounds l 7: the folded Help title takes the lines it needs and the cards start under it", function()
	local en = helpProbe(nil)
	eq(en.text, "How Wuber finds drivers", "English: the title")
	eq(en.max, 2, "English: two lines at most, as before")
	eq(en.clipTop, 52, "English: the cards start at 52, 4 under a title of two lines") -- (48 before 3.0.0: they touched)
	for _, loc in ipairs({ "esES", "frFR" }) do
		local p = helpProbe(loc)
		ok(p.need > 2, loc .. ": the title needs more than two lines in its room (" .. p.text .. ", " .. p.need .. ")")
		ok((p.max or 1) >= p.need, loc .. ": the title may take them (" .. tostring(p.max) .. ")")
		ok(p.titleTop >= 4, loc .. ": the title starts inside the page (" .. p.titleTop .. ")")
		ok(p.clipTop >= p.titleBottom + 4, loc .. ": the cards (" .. p.clipTop .. ") start under the title (" .. p.titleBottom .. ")")
	end
end)

---------------------------------------------------------------------------
-- 8. Check my game: the lines start under the result's head when it takes three lines
---------------------------------------------------------------------------
local function checkProbe(loc)
	local w = T.newWorld()
	local r = client(w, "Lockale", "WARLOCK", loc)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.OpenSettings()
	w:advance(1)
	-- a driver line that needs a look (the head then says "... see your Drive tab.")
	W.Drive.Readiness = function() return { { text = "Soul shards", ok = false } } end
	W.Drive.Role = function() return "driver" end
	W.SelfTest = function() local t = {} for i = 1, 14 do t[i] = { name = "Check " .. i, ok = true } end return t end
	W.Mod("UI.Settings.Rows").runCheck()
	local res = W.UI.settings.results
	local head = res.head
	local text = plain(head:GetText())
	local n = W.Theme.ParaLines(text, "body", "bold", head:GetWidth())
	local first = res.lines[1]
	local out = { text = text, lines = n, headBottom = 14 + n * W.Theme.DrawnSize("body") + (n - 1) * W.Theme.Spacing("body"),
		firstTop = -select(5, first:GetPoint(1)) }
	T.clean(w)
	return out
end

test("rounds l 8: Check my game's lines start under a head that takes three lines", function()
	local en = checkProbe(nil)
	ok(en.text:find("driver line needs a look", 1, true), "English: the head names the driver line (" .. en.text .. ")")
	eq(en.lines, 2, "English: the head takes two lines (3.0.0: it is as large as a row's title)")
	ok(en.firstTop >= en.headBottom + 4 and en.firstTop <= en.headBottom + 16, "English: the first line (" .. en.firstTop .. ") right under them (" .. en.headBottom .. ")")
	for _, loc in ipairs({ "frFR", "esES" }) do
		local p = checkProbe(loc)
		ok(p.lines >= 3, loc .. ": the head takes three lines (" .. p.text .. ")")
		ok(p.firstTop >= p.headBottom + 4, loc .. ": the first line (" .. p.firstTop .. ") starts under the head (" .. p.headBottom .. ")")
	end
end)
