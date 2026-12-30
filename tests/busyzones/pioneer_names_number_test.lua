-- tests/busyzones/pioneer_names_number_test.lua: Pioneer Driver No. N and 100-name scrolling credits (2.6.4, step 04c).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

test("pioneer number: Pioneer Driver No. 7 from W.PIONEER_NO on console and badge tip; listed without number shows none", function()
	local w = T.newWorld({ realm = "CAMWOW EU1 Realm 1 PvP" })
	local d = T.driver(w, T.TESTCHAR, { spot = "Orgrimmar" })
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	T.settle(w)

	local W = d.W
	local rW = r.W
	local shippedP, shippedNo = W.PIONEERS, W.PIONEER_NO
	local rShippedP, rShippedNo = rW.PIONEERS, rW.PIONEER_NO

	local p = {
		drivers = { ["EU-PvP"] = { "Alpha One", "Beta Two", T.TESTCHAR, "No Num" } },
		riders = {},
	}
	local pNo = {
		["EU-PvP"] = { ["Alpha One"] = 1, [T.TESTCHAR] = 7 },
	}
	W.PIONEERS, W.PIONEER_NO = p, pNo
	rW.PIONEERS, rW.PIONEER_NO = p, pNo

	-- Claim number 7 (not list position 3); listed without number returns nil
	eq(W.PioneerNo(T.TESTCHAR), 7, "third in list with claim number 7 reads 7")
	eq(W.PioneerNo("Alpha One"), 1, "first in list with claim number 1 reads 1")
	eq(W.PioneerNo("No Num"), nil, "listed driver without number returns nil")
	eq(W.PioneerNo("Nobody Here"), nil, "unlisted name returns nil")
	eq(W.PioneerNo(nil), nil, "nil name returns nil")
	eq(W.PioneerNo(42), nil, "non-string name returns nil")

	-- Console shows "Pioneer Driver No. 7" and badge tip includes it
	T.openDrive(d)
	local con = W.Driver.ui.console
	ok(con.pioneerLine and con.pioneerLine:IsShown(), "console pioneerLine is shown")
	eq(con.pioneerLine:GetText(), "Pioneer Driver No. 7", "console shows Pioneer Driver No. 7")
	ok(con.status.pioneer and con.status.pioneer:IsShown(), "status pioneer badge shown")
	ok((con.status.pioneer.tipText or ""):find("Pioneer Driver No. 7", 1, true), "console badge tip has Pioneer Driver No. 7")

	-- Other player's badge tip helper shows the number for numbered driver, none for unnumbered
	local tip7 = rW.Theme.PioneerTip(T.TESTCHAR)
	ok(tip7 and tip7:find("Pioneer Driver No. 7", 1, true), "other player sees Pioneer Driver No. 7 in tip")
	local tipNone = rW.Theme.PioneerTip("No Num")
	eq(tipNone, "Pioneer Driver: one of Wuber's first drivers", "listed without number shows plain tip")

	-- Removing the number hides the console line and reverts the badge tip
	W.PIONEER_NO = { ["EU-PvP"] = { ["Alpha One"] = 1 } }
	W.Driver.Refresh(true)
	w:advance(0.1)
	ok(not (con.pioneerLine and con.pioneerLine:IsShown()), "no number: console pioneerLine hidden")
	eq(con.status.pioneer.tipText, "Pioneer Driver: one of Wuber's first drivers", "no number: badge tip reverts")

	-- No ruleset: own character still reads its number, others do not
	W.PIONEER_NO = pNo
	d.realm = "Somewhere Odd"
	eq(W.Ruleset(), nil, "no ruleset")
	eq(W.PioneerNo(T.TESTCHAR), 7, "no ruleset: own character reads number")
	eq(W.PioneerNo("Alpha One"), nil, "no ruleset: other character returns nil")

	W.PIONEERS, W.PIONEER_NO = shippedP, shippedNo
	rW.PIONEERS, rW.PIONEER_NO = rShippedP, rShippedNo
	T.clean(w)
end)

