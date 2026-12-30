-- 3.0.0: raid summons. A Warlock's window reloads in the middle of a summon and the summon is gone: that raider is in line again within
-- seconds, in every window, and nobody is sent to a portal that is not there. A summon that still runs is left alone.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local SPOT, LEAD, DRUID, RAA, RBB = "Blackrock Mountain", "Lea Dorn", "Dru Moss", "Raider Ra", "Raider Rb"

local function raid(w)
	w:addBot(LEAD, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRUID, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(T.CAL, { spot = SPOT, class = "WARLOCK", shards = 20 })
	local names = { LEAD, DRUID, T.CAL }
	for i = 1, 6 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = i <= 2 and "Orgrimmar" or SPOT, class = "WARRIOR", acceptsSummon = false })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(DRUID, true)
	T.settle(w)
	local DD = dru.W.Drive
	ok(DD.SetMode("raid"), "raid summons")
	ok(DD.RaidPick(T.CAL, true), "picked")
	w:advance(1)
	ok(cal.W.Drive.AnswerOffer(DRUID, true) ~= false, "Cal says yes")
	w:advance(3)
	ok(DD.SetOpen(true), "started")
	P.idle(w, 20)
	w:groupSay(RAA, "123")
	w:groupSay(RBB, "123")
	w:advance(3)
	P.wait(w, 30, "Cal casts", function()
		if w.rituals and w.rituals[T.CAL] then return true end
		P.press(cal)
		w:advance(0.5)
		return w.rituals and w.rituals[T.CAL]
	end)
	eq(w.rituals[T.CAL].target.name, RAA, "the first in line")
	w:advance(4)
	return dru, cal
end
local function state(c, name) local r = c.W.Drive.raidRows[P.key(name)] return r and r.state end

test("v300 reload in a raid: the summon is gone: the raider is in line again in both windows, and the next click casts", function()
	local w = T.newWorld()
	local dru, cal = raid(w)
	eq(state(dru, RAA), "summoning", "control")
	w.ritual, w.rituals[T.CAL] = nil, nil
	cal = w:reload(cal, { gap = 9 })
	w:advance(20)
	eq(state(dru, RAA), "queued", "the raid's list")
	eq(state(cal, RAA), "queued", "the Warlock's list")
	ok(not dru.W.Drive.Plan().title:find("PORTAL", 1, true), "nobody is sent to a portal: " .. dru.W.Drive.Plan().title)
	P.wait(w, 30, "Cal casts again", function()
		P.press(cal)
		w:advance(0.5)
		return w.rituals and w.rituals[T.CAL]
	end)
	T.clean(w)
end)

test("v300 reload in a raid: the summon still runs: it stays that raider's", function()
	local w = T.newWorld()
	local dru, cal = raid(w)
	cal = w:reload(cal)
	w:advance(20)
	ok(w.rituals[T.CAL], "the portal is up")
	eq(state(dru, RAA), "summoning", "the raid's list")
	eq(state(cal, RAA), "summoning", "the Warlock's list")
	T.clean(w)
end)
