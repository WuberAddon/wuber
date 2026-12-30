-- Version 3, the crew page, the setup and "Ask for clickers": every word of the data stands on the page, in every state. It took over from
-- today_test.lua (retired.txt), which asked the same of the old drawing. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

-- not words of the page: tooltips, reasons, questions, colours, keys, and the names of bare switches and arrows
local HIDDEN = { tip = true, off = true, id = true, act = true, arg = true, icon = true, dot = true, tone = true, subTone = true, iconTone = true,
	value = true, key = true, name = true, sure = true, fieldTip = true, line = true, choice = true, back = true, switch = true,
	up = true, down = true, keys = true }
-- the first line of a tooltip, where the button or the box says something else
local TIP_TITLE = { ["My own window"] = true, ["Add by name"] = true, ["Alert character"] = true }
local function words(v, out, at)
	for k, x in pairs(v) do
		if not HIDDEN[k] then
			if type(x) == "table" then words(x, out, at .. "." .. tostring(k)) elseif type(x) == "string" and not TIP_TITLE[x] then out[#out + 1] = { x, at .. "." .. k } end
		end
	end
	return out
end
local function compare(a, d, state, least)
	local shown, n = {}, 0
	-- (parts that do not fit beside each other stand on lines of their own, and the dot between them goes: the same words)
	for _, s in ipairs(a:visibleTexts()) do shown[s], shown[(s:gsub("\n", " · "))] = true, true end
	for _, s in ipairs(words(d, {}, "data")) do
		n = n + 1
		ok(shown[s[1]], state .. ": the page does not say " .. s[2] .. ": " .. s[1])
	end
	ok(n >= least, state .. ": only " .. n .. " words were compared")
end
local function world(o)
	local w, a, W, DR = C.driver(o)
	W.db.coach, W.db.sizeAsked = true, true
	T.openDrive(a)
	return w, a, W, DR
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 crew words: the crew page says all of its data: every kind of member, stations, the split; a member; alone", function()
	local w, a, W, DR = world({ crew = { { T.BEA, "lock" }, { T.CAL, "helper", false }, { "Hal Birch", "lock" } }, group = { T.BEA, T.CAL, "Dan Pike", "Eve Moss" } })
	W.SetAdvanced(true)
	DR.BookShareOn = function() return true end
	DR.offers["eve moss"] = { state = "noapp", name = "Eve Moss", at = 0 }
	DR.Stations = function() return { { place = "Orgrimmar", open = true, ready = true, summoners = { "bea jones" }, helpers = { "x" } },
		{ place = "Undercity", open = false, away = true, summoners = {}, helpers = {} } } end
	W.Driver.ShowScreen("crew") w:advance(1)
	local v = W.Driver.ui.subs.crew
	compare(a, v.data, "captain", 25)
	W.Char().captain = T.BEA
	W.Driver.ShowScreen("crew") w:advance(1)
	compare(a, v.data, "member", 6)
	done(w)
	w, a, W = world({ class = "MAGE" })
	W.Driver.ShowScreen("crew") w:advance(1)
	compare(a, W.Driver.ui.subs.crew.data, "alone", 8)
	done(w)
end)

test("v3 crew words: the setup says all of its data: with friends, alone, another class, and Who summons?", function()
	local w, a, W, DR = world({ crew = { { T.BEA, "lock" }, { T.CAL, "lock", false } }, group = { T.BEA, T.CAL, "Dan Pike", "Eve Moss" } })
	DR.offers["eve moss"] = { state = "no", name = "Eve Moss", at = 0 }
	a.env.IsInGuild = function() return true end
	W.Driver.ShowScreen("wizard") w:advance(1)
	local v = W.Driver.ui.subs.wizard
	ok(#v.data.people >= 2, "control: friends stand on it") compare(a, v.data, "friends", 8)
	DR.SetOpt("chooseCaster", true)
	W.Driver.ShowScreen("console") w:advance(1)
	W.Driver.ShowScreen("wizard", 3) w:advance(1)
	eq(v.step, 3) compare(a, v.data, "who", 10)
	done(w)
	for _, class in ipairs({ "WARLOCK", "WARRIOR" }) do
		w, a, W = world({ class = class })
		W.Driver.ShowScreen("wizard") w:advance(1)
		compare(a, W.Driver.ui.subs.wizard.data, class .. " alone", 3)
		done(w)
	end
end)
