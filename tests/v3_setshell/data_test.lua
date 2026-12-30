-- The Settings home, its search and Help as data: plain rows in, what is drawn out (UI.Settings.Find, UI.Settings.Panel: Mod.Data, Mod.Acts).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function player(driver)
	local w = T.newWorld()
	local c = (driver and T.driver or T.rider)(w)
	T.settle(w)
	c.W.UI.OpenSettings()
	w:advance(1)
	return w, c, c.W.Mod("UI.Settings.Find"), c.W.Mod("UI.Settings.Panel"), c.W.UI
end
local function byId(list)
	local out = {}
	for _, r in ipairs(list) do
		ok(out[r.id] == nil, "one called " .. r.id)
		out[r.id] = r
	end
	return out
end

test("setshell data: the matches of plain rows: names first, every word typed must be there, and why one matched", function()
	local w, _, Find = player()
	local rows = {
		{ key = "sound", label = "Sounds", desc = "", tip = "Turns the volume down", y = 40 },
		{ key = "map", label = "Volume of the map", tip = "", y = 90 },
		{ key = "map", label = "Map pins", tip = "Where a driver stands", y = 10 },
		{ key = "riding", label = "Auto-accept", tip = "The volume of invites", y = 5, adv = true },
	}
	local function titles(find)
		local out = {}
		for i, r in ipairs(Find.Data({ find = find, rows = rows }).rows) do out[i] = r.title .. (#r.why > 0 and " (" .. table.concat(r.why, " ") .. ")" or "") end
		return table.concat(out, ", ")
	end
	eq(titles("volume"), "Volume of the map, Auto-accept (volume), Sounds (volume)", "its name first, then by their place")
	eq(titles("VOLUME down"), "Sounds (volume down)", "every word must be there")
	eq(titles("how do I turn the volume down?"), "Sounds (volume down)", "a question's own words are left out")
	eq(titles("zzqx"), "", "nothing")
	eq(titles("  "), "", "nothing typed")
	eq(titles("a.*%"), "", "signs are signs")
	local adv = Find.Data({ find = "auto-accept", rows = rows }).rows[1]
	eq(adv.where, "Riding · Advanced", "where it is, and that it needs Advanced mode")
	local many = {}
	for i = 1, 90 do many[i] = { key = "map", label = "Pin " .. i, y = i } end
	eq(#Find.Data({ find = "pin", rows = many }).rows, Find.L.most, "no more than the list holds")
	T.clean(w)
end)

test("setshell data: the home shows Driving to who drives, and every switch saves the setting its page shows", function()
	for _, driver in ipairs({ false, true }) do
		local w, c, Find, Panel, UI = player(driver)
		local home = byId(Find.Data("home").sections)
		eq(home.driving.hidden, not driver, "Driving")
		for _, id in ipairs({ "riding", "map", "sound", "window", "help", "bug" }) do ok(home[id] and not home[id].hidden and home[id].sub ~= "", id) end
		UI.Act(Panel, "pick", "map")
		eq(byId(Find.Data("home").sections).map.on, true, "the open section")
		for _, q in ipairs(Find.Data("home").switches) do
			for _ = 1, 2 do
				local was = byId(Find.Data("home").switches)[q.id].on
				ok(UI.Act(Find, "switch", { id = q.id, on = not was }) ~= false, q.id)
				eq(byId(Find.Data("home").switches)[q.id].on, not was, q.id .. " is saved")
				local t = UI.settings.controls[q.id]
				if t.on ~= nil then eq(t.on, not was, q.id .. ": the page's own switch follows") end
			end
		end
		eq(UI.Act(Find, "switch", { id = "nothing", on = true }), false, "a switch that is gone")
		T.clean(w)
	end
end)

test("setshell data: Help's page has every sentence, the address and its two rows", function()
	local w, c, _, Panel, UI = player()
	c.env.WuberHelperData = {} -- (the row for ideas is there only where the Wuber Helper runs)
	local d = Panel.Data("help")
	eq(#d.lines, #UI.HELP, "every sentence")
	eq(d.title, UI.HELP_TITLE, "the title")
	eq(d.address.url, c.W.UPDATE_URL, "the address")
	local rows = byId(d.rows)
	eq(rows.bug, nil, "the one way to the bug report is the first row of Settings")
	for _, id in ipairs({ "coach", "feedback" }) do ok(rows[id] and Panel.Acts[rows[id].act], id .. " does something") end
	T.clean(w)
end)
