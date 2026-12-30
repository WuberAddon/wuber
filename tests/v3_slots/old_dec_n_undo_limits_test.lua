-- Cases taken out of tests/dec/dec_n_undo_limits_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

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

test("dec n: Big button position Reset: '1 setting reset.' and Undo puts the saved place back", function()
	local w, c, st = open(true, "driving")
	local W = c.W
	local b = W.db.drive.button
	ok(type(b) == "table", "the big button's saved table")
	b.pos = { "CENTER", "CENTER", 111, -77 }
	local pos0 = b.pos
	local log = watch(W)
	st.controls["drive.resetPos"]:Click()
	w:advance(0.5)
	eq(W.Drive.PlacedPosition(), nil, "the place is forgotten (this character's; Drive.Button)")
	eq(log.said[#log.said], "1 setting reset.")
	local t = log.last
	ok(t and t.undo and H.visible(t.undo), "the Undo button")
	t:Click() -- a click on the toast itself undoes too
	w:advance(0.5)
	local back = W.Drive.PlacedPosition()
	eq(type(back) == "table" and table.concat({ tostring(back[1]), tostring(back[2]), tostring(back[3]), tostring(back[4]) }, " ") or tostring(back),
		table.concat({ pos0[1], pos0[2], pos0[3], pos0[4] }, " "), "Undo: the saved place is back")
	T.clean(w)
end)
