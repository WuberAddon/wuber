local T = ...
local test, eq = T.test, T.eq

test("pitrickle CleanNote rejects link patterns formed after stripping disallowed characters", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DL = c.W.DriverList
	for _, bad in ipairs({ "Visit w_w_w.goldshop.c_o_m", "h*t*t*p" .. "://x.y/z", "Join d*i*s*c*o*r*d" }) do
		local s, why = DL.CleanNote(bad)
		eq(s, nil, "refused: " .. bad)
		eq(why, "link", "reason is link: " .. bad)
		local d = {}
		local got = DL.Heard(d, { [23] = bad })
		eq(got, nil, "Heard returns nil: " .. bad)
		eq(d.note, nil, "d.note stays nil: " .. bad)
	end
	T.clean(w)
end)

test("pitrickle PriceRange excludes hidden drivers", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local realIsHidden = c.W.IsHidden
	c.W.IsHidden = function(key)
		if key == "testchar" then return true end
		return realIsHidden and realIsHidden(key) or false
	end
	c.W.drivers = {
		["fair driver"] = { key = "fair driver", state = "open", price = 5000 },
		["testchar"] = { key = "testchar", state = "open", price = 50000 },
	}
	local lo, mid, hi, n = c.W.DriverList.PriceRange()
	eq(n, 1, "hidden driver not counted")
	eq(lo, 5000, "lowest price excludes hidden driver")
	eq(mid, 5000, "median price excludes hidden driver")
	eq(hi, 5000, "highest price excludes hidden driver")

	c.W.drivers = {
		["testchar"] = { key = "testchar", state = "open", price = 50000 },
	}
	eq(c.W.DriverList.PriceRange(), nil, "only hidden driver heard returns nil")
	c.W.IsHidden = realIsHidden
	T.clean(w)
end)
