-- Tests for DR.PumpLines in Wuber/Drive/AutoLines.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("drive.autolines: PumpLines skips when all lines are off", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	for _, kind in ipairs(DR.LINE_KINDS) do
		DR.SetLineOn(kind, false)
	end

	local sellingCalls = 0
	local origSelling = DR.Selling
	DR.Selling = function()
		sellingCalls = sellingCalls + 1
		return true
	end

	DR.PumpLines()
	eq(sellingCalls, 0, "Selling is not checked when every line kind is off")

	DR.Selling = origSelling
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("drive.autolines: PumpLines skips when not selling", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	DR.SetLineOn(DR.LINE_KINDS[1], true)

	local modeCalls = 0
	local origSelling, origModeNow = DR.Selling, DR.ModeNow
	DR.Selling = function() return false end
	DR.ModeNow = function()
		modeCalls = modeCalls + 1
		return "party"
	end

	DR.PumpLines()
	eq(modeCalls, 0, "ModeNow is not checked when not selling")

	DR.Selling, DR.ModeNow = origSelling, origModeNow
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("drive.autolines: PumpLines skips in raid mode and runs cleanly when active", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	DR.SetLineOn(DR.LINE_KINDS[1], true)

	local origSelling, origModeNow = DR.Selling, DR.ModeNow
	DR.Selling = function() return true end

	DR.ModeNow = function() return "raid" end
	DR.PumpLines()
	eq(#w.errors, 0, "raid mode returns without errors")

	DR.ModeNow = function() return "party" end
	DR.PumpLines()
	eq(#w.errors, 0, "active non-raid mode pumps empty queue without errors")

	DR.Selling, DR.ModeNow = origSelling, origModeNow
	T.clean(w)
end)
