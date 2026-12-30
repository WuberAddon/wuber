-- A summon that does not go through (2.7.0): a clicker moved, the ritual was dropped, or the offer never reached the rider.
-- The row goes back to "ready to summon", both sides are told, no 30-minute hold follows, and the rider's screen says the
-- summon is there only when the rider's own game asked them.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local ANITA, RIDER = T.ANITA, "Whoopsy Daisy"
local KEY = "whoopsy daisy"

local FAILED_DRIVER = "Summon for Whoopsy didn't go through: summon again"
local FAILED_RIDER = "Summon didn't go through, the driver is trying again"
local FINISHING = "The driver's summon is finishing..."
local UP, ACCEPT = "The portal is up", "Accept summon"

local function setup()
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	w:addBot("Hayley Clicks", { spot = "Orgrimmar" })
	w:addBot("Farra Clicks", { spot = "Orgrimmar" })
	T.settle(w)
	r.W.VERSION, d.W.VERSION = "2.7.0", "2.7.0"
	T.goOnline(d)
	local DR = d.W.Drive
	local alerts = {}
	d.W.Listen("DRIVE_ALERT", function(text) alerts[#alerts + 1] = text end)
	return w, d, r, DR, alerts
end

local function book(w, d, r)
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(1)
	T.take(d)
	w:advance(3)
end

local function booked(w, d, r, DR)
	w:group({ ANITA, "Hayley Clicks", "Farra Clicks" })
	book(w, d, r)
	w:advance(5)
	local c = DR.Find(RIDER)
	eq(c and c.state, "joined", "the rider is in the group, ready to be summoned")
	return c
end

-- the driver's ritual, up to its channel
local function cast(w, d)
	d:setTarget(w:player(RIDER))
	w:cast(d, w.ritualName)
	w:advance(1)
end

local function clickBoth(w)
	w:advance(3) -- the clickers walk up
	ok(w:clickPortal("Hayley Clicks"), "first click")
	ok(w:clickPortal("Farra Clicks"), "second click")
end

-- the ritual completes but the summon never reaches the rider (a clicker moved at the last moment)
local function completeUnheard(w)
	local real = w.summon
	w.summon = function() end
	clickBoth(w)
	w.summon = real
end

local function count(list, text)
	local n = 0
	for _, t in ipairs(list) do if t == text then n = n + 1 end end
	return n
end

local function says(r, text)
	r.W.UI.Toggle(true)
	r.world:advance(0.5)
	-- (a long line stands on two, broken after a sentence or a comma)
	for _, t in ipairs(r:visibleTexts()) do if t:gsub("\n", " "):find(text, 1, true) then return true end end
	return false
end

local function screen(r) return " (" .. table.concat(r:visibleTexts(), " | ") .. ")" end

test("failed summon: a dropped ritual leaves the rider ready to summon, and both are told", function()
	local w, d, r, DR, alerts = setup()
	local c = booked(w, d, r, DR)
	cast(w, d)
	eq(c.state, "summoning")
	w:cancelRitual()
	w:advance(3)
	eq(c.state, "joined", "back to ready")
	eq(count(alerts, FAILED_DRIVER), 1, "the driver's line, once (" .. table.concat(alerts, " | ") .. ")")
	eq(DR.NextSummon(), c, "the next click summons them again")
	eq(d.W.Driver.Describe(c), "summon again", "the row")
	ok(says(r, FAILED_RIDER), "the rider's line" .. screen(r))
	eq(r.W.ride.state, "ingroup", "the ride is alive")
	-- the second go works
	cast(w, d)
	eq(c.state, "summoning")
	eq(r.W.ride.state, "summoning", "the rider follows the new summon")
	eq(says(r, FAILED_RIDER), false, "the old line is gone" .. screen(r))
	clickBoth(w)
	w:advance(3)
	eq(r.W.ride.state, "portal", "the offer arrived")
	ok(says(r, UP), "the summon is there" .. screen(r))
	T.clean(w)
end)

test("failed summon: leaving after it is no walk-out, and asking again is served", function()
	local w, d, r, DR = setup()
	booked(w, d, r, DR)
	cast(w, d)
	w:cancelRitual()
	w:advance(3)
	w:leave(RIDER)
	w:advance(5)
	eq(DR.leftEarly[KEY], nil, "no 30-minute hold")
	if r.W.RideActive() then r.W.CancelRide() end
	w:advance(20)
	book(w, d, r)
	local c = DR.Find(RIDER)
	ok(c and c.state ~= "lead" and c.state ~= "done", "on the list (" .. tostring(c and c.state) .. ")")
	ok(r.W.ride and r.W.ride.state ~= "declined", "not declined (" .. tostring(r.W.ride and r.W.ride.reason) .. ")")
	T.clean(w)
end)

test("failed summon: leaving before any summon, or while one is on its way, is as before", function()
	local w, d, r, DR = setup()
	booked(w, d, r, DR)
	w:leave(RIDER)
	w:advance(3)
	ok(DR.leftEarly[KEY] ~= nil, "before any attempt: the hold, as before")
	T.clean(w)
	w, d, r, DR = setup()
	booked(w, d, r, DR)
	cast(w, d)
	w:leave(RIDER)
	w:advance(3)
	ok(DR.leftUnpaid[KEY] ~= nil, "while it is on its way: listed as left unpaid, as before")
	T.clean(w)
end)

test("failed summon: asking again while the row still says summoning is answered, never busy or blocked", function()
	local w, d, r, DR = setup()
	local c = booked(w, d, r, DR)
	-- a summon the driver's window never saw end: the row stays "summoning" with nothing live
	DR.Do("CAST", c.name)
	w:advance(2)
	eq(c.state, "summoning")
	local old = r.W.ride.id
	r.W.ride = nil
	book(w, d, r)
	ok(r.W.ride.id ~= old, "a new request")
	ok(r.W.ride.state ~= "declined", "not declined (" .. tostring(r.W.ride.reason) .. ")")
	eq(DR.Find(RIDER), c, "the same row")
	eq(c.state, "joined", "ready to summon")
	eq(c.wuberRide, r.W.ride.id, "it is the new ride's now")
	T.clean(w)
end)

test("failed summon: asking again during the driver's live ritual keeps the ritual", function()
	local w, d, r, DR = setup()
	local c = booked(w, d, r, DR)
	cast(w, d)
	r.W.ride = nil
	book(w, d, r)
	ok(r.W.ride.state ~= "declined", "not declined (" .. tostring(r.W.ride.reason) .. ")")
	eq(c.state, "summoning", "the ritual goes on")
	eq(c.wuberRide, r.W.ride.id)
	T.clean(w)
end)

test("failed summon: a finished ritual without an offer never says the summon is there", function()
	local w, d, r, DR, alerts = setup()
	local c = booked(w, d, r, DR)
	local heard = 0
	local real = d.W.Mod("Drive.Queue").unheard
	d.W.Mod("Drive.Queue").unheard = function(...)
		heard = heard + 1
		return real(...)
	end
	local everUp = false
	r.W.Listen("RIDE", function(ride) if ride and ride.state == "portal" then everUp = true end end)
	cast(w, d)
	completeUnheard(w)
	w:advance(5)
	eq(c.state, "waiting", "the driver's window thinks it went")
	ok(says(r, FINISHING), "the rider reads that it is finishing" .. screen(r))
	eq(says(r, UP), false, "not that the portal is up" .. screen(r))
	eq(says(r, ACCEPT), false, "no accept button" .. screen(r))
	w:advance(30)
	eq(everUp, false, "never 'portal'")
	eq(c.state, "joined", "the rider's Wuber said no summon here")
	eq(count(alerts, FAILED_DRIVER), 1, "one line (" .. table.concat(alerts, " | ") .. ")")
	ok(says(r, FAILED_RIDER), "and the rider is told" .. screen(r))
	w:advance(120)
	eq(heard, 1, "one message, no repeats")
	T.clean(w)
end)

test("failed summon: with the game's own summon box it is as before, and nothing is sent", function()
	local w, d, r, DR, alerts = setup()
	local c = booked(w, d, r, DR)
	local heard = 0
	local real = d.W.Mod("Drive.Queue").unheard
	d.W.Mod("Drive.Queue").unheard = function(...)
		heard = heard + 1
		return real(...)
	end
	cast(w, d)
	clickBoth(w)
	w:advance(3)
	eq(r.W.ride.state, "portal")
	ok(says(r, UP), "the portal is up" .. screen(r))
	w:advance(40)
	eq(c.state, "waiting")
	eq(heard, 0, "no 'no summon here'")
	eq(count(alerts, FAILED_DRIVER), 0)
	T.clean(w)
end)

test("failed summon: slow clickers are no failure while the driver is still channelling", function()
	local w, d, r, DR, alerts = setup()
	local c = booked(w, d, r, DR)
	cast(w, d)
	w:advance(35)
	eq(c.state, "summoning", "the ritual is still running")
	eq(count(alerts, FAILED_DRIVER), 0)
	clickBoth(w)
	w:advance(3)
	eq(r.W.ride.state, "portal")
	T.clean(w)
end)

test("failed summon: an offer that runs out leaves no hold when they leave", function()
	local w, d, r, DR = setup()
	local c = booked(w, d, r, DR)
	cast(w, d)
	clickBoth(w)
	w:advance(140)
	eq(c.state, "joined")
	ok(c.summonFailed, "marked as not gone through")
	w:leave(RIDER)
	w:advance(3)
	eq(DR.leftEarly[KEY], nil, "no hold")
	T.clean(w)
end)

test("failed summon: an interrupted channel is no summon", function()
	local w, d, r, DR = setup()
	local c = booked(w, d, r, DR)
	cast(w, d)
	w:advance(4) -- held long enough to have counted as sent
	local ritual = w.ritual
	d:fire("UNIT_SPELLCAST_INTERRUPTED", "player", ritual.guid, w:spellId())
	w:cancelRitual()
	w:advance(3)
	eq(c.state, "joined", "not 'has the summon window'")
	ok(c.summonFailed)
	T.clean(w)
end)

test("failed summon: the tracker says accept it when the summon is sent, and stops once no offer came", function()
	local w, d, r, DR = setup()
	booked(w, d, r, DR)
	r.W.db.advanced = true
	d.W.Mod("Drive.Queue").unheard = function() return false end -- an older driver ignores "no summon here"
	cast(w, d)
	completeUnheard(w)
	w:advance(5)
	local SENT = "Summon sent - accept it!"
	-- the live line itself (UI.RitualText), and the page that shows it: the line under the title can say the same words
	local function live() return (r.W.UI.RitualText(r.W.Mod("UI.Kit").rideView())) end
	says(r, FINISHING) -- (opens and draws the ride's page)
	eq(live(), SENT, "just sent")
	ok(P.says(r, SENT), "just sent, on the page" .. screen(r))
	w:advance(30)
	eq(live(), FINISHING, "no offer came")
	ok(says(r, FINISHING), "no offer came, on the page" .. screen(r))
	for _, wrong in ipairs({ SENT, UP, "accept it", "Accept summon" }) do
		ok(not P.sees(r, wrong), "nothing to accept: \"" .. wrong .. "\"" .. screen(r))
	end
	T.clean(w)
end)
