-- 3.0.0: a crew is one driver on the riders' lists. In the windows of its other Warlocks "Riders can't see you" was up for as long as
-- the crew was open, though riders saw the crew and came. It stands there only when it is true for all of them.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ANA, BEA, CEE = P.DRIVER, P.THIRD, "Cee Lock"
local RED = "Riders can't see you"

local function crew(o)
	o = o or {}
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { ANA, BEA, CEE }, {}, { before = function(all) if o.raid then all[1].env.C_PartyInfo.ConvertToRaid() end end })
	return w, cs
end
local function reach(c) return c.W.Driver.ReachState(c.W.Now()) end
local function mini(c) local d = c.W.Mod("UI.Driver.Mini").Data(nil, {}) return d.note and d.note.title end
local function alarm(c) return mini(c) == RED or c:findText(RED)[1] ~= nil end

test("crew seen: for a quarter of an hour no window of an open crew says that riders can't see it, in a party and in a raid", function()
	for _, raid in ipairs({ false, true }) do
		local w, cs = crew({ raid = raid })
		cs[2].W.UI.Show("drive")
		for _ = 1, 30 do
			for _, c in ipairs(cs) do
				ok(c.W.Drive.IsOpen(), c.player.name .. " is open")
				ok(not alarm(c), c.player.name .. (raid and " in a raid" or "") .. " after " .. math.floor(w.time) .. " s: " .. RED)
			end
			P.idle(w, 30)
		end
		ok(reach(cs[1]), "the window that riders see says how it stands") eq(reach(cs[2]), nil, "the others say nothing of it") eq(reach(cs[3]), nil)
		eq(cs[1].W.Drive.SeenThrough(), nil) eq((cs[2].W.Drive.SeenThrough()), P.key(ANA))
		ok(cs[2]:findText("YOU ARE OPEN", { plain = true })[1], "Bea's page says that she is open")
		T.clean(w)
	end
end)

test("crew seen: a rider lists the crew once, books it, and a crew mate summons them", function()
	local w, cs = crew()
	local r = P.rider(w)
	P.knows(w, r, ANA)
	eq(r.W.drivers[P.key(BEA)], nil, "one row for the crew") eq(r.W.drivers[P.key(CEE)], nil)
	P.request(w, r, ANA)
	P.reach(w, r, "ingroup")
	P.wait(w, 20, "Bea's window has the rider", function() return P.rowState(cs[2], P.RIDER) == "joined" end)
	ok(not alarm(cs[2]) and not alarm(cs[3]), "no alarm with a rider there")
	P.cast(w, cs[2], P.RIDER)
	P.portal(w, ANA, CEE)
	P.takeSummon(w, r)
	P.wait(w, 20, "landed", function() return P.rowState(cs[1], P.RIDER) == "arrived" end)
	T.clean(w)
end)

test("crew seen: a crew mate is told when riders see nobody of the crew", function()
	local function says(what, c, want) eq(reach(c) and reach(c).line, want, what) end
	local function peek(fn) local w, cs = crew() w:advance(100) fn(w, cs) T.clean(w) end
	peek(function(w, cs) -- the window that riders see went offline
		local unit = cs[2].W.Drive.units[P.key(ANA)]
		local was = cs[2].env.UnitIsConnected
		cs[2].env.UnitIsConnected = function(u) if u == unit then return false end return was(u) end
		says("Ana is offline", cs[2], RED)
		cs[2].env.UnitIsConnected = was
		says("Ana is back", cs[2], nil)
	end)
	peek(function(w, cs) -- too few to click: the same reason as in the captain's window
		for _, c in ipairs(cs) do c.W.Drive.CrewStops = function() return true end end
		says("too few clickers", cs[2], RED)
		ok(reach(cs[2]).todo:find("crew isn't complete", 1, true), reach(cs[2]).todo)
	end)
	peek(function(w, cs) -- a window that never spoke: a minute and a half of patience, as after a /reload, then the word
		cs[2].W.Drive.peers[P.key(ANA)] = nil
		cs[2].W.Driver.ReachReset(cs[2].W.Now() - 20)
		says("not heard yet", cs[2], nil)
		cs[2].W.Driver.ReachReset(cs[2].W.Now() - 95)
		says("never heard", cs[2], RED)
	end)
	peek(function(w, cs) -- not in one group: nobody's window stands for Bea's
		cs[2].W.InGroup = function() return false end
		says("alone", cs[2], RED)
	end)
end)

test("crew seen: a /reload of a crew mate's window brings no alarm either", function()
	local w, cs = crew()
	w:advance(60)
	local bea = w:reload(cs[2])
	for i = 1, 60 do
		w:advance(1)
		ok(not alarm(bea), RED .. ", " .. i .. " s after the /reload")
	end
	T.clean(w)
end)
