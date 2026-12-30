-- 3.0.0: a /reload while the game does not name everybody yet, or just after a no; opening after a long break; and the order of two
-- messages about one rider in a crew.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KEY = P.key(P.RIDER)

local function landed()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the box", function() return r.player.pendingSummon and P.rowState(d, P.RIDER) == "waiting" end)
	P.takeSummon(w, r)
	P.wait(w, 20, "here", function() return P.rowState(d, P.RIDER) == "arrived" end)
	return w, d, r
end
-- the saved list is read while the game does not tell the rider's name
local function readUnnamed(d)
	local DR, real = d.W.Drive, d.env.UnitName
	DR.Snapshot()
	DR.customers[KEY] = nil
	d.env.UnitName = function(u)
		local n, s = real(u)
		if n and P.key(n .. (s and " " .. s or "")) == KEY then return "Unknown", nil end
		return n, s
	end
	DR.RestoreQueue()
	return function() d.env.UnitName = real d:fire("GROUP_ROSTER_UPDATE") end
end

test("v300 reload: a rider whose name the game does not tell yet keeps their row, with what is owed", function()
	local w, d = landed()
	local named = readUnnamed(d)
	w:advance(2)
	named()
	w:advance(2)
	local c = P.row(d, P.RIDER)
	eq(c and c.state, "arrived")
	eq(c.tries, 1)
	eq(d.W.Drive.Due(c), 10000)
	T.clean(w)
end)

test("v300 reload: who turns out to have left meanwhile is off the list once everybody is named", function()
	local w, d = landed()
	local named = readUnnamed(d)
	w:leave(P.RIDER)
	named()
	w:advance(20)
	eq(P.row(d, P.RIDER), nil)
	T.clean(w)
end)

test("v300 reload: who said no to the summon a moment ago still has their half minute in the group", function()
	local w, d = landed()
	local DR = d.W.Drive
	local c = P.row(d, P.RIDER)
	c.state, c.refused, c.price, c.doneAt = "done", true, 0, d.W.Now and d.env.GetTime() or 0
	ok(DR.JustRefused(c), "control")
	d = w:reload(d)
	w:advance(2)
	DR, c = d.W.Drive, P.row(d, P.RIDER)
	eq(c and c.refused, true, "control: the line of a no")
	eq(DR.JustRefused(c), true)
	w:advance(35)
	c = P.row(d, P.RIDER)
	ok(not c or not DR.JustRefused(c), "and no longer than that")
	T.clean(w)
end)

test("v300 open again after a long break and a pause: who asked before it is not invited out of the blue", function()
	local w = T.newWorld()
	local d = P.driver(w)
	w:addBot("Old Asker", { spot = "Orgrimmar", class = "PRIEST" })
	T.settle(w)
	P.open(w, d)
	local DR = d.W.Drive
	DR.opts().autoInvite = true
	DR.SetPaused(true)
	local c = DR.Create("Old Asker", "queued", "whisper")
	DR.SetOpen(false)
	c = DR.customers["old asker"] or c
	DR.customers["old asker"] = c
	c.state, c.at = "queued", d.env.GetTime() - DR.QUEUE_TTL - 60
	local invited = {}
	local real = d.env.C_PartyInfo.InviteUnit
	d.env.C_PartyInfo.InviteUnit = function(n, ...) invited[#invited + 1] = tostring(n) return real(n, ...) end
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	eq(DR.IsPaused(), false, "control: the pause from before is over")
	eq(table.concat(invited, ","), "")
	eq(DR.customers["old asker"], nil, "their turn is over")
	T.clean(w)
end)

test("v300 crew: 'greeted' is heard before the cast that follows it, also behind a long line of messages", function()
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, P.THIRD }, {})
	P.idle(w, 10)
	local DA, DB = cs[1].W.Drive, cs[2].W.Drive
	local heard, apply = {}, DA.Apply
	DA.Apply = function(kind, ...) if kind == "GR" or kind == "CAST" then heard[#heard + 1] = kind end return apply(kind, ...) end
	for i = 1, 25 do DB.Send("FAIL", "Nobody " .. string.char(96 + i)) end
	DB.Send("GR", P.RIDER)
	DB.Send("CAST", P.RIDER)
	w:advance(40)
	eq(table.concat(heard, " "), "GR CAST")
	T.clean(w)
end)
