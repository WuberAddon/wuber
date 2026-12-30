-- 3.0.0: the window, the minimap and the places beside other addons and in the real game's own ways.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("google ui: the two keys stand in a section named Wuber of the game's key list, with no empty line", function()
	local w = T.newWorld()
	local c = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	eq(#c.gameBindings, 2, "control: two keys")
	for _, b in ipairs(c.gameBindings) do
		eq(b.category and c.env[b.category], "Wuber", b.name .. ": the name of its section")
		eq(b.header, nil, b.name .. ": a header inside a section is an empty line")
	end
	T.clean(w)
end)

test("google ui: a dungeon's name in the player's language is known after a login inside that dungeon", function()
	for _, dumb in ipairs({ false, true }) do
		local w = T.newWorld()
		local c = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", locale = "ruRU", prepare = function(env)
			env.GetRealZoneText = function(id)
				if dumb or id == nil or id == 2981 then return "Вершина Хиджала" end
				return id == 2974 and "Другое подземелье" or ""
			end
			env.GetInstanceInfo = function() return "Вершина Хиджала", "raid", 1, "Normal", 20, 0, false, 2981, 20 end
		end })
		w:advance(2)
		local here, other = c.W.PlaceNamed("вершина хиджала"), c.W.PlaceNamed("другое подземелье")
		eq(here and here.name, "Hyjal Summit", "the dungeon the player stands in" .. (dumb and " (a game that says the same to every number)" or ""))
		if not dumb then eq(other and other.name, "Blackmaw Hold", "control: another one") end
		T.clean(w)
	end
end)

test("google ui: a cut label in a frame that holds a button that casts gets no new frame with every redraw", function()
	local w = T.newWorld()
	local c = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(2)
	local env, Th = c.env, c.W.Theme
	local function card(cast)
		local p = env.CreateFrame("Frame", nil, env.UIParent)
		p:SetSize(200, 120)
		p:SetPoint("CENTER")
		if cast then env.CreateFrame("Button", nil, p, "SecureActionButtonTemplate") end
		return p, Th.Text(p, "body", "white")
	end
	local p, fs = card(true)
	local before = select("#", p:GetChildren())
	for _ = 1, 5 do Th.WholeOnHover(fs) end
	eq(select("#", p:GetChildren()), before, "nothing is made there")
	p, fs = card(false)
	for _ = 1, 5 do Th.WholeOnHover(fs) end
	eq(select("#", p:GetChildren()), 1, "control: one hover frame on a plain card")
	T.clean(w)
end)

test("google ui: a frame an addon may not ask lies under the pointer: a missed click on Request still lays its button again", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.SetOpen(true)
	w:advance(5)
	r.W.UI.Show("confirm", r.W.Key(T.ANITA))
	w:advance(2)
	ok(r.env.WuberRequestButton and r.env.WuberRequestButton:IsShown(), "control: Request is there")
	local no = function() error("forbidden object") end
	local theirs = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	theirs.GetParent, theirs.GetName, theirs.GetObjectType = no, no, no
	r.env.GetMouseFoci = function() return { theirs } end
	local good, err = pcall(r.W.UI.RequestMissed)
	ok(good, "no error: " .. tostring(err))
	ok(r.W.UI.state.requestMiss ~= nil, "and what was found is kept")
	ok(r.env.WuberRequestButton:IsShown(), "Request is there")
	T.clean(w)
end)

test("google ui: a flight map another addon laid above everything: Wuber's window opens over it and comes down again after it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	T.settle(w)
	local taxi, rank = r.env.TaxiFrame, H.STRATA_RANK
	taxi:Show()
	r.W.UI.Toggle(true)
	w:advance(1)
	local win = r.env.WuberFrame
	eq(win:GetFrameStrata(), "HIGH", "control: over the game's own flight map it stays where it always is")
	taxi:SetFrameStrata("FULLSCREEN_DIALOG")
	r.W.UI.Toggle(false)
	w:advance(1)
	r.W.UI.Toggle(true)
	ok(rank(win:GetFrameStrata()) >= rank("FULLSCREEN_DIALOG"), "the window is not under it: " .. win:GetFrameStrata())
	taxi:Hide()
	w:advance(2)
	eq(win:GetFrameStrata(), "HIGH", "the flight map is gone: its usual layer")
	T.clean(w)
end)

test("google ui: on a square minimap the icon stands on the edge, not on the map", function()
	for _, shape in ipairs({ "ROUND", "SQUARE" }) do
		local w = T.newWorld()
		local c = w:addClient(T.BOB, { spot = "Orgrimmar", class = "WARRIOR", prepare = function(env)
			env.GetMinimapShape = function() return shape end
		end })
		w:advance(3)
		local mm, b = c.env.Minimap, c.env.WuberMinimapButton
		local half = mm:GetWidth() / 2
		for _, deg in ipairs({ 215, 45, 90, 180, 300 }) do
			c.W.db.minimapAngle = deg
			b.wuberAt = nil
			c.W.Fire("DRIVE")
			w:advance(1)
			local mx, my = mm:GetCenter()
			local x, y = b:GetCenter()
			local dx, dy = math.abs(x - mx), math.abs(y - my)
			if shape == "SQUARE" then
				ok(math.max(dx, dy) >= half + 2 and math.max(dx, dy) <= half + 11, ("%d: on the square's edge (%.0f, %.0f)"):format(deg, dx, dy))
			else
				ok(math.abs(math.sqrt(dx * dx + dy * dy) - half - 10) < 1, ("%d: on the circle, as before (%.0f, %.0f)"):format(deg, dx, dy))
			end
		end
		T.clean(w)
	end
end)

test("google ui: the Wuber Eats mark is no button of its own on the minimap for an addon that gathers those", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	local b = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(8)
	local mark = b.env.WuberEatsMinimapMark
	ok(mark and H.visible(mark), "control: the mark shows")
	for _, kid in ipairs({ b.env.Minimap:GetChildren() }) do
		ok(kid ~= mark, "the mark is found among the minimap's buttons")
	end
	T.clean(w)
end)
