-- Tests for Theme and Core helpers that had no test of their own. Loaded by tests/run.lua (this folder is found by itself).

do
-- Tests for T.RefreshShown in Wuber/Theme/Tokens.lua.
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countSetText(fs)
	local n = 0
	local orig = fs.SetText
	fs.SetText = function(self, ...)
		n = n + 1
		return orig(self, ...)
	end
	return function() return n end
end

test("theme.tokens: RefreshShown refreshes shown strings and skips hidden ones", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th, env = c.W.Theme, c.env

	local shownFrame = env.CreateFrame("Frame", nil, env.UIParent)
	shownFrame:Show()
	local hiddenFrame = env.CreateFrame("Frame", nil, env.UIParent)
	hiddenFrame:Hide()

	local shownFs = Th.Text(shownFrame, "body", "white", "LEFT", "regular")
	shownFs:SetText("Anita Lift")
	local hiddenFs = Th.Text(hiddenFrame, "body", "white", "LEFT", "regular")
	hiddenFs:SetText("Testchar")

	local shownCount = countSetText(shownFs)
	local hiddenCount = countSetText(hiddenFs)

	Th.RefreshShown()

	ok(shownCount() >= 1, "shown fontstring is re-set by RefreshShown")
	eq(shownFs:GetText(), "Anita Lift", "shown fontstring preserves its text")
	eq(hiddenCount(), 0, "hidden fontstring is skipped by RefreshShown")

	hiddenFrame:Show()
	Th.RefreshShown()
	ok(hiddenCount() >= 1, "newly shown fontstring is refreshed on next RefreshShown")
	eq(hiddenFs:GetText(), "Testchar", "newly shown fontstring preserves its text")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("theme.tokens: RefreshShown handles empty text and empty world cleanly", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th, env = c.W.Theme, c.env

	Th.RefreshShown()

	local frame = env.CreateFrame("Frame", nil, env.UIParent)
	frame:Show()
	local emptyFs = Th.Text(frame, "body", "white", "LEFT", "regular")
	emptyFs:SetText("")

	Th.RefreshShown()
	eq(emptyFs:GetText(), "", "empty shown fontstring stays empty")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("PioneerLabel returns nil for nil, empty, or unknown kind", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	eq(Th.PioneerLabel(nil), nil, "nil nameOrKey without kind returns nil")
	eq(Th.PioneerLabel(""), nil, "empty nameOrKey without kind returns nil")
	eq(Th.PioneerLabel("Testchar", "not_a_pioneer_kind"), nil, "unknown explicit kind returns nil")
	eq(Th.PioneerLabel(nil, "not_a_pioneer_kind"), nil, "nil name with unknown kind returns nil")

	T.clean(w)
end)

test("PioneerLabel returns spec word for known pioneer kinds", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	ok(type(Th.PIONEER) == "table" and Th.PIONEER.driver ~= nil, "PIONEER.driver spec exists")
	eq(Th.PioneerLabel(nil, "driver"), Th.PIONEER.driver.word, "driver with nil name falls back to spec.word")

	for kind, spec in pairs(Th.PIONEER) do
		if kind ~= "driver" then
			eq(Th.PioneerLabel("Testchar", kind), spec.word, kind .. ": returns spec.word")
		end
	end

	T.clean(w)
end)

test("PioneerLabel formats driver number when PioneerNo returns positive", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origPioneerNo = c.W.PioneerNo

	c.W.PioneerNo = function(name)
		if name == "Anita Lift" then return 12 end
		if name == "Testchar" then return 0 end
		error("boom")
	end

	eq(Th.PioneerLabel("Anita Lift", "driver"), c.W.Lf("Pioneer Driver No. %d", 12), "positive PioneerNo formats driver number")
	eq(Th.PioneerLabel("Testchar", "driver"), Th.PIONEER.driver.word, "zero PioneerNo falls back to spec.word")
	eq(Th.PioneerLabel("Other", "driver"), Th.PIONEER.driver.word, "erroring PioneerNo falls back to spec.word")

	c.W.PioneerNo = origPioneerNo
	T.clean(w)
end)
end

do
-- Tests T.HoldLayout return values across layoutHold states and group inputs.
local T = ...
local test, eq = T.test, T.eq

test("HoldLayout returns false when layoutHold is zero or negative", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	Th.layoutHold = 0
	eq(Th.HoldLayout("groupA"), false, "zero layoutHold returns false")

	Th.layoutHold = -1
	eq(Th.HoldLayout("groupA"), false, "negative layoutHold returns false")

	T.clean(w)
end)

test("HoldLayout returns false for nil group even when active", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	Th.layoutHold = 1
	eq(Th.HoldLayout(nil), false, "nil group returns false when layoutHold > 0")

	T.clean(w)
end)

test("HoldLayout returns true for new, repeated, and table groups when active", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	Th.layoutHold = 1
	eq(Th.HoldLayout("groupA"), true, "string group returns true")
	eq(Th.HoldLayout("groupA"), true, "repeated group returns true")

	local frameGroup = {}
	eq(Th.HoldLayout(frameGroup), true, "table group returns true")
	eq(Th.HoldLayout(frameGroup), true, "repeated table group returns true")

	T.clean(w)
end)
end

do
-- Tests of Theme.Tokens T.Roomy screen-height normalization.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("roomy: interpolates between SHARE_SHORT and SHARE_TALL", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	ok(type(Th.SHARE_SHORT) == "number" and type(Th.SHARE_TALL) == "number" and Th.SHARE_TALL > Th.SHARE_SHORT,
		"SHARE_TALL is greater than SHARE_SHORT")

	local _, defaultH = origScreenSize()
	if defaultH and defaultH > 0 then
		local r = Th.Roomy()
		ok(type(r) == "number" and r >= 0 and r <= 1, "default Roomy() is in [0, 1]")
	end

	Th.ScreenSize = function() return 1280, Th.SHARE_SHORT end
	eq(Th.Roomy(), 0, "height at SHARE_SHORT returns 0")

	Th.ScreenSize = function() return 1280, Th.SHARE_TALL end
	eq(Th.Roomy(), 1, "height at SHARE_TALL returns 1")

	Th.ScreenSize = function() return 1280, (Th.SHARE_SHORT + Th.SHARE_TALL) / 2 end
	ok(math.abs(Th.Roomy() - 0.5) < 1e-6, "midpoint height returns 0.5")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)

test("roomy: clamps heights outside [SHARE_SHORT, SHARE_TALL]", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	Th.ScreenSize = function() return 800, 1 end
	eq(Th.Roomy(), 0, "very small positive height clamps to 0")

	Th.ScreenSize = function() return 2560, Th.SHARE_TALL + 500 end
	eq(Th.Roomy(), 1, "height above SHARE_TALL clamps to 1")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)

test("roomy: returns nil for nil, zero, or negative height", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origScreenSize = Th.ScreenSize

	Th.ScreenSize = function() return 1280, nil end
	eq(Th.Roomy(), nil, "nil height returns nil")

	Th.ScreenSize = function() return 1280, 0 end
	eq(Th.Roomy(), nil, "zero height returns nil")

	Th.ScreenSize = function() return 1280, -100 end
	eq(Th.Roomy(), nil, "negative height returns nil")

	Th.ScreenSize = origScreenSize
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("PlaceWireText returns empty string for non-string and empty input", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	eq(W.PlaceWireText(nil), "", "nil returns empty string")
	eq(W.PlaceWireText(123), "", "number returns empty string")
	eq(W.PlaceWireText(true), "", "boolean returns empty string")
	eq(W.PlaceWireText({}), "", "table returns empty string")
	eq(W.PlaceWireText(""), "", "empty string returns empty string")

	T.clean(w)
end)

test("PlaceWireText returns wire string for known place and input for unknown", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	local wire = W.PlaceWire("Orgrimmar")
	ok(type(wire) == "string" and wire ~= "", "Orgrimmar has a wire string")
	eq(W.PlaceWireText("Orgrimmar"), wire, "known place returns its wire string")

	local unknown = "Totally Unknown Spot"
	eq(W.PlaceWireText(unknown), unknown, "unknown place falls back to original text")

	T.clean(w)
end)

test("PlaceWireText falls back to input when PlaceWire returns non-string", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	local orig = W.PlaceWire
	W.PlaceWire = function() return nil end
	eq(W.PlaceWireText("Orgrimmar"), "Orgrimmar", "falls back when PlaceWire returns nil")

	W.PlaceWire = function() return 42 end
	eq(W.PlaceWireText("Orgrimmar"), "Orgrimmar", "falls back when PlaceWire returns non-string")

	W.PlaceWire = function() return "wire-code" end
	eq(W.PlaceWireText("Orgrimmar"), "wire-code", "returns string when PlaceWire returns string")

	W.PlaceWire = orig
	T.clean(w)
end)
end
