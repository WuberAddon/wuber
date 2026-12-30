-- Driver: the names behind Skip and Gift ride, when there are several riders (UI/Driver/Mini.lua, D.ShowNames). Opened with a click on the
-- button, beside the small console (mini.lua has that one, and the made-up riders).
local HERE = debug.getinfo(1, "S").source:match("^@(.*)[/\\]") or "tests/gallery/screens"
local M = dofile(HERE .. "/mini.lua")
local TWO = { { name = "Eve Night", state = "joined" }, { name = "Dan Rider", state = "arrived", castAt = 5, price = 20000 } }
local THREE = { { name = "Ivy Moss", state = "joined" }, { name = "Eve Night", state = "waiting", castAt = 9 }, { name = "Dan Rider", state = "arrived", castAt = 5, price = 20000 } }
local MANY = {}
for i, name in ipairs({ "Dan Rider", "Eve Night", "Gus Hill", "Ivy Moss", "Cal Brown", "Zep Ash", "Bob Stone", "Mia Runner", "Nia Walker", "Tom Reed" }) do
	MANY[i] = { name = name, state = i == 1 and "arrived" or i < 4 and "joined" or "queued", castAt = i == 1 and 5 or nil }
end
local function press(which)
	return function(g)
		g.click(g.env.WuberDriveMini[which])
		g.wait(1)
	end
end
return {
	id = "mini_names",
	title = "The names behind Skip and Gift ride",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Mini.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 120 },
	data = M.data,
	open = M.open,
	frame = function(g) return g.env.WuberNames end,
	states = {
		{ id = "gift", title = "Gift ride: one landed, one waits", data = { riders = TWO }, after = press("gift"), shows = { "Gift this ride", { "Dan", part = true }, { "Eve", part = true } } },
		{ id = "skip", title = "Skip: the same two", data = { riders = TWO }, after = press("skip"), shows = { "Skip this rider", { "Dan", part = true }, { "Eve", part = true } } },
		{ id = "three", title = "Gift ride: three riders", data = { riders = THREE }, after = press("gift"), shows = { "Gift this ride", { "Eve", part = true }, { "Dan", part = true }, { "Ivy", part = true } } },
		{ id = "simple", title = "in Simple", data = { simple = true, riders = TWO }, after = press("gift"), shows = { "Gift this ride" } },
		{ id = "many", title = "more riders than it lists", data = { riders = MANY }, after = press("skip"), shows = { "Skip this rider", "+%d more in Wuber's Drive tab" } },
		{ id = "small", title = "the small size", data = { size = 0.8, riders = TWO }, after = press("gift"), shows = { "Gift this ride" } },
		{ id = "large", title = "the large size", data = { size = 1.25, riders = THREE }, after = press("skip"), shows = { "Skip this rider" } },
	},
}
