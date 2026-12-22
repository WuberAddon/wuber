-- For tests/gallery/gallery_test.lua: a declaration that names a file many screens are drawn with. It must not narrow what that file checks.
return {
	id = "kit",
	files = { "UI/Kit.lua" },
	open = function(g) g.UI.SelectTab("Trips") end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	states = { { id = "empty" } },
}
