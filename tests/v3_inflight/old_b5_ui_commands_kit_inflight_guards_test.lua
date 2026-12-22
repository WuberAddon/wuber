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

-- guards Wuber/UI/InFlight.lua:170 (cmp <=->>: frameRect uses zero scale instead of uScale)
-- guards Wuber/UI/InFlight.lua:273 (if cond negated: placeCard errors/skips frameRect when cl is non-nil)
-- guards Wuber/UI/InFlight.lua:282 (if cond negated: placeCard skips placing above overlapping WuberFrame)
test("mutation b5 ui inflight: placeCard scales zero-scale frame and moves above overlapping WuberFrame", function()
	local w, r, restore = setupInFlight()
	local IF = r.W.Mod("UI.InFlight")
	r.env.UIParent:SetSize(1024, 768)
	local wf = r.env.CreateFrame("Frame", "WuberFrame", r.env.UIParent)
	wf:SetSize(360, 400)
	-- Place WuberFrame at center-top where default flight card lands (wt=500), leaving room above (500+10+ch <= 768)
	wf:ClearAllPoints()
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 332, 100)
	wf:Show()

	eq(IF.Check(), true, "Mod.Check places card above WuberFrame")
	local card = IF.Card()
	ok(card ~= nil and card:IsShown(), "InFlight card shown")
	-- Line 282 places card with BOTTOM anchor above wf (wt + WIN_GAP)
	local pt = card:GetPoint(1)
	eq(pt, "BOTTOM", "card anchored BOTTOM above overlapping WuberFrame")

	-- Line 170: if card:GetEffectiveScale() returns 0, saveCardPos / frameRect falls back to uScale
	local origScale = card.GetEffectiveScale
	card.GetEffectiveScale = function() return 0 end
	local onDragStop = card:GetScript("OnDragStop")
	if onDragStop then onDragStop(card) end
	card.GetEffectiveScale = origScale
	ok(type(r.W.db.flightCardPos) == "table" and r.W.db.flightCardPos[1] ~= 0, "zero fScale falls back to uScale in frameRect")

	wf:Hide()
	restore()
	T.clean(w)
end)

-- guards Wuber/UI/InFlight.lua:199 (swap or->and: winChanged misses left-only WuberFrame resize/move)
-- guards Wuber/UI/InFlight.lua:299 (return false->true: placeCard returns true when no room exists)
-- guards Wuber/UI/InFlight.lua:360 (if cond negated: watch step hides card even when placeCard succeeds)
-- guards Wuber/UI/InFlight.lua:430 (return false->true: Mod.Check returns true when initial placeCard fails)
-- guards Wuber/UI/InFlight.lua:439 (return -> nil: Mod.Check returns nil when post-Show placeCard fails)
test("mutation b5 ui inflight: Mod.Check and watch handle full-screen window block and winChanged", function()
	local w, r, restore = setupInFlight()
	local IF = r.W.Mod("UI.InFlight")
	r.env.UIParent:SetSize(1024, 768)
	local wf = r.env.CreateFrame("Frame", "WuberFrame", r.env.UIParent)
	wf:Show()

	-- 1) Full-screen WuberFrame leaves no room -> placeCard returns false at line 299, Check returns false at line 430
	wf:ClearAllPoints()
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 0, 0)
	wf:SetSize(1024, 768)
	eq(IF.Check(), false, "Mod.Check returns false when WuberFrame covers screen")

	-- 2) Place WuberFrame on right edge (wl=700, wr=1024, wt=768, wb=0) so card fits on left
	wf:ClearAllPoints()
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 700, 0)
	wf:SetSize(324, 768)
	eq(IF.Check(), true, "Mod.Check succeeds when WuberFrame is on right edge")
	local card = IF.Card()
	ok(card and card:IsShown(), "card is shown")
	-- Keep card shown while moving WuberFrame slightly (still fits) to guard line 360
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 710, 0)
	wf:SetSize(314, 768)
	w:advance(1.0)
	ok(card:IsShown(), "card stays shown when placeCard succeeds after winChanged")

	-- Now expand ONLY left edge (wl 710->0; wr=1024, wt=768, wb=0 unchanged) -> winChanged must detect via OR (line 199)
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 0, 0)
	wf:SetSize(1024, 768)
	w:advance(1.0)
	eq(card:IsShown(), false, "card hidden when WuberFrame left edge expands to cover screen")

	-- 3) Line 439: initial placeCard returns true (card had no rect yet), post-Show placeCard returns false -> returns false (not nil)
	local origTaxi = r.env.UnitOnTaxi
	r.env.UnitOnTaxi = function() return false end
	IF.Check()
	r.env.UnitOnTaxi = function() return true end
	-- Reset WuberFrame to overlap card's bottom-left fallback when card:GetLeft becomes 0 after card:Show()
	wf:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 0, 0)
	wf:SetSize(1024, 768)
	-- First let initial placeCard succeed by hiding wf until card:Show() runs
	wf:Hide()
	local origShow = card.Show
	local origGetLeft = card.GetLeft
	local origGetRight = card.GetRight
	local origGetTop = card.GetTop
	local origGetBottom = card.GetBottom
	local shownFired = false
	card.Show = function(self)
		shownFired = true
		wf:Show()
		return origShow(self)
	end
	card.GetLeft = function(self)
		if not shownFired then return nil end
		return 0
	end
	card.GetRight = function() return 1024 end
	card.GetTop = function() return 768 end
	card.GetBottom = function() return 0 end
	local res = IF.Check()
	card.Show = origShow
	card.GetLeft = origGetLeft
	card.GetRight = origGetRight
	card.GetTop = origGetTop
	card.GetBottom = origGetBottom
	r.env.UnitOnTaxi = origTaxi
	eq(res, false, "Mod.Check returns false (not nil) when post-Show placeCard fails")

	wf:Hide()
	restore()
	T.clean(w)
end)
