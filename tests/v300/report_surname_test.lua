-- What a player sends as a report names nobody, also when Wuber holds the name only with its realm behind it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 report surname: a name known with its realm is taken out whole, both words", function()
	local w = T.newWorld()
	local W = T.rider(w, "Pat Rider", {}).W
	w:advance(5)
	eq(W.ScrubNames("whisper from Dan Miller: hi", "Dan Miller-CAMWOWEU4Realm7PvE"), "whisper from <name>: hi")
	eq(W.ScrubNames("Dan-Miller, dan miller and Danny", "Dan Miller-CAMWOWEU4Realm7PvE"), "<name>, <name> and Danny", "every spelling")
	eq(W.NameScrubber("Dan Miller-CAMWOWEU4Realm7PvE", nil, true)("Dan Miller, Dan and dan miller-CAMWOWEU4Realm7PvE"), "player 1, player 1 and player 1", "one player, one number")
	T.clean(w)
end)

test("v300 report server: a server whose type is built in is no guess", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider", { prepare = function(env) env.UnitGUID = function(u) return u == "player" and ("Player-%d-%s"):format(6842, "0A1B2C3D") or nil end end })
	w:advance(20)
	local line = c.W.UI.Bug.Report():match("server %d+, server type[^\n]+")
	eq(line and line:match("^server %d+, server type %S+ %([^)]+%)"), "server 6842, server type EU-PvP (known for this server)")
	T.clean(w)
end)
