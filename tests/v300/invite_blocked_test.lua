-- (3.0.0) Another addon of the rider turns every party invite down by itself. The driver only hears a no, and so would the rider: their ride
-- says that it was not they who said it (r.otherDeclined), whichever of the two addons hears the invite first. A person's own no, however
-- quick, and the invites that Wuber turns down leave no such mark. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function blocks(env, c)
	local f = env.CreateFrame("Frame")
	f:RegisterEvent("PARTY_INVITE_REQUEST")
	f:SetScript("OnEvent", function(self)
		if self.off then return end
		env.DeclineGroup()
		c.popups.PARTY_INVITE = nil -- (it closes the game's box as well)
	end)
	return f
end
-- first: that addon was loaded before Wuber
local function start(o)
	local w = T.newWorld()
	local d, other = P.driver(w), nil
	local r = T.rider(w, P.RIDER, { money = 500000, prepare = o.first and function(env, c) other = blocks(env, c) end or nil })
	if o.last then other = blocks(r.env, r) end
	r.W.db.autoAccept = o.auto ~= false
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return w, d, r, other
end

for _, first in ipairs({ true, false }) do
	for _, auto in ipairs({ true, false }) do
		test(("invite blocked by another addon, loaded %s Wuber, accepting by itself %s: the ride says so"):format(first and "before" or "after", auto and "on" or "off"), function()
			local w, d, r, other = start({ first = first, last = not first, auto = auto })
			ok(r.W.RequestRide(P.key(P.DRIVER)), "asked")
			w:advance(30)
			eq(w:player(P.RIDER).group, nil, "control: not in the group")
			eq(r.W.ride.state, "declined", "control")
			eq(r.W.ride.reason, "invite", "control")
			eq(r.W.ride.otherDeclined, true)
			other.off = true
			w:advance(30)
			ok(r.W.RequestRide(P.key(P.DRIVER)), "asked again")
			eq(r.W.ride.otherDeclined, nil, "a new ride has no mark")
			T.clean(w)
		end)
	end
end

test("invite declined by the rider, half a second after it came: no mark", function()
	local w, _, r = start({ auto = false })
	ok(r.W.RequestRide(P.key(P.DRIVER)), "asked")
	P.wait(w, 30, "invited", function() return r.popups.PARTY_INVITE end)
	w:advance(0.5)
	r.env.DeclineGroup()
	w:advance(15)
	eq(r.W.ride.state, "declined", "control")
	eq(r.W.ride.reason, "invite", "control")
	eq(r.W.ride.otherDeclined, nil)
	T.clean(w)
end)

test("an invite that Wuber turns down leaves no mark", function()
	local w, _, r = start({ auto = false })
	ok(r.W.RequestRide(P.key(P.DRIVER)), "asked")
	P.wait(w, 30, "invited", function() return r.popups.PARTY_INVITE end)
	r.W.Mod("Net.Rides").turnDown(P.key(P.DRIVER))
	eq(r.W.ride.otherDeclined, nil)
	T.clean(w)
end)

test("with nothing in the way the invite is taken, and there is no mark", function()
	local w, _, r = start({})
	ok(r.W.RequestRide(P.key(P.DRIVER)), "asked")
	P.reach(w, r, "ingroup")
	eq(r.W.ride.otherDeclined, nil)
	T.clean(w)
end)
