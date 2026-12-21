-- 20261220-100600-H-Wuber-Net-RingBudget-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle synchronous hand-over does not set S.held for the target", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local RB = W.Mod("Net.RingBudget")
	local origSendTo = W.SendTo
	local queue = {}
	W.SendTo = function(addr, kind, ...)
		RB.sent({ chan = "WHISPER", prio = 2, kind = kind, target = addr }, queue)
		return true
	end
	local key = W.Key("Anita Lift")
	local staged = RB.offer("push", key, "Anita Lift", "M", function() return { "1" } end)
	W.SendTo = origSendTo
	ok(staged, "offer succeeded")
	local plainK = { chan = "WHISPER", prio = 2, ord = 3, kind = "K", target = "Anita Lift" }
	eq(RB.order(plainK), 3, "a later plain K to the same target keeps its ord instead of being treated as S.held")
	T.clean(w)
end)
