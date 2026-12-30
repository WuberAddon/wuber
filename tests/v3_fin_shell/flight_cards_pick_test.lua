-- The card beside the flight map names the driver that comes first in Wuber's own order. (3.0.0: the card while you fly is gone.) What a driver
-- says about their own speed puts nobody first, takes nobody off the card and changes no seconds on it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Anna is the one to name in every case: cheaper, or heard herself while the other is only told of
local function setup(a, b)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = {}
	for i, o in ipairs({ a, b }) do
		local name = i == 1 and "Anna Gray" or "Bert Holt"
		W.drivers[name:lower()] = { name = name, key = name:lower(), dest = "Orgrimmar", price = o.price, state = "open", team = 3, service = "Wuber",
			heard = r.env.GetTime(), avgSummon = o.says, told = o.told }
	end
	W.FlightCost = function() return 50, 1 end
	return w, r, W
end
local CASES = {
	{ "the cheaper one", { price = 10000 }, { price = 90000 } },
	{ "the one heard herself, though dearer", { price = 90000 }, { price = 20000, told = true } },
}
-- what each says: seconds, or nothing
local SAYS = { { 80, 20 }, { 20, 80 }, { 30, 45 }, { 45, 30 }, { 100, 30 }, { 30, 100 }, { 119, 10 }, { 10, 600 }, { nil, 10 }, { 100, nil } }

for _, case in ipairs(CASES) do
	test("the card beside the flight map names " .. case[1] .. ", whatever they say about their speed", function()
		for _, says in ipairs(SAYS) do
			case[2].says, case[3].says = says[1], says[2]
			local w, _, W = setup(case[2], case[3])
			local Bird = W.Mod("UI.Bird")
			ok(W.LowerFare(W.drivers["anna gray"], W.drivers["bert holt"]), "control: Wuber's order has Anna first")
			for _, secs in ipairs({ 90, 100, 139, 141, 300 }) do
				W.FlightTime = function() return secs, "own" end
				local d, info = Bird.Pick()
				local what = ("%s and %s, a flight of %d s"):format(tostring(says[1]), tostring(says[2]), secs)
				eq(d and d.key, "anna gray", what)
				eq(info.back, secs - W.SUMMON_SECS, what .. ": the time back")
			end
			W.FlightTime = function() return 89, "own" end
			eq(Bird.Pick(), nil, "under a minute back: nobody")
			T.clean(w)
		end
	end)
end

test("the card beside the flight map says the seconds its time back is worked out with", function()
	local w, r, W = setup({ price = 10000, says = 45 }, { price = 90000, says = 10 })
	W.FlightTime = function() return 540, "own" end
	w:openTaxiMap(r, { { name = "Thunder Bluff, Mulgore", type = "CURRENT" }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 } })
	w:advance(1)
	local k = W.Mod("UI.Bird").Kept.card
	eq(k.key, "anna gray")
	eq(k.wait, W.SUMMON_SECS)
	eq(k.back, k.secs - k.wait)
	T.clean(w)
end)

test("the flight card: 30 s, 45 s and 100 s claimed, in every order, name the same driver", function()
	for _, says in ipairs({ { 30, 45, 100 }, { 30, 100, 45 }, { 45, 30, 100 }, { 45, 100, 30 }, { 100, 30, 45 }, { 100, 45, 30 } }) do
		local w, r, W = setup({ price = 10000, says = says[1] }, { price = 10100, says = says[2] })
		W.drivers["cleo marsh"] = { name = "Cleo Marsh", key = "cleo marsh", dest = "Orgrimmar", price = 10200, state = "open", team = 3, service = "Wuber",
			heard = r.env.GetTime(), avgSummon = says[3] }
		local Bird = W.Mod("UI.Bird")
		W.FlightTime = function() return 95, "own" end
		eq((Bird.Pick() or {}).key, "anna gray", table.concat(says, " ") .. ": beside the map")
		T.clean(w)
	end
end)

test("the card beside the flight map leaves nobody out for the time they say", function()
	for _, c in ipairs({ { 120, 179 }, { 120, 180 }, { 600, 90 }, { 900, 659 }, { 119, 90 } }) do
		local w, _, W = setup({ price = 10000, says = c[1] }, { price = 90000, says = 30 })
		W.FlightTime = function() return c[2], "own" end
		local d, info = W.Mod("UI.Bird").Pick()
		local what = ("%d s, a flight of %d s"):format(c[1], c[2])
		eq(d and d.key, "anna gray", what)
		eq(info.back, c[2] - W.SUMMON_SECS, what .. ": the time back is worked out as for anybody")
		W.drivers["bert holt"] = nil
		eq((W.Mod("UI.Bird").Pick() or {}).key, "anna gray", what .. ": alone")
		T.clean(w)
	end
end)
