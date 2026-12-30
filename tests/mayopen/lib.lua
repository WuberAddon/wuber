-- tests/mayopen/lib.lua: helpers of the "may it open now" tests (tests/mayopen/*_test.lua). Not a test file (no _test suffix).
-- Each test file loads it with  local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T).
-- Everything here only plays the PLAYER's side (a cinematic, the world map opened by the player); nothing touches Wuber's frames.
local T = ...
local H = T.H
local L = {}

-- a rider who has logged in, finished the guide and settled (past the two-second login delay)
function L.settled(saved)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } } })
	w:advance(15)
	return w, c
end

-- a rider just logged in (inside the login delay)
function L.fresh(saved)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } } })
	return w, c
end

-- a cinematic plays (on) or ends (off): the game's own frame and the two events, as the client does it
function L.cinematic(c, on)
	c.env.CinematicFrame = { IsShown = function() return on end }
	c:fire(on and "CINEMATIC_START" or "CINEMATIC_STOP")
end

-- the PLAYER opens or shuts the world map (the test is not Wuber's code, so the harness's map taint rule does not blame Wuber)
function L.playerMap(w, c, on)
	local wm = c.env.WorldMapFrame
	if on then w:openMap(c) else wm:Hide() end
end

function L.up(f) return f and H.visible(f) and true or false end
function L.pop(c) return L.up(c.W.UI.state.pop) end

-- a rider with an open driver and a saved rank rung that has no card seen yet
function L.rankDue(c, rung)
	local ch = c.W.Char()
	ch.rank = { n = 25, seen = {}, cardRung = rung or 2 }
	return ch.rank
end

return L
