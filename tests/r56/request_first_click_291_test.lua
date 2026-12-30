-- (2.9.1) Request first-click polish, the two causes left after the overlay fixes of request_again_291_test.lua:
--   a. Confirm's card slides up for 0.3 s as it opens (A.SlideUp, ui.animUntil): the Request overlay stayed off the pill
--      for the slide, and a quick first click fell on the pill ("One moment - click again"). It docks on the moving
--      pill now, out of combat, and looks again every 0.1 s until the pill holds still.
--      (3.0.0, decided by the maintainers) A click in the slide books nobody any more: nobody can have read the driver and the price yet,
--      and the second half of a double-click on a row of the driver list lands there. It says so, and the next click books.
--   b. another frame on top of the Request button (another addon's frame): /wuber status names that exact frame, from the
--      game's GetMouseFoci, and a missed click keeps its name.
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local AKEY = "anita lift"
local AGAIN = "One moment - click again"
local SOON = "One moment - click again"

local function setup()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	local toasts = {}
	local real = r.W.UI.Toast
	r.W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	T.openConfirm(r, AKEY)
	w:advance(1.5)
	return w, r, d, toasts
end

local function said(toasts, text)
	for _, t in ipairs(toasts) do if t == text then return true end end
	return false
end

-- back to Home, then the driver's card again: its slide-up plays (ui.animUntil ahead)
local function reopen(w, r)
	r.W.UI.Show("home")
	w:advance(1.5)
	r.W.UI.Show("confirm", AKEY)
	w:advance(0.12)
end

test("2.9.1 request first click: the overlay is on the Request button during Confirm's slide-up", function()
	local w, r = setup()
	reopen(w, r)
	local ui = r.W.UI.state
	ok((tonumber(ui.animUntil) or 0) > r.env.GetTime(), "the card is still sliding up (animUntil ahead)")
	local b = r.env.WuberRequestButton
	local pill = P.request(r)
	ok(b and b:IsShown(), "the Request overlay is shown during the slide")
	eq(r:topAt(pill), b, "the frame on top at the Request button is its secure overlay, mid-slide")
	T.clean(w)
end)

test("2.9.1 request first click: a click during Confirm's slide-up asks nobody and says so; the first one after it books", function()
	local w, r, _, toasts = setup()
	reopen(w, r)
	local ui = r.W.UI.state
	ok((tonumber(ui.animUntil) or 0) > r.env.GetTime(), "the card is still sliding up")
	r:clickOn(P.request(r))
	w:advance(0.1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 0, "nobody is asked for a driver that nobody can have read yet")
	eq(#w.whispers, 0, "nor whispered")
	ok(said(toasts, SOON), "it says so (toasts: " .. table.concat(toasts, " | ") .. ")")
	w:advance(0.4)
	for i = #toasts, 1, -1 do toasts[i] = nil end
	r:clickOn(P.request(r))
	w:advance(1)
	ok(not said(toasts, AGAIN) and not said(toasts, SOON), "no \"" .. AGAIN .. "\" (toasts: " .. table.concat(toasts, " | ") .. ")")
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one click sent the request")
	T.clean(w)
end)

test("2.9.1 request first click: the overlay follows the pill to where the slide ends", function()
	local w, r = setup()
	reopen(w, r)
	w:advance(1)
	local b = r.env.WuberRequestButton
	local pill = P.request(r)
	eq(r:topAt(pill), b, "after the slide the overlay lies over the pill")
	eq(r.W.UI.RequestButtonState(), "ready")
	T.clean(w)
end)

-- another addon's frame over the Request button, on top of the overlay
local function blocker(r, name)
	local pill = P.request(r)
	local f = r.env.CreateFrame("Frame", name, r.env.UIParent)
	f:SetFrameStrata("TOOLTIP")
	f:SetAllPoints(pill)
	f:EnableMouse(true)
	f:Show()
	return f, pill
end

test("2.9.1 request first click: /wuber status names the frame on top of the Request button", function()
	local w, r = setup()
	local f, pill = blocker(r, "SomeAddonCoverFrame")
	r:hoverOn(pill)
	eq(r:topAt(pill), f, "the other addon's frame is on top")
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "covered", "status: covered")
	eq(why, "SomeAddonCoverFrame", "status names the exact frame")
	ok(r.W.UI.RequestButtonLine():find("covered by SomeAddonCoverFrame", 1, true), "the line says so: " .. r.W.UI.RequestButtonLine())
	f:Hide()
	r:hoverOn(pill)
	eq(r.W.UI.RequestButtonState(), "ready", "gone: ready again")
	T.clean(w)
end)

test("2.9.1 request first click: an unnamed frame on top is named by its named parent", function()
	local w, r = setup()
	local holder = r.env.CreateFrame("Frame", "SomeAddonHolder", r.env.UIParent)
	holder:SetAllPoints(r.env.UIParent)
	holder:Show()
	local pill = P.request(r)
	local f = r.env.CreateFrame("Button", nil, holder)
	f:SetFrameStrata("TOOLTIP")
	f:SetAllPoints(pill)
	f:EnableMouse(true)
	f:Show()
	r:hoverOn(pill)
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "covered")
	eq(why, "SomeAddonHolder > Button")
	T.clean(w)
end)

