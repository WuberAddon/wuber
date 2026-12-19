-- (2.9.1) "One moment - click Request again" every time: a player's friends got the toast on every request. Two causes,
-- reproduced here in the fake game:
--   1. a UI addon moved UIParent off the screen's corner (the middle screen of three, a 16:9 frame on an ultrawide
--      screen): the secure Request overlay was laid from UIParent's corner by the pill's screen place, so it lay that far
--      beside the pill and every click fell on the pill. (The Drive button's dock had the same sum.)
--   2. the window lifted itself over a stale Drive button (DRIVE_BUTTON_STALE: same layer as the overlays, a higher level):
--      the first click on Request fell on its pill.
-- And the status line: /wuber status says "Request button: ready." or what keeps the overlay off the button.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local AKEY = "anita lift"

-- a UI addon moved UIParent: its bottom-left corner is ox, oy screen units from the screen's (the fake keeps UIParent's
-- rect at 0,0 unless told; tests/harness.lua rect4 reads ox/oy)
local function offsetUIParent(c, ox, oy)
	local s = H.state[c.env.UIParent]
	s.ox, s.oy = ox, oy or 0
end

local function setup(prep)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	local toasts = {}
	local real = r.W.UI.Toast
	r.W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	if prep then prep(r, w) end
	T.openConfirm(r, AKEY)
	w:advance(1.5)
	return w, r, d, toasts
end

local function said(toasts, text)
	for _, t in ipairs(toasts) do if t == text then return true end end
	return false
end

local AGAIN = "One moment - click Request again"

local function firstClickBooks(label, prep)
	test("2.9.1 request again: the first click on Request books (" .. label .. ")", function()
		local w, r, _, toasts = setup(prep)
		local b = r.env.WuberRequestButton
		local pill = r.W.UI.state.screens.confirm.request
		ok(b and b:IsShown(), "the Request overlay is shown")
		eq(r:topAt(pill), b, "the frame on top at the Request button is its secure overlay")
		eq(r.W.UI.RequestButtonState(), "ready", "the Request button says ready")
		r:clickOn(pill)
		w:advance(1)
		ok(not said(toasts, AGAIN), "no \"" .. AGAIN .. "\" (toasts: " .. table.concat(toasts, " | ") .. ")")
		eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one click sent the request")
		T.clean(w)
	end)
end

firstClickBooks("UIParent moved by a UI addon", function(r) offsetUIParent(r, 240, 0) end)
firstClickBooks("UIParent moved both ways", function(r) offsetUIParent(r, 320, 60) end)
firstClickBooks("UIParent moved, game UI scale 0.64", function(r) offsetUIParent(r, 240, 0) r.env.UIParent:SetScale(0.64) end)
firstClickBooks("UIParent moved, window size Large", function(r)
	offsetUIParent(r, 240, 0)
	r.W.db.scale = r.W.UI.SIZES.large
	r.W.UI.ApplyScale()
end)
firstClickBooks("UIParent moved, window size Small", function(r)
	offsetUIParent(r, 240, 0)
	r.W.db.scale = r.W.UI.SIZES.small
	r.W.UI.ApplyScale()
end)
firstClickBooks("the plain game, control", nil)

test("2.9.1 request again: the window lifted over a stale Drive button leaves Request on top", function()
	local w, r, _, toasts = setup()
	r.W.Fire("DRIVE_BUTTON_STALE", true)
	w:advance(0.2)
	local b = r.env.WuberRequestButton
	local pill = r.W.UI.state.screens.confirm.request
	eq(r:topAt(pill), b, "the overlay is still on top after the window lifted itself")
	eq(r.W.UI.RequestButtonState(), "ready", "the Request button says ready")
	r:clickOn(pill)
	w:advance(1)
	ok(not said(toasts, AGAIN), "no \"" .. AGAIN .. "\"")
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one click sent the request")
	T.clean(w)
end)

test("2.9.1 request again: the overlay follows the game's UI scale change at once", function()
	local w, r = setup(function(rr) offsetUIParent(rr, 240, 0) end)
	local b = r.env.WuberRequestButton
	local pill = r.W.UI.state.screens.confirm.request
	r.env.UIParent:SetScale(0.8)
	offsetUIParent(r, 180, 0)
	r:fire("UI_SCALE_CHANGED")
	eq(r:topAt(pill), b, "after UI_SCALE_CHANGED the overlay lies over the pill again")
	T.clean(w)
end)

test("2.9.1 request again: a drag the game never ended is let go by the first click; the second books", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	ui.moving = true -- (OnDragStop never came)
	r.W.UI.SyncSecure()
	local pill = ui.screens.confirm.request
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "notplaced", "status: not placed")
	eq(why, "moving", "status names why: moving")
	ok(r.W.UI.RequestButtonLine():find("not placed (moving)", 1, true), "the status line says so: " .. r.W.UI.RequestButtonLine())
	r:clickOn(pill)
	w:advance(0.5)
	ok(said(toasts, AGAIN), "the first click asks for a second")
	eq(ui.moving, false, "the stale drag was let go")
	ok(r.W.UI.RequestButtonLine():find("Last missed click: notplaced moving", 1, true), "status keeps why the click missed: " .. r.W.UI.RequestButtonLine())
	r:clickOn(pill)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "the second click sent the request")
	T.clean(w)
end)

test("2.9.1 request again: /wuber status has the Request button line", function()
	local w, r = setup()
	local lines = {}
	local real = r.W.Print
	r.W.Print = function(t, ...) lines[#lines + 1] = tostring(t) return real(t, ...) end
	r.W.SlashCommand("status")
	r.W.Print = real
	local found
	for _, l in ipairs(lines) do if l:find("Request button: ready.", 1, true) then found = l end end
	ok(found, "status says \"Request button: ready.\" (got: " .. table.concat(lines, " / ") .. ")")
	-- nothing on screen to lie over: still ready
	r.W.UI.Toggle(false)
	w:advance(1)
	eq(r.W.UI.RequestButtonState(), "ready", "with the window shut the button is ready")
	T.clean(w)
end)

test("2.9.1 request again: the Drive button docks on its slot with UIParent moved", function()
	local function dockedAt(ox)
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
		T.settle(w)
		local W = d.W
		W.db.coach = true
		W.Char().wizard = true
		W.Driver.SetOnline(true)
		w:advance(2)
		if ox then offsetUIParent(d, ox, 0) end
		W.UI.Toggle(true) w:advance(1)
		W.UI.SelectTab("Drive") w:advance(1.5)
		ok(W.Drive.Button.Docked(), "docked on the Drive slot")
		local b, win = d.env.WuberDriveButton, W.UI.state.win
		local dx = b:GetLeft() * b:GetEffectiveScale() - win:GetLeft() * win:GetEffectiveScale()
		T.clean(w)
		return dx
	end
	local plain, moved = dockedAt(nil), dockedAt(240)
	ok(math.abs(plain - moved) < 1, ("the docked button sits at the same place in the window (%.1f vs %.1f)"):format(plain, moved))
end)
