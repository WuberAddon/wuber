-- #838: a player on a 1280x720, 1366x768 or 1280x800 game window, who never set the Window size slider, picks
-- Settings > This window > Window height > Tall. The window there is drawn under 115% (its share of a small screen),
-- so there is room for Tall: it must grow, not answer "Not enough room for Tall.".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

for _, size in ipairs({ { 1280, 720 }, { 1366, 768 }, { 1280, 800 } }) do
	local sw, sh = size[1], size[2]
	test(("tall: a player at %dx%d with no size chosen picks Tall and the window grows"):format(sw, sh), function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = sw, screenH = sh })
		T.settle(w)
		w:advance(5)
		local W, UI = r.W, r.W.UI
		local K = W.Mod("UI.Kit")
		UI.Toggle(true)
		w:advance(3)
		eq(W.db.scale, nil, "control: no window size chosen")
		local toasts, orig = {}, UI.Toast
		UI.Toast = function(msg, ...) toasts[#toasts + 1] = tostring(msg); return orig(msg, ...) end
		local scale = r.env.WuberFrame:GetScale()
		W.db.winHeight = "tall"
		UI.ApplyHeight(true) -- what the Window height control does
		w:advance(1)
		UI.Toast = orig
		ok(K.WinH() > 600, ("the window grows (height %s, scale %.2f, said %q)"):format(tostring(K.WinH()), scale, table.concat(toasts, " | ")))
		UI.ApplyScale()
		ok(math.abs(r.env.WuberFrame:GetScale() - scale) < 0.001, "Tall keeps the window's size")
		ok(K.PhoneH() * scale <= sh, ("the Tall window is on the screen: %.0f of %d"):format(K.PhoneH() * scale, sh))
		T.clean(w)
	end)
end
