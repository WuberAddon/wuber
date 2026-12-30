-- 3.0.0: small things in the driver's window: why riders cannot see them, Last ride with a friend beside the driver, Open after a
-- pause, a rider who owes for two rides, and "/wuber drive paid" for a crew ride.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local S = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)

local function page(a) return a.W.Driver.ReachState(a.W.Now()) end

test("riders cannot see a driver at a place without a name: the page says why", function()
	local w, a, W = S.driver({ crew = { { "Dan Pike", "helper", false }, { "Eve Moss", "helper", false } }, group = { "Dan Pike", "Eve Moss" } })
	ok(W.Driver.SetOnline(true), "opens")
	w:advance(100)
	a.env.C_Map.GetBestMapForUnit = function() return nil end
	for _, f in ipairs({ "GetSubZoneText", "GetZoneText", "GetRealZoneText" }) do a.env[f] = function() return "" end end
	w:advance(30)
	eq(W.Drive.RidersSee(), "nothing", "control: not seen")
	eq(page(a).todo, W.L["Riders are summoned to the place you're standing in (it follows you)."], "why")
	T.clean(w)
end)

test("a Mage runs the service and the Warlock leaves: the page says to invite one", function()
	local w, a, W = S.driver({ class = "MAGE", crew = { { "Cal Brown", "lock", false }, { "Dan Pike", "helper", false }, { "Eve Moss", "helper", false } },
		group = { "Cal Brown", "Dan Pike", "Eve Moss" }, classes = { ["Cal Brown"] = "WARLOCK" }, chr = { runner = true } })
	ok(W.Driver.SetOnline(true), "opens")
	w:advance(100)
	w:group({ T.ANITA, "Dan Pike", "Eve Moss" })
	w:advance(10)
	eq(W.Drive.RidersSee(), "nothing", "control: not seen")
	eq(page(a).todo, W.L["Invite a Warlock to your group."], "why")
	T.clean(w)
end)

test("Last ride closes with a friend beside the driver who has no ride", function()
	local w = T.newWorld({ seed = 3 })
	w.autoConvert = true
	local d = P.driver(w) P.open(w, d)
	w:addBot("Eve Stone", { spot = P.SPOT, class = "ROGUE" })
	w:invite(d, "Eve Stone")
	w:advance(20)
	local c = P.row(d, "Eve Stone")
	ok(c and c.state == "arrived" and c.walked, "control: here without a ride")
	eq(d.W.Drive.UnfinishedCount(), 0, "nobody is waited for")
	d.W.Drive.SetLastRide(true)
	w:advance(30)
	eq(d.W.Drive.IsOpen(), false, "closed")
	T.clean(w)
end)

test("Open after a break ends the pause of the shift before; a pause while open stays", function()
	local w = T.newWorld({ seed = 3 })
	local d = P.driver(w) P.open(w, d)
	local DR = d.W.Drive
	DR.SetPaused(true)
	DR.SetOpen(true)
	eq(DR.IsPaused(), true, "open already: still paused")
	DR.SetOpen(false) w:advance(2)
	DR.SetOpen(true) w:advance(2)
	eq(DR.IsPaused(), false, "opened: not paused")
	T.clean(w)
end)

test("a rider who leaves owing for a second ride owes for both", function()
	local w = T.newWorld({ seed = 3 })
	local d = P.driver(w) P.open(w, d)
	local DR = d.W.Drive
	local first = { name = "Dan Rider", key = P.key("Dan Rider") }
	DR.MailOwes(first, 10000)
	DR.MailOwes(first, 10000)
	eq(DR.MailRecord("Dan Rider").due, 10000, "the same ride told twice")
	DR.MailOwes({ name = "Dan Rider", key = first.key }, 20000)
	eq(DR.MailRecord("Dan Rider").due, 30000, "both rides")
	DR.MailRecord("Dan Rider").seen = { copper = 30000, at = 1 }
	DR.MailOwes({ name = "Dan Rider", key = first.key }, 10000)
	eq(DR.MailRecord("Dan Rider").due, 10000, "those before came by mail")
	T.clean(w)
end)

test("/wuber drive paid says nothing is marked for a crew ride", function()
	local w = T.newWorld({ seed = 3 })
	local d = P.driver(w) P.open(w, d)
	local c = d.W.Drive.Create("Dan Rider", "joined", "whisper")
	c.crewRide = true
	local said = {}
	local real = d.W.Print
	d.W.Print = function(t, ...) said[#said + 1] = tostring(t) return real(t, ...) end
	d:slash("/wuber drive paid Dan Rider")
	w:advance(1)
	said = table.concat(said, "\n")
	ok(not said:find("marked as paid", 1, true), "not said: " .. said)
	ok(said:find("Crew ride", 1, true), "what it is: " .. said)
	T.clean(w)
end)
