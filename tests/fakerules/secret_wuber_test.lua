-- #233 Wuber under the client's secret rule: every function the client documents as returning a secret
-- (tests/fixtures/secret-api.lua) answers one, and the ordinary driver and rider flows raise no error and break
-- no rule. The API sweep of 26 Nov 2026 judged Wuber safe by reading; this runs it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function errors(w)
	local e = {}
	for _, x in ipairs(w.errors) do e[#e + 1] = tostring(x):sub(1, 300) end
	return table.concat(e, " | ")
end

test("#233 every flagged function answers a secret: a driver goes online and opens Drive, Ride and Settings, no error", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	d:secret("*")
	T.settle(w)
	local W = d.W
	W.Driver.SetOnline(true) w:advance(3)
	W.UI.Toggle(true) w:advance(1)
	for _, tab in ipairs({ "Drive", "Ride" }) do W.UI.SelectTab(tab) w:advance(1.5) end
	W.UI.OpenSettings() w:advance(1.5)
	eq(#w.errors, 0, "no error: " .. errors(w))
	eq(#w.violations, 0, "no broken rule: " .. table.concat(w.violations, "; "))
	T.clean(w)
end)

test("#233 every flagged function answers a secret: a rider asks a driver for a ride in a group, no error", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	d:secret("*") r:secret("*")
	T.settle(w)
	d.W.Driver.SetOnline(true) w:advance(3)
	r.W.UI.Toggle(true) w:advance(2)
	w:enterCombat(d) w:advance(1) w:leaveCombat(d) w:advance(1)
	eq(#w.errors, 0, "no error: " .. errors(w))
	eq(#w.violations, 0, "no broken rule: " .. table.concat(w.violations, "; "))
	T.clean(w)
end)

-- (3.0.0) The client may keep a text secret and still call it a string: comparing it is an error there. Here such a text is a plain one
-- that issecretvalue calls secret, so a comparison before the question shows by what it does.
local function hidden(c, text)
	local real = c.env.issecretvalue
	c.env.issecretvalue = function(v) return rawequal(v, text) or real(v) end
	return function() c.env.issecretvalue = real end
end

test("secret texts: the game's line \"removed from the group\", kept secret as in every dungeon, ends no ride; said openly it does", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.ride = { id = "abcdef", driver = d.player.name, driverKey = d.W.myKey, dest = "Undercity", price = 10000, state = "portal", summonUp = true,
		at = r.env.GetTime() }
	local line = r.env.ERR_UNINVITE_YOU
	eq(type(line), "string", "control: the game's line")
	local back = hidden(r, line)
	r:fire("CHAT_MSG_SYSTEM", line)
	eq(r.W.ride.removed, nil, "secret: not read")
	eq(r.W.ride.state, "portal")
	back()
	r:fire("CHAT_MSG_SYSTEM", line)
	eq(r.W.ride.removed, true, "said openly: removed")
	eq(#w.errors, 0, "no error: " .. errors(w))
end)

test("secret texts: whose buffs changed, kept secret as in a fight, is not taken for me", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BOB, { spot = "Orgrimmar" })
	T.settle(w)
	local Mage, looked = r.W.Mod("Eats.Mage"), 0
	local real = Mage.eatingNow
	Mage.eatingNow = function(...) looked = looked + 1 return real(...) end
	local back = hidden(r, "player")
	r:fire("UNIT_AURA", "player")
	eq(looked, 0, "secret: not read")
	back()
	looked = 0
	r:fire("UNIT_AURA", "player")
	ok(looked > 0, "control: said openly it is me")
	eq(#w.errors, 0, "no error: " .. errors(w))
	T.clean(w)
end)
