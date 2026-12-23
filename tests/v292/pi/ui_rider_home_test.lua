local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi FillPlaceChips does not duplicate a place chip with different casing", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local KitMod = c.W.Mod("UI.Kit")
	local row = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	row:SetSize(360, 30)
	row.list = {}
	local s = { chips = row }

	KitMod.ui.filter = { place = "orgrimmar" }
	c.W.UI.FillPlaceChips(s, {
		{ dest = "Orgrimmar", state = "open" },
	})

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
