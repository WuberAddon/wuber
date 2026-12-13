-- #840: a driver gave Kaelen a coupon; Kaelen is then in the queue as a helper (not a rider), or on a money-owed-only
-- row. Such a row has no coupon chip and no Redeem option, so its tooltip must not say "Coupon available" either.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KAELEN = "Kaelen"

test("tooltip: a driver hovering a helper or owed-only row is not told a coupon is available", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local D, DR = a.W.Driver, a.W.Drive
	eq(DR.IssueCoupon(KAELEN), true, "coupon issued")
	local function tip(extra)
		local c = { name = KAELEN, key = KAELEN:lower(), state = "joined" }
		for k, v in pairs(extra) do c[k] = v end
		local lines = {}
		D.CustomerTip(c, lines)
		return table.concat(lines, "\n")
	end
	ok(tip({}):find("Coupon available", 1, true), "control: a rider's row says it")
	for label, extra in pairs({ helper = { helperOf = "mira" }, ["owed-only"] = { iouOnly = true } }) do
		ok(not tip(extra):find("Coupon", 1, true), label .. " row: no coupon line")
		extra.coupon = "available"
		ok(not tip(extra):find("Coupon", 1, true), label .. " row tagged available: no coupon line")
		extra.coupon = "redeemed"
		ok(not tip(extra):find("Coupon", 1, true), label .. " row tagged redeemed: no coupon line")
	end
	T.clean(w)
end)
