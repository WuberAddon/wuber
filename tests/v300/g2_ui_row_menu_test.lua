-- The menu of a driver's row: it lies over the rows it covers and over their buttons, also where the window stands over the world map, and
-- it does not offer a driver to block themselves.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)

local function rider(own)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768, simple = true })
	w:advance(15)
	local W = r.W
	W.db.coach, W.db.suggestions, W.db.openMapHint = true, false, true
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	for i, name in ipairs({ own and T.TESTCHAR or "Mia Runner", "Bob Stone", "Cal Brown" }) do
		local key = W.Key(name)
		W.drivers[key] = { name = name, key = key, dest = "Ratchet", price = 10000 + i * 100, state = "open", team = 3, crew = 3, queue = 0, service = name:match("^%S+") .. "'s Rides", heard = r.env.GetTime() }
	end
	W.UI.Toggle(true)
	W.UI.Show("home")
	W.UI.HomeView("list")
	W.Fire("DRIVERS")
	W.UI.Refresh(true)
	w:advance(1)
	return w, r, W
end
local function seen(r, text)
	for _, fs in ipairs(r:findText(text, nil, true)) do if H.visible(fs) then return fs end end
end
local function button(r, fs)
	local f = fs
	while f and H.state[f].otype ~= "Button" do f = f:GetParent() end
	return f
end

test("v300 row menu: over the world map it is drawn above the window and takes the click", function()
	for _, over in ipairs({ false, true }) do
		local w, r, W = rider()
		local win = W.UI.state.win
		if over then win:SetFrameStrata("FULLSCREEN_DIALOG") w:advance(0.1) end
		local card = W.UI.state.cards["mia runner"]
		r:clickOn(card, "RightButton")
		w:advance(0.5)
		local b = button(r, seen(r, "Block driver") or error("control: the menu is open", 0))
		eq(r:topAt(b), b, "nothing lies over the button" .. (over and ", over the map" or ""))
		r:clickOn(b)
		w:advance(0.5)
		eq(W.db.hidden["mia runner"], true, "it does what it says")
		eq(#w.errors, 0, tostring(w.errors[1]))
		T.clean(w)
	end
end)

test("v300 row menu: the player's own row does not offer to block them", function()
	local w, r, W = rider(true)
	local me = W.UI.state.cards[W.myKey]
	ok(me and me:IsVisible(), "control: the player's own row")
	r:clickOn(me, "RightButton")
	w:advance(0.5)
	ok(not seen(r, "Block driver"), "not on their own")
	W.Mod("UI.Rider.Cards").closeMenu()
	r:clickOn(W.UI.state.cards["bob stone"], "RightButton")
	w:advance(0.5)
	ok(seen(r, "Block driver"), "on another's")
	T.clean(w)
end)

test("v300 row menu: over a seller's Whisper the menu takes the click", function()
	local w, c, s = C.heard({ sellers = { "Cal Seller" }, prep = function(x)
		x.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Ratchet", price = 10000, state = "busy", team = 3, crew = 3, queue = 2, service = "Mia's Rides", heard = x.env.GetTime() }
	end })
	local W = c.W
	local whisper = s.heardPool[1].button
	local over = c.env.WuberHeardButton
	c:moveMouse(1, 1)
	w:advance(1)
	ok(over and H.visible(over), "control: Whisper has its button")
	local card
	for _, x in pairs(W.UI.state.cards) do if x:IsVisible() then card = x end end
	ok(card, "control: a driver's row")
	c:clickOn(card, "RightButton")
	w:advance(0.3)
	local menu = W.Mod("UI.Rider.Cards").Menu()
	ok(menu and menu:IsVisible(), "control: the menu is open")
	ok(menu:IsClampedToScreen() and menu.under, "all of it on the screen, and nothing of the page shines through")
	menu:ClearAllPoints()
	menu:SetPoint("CENTER", whisper, "CENTER", 0, 0) -- (as in a short list, where the sellers stand right under the row)
	w:advance(0.5)
	W.UI.SyncSecure()
	w:advance(0.5)
	local m, o = H.rect(menu), H.rect(over)
	ok(not H.visible(over) or o.l >= m.l + m.w or m.l >= o.l + o.w or o.b >= m.b + m.h or m.b >= o.b + o.h, "the invisible button has given way")
	T.clean(w)
end)
