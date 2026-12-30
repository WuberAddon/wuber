-- 3.0.0: drivers another driver tells of: one who has spoken takes no place among the rows that driver may still tell. And the network's channel leaves the chat windows by the window's own call too.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local function up(fn, want)
	for i = 1, 60 do
		local name, v = debug.getupvalue(fn, i)
		if name == want then return v end
		if not name then return nil end
	end
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.DAN or "Dan Miller", { spot = "Orgrimmar" })
	T.settle(w)
	return w, r, r.W.Mod("Net.RingTrust"), r.W.Mod("Net.RingRider")
end

test("v300 told rows: a driver who speaks for themselves is no longer a told row", function()
	local w, r, TR, RR = rider()
	local L, S = up(RR.firstHand, "L"), up(TR.toldGone, "S")
	local drop
	for _, fn in pairs(RR) do if type(fn) == "function" then drop = drop or up(fn, "dropTold") end end
	for i, how in ipairs({ "firstHand", "dropped" }) do
		local k = "bea ash" .. (" x"):rep(i)
		S.told[k], S.nTold = { from = "ana smith", at = r.env.GetTime() }, S.nTold + 1
		L.told[k] = { vouchers = {}, firsts = {} }
		if how == "firstHand" then RR.firstHand({ key = k }) else drop(k) end
		eq(L.told[k], nil, how)
		eq(S.told[k], nil, how .. ": and it leaves its teller's count")
	end
	eq(S.nTold, 0)
	T.clean(w)
end)

test("v300 told rows: the channel leaves the chat windows also when only the window's own call is there", function()
	local w, r = rider()
	local gone = {}
	r.env.ChatFrame_RemoveChannel = false
	r.env.ChatFrameUtil = {}
	r.env.ChatFrame1.RemoveChannel = function(_, name) gone[#gone + 1] = name end
	r.W.HideChannel("WuberNet")
	eq(gone[1], "WuberNet")
	T.clean(w)
end)
