-- Cases taken out of tests/ui/lists_test.lua when version 3 was split up: they look at the screens of the part "earnings" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function scene()
	local w = T.newWorld()
	local c = w:addClient("Wuber TestCharacter", { spot = "Orgrimmar", class = "WARLOCK", screenW = 1920, screenH = 1080, money = 1000000 })
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	c.wide = true
	local W = c.W
	W.db.coach = true
	W.db.openMapHint = true
	local t0 = c.env.GetTime()
	local names = { "Anita Lift", "Mia Runner", "Bob Stone", "Cal Brown", "Dee Moon", "Eve Star", "Fay Wind", "Gus Hill" }
	for i, n in ipairs(names) do
		local k = n:lower()
		W.drivers[k] = { name = n, key = k, dest = i % 2 == 0 and "Ratchet" or "Undercity", price = 5000 + i * 100,
			state = "open", team = (i % 3) + 1, service = n:match("^(%a+)") .. "'s Rides", heard = t0 }
	end
	return w, c, W
end

-- (round 13, I18) the reviewer's cut words, each with room now: the pay pill ('Waiting for Mia to open
-- tra...'), Earnings' top window ('Top window: 17:00-20:...'), the console's fare ('50s to
-- Orgrim...') and word, and the crew's add field ('Add by name (Name-Realm or Nam...'). (The
-- crew's shard counts, '14 sh...', are reworded by round 13's I10.)
test("r13 I18: the reviewer's cut words have room (pay, top window, fare, crew's add field)", function()
	local w, c, W = scene()
	local UI, D = W.UI, W.Driver
	local S = H.state
	local function find(text)
		for _, obj in ipairs(c.widgets) do
			local s = S[obj]
			if s and s.otype == "FontString" and s.text == text and H.visible(obj) then return obj end
		end
	end
	UI.Toggle(true)
	w:advance(3)
	-- the pay pill
	W.ride = { id = "r13", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = c.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
	W.Fire("RIDE")
	w:advance(1)
	UI.Show("found")
	w:advance(1)
	local pill = find("Waiting for Mia to trade")
	ok(pill, "the pay pill's words")
	ok(pill and not H.truncation(pill), "not cut")
	W.ride = nil
	W.Fire("RIDE")
	w:advance(1)
	-- the console: its word and fare
	W.Char().wizard = true
	UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	D.RefreshNow()
	w:advance(1)
	local v = D.ui.drive
	ok(v and v.fare and H.visible(v.fare.text), "the fare shows")
	eq(H.truncation(v.fare.text), nil, "the fare is not cut: " .. tostring(v.fare.text:GetText()))
	eq(H.truncation(v.status.word), nil, "the word is not cut: " .. tostring(v.status.word:GetText()))
	-- Earnings' top window: its words are never held to a width
	D.ShowScreen("earnings")
	w:advance(1)
	local s = (D.ui.subs and D.ui.subs.earnings) or UI.drive.screens.earnings
	s.top:Set("Top window: 17:00–20:00", "white")
	eq(H.textRoom(s.top.text), nil, "the top window's words are not held to a width")
	-- (design round 4, F) the tip is caption text now, not a pill: its label shows the whole sentence, is not cut, and sits inside the page
	eq(s.top.text:GetText(), "Top window: 17:00–20:00", "the label holds the whole sentence")
	eq(H.truncation(s.top.text), nil, "the top window's label is not cut")
	ok(s.top:GetWidth() >= W.Theme.MeasureText("Top window: 17:00–20:00", "caption", "regular") + 2, "its frame has room for the words")
	local rcv = s.top:GetParent()
	local pr = rcv and rcv.GetRight and rcv:GetRight()
	local tr = s.top:GetLeft() and (s.top:GetLeft() + s.top:GetWidth())
	ok(not pr or not tr or tr <= pr + 0.5, "the label sits inside the page (right edge " .. tostring(tr) .. " of " .. tostring(pr) .. ")")
	-- the crew's add field
	D.ShowScreen("crew")
	w:advance(1)
	local hint = find("Name or Name-Realm")
	ok(hint, "the add field's hint")
	ok(hint and not H.truncation(hint), "not cut")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)
