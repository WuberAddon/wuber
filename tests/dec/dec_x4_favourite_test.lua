-- Decisions X4: on Confirm the word "Favourite" under the heart keeps a 12 px margin (it ended about
-- 1 px from the card's edge), and still stands clear of the service and driver lines. Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function riderWorld(narrow)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local t0 = r.env.GetTime()
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = t0, queue = 0, ver = "2.3.0" }
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	r.W.db.tipPct = 10
	r.W.db.fold = { v = 1, pages = {}, narrow = narrow }
	return w, r
end

for _, narrow in ipairs({ true, false }) do
	test("dec x4: the Favourite word is by its heart, 12 px inside the page and clear of the driver card (" .. (narrow and "folded" or "unfolded") .. ")", function()
		local w, r = riderWorld(narrow)
		r.W.UI.Toggle(true)
		w:advance(3)
		r.W.UI.Show("confirm", "mia runner")
		w:advance(3)
		-- (3.0.0: the heart and its word stand under the driver's card now, in the row of signs)
		local s = r.W.UI.state.screens.confirm
		local word, heart, card, page = H.rect(s.fav.word), H.rect(s.fav.heart), H.rect(s.card), H.rect(s.column)
		eq(s.fav.word:GetText(), "Favourite")
		ok(H.visible(s.fav.heart) and H.visible(s.fav.word), "both are there")
		ok(word.l + word.w <= page.l + page.w - 12 + 0.5, "the word ends " .. (page.l + page.w - word.l - word.w) .. " px from the page's right edge")
		ok(word.b + word.h <= card.b + 0.5 and heart.b + heart.h <= card.b + 0.5, "clear of the driver's card")
		ok(word.l >= heart.l + heart.w - 1 and word.l <= heart.l + heart.w + 12, "the word is by the heart")
		T.clean(w)
	end)
end
