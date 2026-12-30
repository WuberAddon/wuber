-- 2.9.13: the Group Finder part is switched off in the released files (GF.ENABLED in Wuber/Net/GroupFinder.lua). A player who had
-- saved the setting as on, with a listing still up, sees nothing of it on any page and Wuber makes no C_LFGList call at all: the
-- listing stays as the player left it. The same walk with the switch on finds all of it, so the walk looks in the right places.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")

local NOTE = "Wuber summons to Ashenvale"
local SECTIONS = { "riding", "driving", "map", "sound", "window" }

-- the feature's own words as they start on the screen ("In the Group Finder, %s" up to the %)
local function wordsOf(W)
	local out = {}
	for _, k in ipairs({ "settingName", "settingHint", "listed", "notListed", "listButton", "removeButton", "searchButton", "searchTip",
		"card", "stillListed", "steps", "nocategory", "nolfg" }) do
		local s = W.GroupFinder.DRAFT_WORDS[k]:match("^[^%%]+")
		ok(#s > 8, "the words of " .. k)
		out[#out + 1] = s
	end
	out[#out + 1] = "listings mention Wuber"
	out[#out + 1] = "Group Finder"
	return out
end

-- every text of this client that holds one of the words, shown or only made
local function found(c, words, shownOnly)
	local out = {}
	for _, f in ipairs(c.widgets) do
		if f:GetObjectType() == "FontString" and (not shownOnly or H.visible(f)) then
			local t = f:GetText()
			for _, s in ipairs(words) do
				if type(t) == "string" and t:find(s, 1, true) then out[#out + 1] = t break end
			end
		end
	end
	return out
end

local function matches(st)
	local n = 0
	for _, b in ipairs(st.find.items) do
		if H.visible(b) and b.m and b.m.label:find("Group Finder", 1, true) then n = n + 1 end
	end
	return n
end

-- a driver and a rider, both with the setting saved on; on: the switch of the feature. Walks everything and returns what it saw.
local function walk(on, advanced)
	local w = T.newWorld()
	local function saved() return { Wuber = { groupFinder = true, coach = true, tipsOn = false, advanced = advanced } } end
	local d = T.driver(w, T.ANITA, { saved = saved() })
	local r = T.rider(w, T.TESTCHAR, { saved = saved() })
	if on then gfOn(d.W) gfOn(r.W) end
	T.settle(w)
	local words = wordsOf(d.W)
	local seen = { n = 0, at = {} }
	local function look(where)
		for _, c in ipairs({ d, r }) do
			local t = found(c, words, true)
			if #t > 0 then seen.n = seen.n + #t seen.at[where] = t[1] end
		end
	end
	for _, c in ipairs({ d, r }) do
		c.W.SetAdvanced(advanced)
		eq(c.W.db.groupFinder, true, "the setting is saved as on")
		eq(c.W.GroupFinder.On(), on, "the feature")
	end
	-- the listing from before, and another player's search window
	d:lfgPost(NOTE, 1001, "Ashenvale")
	d.W.Char().wizard = true
	T.goOnline(d)
	for _, c in ipairs({ d, r }) do c.W.UI.Toggle(true) end
	w:advance(3)
	look("home")
	-- the driver's card on the rider's Home, after a search where there is one, and the driver's page
	if on then
		r:clickText(r.W.GroupFinder.DRAFT_WORDS.searchButton)
		w:advance(2)
	else
		w.hardware = r
		local a, b = r.W.GroupFinder.Search()
		w.hardware = nil
		eq(a, false, "no search")
		eq(b, "off")
		r:lfgForeignSearch()
	end
	r.W.UI.Refresh(true)
	w:advance(1)
	local n = 0
	for _, card in pairs(r.W.UI.state.cards) do if H.visible(card) then n = n + 1 end end
	if advanced then ok(n >= 1, "the driver's card shows") end -- (Simple asks "Where to?" first and lists no driver)
	look("card")
	-- the Drive page: open, closed, open again and closed with the listing up
	d:clickText("Drive")
	w:advance(1.5)
	look("drive open")
	local pill = d.W.Driver.ui.console.open
	d:clickOn(pill)
	w:advance(2)
	eq(d.W.Drive.IsOpen() == true, false, "closed with a click on the pill")
	if on then d:lfgPost(NOTE, 1001, "Ashenvale") w:advance(1) end -- (the click took the listing away)
	look("drive closed")
	if advanced then d:clickOn(pill) else d.W.Driver.SetOnline(true) end -- (Simple shows its welcome page while closed: no pill)
	w:advance(2)
	eq(d.W.Drive.IsOpen() == true, true, "open again")
	d.W.Driver.SetOnline(false)
	w:advance(2)
	look("drive closed by itself")
	-- Settings: its home, every section, and the search
	for _, c in ipairs({ d, r }) do
		c.W.UI.OpenSettings()
		w:advance(1)
		look("settings")
		local st = c.W.UI.settings
		for _, q in ipairs({ "group finder", "finder", "listing", "preview" }) do
			c:type(st.find.box.edit, q, false)
			w:advance(0.5)
			seen.search = (seen.search or 0) + matches(st)
			look("settings search")
		end
		c:type(st.find.box.edit, "", false)
		w:advance(0.5)
		for _, sec in ipairs(SECTIONS) do
			c.W.UI.OpenSettings(sec)
			w:advance(0.5)
			look("settings " .. sec)
		end
		seen.row = seen.row or st.controls.groupFinder ~= nil
		c.W.UI.UpdateSettings()
	end
	-- the game's own events, the setting's event, and ten minutes
	for _, c in ipairs({ d, r }) do
		for _, e in ipairs({ "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_FAILED" }) do c:fire(e) end
		c.W.Fire("SETTINGS", "groupFinder")
	end
	d.W.UI.Toggle(false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(600)
	look("ten minutes later")
	seen.made = #found(d, words) + #found(r, words)
	seen.calls = #w.lfg.calls
	seen.callNames = table.concat(w.lfg.calls, " ")
	return w, d, r, seen
end

for _, advanced in ipairs({ false, true }) do
	local mode = advanced and "Advanced" or "Simple"
	test("2.9.13 Group Finder gone: " .. mode .. ", setting saved on and a listing up: nothing on any page, no C_LFGList call", function()
		local w, d, r, seen = walk(false, advanced)
		local where = {}
		for k, v in pairs(seen.at) do where[#where + 1] = k .. ": " .. v end
		eq(table.concat(where, "; "), "", "nothing shown")
		eq(seen.made, 0, "no text of it was even made")
		eq(seen.search, 0, "the settings search finds nothing")
		eq(seen.row, false, "no row in Settings")
		local home = r.W.UI.state.screens.home
		ok(not (home.parts and home.parts.group and H.visible(home.parts.group)), "no row on Home")
		eq(seen.callNames, "", "C_LFGList calls")
		ok(w.lfg.listings[d.player.name], "the listing is left as it was")
		eq(d.W.db.groupFinder, true, "the saved choice is left as it was")
		-- a new login with the same saved data
		d = w:reload(d)
		w:advance(15)
		eq(d.W.GroupFinder.On(), false, "still off after a reload")
		d.W.UI.Toggle(true)
		w:advance(3)
		eq(#found(d, wordsOf(d.W)), 0, "nothing after a reload")
		eq(seen.calls + #w.lfg.calls, 0, "no call after a reload")
		T.clean(w)
	end)
end

test("2.9.13 Group Finder gone: the same walk with the switch on finds the row, the search, the card's line and the reminder", function()
	local w, d, r, seen = walk(true, true)
	for _, where in ipairs({ "home", "card", "drive open", "drive closed", "drive closed by itself", "settings search", "settings driving" }) do
		ok(seen.at[where], "seen on: " .. where)
	end
	ok(seen.search > 0, "the settings search finds the row")
	eq(seen.row, true, "the row in Settings")
	ok(r.W.UI.state.screens.home.parts.group, "the row on Home")
	ok(seen.calls > 0, "C_LFGList is called")
	T.clean(w)
end)

test("2.9.13 Group Finder gone: Settings keeps every other row, and the rows under it close up", function()
	local function rows(on)
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA)
		if on then gfOn(d.W) end
		T.settle(w)
		d.W.SetAdvanced(true)
		d.W.UI.Toggle(true)
		w:advance(2.5)
		d.W.UI.OpenSettings("driving")
		w:advance(1)
		local st = d.W.UI.settings
		local labels, at = {}, {}
		for _, rec in ipairs(st.index) do
			at[tostring(rec.label)] = rec.frame
			if rec.label ~= "Group Finder (preview)" then labels[#labels + 1] = tostring(rec.label) end
		end
		local a, b = H.rect(at["List me in Wuber's starter list"]), H.rect(at["Show ride passphrase"]) -- (3.0.0: the row that stood under it)
		T.clean(w)
		return table.concat(labels, "|"), a.b - (b.b + b.h)
	end
	local on, gapOn = rows(true)
	local off, gapOff = rows(false)
	eq(off, on, "the same other rows in the same order")
	ok(gapOn - gapOff > 20, "the row's place is gone: " .. gapOn .. " and " .. gapOff)
	ok(gapOff >= 0, "and nothing overlaps: " .. gapOff)
end)
