-- Toasts, the line at the top of the window, the marks on the map, the flight map's prices, a gift's line for the guild, a waiting tip: what
-- is on its way out takes no click, nothing goes missing behind something else, and what is shown is about who it stands on.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o or { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.db.coach = true
	return w, r, r.W
end
local function done(w)
	eq(#w.errors, 0, tostring(w.errors[1]))
	T.clean(w)
end

test("v300 notes: a gift is told of while a toast that waits for a click is up", function()
	local w, _, W = rider()
	local first = W.UI.Toast("Your summon is ready", "portal", nil, true, { { label = "Ride", fn = function() end } })
	w:advance(0.5)
	ok(first and H.visible(first), "control: the first one")
	local gift = W.UI.Toast("Mia made this ride free!", "gift", nil, true)
	w:advance(0.5)
	ok(gift and H.visible(gift), "the gift's one too")
	ok(H.visible(first), "and the first one stays")
	done(w)
end)

test("v300 notes: a button of a toast that is fading does nothing", function()
	local w, _, W = rider()
	local n = 0
	local t = W.UI.Toast("Stay a minute?", "yes", nil, true, { { label = "Stay", fn = function() n = n + 1 end } })
	w:advance(1)
	local b = t.pills[1]
	local click = b:GetScript("OnClick") -- direct-click: what the script does is looked at, not where it lies
	local fn = b.fn
	for _ = 1, 600 do
		if #W.UI.ToastFrames() == 0 then break end
		w:advance(0.05)
	end
	eq(#W.UI.ToastFrames(), 0, "control: its time is over")
	ok(t:IsVisible() and b:IsVisible(), "control: it is still fading")
	eq(b.fn, fn, "control: the button is still what it was")
	click(b, "LeftButton")
	w:advance(1)
	eq(n, 0, "it is on its way out")
	local u = W.UI.UndoToast("Settings reset", function() n = n + 1 end)
	w:advance(1)
	u.pills[1]:GetScript("OnClick")(u.pills[1], "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	w:advance(1)
	eq(n, 1, "one that is up does what it says, once")
	done(w)
end)

test("v300 notes: the line at the top takes no click while it goes", function()
	local w, _, W = rider()
	W.db.milestoneNews = { { id = "rides10", ids = { "rides10" } } }
	W.UI.Toggle(true)
	w:advance(3)
	local line = W.UI.state.pop
	ok(line and line:IsVisible(), "control: the line")
	local acts, act = {}, W.UI.Act
	W.UI.Act = function(mod, name, ...) acts[#acts + 1] = name return act(mod, name, ...) end
	line.x:GetScript("OnClick")(line.x, "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	eq(#acts, 1, "control: the first click closes it")
	line:GetScript("OnClick")(line, "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	line.x:GetScript("OnClick")(line.x, "LeftButton") -- direct-click: what the script does is looked at, not where it lies
	eq(#acts, 1, "and the ones after it open no page")
	done(w)
end)

test("v300 notes: two drivers at one place on the map: the second one's crown stands on them", function()
	local w, r, W = rider()
	local Pins = W.Mod("UI.Map.Pins")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(1000, 600)
	local pin, set = Pins.NewPin(parent), {}
	W.FX.Crown = function(p, _, seed) -- stub: the crown's own look comes from its number
		local f = r.env.CreateFrame("Frame", nil, p)
		set[1] = seed
		f.SetSeed = function(_, n) set[#set + 1] = n end
		return f
	end
	W.VigGold = function() return true end
	local function paint(id)
		Pins.Paint(pin, { key = id, name = id, service = id, state = "open", price = 50000, dest = "Ratchet", team = 1 })
		return set[#set]
	end
	local ana, zed = paint("ana"), paint("zed")
	ok(ana and zed and ana ~= zed, "control: two crowns that look different")
	eq(paint("ana"), ana, "the first one again: their own crown again")
	local n = #set
	paint("ana")
	eq(#set, n, "nothing is done for one that is up")
	done(w)
end)

test("v300 notes: a tip that waited for the first look at the window does not come up in a fight", function()
	for _, fight in ipairs({ false, true }) do
		local w, r, W = rider()
		local UI, ui = W.UI, W.UI.state
		UI.Toggle(true)
		w:advance(3)
		ui.splashing = true
		eq(W.Mod("UI.Tips").ShowNow(), true, "control: it waits")
		if fight then w:enterCombat(r) end
		local came = 0
		local bring = W.Mod("UI.Coach").Bring
		W.Mod("UI.Coach").Bring = function(...) came = came + 1 return bring(...) end
		ui.splashing = false
		W.Fire("PAGE")
		w:advance(1)
		eq(came, fight and 0 or 1, fight and "not in a fight" or "control: else it comes")
		done(w)
	end
end)

test("v300 notes: a gift nothing was noted of: its line for the guild counts as told", function()
	local w, _, W = rider()
	local G = W.Mod("UI.Gift")
	W.db.giftSaved = nil
	eq(G.Told("g1"), false)
	eq(G.Told("g1", true), true, "told")
	eq(G.Told("g1"), true, "and it stays so")
	eq(G.Told("g2"), false, "another is not")
	eq(G.Saved("g1"), nil, "what it saved is not known")
	done(w)
end)

test("v300 notes: the flight map's prices go on looking at the windows after one moved by less than they redraw for", function()
	local w, r, W = rider({ spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	W.drivers["bob stone"] = { name = "Bob Stone", key = "bob stone", dest = "Orgrimmar", price = 15000, state = "open", team = 3, heard = r.env.GetTime() }
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(1)
	local Pins = W.Mod("UI.FlightPins")
	eq(#Pins.Pins(), 1, "control: a price")
	-- one of Wuber's own small windows, at a place that is a fraction of a dot
	local f = r.env.CreateFrame("Frame", "WuberCrewOffer", r.env.UIParent)
	f:SetSize(100, 40)
	local function left(x)
		f:ClearAllPoints()
		f:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", x, 60)
	end
	left(700.49)
	w:advance(1)
	left(700.51)
	w:advance(1)
	local n, refresh = 0, Pins.Refresh
	Pins.Refresh = function(...) n = n + 1 return refresh(...) end
	left(640)
	w:advance(1)
	ok(n > 0, "a real move is still noticed")
	done(w)
end)
