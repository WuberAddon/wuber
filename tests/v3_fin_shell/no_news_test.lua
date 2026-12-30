-- Version 3 has no What's new: no card comes after an update, no way leads to one, and what an older Wuber saved about it does no harm.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("no news: a player who updated gets no card, with any value an older Wuber saved, and keeps what they saved", function()
	for _, old in ipairs({ {}, { newsSeen = "2.9.9", newsCard = true }, { newsSeen = "2.3.2", newsCard = false }, { newsSeen = 7, newsCard = "yes" } }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, sizeAsked = true, tipsOn = false, newsSeen = old.newsSeen, newsCard = old.newsCard, scale = 1.1 } } })
		w:advance(30)
		eq(r.W.UI.OtherCardUp(), nil, "no card by itself")
		r.W.UI.Toggle(true)
		w:advance(20)
		eq(r.W.UI.OtherCardUp(), nil, "nor with the window open")
		eq(rawget(r.env, "WuberNewsCard"), nil, "the card is not there")
		eq(r.W.db.scale, 1.1, "the rest of the settings stands")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("no news: a typed /wuber news is answered like any unknown word, and /wuber why goes through", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	T.settle(w)
	local function said(words)
		local n = #r.chatLines
		local shown = r.W.UI.IsShown()
		r:slash(words)
		w:advance(1)
		local out = {}
		for i = n + 1, #r.chatLines do out[#out + 1] = tostring(r.chatLines[i]) end
		if r.W.UI.IsShown() ~= shown then out[#out + 1] = "window" r.W.UI.Toggle(shown) w:advance(1) end
		return table.concat(out, "\n")
	end
	local other = said("/wuber qwertz")
	for _, word in ipairs({ "news", "whatsnew", "new" }) do eq(said("/wuber " .. word), other, "/wuber " .. word) end
	ok(#said("/wuber why") > 0, "/wuber why answers")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("no news: Settings, Riding has no Update card, the search does not find it, and its rows stand without a hole", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, newsCard = true } } })
	T.settle(w)
	r.W.UI.Toggle(true)
	r.W.UI.OpenSettings("riding")
	w:advance(1)
	local st = r.W.UI.settings
	eq(st.controls.newsCard, nil, "no switch")
	for _, words in ipairs({ "update card", "what's new" }) do
		for _, hit in ipairs(r.W.Mod("UI.Settings.Find").match(words)) do ok(hit.label ~= "Update card", words) end
	end
	-- the row that stood over it was Weekly recap, which is gone too: the rows of that group stand one under the other. Suggestions is the last of
	-- them now, so what is under it is the next group with its heading, as far away as this group is from the one before it
	local rows = {}
	for _, row in ipairs(st.rows) do if row:IsShown() and row:GetTop() then rows[#rows + 1] = row end end
	table.sort(rows, function(a, b) return a:GetTop() > b:GetTop() end)
	local at
	for i, row in ipairs(rows) do if row == st.controls.suggestions.row then at = i end end
	ok(at and rows[at + 1], "a row stands under Suggestions")
	local first
	for i, row in ipairs(rows) do if row == st.controls.flightOffers.row then first = i end end
	ok(first and rows[first - 1] and first < at, "control: the group's first row, and a row of the group before it")
	for i = first + 1, at do
		local gap = rows[i - 1]:GetBottom() - rows[i]:GetTop()
		ok(math.abs(gap) <= 0.5, "no hole in the group, over its row " .. i - first + 1 .. " (" .. tostring(gap) .. ")")
	end
	local usual = rows[first - 1]:GetBottom() - rows[first]:GetTop()
	local gap = rows[at]:GetBottom() - rows[at + 1]:GetTop()
	ok(rows[at + 1] == st.controls.showDriverNotes.row and math.abs(gap - usual) <= 0.5, "no hole under it (" .. tostring(gap) .. ", between groups " .. tostring(usual) .. ")")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)
