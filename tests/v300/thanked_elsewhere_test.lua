-- 3.0.0: another window of the crew thanked a rider before this one knew of the fare: the fare then ends the ride here too, and the row
-- does not stay at "paid".
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("v300 thanked elsewhere: the fare that comes after the thank-you ends the ride", function()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(ANA, BEA) })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = saved(BEA, ANA) })
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, DAN })
	w:advance(1)
	local DR = ana.W.Drive
	ok(DR.SetOpen(true))
	w:advance(3)
	DR.Do("ADD", DAN)
	w:advance(2)
	local c = DR.customers[key(DAN)]
	DR.SetState(c, "arrived")
	DR.Apply("THX", bea.W.myKey, DAN)
	eq(c.state, "arrived", "control: the fare is still open here")
	ok(c.thanked)
	DR.Apply("PAID", bea.W.myKey, DAN, tostring(c.price))
	eq(c.state, "done")
	ok(c.doneAt)
	T.clean(w)
end)
