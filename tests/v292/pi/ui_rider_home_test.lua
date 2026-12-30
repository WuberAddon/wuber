local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi FillPlaceChips does not duplicate a place chip with different casing", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	holder:SetSize(360, 100)
	holder:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)

	c.W.DriversSorted = function() return { { key = "mia", dest = "Orgrimmar", state = "open" } } end
	c.W.UI.BlockArg("home", { place = "orgrimmar" })
	local part = c.W.UI.BlockPart("home", "search", holder) -- (3.0.0: the chips stand in the page's block "search")
	part:Fit(328)
	local row = part.chips

	local shown = {}
	for _, chip in ipairs(row.list) do
		if chip:IsShown() then
			shown[#shown + 1] = chip.place or "ALL"
		end
	end
	eq(#shown, 2, "expected only All and Orgrimmar chips, got: " .. table.concat(shown, ", "))
	eq(shown[1], "ALL")
	eq(shown[2], "Orgrimmar")
	ok(row.list[2].on == true and row.list[1].on == false, "Orgrimmar chip should be selected, and it alone")
	T.clean(w)
end)
