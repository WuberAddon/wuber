-- tests/perf/refused_cost_test.lua: (4.2.1) what "does the game refuse me Wuber's names?" (Net.Slots refused) costs while nothing is refused. A driver's
-- window asks it at every drawing. It went through every name of the walk then, and built the driver's own row for it, each time.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("refused cost: nothing was refused, so no name is looked up; a refused one is found at once, listed or not", function()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(c, { price = 20000 })
	w:advance(60)
	local W = c.W
	local B, S, C = W.Mod("Net.Base"), W.Mod("Net.Slots"), W.Mod("Net.Channels")
	local asked, real = 0, B.turnedAway
	B.turnedAway = function(...) asked = asked + 1 return real(...) end
	eq(S.refused(), false, "nothing is refused")
	ok(asked <= 3, "names looked up: " .. asked)
	B.turnedAway = real
	-- what the long way says, name after name, is what the short way says
	local function long()
		for _, name in ipairs(C.Names()) do if real(name) or C.state().refused[name:lower()] then return true end end
		return false
	end
	local name = C.Names()[7]
	B.joinAsked(name)
	B.joinAnswered(name, true)
	eq(long(), true, "a name that is not in the list refused her")
	eq(S.refused(), true, "and it is found")
	B.joinAsked(name) -- (asked again, and the game says nothing: the old refusal counts again after the wait)
	eq(S.refused(), long(), "while the answer is waited for")
	w:advance(0.5)
	eq(S.refused(), long(), "half a second later")
	B.joinAnswered(name, false)
	eq(long(), false, "it let her in")
	eq(S.refused(), false, "and the refusal is over")
	C.state().refused[name:lower()] = W.ServerTime and W.ServerTime() or c.env.time()
	eq(S.refused(), long(), "a refusal that is written down")
	C.state().refused[name:lower()] = nil
	T.clean(w)
end)
