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

-- the What's new card of a first login is put away (it holds every background toast back, by design)
function L.noNews(w, c)
	local n = rawget(c.env, "WuberNewsCard")
	if n and n:IsShown() then n:Hide() end
	w:advance(1)
end

function L.up(f) return f and H.visible(f) and true or false end
function L.pop(c) return L.up(c.W.UI.state.pop) end

-- a rider with an open driver and a saved rank rung that has no card seen yet
function L.rankDue(c, rung)
	local ch = c.W.Char()
	ch.rank = { n = 25, seen = {}, cardRung = rung or 2 }
	return ch.rank
end

-- a raincheck offer from a driver, as W.Raincheck.Mine lists it
function L.offerRaincheck(c)
	c.W.Raincheck = c.W.Raincheck or {}
	c.W.Raincheck.Mine = function()
		return { { id = "Rc0001", state = "offered", driver = "Mia Runner", cover = 5000, expires = 0 } }
	end
	c.W.Fire("RAINCHECK", "offer", "Rc0001")
end

return L
