-- A crew with two places open (Orgrimmar and Ratchet), and a rider who stands beside the captain in one of them: "Where to?" and the answer.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local CAP, LOCK, DAN = P.DRIVER, P.SECOND, P.RIDER2

local function crew()
	local w = T.newWorld()
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, { before = function() w:move(CAP, "Orgrimmar") w:advance(10) end })
	w:addBot(P.CLICK2, { spot = P.SPOT, class = "MAGE" })
	w:group({ CAP, LOCK, P.CLICK1, P.CLICK2 })
	w:advance(8)
	eq(cs[1].W.Drive.MultiStation(), true, "control: two places")
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	return w, cs[1], cs[2], cs
end

for _, first in ipairs({ "summon pls", "summon pls, im in org", "summon pls, im in crossroads" }) do
	test("v300 places: '" .. first .. "', then 'ratchet': the Warlock there summons them", function()
		local w, cap, lock, cs = crew()
		w:botWhisper(DAN, cap, first)
		P.wait(w, 40, "in the group", function() return w:player(DAN).group end)
		w:advance(6)
		local c = P.row(cap, DAN)
		ok(c.askWhere or c.whereTold, "asked where to")
		P.press(cap)
		w:advance(2)
		w:botWhisper(DAN, cap, "ratchet")
		w:advance(6)
		for i, x in ipairs(cs) do
			eq(P.row(x, DAN).station, P.SPOT, "window " .. i)
			eq(P.rowState(x, DAN), "joined", "window " .. i .. ": waits for a summon")
		end
		P.cast(w, lock, DAN)
		T.clean(w)
	end)
end

test("v300 places: the answer is the place they stand in: here, as before", function()
	local w, cap = crew()
	w:botWhisper(DAN, cap, "summon pls")
	P.wait(w, 40, "in the group", function() return w:player(DAN).group end)
	w:advance(6)
	w:botWhisper(DAN, cap, "orgrimmar")
	w:advance(6)
	eq(P.rowState(cap, DAN), "arrived")
	T.clean(w)
end)

test("v300 places: where they stand is no wish to go there", function()
	local w = T.newWorld()
	local DR = P.driver(w).W.Drive
	eq(DR.WishIn("summon pls, im in org"), nil)
	eq(DR.WishIn("im at crossroads need summon"), nil)
	eq(DR.WishIn("im in org need summon to uc"), "Undercity")
	eq(DR.WishIn("ratchet"), "Ratchet")
	eq(DR.WishIn("summon org pls"), "Orgrimmar")
	eq(DR.WishIn("need summ to stone in brd pls"), "Blackrock Mountain")
	T.clean(w)
end)
