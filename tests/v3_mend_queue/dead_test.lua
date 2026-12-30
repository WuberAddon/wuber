-- The dead and the flying (Wuber/Drive/Queue.lua: the four minutes a rider waits; Drive/Cast.lua: DR.SummonTrouble).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local DAN = S.DAN

local function minutes(w, n) for _ = 1, n * 6 do w:advance(10) end end

test("a dead rider: the driver is not paused for a summon nobody can send, and the four minutes count from when they are alive", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	w:player(DAN).dead = true
	minutes(w, 6)
	eq(DR.IsPaused(), false, "still open for others")
	local title, sub = S.says(d)
	eq(title, "Dan is in the group", "who")
	eq(sub, "they are dead: no summon can reach them", "and why nothing can be done")
	w:player(DAN).dead = nil
	minutes(w, 3)
	eq(DR.IsPaused(), false, "three minutes alive")
	minutes(w, 2)
	eq(DR.IsPaused(), true, "five minutes alive and nobody summons: the driver is away")
	T.clean(w)
end)

test("a dead rider holds back no pause for another one who waits", function()
	local w, d, DR = S.start()
	S.join(w, d, DAN)
	S.join(w, d, S.EVE)
	w:player(DAN).dead = true
	minutes(w, 5)
	eq(DR.IsPaused(), true, "Eve has waited over four minutes")
	T.clean(w)
end)

test("a dead driver, or one on a flight: the button says so instead of asking for the click", function()
	local w, d, DR = S.start({ riders = { DAN } })
	S.join(w, d, DAN)
	eq(DR.SummonTrouble(S.key(DAN)), nil, "control: nothing in the way")
	d.player.dead = true
	eq(DR.SummonTrouble(S.key(DAN)), "dead")
	local title, sub = S.says(d)
	eq(title, "Summon Dan", "who is next")
	eq(sub:find("you are dead", 1, true), 1, "why not now: " .. sub)
	eq(sub:find("click", 1, true), nil, "no word of a click: " .. sub)
	eq(S.button(d).plan.color, "wait", "not green")
	d.player.dead = nil
	d.env.UnitOnTaxi = function(u) return u == "player" end
	eq(DR.SummonTrouble(S.key(DAN)), "flight")
	title, sub = S.says(d)
	eq(title, "Summon Dan")
	eq(sub:find("you are on a flight", 1, true), 1, "why not now: " .. sub)
	eq(S.button(d).plan.color, "wait", "not green")
	d.env.UnitOnTaxi = function() return false end
	S.says(d)
	eq(S.button(d).plan.color, "go", "green again")
	S.bring(w, d, DAN)
	T.clean(w)
end)