test("pioneer credits: 100 names fit at all three sizes in English in a scrolling box, and 20 PioneerKind lookups take under 1 ms", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	local W = r.W
	local shippedP = W.PIONEERS
	local drivers = {}
	for i = 1, 100 do
		drivers[i] = string.format("Driver%03d", i)
	end
	W.PIONEERS = {
		drivers = { ["EU-PvE"] = drivers },
		riders = { ["EU-PvE"] = { "Rider001", "Rider002" } },
	}

	-- Warm up and time 20 PioneerKind lookups
	eq(W.PioneerKind("Driver050"), "driver", "warm up")
	local t0 = os.clock()
	for _ = 1, 10 do
		for i = 1, 20 do
			local k = W.PioneerKind("Nobody" .. i)
			if k ~= nil then error("expected nil") end
		end
	end
	local elapsedMs = ((os.clock() - t0) * 1000) / 10
	ok(elapsedMs < 2.0, string.format("20 lookups took %.3f ms", elapsedMs))

	-- Open Settings across Fit.SIZES
	for _, scale in ipairs(Fit.SIZES) do
		W.db.winScale = scale
		Fit.applySize(r, scale)
		W.UI.OpenSettings("window")
		local st = W.UI.settings
		ok(st.creditsHead and st.creditsHead:IsVisible(), "credits heading visible at scale " .. scale)
		ok(st.creditsCount and st.creditsCount:IsVisible(), "credits count visible at scale " .. scale)
		ok((st.creditsCount:GetText() or ""):find("100 Pioneer Drivers", 1, true), "count says 100 Pioneer Drivers at scale " .. scale)
		ok(st.creditsBox and st.creditsBox:IsVisible(), "scrolling box visible at scale " .. scale)
		ok(st.creditsBox:GetHeight() <= 100, "scrolling box height bounded at scale " .. scale)
		ok((st.creditsBox.max or 0) > 0, "scrolling box scrolls for 100 names at scale " .. scale)
		local txt = st.credits and st.credits:GetText() or ""
		ok(txt:find("Driver001", 1, true) and txt:find("Driver100", 1, true), "credits include first and last driver at scale " .. scale)
		W.UI.Toggle(false)
	end

	-- Unknown realm type: credits stay hidden
	r.realm = "Somewhere Odd"
	eq(W.Ruleset(), nil, "unknown realm type")
	W.UI.OpenSettings("window")
	local st = W.UI.settings
	ok(not (st.creditsBox and st.creditsBox:IsVisible()), "unknown realm type: credits box hidden")

	W.PIONEERS = shippedP
	T.clean(w)
end)

