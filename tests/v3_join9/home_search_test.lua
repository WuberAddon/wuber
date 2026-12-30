-- Version 3: what scrolls on Ride home goes away under the search box and the place chips, never behind them: the box is glass.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("v3 home: the page scrolls from the lower edge of the head on, and its first card stands where it stood", function()
	for _, listed in ipairs({ false, true }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
		w:advance(15)
		local W = r.W
		W.db.coach, W.db.heardSellers = true, true
		local heard = {}
		for i = 1, 8 do
			heard[i] = { key = "seller" .. i, name = "Seller " .. string.char(64 + i), place = "Undercity", price = 5000, at = r.env.GetTime() - i, where = "Trade", text = "WTS summons" }
		end
		W.Heard.List = function() return heard end
		if listed then
			for i = 1, 12 do
				local name = "Driver" .. string.char(64 + i) .. " Lift"
				W.drivers[name:lower()] = { name = name, key = name:lower(), dest = i % 2 == 0 and "Undercity" or "Ratchet", price = 10000 + i, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime() }
			end
		end
		W.UI.Toggle(true)
		w:advance(6)
		W.UI.Show("home")
		W.UI.RefreshNow()
		w:advance(1)
		local s = W.UI.state.screens.home
		local head = s.head:GetBottom()
		ok(s.search:GetBottom() >= head - 0.5, "control: the box is in the head")
		ok(s.clip:GetTop() <= head + 0.5, "the view begins " .. (s.clip:GetTop() - head) .. " over the head's edge")
		eq(math.floor(head - s.column.body:GetTop() + s.column.main.top + 0.5), 8, "the first card, from the head")
		ok(s.clip.max > 60, "control: it scrolls")
		T.clean(w)
	end
end)
