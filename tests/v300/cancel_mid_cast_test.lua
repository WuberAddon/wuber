-- 3.0.0: the rider calls the ride off while the driver casts. The driver looks at the portal and not at the chat, so the same words also come
-- as an alert with its sound, and the rider's row says it for as long as the summon runs. What the cast, the list, the fare and the big
-- button do stays as it was. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local SAID = P.RIDER .. " cancelled on Wuber, but the summon has begun."

-- the portal is up for the rider. o.shut: the driver's window is shut, the small console is there; o.crew: a crew of Wuber windows, two Warlocks
local function casting(o)
	o = o or {}
	local w = T.newWorld()
	local d, other
	if o.crew then
		local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 })
		d, other = cs[1], cs[2]
	else
		d = P.driver(w, P.DRIVER)
	end
	local r = P.rider(w)
	r.W.db.autoLeave = false -- (they stay in the group: what the driver's window says is looked at)
	T.settle(w)
	if not o.crew then P.open(w, d, true) end
	P.look(r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(6)
	if o.crew then
		other:setTarget(w:player(P.RIDER))
		w:cast(other, w.ritualName)
		w:advance(1.5)
	else
		P.cast(w, d, P.RIDER)
	end
	eq(P.rowState(d, P.RIDER), "summoning", "control: being summoned")
	if o.shut then d.W.UI.Toggle(false) w:advance(1) end
	local s = { w = w, d = d, r = r, other = other }
	-- what this window is told from now on: alerts and their sound
	function s.listen(c)
		local got = { alerts = {}, sounds = 0 }
		c.W.Listen("DRIVE_ALERT", function(text) got.alerts[#got.alerts + 1] = text end)
		local real = c.W.Sound
		c.W.Sound = function(name, ...) if name == "alert" then got.sounds = got.sounds + 1 end return real(name, ...) end
		return got
	end
	return s
end
local function cancel(s)
	ok(s.r.W.CancelRide(), "control: called off")
	s.w:advance(1)
end
local function count(list, text)
	local n = 0
	for _, x in ipairs(list) do if x == text then n = n + 1 end end
	return n
end
local function seen(c, text)
	for _, f in ipairs(c:findText(text, nil, true)) do if H.visible(f) then return f end end
	return nil
end
local function apart(a, b) return a.l + a.w <= b.l or b.l + b.w <= a.l or a.b + a.h <= b.b or b.b + b.h <= a.b end

for _, shut in ipairs({ false, true }) do
	test("v300 cancel mid-cast: " .. (shut and "with the window shut" or "with the Drive page open") .. " the driver sees and hears it, once, and the row says it", function()
		local s = casting({ shut = shut })
		local got = s.listen(s.d)
		local b = s.d.env.WuberDriveButton
		local title = s.d.W.Drive.Plan().title
		local box = H.rect(b)
		cancel(s)
		eq(count(got.alerts, SAID), 1, "one alert")
		eq(got.sounds, 1, "with its sound")
		local alert = seen(s.d, "cancelled on Wuber, but the summon has begun.")
		ok(alert, "on the screen")
		ok(apart(H.rect(s.d.W.UI.ToastFrames()[1]), H.rect(b)), "and not over the big button")
		ok(s.d:said(SAID), "and in the chat, as before")
		eq(s.d.W.UI.IsShown(), not shut, "no window opens by itself")
		ok(H.visible(b), "the big button is there")
		local now = H.rect(b)
		ok(math.abs(now.l - box.l) < 1 and math.abs(now.b - box.b) < 1, "in its place")
		s.w:advance(8)
		ok(seen(s.d, "Ride cancelled"), "the row still says it when the alert has gone")
		eq(#got.alerts, 1, "nothing more is said")
		-- the rules of the summon are the same
		eq(P.rowState(s.d, P.RIDER), "summoning", "the cast goes on, and they stay on the list")
		eq(s.d.W.Drive.Plan().title, title, "the big button says what it said")
		T.clean(s.w)
	end)
end

test("v300 cancel mid-cast: the box is up: the row says it, until the game knows their answer", function()
	local s = casting()
	P.portal(s.w, P.CLICK1, P.CLICK2)
	P.wait(s.w, 10, "the summon box", function() return s.r.player.pendingSummon end)
	s.w:advance(1)
	eq(P.rowState(s.d, P.RIDER), "waiting", "control")
	local got = s.listen(s.d)
	cancel(s)
	eq(count(got.alerts, SAID), 1)
	local c, D = P.row(s.d, P.RIDER), s.d.W.Driver
	eq((D.Describe(c)), "Ride cancelled")
	s.d.W.Drive.SummonSeen = function() return "accepted" end
	eq((D.Describe(c)), "summon accepted", "they came all the same: that counts more")
	T.clean(s.w)
end)

test("v300 cancel mid-cast: the other Warlock of the crew casts: the window that casts is told too, once", function()
	local s = casting({ crew = true })
	local lead, caster = s.listen(s.d), s.listen(s.other)
	cancel(s)
	s.w:advance(3)
	eq(count(lead.alerts, SAID), 1, "the window that was asked")
	eq(count(caster.alerts, SAID), 1, "the window that casts")
	eq((s.other.W.Driver.Describe(P.row(s.other, P.RIDER))), "Ride cancelled")
	s.w:advance(10)
	eq(count(caster.alerts, SAID), 1, "not again")
	T.clean(s.w)
end)

test("v300 cancel mid-cast: a ride that only ran out of time was not called off: no alert, and the row stays as it was", function()
	local s = casting()
	local got = s.listen(s.d)
	local c = P.row(s.d, P.RIDER)
	s.d.W.Drive.ENGINE.onCancel(c.wuberRide, P.RIDER, nil, true)
	s.w:advance(1)
	eq(#got.alerts, 0)
	ok(s.d:said(SAID), "the chat line of before")
	ok((s.d.W.Driver.Describe(c)):find("summoning", 1, true), "still being summoned")
	T.clean(s.w)
end)

test("v300 cancel mid-cast: before the cast it is told as before, once", function()
	local w = T.newWorld()
	local d, r = P.driver(w, P.DRIVER), nil
	r = P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.look(r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	local alerts = {}
	d.W.Listen("DRIVE_ALERT", function(text) alerts[#alerts + 1] = text end)
	r.W.CancelRide()
	w:advance(1)
	eq(count(alerts, P.RIDER .. " cancelled their Wuber ride."), 1)
	eq(count(alerts, SAID), 0)
	eq(P.row(d, P.RIDER), nil, "off the list")
	T.clean(w)
end)

-- they ask again while the summon box is still up, and the driver casts on them once more by hand: they ride, so nothing is said of a cancel
test("v300 cancel in the cast, asked again: a second cast says nothing of the cancel", function()
	local s = casting()
	local got = s.listen(s.d)
	P.portal(s.w, P.CLICK1, P.CLICK2)
	P.wait(s.w, 10, "box", function() return s.r.player.pendingSummon end)
	s.w:advance(2)
	cancel(s)
	local was = count(got.alerts, SAID)
	ok(was <= 1, "control: told once at most")
	s.r.W.ClearRide()
	s.r.W.RequestRide(P.key(P.DRIVER))
	s.w:advance(3)
	eq(P.row(s.d, P.RIDER).cancelled, nil, "control: they ride again")
	s.d:setTarget(s.w:player(P.RIDER))
	s.w:cast(s.d, s.w.ritualName)
	s.w:advance(2)
	eq(count(got.alerts, SAID), was, "no word of a cancel for a ride that goes on")
	T.clean(s.w)
end)
