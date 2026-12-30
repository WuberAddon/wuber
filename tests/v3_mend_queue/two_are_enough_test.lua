-- "Ready to drive?" on the Drive page (Wuber/Drive/Ready.lua: DR.Readiness): two clickers beside the Warlock are enough. A third one saved in
-- the crew who is not here is no fault then; with one clicker gone the box says so again.
local T = ...
local test, eq = T.test, T.eq
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)

local function faults(DR)
	local out = {}
	for _, l in ipairs(DR.Readiness()) do if l.ok == false then out[#out + 1] = l.text end end
	return table.concat(out, " | ")
end

test("ready to drive: two clickers are here, a third of the crew is not: nothing to put right", function()
	local w, d, DR = S.start({ riders = { S.FAY } })
	eq(faults(DR), "", "control: the crew of two is here")
	d.crewRule = true -- (the fake game leaves the rule of three out unless asked)
	DR.AddPlainHelper(S.FAY)
	w:advance(2)
	eq(#DR.Crew(), 4, "control: three clickers in the crew")
	eq(faults(DR), "", "two of three are enough")
	w:player(S.CAM).acceptsInvites = false
	w:leave(S.CAM) w:advance(5)
	T.ok(faults(DR) ~= "", "one clicker only: said again (" .. DR.CrewHere() .. " here)")
	T.clean(w)
end)
