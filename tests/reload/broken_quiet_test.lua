-- The proof goes red on copies where a button is silently gone, or breaks on a screen no ride passes (tests/lib/reload_broken.lua, docs/RELOAD-PROOF.md).
local T = ...
local test, ok = T.test, T.ok
local B = dofile(T.dir .. "/lib/reload_broken.lua")(T)
local copy, red, Clicks = B.copy, B.red, B.Clicks
local FROM, USE, ASK, BACK = B.FROM, B.USE, B.ASK, B.BACK

-- no error at all: the big button is simply not made any more, because what makes it moved into the new file
test("reload broken: a button that is silently gone, without any Lua error, is caught", function()
	local dir = copy("Drive/Button.lua", "function DR.BuildButton()\n", "function DR.BuildButton()\n\tif not W.ReloadNew then return end\n", USE)
	red({ who = "driver", at = "group", dir = dir }, "WuberDriveButton")
end)

test("reload broken: a click on a screen no ride passes is caught by the walk over every button", function()
	local bad = Clicks.walk(FROM, "settings1", copy(BACK[1], BACK[2], BACK[3], USE))
	ok(#bad > 0 and table.concat(bad, "\n"):find("ReloadNew", 1, true), "caught: " .. table.concat(bad, "\n"))
	bad = Clicks.walk(FROM, "settings1", copy(BACK[1], BACK[2], BACK[3], ASK))
	ok(#bad == 0, "the copy that asks first passes: " .. table.concat(bad, "\n"))
end)
