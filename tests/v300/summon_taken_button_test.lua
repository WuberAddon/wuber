-- The summon is taken with Wuber's button: until the loading screen the page says "On the way" and shows no second "Accept summon".
-- A summon that did not take has its button back a few seconds later, and a newer summon has it at once.
local T = ...
local test, eq = T.test, T.eq
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

local function taken()
	local w, c = S.scene("portal")
	c.env.C_SummonInfo.GetSummonConfirmTimeLeft = function() return 90 end -- (an open summon: one with no time left cannot be taken)
	c.env.C_SummonInfo.ConfirmSummon = function() end -- (the game has not moved them yet)
	eq(S.look(c).act, "summon", "control: the button is there")
	c:clickOn(c:findText("^Accept summon$")[1])
	w:advance(0.5)
	return w, c
end

test("v300 summon taken: no second Accept summon while the rider is on the way", function()
	local _, c = taken()
	local p = S.look(c)
	eq(p.act, false, "nothing to click")
	eq(p.label, "On the way")
	eq(#c:findText("^Accept summon$"), 0, "and none on the screen")
end)

test("v300 summon taken: still here seconds later, the button is back by itself", function()
	local w, c = taken()
	w:advance(8)
	eq(S.look(c).act, "summon")
	eq(#c:findText("^Accept summon$"), 1, "on the screen too")
end)

test("v300 summon taken: a newer summon has its button at once", function()
	local w, c = taken()
	c:fire("CANCEL_SUMMON")
	w:advance(0.3)
	c.W.ride.state, c.W.ride.summonUp = "portal", true
	c.W.Fire("RIDE")
	w:advance(0.3)
	eq(S.look(c).act, "summon")
end)
