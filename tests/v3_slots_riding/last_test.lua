-- Version 3, the riding screen: what is said once and what stands back. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

local function data(c) return c.W.Mod("UI.Rider.Ride").Data() end

test("v3 riding last: a dead rider is told to come back to life first, and the words go when they have", function()
	for _, id in ipairs({ "dead", "dead_portal" }) do
		local w, c = S.scene(id)
		w:advance(1)
		ok(S.P.sees(c, "Come back to life first."), id .. ": said")
		c.player.dead = false
		w:advance(1)
		ok(not S.P.sees(c, "Come back to life first."), id .. ": alive again, without a message from anybody")
		T.H.release()
	end
end)

test("v3 riding last: the wait is said once: with a place in line the clock has it, without one the sentence", function()
	local w, c = S.scene("third")
	local d = data(c)
	eq(d.queue.text, "You're 3rd in line")
	ok(d.queue.clock:find("^%d+:%d%d$"), "the clock: " .. tostring(d.queue.clock))
	ok(not d.line:find("%d"), "no time in the sentence: " .. d.line)
	c.W.ride.position = nil
	ok(data(c).line:find("in about %d+ min"), "no place known: " .. data(c).line)
	T.H.release()
end)

test("v3 riding last: who was asked before stands as a name and what came of it", function()
	local w, c = S.scene("booking")
	eq(data(c).tries, "Bob Stone · declined\nIvy Moss · no answer")
	eq(data(c).line, "Asking Mia Runner...")
	T.H.release()
end)

test("v3 riding last: BALLER MODE stands out only beside Pay", function()
	for id, style in pairs({ arrived = "dark", far = "ghost", guild = "ghost", paying = "ghost", baller = "primary" }) do
		local w, c = S.scene(id)
		w:advance(1)
		eq(c.W.UI.state.screens.found.ballerBtn.style, style, id)
		T.H.release()
	end
end)
