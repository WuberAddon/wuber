-- 2.9.9: a refusal the game does not name (Core/Runtime.lua). One that comes a moment after a crew message is not put down to the
-- crew's messages: those stay on. A refusal while the message itself is sent still counts, and other actions are as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 refusal"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function one()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d, d.W
end
local function saved(d, W, cap)
	local all = d.env.WuberDB.blockedBuild
	local rec = all and all[W.Build()]
	return rec ~= nil and rec[cap] ~= nil and rec[cap] ~= false
end

for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	test("2961 refusal: an unnamed one just after a crew message leaves the crew's messages on (" .. event .. ")", function()
		local w, d, W = one()
		local sent = 0
		W.Try("comm", function() sent = sent + 1 return 0 end)
		w:advance(0.1)
		d:fire(event, "Wuber", "UNKNOWN()")
		eq(W.IsBlocked("comm") and true or false, false, "still on")
		eq(saved(d, W, "comm"), false, "nothing is saved")
		W.Try("comm", function() sent = sent + 1 return 0 end)
		eq(sent, 2, "the next one goes out")
		d = w:reload(d)
		w:advance(5)
		eq(d.W.IsBlocked("comm") and true or false, false, "and after a /reload")
		T.clean(w)
	end)
end

test("2961 refusal: one while the crew message is sent still counts, for a while (2.9.15: never saved)", function()
	local w, d, W = one()
	W.Try("comm", function() d:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end)
	eq(W.IsBlocked("comm") and true or false, true)
	eq(saved(d, W, "comm"), false)
	w:advance(6)
	eq(W.IsBlocked("comm") and true or false, false)
	T.clean(w)
end)

test("2961 refusal: an unnamed one just after another action counts for that action, as before", function()
	local w, d, W = one()
	W.Try("trade-open", function() end)
	w:advance(0.1)
	d:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()")
	eq(W.IsBlocked("trade-open") and true or false, true)
	eq(W.IsBlocked("comm") and true or false, false)
	T.clean(w)
end)
