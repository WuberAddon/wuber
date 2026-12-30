-- Helpers shared by the Stowaways screen tests (tests/ui/stow/*_test.lua). Not a test file itself (the folder sweep in
-- tests/run.lua loads only *_test.lua); each test does dofile on it.
return function(T)
	local L = {}
	local H = T.H

	-- a rider at Ratchet with Wuber settled, in a world that draws a frame every 0.02 s
	function L.load(saved)
		local w = T.newWorld({ frameStep = 0.02 })
		local c = T.rider(w, T.TESTCHAR, { spot = "Ratchet", saved = saved and { Wuber = saved } or nil })
		T.settle(w)
		return w, c, c.W.Stow
	end

	-- today's timetable replaced by these slots (the screens read it through Stow.Spots)
	function L.spots(S, slots)
		S.Spots = function(day, side)
			-- the real one answers nil for anything else: the screen must ask with its own side, not the game's word
			assert(side == "H" or side == "A", "the screen asked for the timetable with side " .. tostring(side))
			local out = {}
			for i, s in ipairs(slots) do
				out[i] = { id = s.id or ("c" .. i), creature = s.creature or "s1", rarity = s.rarity or "common", place = s.place,
					kind = s.kind or "zone", from = s.from or day * 86400, to = s.to or (day + 1) * 86400,
					surprise = s.surprise, after = s.after }
			end
			return { day = day, side = side, slots = out }
		end
	end

	-- a click where a region is drawn, as the player would
	function L.click(c, region) return c:clickOn(region) end

	function L.text(c) return table.concat(c:visibleTexts(), "\n") end
	function L.sees(c, part) return L.text(c):find(part, 1, true) ~= nil end

	-- the words of the tooltip of the row that says this (a creature's name, a place), as the player's mouse brings it up
	function L.tip(w, c, words)
		local shown
		for _, obj in ipairs(c.widgets) do
			if obj.GetText and obj:GetText() == words and obj:IsVisible() and c:topAt(obj) then shown = obj end
		end
		assert(shown, "not on screen: " .. words)
		local f = c:hoverOn(shown)
		while f and not f.wuberTip do f = f:GetParent() end
		assert(f, "no tooltip at " .. words)
		local tip = f.wuberTip
		local function say(v) if type(v) == "function" then return v(f) end return v end
		local out = tostring(say(tip.title)) .. "\n" .. tostring(say(tip.text))
		c:moveMouse(1, 1)
		return out
	end

	function L.centre(region)
		local r = H.rect(region)
		return r.l + r.w / 2, r.b + r.h / 2
	end

	-- the stage for a spot of today, settled on screen
	function L.stage(w, c, S, creature, rarity)
		local day = S.Day(S.Now())
		local spot = { id = "c1", creature = creature, rarity = rarity or "common", place = "The Barrens", kind = "zone" }
		local frame = S.OpenStage(spot, day)
		w:advance(1.5)
		return frame and frame.wuberStage, frame, spot, day
	end

	return L
end
