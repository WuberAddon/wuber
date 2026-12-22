-- tests/lib/player.lua: what a player sees and presses, for tests that keep a promise while the screens are drawn anew.
--   local P = dofile(T.dir .. "/lib/player.lua")(T)
-- c is a client of the fake game. No name of a screen's own table or frame is read here, except in TODAY below.
--   P.slot(c, name)        the drawn button under an invisible one ("WuberRequestButton"): UI.SlotButtons() tells it
--   P.request(c) P.cancel(c) P.go(c) P.advert(c)   the ones most tests press; an error when the page draws none
--   P.words(c, frame)      every word on show in a frame, joined by " | "; without a frame: in the whole game
--   P.sees(c, words)       true when these words are on show anywhere (plain text)
--   P.button(c, label)     the button on show with this label, or nil
--   P.box(c)               the box on show that takes typing (the first, when there are more), or nil
--   P.beside(c, who, label) the button with this label in the row that names who, and that row; nil when there is none
return function(T)
	local H = T.H
	local P = {}
	local visible = H.visible

	local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	P.plain = plain

	-- The fields of version 2 pages, read only while UI.SlotButtons does not exist. A new page needs no line here.
	local TODAY = {
		WuberRequestButton = function(ui)
			if ui.screen == "home" then return ui.screens.home.where.go end
			return ui.screens.confirm.request
		end,
		WuberCancelButton = function(ui)
			local page = rawget(ui.screens, ui.screen)
			return page and page.cancel
		end,
		WuberGoButton = function(_, W) return W.Driver.ui and W.Driver.ui.console and W.Driver.ui.console.open end,
		WuberAdvertButton = function(_, W) return W.Driver.ui and W.Driver.ui.console and W.Driver.ui.console.advert end,
	}

	function P.slot(c, name)
		local W = c.W
		if type(W.UI.SlotButtons) == "function" then return (W.UI.SlotButtons() or {})[name] end
		if TODAY[name] then return TODAY[name](W.UI.state, W) end
		local b = c.env[name]
		return b and b.pill or nil
	end
	local function must(name)
		return function(c)
			return P.slot(c, name) or error("no button is drawn for " .. name .. " (" .. tostring(c.W.UI.state.screen) .. ")", 2)
		end
	end
	P.request, P.cancel = must("WuberRequestButton"), must("WuberCancelButton")
	P.go, P.advert = must("WuberGoButton"), must("WuberAdvertButton")

	local function inside(obj, frame)
		while obj do
			if obj == frame then return true end
			obj = H.state[obj].parent
		end
		return false
	end

	function P.words(c, frame)
		local out = {}
		for _, obj in ipairs(c.widgets) do
			local s = H.state[obj]
			if s.otype == "FontString" and s.text and s.text ~= "" and visible(obj) and (not frame or inside(obj, frame)) then
				out[#out + 1] = plain(s.text)
			end
		end
		return table.concat(out, " | ")
	end

	function P.sees(c, words) return P.words(c):find(words, 1, true) ~= nil end

	function P.button(c, label) return (c:button(label)) end

	function P.box(c)
		for _, obj in ipairs(c.widgets) do
			if H.state[obj].otype == "EditBox" and visible(obj) then return obj end
		end
		return nil
	end

	function P.beside(c, who, label)
		local _, all = c:button(label)
		for _, b in ipairs(all) do
			local row = H.state[b].parent
			for _ = 1, 6 do -- outwards from the button, as long as it is the only one with this label
				if not row then break end
				local n = 0
				for _, other in ipairs(all) do if inside(other, row) then n = n + 1 end end
				if n > 1 then break end
				if P.words(c, row):find(who, 1, true) then return b, row end
				row = H.state[row].parent
			end
		end
		return nil
	end

	return P
end
