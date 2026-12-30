-- (3.0.0) The question "Which server type are you on?" as a player meets it: a row on Ride home; a click on it brings the choices under it.
-- local Row = assert(loadfile(T.dir .. "/ruleset/realm_row.lua"))()(T)
return function(T)
	local Row = {}
	-- whether it can be seen, and its frame: row, region, types, notNow (nil before it first stood there)
	function Row.shows(c)
		local f = c.W.Mod("UI.Bird").RealmAskCard()
		return f ~= nil and T.H.visible(f.row) == true, f
	end
	function Row.unfold(w, c)
		local up, f = Row.shows(c)
		T.ok(up, "the question's row is on Ride home (" .. tostring(c.W.Mod("UI.Bird").RealmAskWhy()) .. ")")
		if not T.H.visible(f.notNow) then
			c:clickOn(f.row)
			w:advance(0.5)
		end
		T.ok(T.H.visible(f.notNow), "a click brings the choices")
		return f
	end
	-- a tap on "EU" or "US", on a type (PvE, PvP, RP, RPPvP, HC) or on "Not now"
	function Row.tap(w, c, what)
		local f = Row.unfold(w, c)
		if what == "EU" or what == "US" then T.ok(c:clickText(what), what) else c:clickOn(what == "Not now" and f.notNow or f.types[what]) end
		w:advance(0.5)
		return f
	end
	-- the region lit (nil: none), and the types marked, as "EU" and "PvP" (the violet pill)
	function Row.lit(f)
		local marked = {}
		for id, b in pairs(f.types) do if b.style == "violet" then marked[#marked + 1] = id end end
		table.sort(marked)
		return f.region.value, table.concat(marked, " ")
	end
	return Row
end
