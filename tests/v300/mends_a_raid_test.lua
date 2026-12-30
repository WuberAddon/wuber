-- Raid summons and Close beside the rides that are still going on, and the raid's list over a /reload.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KEY = P.key(P.RIDER)

-- the summon stands on the rider's screen
local function sent()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon is sent", function() return r.player.pendingSummon and P.rowState(d, P.RIDER) == "waiting" end)
	return w, d, r, d.W.Drive
end
local function answer(d, what)
	local dlg = d.env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
	d.env.StaticPopup_Hide("WUBER_CLOSE_RIDERS")
	dlg[what]()
end

test("v300 raid: going over to raid summons with a rider under way asks first, as Close does", function()
	local w, d, _, DR = sent()
	eq(d.W.Driver.SetMode("raid"), false)
	ok(d.popups.WUBER_CLOSE_RIDERS, "the question is up")
	eq(DR.Mode(), "sell")
	eq(DR.IsOpen(), true)
	answer(d, "OnCancel")
	eq(DR.Mode(), "sell", "Cancel: all as it was")
	d.W.Driver.SetMode("raid")
	answer(d, "OnAlt")
	eq(DR.Mode(), "raid", "Yes")
	T.clean(w)
end)

test("v300 raid: with nobody on the list there is no question", function()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	ok(d.W.Driver.SetMode("raid"))
	eq(d.popups.WUBER_CLOSE_RIDERS, nil)
	T.clean(w)
end)

for _, landed in ipairs({ false, true }) do
	test("v300 raid: a rider from before pays " .. (landed and "after the switch" or "and lands after the switch") .. ": counted, and not asked by mail", function()
		local w, d, r, DR = sent()
		if landed then
			P.takeSummon(w, r)
			P.wait(w, 20, "here", function() return P.rowState(d, P.RIDER) == "arrived" end)
		end
		ok(DR.SetMode("raid"))
		w:advance(1)
		if not landed then
			P.takeSummon(w, r)
			w:advance(8)
			eq(P.rowState(d, P.RIDER), "arrived", "seen to land")
		end
		P.pay(w, d, r, 10000, true)
		w:advance(4)
		w:leave(P.RIDER)
		w:advance(20)
		eq(DR.session.copper, 10000)
		eq(DR.LeftUnpaidList()[1], nil)
		eq(DR.MailRecord(P.RIDER), nil)
		eq(DR.BlockEntry(KEY), nil)
		T.clean(w)
	end)
end

test("v300 raid: a raider's trade is still not read", function()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	w:group({ P.DRIVER, P.RIDER })
	local DR = d.W.Drive
	ok(DR.SetMode("raid"))
	ok(DR.SetOpen(true))
	w:openTrade(d.player, r.player)
	w:advance(1)
	eq(DR.trade, nil)
	T.clean(w)
end)

test("v300 close: closed with the summon on their screen: they land, and the fare is due", function()
	local w, d, r, DR = sent()
	ok(DR.SetOpen(false))
	P.takeSummon(w, r)
	w:advance(8)
	eq(P.rowState(d, P.RIDER), "arrived")
	eq(DR.Due(P.row(d, P.RIDER)), 10000)
	P.pay(w, d, r, 10000, true)
	w:advance(3)
	eq(DR.session.copper, 10000)
	T.clean(w)
end)

-- one Warlock runs raid summons alone; Ray has Wuber and asks from far away
local LEA, RAY, RA = "Lea Dorn", "Ray Ash", "Rob Elm"
local function raid()
	local w = T.newWorld()
	local cal = w:addClient(T.CAL, { spot = "Blackrock Mountain", class = "WARLOCK" })
	w:addBot(LEA, { spot = "Blackrock Mountain", class = "WARRIOR" })
	w:addBot(RA, { spot = "Orgrimmar", class = "WARRIOR" })
	local ray = T.rider(w, RAY, { spot = "Orgrimmar" })
	w:group({ T.CAL, LEA, RAY, RA })
	T.settle(w)
	ok(cal.W.Drive.SetMode("raid"))
	ok(cal.W.Drive.SetOpen(true))
	w:advance(20)
	ok(cal.W.Drive.RaidAdd(RA))
	w:advance(2)
	ok(ray.W.Drive.RaidAsk())
	w:advance(4)
	eq(ray.W.Drive.RaidHere().position, 2, "control: second in line")
	return w, cal, ray
end
local function names(c)
	local out = {}
	for _, row in ipairs(c.W.Drive.RaidQueue()) do out[#out + 1] = row.name end
	return table.concat(out, ", ")
end

test("v300 raid list: the only Warlock reloads: the same list in the same order", function()
	local w, cal = raid()
	cal = w:reload(cal)
	w:advance(5)
	eq(names(cal), RA .. ", " .. RAY)
	T.clean(w)
end)

test("v300 raid list: who left the raid meanwhile is not on it, nor is a list older than ten minutes", function()
	local w, cal = raid()
	w:logout(cal)
	w:leave(RA)
	cal = w:addClient(T.CAL, { saved = w.savedOf[T.CAL], spot = "Blackrock Mountain", class = "WARLOCK" })
	w:advance(20)
	eq(names(cal), RAY)
	w:logout(cal)
	w.savedOf[T.CAL].Wuber.chars[P.key(T.CAL)].raidList.at = 1
	cal = w:addClient(T.CAL, { saved = w.savedOf[T.CAL], spot = "Blackrock Mountain", class = "WARLOCK" })
	w:advance(20)
	eq(names(cal), "")
end)

test("v300 raid list: somebody ahead leaves the raid: one place up", function()
	local w, _, ray = raid()
	w:leave(RA)
	w:advance(5)
	eq(ray.W.Drive.RaidHere().position, 1)
	T.clean(w)
end)
