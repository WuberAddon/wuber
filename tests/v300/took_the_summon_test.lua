-- 3.0.0: a rider who took the summon is on their way: when the portal is said to have ended early after that, nobody is offered a second
-- summon for them.
local T = ...
local test, eq = T.test, T.eq
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

local function cast(took)
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	eq(P.rowState(d, DAN), "summoning", "control: the portal is up")
	P.row(d, DAN).summonAccepted = took
	d.W.Drive.Do("END", DAN, 0)
	return w, P.rowState(d, DAN)
end

test("v300 took the summon: the portal ends early, they are not next again", function()
	local w, state = cast(true)
	eq(state, "summoning")
	T.clean(w)
end)
test("v300 did not take the summon: the portal ends early, they are next again", function()
	local w, state = cast(nil)
	eq(state, "joined")
	T.clean(w)
end)
