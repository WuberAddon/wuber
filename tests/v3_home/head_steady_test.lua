-- Ride home's head (UI/Rider/Home.lua, buildTitle): how large the title is drawn and how tall the head is follow from its words and the room, never from
-- how it was drawn before. "Drivers to Kargath" fits beside the window's buttons only in the smaller size. Measured as it stood it was drawn
-- small, large, small... , each time in a head of another height, and in the game, which tells a new size after the layout, the page was laid out
-- without end: the window stood still for seconds and its head stayed empty. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Late = dofile(T.dir .. "/lib/late_sizes.lua")(H)
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")

local PLACES = { "Kargath", "Kargath", "Kargath", "Kargath", "Kargath", "Undercity", "Booty Bay", "Gadgetzan", "Everlook", "Tarren Mill", "Blackrock Mountain", "Thunder Bluff" }

-- a rider with a narrow window, the list of `count` drivers, and the shipped fonts' widths
local function page(locale, count, fn)
	local plain = H.textMetrics
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", screenW = 1920, screenH = 1080, locale = locale, languageOn = locale ~= "enUS" or nil,
		saved = { Wuber = { coach = true, sizeAsked = true, suggestions = false, tipsOn = false } } })
	T.settle(w)
	w:advance(20)
	H.textMetrics = TL
	local ran, err = pcall(function()
		local W = r.W
		W.drivers = {}
		for i = 1, count do
			local key = "driver" .. i
			W.drivers[key] = { name = "Driver" .. i, key = key, dest = PLACES[(i - 1) % #PLACES + 1], price = 10000 + i * 100, state = i % 6 == 0 and "busy" or "open", team = 3, crew = 3,
				queue = 0, service = "Driver" .. i, heard = r.env.GetTime() }
		end
		W.UI.Toggle(true)
		w:advance(2)
		if W.UI.state.coaching then W.UI.EndCoach() end
		W.UI.state.homeList = true
		W.UI.Show("home")
		W.UI.Refresh(true)
		w:advance(1)
		fn(w, r, W, W.UI.state.screens.home)
	end)
	H.textMetrics = plain
	if not ran then error(err, 0) end
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 home: the title of every place has one size and the head one height, however often it is laid, " .. locale, function()
		page(locale, 3, function(_, _, W, s)
			local head, wide, smaller = s.titles, s.titles:GetWidth(), 0
			head.line:SetText(W.Lf("%d open · %d online", 5, 8))
			for _, p in ipairs(W.PLACES) do
				local words = W.Lf("Drivers to %s", W.PlaceLabel(p.name))
				head.title:SetText(words)
				local high = head:Fit(wide)
				local size = head.title.wuberBase
				if size ~= W.Theme.SIZE.title then smaller = smaller + 1 end
				for again = 2, 4 do
					eq(head:Fit(wide), high, words .. ": the height, time " .. again)
					eq(head.title.wuberBase, size, words .. ": the size, time " .. again)
				end
			end
			ok(smaller > 0, "some places are drawn smaller, or this test sees nothing")
		end)
	end)
end

test("v3 home: 60 drivers and \"kar\" typed letter by letter: no frame of the game lays the page out more than a few times", function()
	page("enUS", 60, function(w, r, W, s)
		Late.advance(w, r, 1)
		for _, words in ipairs({ "k", "ka", "kar" }) do
			r:type(s.search.edit, words, false)
			local worst = Late.advance(w, r, 0.4)
			ok(worst <= 60, ("%q: %d sizes told in one frame"):format(words, worst))
		end
		eq(s.header.wuberText, "Drivers to Kargath")
		-- drivers are heard, and the page is drawn again
		for i = 1, 8 do
			W.drivers.driver1.price = 10000 + i * 1000
			W.Fire("DRIVERS")
			local worst = Late.advance(w, r, 0.3)
			ok(worst <= 30, ("a price: %d sizes told in one frame"):format(worst))
		end
		-- and back: the whole list again
		r:type(s.search.edit, "", false)
		local worst = Late.advance(w, r, 1)
		ok(worst <= 60, ("the search emptied: %d sizes told in one frame"):format(worst))
	end)
end)
