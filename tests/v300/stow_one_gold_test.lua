-- Two Stowaways at one place: only the big one in the portal has the gold button, and both can be picked up.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

test("v300 stow one gold: the second one that is here has a quiet button", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Ratchet", kind = "town" }, { id = "c2", creature = "s2", place = "The Barrens" } })
	ok(S.OpenShelf(), "the page")
	w:advance(1.5)
	local styles = {}
	for _, o in ipairs(c.widgets) do
		if o.label and o.label.GetText and o.label:GetText() == "Pick it up" and o:IsVisible() then styles[#styles + 1] = tostring(o.style) end
	end
	table.sort(styles)
	eq(table.concat(styles, " "), "dark primary")
	T.clean(w)
end)
