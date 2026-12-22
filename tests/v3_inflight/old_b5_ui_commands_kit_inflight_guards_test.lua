-- Cases taken out of tests/mutation/b5_ui_commands_kit_inflight_guards_test.lua when version 3 was split up: they look at the screens of the part "inflight" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/InFlight.lua guards
---------------------------------------------------------------------------

local function setupInFlight(opts)
	opts = opts or {}
	local w = T.newWorld({ clubs = true })
	local r = T.rider(w, T.DAN, { spot = "Durotar", screenW = 1024, screenH = 768 })
	T.settle(w)
	local origTaxi = r.env.UnitOnTaxi
	local origLeft = r.W.FlightLeft
	r.env.UnitOnTaxi = function() return opts.onTaxi ~= false end
	r.W.FlightLeft = function() return opts.left or 180, opts.dest or "Orgrimmar" end
	r.W.drivers["anita lift"] = {
		name = "Anita Lift",
		key = "anita lift",
		dest = opts.dest or "Orgrimmar",
		price = 50000,
		state = "open",
		heard = r.env.GetTime(),
	}
	return w, r, function()
		r.env.UnitOnTaxi = origTaxi
		r.W.FlightLeft = origLeft
	end
end

-- guards Wuber/UI/InFlight.lua:412 (return false->true: Mod.Check returns true when not on taxi)
test("mutation b5 ui inflight: Mod.Check returns false when not on taxi", function()
	local w, r, restore = setupInFlight({ onTaxi = false })
	local IF = r.W.Mod("UI.InFlight")
	eq(IF.Check(), false, "Mod.Check returns false when UnitOnTaxi is false")
	restore()
	T.clean(w)
end)

-- Wuber's window, moved and sized for the case. The offer stands beside it, never over it, or waits.
local function windowAt(w, r, l, b, wd, ht)
	local win = r.W.UI.state.win
	if not (win and win:IsShown()) then r.W.UI.Toggle(true) w:advance(0.5) win = r.W.UI.state.win end
	r.W.UI.state.phone = nil
	win:SetScale(1)
	win:SetSize(wd, ht)
	win:ClearAllPoints()
	win:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", l, b)
	return win
end
local function apart(a, b)
	return a:GetRight() <= b:GetLeft() + 0.01 or b:GetRight() <= a:GetLeft() + 0.01 or a:GetTop() <= b:GetBottom() + 0.01 or b:GetTop() <= a:GetBottom() + 0.01
end

-- (a frame whose scale reads 0 once gave a saved place of 0: the card jumped into the corner on the next flight)
test("mutation b5 ui inflight: the card stands clear of a window in its place, and a drag saves a real place", function()
	local w, r, restore = setupInFlight()
	local IF = r.W.Mod("UI.InFlight")
	r.env.UIParent:SetSize(1024, 768)
	local win = windowAt(w, r, 332, 300, 360, 400)
	eq(IF.Check(), true, "there is room beside it")
	local card = IF.Card()
	ok(card ~= nil and card:IsShown(), "InFlight card shown")
	ok(apart(card, win), "clear of the window")

	local origScale, was = card.GetEffectiveScale, card:GetLeft()
	card.GetEffectiveScale = function() return 0 end
	card:GetScript("OnDragStart")(card)
	card:GetScript("OnDragStop")(card)
	card.GetEffectiveScale = origScale
	ok(type(r.W.db.flightCardPos) == "table" and r.W.db.flightCardPos[1] ~= 0, "a scale that reads 0 is taken for the screen's own")
	ok(math.abs(r.W.db.flightCardPos[1] - was) <= 1, "the place it was left at: " .. r.W.db.flightCardPos[1] .. ", not " .. was)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	restore()
	T.clean(w)
end)

-- (the same rules as in 2.9: no room, no card; it stays while it fits; it goes when the window takes all the room, and may come back)
test("mutation b5 ui inflight: a window that leaves no room holds the offer back or sends it away, and it comes back after", function()
	local w, r, restore = setupInFlight()
	local IF = r.W.Mod("UI.InFlight")
	r.env.UIParent:SetSize(1024, 768)
	windowAt(w, r, 0, 0, 1024, 768)
	eq(IF.Check(), false, "Mod.Check returns false when the window covers the screen")
	ok(tostring(IF.Why()):find("no room", 1, true), "and says why: " .. tostring(IF.Why()))

	windowAt(w, r, 700, 0, 324, 768)
	eq(IF.Check(), true, "it comes when the window is on the right edge")
	local card = IF.Card()
	ok(card and card:IsShown(), "card is shown")
	windowAt(w, r, 710, 0, 314, 768)
	w:advance(1.2)
	ok(card:IsShown() and apart(card, r.W.UI.state.win), "it stays while it fits")

	windowAt(w, r, 0, 0, 1024, 768)
	w:advance(1.2)
	eq(card:IsShown(), false, "it goes when the window's left edge takes all the room")
	eq(IF.Driver(), nil, "and names no driver any more")

	windowAt(w, r, 700, 0, 324, 768)
	w:advance(1.2)
	eq(card:IsShown(), true, "with room again it comes back on the same flight")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	restore()
	T.clean(w)
end)
