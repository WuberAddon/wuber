-- Cases taken out of tests/r56/home_faction_capitals_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq = T.test, T.eq
local TESTCHAR = T.TESTCHAR

local ALLIANCE = "Stormwind, Ironforge, Darnassus"
local HORDE = "Orgrimmar, Undercity, Thunder Bluff"

local function home(w, faction, advanced)
	local r = T.rider(w, TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false, advanced = advanced } } })
	r.env.UnitFactionGroup = function() return faction, faction end
	w:advance(15)
	r.W.SetAdvanced(advanced)
	r.W.AlreadyAt = function() return nil end -- stub: the real one reads where the player stands; here no capital is "here"
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	w:advance(1)
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
	return r.W.UI.state.screens.home
end

local function tilePlaces(s)
	local out = {}
	for i = 1, 3 do out[#out + 1] = s.where.tiles[i].place end
	return table.concat(out, ", ")
end

for _, side in ipairs({ { "Alliance", ALLIANCE }, { "Horde", HORDE } }) do
	local faction, capitals = side[1], side[2]

	test("Home's 'Where to?' tiles fall back on the " .. faction .. " capitals (" .. faction .. " rider)", function()
		local w = T.newWorld()
		local s = home(w, faction, false)
		eq(tilePlaces(s), capitals, "the three place tiles")
		T.clean(w)
	end)

	test("empty Home watches the first " .. faction .. " capital with nothing seen today (" .. faction .. " rider)", function()
		local w = T.newWorld()
		local s = home(w, faction, true)
		eq(s.empty.watch.place, capitals:match("^[^,]+"), "the place 'Tell me when a driver opens' watches")
		T.clean(w)
	end)
end
