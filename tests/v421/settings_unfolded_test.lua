-- (4.2.1) Settings in the unfolded window opens as fast as in the folded one.
-- Unfolded, every opening played one of the game's animations on the whole page (the game walks every text under a frame for
-- that: Theme/Anim.lua, the window's own opening), a moment later every text under the page was set again and every row laid
-- out again, and each closing and opening gave every page the folded width and the unfolded one back. Now the page is there
-- at once, as it is gone at once, and closed it keeps its unfolded layout until it is opened in a folded window.
--   1. The cost: no animation on the page, no text set again after it, an opening that costs what the folded one costs, and
--      nothing laid out between a closing and the next opening.
--   2. Nothing is stale for it. After everything the layout depends on (the font arriving, another text size, another window
--      height, fold and unfold, Advanced mode, a look, a theme, rows that come and go, a refusal's line, a page that waits for
--      its width, another language, the first opening, a fight) a full layout made from nothing changes no height, no cut
--      word, no card's place and no scroll range.
--   3. Closed unfolded and opened in a window that is folded by then, Settings (a section, its home, a search) and Help on its
--      own stand and move as in a window that was never unfolded; opened again unfolded, its section starts from the top.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")
local S = H.state

-- a Warlock with the window open. unfolded: the window is wide wherever it has room; else always narrow
local function world(unfolded, opts)
	opts = opts or {}
	local w = Fit.freshWorld()
	if opts.before then opts.before(w) end
	local r = T.driver(w, T.ANA, { locale = opts.locale, languageOn = opts.locale ~= nil })
	w:advance(15)
	r.W.db.coach, r.W.db.advanced = true, true
	r.W.db.fold = opts.fold or { v = 1, pages = {}, narrow = not unfolded }
	r.W.UI.Toggle(true)
	w:advance(3)
	local st = r.W.UI.settings
	ok(st.panel and #st.made > 6, "setup: Settings is made")
	return w, r, r.W.UI, st
end
local function rows(r) return r.W.Mod("UI.Settings.Rows") end
local function panel(r) return r.W.Mod("UI.Settings.Panel") end
local function unfoldedNow(r, st) return st.wide == true and r.W.UI.Fold.IsUnfolded() and st.nav ~= nil and st.nav:IsShown() end

-- how often the game is asked each of these while fn runs (every font string of the fake game)
local function asked(names, fn)
	local cls, was, n = H.classes.FontString, {}, {}
	for _, name in ipairs(names) do
		was[name], n[name] = cls[name], 0
		cls[name] = function(self, ...)
			n[name] = n[name] + 1
			return was[name](self, ...)
		end
	end
	local good, err = pcall(fn)
	for _, name in ipairs(names) do cls[name] = was[name] end
	if not good then error(err, 0) end
	return n
end

-- the animations of the game's that play on a frame now
local function playing(frame)
	local n = 0
	for _, g in ipairs({ frame:GetAnimationGroups() }) do if g:IsPlaying() then n = n + 1 end end
	return n
end

-- how often a card is laid out (its rows measured and placed), for every page
local function layouts(st)
	local laid = { n = 0 }
	for _, p in ipairs(st.made) do
		for _, box in pairs(p.boxes) do
			local was = box.LayoutNow
			box.LayoutNow = function(self)
				laid.n = laid.n + 1
				return was(self)
			end
		end
	end
	return laid
end

local function num(v) return type(v) == "number" and ("%.2f"):format(v) or tostring(v) end
-- How Settings stands: the pane, the scroll range, and of the section on show every card's place and every row's height and whether
-- its words are cut.
local function look(r, own)
	local st = r.W.UI.settings
	local out = {}
	local function put(k, v) out[#out + 1] = k .. " = " .. num(v) end
	put("unfolded", st.wide == true)
	put("list", st.nav ~= nil and st.nav:IsShown())
	put("section", st.sec)
	put("pane", num(st.clip:GetWidth()) .. " x " .. num(st.clip:GetHeight()))
	-- what stands over and beside the rows
	local f = st.find or {}
	local function stands(x) return x and x:IsShown() and (num(x:GetWidth()) .. " x " .. num(x:GetHeight())) or "hidden" end
	put("view", st.view)
	put("rows", st.clip:IsShown())
	put("title", st.title:GetText())
	put("section's name", st.paneTitle:IsShown() and st.paneTitle:GetText() or "hidden")
	put("hint", stands(st.hint))
	put("search box", stands(f.box))
	put("home", stands(f.home))
	put("matches", stands(f.results))
	-- (own: without where the section stands among the others, which moves while those still wait for their width)
	if not own then
		put("content", num(st.content:GetWidth()) .. " x " .. num(st.contentH))
		put("range", num(st.scrollMin) .. " to " .. num(st.scrollMax))
		put("scrolled", st.scroll)
	end
	for i, p in ipairs(st.made) do
		if p.frame.page == st.sec then
			local name = i .. " " .. tostring(p.arg)
			put(name, num(p.width) .. " x " .. num(p.height) .. (p.frame:IsShown() and "" or " hidden") .. (p.waits and " waits" or ""))
			if not own then put(name .. " top", st.frameTop and st.frameTop[p.frame]) end
			for _, box in ipairs(p.order) do
				local card = name .. " " .. tostring(box.id)
				put(card, num(box.topY) .. " " .. num(box:GetHeight()) .. (box:IsShown() and "" or " hidden"))
				for j, row in ipairs(box.rows) do
					if not row.off then
						put(card .. " row " .. j, num(row:GetHeight()) .. " title " .. num(row.title:GetHeight()) .. (row.title:IsTruncated() and " CUT" or "")
							.. " sub " .. num(row.sub:GetHeight()) .. ((row.subText or "") ~= "" and row.sub:IsTruncated() and " CUT" or ""))
					end
				end
			end
		end
	end
	return out
end
local function same(a, b, what)
	local diff = {}
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] and #diff < 6 then diff[#diff + 1] = tostring(a[i]) .. "  ~=  " .. tostring(b[i]) end
	end
	eq(table.concat(diff, "\n"), "", what)
end
-- everything set and laid out again from nothing: every text, every row's words, every page at its width, the chain of pages, the view
local function anew(r)
	r.W.Theme.RefreshText()
	r.W.UI.UpdateSettings()
	panel(r).fitDue()
	rows(r).Refit()
	r.W.UI.LayoutSettings()
end
-- nothing is stale: a layout made from nothing leaves Settings as it stands
local function fresh(r, what, own)
	local st = r.W.UI.settings
	-- (it is laid out for the window as that stands: the list beside the rows only in the unfolded one)
	local wide = r.W.UI.Fold.IsUnfolded() == true
	eq(st.wide == true, wide, what .. ": Settings is laid out " .. (wide and "unfolded" or "folded") .. ", as the window is")
	eq(st.nav ~= nil and st.nav:IsShown() and true or false, wide, what .. ": the list of sections shows only unfolded")
	eq(st.clip:GetWidth() > 400, wide, what .. ": the rows' pane is as wide as that needs (" .. st.clip:GetWidth() .. ")")
	local a = look(r, own)
	ok(#a > 12, what .. ": the section on show has rows (" .. #a .. " lines)")
	anew(r)
	same(a, look(r, own), what .. ": a full layout from nothing changes nothing")
end
local function shownRows(st)
	local n = 0
	for _, p in ipairs(st.made) do
		if p.frame.page == st.sec then
			for _, box in ipairs(p.order) do
				for _, row in ipairs(box.rows) do if not row.off then n = n + 1 end end
			end
		end
	end
	return n
end

---------------------------------------------------------------------------
-- 1. The cost
---------------------------------------------------------------------------

test("settings unfolded: the page is there at once and gone at once: no animation of the game's on it, no text set again after it", function()
	local w, r, UI, st = world(true)
	local Th = r.W.Theme
	local again, under = 0, Th.RefreshTextUnder
	Th.RefreshTextUnder = function(frame, ...)
		if frame == st.panel then again = again + 1 end
		return under(frame, ...)
	end
	for turn = 1, 2 do
		UI.OpenSettings("driving")
		ok(unfoldedNow(r, st), "setup: Settings is unfolded (opening " .. turn .. ")")
		ok(st.panel:IsShown() and st.panel:IsVisible(), "the page is shown")
		eq(st.panel:GetAlpha(), 1, "and solid at once")
		eq(playing(st.panel), 0, "no animation plays on the page")
		eq(select(4, st.panel:GetPoint(1)), 0, "it stands in its place")
		w:advance(1)
		eq(again, 0, "no text under the page is set again after it opened")
		eq(playing(st.panel), 0, "and none a second later")
		UI.CloseSettings()
		ok(not st.panel:IsShown(), "closed, it is gone at once")
		eq(playing(st.panel), 0, "with no animation left on it")
		eq(st.panel:GetAlpha(), 1, "and no alpha left behind")
		w:advance(1)
		eq(again, 0, "no text under it is set again after it closed")
	end
	-- opened again while it is open (a link to another section): still there, nothing plays
	UI.OpenSettings("driving")
	w:advance(1)
	UI.OpenSettings("sound")
	ok(st.panel:IsShown() and st.sec == "sound", "another section, the page stays")
	eq(playing(st.panel), 0, "nothing plays for it")
	Th.RefreshTextUnder = under
	T.clean(w)
end)

test("settings unfolded: with the window closed it comes with the window: shown, solid, no animation of its own", function()
	for _, unfolded in ipairs({ true, false }) do
		local w, r, UI, st = world(unfolded)
		local win = UI.state.win
		UI.Toggle(false)
		w:advance(1)
		ok(not win:IsShown(), "setup: the window is closed")
		UI.OpenSettings("driving")
		ok(win:IsShown() and st.panel:IsShown(), "the window and the page are shown")
		eq(st.panel:GetAlpha(), 1, "the page is solid")
		eq(playing(st.panel), 0, "no animation plays on the page")
		w:advance(2)
		eq(unfoldedNow(r, st) or false, unfolded, "the window is " .. (unfolded and "unfolded" or "folded"))
		ok(st.panel:IsVisible(), "the page is on the screen")
		fresh(r, "opened with the window")
		T.clean(w)
	end
end)

-- What one opening costs, and the two seconds after it: addon instructions and widget calls (tests/lib/runmeter.lua), how often the
-- game is asked whether a paragraph is cut, and how often a text gets its font again.
-- stays: Settings is open already; else it was closed two seconds before.
local function openingCost(unfolded, stays)
	local M = dofile(T.dir .. "/lib/runmeter.lua")(H)
	local w, r, UI, st = world(unfolded)
	UI.OpenSettings("driving")
	w:advance(3)
	eq(unfoldedNow(r, st) or false, unfolded, "setup: " .. (unfolded and "unfolded" or "folded"))
	if not stays then
		UI.CloseSettings()
		w:advance(2)
		ok(not UI.SettingsShown(), "setup: closed")
	end
	local call, later
	local n = asked({ "IsTruncated", "SetFont" }, function()
		local sess = M.open(r)
		call = sess:run("Settings opens", function() UI.OpenSettings("driving") end)
		later = sess:run("the two seconds after", function() w:advance(2) end)
		sess:close()
	end)
	eq(unfoldedNow(r, st) or false, unfolded, "it opened " .. (unfolded and "unfolded" or "folded"))
	T.clean(w)
	return { call = call.cost, all = call.cost + later.cost, ops = call.ops, api = call.api, opsAll = call.ops + later.ops, apiAll = call.api + later.api,
		cut = n.IsTruncated, fonts = n.SetFont }
end
local function costLine(what, narrow, wide)
	local function one(c)
		return ("%d instructions and %d widget calls, with the two seconds after it %d and %d, %d paragraphs fitted, %d fonts set"):format(
			c.ops, c.api, c.opsAll, c.apiAll, c.cut, c.fonts)
	end
	print("settings unfolded: " .. what .. ", folded: " .. one(narrow))
	print("settings unfolded: " .. what .. ", unfolded: " .. one(wide))
end

test("settings unfolded: opened again after it was closed, it costs about what the folded one costs", function()
	local narrow, wide = openingCost(false), openingCost(true)
	costLine("opened again", narrow, wide)
	ok(narrow.call > 500, "control: the folded opening is real work (" .. narrow.call .. ")")
	ok(wide.call <= narrow.call * 2, ("unfolded the opening costs %.0f, at most twice the folded one's %.0f"):format(wide.call, narrow.call))
	ok(wide.all <= narrow.all * 2, ("with the two seconds after it %.0f, at most twice the folded one's %.0f"):format(wide.all, narrow.all))
	ok(wide.fonts <= narrow.fonts + 100, ("unfolded %d texts get their font again, folded %d"):format(wide.fonts, narrow.fonts))
end)

test("settings unfolded: opened again while it is open, it costs about what the folded one costs", function()
	local narrow, wide = openingCost(false, true), openingCost(true, true)
	costLine("opened while open", narrow, wide)
	ok(wide.all <= narrow.all * 2, ("unfolded, with the two seconds after it, it costs %.0f, at most twice the folded one's %.0f"):format(wide.all, narrow.all))
	ok(wide.fonts <= narrow.fonts + 100, ("unfolded %d texts get their font again, folded %d"):format(wide.fonts, narrow.fonts))
end)

test("settings unfolded: closed, its pages keep their width: no card is laid out by the closing, none by the next opening", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	ok(unfoldedNow(r, st) and not st.fitDue, "setup: unfolded, every page has its width")
	local widths = {}
	for i, p in ipairs(st.made) do widths[i] = p.width end
	local laid = layouts(st)
	UI.CloseSettings()
	w:advance(2)
	ok(not UI.SettingsShown(), "closed")
	eq(laid.n, 0, "the closing lays no card out")
	for i, p in ipairs(st.made) do
		eq(p.width, widths[i], "page " .. i .. " keeps its width")
		ok(not p.waits, "page " .. i .. " waits for no width")
	end
	UI.OpenSettings("driving")
	ok(unfoldedNow(r, st), "opened unfolded again")
	eq(laid.n, 0, "the opening lays no card out: nothing changed")
	ok(not st.fitDue, "no page waits for a width")
	w:advance(1)
	fresh(r, "closed and opened")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. Nothing is stale
---------------------------------------------------------------------------

test("settings unfolded: closed unfolded, it opens folded in a window that is folded then, as if it had never been wide", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	ok(unfoldedNow(r, st), "setup: unfolded")
	UI.CloseSettings()
	w:advance(1)
	UI.WindowWide(false) -- (Always narrow)
	w:advance(1)
	ok(not UI.Fold.IsUnfolded() and UI.state.win:GetWidth() < 400, "setup: the window is folded")
	UI.OpenSettings("driving")
	ok(not st.wide and not st.nav:IsShown(), "Settings is folded: no list beside the rows")
	ok(st.clip:GetWidth() < 400, "the rows' pane is the folded one: " .. st.clip:GetWidth())
	ok(select(4, st.panel:GetPoint(1)) > 100, "the page travels in from the right, as folded")
	w:advance(2)
	eq(select(4, st.panel:GetPoint(1)), 0, "and is in its place")
	for _, p in ipairs(st.made) do
		if p.frame.page == st.sec then ok(p.width < 400 and not p.waits, "a page of the section has the folded width: " .. p.width) end
	end
	local was = look(r)
	fresh(r, "opened folded")
	-- the same as in a window that never was wide
	local w2, r2, UI2 = world(false)
	UI2.OpenSettings("driving")
	w2:advance(2)
	same(look(r2), was, "it stands as in a window that was never unfolded")
	-- and a row it is asked to show is in view as there (the alert character's, far down in Driving)
	UI2.OpenSettings("bell")
	w2:advance(2)
	local bell = look(r2)
	ok(r2.W.UI.settings.scroll > r2.W.UI.settings.scrollMin, "setup: the row asked for is scrolled to")
	T.clean(w2)
	UI.CloseSettings()
	w:advance(1)
	UI.WindowWide(true)
	w:advance(1)
	UI.OpenSettings("driving")
	w:advance(2)
	ok(unfoldedNow(r, st), "setup: unfolded again")
	UI.CloseSettings()
	w:advance(1)
	UI.WindowWide(false)
	w:advance(1)
	UI.OpenSettings("bell")
	ok(not st.wide, "folded at once")
	w:advance(2)
	same(look(r), bell, "the row asked for is where it is in a window that was never unfolded")
	-- and wide again when the window is
	UI.CloseSettings()
	w:advance(1)
	UI.WindowWide(true)
	w:advance(1)
	UI.OpenSettings("driving")
	w:advance(2)
	ok(unfoldedNow(r, st), "unfolded again")
	fresh(r, "unfolded again")
	-- the window folded and unfolded while Settings was closed: it opens unfolded with nothing to lay out
	UI.CloseSettings()
	w:advance(1)
	UI.WindowWide(false)
	w:advance(1)
	ok(UI.state.win:GetWidth() < 400, "setup: the window is folded")
	UI.WindowWide(true)
	w:advance(1)
	ok(UI.state.win:GetWidth() > 700, "setup: and unfolded again")
	local laid = layouts(st)
	UI.OpenSettings("driving")
	ok(unfoldedNow(r, st), "opened unfolded")
	eq(laid.n, 0, "no card is laid out: it kept its unfolded layout")
	w:advance(1)
	fresh(r, "folded and unfolded while closed")
	T.clean(w)
end)

test("settings unfolded: folded and unfolded by the fold button while it is open", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	local wide = look(r)
	UI.Fold.Toggle()
	w:advance(2)
	ok(not st.wide and not UI.Fold.IsUnfolded(), "folded by the button")
	fresh(r, "folded")
	UI.Fold.Toggle()
	w:advance(2)
	ok(unfoldedNow(r, st), "unfolded by the button")
	same(look(r), wide, "it stands as before the two clicks")
	fresh(r, "unfolded")
	-- closed folded, then the window unfolds for it again
	UI.Fold.Toggle()
	w:advance(2)
	UI.CloseSettings()
	w:advance(1)
	r.W.db.fold.pages.settings = "open"
	UI.OpenSettings("driving")
	w:advance(2)
	ok(unfoldedNow(r, st), "opened unfolded after it was closed folded")
	same(look(r), wide, "it stands as it did unfolded")
	T.clean(w)
end)

-- Everything else the layout depends on. Each: { name, act(w, r, st) -> what must differ afterwards, or nil }.
local function lookId(r) return r.W.Theme.LookId() end
local INPUTS = {
	{ "the font arrives", function(_, r) r.W.Fire("FONT_READY") end, "laid" },
	{ "another text size", function(w, r)
		Fit.applySize(r, 1.2)
		w:advance(1)
		eq(r.W.db.scale, 1.2, "setup: the window's size is another")
	end, "laid" },
	{ "another window height", function(w, r, st)
		local was = st.clip:GetHeight()
		local K = r.W.Mod("UI.Kit")
		K.SetWinH(K.BodyH() > 560 and 520 or 640)
		w:advance(1)
		ok(st.clip:GetHeight() ~= was or not r.W.UI.SettingsShown(), "setup: the pane has another height")
	end },
	{ "Advanced mode off", function(w, r)
		r.W.db.advanced = false
		r.W.Fire("SETTINGS", "advanced")
		w:advance(1)
	end, "rows", folds = true }, -- (without it the window is never unfolded)
	{ "another look", function(w, r)
		local was = lookId(r)
		r.W.Theme.SetLook(was == "phone" and "glass" or "phone")
		w:advance(1)
		ok(lookId(r) ~= was, "setup: the look is another")
	end },
	{ "another theme", function(w, r)
		local Th = r.W.Theme
		local was = Th.activeTheme
		Th.SetTheme(was == "ember" and "ocean" or "ember")
		w:advance(1)
		ok(Th.activeTheme ~= was, "setup: the theme is another")
	end },
}

test("settings unfolded: while it is open, each thing its layout depends on gives a fresh layout", function()
	for _, input in ipairs(INPUTS) do
		local w, r, UI, st = world(true)
		UI.OpenSettings("driving")
		w:advance(3)
		ok(unfoldedNow(r, st), "setup: unfolded")
		local n = shownRows(st)
		local laid = layouts(st)
		input[2](w, r, st)
		if input[3] == "laid" then ok(laid.n > 0, input[1] .. ": the cards are laid out again (" .. laid.n .. ")") end
		if input[3] == "rows" then ok(shownRows(st) ~= n, input[1] .. ": other rows show (" .. n .. " before, " .. shownRows(st) .. " now)") end
		eq(unfoldedNow(r, st) or false, not input.folds, input[1] .. ": " .. (input.folds and "folded" or "still unfolded"))
		fresh(r, input[1] .. ", open")
		if input.folds then
			-- and back: unfolded as it was
			r.W.db.advanced = true
			r.W.Fire("SETTINGS", "advanced")
			w:advance(2)
			ok(unfoldedNow(r, st), input[1] .. ", and on again: unfolded")
			eq(shownRows(st), n, "the rows are back")
			fresh(r, input[1] .. ", and on again")
		end
		T.clean(w)
	end
end)

test("settings unfolded: while it is closed, each thing its layout depends on gives a fresh layout when it opens", function()
	for _, input in ipairs(INPUTS) do
		for _, unfolded in ipairs({ true, false }) do
			local w, r, UI, st = world(true)
			UI.OpenSettings("driving")
			w:advance(3)
			ok(unfoldedNow(r, st), "setup: unfolded")
			UI.CloseSettings()
			w:advance(1)
			input[2](w, r, st)
			if not unfolded then UI.WindowWide(false) w:advance(1) end
			UI.OpenSettings("driving")
			w:advance(2)
			local wide = unfolded and not input.folds
			eq(unfoldedNow(r, st) or false, wide, input[1] .. ": opened " .. (wide and "unfolded" or "folded"))
			fresh(r, input[1] .. ", closed, opened " .. (wide and "unfolded" or "folded"))
			T.clean(w)
		end
	end
end)

test("settings unfolded: a refusal's line under a row, and the row without it again", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("riding")
	w:advance(3)
	ok(unfoldedNow(r, st) and st.sec == "riding", "setup: Riding, unfolded")
	local page = rows(r).Shown("riding")
	local id, row
	for key, one in pairs(page.rows) do
		if not one.off and (not id or tostring(key) < tostring(id)) then id, row = key, one end
	end
	ok(row, "setup: a row of Riding")
	local was, h, sub = look(r), row:GetHeight(), row.subText
	local words = ("This cannot be changed now. "):rep(12)
	page:Said(id, false, words)
	eq(row.subText, words, "the refusal's words stand under the row")
	ok(row:GetHeight() > h + 20, "the row grew for them: " .. h .. " to " .. row:GetHeight())
	ok(not row.sub:IsTruncated(), "none of them is cut")
	w:advance(0.1) -- (the pages under it move in the next frame: RowsMod.AskLayout)
	fresh(r, "a refusal's line")
	page:Said(id, true)
	eq(row.subText, sub, "the row has its own line again")
	eq(row:GetHeight(), h, "and is as high as it was")
	w:advance(0.1)
	same(look(r), was, "the section stands as before")
	fresh(r, "the line gone")
	-- the words go with the page: closed and opened, they are not there
	page:Said(id, false, words)
	UI.CloseSettings()
	w:advance(1)
	UI.OpenSettings("riding")
	w:advance(1)
	eq(row.subText, sub, "closed and opened: the row has its own line")
	same(look(r), was, "and the section stands as before")
	fresh(r, "opened after a refusal")
	T.clean(w)
end)

test("settings unfolded: a page that waits for its width gets it, also when Settings is closed meanwhile", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	ok(unfoldedNow(r, st) and st.fitDue, "setup: unfolded, the sections nobody sees wait for their width")
	local sound = rows(r).Shown("sound")
	ok(sound.waits, "setup: Sound waits")
	local narrow = sound.width
	-- closed at once: the pages go on to the unfolded width, one card a frame
	UI.CloseSettings()
	w:advance(2)
	ok(not st.fitDue and not sound.waits, "they have it while Settings is closed")
	ok(sound.width > narrow, "Sound is as wide as the unfolded pane: " .. sound.width)
	UI.OpenSettings("sound")
	w:advance(1)
	ok(unfoldedNow(r, st) and st.sec == "sound", "Sound, unfolded")
	fresh(r, "Sound after the wait")
	T.clean(w)
	-- asked for while it waits: its own rows at once, its place among the others when those have their width
	w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	sound = rows(r).Shown("sound")
	ok(sound.waits, "setup: Sound waits")
	UI.OpenSettings("sound")
	ok(not sound.waits, "shown, it has its width at once")
	ok(st.fitDue, "setup: others still wait")
	local own = look(r, true)
	w:advance(2)
	ok(not st.fitDue, "the others have theirs")
	same(look(r, true), own, "its rows stand as they did at once")
	fresh(r, "Sound asked for while it waited")
	T.clean(w)
end)

test("settings unfolded: the font arrives late: no text under the page keeps the layout of the font before it", function()
	local function stale(r, st)
		local n = 0
		for fs in pairs(r.W.Theme.allText) do
			local o, under = fs, false
			while o do
				if o == st.panel then under = true break end
				o = S[o] and S[o].parent
			end
			if under and fs:IsVisible() and S[fs].stale then n = n + 1 end
		end
		return n
	end
	for _, closed in ipairs({ false, true }) do
		-- (the addon watches for its font for 30 s from the login: Theme.Tokens FONT_WAIT)
		local w, r, UI, st = world(true, { before = function(w0) w0.fontReadyAt = (w0.time or 0) + 24 end })
		UI.OpenSettings("driving")
		w:advance(2)
		ok(unfoldedNow(r, st), "setup: unfolded")
		ok(stale(r, st) > 0, "setup: the page's texts were laid out before the font was there (" .. stale(r, st) .. ")")
		if closed then UI.CloseSettings() end
		w:advance(8)
		if closed then UI.OpenSettings("driving") w:advance(1) end
		eq(stale(r, st), 0, "no text of the page is left with the old font's layout" .. (closed and " (closed meanwhile)" or ""))
		fresh(r, "the font came late" .. (closed and ", closed meanwhile" or ""))
		T.clean(w)
	end
end)

test("settings unfolded: the first opening, also before Settings is made in full", function()
	for _, early in ipairs({ false, true }) do
		local w = Fit.freshWorld()
		local r = T.driver(w, T.ANA)
		w:advance(15)
		r.W.db.coach, r.W.db.advanced = true, true
		r.W.db.fold = { v = 1, pages = {}, narrow = false }
		local UI, st = r.W.UI, r.W.UI.settings
		if early then
			-- the window opens with it: the pages are made in that call
			ok(not st.panel, "setup: Settings is not made yet")
		else
			UI.Toggle(true)
			w:advance(3)
			ok(st.panel and not UI.SettingsShown(), "setup: made, never shown")
		end
		UI.OpenSettings("window")
		ok(st.panel:IsShown() and st.panel:IsVisible(), "shown at once")
		eq(st.panel:GetAlpha(), 1, "solid")
		eq(playing(st.panel), 0, "no animation on the page")
		local own
		if not early then
			ok(unfoldedNow(r, st) and st.sec == "window", "This window, unfolded at once")
			own = look(r, true)
		end
		w:advance(3)
		ok(unfoldedNow(r, st) and st.sec == "window", "This window, unfolded")
		ok(not st.fitDue, "every page has its width")
		if own then same(look(r, true), own, "its rows stand as they did at once") end
		fresh(r, "the first opening" .. (early and ", with the window" or ""))
		T.clean(w)
	end
end)

test("settings unfolded: another language: opened, closed and opened again", function()
	for _, loc in ipairs({ "deDE", "ruRU", "zhCN" }) do
		local w, r, UI, st = world(true, { locale = loc })
		eq(r.W.Locale.Code(), loc, "setup: Wuber shows " .. loc)
		UI.OpenSettings("driving")
		w:advance(3)
		ok(unfoldedNow(r, st), loc .. ": unfolded")
		fresh(r, loc .. ", the first opening")
		UI.CloseSettings()
		w:advance(1)
		UI.OpenSettings("window")
		w:advance(1)
		ok(unfoldedNow(r, st) and st.sec == "window", loc .. ": This window, unfolded")
		eq(playing(st.panel), 0, loc .. ": no animation on the page")
		fresh(r, loc .. ", opened again")
		T.clean(w)
	end
end)

test("settings unfolded: opened in a fight, in the window as it stands, and unfolded after it", function()
	-- the window is unfolded already: Settings comes unfolded
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	UI.CloseSettings()
	w:advance(1)
	w:enterCombat(r)
	w:advance(0.5)
	UI.OpenSettings("driving")
	w:advance(1)
	ok(unfoldedNow(r, st), "in the unfolded window it opens unfolded")
	fresh(r, "in a fight, unfolded")
	w:leaveCombat(r)
	w:advance(1)
	ok(unfoldedNow(r, st), "and stays so after it")
	T.clean(w)
	-- only Settings unfolds the window: in a fight the window keeps its width, and Settings is folded in it
	w, r, UI, st = world(true, { fold = { v = 1, narrow = false, pages = { ride = "closed", confirm = "closed", trips = "closed", console = "closed", raid = "closed",
		earnings = "closed", customers = "closed", messages = "closed" } } })
	local win = UI.state.win
	ok(win:GetWidth() < 400, "setup: the tab is folded")
	UI.OpenSettings("driving")
	w:advance(3)
	ok(unfoldedNow(r, st) and win:GetWidth() > 700, "setup: Settings unfolds the window")
	UI.CloseSettings()
	w:advance(2)
	ok(win:GetWidth() < 400, "setup: closed, the window is folded again")
	w:enterCombat(r)
	w:advance(0.5)
	UI.OpenSettings("driving")
	w:advance(1)
	ok(win:GetWidth() < 400, "in a fight the window keeps its width")
	ok(not st.wide and not st.nav:IsShown() and st.clip:GetWidth() < 400, "and Settings is folded in it")
	fresh(r, "in a fight, folded")
	w:leaveCombat(r)
	w:advance(2)
	ok(unfoldedNow(r, st) and win:GetWidth() > 700, "after the fight the window unfolds, and Settings with it")
	fresh(r, "after the fight")
	T.clean(w)
end)

test("settings unfolded: Help over it and back: Settings is there again at once", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	local was = look(r)
	ok(UI.OpenHelp("settings"), "Help opens")
	w:advance(2)
	ok(UI.HelpShown(), "setup: Help is shown")
	UI.CloseHelp()
	ok(st.panel:IsShown(), "Settings is shown again")
	eq(st.panel:GetAlpha(), 1, "solid")
	eq(playing(st.panel), 0, "with no animation on it")
	w:advance(2)
	ok(not UI.HelpShown() and unfoldedNow(r, st), "Help is gone, Settings is unfolded")
	same(look(r), was, "it stands as before Help")
	fresh(r, "back from Help")
	T.clean(w)
end)

test("settings unfolded: closed unfolded and the window folded since, Help alone comes and goes as in a window that was never wide", function()
	-- where Help stands and what plays on it as it opens from the Ride tab, and where the tab stands as it closes
	local function help(unfolded)
		local w, r, UI, st = world(unfolded)
		if unfolded then
			UI.OpenSettings("driving")
			w:advance(3)
			ok(unfoldedNow(r, st), "setup: Settings is unfolded")
			UI.CloseSettings()
			w:advance(1)
			UI.WindowWide(false)
			w:advance(1)
		end
		local win = UI.state.win
		ok(win:GetWidth() < 400 and not UI.SettingsShown(), "setup: the window is folded, Settings is closed")
		ok(UI.OpenHelp("home"), "Help opens")
		local hp = st.help.panel
		local seen = { comes = math.floor(hp:GetLeft() - win:GetLeft() + 0.5), plays = playing(hp) }
		w:advance(2)
		ok(UI.HelpShown(), "setup: Help is shown")
		seen.stands = math.floor(hp:GetLeft() - win:GetLeft() + 0.5)
		seen.width = math.floor(hp:GetWidth() + 0.5)
		UI.CloseHelp()
		local tab = UI.GetTab(UI.state.tab)
		seen.goes = math.floor(tab:GetLeft() - win:GetLeft() + 0.5)
		seen.gone = not hp:IsShown()
		w:advance(2)
		ok(not UI.HelpShown() and tab:IsVisible(), "setup: Help is gone, the tab is back")
		T.clean(w)
		return seen
	end
	local never, was = help(false), help(true)
	ok(never.comes > 100 and never.plays == 0, "setup: folded, Help travels in from the right: " .. never.comes)
	ok(never.goes < -20 and never.gone, "setup: and the tab comes back from the left: " .. never.goes)
	for _, k in ipairs({ "comes", "plays", "stands", "width", "goes", "gone" }) do eq(was[k], never[k], "the same " .. k) end
end)

test("settings unfolded: opened again it starts from its section's top, though it was scrolled when it closed", function()
	local w, r, UI, st = world(true)
	UI.OpenSettings("driving")
	w:advance(3)
	ok(st.scrollMax > st.scrollMin + 100, "setup: Driving is longer than the pane")
	local function down()
		for _ = 1, 4 do st.clip:GetScript("OnMouseWheel")(st.clip, -1) end
		w:advance(1.5)
		ok(st.scroll > st.scrollMin + 100, "setup: scrolled down: " .. st.scroll)
	end
	for _, how in ipairs({
		{ "no section named", function() UI.OpenSettings() end },
		{ "its section named", function() UI.OpenSettings("driving") end },
	}) do
		down()
		UI.CloseSettings()
		w:advance(1)
		how[2]()
		ok(unfoldedNow(r, st), how[1] .. ": unfolded")
		eq(st.sec, "driving", how[1] .. ": Driving shows")
		eq(st.scrollTarget, st.scrollMin, how[1] .. ": from its top, at once")
		w:advance(2)
		eq(st.scroll, st.scrollMin, how[1] .. ": and it stays there")
		fresh(r, how[1])
	end
	down()
	UI.OpenSettings("driving")
	w:advance(2)
	eq(st.scroll, st.scrollMin, "asked for again while it is open: from its top")
	T.clean(w)
end)

test("settings unfolded: closed unfolded, its home and a search open folded in a window that is folded then, as if it had never been wide", function()
	local function at(unfolded, view, how)
		local w, r, UI, st = world(unfolded)
		UI.OpenSettings("driving")
		w:advance(3)
		eq(unfoldedNow(r, st) and true or false, unfolded, "setup: unfolded or not")
		UI.CloseSettings()
		w:advance(1)
		if unfolded then
			UI.WindowWide(false)
			w:advance(1)
		end
		ok(UI.state.win:GetWidth() < 400, "setup: the window is folded")
		how(UI, panel(r))
		ok(not st.wide and not (st.nav and st.nav:IsShown()), "Settings is folded at once")
		eq(st.view, view, "setup: the view")
		w:advance(2)
		local out = { all = look(r), own = look(r, true) }
		fresh(r, "opened folded", view ~= "section")
		T.clean(w)
		return out
	end
	for _, c in ipairs({
		{ "the home", "home", function(UI) UI.OpenSettings() end },
		{ "a search", "results", function(UI, P) UI.OpenSettings() P.search("price") end },
		{ "a section from the home", "section", function(UI, P) UI.OpenSettings() P.openSection("sound") end },
	}) do
		local never, was = at(false, c[2], c[3]), at(true, c[2], c[3])
		-- (the rows' own scroll range is the shown section's: with no section on show it is what the last one left)
		local part = c[2] == "section" and "all" or "own"
		same(was[part], never[part], c[1] .. ": it stands as in a window that was never unfolded")
	end
end)
