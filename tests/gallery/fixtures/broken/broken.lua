-- For tests/gallery/gallery_test.lua: a declaration with a typing mistake must stop the run, never be skipped.
return {
	id = "broken",
	files = { "UI/Rider/Trips.lua" },
	open = function() end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	stats = { { id = "empty" } },
}
