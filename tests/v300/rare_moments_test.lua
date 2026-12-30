-- What a player meets now and then: a gift's card in a trade, the bird card in a fight, a toast behind a hidden interface, a price on the
-- flight map whose driver has just paused, a bar, a crown, a header after a loading screen.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { screenW = 1365, screenH = 768 })
	w:advance(15)
	return w, r, r.W
end

test("v300 rare: a gift's card makes room for a trade and for the game's film, and comes again when it is over", function()
	for _, how in ipairs({ "trade", "film" }) do
		local w, r, W = rider()
		local G = W.Mod("UI.Gift")
		W.ride = { id = "g1", driver = "Mia Runner", state = "accepted", price = 30000, gifted = true, at = r.env.GetTime() }
		ok(G.Play(W.ride), "it plays") w:advance(0.2)
		ok(G.Up(), "control: it is up")
		if how == "trade" then r:fire("TRADE_SHOW") else W.Fire("MAYOPEN_CLOSED", "cinematic") end
		ok(not G.Up(), how .. ": it is gone")
		ok(G.Near(), how .. ": nobody has read it yet, so it waits")
		T.clean(w)
	end
end)

test("v300 rare: a gift's small card never lies on a toast while the window is open", function()
	local w, r, W = rider()
	local G, UI = W.Mod("UI.Gift"), W.UI
	UI.Toggle(true) w:advance(1)
	UI.Toast("A line that is being read", "info") w:advance(0.5)
	ok(UI.ToastShowing(), "control: a toast")
	local ride = { id = "g1", driver = "Mia Runner", state = "accepted", price = 30000, gifted = true }
	local card, why = G.Play(ride, "small")
	eq(card, nil) eq(why, "toast") ok(not G.Up(), "nothing over it")
	T.clean(w)
end)

test("v300 rare: the card beside the flight map goes when a fight begins", function()
	local w, r, W = rider()
	W.drivers = { ["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3, heard = r.env.GetTime() } }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	w:openTaxiMap(r, { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 }, { name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } })
	w:advance(0.5)
	local c = W.Mod("UI.Bird").Card()
	ok(c and c:IsVisible(), "control: it is there")
	W.Fire("MAYOPEN_CLOSED", "combat")
	w:advance(0.5)
	ok(not c:IsVisible(), "gone")
	T.clean(w)
end)

test("v300 rare: a price on the flight map whose driver has just paused opens nothing", function()
	local w, r, W = rider()
	local d = { key = "bob stone", name = "Bob Stone", dest = "Ratchet", price = 5000, state = "open", team = 3, heard = r.env.GetTime() }
	W.drivers["bob stone"] = d
	local open, shown = W.Mod("UI.FlightPins").Acts.open, 0
	W.UI.Show = function() shown = shown + 1 return true end
	local said = { key = "bob stone", price = 5000, place = "Ratchet" }
	d.state = "paused"
	local did, why = open(said)
	eq(did, false) eq(why, "paused") eq(shown, 0)
	d.state = "open"
	ok(open(said) ~= false, "control: open, it does") eq(shown, 1)
	T.clean(w)
end)

test("v300 rare: a toast that ends while the interface is hidden is gone when it comes back", function()
	local w, r, W = rider()
	W.UI.Toast("Mia now drives to Undercity", "info")
	w:advance(0.5)
	ok(W.UI.ToastShowing(), "control")
	r.env.UIParent:Hide()
	local fades, fade = 0, W.Theme.Animate.FadeOut
	W.Theme.Animate.FadeOut = function(...) fades = fades + 1 return fade(...) end
	w:advance(20)
	eq(fades, 0, "(the game holds a fade nobody sees until the interface is back: none may begin)")
	r.env.UIParent:Show()
	for _, words in ipairs(r:visibleTexts()) do ok(words ~= "Mia now drives to Undercity", "it is still there, and only now begins to fade") end
	T.clean(w)
end)

test("v300 rare: many crowned drivers one after the other on one pin of the map use one crown", function()
	local w, r, W = rider()
	local Mod = W.Mod("UI.Map.Pins")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(400, 300) parent:SetPoint("CENTER")
	local pin, made, real = Mod.NewPin(parent), 0, W.FX.Crown
	W.FX.Crown = function(...) made = made + 1 return real(...) end
	pin.nx, pin.ny = 0.5, 0.5
	for i = 1, 8 do
		pin.key = "driver " .. i
		Mod.Paint(pin, { key = pin.key, d = { key = pin.key, name = pin.key, dest = "Ratchet", price = 5000, state = "open", team = 3, heard = r.env.GetTime() } }, false, 1, true)
		ok(pin.crown and pin.crown:IsShown(), "crown " .. i)
	end
	eq(made, 1)
	T.clean(w)
end)

test("v300 rare: a bar that is set while it glides stands where it was set", function()
	local w = T.newWorld({ frameStep = 0.02 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(5)
	local b = r.W.Theme.Bar(r.env.UIParent, 200, 8)
	b:SetPoint("CENTER") b:Show()
	b:SetValue(0) b:SetValue(1, true) w:advance(0.05)
	ok(b.cur > 0 and b.cur < 1, "control: it glides: " .. b.cur)
	b:SetValue(0.2)
	for _ = 1, 30 do
		w:advance(0.02)
		ok(math.abs(b.cur - 0.2) < 0.001, "it went on to " .. b.cur)
	end
	T.clean(w)
end)

test("v300 rare: the place a header starts from is right again after a loading screen", function()
	for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		local w, r, W = rider({ spot = "Orgrimmar" })
		local h = W.Mod("UI.Rider.Booking").RouteHeader(r.env.UIParent, 324)
		h:SetPoint("CENTER") h:Update("Ratchet")
		local was = h.from:GetText()
		local n, real = 0, h.Update
		h.Update = function(...) n = n + 1 return real(...) end
		r:fire(ev)
		w:advance(0.1)
		ok(n > 0, ev .. ": looked again (" .. tostring(was) .. ")")
		T.clean(w)
	end
end)

test("v300 rare: Glass left at the value it has makes no look of the player's own", function()
	local w, r, W = rider()
	local Th, Mod = W.Theme, W.Mod("UI.Settings.ThemePicker")
	W.UI.Toggle(true) w:advance(1)
	Th.SetLook("glass")
	-- a theme that allows less glass than the look has: all of it chosen in one theme, then another one put on
	local top
	Th.SetLookValue("glass", 99)
	local ids = {}
	for _, id in ipairs(Th.THEME_ORDER) do ids[#ids + 1] = id end
	for _, id in ipairs(Th.Skins.Order()) do ids[#ids + 1] = id end
	for _, id in ipairs(ids) do
		Th.SetTheme(id)
		top = Th.LookRange("glass").to
		if top < Th.LOOKS[Th.LookId()].glass then break end
	end
	ok(top < Th.LOOKS[Th.LookId()].glass, "control: such a theme is there")
	local set, real = 0, Th.SetLookValue
	Th.SetLookValue = function(...) set = set + 1 return real(...) end
	Mod.Acts.look({ id = "glass", value = top })
	eq(set, 0, "nothing changed")
	T.clean(w)
end)
