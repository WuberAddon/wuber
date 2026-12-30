-- The shell of Settings and Help: they come and go as pages, one at a time on the glass.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = (opts.driver and T.driver or T.rider)(w, opts.driver and T.BOB or T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	c.W.db.coach = true
	if opts.wide then c.wide = true end
	c.W.db.fold = { v = 1, pages = {}, narrow = not opts.wide }
	c.W.UI.Toggle(true)
	w:advance(3)
	return w, c, c.W.UI, c.W.Mod("UI.Settings.Panel")
end
local function near(a, b) return math.abs(a - b) <= 0.6 end

-- Closing and opening in the same moment left the page hidden every second time.
test("setshell: Settings and Help, closed and opened again in the same moment, are there each time", function()
	for _, wide in ipairs({ false, true }) do
		local w, c, UI = open({ wide = wide })
		local how = wide and " (wide)" or " (narrow)"
		for _, page in ipairs({ "Settings", "Help" }) do
			local function panel() return page == "Help" and UI.settings.help.panel or UI.settings.panel end
			UI["Open" .. page]()
			w:advance(1)
			for i = 1, 4 do
				UI["Close" .. page]()
				UI["Open" .. page]()
				ok(UI[page .. "Shown"](), page .. how .. ": it says so at once, time " .. i)
				w:advance(1)
				ok(H.visible(panel()) and near(panel():GetAlpha(), 1), page .. how .. ": on screen, time " .. i)
				ok(near(panel():GetLeft(), UI.state.win:GetLeft()), page .. how .. ": in its place, time " .. i)
				ok(UI.state.settingsOpen, page .. how .. ": the window knows, time " .. i)
				ok(not H.visible(UI.GetTab("Ride")), page .. how .. ": nothing of the tab under it, time " .. i)
			end
			-- and the other way round: opened and closed in the same moment it is gone
			UI["Close" .. page]()
			w:advance(1)
			UI["Open" .. page]()
			UI["Close" .. page]()
			w:advance(1)
			ok(not H.visible(panel()) and not UI[page .. "Shown"](), page .. how .. ": opened and closed at once, it is gone")
			ok(H.visible(UI.GetTab("Ride")) and near(UI.GetTab("Ride"):GetLeft(), UI.state.win:GetLeft()), page .. how .. ": and the tab is back in its place")
		end
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

-- On the glass a page has no wall: two of them on screen would show through each other.
test("setshell: only one page is on screen at any moment while Settings and Help come and go", function()
	for _, wide in ipairs({ false, true }) do
		local w, c, UI = open({ wide = wide })
		local st = UI.settings
		local function watch(what, settled)
			for i = 1, 14 do
				local n = 0
				for _, f in ipairs({ UI.GetTab("Ride"), st.panel, st.help.panel }) do
					if f and H.visible(f) and f:GetAlpha() > 0.02 then n = n + 1 end
				end
				ok(n <= 1, what .. ": " .. n .. " pages at step " .. i)
				w:advance(0.05)
			end
			ok(H.visible(settled()) and near(settled():GetLeft(), UI.state.win:GetLeft()), what .. ": in its place")
		end
		local function settings() return st.panel end
		local function help() return st.help.panel end
		local function ride() return UI.GetTab("Ride") end
		UI.OpenSettings() watch("Settings comes", settings)
		UI.OpenHelp("settings") watch("Help comes", help)
		ok(UI.SettingsShown(), "Settings is still open behind it")
		UI.CloseHelp() watch("Help goes", settings)
		UI.OpenHelp("settings") w:advance(1)
		UI.CloseSettings() watch("both go", ride)
		ok(not UI.SettingsShown() and not UI.HelpShown() and not UI.state.settingsOpen, "all closed")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

local function centre(f) return f:GetLeft() + f:GetWidth() / 2, f:GetBottom() + f:GetHeight() / 2 end

-- The second half of a double click would press the row that came to lie under the mouse.
test("setshell: a double click opens a section or a match and presses nothing in it", function()
	for _, how in ipairs({ "section", "match" }) do
		local w, c, UI, Panel = open()
		UI.OpenSettings()
		w:advance(1)
		local st = UI.settings
		local from
		if how == "section" then
			for _, b in ipairs(st.find.cards) do if b.key == "sound" then from = b end end
		else
			Panel.search("sound")
			w:advance(0.5)
			for _, b in ipairs(st.find.items) do if not from and H.visible(b) and b.m.key == "sound" then from = b end end
		end
		local x, y = centre(from)
		local heard = {}
		c:clickAt(x, y)
		c.W.Listen("SETTINGS", function(key) heard[#heard + 1] = tostring(key) end)
		eq(st.view, "section", how .. ": it is open")
		-- wherever the rows come to lie, nothing answers yet
		for _, wait in ipairs({ 0.05, 0.1, 0.15 }) do
			w:advance(wait)
			for at = st.clip:GetBottom() + 4, st.clip:GetTop() - 4, 8 do c:clickAt(x, at) end
		end
		eq(st.view, "section", how .. ": still open")
		eq(table.concat(heard, " "), "", how .. ": nothing was changed")
		w:advance(0.5)
		local t = st.controls.sound
		local was = c.W.db.sound ~= false
		c:scrollIntoView(t)
		c:clickOn(t)
		eq(c.W.db.sound ~= false, not was, how .. ": and then a click works")
		-- opened by the addon itself (a link on another screen) there is nothing to wait for
		UI.CloseSettings() w:advance(1)
		UI.OpenSettings("sound") w:advance(0.35)
		ok(not (st.guard and H.visible(st.guard)), how .. ": no wait when the addon opens it")
		T.clean(w)
	end
end)

test("setshell: a match whose place another took while the button was down opens nothing", function()
	local w, c, UI, Panel = open()
	UI.OpenSettings()
	Panel.search("sound")
	w:advance(1)
	local st = UI.settings
	local b = st.find.items[1]
	local first = b.m.label
	b:GetScript("OnMouseDown")(b, "LeftButton")
	Panel.search("minimap")
	ok(b.m.label ~= first, "another match stands there: " .. b.m.label)
	b:GetScript("OnMouseUp")(b, "LeftButton")
	b:GetScript("OnClick")(b, "LeftButton") -- direct-click: the end of the press that began three lines above; a whole click starts a press of its own
	eq(st.view, "results", "nothing opened")
	w:advance(0.3)
	c:clickOn(b)
	eq(st.view, "section", "a whole click opens it")
	T.clean(w)
end)

test("setshell: wide, a section fills its pane and is whole; folded again it is as before", function()
	local w, c, UI, Panel = open({ wide = true, driver = true })
	c.W.SetAdvanced(true)
	UI.OpenSettings()
	w:advance(1)
	local st = UI.settings
	for _, key in ipairs({ "riding", "map", "sound" }) do
		c:clickOn(st.nav.rows[key == "riding" and 1 or key == "map" and 3 or 4])
		w:advance(0.5)
		eq(st.sec, key, "the section")
		eq(st.paneTitle:GetText(), key == "riding" and "Riding" or key == "map" and "Map" or "Sound and effects", "its name over its rows")
		for _, fr in ipairs(st.chain) do
			if fr.page == key and fr:IsShown() then ok(near(fr:GetWidth(), st.clip:GetWidth()), key .. ": as wide as the pane, " .. fr:GetWidth()) end
		end
	end
	ok(st.clip:GetWidth() > 440, "wider than the folded page")
	UI.Fold.Toggle()
	w:advance(1)
	for _, fr in ipairs(st.chain) do ok(near(fr:GetWidth(), 360), "folded: 360, " .. fr:GetWidth()) end
	T.clean(w)
end)

-- Help (3.0.0): the guide is asked for here, it does not come by itself any more; and the address box marks the whole address for Ctrl+C.
test("setshell: Help's Replay brings the guide, and a click on the address, box or words, marks it to copy", function()
	local w, c, UI = open()
	UI.OpenHelp()
	w:advance(1)
	local help = UI.settings.help
	local guide = function() local g = rawget(c.env, "WuberGuideCard") return g ~= nil and H.visible(g) end
	ok(not guide(), "no guide before the click")
	local box = help.urlBox
	c:scrollIntoView(box)
	for _, part in ipairs({ box, box.edit }) do
		local marked = 0
		local was = box.edit.HighlightText
		box.edit.HighlightText = function(self, ...) marked = marked + 1 return was(self, ...) end
		box.edit:ClearFocus()
		c:clickOn(part)
		box.edit.HighlightText = was
		ok(marked > 0, "the whole address is marked")
		eq(box.edit:GetText(), c.W.UPDATE_URL, "and it is the address")
	end
	box.edit:ClearFocus()
	local replay = help.coach
	c:scrollIntoView(replay)
	c:clickOn(replay)
	w:advance(2)
	ok(guide(), "the guide is up")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
