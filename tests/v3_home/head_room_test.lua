-- Ride home's title and the window's buttons beside it: the title never lies under one of them, whatever came and went since it was
-- laid. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 home: the title keeps clear of the Wide button that was away for a moment, " .. locale, function()
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", screenW = 1920, screenH = 1080, locale = locale, languageOn = locale ~= "enUS",
			saved = { Wuber = { coach = true, advanced = true, suggestions = false, tipsOn = false } } })
		T.settle(w)
		w:advance(20)
		local W = r.W
		W.UI.Toggle(true)
		w:advance(2)
		if W.UI.state.coaching then W.UI.EndCoach() end
		W.UI.Show("home")
		W.drivers = {}
		for i = 1, 4 do
			W.drivers["driver" .. i] = { name = "Driver" .. i, key = "driver" .. i, dest = "Undercity", price = 10000, state = "open", team = 3, crew = 3, queue = 0,
				service = "Driver" .. i, heard = r.env.GetTime() }
		end
		W.Fire("DRIVERS")
		W.UI.Refresh(true)
		w:advance(1)
		local s, fold = W.UI.state.screens.home, W.UI.state.phone.fold
		local function clear(when)
			ok(fold:IsVisible(), when .. ": Wide is there")
			local over = s.header:GetLeft() + s.header:GetStringWidth() - fold:GetLeft()
			ok(s.header:GetRight() <= fold:GetLeft() + 0.5 or over <= 0, when .. ": the title ends before it (" .. over .. ")")
		end
		clear("as it opens")
		-- the button goes, the list is drawn, and it is back before the next frame
		fold:Hide()
		W.UI.HeadLayout()
		W.UI.Refresh(true)
		W.UI.RefreshNow()
		fold:Show()
		W.UI.HeadLayout()
		w:advance(0.2)
		clear("back again")
		-- a page over it with the x alone, and back
		for _, there in ipairs({ "settings", "driver" }) do
			if there == "settings" then W.UI.OpenSettings() else W.UI.Show("confirm", "driver1") end
			w:advance(1)
			W.UI.Refresh(true)
			if there == "settings" then W.UI.CloseSettings() else W.UI.Show("home") end
			W.UI.Refresh(true)
			w:advance(1)
			clear("back from " .. there)
		end
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end)
end
