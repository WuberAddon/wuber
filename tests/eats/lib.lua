-- Helpers shared by the Wuber Eats tests (tests/eats/*_test.lua): a Mage client, the Eats files by name, the card.
-- Not a test file itself (the folder sweep in tests/run.lua loads only *_test.lua); each test does dofile on it.
return function(T)
	local E = {}
	local H = T.H

	-- every Eats file of Wuber.toc (they load last, Eats first, then its screens), as the TOC spells them
	E.FILES = { "Eats\\Core.lua", "Eats\\Switch.lua", "Eats\\Probe.lua", "Eats\\Items.lua", "Eats\\Net.lua",
		"Eats\\Mage.lua", "Eats\\Order.lua", "Eats\\Handover.lua", "Eats\\Track.lua", "Eats\\Titles.lua",
		"Eats\\Advert.lua", "UI\\Eats\\Card.lua", "UI\\Eats\\Console.lua", "UI\\Eats\\Shop.lua",
		"UI\\Eats\\Handover.lua", "UI\\Eats\\Tracker.lua", "UI\\Eats\\Offer.lua" }
	E.SET = {}
	for _, f in ipairs(E.FILES) do E.SET[f] = true end
	function E.isEats(file) return E.SET[(file:gsub("/", "\\"))] == true end

	-- a Mage (the class that sells) at Orgrimmar; opts as T.rider's plus rewrite(addon, file, text)
	function E.mage(w, name, opts)
		opts = opts or {}
		local o = { spot = opts.spot or "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI,
			level = opts.level, spells = opts.spells, spellbookLate = opts.spellbookLate,
			saved = opts.saved, prepare = opts.prepare, rewrite = opts.rewrite, locale = opts.locale, languageOn = opts.languageOn,
			screenW = opts.screenW, screenH = opts.screenH, physW = opts.physW, physH = opts.physH,
			channels = opts.channels }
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

	-- (3.0.0) where a player sees Wuber Eats in the window: its tab when that is chosen (the order screen, the Mage's console), else the
	-- row on Ride home, or nil
	function E.home(c)
		local page = c.W.Mod("UI.Eats.Card").page
		if page and page.frame:IsVisible() then return page.frame end
		for _, f in ipairs(c.frames) do
			if type(rawget(f, "wuberEatsCard")) == "table" and f.wuberEatsCard.onHome then return f.wuberEatsCard end
		end
		return nil
	end

	-- the button of the Eats tab in the window's bottom row
	function E.tab(c)
		for _, tab in ipairs(c.W.UI.state.tabs) do if tab.name == "Eats" then return tab.button end end
	end

	-- the words of a font string ("" when none), colour codes taken out
	-- all that a Mage's row in the list says: the name, where they are and what they bring, the fee
	function E.row(r)
		local d = r.wuberShown or {}
		return (table.concat({ tostring(d.title), tostring(d.sub), tostring(d.price) }, " \194\183 "):gsub("\n", " \194\183 "))
	end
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

	-- (E4) a Mage (40 water, 20 food, delivering) and a buyer (a Warrior) with one accepted order of 2 water + 1 food
	-- stacks; opts.world: the options of the world (tradeOrder = "real" by default). Returns w, m, b, id.
	function E.accepted(opts)
		opts = opts or {}
		local w = T.newWorld(opts.world or { tradeOrder = "real" })
		local m = E.mage(w, opts.mage or T.ANA, opts.mageOpts)
		local b = T.rider(w, opts.buyer or T.BEA, { class = "WARRIOR" })
		T.settle(w)
		m:setBag(5350, 40)
		m:setBag(5349, 20)
		local Em, Eb = m.W.Eats, b.W.Eats
		if not (type(Em) == "table" and type(Em.SignUp) == "function") then return w, m, b, nil end
		Em.SignUp()
		Em.SetDelivering(true)
		w:advance(3)
		local id = Eb.PlaceOrder(b.W.Key(m.player.name), opts.rows or { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
		w:advance(1)
		Em.AcceptOrder(id)
		w:advance(1)
		return w, m, b, id
	end

	-- (E4) the Mage hands the order over in the game's trade window: the trade opens, the Mage drags stacks
	-- (list of { id, count }, default 2 water + 1 food), both press Trade; then time for the bags to settle
	function E.trade(w, m, b, stacks)
		w:openTrade(m, b)
		w:advance(0.2)
		for i, s in ipairs(stacks or { { 5350, 20 }, { 5350, 20 }, { 5349, 20 } }) do w:tradeItem(m, i, s[1], s[2]) end
		w:advance(0.2)
		w:tradeAccept(b)
		w:tradeAccept(m)
		w:advance(2)
	end

	-- (E4) how often EATS <what> <id> fired on a client, and the last call's third value (how / why)
	function E.firedFor(c, what, id)
		local n, last = 0, nil
		for _, f in ipairs(c.fired) do
			if f.name == "EATS" and f.args[1] == what and f.args[2] == id then n, last = n + 1, f.args[3] end
		end
		return n, last
	end

	-- (E4) the O messages of one sub-letter a player sent (field lists: f[3] the sub-letter, f[5] the order id)
	function E.sent(w, from, sub)
		local out = {}
		for _, e in ipairs(T.msgs(w, "O", from)) do
			local f = T.fields(e)
			if f[3] == sub then out[#out + 1] = f end
		end
		return out
	end

	-- (E4) the visible words of a frame and its children (colour codes taken out)
	function E.words(f, out)
		out = out or {}
		if type(f) ~= "table" or type(f.GetRegions) ~= "function" then return out end
		if type(f.IsVisible) == "function" and not f:IsVisible() then return out end
		for _, r in ipairs({ f:GetRegions() }) do
			if type(r.GetText) == "function" and T.H.visible(r) then out[#out + 1] = E.text(r) end
		end
		for _, kid in ipairs({ f:GetChildren() }) do E.words(kid, out) end
		return out
	end
	function E.says(f, text)
		for _, s in ipairs(E.words(f)) do if s == text then return true end end
		return false
	end

	-- (E4) the Mage's console in a plain holder
	function E.console(c, width)
		local holder = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		holder:SetSize((width or 340) + 20, 1200)
		holder:SetPoint("CENTER")
		local Eats = c.W.Eats
		return type(Eats.Console) == "function" and Eats.Console(holder, width or 340) or nil
	end

	return E
end
