-- Tests for FX.Flipbook:SetStill: freezing/resuming animation, restFrame reset, boolean coercion, and idempotency.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeBook(c)
	local W = c.W
	W.db.fx, W.db.reduceMotion = nil, false
	W.FX.Refresh()
	local parent = W.UIParent or c.env.UIParent
	return W.FX.Flipbook(parent, "hourglass", 32)
end

test("SetStill: freezes and resumes flipbook animation", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local b = makeBook(c)
	ok(b, "flipbook created")

	w:advance(0.5)
	ok(b.pos > 0, "animates before SetStill(true)")

	b:SetStill(true)
	eq(b.still, true, "still flag set to true")
	eq(b.pos, 0, "pos resets to default restFrame 0")

	w:advance(0.5)
	eq(b.pos, 0, "holds still while SetStill(true) is active")

	b:SetStill(false)
	eq(b.still, false, "still flag cleared on false")
	w:advance(0.5)
	ok(b.pos > 0, "resumes animating after SetStill(false)")

	T.clean(w)
end)

test("SetStill: coerces nil and truthy inputs, respects restFrame, and is idempotent", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local b = makeBook(c)
	b.restFrame = 4

	w:advance(0.5)
	b:SetStill(1)
	eq(b.still, true, "truthy value coerced to boolean true")
	eq(b.pos, 4, "pos resets to restFrame when turned on")

	b.pos = 7
	b:SetStill(true)
	eq(b.pos, 7, "no-op when already still")

	b:SetStill(nil)
	eq(b.still, false, "nil coerced to boolean false")
	w:advance(0.5)
	ok(b.pos ~= 7, "resumes animating after SetStill(nil)")

	T.clean(w)
end)
