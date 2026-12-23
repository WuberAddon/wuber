-- The same messages as main: a crew of four Wuber windows (two Warlocks, two clickers) and their riders: a summon the
-- rider's game never showed (V nosummon, FAIL to the crew), both Warlocks at work, WUBER HOUR (the settings' field 17), a
-- crew window that reloads in the middle. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

-- the settings messages (WUBERT CFG) whose field n says v, from a player
local function cfgSaid(w, from, n, v)
	local seen = 0
	for _, e in ipairs(X.sent(w, from, "WUBERT", "CFG")) do if T.fields(e)[n + 2] == v then seen = seen + 1 end end
	return seen
end

X.same("a crew ride with clickers: a summon that never came (FAIL), cast again, a second rider by the second Warlock", function(w)
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } }) -- ("-": whoever clicks casts)
	local cap, second = crew[1], crew[2]
	cap.W.Drive.SetOpt("takeNextRider", true)
	local r1, r2 = P.rider(w, P.RIDER), P.rider(w, P.RIDER2)
	T.settle(w)
	P.knows(w, r1, P.DRIVER)
	P.request(w, r1, P.DRIVER)
	P.reach(w, r1, "ingroup")
	-- the portal is made, and the game never asks the rider
	local summon = w.summon
	w.summon = function() end
	P.cast(w, cap, P.RIDER)
	P.portal(w, crew[3], crew[4])
	w.summon = summon
	P.wait(w, 40, "the crew hears that the summon did not go through", function() return #X.sent(w, P.DRIVER, "WUBERT", "FAIL") > 0 end)
	w:advance(2)
	for _, c in ipairs(crew) do eq(P.rowState(c, P.RIDER), "joined", c.player.name .. ": ready to summon again") end
	P.knows(w, r2, P.DRIVER)
	P.request(w, r2, P.DRIVER)
	w:advance(1)
	ok(w:answerConvert(cap, true), "the game asks to make the full party a raid: yes")
	P.reach(w, r2, "ingroup")
	P.cast(w, cap, P.RIDER)
	P.portal(w, crew[3], crew[4])
	P.cast(w, second, P.RIDER2)
	P.takeSummon(w, r1)
	P.portal(w, crew[3], crew[4])
	P.takeSummon(w, r2)
	P.pay(w, cap, r1, 10000)
	P.pay(w, second, r2, 10000)
	P.stars(w, r1, 5)
	P.stars(w, r2, 5)
	for _, c in ipairs(crew) do ok(P.rowState(c, P.RIDER2) == nil or P.rowState(c, P.RIDER2) == "paid" or P.rowState(c, P.RIDER2) == "done", c.player.name .. ": paid") end
	eq(cap.player.money + second.player.money, 2020000, "both fares were paid, one to each Warlock")
	P.idle(w, 20)
end, "R 2, V, V:nosummon, S:failed, S:paid 2, WUBERT.FAIL, WUBERT.CAST 3, WUBERT.END 3, WUBERT.HELP, WUBERT.CFG, WUBERT.SVC, WUBERT.PAID 2")

X.same("a crew in WUBER HOUR: the settings carry field 17, the rider pays 67s, a crew window reloads during the ride", function(w)
	local hour, minute = 16, 18
	local function clock(env) env.GetGameTime = function() return hour, minute end end
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { price = 10000, wuberHourAuto = true }, prepare = clock })
	local cap = crew[1]
	local r = T.rider(w, P.RIDER, { money = 500000, prepare = clock })
	T.settle(w)
	eq(cfgSaid(w, P.DRIVER, 17, "1"), 0, "16:18: no field 17 yet")
	hour, minute = 16, 21
	P.idle(w, 30)
	ok(cfgSaid(w, P.DRIVER, 17, "1") > 0, "16:21: field 17 says so")
	for _, c in ipairs(crew) do eq(c.W.Drive.WuberHourActive(), true, c.player.name .. " heard it") end
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:reload(crew[2])
	w:advance(10)
	hour, minute = 17, 21 -- (the hour ends during the ride: the price stands)
	P.cast(w, cap, P.RIDER)
	P.portal(w, crew[3], crew[4])
	P.takeSummon(w, r)
	P.pay(w, cap, r, 6700)
	P.stars(w, r, 5)
	eq(r.player.money, 493300, "67s")
	P.idle(w, 20)
	eq(cfgSaid(w, P.DRIVER, 17, "1") > 0 and cap.W.Drive.WuberHourActive(), false, "over at 17:21")
end, "R, A, S:paid, T, WUBERT.CFG 3, WUBERT.CAST, WUBERT.END, WUBERT.PAID", { advanced = true })
