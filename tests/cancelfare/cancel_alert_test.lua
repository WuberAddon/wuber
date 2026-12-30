-- A rider in my group cancels in the app: the driver gets an alert with the sentence the chat line has, and the same once more each
-- time their own ritual starts on that player in the next five minutes. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, KEY = T.ANITA, "Dana Miller", "dana miller"
local ONE, TWO, FAR = "Hayley Clicks", "Farra Clicks", "Perry Faraway"
local SAYS = "cancelled their Wuber ride."

-- the driver with two clickers and one player far away in the group, the rider asked and joined (o.away: asked, not in the group yet)
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	r.W.db.autoLeave = false -- (they stay in the group after the cancel, as with a Wuber before 2.9.31; tests/v2931/cancel_test.lua has the others)
	w:addBot(ONE, { spot = "Orgrimmar" }) w:addBot(TWO, { spot = "Orgrimmar" }) w:addBot(FAR, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(d, { price = 20000 })
	local DR = d.W.Drive
	-- (the fake writes a cast into the driver's list when a summon lands on somebody who is not on it; the game does not)
	local real = w.summon
	w.summon = function(self, caster, ...)
		d.W.Drive = nil
		local good, err = pcall(real, self, caster, ...)
		d.W.Drive = DR
		if not good then error(err, 0) end
	end
	w:group({ ANITA, ONE, TWO, FAR })
	w:advance(2)
	local heard = {}
	d.W.Listen("DRIVE_ALERT", function(text) if tostring(text):find(SAYS, 1, true) then heard[#heard + 1] = text end end)
	if o.away then DR.SetOpt("autoInvite", false) end
	ok(r.W.RequestRide("anita lift"), "asked")
	w:advance(o.away and 2 or 8)
	ok(DR.Find(RIDER), "control: on the list")
	eq(DR.units[KEY] ~= nil, not o.away, "control: in the group or not")
	return w, d, r, DR, heard
end
local function cancel(w, r)
	ok(r.W.CancelRide(), "cancelled")
	r.W.ClearRide()
	w:advance(1)
end
-- the driver's own ritual on a player, broken off again
local function cast(w, d, name)
	local n = w.casts
	d:setTarget(w:player(name or RIDER))
	w:cast(d, w.ritualName)
	eq(w.casts, n + 1, "control: a real cast")
	w:advance(7)
end
local function over(w, d)
	w:cancelRitual(ANITA)
	w:advance(4)
	eq(d.W.Drive.cast, nil, "control: that cast is over")
end

test("cancel alert: at the cancel, and once for each cast on them, with the driver's sound", function()
	local w, d, r, _, heard = setup()
	local sounds = #d.sounds
	cancel(w, r)
	eq(#heard, 1, "at the cancel")
	ok(heard[1]:find("Dana", 1, true), "it names them")
	ok(#d.sounds > sounds, "with a sound")
	w:advance(20)
	eq(#heard, 1, "no cast, no second one")
	local told = #w:whispersTo(RIDER)
	cast(w, d)
	eq(#heard, 2, "as the ritual starts, once for the cast")
	eq(heard[2], heard[1], "the same sentence")
	over(w, d)
	eq(#heard, 2, "not at its end")
	cast(w, d)
	eq(#heard, 3, "the next cast says it again, once")
	eq(#w:whispersTo(RIDER), told, "nothing is sent to them")
end)

test("cancel alert: a cast on somebody else says nothing", function()
	local w, d, r, _, heard = setup()
	cancel(w, r)
	cast(w, d, FAR)
	eq(#heard, 1, "only the one at the cancel")
end)

test("cancel alert: a cast more than five minutes later says nothing", function()
	local w, d, r, _, heard = setup()
	cancel(w, r)
	w:advance(310)
	cast(w, d)
	eq(#heard, 1, "only the one at the cancel")
end)

test("cancel alert: not for a rider outside the group", function()
	local w, _, r, DR, heard = setup({ away = true })
	cancel(w, r)
	eq(DR.Find(RIDER), nil, "control: off the list")
	eq(#heard, 0, "no alert")
end)

test("cancel alert: not after they ask again", function()
	local w, d, r, DR, heard = setup()
	cancel(w, r)
	eq(#heard, 1, "control: at the cancel")
	w:advance(40)
	ok(r.W.RequestRide("anita lift"), "asked again")
	w:advance(5)
	eq((DR.Find(RIDER) or {}).state, "joined", "control: on the list again")
	cast(w, d)
	eq(#heard, 1, "no alert at the cast")
end)

test("cancel alert: no sound with the driver's sounds off", function()
	local w, d, r, _, heard = setup()
	d.W.db.driverSounds = "off"
	local alerts, real = 0, d.W.Sound
	d.W.Sound = function(kind, ...) if kind == "alert" then alerts = alerts + 1 end return real(kind, ...) end
	cancel(w, r)
	cast(w, d)
	eq(#heard, 2, "control: both are shown")
	eq(alerts, 0, "without a sound")
end)

test("cancel alert: not in a raid summon, not with the driver closed", function()
	for _, how in ipairs({ "raid", "closed" }) do
		local w, d, r, DR, heard = setup()
		cancel(w, r)
		eq(#heard, 1, "control: at the cancel")
		if how == "closed" then DR.SetOpen(false) else DR.Mode = function() return "raid" end end
		w:advance(1)
		cast(w, d)
		eq(#heard, 1, how .. ": nothing at the cast")
	end
	local w, _, r, DR, heard = setup()
	DR.SetOpen(false)
	cancel(w, r)
	eq(#heard, 0, "closed: nothing at the cancel")
end)

test("cancel alert: a whisper that calls it off is left as it is", function()
	local w, _, r, _, heard = setup()
	w:whisper(r, ANITA, "sorry i have to cancel it")
	w:advance(2)
	eq(#heard, 0, "no alert")
end)
