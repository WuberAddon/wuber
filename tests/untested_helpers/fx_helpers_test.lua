-- Tests for FX helpers that had no test of their own. Loaded by tests/run.lua (this folder is found by itself).

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeFlipbook(w)
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local parent = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	return c.W.FX.Flipbook(parent, "summon", 64)
end

test("SetSeed sets deterministic pos and rate within bounds", function()
	local w = T.newWorld()
	local f = makeFlipbook(w)
	ok(f and f.SetSeed, "flipbook exposes SetSeed")

	f:SetSeed("Anita Lift")
	local pos1, rate1 = f.pos, f.rate
	ok(type(pos1) == "number" and pos1 >= 0 and pos1 < f.def.count, "pos within frame count")
	eq(pos1, math.floor(pos1), "pos is an integer")
	ok(type(rate1) == "number" and rate1 >= 0.92 and rate1 <= 1.08, "rate within [0.92, 1.08]")

	f:SetSeed("Testchar")
	f:SetSeed("Anita Lift")
	eq(f.pos, pos1, "same seed reproduces pos")
	eq(f.rate, rate1, "same seed reproduces rate")
	T.clean(w)
end)

test("SetSeed handles nil, empty, and numeric seeds", function()
	local w = T.newWorld()
	local f = makeFlipbook(w)

	for _, seed in ipairs({ "", 0, 42 }) do
		f:SetSeed(seed)
		ok(f.pos >= 0 and f.pos < f.def.count, "pos valid for seed " .. tostring(seed))
		ok(f.rate >= 0.92 and f.rate <= 1.08, "rate valid for seed " .. tostring(seed))
	end

	f:SetSeed(nil)
	ok(f.pos >= 0 and f.pos < f.def.count, "pos valid for nil seed")
	ok(f.rate >= 0.92 and f.rate <= 1.08, "rate valid for nil seed")
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- (3.0.0) FX.PlayThanks, the card after a ride, is gone: tests/fx/play_thanks_test.lua asks that nothing comes in its place
test("PlayThanks is no helper of FX any more, and the rider's own gold still answers", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	eq(c.W.FX.PlayThanks, nil, "gone")
	eq(c.W.FX.PlayBeam, nil, "and the rider's own beam with it")
	eq(c.W.FX.RiderGold(), false, "an ordinary rider: no gold")
	T.clean(w)
end)
end

do
-- Tests of FX.RiderGold in Wuber/FX/Moments.lua.
local T = ...
local test, eq = T.test, T.eq

test("FX.RiderGold returns false for an ordinary player and true for VIG or Creator", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = "testchar"
	W.IsVig = function() return false end
	W.IsCreator = function() return false end
	eq(W.FX.RiderGold(), false, "ordinary player is not rider gold")

	W.IsVig = function(k) return k == "testchar" end
	eq(W.FX.RiderGold(), true, "VIG player is rider gold")

	W.IsVig = function() return false end
	W.IsCreator = function(k) return k == "testchar" end
	eq(W.FX.RiderGold(), true, "Creator player is rider gold")

	T.clean(w)
end)

test("FX.RiderGold falls back to W.Me when W.myKey is nil and returns false when both are nil", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = nil
	W.Me = function() return "anita lift" end
	W.IsVig = function(k) return k == "anita lift" end
	W.IsCreator = function() return false end
	eq(W.FX.RiderGold(), true, "uses W.Me() when W.myKey is nil")

	W.Me = function() return nil end
	eq(W.FX.RiderGold(), false, "returns false when W.myKey and W.Me() are nil")

	W.Me = nil
	eq(W.FX.RiderGold(), false, "returns false when W.myKey and W.Me are nil")

	T.clean(w)
end)

test("FX.RiderGold handles errors, missing predicates, and non-boolean truthy returns", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = "testchar"
	W.IsVig = function() error("boom") end
	W.IsCreator = function() return true end
	eq(W.FX.RiderGold(), true, "continues to IsCreator when IsVig errors")

	W.IsVig = nil
	W.IsCreator = function() return "yes" end
	eq(W.FX.RiderGold(), false, "requires strict true rather than a truthy string")

	W.IsCreator = nil
	eq(W.FX.RiderGold(), false, "returns false when neither predicate is a function")

	T.clean(w)
end)
end

do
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
end
