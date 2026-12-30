-- "This week so far" counts a driver's verified summons from their very first one on, also after a /reload.
local T = ...
local test, eq = T.test, T.eq

local landed = 0
local function land(d)
	landed = landed + 1
	local name = "Rider Number" .. landed
	local key, list = d.W.Key(name), d.W.Drive.customers
	list[key] = { key = key, name = name, wuberRide = "r" .. landed, tries = 1, state = "arrived" }
	T.ok(d.W.Mod("Drive.Rank").heard(name, name, key, { "r" .. landed }), "control: counted")
	list[key] = nil
end
local function says(d)
	for _, l in ipairs(d.W.Mod("UI.Weekly").Data({ which = "this" }).lines) do
		local n = l.text:match("^Verified summons: (%d+)$")
		if n then return tonumber(n) end
	end
	return 0
end

test("v300 first week: a new driver's first summons count at once and after a reload", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(5)
	eq(says(d), 0, "none yet")
	for _ = 1, 3 do land(d) end
	eq(says(d), 3)
	d = w:reload(d)
	w:advance(5)
	eq(says(d), 3, "after a /reload")
	land(d)
	eq(says(d), 4)
	T.clean(w)
end)

test("v300 first week: whoever had summons before the week keeps only this week's", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { chars = { [T.ANITA:lower()] = { rank = { n = 42, seen = {} } } } } } })
	w:advance(5)
	eq(d.W.Drive.RankCount(), 42, "control")
	land(d)
	land(d)
	eq(says(d), 2)
	T.clean(w)
end)
