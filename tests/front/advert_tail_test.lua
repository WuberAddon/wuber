-- 2.6.2 step 10b3: adverts end with a line for Warlocks; both the new and 2.6.1 tails are recognised.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local NEW_TAIL = ". Pay after you land. /w me or get the Wuber addon. Warlocks: it sells for you too."
local OLD_TAIL = ". Pay after you land. /w me or use my Wuber addon (on curse), you can also set it up and become a driver"

test("advert tail: W.AdvertText ends with the new Warlocks line", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	eq(W.AdvertText("Orgrimmar", 5000),
		"[Wuber] Selling summons to Orgrimmar, 50s" .. NEW_TAIL,
		"place and price use the new tail")
	eq(W.AdvertText("Unknown", 100),
		"[Wuber] Selling summons, 50s" .. NEW_TAIL,
		"no place uses the new tail")
	local long = W.AdvertText("Blackrock Mountain", 123456789)
	ok(#long <= 200, "long destination stays within 200 bytes (" .. #long .. ")")
	ok(long:sub(-#NEW_TAIL) == NEW_TAIL, "long destination is not cut off")
	T.clean(w)
end)

test("advert tail: W.AdvertOwnText accepts both the new and 2.6.1 tails, and still rejects spam", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W

	local newWithPlace = "[Wuber] Selling summons to Orgrimmar, 50s" .. NEW_TAIL
	local newNoPlace = "[Wuber] Selling summons, 50s" .. NEW_TAIL
	eq(W.AdvertOwnText(newWithPlace), newWithPlace, "new tail with place accepted")
	eq(W.AdvertOwnText(newNoPlace), newNoPlace, "new tail without place accepted")

	local oldWithPlace = "[Wuber] Selling summons to Orgrimmar, 50s" .. OLD_TAIL
	local oldNoPlace = "[Wuber] Selling summons, 50s" .. OLD_TAIL
	eq(W.AdvertOwnText(oldWithPlace), oldWithPlace, "2.6.1 tail with place accepted")
	eq(W.AdvertOwnText(oldNoPlace), oldNoPlace, "2.6.1 tail without place accepted")

	eq(W.AdvertOwnText("[Wuber] Selling summons to buy gold at gold shop, 50s" .. NEW_TAIL), nil, "spammy place with new tail refused")
	eq(W.AdvertOwnText("[Wuber] Selling summons to buy gold at gold shop, 50s" .. OLD_TAIL), nil, "spammy place with old tail refused")
	eq(W.AdvertOwnText("[Wuber] Selling summons to Orgrimmar, 50s. Pay after you land. /w me for cheap gold www.example.com"), nil, "spammy custom tail refused")
	T.clean(w)
end)

test("advert tail: heard adverts with either tail are read the same way", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	w:chatFrom("Driver One", "[Wuber] Selling summons to Orgrimmar, 50s" .. NEW_TAIL, "CHANNEL", "Trade")
	w:chatFrom("Driver Two", "[Wuber] Selling summons to Undercity, 1g" .. OLD_TAIL, "CHANNEL", "Trade")
	w:advance(1)
	ok(W.fallback.unconfirmed["driver one"], "heard advert with new tail recorded")
	ok(W.fallback.unconfirmed["driver two"], "heard advert with 2.6.1 tail recorded")
	eq(W.net.advertsHeard, 2, "both adverts counted")
	T.clean(w)
end)
