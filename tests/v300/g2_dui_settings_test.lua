-- Settings opens without holding the game's picture: only the section on show is made ready in that moment, its preview pictures one after the
-- other. And its small moments: a page that grows in a redraw, a refused note, the keyboard when a fight begins.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function world(narrow)
	local w = Fit.freshWorld({ frameStep = 1 / 60 })
	local r = T.driver(w, T.ANA)
	w:advance(15)
	local W = r.W
	W.db.coach, W.db.advanced = true, true
	W.db.fold = { v = 1, pages = {}, narrow = narrow == true }
	W.UI.Toggle(true)
	w:advance(3)
	local st = W.UI.settings
	ok(st.panel and #st.made > 6, "setup: Settings is made")
	return w, r, W, st, W.Mod("UI.Settings.Panel"), W.Mod("UI.Settings.Rows")
end
-- fn() -> how many rows were given their words and places anew in it, by section
local function laid(st, fn)
	local n, all = {}, 0
	local undo = {}
	for _, p in ipairs(st.made) do
		for _, r in pairs(p.rows) do
			local was = r.title.SetPara
			undo[#undo + 1] = function() r.title.SetPara = was end
			r.title.SetPara = function(...)
				local key = p.frame.page
				n[key], all = (n[key] or 0) + 1, all + 1
				return was(...)
			end
		end
	end
	fn()
	for _, f in ipairs(undo) do f() end
	return n, all
end
local GRIDS = { "look", "theme", "skin" }
local function pictures(st)
	local n, most, seen = 0, 0, {}
	for _, ctl in pairs(st.controls) do
		if type(ctl) == "table" and type(ctl.buttons) == "table" and type(ctl.Paint) == "function" and type(ctl.byId) == "table" and not seen[ctl] then
			seen[ctl] = true
			n, most = n + #ctl.buttons, most + 1
		end
	end
	return n, most
end

for _, where in ipairs({ "riding", "driving", "sound" }) do
	test("settings opens calmly: " .. where .. " alone is laid out in that moment, and no picture of another section is made", function()
		local w, _, W, st = world()
		local n, all = laid(st, function() W.UI.OpenSettings(where) end)
		ok(st.wide and all > 0, "setup: wide, rows laid out")
		eq(n[where], all, "rows of the section on show, of all that were laid out")
		eq((pictures(st)), 0, "preview pictures")
		-- the words are set again when the page has slid in: the hidden ones a few a frame
		for _ = 1, 60 do
			local worst
			n, all = laid(st, function() w:advance(1 / 60) end)
			worst = all - (n[where] or 0)
			ok(worst <= 60, "rows of other sections in one frame: " .. worst)
		end
		w:advance(1)
		eq((pictures(st)), 0, "still none: nobody looks at them")
		T.clean(w)
	end)
end

test("settings opens calmly: the pictures of This window come one after the other, all of them, and stay", function()
	local w, _, W, st, Panel = world()
	W.UI.OpenSettings("window")
	local _, grids = pictures(st)
	eq(grids, 3, "setup: looks, themes, living skins")
	ok(pictures(st) <= 1, "one at once at most: " .. pictures(st))
	for _ = 1, 40 do
		local before = pictures(st)
		w:advance(1 / 60)
		ok(pictures(st) - before <= 2, "one a frame (a step here ends on the next one): " .. pictures(st) - before)
	end
	w:advance(2)
	local all = pictures(st)
	ok(all > 15, "all of them: " .. all)
	local TP = W.Mod("UI.Settings.ThemePicker")
	eq(all, #TP.LookChoices().choices + #TP.ThemeChoices().choices + #TP.SkinChoices().choices, "one for each choice")
	for _, ctl in pairs(st.controls) do
		if type(ctl) == "table" and type(ctl.buttons) == "table" and type(ctl.Paint) == "function" and type(ctl.byId) == "table" then
			for _, b in ipairs(ctl.buttons) do ok(b.drawn and b:IsVisible() and b:GetWidth() > 10, ("drawn %s, seen %s, wide %s"):format(tostring(b.drawn), tostring(b:IsVisible()), tostring(b:GetWidth()))) end
		end
	end
	Panel.selectSection("sound")
	w:advance(1)
	Panel.selectSection("window")
	w:advance(1)
	eq((pictures(st)), all, "no second set")
	T.clean(w)
end)

for _, narrow in ipairs({ false, true }) do
	test("settings opens calmly: only the section on show is on the screen, " .. (narrow and "folded" or "wide"), function()
		local w, _, W, st, Panel = world(narrow)
		for _, key in ipairs({ "riding", "driving", "map", "sound", "window" }) do
			if key == "riding" then W.UI.OpenSettings(key) else Panel.openSection(key) end
			w:advance(1)
			for _, fr in ipairs(st.chain) do
				eq(fr:IsVisible(), fr:IsShown() and fr.page == key, key .. " on show: a page of " .. fr.page)
			end
		end
		-- the search still knows every section
		local found = {}
		for _, m in ipairs(W.Mod("UI.Settings.Find").searchable()) do found[m.key] = true end
		for _, key in ipairs({ "riding", "driving", "map", "sound", "window" }) do ok(found[key], "found in " .. key) end
		T.clean(w)
	end)
end

test("settings: a page that grows or shrinks in its own redraw takes what lies under it along", function()
	local w, _, W, st, _, Rows = world()
	W.UI.OpenSettings("driving")
	w:advance(1.5)
	local function stands(what)
		local top = 0
		for _, fr in ipairs(st.chain) do
			if fr:IsShown() then
				eq(st.frameTop[fr], top, what .. ": where a page begins")
				eq(fr:GetHeight(), fr.baseH, what .. ": as tall as its cards")
				top = top + fr.baseH
			end
		end
	end
	stands("before")
	local page = Rows.Shown("driving", W.Mod("UI.Settings.Pages")) or st.made[3]
	local item = page.order[1].rows[1]
	local was = page.frame.baseH
	page:Said(item.id, false, ("It could not be done, and here are many words about why that is. "):rep(6))
	ok(page.frame.baseH > was, "setup: it grew")
	w:advance(0.2)
	stands("grown")
	page:Said(item.id, true)
	eq(page.frame.baseH, was, "setup: as before")
	w:advance(0.2)
	stands("shrunk")
	T.clean(w)
end)

test("settings: why a note was refused is gone when the player comes back to the page", function()
	local w, _, W, st, Panel = world()
	W.UI.OpenSettings("driving")
	w:advance(1)
	local field = st.controls.driverNote
	local function red() return field.stat and field.stat:GetText() or "" end
	W.UI.Act(W.Mod("UI.Settings.Pages"), "set", { id = "driverNote", value = "see https://example.com now" })
	W.UI.UpdateSettings()
	ok(red():find("Not saved", 1, true), "setup: refused: " .. red())
	Panel.selectSection("sound")
	w:advance(0.5)
	Panel.selectSection("driving")
	w:advance(0.5)
	eq(red(), "", "the words under the box")
	T.clean(w)
end)

test("settings: the search lets go of the keyboard when a fight begins", function()
	local w, r, W, st = world()
	W.UI.OpenSettings()
	w:advance(1)
	local eb = st.find.box.edit
	eb:SetFocus()
	ok(eb:HasFocus(), "setup: typing")
	w:enterCombat(r)
	w:advance(0.1)
	eq(eb:HasFocus(), false, "the keys go to the game")
	T.clean(w)
end)

test("bug report: the box lets go of the keyboard when a fight begins, and takes none in a fight", function()
	local w, r, W = world()
	local Bug = W.UI.Bug
	Bug.Open()
	w:advance(0.5)
	local eb = Bug.frame.copy.edit
	ok(eb:HasFocus(), "setup: ready to copy")
	w:enterCombat(r)
	w:advance(0.1)
	eq(eb:HasFocus(), false, "a fight begins")
	Bug.Close(true)
	Bug.OpenFeedback()
	eq(Bug.feedbackFrame.note.edit:HasFocus(), false, "feedback opened in a fight")
	Bug.Open()
	eq(eb:HasFocus(), false, "report opened in a fight")
	w:leaveCombat(r)
	Bug.Open()
	ok(eb:HasFocus(), "after it")
	T.clean(w)
end)

test("check my game: after a login in a fight the request button is made when the fight is over", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	w:advance(10)
	w:enterCombat(c)
	c = w:reload(c)
	w:advance(5)
	local function there()
		for _, t in ipairs(c.W.SelfTest()) do if t.name == c.W.L["Request buttons"] then return t.ok end end
	end
	ok(c.W.InCombat(), "setup: still in the fight")
	eq(there(), false, "none in the fight")
	w:leaveCombat(c)
	w:advance(1)
	eq(there(), true, "made")
	T.clean(w)
end)