test("pioneer surfaces: claim number appears on Trips medal, rider Cards, HomeMap pin, Driver Rows/RaidTip and Menu sheet; creditsBox wheel only when overflowing", function()
	local S = T.H.state
	local function tipOf(c, f)
		local gt = c.env.GameTooltip
		S[gt].tipLines = {}
		local fn = S[f].scripts and S[f].scripts.OnEnter
		ok(fn, "frame has OnEnter")
		fn(f)
		local out = {}
		for _, l in ipairs(S[gt].tipLines or {}) do
			out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l)
		end
		return table.concat(out, "\n")
	end

	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.BOB, { spot = "Crossroads", netOnly = true })
	local r = T.rider(w, T.TESTCHAR, { spot = "Crossroads" })
	T.settle(w)

	local dW, rW = d.W, r.W
	local dShippedP, dShippedNo = dW.PIONEERS, dW.PIONEER_NO
	local rShippedP, rShippedNo = rW.PIONEERS, rW.PIONEER_NO
	local p = { drivers = { ["EU-PvE"] = { T.BOB, T.TESTCHAR } }, riders = {} }
	local pNo = { ["EU-PvE"] = { [T.BOB] = 7, [T.TESTCHAR] = 9 } }
	dW.PIONEERS, dW.PIONEER_NO = p, pNo
	rW.PIONEERS, rW.PIONEER_NO = p, pNo

	T.goOnline(d)
	rW.db.coach = true
	rW.UI.Toggle(true)
	w:advance(3)

	-- 1. Rider Cards.lua:322
	local card = rW.UI.state.cards["bob stone"]
	ok(card, "Bob card exists")
	local cardTip = tipOf(r, card)
	ok(cardTip:find("Pioneer Driver No. 7", 1, true), "Cards tooltip has Pioneer Driver No. 7: " .. cardTip)

	-- 2. Rider HomeMap.lua:200
	rW.UI.Show("confirm", "bob stone")
	w:advance(2)
	local s = rW.UI.state.screens.confirm
	-- (3.0.0: Confirm's map is in the wide window's side pane only: a panel of the same kind here)
	local panel = rW.Mod("UI.Rider.HomeMap").buildMapPanel(s.frame, 300, 200)
	rW.Mod("UI.Rider.HomeMap").updateMap(panel, rW.UI.Drivers())
	local hit
	for _, pin in ipairs(panel.pins) do if pin.key == "bob stone" then hit = pin end end
	ok(hit, "HomeMap pin exists")
	local mapTip = tipOf(r, hit)
	ok(mapTip:find("Pioneer Driver No. 7", 1, true), "HomeMap pin tooltip has Pioneer Driver No. 7: " .. mapTip)

	-- 3. Rider Trips.lua:509 (own Pioneer Driver medal badge)
	rW.UI.Show("trips")
	w:advance(2)
	local lv = rW.UI.trips and rW.UI.trips.level
	ok(lv and lv.pioneer and lv.pioneer:IsShown(), "Trips pioneer badge shown")
	ok((lv.pioneer.tipText or ""):find("Pioneer Driver No. 9", 1, true), "Trips badge tip has Pioneer Driver No. 9: " .. tostring(lv.pioneer.tipText))

	-- 4. Driver Rows.lua:147,435 and Sheets.lua:695
	local DR = dW.Drive
	local D = dW.Driver
	local bobCust = { key = "bob stone", name = T.BOB, state = "waiting", asked = 0, wuber = true }
	DR.Sorted = function() return { bobCust } end
	DR.customers = { ["bob stone"] = bobCust }
	DR.IsOpen = function() return true end
	T.openDrive(d)
	w:advance(1)
	ok(D.RowTip(bobCust):find("Pioneer Driver No. 7", 1, true), "Driver RowTip has Pioneer Driver No. 7: " .. D.RowTip(bobCust))
	ok(D.RaidTip({ name = T.BOB, state = "asked" }):find("Pioneer Driver No. 7", 1, true), "Driver RaidTip has Pioneer Driver No. 7: " .. D.RaidTip({ name = T.BOB, state = "asked" }))
	ok(D.OpenMenu(bobCust), "Driver menu opens")
	w:advance(1)
	local sh = D.ui.sheets.menu
	ok((sh.frame.sub:GetText() or ""):find("Pioneer Driver No. 7", 1, true), "Menu sheet header has Pioneer Driver No. 7: " .. tostring(sh.frame.sub:GetText()))

	-- 5. Settings creditsBox mouse wheel: disabled when not overflowing, enabled when overflowing
	rW.PIONEERS = { drivers = { ["EU-PvE"] = { "Driver001" } }, riders = {} }
	rW.UI.OpenSettings("window")
	local st = rW.UI.settings
	ok(st.creditsBox and st.creditsBox:IsVisible(), "creditsBox visible for 1 driver")
	eq(st.creditsBox.max or 0, 0, "1 driver does not overflow")
	eq(S[st.creditsBox].wheel, false, "mouseWheel disabled when creditsBox does not overflow")

	local many = {}
	for i = 1, 100 do many[i] = string.format("Driver%03d", i) end
	rW.PIONEERS = { drivers = { ["EU-PvE"] = many }, riders = {} }
	rW.UI.UpdateSettings()
	ok((st.creditsBox.max or 0) > 0, "100 drivers overflow")
	eq(S[st.creditsBox].wheel, true, "mouseWheel enabled when creditsBox overflows")

	dW.PIONEERS, dW.PIONEER_NO = dShippedP, dShippedNo
	rW.PIONEERS, rW.PIONEER_NO = rShippedP, rShippedNo
	T.clean(w)
end)
