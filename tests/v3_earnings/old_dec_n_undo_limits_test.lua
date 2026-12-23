-- Cases taken out of tests/dec/dec_n_undo_limits_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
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

test("dec n: Earnings Reset stats: 'Counts reset.' with Undo; Undo adds back exactly what was taken away", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR = W.Drive
	W.db.drive.stats = { rides = 7, copper = 12345, tips = 300 }
	DR.session = { rides = 2, copper = 400, tips = 0 }
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	local log = watch(W)
	-- the player scrolls down to Reset stats
	ok(a:scrollIntoView(e.reset), "Reset stats scrolls into view")
	a:click(e.reset) w:advance(0.5)
	a:click(e.reset)
	w:advance(0.5)
	local ever, sess = DR.Stats()
	eq(ever.rides + ever.copper + ever.tips + sess.rides + sess.copper + sess.tips, 0, "the counts are zero")
	eq(log.said[#log.said], "Counts reset.")
	local t = log.last
	ok(t and t.undo and H.visible(t.undo), "the Undo button")
	eq(t.undo.label:GetText(), "Undo")
	-- a ride counted in between stays counted
	W.db.drive.stats.rides = 1
	t.undo:Click()
	w:advance(0.5)
	ever, sess = DR.Stats()
	eq(ever.rides, 8, "ever: 7 back, and the one since")
	eq(ever.copper, 12345)
	eq(ever.tips, 300)
	eq(sess.rides, 2)
	eq(sess.copper, 400)
	-- nothing to take away: the old line, no Undo
	DR.ResetStats()
	w:advance(11)
	ok(a:scrollIntoView(e.reset), "Reset stats scrolls into view again")
	a:click(e.reset) w:advance(0.5)
	a:click(e.reset)
	w:advance(0.5)
	eq(log.said[#log.said], "Counts reset", "all zero already: the old line")
	T.clean(w)
end)
