-- The big button summons whoever can be summoned now, before anything else, whatever an older Wuber saved: trades, thanks, reminders and
-- removals go along in the same click, wait for the own portal, or come when nobody can be summoned. No gold is lost by it.
-- (Played press by press: tests/lib/next_first.lua.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local N = dofile(T.dir .. "/lib/next_first.lua")(T)
local Old = dofile(T.dir .. "/lib/old_ways.lua")
local DAN, EVE, FAY = N.RIDERS[1], N.RIDERS[2], N.RIDERS[3]
local FIVE = #N.RIDERS

-- no press missed a rider who could go, nobody was cast on twice, no cast ran into another, and (paid) every fare came once
local function kept(s, paid)
	local seen = "\n" .. N.sum(s) .. "\n" .. N.tell(s)
	eq(#s.casts, FIVE, "everybody got a summon" .. seen)
	eq(s.wasted, 0, "a press did something else though somebody could be summoned" .. seen)
	eq(s.twice, nil, "one summon each" .. seen)
	eq(s.w.failedCasts or 0, 0, "no cast over a running one" .. seen)
	for name, copper in pairs(s.paid) do
		eq(copper, paid and N.FARE or 0, name .. " paid" .. seen)
		eq(s.owes[name], paid and 0 or N.FARE, name .. " owes" .. seen)
	end
	for i, gap in ipairs(s.gaps) do ok(gap <= 2.4, ("%.1f s between cast %d and the next"):format(gap, i) .. seen) end
	T.clean(s.w)
end

local WINDOWS = {
	{ "a new driver", {} },
	{ "an old saved off", { saved = { takeNextRider = false } } },
	{ "\"One at a time\" chosen in an older Wuber", { saved = { oneAtATime = true } } },
	{ "a crew Warlock, the captain has an older Wuber with it off", { captain = "off" } },
	{ "a crew Warlock who does not know the captain's setting", { captain = "unheard" } },
}
local RIDERS = {
	{ "they pay in the trade Wuber opens", { pay = "opened" } },
	{ "they open the trade themselves", { pay = "self" } },
	{ "they are slow to accept the trade", { pay = "self", sure = 15, click = 5 } },
}
for _, a in ipairs(WINDOWS) do
	for _, b in ipairs(RIDERS) do
		test("next first: five riders, " .. a[1] .. ", " .. b[1] .. ": every free moment is the next summon", function()
			local o = {}
			for _, x in ipairs({ a[2], b[2] }) do for k, v in pairs(x) do o[k] = v end end
			kept(N.play(o), true)
		end)
	end
end

for _, mode in ipairs({ "box", "off" }) do
	test("next first: five riders, whispers \"" .. mode .. "\", an old saved off: every free moment is the next summon", function()
		kept(N.play({ pay = "self", set = { whisperMode = mode }, saved = { takeNextRider = false } }), true)
	end)
end

test("next first: nobody pays: all five are summoned, all five stay listed with their fare, and the button says who owes", function()
	local said
	local s = N.play({ pay = "never", saved = { takeNextRider = false }, each = function(s)
		local e = s.log[#s.log]
		if e.did == "cast Hal" then said = e.sub end
	end })
	kept(s, false)
	ok(said:find("Dan owes 1g (+", 1, true), "the owed gold stays in sight: " .. said)
	for _, name in ipairs(N.RIDERS) do eq(N.row(s, name).state, "arrived", name) end
	eq(s.w:player(DAN).group ~= nil, true, "nobody who owes is taken out")
	-- who leaves without paying is noticed
	eq(s.DR.BlockEntry(N.key(DAN)), nil)
	s.w:leave(DAN, "left")
	s.w:advance(s.DR.OWING_GRACE + 2)
	ok(s.DR.BlockEntry(N.key(DAN)), "blocked, as ever")
	T.clean(s.w)
end)

test("next first: a full group: who has paid makes room and only they, and that is the step only while nobody can be summoned", function()
	local s = N.play({ pay = "opened", invite = true, set = { maxGroup = 5 }, saved = { takeNextRider = false } })
	eq(#s.casts, FIVE, N.tell(s)) eq(s.wasted, 0, N.tell(s))
	local kicks = 0
	for _, e in ipairs(s.log) do
		if e.did:find("kick", 1, true) then kicks = kicks + 1 ok(not e.ready or e.own, "a removal instead of a summon\n" .. N.tell(s)) end
	end
	ok(kicks >= 3, "room was made\n" .. N.tell(s))
	for _, name in ipairs(N.RIDERS) do eq(s.paid[name], N.FARE, name) end
	T.clean(s.w)
	-- nobody pays: nobody is taken out for the next one
	s = N.play({ pay = "never", invite = true, limit = 60, set = { maxGroup = 5 }, saved = { takeNextRider = false } })
	eq(#s.casts, 2, "two seats") for _, e in ipairs(s.log) do ok(not e.did:find("kick", 1, true), e.did) end
	T.clean(s.w)
end)

test("next first: a rider whose summon waits is never cast on again meanwhile; the others go on", function()
	local s = N.play({ pay = "opened", slow = { [EVE] = false }, limit = 80, saved = { takeNextRider = false } })
	eq(#s.casts, FIVE, N.tell(s)) eq(s.twice, nil) eq(s.wasted, 0, N.tell(s))
	eq(N.row(s, EVE).state, "waiting") eq(s.w.failedCasts or 0, 0)
	T.clean(s.w)
end)

-- One window with all riders in the group; press until Dan's summon is out and he has landed
local function landed(o)
	local s = N.setup(o)
	local w, DR = s.w, s.DR
	s.log, s.summoned, s.t0 = {}, {}, w.time
	w.after = nil -- (the fake game's own short cast)
	eq(N.press(s).did, "cast Dan")
	s.summoned[DAN] = true
	w:advance(2)
	w:clickPortal(N.TWO) w:clickPortal(N.THREE)
	s.me:fire("BAG_UPDATE_DELAYED")
	w:advance(0.2)
	w:answerSummon(DAN, true)
	for _ = 1, 40 do if N.row(s, DAN).state == "arrived" then break end w:advance(0.25) end
	eq(N.row(s, DAN).state, "arrived")
	return s, w, DR
end
local function gold(s, w)
	for _ = 1, 40 do if w:player(DAN).trade then break end w:advance(0.25) end
	w:tradeMoney(w:player(DAN), N.FARE)
	w:advance(0.1)
	ok(s.DR.trade and s.DR.trade.ready, "the fare is in the window")
end

test("next first: the right gold is in the window for a minute: the summon first, the trade by the next press while the portal is up", function()
	local s, w, DR = landed({ riders = 3, saved = { takeNextRider = false } })
	gold(s, w)
	w:advance(60)
	local p = DR.Plan()
	eq(p.title, "Summon Eve") ok(p.sub:find("Dan offers 1g", 1, true), p.sub) eq(p.acceptTrade, DR.trade, "the sound of the right amount")
	eq(N.press(s).did, "cast Eve")
	w:advance(0.2)
	eq(DR.Plan().title, "Accept 1g from Dan")
	eq(N.press(s).did, "trade")
	eq(w.rituals[N.ME] ~= nil, true, "the cast goes on")
	w:tradeAccept(w:player(DAN))
	w:advance(1)
	eq(N.row(s, DAN).paid, N.FARE) eq(DR.Due(N.row(s, DAN)), 0)
	T.clean(w)
end)

test("next first: the game did not take the click on a trade during the cast: that gold goes first after it, once", function()
	local s, w, DR = landed({ riders = 3 })
	gold(s, w)
	eq(N.press(s).did, "cast Eve")
	w:advance(0.2)
	local take = w.tradeAccept
	w.tradeAccept = function() end -- stub: a game that takes no trade click while somebody casts
	eq(N.press(s).did, "trade")
	w:advance(2)
	eq(DR.trade.mine, 0)
	w:clickPortal(N.TWO) w:clickPortal(N.THREE)
	s.me:fire("BAG_UPDATE_DELAYED")
	w:advance(0.7)
	w.tradeAccept = take
	eq(DR.Plan().title, "Accept 1g from Dan", "the gold is not left behind")
	eq(N.press(s).did, "trade")
	w:advance(0.2)
	eq(DR.trade.mine, 1)
	eq(DR.Plan().title, "Summon Fay", "and the button goes on")
	w:tradeAccept(w:player(DAN))
	w:advance(1)
	eq(N.row(s, DAN).paid, N.FARE)
	T.clean(w)
end)

test("next first: too little gold in the window is never accepted for a summon's sake", function()
	local s, w, DR = landed({ riders = 3, saved = { takeNextRider = false } })
	for _ = 1, 40 do if w:player(DAN).trade then break end w:advance(0.25) end
	w:tradeMoney(w:player(DAN), N.FARE / 2)
	w:advance(0.1)
	eq(N.press(s).did, "cast Eve")
	w:advance(0.2)
	eq(DR.Plan().acceptTrade, nil) ok(DR.Plan().type ~= "click")
	eq(DR.Due(N.row(s, DAN)), N.FARE)
	T.clean(w)
end)

test("next first: a greeting with no room beside the cast goes while the portal is up, once", function()
	local s = N.setup({ riders = 2 })
	local w, DR = s.w, s.DR
	s.log, s.summoned, s.t0 = {}, {}, w.time
	local long, text = ("Welcome aboard, the ride is 1g. "):rep(7), DR.Text
	DR.Text = function(kind, c) if kind == "greet" then return long end return text(kind, c) end -- stub: the driver's own long words
	eq(N.press(s).did, "cast Dan")
	w:advance(0.3)
	local p = DR.Plan()
	eq(p.title, "Summoning Dan") ok(p.sub:find("also Greet Dan", 1, true), p.sub)
	eq(N.press(s).did, "greet Dan")
	w:advance(0.3)
	eq(#w:whispersTo(DAN, "macro"), 1) eq(DR.Plan().type, nil, "once")
	T.clean(w)
end)

test("next first: whispers for others wait for the portal; with no mana for the summon they go at once", function()
	local s, w, DR = landed({ riders = 3, set = { autoTrade = false } })
	local pending, text = DR.Pending, DR.Text
	local gus = { name = "Gus Hall", key = "gus hall", state = "invited" }
	DR.Pending = function() return { { c = gus, kind = "offer" } } end -- stub: one whisper is due
	DR.Text = function(kind, c) if kind == "offer" then return ("words "):rep(30) end return text(kind, c) end -- stub: a long one
	local p = DR.Plan()
	eq(p.title, "Summon Eve") ok(not p.macrotext:find("words", 1, true), p.macrotext) ok(p.greets, "with its own greeting")
	local real = DR.SummonTrouble
	for _, kind in ipairs({ "mana", "cooldown" }) do
		DR.SummonTrouble = function() return kind end -- stub: what the game says stands in the way
		p = DR.Plan()
		eq(p.summon, nil, kind) ok(p.macrotext:find("words", 1, true), kind .. ": " .. p.macrotext)
	end
	DR.SummonTrouble = real
	eq(N.press(s).did, "cast Eve")
	w:advance(0.2)
	ok(DR.Plan().macrotext:find("words", 1, true), "while the portal opens")
	DR.Pending, DR.Text = pending, text
	T.clean(w)
end)

-- Two Warlock windows, one rider whose summon is out. The first Warlock cast it; the second one heard all of it, not its end, or
-- none of it (then the game shows the box at the rider). It also has something else to do, or not. Both press for a minute.
local A, B = "Ana Smith", "Bea Jones"
local function summonOut(o)
	local w = T.H.NewWorld({ incomingSummon = o.box })
	w.helperEvents = false
	local win = {}
	for _, me in ipairs({ A, B }) do
		local crew = { { name = me == A and B or A, role = "lock", app = true }, { name = "Bob Helper", role = "helper" }, { name = "Cam Helper", role = "helper" } }
		win[me] = w:addClient(me, { spot = N.SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [N.key(me)] = { crew = crew,
			captain = me == A and "" or A, wizard = true, price = N.FARE, caster = me == A and o.caster or nil } } } } })
	end
	for _, n in ipairs({ "Bob Helper", "Cam Helper" }) do w:addBot(n, { spot = N.SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = N.FAR, class = "ROGUE", money = 500000, acceptsSummon = false }) end
	w:group({ A, B, "Bob Helper", "Cam Helper", DAN, EVE })
	w:player(A).group.raid = true w:rosterChanged(w:player(A).group)
	w:advance(1)
	local a, b = win[A], win[B]
	a.W.Drive.SetPrice(N.FARE)
	if not o.on then Old.switch(a, false) end
	a.W.Drive.SetOpen(true)
	w:advance(4)
	local function press(c) return c:clickOn(c.env.WuberDriveButton) end
	local function summon(name)
		a.W.Drive.Do("ADD", name)
		w:advance(3)
		a.W.Drive.customers[N.key(name)].priority = true
		for _ = 1, 20 do
			press(a)
			if w.rituals and w.rituals[A] then break end
			w:advance(1)
		end
		eq(w.rituals[A].target.name, name)
		w:advance(2)
		w:clickPortal("Bob Helper") w:clickPortal("Cam Helper")
		a:fire("BAG_UPDATE_DELAYED")
	end
	if o.trade then -- (a rider who landed has the right gold in the second Warlock's trade window)
		summon(EVE)
		w:advance(0.5)
		w:answerSummon(EVE, true)
		w:advance(8)
		for _, c in ipairs({ a, b }) do w:tradeCancel(c.player) end
		w:advance(0.5)
		w:openTrade(w:player(EVE), b.player)
		w:tradeMoney(w:player(EVE), N.FARE)
		w:advance(0.2)
		ok(b.W.Drive.trade and b.W.Drive.trade.ready, "the fare is in the window")
	end
	local apply = b.W.Drive.Apply
	b.W.Drive.Apply = function(kind, from, ...) -- stub: what this window does not hear of the first Warlock's summon
		if from == N.key(A) and o.lost:find(kind, 1, true) then return end
		return apply(kind, from, ...)
	end
	summon(DAN)
	w:advance(1)
	local casts = w.casts
	for _ = 1, 24 do
		press(b) press(a)
		eq(w.casts, casts, "a second cast on a rider whose summon is out: " .. b.W.Drive.Plan().title)
		w:advance(1.5)
	end
	T.clean(w)
end
for _, lost in ipairs({ { "all of it", "" }, { "not its end", "END" }, { "none of it, the game shows the box", "CAST END CU", box = true } }) do
	for _, caster in ipairs({ { "the first one summons" }, { "whoever clicks", "-" } }) do
		test("next first: two Warlocks, a rider's summon is out, the other one heard " .. lost[1] .. "; " .. caster[1] .. ": no second cast", function()
			for _, on in ipairs({ true, false }) do
				for _, trade in ipairs({ true, false }) do summonOut({ on = on, trade = trade, caster = caster[2], lost = lost[2], box = lost.box }) end
			end
		end)
	end
end

test("next first: a wrong invite is undone before the next summon", function()
	local s = N.setup({ riders = 3, saved = { takeNextRider = false } })
	N.row(s, FAY).oops = true
	local p = s.DR.Plan()
	eq(p.title, "Oops: remove Fay") eq(p.summon, nil)
	T.clean(s.w)
end)

test("next first: an old saved off: the next rider is on the button the moment the shard is gone; no shard gone, the same rider again", function()
	for _, done in ipairs({ true, false }) do
		local s = N.setup({ riders = 2, saved = { takeNextRider = false } })
		local w, DR = s.w, s.DR
		s.log, s.summoned, s.t0, w.after = {}, {}, w.time, nil
		eq(N.press(s).did, "cast Dan")
		w:advance(2)
		w:clickPortal(N.TWO)
		eq(DR.Plan().title, "Summoning Dan", "one click makes no summon")
		if done then
			w:clickPortal(N.THREE)
			eq(DR.Plan().title, "Summon Eve")
		else
			w:cancelRitual(N.ME)
			s.me:fire("BAG_UPDATE_DELAYED")
			eq(DR.Plan().title, "Summoning Dan", "nothing is known yet")
			w:advance(1.2)
			eq(DR.Plan().title, "Summon Dan", "Dan got none")
		end
		T.clean(w)
	end
end)

test("next first: riders always book ahead; only a driver with an older Wuber who has it off is busy with one", function()
	for _, o in ipairs({ {}, { saved = { takeNextRider = false } }, { saved = { oneAtATime = true } }, { captain = "off" } }) do
		o.riders, o.set = 1, { maxGroup = 10 }
		local s = N.setup(o)
		local b = s.lead.W.Drive.NetBeacon()
		eq(b.state, o.captain and "busy" or "open") eq(b.ahead, not o.captain and 1 or nil)
		T.clean(s.w)
	end
end)

-- Riders who whisper: "One at a time" once left the four others outside the group until the one before them had paid.
test("next first: five riders by whisper, whatever group size an older Wuber saved: every free moment is the next summon", function()
	for _, saved in ipairs({ { maxGroup = 0 }, { oneAtATime = true, maxGroup = 0 }, { oneAtATime = true, takeNextRider = false, maxGroup = 5 } }) do
		kept(N.play({ pay = "opened", invite = true, saved = saved }), true)
	end
	kept(N.play({ pay = "self", invite = true, saved = { oneAtATime = true }, sure = 15, click = 5 }), true)
end)

-- The owed gold on the real button, in every language, floating and docked: a long name, more riders who owe; nothing cut.
-- (measured as in tests/drive270/why_click_test.lua: the shipped fonts' metrics at 1920x1080, the languages' own stretch)
test("next first: the line that says who owes fits the button in every language", function()
	local H, bad = T.H, {}
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local Known = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	local okT, err = pcall(function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, 1080 / 768, "round", "round"
		for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
			TL.STRETCH = Known.STRETCH[loc] and (1 + Known.STRETCH[loc] / 100) or 1
			if loc ~= "enUS" then TL.LF.installCaseModel() end
			local w = T.newWorld()
			w:setLocale(loc)
			local d = T.driver(w, T.ANITA, { spot = N.SPOT, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 })
			w:advance(15)
			local W, DR = d.W, d.W.Drive
			local L, b = W.L, d.env.WuberDriveButton
			local owes = "Bartholomewz " .. W.Lf("owes %s", W.Money(125000)) .. " (+3)"
			local function look(where)
				for _, head in ipairs({ L["your crew clicks the portal"], L["click: tells the price, targets and casts"], L["click: targets and casts"] }) do
					local real = DR.Plan
					DR.Plan = function() return { marks = {}, color = "go", title = W.Lf("Summon %s", "Bartholomewz"), sub = head .. " · " .. owes } end -- stub: the words alone
					DR.Button.Refresh()
					DR.Plan = real
					if b.sub:IsTruncated() then bad[#bad + 1] = loc .. " " .. where .. ": cut: " .. head .. " · " .. owes end
				end
			end
			look("floating")
			T.openDrive(d)
			look("docked")
			T.clean(w)
		end
	end)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not okT then error(err, 0) end
	eq(#bad, 0, "\n" .. table.concat(bad, "\n"))
end)
