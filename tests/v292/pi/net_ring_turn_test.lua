-- 20261220-104437-H-Wuber-Net-RingTurn-lua
local T = ...
local test, ok = T.test, T.ok
local TESTCHAR = T.TESTCHAR

test("pitrickle recheck for just-asked driver is not dropped", function()
	local w = T.newWorld({ seed = 1 })
	local drivers = {}
	for i, name in ipairs({ "Anita Lift", "Bran Ashvale", "Corv Ashvale" }) do
		drivers[i] = T.driver(w, name)
		T.goOnline(drivers[i])
		w:advance(0.5)
	end
	w:advance(30)
	local r = T.rider(w, TESTCHAR)
	r.W.UI.Show("home")
	w:advance(90)

	local mod = r.W.Mod("Net.RingTurn")
	local base = r.W.Mod("Net.Base")
	local TT = mod.TT
	local k1 = r.W.Key(drivers[1].player.name)

	-- Mark k1 as both the last driver asked and needing a recheck
	for k in pairs(TT.recheck) do TT.recheck[k] = nil end
	TT.last = k1
	TT.recheck[k1] = base.now()
	-- (just asked: else the client asks them by itself in these two seconds, and their answer rightly ends the recheck)
	base.fb.qAt[k1] = base.now()
	TT.turns = 0
	TT.confirmDue = nil
	TT.nextAt = base.now() + 1

	-- One poll runs with except == k1; another driver is polled instead
	w:advance(2)
	ok(TT.last ~= k1, "turn polled a different driver than k1")
	ok(TT.recheck[k1] ~= nil, "pending recheck for k1 should be kept for the next turn")

	T.clean(w)
end)
