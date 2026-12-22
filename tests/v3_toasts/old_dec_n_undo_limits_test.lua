-- Cases taken out of tests/dec/dec_n_undo_limits_test.lua when version 3 was split up: they look at the screens of the part "toasts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function tipOf(c, f)
	local S = H.state
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the control has a tooltip")
	if not fn then return "" end
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

-- every toast, as said and as returned
local function watch(W)
	local log = { said = {}, toasts = {} }
	local real = W.UI.Toast
	W.UI.Toast = function(text, ...)
		local t = real(text, ...)
		log.said[#log.said + 1] = tostring(text)
		log.toasts[#log.toasts + 1] = t or false
		log.last = t
		return t
	end
	return log
end

local function open(warlock, where)
	local w = T.newWorld()
	local c = warlock and T.driver(w, T.BOB) or T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.db.coach = true
	c.W.db.fold = { v = 1, pages = {}, narrow = true }
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings(where)
	w:advance(1)
	return w, c, c.W.UI.settings
end

test("dec n: Wide or narrow Reset says '3 settings reset.' with an Undo button; Undo puts every page's choice and Always narrow back", function()
	local w, c, st = open(false, "window")
	local W = c.W
	W.db.fold.pages = { home = "open", trips = "closed" }
	local log = watch(W)
	st.controls.foldReset:Click()
	w:advance(0.5)
	eq(W.db.fold.narrow, false, "the reset happened: Auto")
	eq(next(W.db.fold.pages), nil, "the reset happened: no page choice")
	eq(log.said[#log.said], "3 settings reset.", "the line counts what was reset")
	local t = log.last
	ok(type(t) == "table" and H.visible(t), "the toast shows")
	ok(t.undo and H.visible(t.undo), "with an Undo button")
	eq(t.undo.label:GetText(), "Undo", "the button's word")
	local tip = tipOf(c, t.undo)
	ok(tip:find("Undo", 1, true) and tip:find("Puts back what was just reset.", 1, true), "the button's tooltip: " .. tip)
	local tr, ur = H.rect(t), H.rect(t.undo)
	ok(ur.l >= tr.l and ur.l + ur.w <= tr.l + tr.w and ur.b >= tr.b and ur.b + ur.h <= tr.b + tr.h, "the button sits inside the toast")
	local xr = H.rect(t.text)
	ok(xr.l + xr.w <= ur.l, "the words end before the button")
	ok(W.UI.UndoPending(), "an Undo is up")
	w:advance(5)
	ok(H.visible(t), "still there after 5 s")
	t.undo:Click()
	w:advance(0.5)
	eq(W.db.fold.narrow, true, "Undo: Always narrow is back")
	eq(W.db.fold.pages.home, "open", "Undo: the home page's choice is back")
	eq(W.db.fold.pages.trips, "closed", "Undo: the trips page's choice is back")
	eq(st.controls.foldWide.value, "narrow", "Undo: the control shows Always narrow")
	ok(not H.visible(t), "the toast is gone")
	ok(not W.UI.UndoPending(), "no Undo is up")
	T.clean(w)
end)

test("dec n: the Undo lasts 10 seconds, then the reset is final and what it removed is forgotten", function()
	local w, c, st = open(false, "window")
	local W = c.W
	W.db.fold.pages = { home = "open" }
	local log = watch(W)
	st.controls.foldReset:Click()
	local t = log.last
	ok(type(t) == "table" and t.undoFn, "the Undo is armed")
	w:advance(9)
	ok(H.visible(t) and W.UI.UndoPending(), "there at 9 s")
	w:advance(2)
	ok(not H.visible(t), "gone after 10 s")
	ok(not W.UI.UndoPending(), "no Undo is up")
	eq(t.undoFn, nil, "the removed values are forgotten")
	if t.undo then t.undo:Click() end
	eq(W.db.fold.narrow, false, "a late click changes nothing")
	eq(next(W.db.fold.pages), nil, "the reset is final")
	T.clean(w)
end)

test("dec n: Reset twice: the second, empty reset does not take the Undo away; alone it says the old line", function()
	local w, c, st = open(false, "window")
	local W = c.W
	local log = watch(W)
	st.controls.foldReset:Click()
	w:advance(0.5)
	eq(log.said[#log.said], "1 setting reset.", "one thing was set (Always narrow): singular")
	local t = log.last
	st.controls.foldReset:Click()
	w:advance(0.5)
	eq(#log.said, 1, "the empty second reset says nothing")
	ok(H.visible(t) and W.UI.UndoPending(), "the Undo is still up")
	w:advance(11)
	st.controls.foldReset:Click()
	w:advance(0.5)
	eq(log.said[#log.said], "Every page is back to Auto", "nothing to undo: the old line")
	ok(not (log.last and log.last.undo and H.visible(log.last.undo)), "and no Undo button")
	T.clean(w)
end)
