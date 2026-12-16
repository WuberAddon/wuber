-- (2.7.2) "Streaming: login cover marker" (UI.StreamMark): the Wuber Streamer Kit shows the game on stream only while it
-- sees this block in OBS's game picture, so it must be there exactly while the player is in the world with the setting on,
-- gone at once on the way out (a loading screen, logout), the same number of screen pixels at any UI scale, and exactly
-- two pure colours.
-- Run: lua5.1 tests/run.lua --files=ui/stream_mark_test
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function world(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts or { screenW = 1365, screenH = 768 })
	w:advance(15)
	return w, r, r.W
end

local function mark(W) return W.Mod("UI.StreamMark") end
-- the block's size in screen pixels, as the kit will see it in the game picture
local function pixels(r, f)
	local _, ph = r.env.GetPhysicalScreenSize()
	local k = (tonumber(f:GetEffectiveScale()) or 1) * ph / 768
	return math.floor(f:GetWidth() * k + 0.5), math.floor(f:GetHeight() * k + 0.5)
end

test("stream mark: off by default, so no block is drawn after login", function()
	local w, r, W = world()
	eq(W.db.streamMark, false, "the default is off")
	ok(not mark(W).IsShown(), "no block while the setting is off")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stream mark: the Settings switch draws the block at once, top left, 32 x 16 screen pixels in two pure colours", function()
	local w, r, W = world()
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.OpenSettings("window")
	w:advance(1)
	local ctl = W.UI.settings.controls.streamMark
	ok(ctl, "the row is on the This window page")
	ok(r:scrollIntoView(ctl), "the switch scrolls into view")
	r:clickOn(ctl)
	w:advance(1)
	eq(W.db.streamMark, true, "on after the click")
	local M = mark(W)
	ok(M.IsShown(), "the block is drawn")
	local f = M.frame
	local p, rel, rp, x, y = f:GetPoint(1)
	eq(p, "TOPLEFT", "anchored by its top left")
	eq(rp, "TOPLEFT", "to the top left of the screen")
	eq(x, 0, "no gap on the left") eq(y, 0, "no gap on top")
	eq(f:GetFrameStrata(), "TOOLTIP", "above everything Wuber and the game draw")
	local pw, ph = pixels(r, f)
	eq(pw, 32, "two 16-pixel blocks wide") eq(ph, 16, "16 pixels tall")
	local a, b = H.state[f.a].color, H.state[f.b].color
	eq(table.concat(a, ","), "1,0,1,1", "the first block is pure magenta")
	eq(table.concat(b, ","), "0,1,0,1", "the second block is pure green")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stream mark: gone at once when leaving the world, back after the loading screen, gone at logout", function()
	local w, r, W = world()
	W.db.streamMark = true
	W.Fire("SETTINGS", "streamMark")
	local M = mark(W)
	ok(M.IsShown(), "shown in the world")
	r:fire("PLAYER_LEAVING_WORLD")
	ok(not M.IsShown(), "hidden the moment the world is left (no frame of a loading or login screen has it)")
	W.Fire("SETTINGS", "streamMark")
	ok(not M.IsShown(), "a settings change outside the world does not bring it back")
	r:fire("PLAYER_ENTERING_WORLD", false, true)
	ok(M.IsShown(), "back once the world is entered again")
	r:fire("PLAYER_LOGOUT")
	ok(not M.IsShown(), "hidden at logout")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stream mark: switched off, the block goes at once", function()
	local w, r, W = world()
	W.db.streamMark = true
	W.Fire("SETTINGS", "streamMark")
	local M = mark(W)
	ok(M.IsShown(), "shown")
	W.db.streamMark = false
	W.Fire("SETTINGS", "streamMark")
	ok(not M.IsShown(), "hidden once the setting is off")
	T.clean(w)
end)

test("stream mark: the same 32 x 16 screen pixels on a 1080p and a 4K screen and after a UI scale change", function()
	for _, case in ipairs({ { 1920, 1080 }, { 3840, 2160 }, { 2688, 2160 } }) do
		local w, r, W = world({ screenW = 1365, screenH = 768, physW = case[1], physH = case[2] })
		W.db.streamMark = true
		W.Fire("SETTINGS", "streamMark")
		local M = mark(W)
		local pw, ph = pixels(r, M.frame)
		eq(pw .. "x" .. ph, "32x16", "on " .. case[1] .. "x" .. case[2])
		r.env.UIParent:SetScale(0.64)
		r:fire("UI_SCALE_CHANGED")
		pw, ph = pixels(r, M.frame)
		eq(pw .. "x" .. ph, "32x16", "after a UI scale change on " .. case[1] .. "x" .. case[2])
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)
