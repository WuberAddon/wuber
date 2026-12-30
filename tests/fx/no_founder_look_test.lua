-- tests/fx/no_founder_look_test.lua (3.0.0): the founder's characters look like every other driver: no crown over the head or a pin, no
-- "Founder" tag or tooltip line, no gold, no place before others at the same fare. The network still knows them (W.IsFounder).
-- Run through tests/run.lua.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("no founder look: over the head, on a rider's screen and in the order a founder's character is a driver like the others", function()
	local w = T.newWorld()
	local d = T.driver(w, "Anita Lift")
	local r = T.rider(w, "Rita Rider")
	T.settle(w)
	for _, c in ipairs({ d, r }) do c.W.SetRuleset("EU-PvE") end
	T.goOnline(d)
	r.W.UI.Show()
	w:advance(5)
	local W, key = r.W, r.W.Key("Anita Lift")
	local row = W.drivers[key]
	ok(row, "setup: the rider lists them")
	eq(W.IsFounder(key), true, "the network knows them")
	eq(W.IsCreator(key), false, "the screens do not")
	eq(row.creator, false, "no mark on the row")
	ok(W.Plates.LookFor(key) ~= "crown", "no crown over the head")
	eq(d.W.Plates.SelfCrown(), nil, "none over their own")
	local tip = W.Plates.TooltipLine(key)
	ok(not tostring(tip):lower():find("founder", 1, true), "the tooltip: " .. tostring(tip))
	eq(select(2, W.Prominence(row)), false, "no pin of their own")
	eq(W.FounderSummon({ own = true }), false, "no gold portal")
	for _, tab in ipairs({ "Ride", "Drive", "Trips", "Settings" }) do
		for _, c in ipairs({ r, d }) do
			c.W.UI.Show()
			c.W.UI.SelectTab(tab)
			w:advance(1)
			for _, text in ipairs(c:visibleTexts()) do ok(not text:find("Founder", 1, true), tab .. ": " .. text) end
		end
	end
	T.clean(w)
end)

test("no founder look: at one fare the founder's character stands where this player's own even number puts them", function()
	local firsts, lasts = 0, 0
	for i = 1, 24 do
		local w = T.newWorld()
		local r = T.rider(w, "Rider " .. string.char(64 + i) .. "x")
		w:advance(5)
		local W = r.W
		local a, b = { key = "anita lift", name = "Anita Lift" }, { key = "bob stone", name = "Bob Stone" }
		for _, x in ipairs({ a, b }) do x.dest, x.state, x.price, x.heard, x.creator = "Ratchet", "open", 20000, r.env.GetTime(), W.IsCreator(x.key) W.drivers[x.key] = x end
		local first = W.DriverList.Sorted("best")[1].key
		eq(first, W.TieRank(a.key) < W.TieRank(b.key) and a.key or b.key, "rider " .. i)
		eq(W.DriversSorted()[1].key, first, "rider " .. i .. ": every list")
		if first == a.key then firsts = firsts + 1 else lasts = lasts + 1 end
		T.clean(w)
	end
	ok(firsts > 3 and lasts > 3, "neither first nor last for everybody: " .. firsts .. " and " .. lasts)
end)
