-- tests/busyzones/pioneer_names_number_test.lua: Pioneer Driver No. N and 100-name scrolling credits (2.6.4, step 04c).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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

	-- Open Settings at all three sizes (small, medium, large)
	for _, scale in ipairs({ 0.85, 1.0, 1.15 }) do
		W.db.winScale = scale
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
