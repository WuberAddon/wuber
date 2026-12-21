local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle para growCut retry does not reset SetMaxLines or double-grow height", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local W = a.W
	local Screens = W.Mod("UI.Driver.Screens")
	local parent = a.env.CreateFrame("Frame")
	local fs = Screens.para(parent, "body", "muted", 200)
	local maxLinesLog = {}
	local origSetMaxLines = fs.SetMaxLines
	fs.SetMaxLines = function(self, n)
		maxLinesLog[#maxLinesLog + 1] = n
		if origSetMaxLines then return origSetMaxLines(self, n) end
	end
	fs.IsTruncated = function() return true end

	fs:SetText("A line of text that stays truncated.")
	local hAfterSet = fs.paraH
	local countAfterSet = #maxLinesLog
	local maxAfterSet = maxLinesLog[countAfterSet]

	w:advance(0.2)

	eq(fs.paraH, hAfterSet, "delayed retry must not grow paraH past the 3-line cap")
	for i = countAfterSet + 1, #maxLinesLog do
		ok(maxLinesLog[i] >= maxAfterSet, "delayed retry must not lower SetMaxLines below " .. tostring(maxAfterSet))
	end
	T.clean(w)
end)