test("2.9.1 request first click: a missed click keeps the name of the frame the game had on top", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	local pill = P.request(r)
	ui.moving = true -- (OnDragStop never came: the overlay is off, the click falls on the pill)
	r.W.UI.SyncSecure()
	r:hoverOn(pill)
	r:clickOn(pill)
	w:advance(0.5)
	ok(said(toasts, AGAIN), "the first click asks for a second")
	local line = r.W.UI.RequestButtonLine()
	ok(line:find("Last missed click: notplaced moving, top: ", 1, true), "status names what was on top: " .. line)
	ok(ui.requestMiss and ui.requestMiss.top, "the top frame's name is kept")
	T.clean(w)
end)

test("3.0.0 request first click: a drag whose end never came is over with the next click, wherever it falls: Request books at the first", function()
	local w, r = setup()
	local ui = r.W.UI.state
	local pill = ui.screens.confirm.request
	ui.moving = true -- (OnDragStop never came)
	r.W.UI.SyncSecure()
	r:fire("GLOBAL_MOUSE_DOWN", "LeftButton") -- (a click somewhere in the world)
	ok(ui.moving, "not yet at the press: a button laid under the pointer now would swallow the click")
	r:fire("GLOBAL_MOUSE_UP", "LeftButton")
	w:advance(0.1)
	ok(not ui.moving, "the click ended the drag")
	eq(r:topAt(pill), r.env.WuberRequestButton, "the Request overlay is back on the button")
	r:clickOn(pill)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one request went, and only one")
	T.clean(w)
end)

test("2.9.1 request first click: no GetMouseFoci or GetMouseFocus: the status works as before", function()
	local w, r = setup()
	local env = r.env
	local foci, focus = env.GetMouseFoci, env.GetMouseFocus
	env.GetMouseFoci, env.GetMouseFocus = nil, nil
	eq(r.W.UI.RequestButtonState(), "ready")
	env.GetMouseFoci = function() error("boom") end -- (a failing call is caught)
	eq(r.W.UI.RequestButtonState(), "ready")
	env.GetMouseFoci, env.GetMouseFocus = foci, focus
	T.clean(w)
end)

-- (c2 lift) legacy GetMouseFocus() fallback detects covering frame when GetMouseFoci is absent
test("2.9.1 request first click: legacy GetMouseFocus fallback names covering frame when pointer is over Request", function()
	local w, r = setup()
	local env = r.env
	local pill = P.request(r)
	local foci, focus = env.GetMouseFoci, env.GetMouseFocus
	env.GetMouseFoci = false
	env.GetMouseFocus = function() return { GetName = function() return "LegacyFocusBlocker" end } end
	r:hoverOn(pill)
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "covered", "legacy GetMouseFocus detects covering frame")
	eq(why, "LegacyFocusBlocker", "legacy GetMouseFocus names exact blocker")
	env.GetMouseFoci, env.GetMouseFocus = foci, focus
	T.clean(w)
end)

-- (c4 lift) synthetic missed click records blocker even if IsMouseOver is false, and ignores WorldFrame
test("2.9.1 request first click: synthetic RequestMissed records covering frame and ignores WorldFrame", function()
	local w, r = setup()
	local ui = r.W.UI.state
	local pill = P.request(r)
	local b = r.env.WuberRequestButton
	local other = r.env.CreateFrame("Frame", "OtherAddonBlocker", r.env.UIParent)
	local origFoci = r.env.GetMouseFoci
	r:moveMouse(5, 5)
	r.env.GetMouseFoci = function() return { other } end
	r.W.UI.RequestMissed()
	eq(ui.requestMiss and ui.requestMiss.why, "covered OtherAddonBlocker", "synthetic missed click records blocker")
	ok(r.W.UI.RequestButtonLine():find("Last missed click: covered OtherAddonBlocker.", 1, true),
		"status line shows synthetic missed blocker: " .. r.W.UI.RequestButtonLine())
	r.env.GetMouseFoci = function() return { r.env.WorldFrame } end
	r.W.UI.RequestMissed()
	eq(ui.requestMiss and ui.requestMiss.why, "late", "WorldFrame is never reported as a blocker")
	ok(b and b:IsShown(), "overlay stays shown")
	r.env.GetMouseFoci = origFoci
	T.clean(w)
end)
