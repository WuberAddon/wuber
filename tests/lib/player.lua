-- tests/lib/player.lua: what a player sees and presses, for tests that keep a promise while the screens are drawn anew.
--   local P = dofile(T.dir .. "/lib/player.lua")(T)
-- c is a client of the fake game. No name of a screen's own part is read here, except in TODAY below.
--   P.slot(c, name)        the drawn button under an invisible one ("WuberRequestButton"): UI.SlotButtons() tells it
--   P.request(c) P.cancel(c) P.go(c) P.advert(c)   the ones most tests press; an error when the page draws none
--   P.words(c, frame)      every word on show in a frame, joined by " | "; without a frame: in the whole game
--   P.sees(c, words)       true when these words are on show anywhere, also inside a longer line, a toast or a tip. Good for "these words
--                          are nowhere"; to prove that the PAGE says something use P.says, or the right words in the wrong place pass
--   P.page(c)              the frame of the page that is up: a Ride page's `frame` (the contract keeps it), else the tab's body (UI.GetTab).
--                          No toast, tip, status bar or strip is in it
--   P.says(c, line, frame) the text on the page (or in this frame) that is exactly this line, or nil
--   P.due(c)               the sum the page tells her to pay: of its lines that are nothing but a sum, the one in the biggest letters;
--                          two different sums of that size come as "50s and 60s"; "" when there is none
--   P.sums(text)           every sum of money in a text, as a set: { ["9.3g"] = true, ["1g 20s"] = true }
--   P.tipped(c, title)     the button on the page whose tip has this title, or nil (for a button without words, such as Back)
--   P.button(c, label)     the button on show with this label, or nil
--   P.box(c, text)         the box on show that takes typing (the first, when there are more); with text: the one that holds it; or nil
--   P.beside(c, who, label) the button with this label in the row that names who, and that row; nil when there is none
return function(T)
	local H = T.H
	local P = {}
	local visible = H.visible

	local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	P.plain = plain

	-- The fields of version 2 pages, read while UI.SlotButtons does not exist, and for a greyed button. A new page needs no line here.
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

	-- the invisible button's name in the game -> its slot's name, the key of UI.SlotButtons()
	local SLOT = {
		WuberRequestButton = "request", WuberCancelButton = "cancel", WuberGoButton = "go", WuberAdvertButton = "advert",
		WuberEatsAdvertButton = "eats", WuberEatsTargetButton = "eatsTarget", WuberShareButton = "share", WuberHeardButton = "heard",
		WuberScrollHopButton = "scroll", WuberScrollKickButton = "kick",
	}

	function P.slot(c, name)
		local W = c.W
		if type(W.UI.SlotButtons) == "function" then
			local slot = SLOT[name] or error("no slot is known for " .. tostring(name), 2)
			local on = (W.UI.SlotButtons() or {})[slot]
			if on then return on end
			-- (a greyed button has no slot, and a test may press just that one: the older pages name it by their field, and only a
			-- button that is on show and off comes from there; on a new page P.button finds it by its words)
			local good, off = pcall(TODAY[name] or tostring, W.UI.state, W)
			return good and type(off) == "table" and off.inactive and visible(off) and off or nil
		end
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

	function P.page(c)
		local ui = c.W.UI.state
		local page = ui.tab == "Ride" and rawget(ui.screens, ui.screen)
		local frame = page and page.frame or c.W.UI.GetTab(ui.tab)
		if not (frame and visible(frame)) then error("no page is up (" .. tostring(ui.tab) .. ", " .. tostring(ui.screen) .. ")", 2) end
		return frame
	end

	-- every line on show in a frame: { region, its words }
	local function lines(c, frame)
		local out = {}
		for _, obj in ipairs(c.widgets) do
			local s = H.state[obj]
			if s.otype == "FontString" and s.text and s.text ~= "" and visible(obj) and inside(obj, frame) then
				out[#out + 1] = { obj, plain(s.text) }
			end
		end
		return out
	end

	function P.says(c, line, frame)
		for _, l in ipairs(lines(c, frame or P.page(c))) do if l[2] == line then return l[1] end end
		return nil
	end

	function P.due(c)
		local best, sums = 0, {}
		for _, l in ipairs(lines(c, P.page(c))) do
			if l[2]:find("^%d") and l[2]:gsub("[%d%.,]+[gsc]%s*", "") == "" then
				local size = tonumber((select(2, l[1]:GetFont()))) or 0
				if size > best then best, sums = size, {} end
				if size == best and sums[#sums] ~= l[2] then sums[#sums + 1] = l[2] end
			end
		end
		return table.concat(sums, " and ")
	end

	function P.sums(text)
		local out = {}
		text = " " .. plain(text) .. " "
		for sum in text:gmatch("%f[%d]%d[%d%.,]*[gsc]%f[%A][%d%. gsc]*") do
			-- (the longest run that is still a sum: "1g 20s", without what follows it)
			local whole = ""
			for part, gap in sum:gmatch("([%d%.,]+[gsc])(%s*)") do whole = whole .. part .. (gap ~= "" and " " or "") end
			out[(whole:gsub("%s+$", ""))] = true
		end
		return out
	end

	function P.tipped(c, title)
		local gt = c.env.GameTooltip
		local page = P.page(c)
		for _, obj in ipairs(c.widgets) do
			local s = H.state[obj]
			if s.otype == "Button" and visible(obj) and inside(obj, page) and c:topAt(obj) == obj then
				c:hoverOn(obj)
				local g = H.state[gt]
				if g.shown and g.owner == obj and plain((g.tipLines or {})[1]) == title then return obj end
			end
		end
		return nil
	end

	function P.button(c, label) return (c:button(label)) end

	function P.box(c, text)
		for _, obj in ipairs(c.widgets) do
			local s = H.state[obj]
			if s.otype == "EditBox" and visible(obj) and (text == nil or s.text == text) then return obj end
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
