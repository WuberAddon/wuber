-- The number on the minimap button with the bell for any driver on: the open drivers that bell would ring for, wherever they go.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq = T.test, T.eq

test("v3 join9 minimap: the bell for any driver counts the drivers it would ring for; a bell for one place counts that place", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde", spot = "Booty Bay" })
	local W = r.W
	local function driver(name, dest, price, state)
		W.drivers[W.Key(name)] = { key = W.Key(name), name = name, addr = name, dest = dest, price = price, state = state or "open", heard = r.env.GetTime(), service = "summon" }
	end
	driver("Ann Reed", "Everlook", 30000)
	driver("Bea Moss", "Dire Maul", 30000)
	driver("Cal Pike", "Stormwind", 30000) -- (the other side's town)
	driver("Dan Oak", "Booty Bay", 30000) -- (where the player stands)
	driver("Eve Hill", "Everlook", 250000) -- (dearer than the bell tells of)
	driver("Fay Lane", "Everlook", 30000, "busy")
	local function shown()
		W.Fire("DRIVERS")
		w:advance(2)
		local b = r.env.WuberMinimapButton
		return b.count and b.count:IsShown() and tonumber(b.count:GetText()) or 0
	end
	eq(shown(), 0, "no bell")
	W.ToggleWatch(W.WATCH_ANY)
	eq(shown(), 2, "the bell for any driver: Ann and Bea")
	W.ToggleWatch(W.WATCH_ANY)
	eq(shown(), 0, "off again")
	W.ToggleWatch("Dire Maul")
	eq(shown(), 1, "a bell for one place")
	T.clean(w)
end)
