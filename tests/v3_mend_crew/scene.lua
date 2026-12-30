-- One Warlock with two clickers, every one of them with Wuber, as one crew. Used by the tests of this folder.
return function(T)
	local S = { ANA = "Ana Smith", BEA = "Bea Jones", DAN = "Dan Miller", EVE = "Eve Moss", RIDER = "Rik Rider" }

	function S.open(w, name, class, opts)
		local o = { spot = "Orgrimmar", class = class or "MAGE", shards = 20 }
		for k, v in pairs(opts or {}) do o[k] = v end
		local c = w:addClient(name, o)
		c.crewRule = true
		c.W.Char().frontDoor = true
		return c
	end
	function S.page(w, c, screen)
		c.W.UI.Show("drive") w:advance(1.5)
		if screen then c.W.Driver.ShowScreen(screen) w:advance(1.5) end
	end
	function S.click(w, c, words) c:clickText(words) w:advance(1) end
	function S.sees(c, words) return table.concat(c:visibleTexts(), "|"):find(words, 1, true) ~= nil end
	function S.captain(c) return c.W.Drive.char().captain end

	-- Ana presses Start, the others say Yes; more: another Warlock of the crew
	function S.crew(more)
		local w = T.newWorld()
		local a = S.open(w, S.ANA, "WARLOCK")
		local b = more and S.open(w, more, "WARLOCK") or nil
		local d, e = S.open(w, S.DAN), S.open(w, S.EVE)
		w:group(more and { S.ANA, more, S.DAN, S.EVE } or { S.ANA, S.DAN, S.EVE })
		T.settle(w)
		S.page(w, a)
		S.click(w, a, "Start")
		w:advance(4)
		for _, c in ipairs(b and { b, d, e } or { d, e }) do S.click(w, c, "Yes") end
		w:advance(5)
		return w, a, d, e, b
	end
	return S
end
