-- 3.0.0: a player who is no Warlock leads a crew. As soon as a Warlock is in it they run the service and can open: when the Warlock says yes
-- to their offer, and when the two sort out between them who leads. With clickers only they stay a clicker.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local A, B = "Ana Smith", "Bea Jones"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function saved(me, char) return { Wuber = { coach = true, chars = { [key(me)] = char } } } end

local function pair(class, ca, cb)
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local a = w:addClient(A, { spot = "Undercity", class = "WARRIOR", saved = saved(A, ca or { wizard = true, price = 10000 }) })
	local b = w:addClient(B, { spot = "Undercity", class = class, shards = 20, saved = saved(B, cb or { wizard = true, price = 10000 }) })
	w:addBot("Pat One", { spot = "Undercity", class = "ROGUE" })
	w:group({ A, B, "Pat One" })
	w:advance(8)
	return w, a, b
end

test("v300 a Warlock says yes to a Warrior's offer: the Warrior can open", function()
	local w, a, b = pair("WARLOCK")
	local DR = a.W.Drive
	ok(DR.OfferCrew(B), "asked")
	w:advance(4)
	b.W.Drive.AnswerOffer(A, true)
	w:advance(8)
	eq(DR.CrewEntry(key(B)).role, "lock", "control: the Warlock is in the crew")
	eq(DR.Role(), "driver")
	ok(DR.SetOpen(true) ~= false, "opens")
	w:advance(4)
	eq(DR.IsOpen(), true, "and is open")
	T.clean(w)
end)

test("v300 a Mage says yes to a Warrior's offer: nobody can summon, nothing changes", function()
	local w, a, b = pair("MAGE")
	local DR = a.W.Drive
	ok(DR.OfferCrew(B), "asked")
	w:advance(4)
	b.W.Drive.AnswerOffer(A, true)
	w:advance(8)
	eq(DR.CrewEntry(key(B)).role, "helper", "control: in the crew")
	eq(DR.Role(), "helper")
	T.clean(w)
end)

test("v300 each of two follows the other: the one who is no Warlock leads from now on and runs the service", function()
	local function follows(other, role) return { wizard = true, price = 10000, captain = other, crew = { { name = other, role = role, app = true } } } end
	local w, a, b = pair("WARLOCK", follows(B, "lock"), follows(A, "helper"))
	w:advance(40)
	local DA, DB = a.W.Drive, b.W.Drive
	ok(DA.IsCaptain() ~= DB.IsCaptain(), "control: one of them leads")
	ok(DA.IsCaptain(), "control: the Warrior does")
	eq(DA.Role(), "driver")
	T.clean(w)
end)
