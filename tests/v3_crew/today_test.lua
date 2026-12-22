-- Version 3: the data says what today's crew page and wizard show, word for word, in the same state. This file goes when the
-- old drawing goes (the new drawing has its own check: every shown field, in the gallery).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

-- the words of data that stand on the page (not tooltips, reasons or the words of a bare switch or arrow)
local HIDDEN = { tip = true, off = true, id = true, act = true, arg = true, icon = true, dot = true, tone = true, subTone = true, iconTone = true,
	value = true, key = true, name = true, sure = true, fieldTip = true, hint = true, line = true, choice = true, back = true, switch = true,
	up = true, down = true }
local function words(v, out)
	for k, x in pairs(v) do
		if not HIDDEN[k] then
			if type(x) == "table" then words(x, out) elseif type(x) == "string" then out[#out + 1] = x end
		end
	end
	return out
end

local function compare(a, d, state)
	local shown = {}
	for _, s in ipairs(a:visibleTexts()) do shown[s] = true end
	local n = 0
	for _, s in ipairs(words(d, {})) do
		if s ~= "My own window" and s ~= "Add by name" and s ~= "Alert character" then -- (tooltip titles)
			n = n + 1
			ok(shown[s], state .. ": today's page does not say: " .. s .. "\nit says: " .. T.list(a:visibleTexts(), " | "))
		end
	end
	ok(n >= 5, state .. ": words were compared")
end

local function world(o)
	local w, a, W, DR = C.driver(o)
	T.openDrive(a)
	return w, a, W, DR
end

test("v3 crew: the data says today's crew page word for word (captain with every kind of member, stations, split; alone; member)", function()
	local w, a, W, DR = world({ crew = { { T.BEA, "lock" }, { T.CAL, "helper", false }, { "Hal Birch", "lock" } },
		group = { T.BEA, T.CAL, "Dan Pike", "Eve Moss" } })
	W.SetAdvanced(true)
	DR.offers["eve moss"] = { state = "noapp", name = "Eve Moss", at = 0 }
	DR.Stations = function() return { { place = "Orgrimmar", open = true, ready = true, summoners = { "bea jones" }, helpers = { "x" } },
		{ place = "Undercity", open = false, away = true, summoners = {}, helpers = {} } } end
	local Mod = C.crewMod(a)
	W.Driver.ShowScreen("crew") w:advance(1)
	compare(a, Mod.Data({}), "captain")
	W.Char().captain = T.BEA
	W.Driver.ShowScreen("crew") w:advance(1)
	compare(a, Mod.Data({}), "member")
	T.clean(w)
	w, a, W = world({ class = "MAGE" })
	W.Driver.ShowScreen("crew") w:advance(1)
	compare(a, C.crewMod(a).Data({}), "alone")
	T.clean(w)
end)

test("v3 wizard: the data says today's three steps word for word", function()
	local w, a, W, DR = world({ crew = { { T.BEA, "lock" }, { T.CAL, "lock", false } }, group = { T.BEA, T.CAL, "Dan Pike", "Eve Moss" } })
	DR.offers["eve moss"] = { state = "noapp", name = "Eve Moss", at = 0 }
	local Mod = C.wizardMod(a)
	W.Driver.ShowScreen("wizard") w:advance(1)
	local old = W.Driver.ui.subs.wizard
	Mod.Acts.open()
	for step = 1, 3 do
		eq(old.step, step)
		compare(a, Mod.Data({ page = Mod.page }), "step " .. step)
		if step == 2 then a:clickOn(old.skip) else a:clickOn(old.next) end
		if step < 3 then Mod.Acts.next(step) end
		w:advance(1)
	end
	T.clean(w)
	-- Just me, with an empty board
	w, a, W = world({ chr = { wizard = true } })
	Mod = C.wizardMod(a)
	W.Driver.ShowScreen("wizard") w:advance(1)
	Mod.Acts.open()
	eq(Mod.page.choice, "solo")
	a:clickOn(W.Driver.ui.subs.wizard.next) Mod.Acts.next(1) w:advance(1)
	compare(a, Mod.Data({ page = Mod.page }), "just me")
	T.clean(w)
end)
