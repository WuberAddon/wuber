-- 3.0.0: the greeting's switch is on, and the group is a raid or stands in an instance: no line goes by itself there, so the big button's
-- click greets the rider, as it does with the switch off.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

local function ride()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.SetLineOn("greet", true)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	return w, d, DR, P.row(d, DAN)
end

for where, name in pairs({ raid = "IsInRaid", instance = "IsInInstance" }) do
	test("v300 greeting by itself is on, in a " .. where .. ": the click greets", function()
		local w, d, DR, dan = ride()
		ok(not DR.Plan().greets, "control: in a party the click does not")
		eq(DR.LineTakes("greet", dan), true, "control: it goes by itself")
		d.env[name] = function() return true, "party" end
		eq((DR.CanLine("greet", dan)), false, "control: here it does not go by itself")
		eq(DR.LineTakes("greet", dan), false, "so it is the click's")
		if where == "raid" then ok(DR.Plan().greets, "and the button holds it") end
		T.clean(w)
	end)
end
