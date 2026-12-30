-- The crew setup counts the Warlock who summons only when they are there: a saved crew Warlock who is away is invited, not counted.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

local function page(a) return C.data(a, C.wizardMod(a), { page = C.wizardMod(a).page }, {}) end

test("v300 setup warlock: a Mage with two clickers and a crew Warlock who is away needs a Warlock, and the button invites the crew", function()
	local w, a = C.driver({ class = "MAGE", crew = { { "Cal Brown", "lock" } }, group = { "Dan Pike", "Eve Moss" } })
	local d = page(a)
	eq(d.head, "You need a Warlock")
	eq(d.main.label, "Invite my crew") eq(d.main.act, "inviteCrew")
	T.clean(w)
end)

test("v300 setup warlock: the same with the Warlock in the group: ready", function()
	local w, a = C.driver({ class = "MAGE", crew = { { "Cal Brown", "lock" } }, group = { "Cal Brown", "Dan Pike", "Eve Moss" }, classes = { ["Cal Brown"] = "WARLOCK" } })
	local d = page(a)
	eq(d.head, "You're ready to drive!") eq(d.main.label, "Start")
	T.clean(w)
end)
