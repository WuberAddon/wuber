-- Letters of another alphabet bring their own font, and a moment later every text in it is set once more. The box the player types in is
-- left alone meanwhile (its cursor stays where it is) and has its turn when the typing is over.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 typing: the box with the cursor is not written anew; it is when the cursor leaves it", function()
	local w = T.newWorld()
	local c = T.rider(w)
	T.settle(w)
	local W = c.W
	W.UI.Toggle(true)
	w:advance(3)
	local Th = W.Theme
	local f = Th.Field(W.UI.state.win, 200, 34, { placeholder = "name" })
	f:SetPoint("CENTER", W.UI.state.win, "CENTER")
	local writes = {}
	local set = f.edit.SetText
	f.edit.SetText = function(self, text) writes[#writes + 1] = text return set(self, text) end
	local function written(what)
		local n = 0
		for _, text in ipairs(writes) do if text == what then n = n + 1 end end
		return n
	end
	f.edit:SetFocus()
	eq(f.edit:HasFocus(), true, "control: the cursor is in it")
	c:type(f.edit, "\208\152\208\178\208\176\208\189", false) -- (Ivan, in Russian)
	local typed = f:Text()
	eq(typed, "\208\152\208\178\208\176\208\189", "control: typed")
	writes = {}
	w:advance(5)
	Th.RefreshOne(f.edit)
	Th.RefreshText()
	eq(#writes, 0, "nothing is written into it while it is typed in")
	eq(f:Text(), typed)
	f.edit:ClearFocus()
	eq(written(""), 1, "the cursor is gone: set once more, so the letters are drawn right")
	eq(f:Text(), typed, "with the same words")
	writes = {}
	Th.RefreshOne(f.edit)
	eq(written(""), 1, "without the cursor: as every text")
	eq(f:Text(), typed)
	T.clean(w)
end)
