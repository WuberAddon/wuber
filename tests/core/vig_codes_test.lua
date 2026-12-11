-- Tests for 2.6.4 step 09f: personal VIG codes (W.VIG_CODES, W.VIG_REVOKED, db.vigNo).
-- Uses only made-up test codes with a local hash helper; never contains any real code.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function testHash(code)
	local norm = tostring(code or ""):upper():gsub("[^A-Z0-9]", "")
	local s = "wuber-vig:" .. norm
	local h1, h2 = 0, 0
	for i = 1, #s do
		local b = s:byte(i)
		h1 = (h1 * 131 + b) % 2147483647
		h2 = (h2 * 137 + b) % 2147483629
	end
	return h1, h2
end

test("vig own codes: W.VIG_CODES ships 50 numbered hash pairs and W.VIG_REVOKED ships empty", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	eq(type(W.VIG_CODES), "table", "W.VIG_CODES is a table")
	eq(type(W.VIG_REVOKED), "table", "W.VIG_REVOKED is a table")
	eq(next(W.VIG_REVOKED), nil, "W.VIG_REVOKED ships empty")

	local count = 0
	for n, pair in pairs(W.VIG_CODES) do
		count = count + 1
		ok(type(n) == "number" and n >= 1 and n <= 50, "entry key is 1..50")
		eq(type(pair), "table", "entry value is a table")
		eq(type(pair[1]), "number", "h1 is a number")
		eq(type(pair[2]), "number", "h2 is a number")
	end
	eq(count, 50, "W.VIG_CODES has 50 entries")
	T.clean(w)
end)

test("vig own codes: fake code unlocks, returns number, and stores db.vigNo", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	local fakeCode = "FAKE-VIG-CODE-99"
	local h1, h2 = testHash(fakeCode)
	W.VIG_CODES[99] = { h1, h2 }

	eq(W.CheckVigCode(fakeCode), 99, "CheckVigCode returns number for matching personal code")
	eq(W.CheckVigCode("  fake vig code 99! "), 99, "CheckVigCode normalises case and punctuation")
	ok(W.UnlockVig("fake-vig-code-99"), "UnlockVig succeeds for personal code")
	eq(W.db.vig, true, "db.vig set to true")
	eq(W.db.vigNo, 99, "db.vigNo stores the matched code number")
	eq(W.IsVig(W.myKey), true, "W.IsVig is true after unlock")

	W.VIG_CODES[99] = nil
	T.clean(w)
end)

test("vig own codes: revoked number fails CheckVigCode/UnlockVig and clears db.vig at login", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	local fakeCode = "FAKE-VIG-REV-77"
	local h1, h2 = testHash(fakeCode)
	W.VIG_CODES[77] = { h1, h2 }

	-- Array form: W.VIG_REVOKED = { 77 }
	W.VIG_REVOKED = { 77 }
	eq(W.CheckVigCode(fakeCode), false, "revoked number (array) fails CheckVigCode")
	eq(W.UnlockVig(fakeCode), false, "revoked number (array) fails UnlockVig")
	eq(W.db.vig, nil, "revoked number does not set db.vig")

	-- Map form: W.VIG_REVOKED = { [77] = true }
	W.VIG_REVOKED = { [77] = true }
	eq(W.CheckVigCode(fakeCode), false, "revoked number (map) fails CheckVigCode")
	eq(W.UnlockVig(fakeCode), false, "revoked number (map) fails UnlockVig")

	-- Existing unlock with revoked db.vigNo is cleared at login (InitDB)
	W.db.vig = true
	W.db.vigNo = 77
	W.InitDB()
	eq(W.db.vig, nil, "InitDB clears db.vig when db.vigNo is revoked (map)")
	eq(W.IsVig(W.myKey), false, "W.IsVig is false after InitDB clears revoked unlock")

	W.VIG_REVOKED = { 77 }
	W.db.vig = true
	W.db.vigNo = 77
	W.InitDB()
	eq(W.db.vig, nil, "InitDB clears db.vig when db.vigNo is revoked (array)")

	-- Non-revoked db.vigNo stays unlocked at login
	W.db.vig = true
	W.db.vigNo = 12
	W.InitDB()
	eq(W.db.vig, true, "InitDB keeps db.vig when db.vigNo is not revoked")

	W.VIG_REVOKED = {}
	W.VIG_CODES[77] = nil
	T.clean(w)
end)

test("vig own codes: legacy db.vig == true with db.vigNo == nil keeps unlock at login", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	W.VIG_REVOKED = { 1, 2, [7] = true }
	W.db.vig = true
	W.db.vigNo = nil
	W.InitDB()
	eq(W.db.vig, true, "legacy unlock without db.vigNo stays true at login")
	eq(W.IsVig(W.myKey), true, "legacy unlock remains IsVig true")

	W.VIG_REVOKED = {}
	T.clean(w)
end)

test("vig own codes: old shared pair returns 0 and stores db.vigNo = 0", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	local sharedCode = "TEST-SHARED-VIG-0"
	local h1, h2 = testHash(sharedCode)
	eq(W.CheckVigCode(sharedCode, h1, h2), 0, "CheckVigCode returns 0 for shared pair")
	ok(W.UnlockVig(sharedCode, h1, h2), "UnlockVig succeeds for shared pair")
	eq(W.db.vig, true, "db.vig set to true")
	eq(W.db.vigNo, 0, "db.vigNo stores 0 for shared pair")

	T.clean(w)
end)

test("vig own codes: garbage, empty, and non-string inputs return false", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	for _, bad in ipairs({ "", "   ", "---", "WRONG-CODE-123", false, true, 123, {} }) do
		eq(W.CheckVigCode(bad), false, "CheckVigCode rejects " .. tostring(bad))
		eq(W.UnlockVig(bad), false, "UnlockVig rejects " .. tostring(bad))
	end
	eq(W.CheckVigCode(nil), false, "CheckVigCode rejects nil")
	eq(W.UnlockVig(nil), false, "UnlockVig rejects nil")

	T.clean(w)
end)

test("vig own codes: no secret VIG- code text appears anywhere in Wuber/", function()
	local toc = T.readFile(T.dir .. "/../Wuber/Wuber.toc")
	ok(type(toc) == "string" and #toc > 0, "Wuber.toc readable")
	for line in toc:gmatch("[^\r\n]+") do
		local f = line:gsub("\\", "/"):gsub("%s+$", "")
		if f ~= "" and not f:match("^#") and f:match("%.lua$") then
			local src = T.readFile(T.dir .. "/../Wuber/" .. f)
			ok(type(src) == "string", "readable: " .. f)
			local hit = src:upper():find("VIG%-[A-Z0-9]+%-[A-Z0-9]+")
			eq(hit, nil, "no VIG- code-like group in " .. f)
		end
	end
end)
