-- The proof goes red on copies that break while they load or on a click of the ride (tests/lib/reload_broken.lua, docs/RELOAD-PROOF.md).
local T = ...
local test = T.test
local B = dofile(T.dir .. "/lib/reload_broken.lua")(T)
local copy, red, green = B.copy, B.red, B.green
local NEW, EXTRA, USE, ASK, LOAD, STARS = B.NEW, B.EXTRA, B.USE, B.ASK, B.LOAD, B.STARS

test("reload broken: an old file that needs a new file while it loads is caught at once, for the driver and for the rider", function()
	local dir = copy(LOAD[1], LOAD[2], LOAD[3], USE)
	red({ who = "driver", at = "group", dir = dir }, "a file of the new version stopped while it loaded")
	red({ who = "rider", at = "box", dir = dir }, "a file of the new version stopped while it loaded")
end)

test("reload broken: the same file passes when it asks for the new part first", function()
	green({ who = "driver", at = "group", dir = copy(LOAD[1], LOAD[2], LOAD[3], ASK) })
end)

test("reload broken: an old file that needs a new file only on a click late in the ride is caught at that click", function()
	red({ who = "rider", at = "asking", dir = copy(STARS[1], STARS[2], STARS[3], USE) }, "ReloadNew")
end)

test("reload broken: the click passes when it asks for the new part first, and also when the game knows the new file", function()
	green({ who = "rider", at = "asking", dir = copy(STARS[1], STARS[2], STARS[3], ASK) })
	local extra = { NEW }
	for _, f in ipairs(EXTRA) do extra[#extra + 1] = f end
	green({ who = "rider", at = "asking", dir = copy(STARS[1], STARS[2], STARS[3], USE), extra = extra })
end)
