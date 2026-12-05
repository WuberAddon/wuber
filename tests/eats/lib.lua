-- Helpers shared by the Wuber Eats tests (tests/eats/*_test.lua): a Mage client, the Eats files by name, the card.
-- Not a test file itself (the folder sweep in tests/run.lua loads only *_test.lua); each test does dofile on it.
return function(T)
	local E = {}
	local H = T.H

	-- every Eats file of Wuber.toc (they load last, Eats first, then its screens), as the TOC spells them
	E.FILES = { "Eats\\Core.lua", "Eats\\Switch.lua", "Eats\\Probe.lua", "Eats\\Items.lua", "Eats\\Net.lua",
		"Eats\\Mage.lua", "Eats\\Order.lua", "Eats\\Handover.lua", "Eats\\Track.lua", "Eats\\Titles.lua",
		"Eats\\Advert.lua", "UI\\Eats\\Card.lua", "UI\\Eats\\Console.lua", "UI\\Eats\\Shop.lua",
		"UI\\Eats\\Handover.lua", "UI\\Eats\\Tracker.lua" }
	E.SET = {}
	for _, f in ipairs(E.FILES) do E.SET[f] = true end
	function E.isEats(file) return E.SET[(file:gsub("/", "\\"))] == true end

	-- a Mage (the class that sells) at Orgrimmar; opts as T.rider's plus rewrite(addon, file, text)
	function E.mage(w, name, opts)
		opts = opts or {}
		local o = { spot = opts.spot or "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI,
			saved = opts.saved, prepare = opts.prepare, rewrite = opts.rewrite, locale = opts.locale,
			screenW = opts.screenW, screenH = opts.screenH, physW = opts.physW, physH = opts.physH }
		return w:addClient(name or T.TESTCHAR, o)
	end

	-- the Ride home card of a client, built into a plain holder of the given width (E3 puts it on Ride home)
	function E.card(c, width)
		local W = c.W
		if not (type(W.Eats) == "table" and type(W.Eats.HomeCard) == "function") then return nil end
		local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		holder:SetSize((width or 320) + 20, 600)
		holder:SetPoint("CENTER")
		local card = W.Eats.HomeCard(holder, width or 320)
		if card then -- (the caller places the card, as Ride home will)
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", holder, "TOPLEFT", 10, -10)
		end
		return card
	end

	-- the words of a font string ("" when none), colour codes taken out
	function E.text(fs)
		if type(fs) ~= "table" or type(fs.GetText) ~= "function" then return "" end
		return (tostring(fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end

	-- how often W.Fire(name) fired on the client, and the last call's first value
	function E.fired(c, name)
		local n, last = 0, nil
		for _, f in ipairs(c.fired) do
			if f.name == name then n, last = n + 1, f.args[1] end
		end
		return n, last
	end

	-- every key of WuberDB (all depths) as "a.b.c"
	function E.keys(db)
		local out, seen = {}, {}
		local function walk(t, path)
			if seen[t] then return end
			seen[t] = true
			for k, v in pairs(t) do
				local p = path == "" and tostring(k) or (path .. "." .. tostring(k))
				out[#out + 1] = p
				if type(v) == "table" then walk(v, p) end
			end
		end
		if type(db) == "table" then walk(db, "") end
		table.sort(out)
		return out
	end

	-- the load errors of a world about the Eats files, taken out of w.errors (the game's own error handler)
	function E.takeEatsErrors(w)
		local keep, took = {}, {}
		for _, e in ipairs(w.errors) do
			local s = tostring(e):gsub("\\", "/") -- (the loader names the file as the TOC spells it)
			if s:find("Wuber/Eats/", 1, true) or s:find("Wuber/UI/Eats/", 1, true) then took[#took + 1] = e else keep[#keep + 1] = e end
		end
		w.errors = keep
		return took
	end

	return E
end
