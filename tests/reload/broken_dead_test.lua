-- The proof goes red on a copy where a button of a screen no ride passes does nothing any more (tests/lib/reload_broken.lua, docs/RELOAD-PROOF.md).
local T = ...
local test, ok = T.test, T.ok
local B = dofile(T.dir .. "/lib/reload_broken.lua")(T)
local copy, Clicks = B.copy, B.Clicks
local FROM, USE = B.FROM, B.USE

test("reload broken: a button that does nothing any more, without any Lua error, is caught by the walk", function()
	local bad = Clicks.walk(FROM, "settings1", copy("UI/Settings/Find.lua", "	safeScript(b, \"OnClick\", function(self)\n",
		"	safeScript(b, \"OnClick\", function(self)\n		if not W.ReloadNew then return end\n", USE))
	ok(#bad > 0 and table.concat(bad, "\n"):find("My time is worth <Button> @Find.lua did nothing the player can see", 1, true), "caught: " .. table.concat(bad, "\n"))
end)
