-- 3.0.3: after Stop the big button goes on with the riders who are still owed a ride: in the group, or paid and kept by the Stop. It
-- greets, summons, waits, takes the trade, thanks and removes, as while open. It invites, advertises and answers nobody new, it opens
-- nothing while they are there, and every other window hears "closed" the whole time. With nobody left it says "Closed" and opens again.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local HERE, FAR = "Orgrimmar", "Thunder Bluff"
local ANA, BEA, DEE, EVA = "Ana Smith", "Bea Jones", "Dee Ward", "Eva Ford"
local GUS, HAL, IVY, NED = "Gus Grouped", "Hal Grouped", "Ivy Grouped", "Ned Newer"
local FARE = 16000

local function k(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[k(name)] end
local function state(c, name) return row(c, name) and row(c, name).state end
local function button(c) return c.env.WuberDriveButton end
local function title(c) return button(c).title:GetText() or "" end
local function sub(c) return button(c).sub:GetText() or "" end
local function press(c) c:clickOn(button(c)) c.world:advance(2) end
local function has(text, part) return tostring(text):find(part, 1, true) ~= nil end
local function addonSaid(w, from, kinds, since)
	local n = 0
	for i = since + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and kinds[e.text:match("^%w+") or ""] then n = n + 1 end
	end
	return n
end

-- A captain with two people who click (bots, or their own windows), open, and riders in the group who asked by whisper
local function scene(o)
	o = o or {}
	local s = { w = H.NewWorld({}), riders = o.riders or { GUS }, cl = {} }
	local w = s.w
	local class = { [ANA] = "WARLOCK", [BEA] = o.second and "WARLOCK" or "PRIEST", [DEE] = "PRIEST", [EVA] = "MAGE" }
	local crew = o.second and { ANA, BEA, DEE, EVA } or { ANA, BEA, DEE }
	for _, n in ipairs(crew) do
		if n == ANA or o.windows then
			local mates = {}
			for _, m in ipairs(crew) do
				if m ~= n then mates[#mates + 1] = { name = m, role = class[m] == "WARLOCK" and "lock" or "helper", app = o.windows or nil } end
			end
			s.cl[n] = w:addClient(n, { spot = HERE, class = class[n], shards = class[n] == "WARLOCK" and 10 or 0, saved = { Wuber = { chars = { [k(n)] = {
				crew = mates, captain = n == ANA and "" or ANA, wizard = true, price = FARE } } } } })
		else
			w:addBot(n, { spot = HERE, class = class[n] })
		end
	end
	s.a, s.DR, s.clickers = s.cl[ANA], s.cl[ANA].W.Drive, o.second and { DEE, EVA } or { BEA, DEE }
	for _, n in ipairs({ GUS, HAL, NED }) do w:addBot(n, { spot = FAR, class = "ROGUE", acceptsInvites = true, money = 900000 }) end
	if o.app then s.ivy = w:addClient(IVY, { spot = FAR, class = "ROGUE", money = 900000 }) end
	w:group(crew)
	w:advance(20)
	for _, c in pairs(s.cl) do local op = c.W.Drive.opts() op.autoInvite, op.kickNow, op.maxGroup = true, true, 10 end
	if o.noRiders then return s end
	ok(s.DR.SetOpen(true), "control: open")
	w:advance(4)
	for _, n in ipairs(s.riders) do
		if n == IVY then
			s.ivy.W.db.autoAccept = true
			ok(s.ivy.W.RequestRide(k(ANA)), "control: booked")
		else w:botWhisper(n, s.a, "summon pls") end
		w:advance(8)
		if s.w:player(n).pendingInvite and s.w:player(n).pendingInvite.convert then w:answerConvert(s.a, true) w:advance(3) end
		if not w:player(n).group then w:join(s.a.player, w:player(n)) w:advance(3) end
		eq(state(s.a, n), "joined", "control: in the group: " .. n)
	end
	s.from, s.said = #w.invites, #w.addonLog
	return s
end
local function stop(s, c)
	eq((c or s.a).W.Driver.SetOnline(false), true, "Stop")
	eq((c or s.a).W.Drive.IsOpen(), false, "closed at the click")
	s.w:advance(2)
end
-- The rider's part of a ride: the clickers click, the rider takes the summon and pays in a trade with who summoned them
local function rides(s, name, caster)
	local w = s.w
	caster = caster or s.a
	ok(w.rituals and w.rituals[caster.player.name], "a summon runs for " .. name)
	eq(w.rituals[caster.player.name].target.name, name, "and it is theirs")
	for _, n in ipairs(s.clickers) do w:clickPortal(n) end
	w:advance(4)
	if w:player(name).pendingSummon then w:answerSummon(name, true) end
	w:advance(8)
	ok(state(caster, name) == "arrived" or (row(caster, name) or {}).paid == FARE, name .. " landed: " .. tostring(state(caster, name)))
end
-- the rider puts the fare into a trade and accepts; the driver has not
local function offers(s, name, to)
	local w = s.w
	if not to.player.trade then ok(w:openTrade(w:player(name), to.player), "a trade") w:advance(1) end
	w:tradeMoney(w:player(name), to.W.Drive.Due(row(to, name))) w:advance(0.5)
	w:tradeAccept(w:player(name)) w:advance(1)
end
local function pays(s, name, to)
	local w = s.w
	to = to or s.a
	offers(s, name, to)
	w:tradeAccept(to.player)
	w:advance(3)
	eq(row(to, name) and row(to, name).paid or FARE, FARE, "the gold counts")
end
local function never(s, tag)
	eq(s.DR.IsOpen(), false, tag .. ": still closed")
	eq(#s.w.invites, s.from, tag .. ": nobody is invited")
end

-- The owner's case. One press after the other on whatever the button shows: it must never open, and all three are summoned and paid
test("stop serves 303: three riders in the group at the Stop are all served by the big button, and it never opens", function()
	local s = scene({ riders = { GUS, HAL, IVY }, app = true })
	stop(s)
	local w, seen = s.w, {}
	eq(title(s.a), "Summon " .. s.a.W.ShowName(GUS, "rider"), "the first of them, not Closed")
	local took = 0
	for _ = 1, 30 do
		if s.DR.button.plan.turnOn then break end -- (a rider's own Wuber leaves the group once they have paid: thanked all the same)
		never(s, "on the way")
		if has(title(s.a), "Accept") then took = took + 1 end
		press(s.a)
		local r = w.rituals and w.rituals[ANA]
		if r and seen[#seen] ~= r.target.name then
			seen[#seen + 1] = r.target.name
			-- (the last rider's gold waits for this cast, as while open)
			if has(title(s.a), "Accept") then took = took + 1 press(s.a) end
			rides(s, r.target.name)
			offers(s, r.target.name, s.a)
		end
	end
	eq(took, 3, "and every trade was taken by the button")
	eq(table.concat(seen, ","), table.concat({ GUS, HAL, IVY }, ","), "each once, in their order")
	never(s, "at the end")
	for _, n in ipairs({ GUS, HAL, IVY }) do
		ok(state(s.a, n) == nil or state(s.a, n) == "done", n .. ": the ride is over")
		eq(w:player(n).group, nil, n .. " is out of the group")
	end
	for _, n in ipairs({ GUS, HAL, IVY }) do
		local greet, thanks = 0, 0
		for _, e in ipairs(w:whispersTo(n)) do if has(e.text, "1g 60s") then greet = greet + 1 else thanks = thanks + 1 end end
		eq(greet, 1, n .. ": told the price once") ok(thanks >= 1, n .. ": and thanked")
	end
	w:advance(3)
	eq(title(s.a), "Closed", "nobody is left")
	eq(sub(s.a), "Click here to start taking riders", "and the click opens")
	press(s.a)
	eq(s.DR.IsOpen(), true, "as ever")
	T.clean(w)
end)

test("stop serves 303: a rider who asks while the rest is served is refused, and other Wubers see no driver", function()
	local s = scene({ app = true })
	local w = s.w
	stop(s)
	w:advance(3)
	eq(s.ivy.W.drivers[k(ANA)], nil, "off the list of a rider at once")
	press(s.a)
	ok(w.rituals and w.rituals[ANA], "control: a summon is running")
	w:botWhisper(NED, s.a, "summon pls")
	w:advance(3)
	eq(state(s.a, NED), nil, "a whisper makes no rider")
	-- (the rider's window had the driver on its list a moment longer than it should)
	w:inject(IVY, "Q~1~r303~" .. FARE, "WHISPER", s.a, "WUBER")
	w:advance(3)
	ok(state(s.a, IVY) == nil or state(s.a, IVY) == "lead", "nor does a request")
	rides(s, GUS)
	eq(s.ivy.W.drivers[k(ANA)], nil, "still not listed after a summon and a landing")
	pays(s, GUS)
	for _ = 1, 3 do if not s.DR.button.plan.turnOn then press(s.a) w:advance(6) end end
	eq(w:player(GUS).group, nil, "control: thanked and out of the group")
	never(s, "after the ride")
	eq(s.ivy.W.drivers[k(ANA)], nil, "nor at the end")
	T.clean(w)
end)

test("stop serves 303: a waiting whisper to somebody else is not on the button while closed", function()
	local s = scene()
	s.DR.refusals[k(NED)] = { name = NED, key = k(NED), at = s.a.env.GetTime() }
	stop(s)
	for _, m in ipairs(s.DR.Plan().marks) do eq(m.c.name, GUS, "only the rider: " .. m.kind) end
	eq(s.DR.Plan().summon and s.DR.Plan().summon.name, GUS, "control: a plan for Gus")
	T.clean(s.w)
end)

-- Paid before, still outside the group: invited though closed (3.0.3), and then summoned by the button. Paused before the Stop too
for _, paused in ipairs({ false, true }) do
	test("stop serves 303: a paid rider kept by the Stop is invited and summoned" .. (paused and ", also when the driver had paused first" or ""), function()
		local s = scene({ riders = {} })
		local w = s.w
		s.DR.opts().autoInvite = false
		w:botWhisper(GUS, s.a, "summon pls") w:advance(3)
		s.a.W.db.drive.paidEarly = { [k(GUS)] = { paid = FARE, at = s.a.env.time() } }
		if not row(s.a, GUS) or state(s.a, GUS) ~= "queued" then s.DR.Create(GUS, "queued", "manual") end
		if paused then s.DR.SetPaused(true) end
		stop(s)
		eq(row(s.a, GUS) and row(s.a, GUS).stayed, true, "control: kept")
		ok(has(title(s.a), s.a.W.ShowName(GUS, "rider")), "the button is about them: " .. title(s.a))
		eq(s.DR.button.plan.turnOn, nil, "and opens nothing")
		s.DR.opts().autoInvite = true
		w:advance(12)
		eq(#w.invites - s.from, 1, "one invite")
		eq(state(s.a, GUS), "joined", "in the group")
		press(s.a)
		rides(s, GUS)
		eq(state(s.a, GUS) == "arrived" and s.DR.Due(row(s.a, GUS)) or 0, 0, "nothing is due")
		eq(s.DR.IsOpen(), false, "closed all the time")
		T.clean(w)
	end)
end

test("stop serves 303: the trade of a landed rider, then the next rider, though closed", function()
	local s = scene({ riders = { GUS, HAL } })
	press(s.a)
	rides(s, GUS)
	stop(s)
	local w = s.w
	offers(s, GUS, s.a)
	ok(has(title(s.a), "Summon") or has(title(s.a), "Accept"), "the summon or the trade: " .. title(s.a))
	press(s.a)
	if w.rituals and w.rituals[ANA] then press(s.a) end
	w:advance(3)
	eq(row(s.a, GUS) and row(s.a, GUS).paid or FARE, FARE, "taken by the button")
	for _ = 1, 3 do if not (w.rituals and w.rituals[ANA]) then press(s.a) end end
	rides(s, HAL)
	never(s, "after both")
	T.clean(w)
end)

test("stop serves 303: a landed rider who still owes is waited for; when they leave the button says Closed", function()
	local s = scene()
	press(s.a)
	rides(s, GUS)
	stop(s)
	if s.a.player.trade then ok(has(title(s.a), "is trading"), "the trade: " .. title(s.a)) s.w:tradeCancel(s.a.player) s.w:advance(3) end
	ok(has(title(s.a), "Waiting for"), "for the gold: " .. title(s.a))
	eq(s.DR.button.plan.turnOn, nil, "opens nothing")
	s.w:leave(GUS)
	s.w:advance(5)
	eq(title(s.a), "Closed", "nobody left")
	eq(s.DR.button.plan.turnOn, "open", "opens")
	T.clean(s.w)
end)

test("stop serves 303: a rider whom no summon can reach does not hold the button, and one who is dead or offline a moment does", function()
	local s = scene()
	local w, gus = s.w, nil
	stop(s)
	gus = w:player(GUS)
	gus.dead = true w:advance(3)
	ok(has(sub(s.a), "dead") and s.DR.button.plan.turnOn == nil, "dead: " .. title(s.a) .. " / " .. sub(s.a))
	gus.dead = nil w:advance(3)
	ok(has(title(s.a), "Summon"), "alive again: " .. title(s.a))
	gus.online = false w:advance(5)
	ok(has(sub(s.a), "offline") and s.DR.button.plan.turnOn == nil, "offline: " .. title(s.a) .. " / " .. sub(s.a))
	w:advance(60)
	eq(title(s.a), "Closed", "offline for a minute")
	gus.online = true w:advance(3)
	ok(has(title(s.a), "Summon"), "back: " .. title(s.a))
	w:move(GUS, HERE) w:advance(3)
	eq(title(s.a), "Closed", "came by foot: no summon needed")
	T.clean(w)
end)

-- The control that opens again, as the player sees it: in the Drive tab, or on the bar under the floating button
local function openIn(s, tab)
	local W = s.a.W
	if tab then
		if W.UI.WindowWide then W.UI.WindowWide(false) end
		W.UI.Toggle(true) W.UI.EndSplash() W.UI.SelectTab("Drive") W.UI.ShowDrive("console")
		s.w:advance(1)
		return W.Driver.ui.console.open
	end
	W.UI.Toggle(true) W.UI.Toggle(false)
	s.w:advance(1)
	return s.a.env.WuberDriveMini.close
end
for _, tab in ipairs({ true, false }) do
	test("stop serves 303: opening again midway is one click " .. (tab and "in the Drive tab" or "on the floating bar") .. ", and takes riders again", function()
		local s = scene({ riders = { GUS, HAL } })
		stop(s)
		press(s.a)
		rides(s, GUS)
		eq(s.a.W.Mod("UI.Driver.State").Data({ view = "state", button = title(s.a) }).word, "Closed", "the status word says closed")
		local b = openIn(s, tab)
		ok(has(title(s.a), "Summon") or has(title(s.a), "Accept"), "control: the big button is busy: " .. title(s.a))
		ok(H.visible(b), "it is on the screen")
		eq(b.label:GetText(), "Open", "and says so")
		s.a:clickOn(b)
		s.w:advance(3)
		eq(s.DR.IsOpen(), true, "open")
		eq(state(s.a, HAL), "joined", "the rest is still there")
		s.w:botWhisper(NED, s.a, "summon pls") s.w:advance(8)
		ok(row(s.a, NED), "and somebody new is a rider")
		T.clean(s.w)
	end)
end

test("stop serves 303: a /reload while closed keeps them on the button", function()
	local s = scene({ riders = { GUS, HAL } })
	stop(s)
	s.w:advance(3)
	s.a = s.w:reload(s.a)
	s.DR = s.a.W.Drive
	s.w:advance(8)
	eq(s.DR.IsOpen(), false, "closed")
	ok(has(title(s.a), "Summon"), title(s.a))
	press(s.a)
	rides(s, GUS)
	pays(s, GUS)
	never(s, "after the /reload")
	T.clean(s.w)
end)

test("stop serves 303: a fight while closed: the button is empty in it and has the rider again after it", function()
	local s = scene()
	stop(s)
	s.w:enterCombat(s.a)
	s.w:advance(1)
	eq(title(s.a), "Paused during combat", "in the fight")
	eq(button(s.a):GetAttribute("macrotext"), nil, "with nothing in it")
	local casts = s.w.casts
	press(s.a)
	eq(s.w.casts, casts, "a click does nothing") eq(s.DR.IsOpen(), false, "and opens nothing")
	s.w:leaveCombat(s.a)
	s.w:advance(2)
	ok(has(title(s.a), "Summon"), "after it: " .. title(s.a))
	press(s.a)
	rides(s, GUS)
	T.clean(s.w)
end)

test("stop serves 303: Stop in a fight: closed at once, and the rider is on the button when it is over", function()
	local s = scene()
	s.w:enterCombat(s.a)
	s.w:advance(1)
	stop(s)
	eq(button(s.a):GetAttribute("macrotext"), nil, "nothing in it")
	s.w:leaveCombat(s.a)
	s.w:advance(2)
	ok(has(title(s.a), "Summon"), title(s.a))
	T.clean(s.w)
end)

test("stop serves 303: the greeting that goes by itself while open is the click's while closed, and is not lost", function()
	local s = scene()
	s.DR.SetLineOn("greet", true)
	stop(s)
	local n = #s.w:whispersTo(GUS)
	press(s.a)
	ok(s.w.rituals and s.w.rituals[ANA], "control: the summon runs")
	eq(#s.w:whispersTo(GUS) - n, 1, "greeted once")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The crew's windows
---------------------------------------------------------------------------

for _, who in ipairs({ ANA, BEA }) do
	test("stop serves 303: two Warlocks and two clickers with their own windows: after the captain's Stop " .. who .. " summons, and the clickers are called", function()
		local s = scene({ windows = true, second = true, riders = { GUS, HAL } })
		local w, lock = s.w, s.cl[who]
		stop(s)
		w:advance(3)
		for n, c in pairs(s.cl) do eq(c.W.Drive.IsOpen(), false, n .. " is closed") eq(state(c, GUS), "joined", n .. " has the rider") end
		s.said = #w.addonLog
		local alerts = {}
		local was = s.cl[DEE].W.Drive.Alert
		s.cl[DEE].W.Drive.Alert = function(text, kind, ...) alerts[kind or "?"] = (alerts[kind or "?"] or 0) + 1 return was(text, kind, ...) end
		for _ = 1, 4 do if not (w.rituals and w.rituals[who]) then press(lock) end end
		local r = w.rituals and w.rituals[who]
		ok(r, "the summon runs: " .. title(lock))
		local name = r.target.name
		w:advance(2)
		eq(alerts.portal, 1, "a clicker hears of the portal once")
		for _, n in ipairs({ DEE, EVA }) do ok(has(title(s.cl[n]), "CLICK THE PORTAL"), n .. ": " .. title(s.cl[n])) end
		rides(s, name, lock)
		for n, c in pairs(s.cl) do eq(state(c, name), "arrived", "landed in the window of " .. n) eq(c.W.Drive.IsOpen(), false, n .. " is still closed") end
		pays(s, name, lock)
		w:advance(3)
		for n, c in pairs(s.cl) do ok(state(c, name) ~= "arrived", "paid in the window of " .. n) end
		eq(#w.invites, s.from, "nobody is invited")
		T.clean(w)
	end)
end

test("stop serves 303: both Warlocks press after the Stop: two riders, two summons, never two on one", function()
	local s = scene({ windows = true, second = true, riders = { GUS, HAL } })
	local w = s.w
	stop(s)
	w:advance(3)
	for _ = 1, 8 do
		for _, n in ipairs({ ANA, BEA }) do if not (w.rituals and w.rituals[n]) and w.casts < 2 then s.cl[n]:clickOn(button(s.cl[n])) w:advance(1.5) end end
	end
	local on = {}
	for n, r in pairs(w.rituals or {}) do ok(not on[r.target.name], "two summons on " .. r.target.name) on[r.target.name] = n end
	ok(next(on), "control: somebody is summoned")
	for n, c in pairs(s.cl) do eq(c.W.Drive.IsOpen(), false, n .. " is still closed") end
	T.clean(w)
end)

test("stop serves 303: a clicker's window says what it always did when nobody is left", function()
	local s = scene({ windows = true })
	stop(s)
	s.w:advance(3)
	local dee = s.cl[DEE]
	ok(has(title(dee), "summons") or has(title(dee), "Wait here"), "a rider is there: " .. title(dee))
	s.w:leave(GUS)
	s.w:advance(4)
	eq(title(dee), "Wait here", "nobody left") eq(sub(dee), "your driver is closed right now", "and why")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- As before
---------------------------------------------------------------------------

test("stop serves 303: an ordinary closed driver, also with somebody in the group who is no rider: Closed, and the click opens", function()
	local s = scene({ noRiders = true })
	local w = s.w
	eq(H.visible(button(s.a)), false, "no floating button")
	s.DR.Button.KeepClosed(true)
	w:advance(1)
	eq(title(s.a), "Closed", "at login") eq(sub(s.a), "Click here to start taking riders", "its words")
	w:join(s.a.player, w:player(NED))
	w:advance(5)
	eq(state(s.a, NED), nil, "control: no rider")
	eq(title(s.a), "Closed", "with a friend in the group")
	s.a:setTarget(w:player(NED))
	w:cast(s.a, w.ritualName)
	w:advance(2)
	ok(w.rituals and w.rituals[ANA], "control: a summon by hand")
	eq(title(s.a), "Closed", "and while that friend is summoned by hand")
	-- (the fake game's own World:summon would tell the driver's Wuber of a cast it never saw)
	local Do = s.DR.Do
	s.DR.Do = function(kind, ...) if kind ~= "CAST" then return Do(kind, ...) end end
	w:clickPortal(BEA) w:clickPortal(DEE)
	s.DR.Do = Do
	w:advance(4)
	if w:player(NED).pendingSummon then w:answerSummon(NED, true) end
	w:advance(8)
	eq(title(s.a), "Closed", "and after it")
	press(s.a)
	eq(s.DR.IsOpen(), true, "opens")
	T.clean(w)
end)

test("stop serves 303: open and paused is as it was, and raid summons, another addon's lock and a Stop by nobody's click too", function()
	local s = scene()
	s.DR.SetPaused(true) s.w:advance(1)
	ok(has(title(s.a), "Summon"), "paused: the rider in the group is still summoned: " .. title(s.a))
	s.DR.SetPaused(false)
	local lock = s.DR.Lock
	s.DR.Lock = function() return "provider" end
	eq(s.DR.Plan().title, "Closed", "locked") eq(s.DR.Plan().type, nil, "nothing to click")
	s.DR.Lock = lock
	local modeWas = s.DR.Mode
	s.DR.SetOpen(false) s.w:advance(1)
	s.DR.Mode = function() return "raid" end
	eq(s.DR.Plan().title, "Raid summons stopped", "raid summons that do not run")
	eq(s.DR.Plan().type, nil, "summon nobody")
	s.DR.Mode = modeWas
	ok(has(s.DR.Plan().title, "Summon"), "control: back in the sale")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The rest after the last closed step: nobody opens with one click too many
---------------------------------------------------------------------------

-- Closed, with the last step for the last rider on the button
local function lastStep(o)
	local s = scene(o)
	s.DR.Button.KeepClosed(true)
	stop(s)
	press(s.a)
	rides(s, GUS)
	pays(s, GUS)
	s.w:advance(4)
	eq(s.DR.button.plan.type, "macro", "control: the last step: " .. title(s.a))
	return s
end
local function rests(s, when)
	eq(title(s.a), "Closed", when) eq(sub(s.a), "", when .. ": asks for no click") eq(s.DR.button.plan.turnOn, nil, when .. ": opens nothing")
end

test("stop serves 303: a second click after the last step opens nothing, and three seconds after the last click the button opens again by itself", function()
	for _, dt in ipairs({ 0.2, 0.5, 0.7, 1, 1.5, 2.8 }) do
		local s = lastStep()
		s.a:clickOn(button(s.a))
		s.w:advance(dt)
		s.a:clickOn(button(s.a))
		s.w:advance(0.5)
		eq(s.DR.IsOpen(), false, "closed after a click " .. dt .. " s later")
		rests(s, "0.5 s after it")
		s.w:advance(2)
		rests(s, "2.5 s after it")
		s.w:advance(1.5)
		eq(s.DR.button.plan.turnOn, "open", "4 s after the last click it is on offer") eq(sub(s.a), "Click here to start taking riders", "and says so")
		s.a:clickOn(button(s.a))
		s.w:advance(1)
		eq(s.DR.IsOpen(), true, "one click opens")
		T.clean(s.w)
	end
end)

test("stop serves 303: a click every second through two whole rides and on never opens", function()
	local s = scene({ riders = { GUS, HAL } })
	local w = s.w
	s.DR.Button.KeepClosed(true)
	stop(s)
	local rode = {}
	for i = 1, 60 do
		s.a:clickOn(button(s.a))
		w:advance(1)
		eq(s.DR.IsOpen(), false, "closed after click " .. i .. ": " .. title(s.a))
		local r = w.rituals and w.rituals[ANA]
		if r and not r.done then for _, n in ipairs(s.clickers) do w:clickPortal(n) end end
		for _, n in ipairs({ GUS, HAL }) do
			if w:player(n).pendingSummon then w:answerSummon(n, true) rode[n] = true end
			if state(s.a, n) == "arrived" and not s.a.player.trade and not w:player(n).trade then offers(s, n, s.a) end
		end
	end
	ok(rode[GUS] and rode[HAL], "control: both had their ride")
	rests(s, "still clicking")
	T.clean(w)
end)

test("stop serves 303: the last rider leaves by themselves, also in a fight: a click right after it opens nothing", function()
	for _, fight in ipairs({ false, true }) do
		local s = scene()
		s.DR.Button.KeepClosed(true)
		stop(s)
		if fight then s.w:enterCombat(s.a) end
		s.w:advance(1)
		s.w:leave(GUS)
		s.w:advance(fight and 6 or 0.7)
		if fight then s.w:leaveCombat(s.a) s.w:advance(0.7) end
		rests(s, "gone")
		s.a:clickOn(button(s.a))
		s.w:advance(1)
		eq(s.DR.IsOpen(), false, "closed after the click")
		s.w:advance(3)
		eq(s.DR.button.plan.turnOn, "open", "and then on offer")
		T.clean(s.w)
	end
end)

test("stop serves 303: in that rest the Open buttons work at once, and a Stop with nobody left has no rest", function()
	for _, tab in ipairs({ true, false }) do
		local s = lastStep()
		local b = openIn(s, tab)
		s.a:clickOn(button(s.a))
		s.w:advance(1)
		rests(s, "control")
		if tab then ok(b:IsShown(), "the button in the tab") end
		s.a:clickOn(tab and b or s.a.env.WuberDriveMini.close)
		s.w:advance(0.3)
		eq(s.DR.IsOpen(), true, "open at once: " .. (tab and "the Drive tab" or "the floating bar"))
		s.w:advance(1)
		stop(s)
		eq(s.DR.button.plan.turnOn, "open", "nobody was left at this Stop")
		press(s.a)
		eq(s.DR.IsOpen(), true, "the first click opens")
		T.clean(s.w)
	end
end)

test("stop serves 303: a /reload with nobody left: the first click opens, as at a login", function()
	local s = lastStep()
	s.a:clickOn(button(s.a))
	s.w:advance(2)
	rests(s, "control")
	s.a = s.w:reload(s.a)
	s.DR = s.a.W.Drive
	s.w:advance(2)
	eq(title(s.a), "Closed", "closed") eq(s.DR.button.plan.turnOn, "open", "and on offer")
	press(s.a)
	eq(s.DR.IsOpen(), true, "opened")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- A rider who loses the connection in the middle of a summon
---------------------------------------------------------------------------

-- How far the summon gets before Gus goes; prepaid: the fare was paid before it
local function lost(up, prepaid)
	local s = scene()
	local w, gus = s.w, s.w:player(GUS)
	s.DR.Button.KeepClosed(true)
	gus.acceptsSummon = false
	if prepaid then -- (in a trade an hour ago, say, before they joined)
		s.a.W.db.drive.paidEarly = { [k(GUS)] = { paid = FARE, at = s.a.env.time() } }
		w:advance(3)
		eq(row(s.a, GUS).paid, FARE, "control: paid") eq(s.DR.Due(row(s.a, GUS)), 0, "control: nothing due") eq(row(s.a, GUS).prepaid, true, "control: before the summon")
	end
	stop(s)
	press(s.a)
	ok(w.rituals and w.rituals[ANA], "control: the summon runs")
	if up then for _, n in ipairs(s.clickers) do w:clickPortal(n) end w:advance(3) end
	eq(state(s.a, GUS), up and "waiting" or "summoning", "control: how far")
	gus.online = false
	w:advance(20)
	eq(state(s.a, GUS), up and "waiting" or "summoning", "not at once") eq(s.DR.button.plan.turnOn, nil, "and the button waits")
	w:advance((up and s.DR.WAIT_TTL or s.DR.CAST_TTL) - 10)
	eq(state(s.a, GUS), "joined", "that summon is over")
	w:advance((s.DR.OFFLINE_GRACE or 60) + 10)
	eq(title(s.a), "Closed", "offline for a minute more: nobody to wait for") eq(s.DR.button.plan.turnOn, "open", "and the button opens")
	eq(s.DR.IsOpen(), false, "still closed")
	return s, gus
end

for _, up in ipairs({ true, false }) do
	test("stop serves 303: a rider who loses the connection " .. (up and "with the summon box up" or "during the cast") .. " holds the button for minutes, not for good, and is served when they are back", function()
		local s, gus = lost(up)
		gus.online, gus.acceptsSummon = true, nil
		s.w:advance(6)
		ok(has(title(s.a), "Summon Gus"), "back: " .. title(s.a))
		press(s.a)
		rides(s, GUS)
		pays(s, GUS)
		T.clean(s.w)
	end)
end

test("stop serves 303: the same for a rider who had paid: the fare stays paid, and the ride is still theirs", function()
	for _, up in ipairs({ true, false }) do
		local s, gus = lost(up, true)
		local c = row(s.a, GUS)
		ok(c and c.prepaid and s.DR.Due(c) == 0, "on the list, paid, owes nothing")
		eq(c.paid, FARE, "the whole fare")
		gus.online, gus.acceptsSummon = true, nil
		s.w:advance(6)
		ok(has(title(s.a), "Summon Gus"), "back: " .. title(s.a))
		press(s.a)
		rides(s, GUS)
		eq(row(s.a, GUS).state == "paid" or row(s.a, GUS).state == "done", true, "landed, and nothing is asked for")
		never(s, "all along", true)
		T.clean(s.w)
	end
end)
