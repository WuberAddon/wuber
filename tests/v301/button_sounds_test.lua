-- 3.0.1: "Button sounds" (Settings, Sound and effects) turns off the pop of a button and nothing else.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

test("button sounds: off, a click makes no sound; every other sound still plays; on again, it pops", function()
	local ctx = Lib.newWorld()
	local w, c = ctx.w, ctx.c
	local W = c.W
	local function plays(which)
		local n = #c.sounds
		W.Sound(which)
		return #c.sounds > n
	end
	eq(W.db.clickSound, true, "on for everybody at first")
	ok(plays("click"), "a click pops")
	W.db.clickSound = false
	ok(not plays("click"), "off: a click is silent")
	for which in pairs(W.SOUND) do
		if which ~= "click" then ok(plays(which), which .. " still plays") end
	end
	W.db.clickSound = nil
	ok(plays("click"), "saved data without the switch: it pops as before")
	W.db.clickSound = true
	ok(plays("click"), "on again")
	eq(#w.errors, 0, "no Lua errors")
end)
