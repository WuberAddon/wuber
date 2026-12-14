local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Round 33 (HUNT-52): opening Wuber in the first seconds after login, while the network join is still pending,
-- must not say "Wuber can't send messages". 2.6.5: a join that keeps failing no longer says so either (whispers still
-- carry the network: tests/net/network_means_whisper_265_test.lua); only an account that can't send addon messages does.

local LINE = "Wuber can't send messages right now"

local function has(r)
	for _, s in ipairs(r:visibleTexts()) do
		if s:find(LINE, 1, true) then return true end
	end
	return false
end

test("r33 o3: Home opened just after login does not say it cannot reach the network", function()
	local w = T.newWorld({ joinFails = true })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	r:slash("/wuber")
	w:advance(2)
	ok(not has(r), "no alarm in the first seconds")
	w:advance(30)
	r.W.UI.Refresh(true)
	ok(not has(r), "after the join delay, with the join still failing: whispers work, no alarm (2.6.5)")
	r.W.net.cantSend = true
	w:advance(1)
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r), "an account that can't send addon messages is told")
	T.clean(w)
end)
