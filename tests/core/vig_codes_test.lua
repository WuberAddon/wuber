-- My own VIG mark: the proof typed in with "/wuber vig" (Core/Base.lua: W.CheckVigCode, W.UnlockVig, W.VigProof, W.VIG_REVOKED).
-- Uses only proofs made with the test key (tests/lib/vig.lua); never contains any real one.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")

local function player()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	V.use(r.W)
	return w, r.W
end

test("vig own codes: no code or number ships with the addon, and W.VIG_REVOKED ships empty", function()
	local w, W = player()
	eq(W.VIG_CODES, nil, "no list of codes any more")
	eq(type(W.VIG_REVOKED), "table", "W.VIG_REVOKED is a table")
	eq(next(W.VIG_REVOKED), nil, "W.VIG_REVOKED ships empty")
	T.clean(w)
end)

test("vig own codes: a proof unlocks, returns its number, and is stored for this character", function()
	local w, W = player()
	local text, serial = V.proof(T.TESTCHAR)
	eq(W.CheckVigCode(text), serial, "CheckVigCode returns the number")
	eq(W.CheckVigCode("  " .. text .. "\n"), serial, "CheckVigCode ignores spaces")
	ok(W.UnlockVig(text), "UnlockVig succeeds")
	eq(W.db.vigProofs[W.myKey], text, "stored under the character's name")
	eq(select(2, W.VigProof()), serial)
	eq(W.VigFlag(), "1")
	eq(W.IsVig(W.myKey), true, "W.IsVig is true after unlock")
	-- a second proof takes the place of the first
	local text2, serial2 = V.proof(T.TESTCHAR, 501)
	ok(W.UnlockVig(text2))
	eq(select(2, W.VigProof()), serial2)
	T.clean(w)
end)

test("vig own codes: a revoked number fails CheckVigCode/UnlockVig, and a saved proof with it counts no more", function()
	local w, W = player()
	local text, serial = V.proof(T.TESTCHAR)
	for form, revoked in pairs({ array = { serial }, map = { [serial] = true } }) do
		W.VIG_REVOKED = revoked
		eq(W.CheckVigCode(text), false, "revoked number (" .. form .. ") fails CheckVigCode")
		eq(W.UnlockVig(text), false, "revoked number (" .. form .. ") fails UnlockVig")
		eq(next(W.db.vigProofs), nil, "and stores nothing")
		W.db.vigProofs[W.myKey] = text
		W.InitDB()
		eq(W.VigProof(), nil, "a saved proof with it (" .. form .. ") is worth nothing")
		eq(W.VigFlag(), nil)
		eq(W.IsVig(W.myKey), false, "W.IsVig is false")
		W.db.vigProofs[W.myKey] = nil
	end
	-- another number stays unlocked at login
	W.VIG_REVOKED = { serial }
	ok(W.UnlockVig((V.proof(T.TESTCHAR, 501))))
	W.InitDB()
	eq(W.IsVig(W.myKey), true, "InitDB keeps a proof whose number is not revoked")
	W.VIG_REVOKED = {}
	T.clean(w)
end)

test("vig own codes: what an old code saved (db.vig, db.vigNo) is worth nothing by itself and stays as it is", function()
	local w, W = player()
	for _, no in ipairs({ false, 0, 12 }) do
		W.db.vig, W.db.vigNo = true, no or nil
		W.InitDB()
		eq(W.IsVig(W.myKey), false, "db.vigNo " .. tostring(no))
		eq(W.VigFlag(), nil)
		eq(W.db.vig, true, "the saved flag is left alone (an older Wuber may read it)")
	end
	T.clean(w)
end)

test("vig own codes: garbage, empty, and non-string inputs return false", function()
	local w, W = player()
	for _, bad in ipairs({ "", "   ", "---", "WRONG-CODE-123", "1.", "1." .. ("A"):rep(171), ("9"):rep(300), false, true, 123, {} }) do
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
