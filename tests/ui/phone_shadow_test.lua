-- Tests of the handset's drop shadow (Wuber/UI/Phone.lua buildPhone, win.shadow).
--   G62: the shadow reached 28 px below the handset at the bottom corners but only 16 px above it
--   (every part was moved 6 px down), a long smudge bottom left and right. The bottom now reaches as
--   far as the top, folded (360) and unfolded (720): the two share the code.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function fold(c, W, wide)
	c.wide = wide and true or false
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
end

test("ui.phone G62: the drop shadow reaches as far below the handset as above it, folded and unfolded", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	c.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	UI.Toggle(true)
	w:advance(3)
	UI.OpenSettings() -- a page that unfolds
	w:advance(1)
	local ph = UI.state.phone
	local win = UI.state.win
	ok(ph and win and win.shadow and win.shadow.parts, "the handset and its shadow")
	local p = win.shadow.parts
	for _, wide in ipairs({ false, true, false }) do
		fold(c, W, wide)
		w:advance(1)
		local what = wide and "unfolded" or "folded"
		eq(win:GetWidth(), wide and 720 or 360, what .. ": the window's width")
		local hr = H.rect(ph)
		local top = hr.b + hr.h
		local reach = {
			TL = H.rect(p.TL).b + H.rect(p.TL).h - top, TR = H.rect(p.TR).b + H.rect(p.TR).h - top,
			T = H.rect(p.T).b + H.rect(p.T).h - top,
			BL = hr.b - H.rect(p.BL).b, BR = hr.b - H.rect(p.BR).b, B = hr.b - H.rect(p.B).b,
		}
		for _, k in ipairs({ "BL", "B", "BR" }) do
			ok(math.abs(reach[k] - reach.TL) <= 1, what .. ": " .. k .. " reaches " .. reach[k]
				.. " px below the handset, the top " .. reach.TL .. " px above")
		end
		ok(math.abs(reach.TR - reach.TL) <= 1 and math.abs(reach.T - reach.TL) <= 1, what .. ": the top is even")
		ok(reach.TL > 0, what .. ": the shadow still shows above the handset (" .. reach.TL .. ")")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
