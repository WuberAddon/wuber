-- Mutation run guards for what stayed in Wuber/Net/Update.lua in 4.2.1 (reading and comparing versions, the login, Christmas).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function rider(saved)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { saved = saved })
	T.settle(w)
	return w, r, r.W
end

-- guards comparePre and splitChunks: each step of the order, both ways round
test("mutation 421 update: a test build comes before its release, and rc2 before rc10", function()
	local w, _, W = rider()
	local up = { "2.9.9", "2.9.10-dev", "2.9.10-rc", "2.9.10-rc.1", "2.9.10-rc.1.b", "2.9.10-rc.a", "2.9.10-rc1", "2.9.10-rc2", "2.9.10-rc10", "2.9.10", "2.10.0-a", "2.10.0", "10.0.0" }
	for i, a in ipairs(up) do
		for j, b in ipairs(up) do
			eq(W.CompareVersions(a, b), i < j and -1 or i > j and 1 or 0, a .. " against " .. b)
		end
	end
	T.clean(w)
end)

-- guards parse and parseCompare: what is no version has no answer, on either side
test("mutation 421 update: what is no version is never compared", function()
	local w, _, W = rider()
	for _, bad in ipairs({ "", "2.9", "2.9.10-", "2.9.10-1", "2.9.10-rc..1", "2.9.10-rc.", "2.9.10 rc1", "100.0.0", "2.9.10-" .. ("a"):rep(40), 291, {}, true }) do
		eq(W.CompareVersions(bad, "2.9.9"), nil, "left: " .. tostring(bad))
		eq(W.CompareVersions("2.9.9", bad), nil, "right: " .. tostring(bad))
	end
	eq(W.CompareVersions(nil, "2.9.9"), nil, "nothing")
	eq(W.ParseVersion("2.9.100"), nil, "three digits")
	eq(select(2, W.ParseVersion("99.99.9")), 999909, "the longest that fits")
	T.clean(w)
end)

-- guards the login: whatever older releases left under newer goes, and nothing else
test("mutation 421 update: the login clears the saved newer version in any shape and keeps the rest", function()
	for _, left in ipairs({ { ver = "9.9.9", at = H.EPOCH }, { ver = {}, at = "x" }, {}, "9.9.9", 5, true }) do
		local w, r, W = rider({ Wuber = { newer = left, fx = "light", updateNotes = false } })
		eq(W.db.newer, nil, "gone")
		eq(W.db.fx, "light", "the effects as they were")
		eq(W.db.updateNotes, false, "an older release finds its setting again")
		eq(W.lastError, nil, "no error: " .. tostring(W.lastError))
		T.clean(w)
	end
end)

-- guards Mod.Christmas: only on the day, once a year, and a clock that fails says nothing
test("mutation 421 update: the Christmas line comes on the day, once a year, and never without a clock", function()
	local w, r, W = rider()
	local Mod, G = W.Mod("Net.Update"), r.env
	local said, real, day, clock = 0, W.Print, W.IsXmasDay, G.GetServerTime
	W.Print = function(text, ...) if tostring(text):find("Happy Christmas", 1, true) then said = said + 1 end return real(text, ...) end -- stub: the real one, counted
	local now, xmas = 1798200000, true
	W.IsXmasDay = function() return xmas end -- stub: whether the day is 24 or 25 December; the fake game's date cannot be set here
	G.GetServerTime = function() return now end
	W.db.xmasSaid = nil
	xmas = false Mod.Christmas() eq(said, 0, "no other day")
	eq(W.db.xmasSaid, nil, "nothing written down")
	xmas = true Mod.Christmas() eq(said, 1, "on the day")
	eq(W.db.xmasSaid, now, "written down")
	now = now + 86400 Mod.Christmas() eq(said, 1, "not again the next day")
	now = now + 364 * 86400 Mod.Christmas() eq(said, 2, "again a year later")
	G.GetServerTime = function() error("no clock") end
	W.db.xmasSaid = nil Mod.Christmas() eq(said, 2, "no clock: no line")
	W.Print, W.IsXmasDay, G.GetServerTime = real, day, clock
	T.clean(w)
end)
