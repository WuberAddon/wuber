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
