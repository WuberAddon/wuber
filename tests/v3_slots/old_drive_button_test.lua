-- Cases taken out of tests/drive/button_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- what is wrong with one label now, or nil
local function cut(fs, what, maxLines)
	if not fs:IsVisible() then return nil end
	local tr = H.truncation(fs)
	if tr then return ("%s cut%s: '%s' (needs %.0f of %.0f)"):format(what, tr.stale and " (stale)" or "", tostring(fs:GetText()), tr.need or 0, tr.room or 0) end
	local n = H.textLines(fs)
	if maxLines and n and n > maxLines then return ("%s on %d lines: '%s'"):format(what, n, tostring(fs:GetText())) end
	return nil
end

test("Drive.Button BRIEF18: the Drive tab's pills never cut their words ('Advertis...'), steady and when the font arrives late", function()
	-- the window opened on the Drive tab while the game is still loading the addon font (its own first-open
	-- refreshes run too early), then the font arrives
	local w = T.newWorld()
	w.fontReadyAt = (w.time or 0) + 25
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W, env = d.W, d.env
	W.db.coach = true
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	w:advance(2)
	ok(w.time < w.fontReadyAt, "the window opened before the font arrived")
	local v = W.Driver.ui.console
	ok(v and v.advert and v.advert:IsVisible(), "the Advertise pill shows")
	w:advance(w.fontReadyAt - w.time + 3)
	local bad = {}
	for fs in pairs(W.Theme.allText) do
		local p = cut(fs, "'" .. tostring(fs:GetText()) .. "'", nil)
		if p and #bad < 12 then bad[#bad + 1] = p end
	end
	eq(#bad, 0, "the font arrived: nothing in the window is cut:\n  " .. table.concat(bad, "\n  "))
	-- steady: every word each of the three pills can take, drawn on whole pixels at three screens (2.6.0: each pill is
	-- as wide as its own words, Console.lua buildControls, so each is checked with its own; Warlocks stands in Advertise's place)
	local was = H.TEXT_PIXELS
	local own = {
		[v.open] = { "Open", "Stop driving", "Start", "Stop" },
		[v.pause] = { "Pause", "Resume" },
		[v.advert] = { "Advertise", "Advertise!", "Advert 15m", "In combat", "No channel", "Warlocks" },
	}
	for _, px in ipairs({ 0.6, 0.75, 1, 1.5 }) do
		H.TEXT_PIXELS = { px = px, snap = "round", track = 0 }
		for _, pill in ipairs({ v.open, v.pause, v.advert }) do
			for _, word in ipairs(own[pill]) do
				pill:SetLabel(word)
				local p = cut(pill.label, ("pill '%s' at %.2f px/unit"):format(word, px), 2)
				if p and #bad < 12 then bad[#bad + 1] = p end
			end
		end
	end
	H.TEXT_PIXELS = was
	eq(#bad, 0, "every pill word fits:\n  " .. table.concat(bad, "\n  "))
	T.clean(w)
end)
