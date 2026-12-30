-- tests/v3_engine/unused_functions_test.lua: local functions nothing calls are gone, and the public names nothing in Wuber calls
-- stay: another addon, a macro or the Lab may (a public name never disappears).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v3 engine: the unused local functions are gone", function()
	local _, root = T.H.tocFiles("Wuber")
	for file, name in pairs({ ["Drive/Bell.lua"] = "local function glowName", ["Net/Rings.lua"] = "local function eachRow",
		["UI/Driver/Build.lua"] = "setShown_unused", ["UI/Driver/Screens.lua"] = "local function label(",
		["UI/Rider/Confirm.lua"] = "backHeader" }) do
		local f = assert(io.open(root .. "/" .. file, "rb"))
		local text = f:read("*a")
		f:close()
		ok(#text > 1000, "control: " .. file .. " was read")
		ok(not text:find(name, 1, true), file .. " has " .. name)
	end
end)

test("v3 engine: the unused public names still answer", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W = d.W
	local D = W.Mod("UI.Driver.Console").D or W.Driver
	for name, fn in pairs({ ["T.SolidTip"] = W.Theme.SolidTip, ["UI.EndSize"] = W.UI.EndSize, ["UI.DriveSlot"] = W.UI.DriveSlot,
		["D.SkipTip"] = D.SkipTip, ["D.GiftTip"] = D.GiftTip, ["FX.Motion.CellCoords"] = W.FX.Motion.CellCoords }) do
		eq(type(fn), "function", name)
	end
	local l, r, t, b = W.FX.Motion.CellCoords(0)
	ok(l < r and t < b, "FX.Motion.CellCoords gives a cell")
	T.clean(w)
end)
