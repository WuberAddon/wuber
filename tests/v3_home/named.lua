-- The names the older tests use for the parts of the drivers' list on Ride home: s.rows (with s.rows.rows, from the top down), s.listBar,
-- s.listFoot and s.forYou. In 3.0.0 the list, its chips and its foot are blocks that
-- UI.Rider.ListBar makes and the page only places, so they are found here by what is in them.
-- dofile it, and call it again after each redraw that may have brought a part: named(W) -> s, Ride home's table
return function(W)
	local s = W.UI.state.screens.home
	for _, f in ipairs({ s.content:GetChildren() }) do
		if f.sort and f.free then s.listBar = f elseif f.places and f.recent and f.show then s.listFoot = f elseif f.chips then s.forYou = f end
	end
	local _, one = next(W.UI.state.cards)
	local list = one and one:GetParent()
	if list and (not s.rows or s.rowsFound) then
		local rows = {}
		for _, row in pairs(W.UI.state.cards) do rows[#rows + 1] = row end
		table.sort(rows, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
		s.rows, s.rowsFound, list.rows = list, true, rows
	end
	return s
end
