-- 2.9.6: Open and Close pressed in the window of the crew's Warlock who leads the group, as the captain's window sees them. Their
-- Open opens the captain's window too (the group invites riders, and the captain may be the one to summon), at the captain's own
-- price and words; their Close ends only what they opened; after the driver's own Close only the driver opens again
-- (DR.LeadOpen, DR.OpenedBy). A member who only clicks opens and closes nothing and takes nobody off the driver's list.
-- When they close and the driver stays open, riders see nobody: the driver's window says so (DR.LeadClosed).
-- (3.0.0) Between two windows of 3.0.0 in one crew the newest click counts instead (tests/crew/one_sign_300_test.lua): these are the
-- rules beside an older Wuber (o.older: Bea's window is one) and beside another captain. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DEE, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward", "Dan Miller"
local SPOT = "Undercity"
local PRICE = 50000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana is a captain who drives; Bea is in her crew. o.class: Bea's class (a Warlock); o.runner: Ana is a Mage who runs the service;
-- o.captain: Bea is a captain too; o.lead: who leads (Bea). Nobody has marked anything.
local function crew(o)
	o = o or {}
	local class = o.class or "WARLOCK"
	local role = o.role or (class == "WARLOCK" and "lock" or "helper")
	local w = H.NewWorld({})
	local function saved(name, ch) ch.wizard = true return { Wuber = { chars = { [key(name)] = ch } } } end
	local a = w:addClient(ANA, { spot = SPOT, class = o.runner and "MAGE" or "WARLOCK", shards = 10, locale = o.locale, languageOn = o.locale and true or nil, saved = saved(ANA, {
		crew = { { name = BEA, role = role, app = true }, { name = CAL, role = "helper", app = true }, { name = DEE, role = "helper", app = false } }, captain = "",
		runner = o.runner, summoners = o.runner and { BEA } or nil, price = PRICE }) })
	local b = w:addClient(BEA, { spot = SPOT, class = class, shards = o.shards or 10, saved = saved(BEA, {
		crew = { { name = ANA, role = o.runner and "helper" or "lock", app = true }, { name = CAL, role = "helper", app = true }, { name = DEE, role = "helper", app = false } },
		captain = o.captain and "" or ANA, price = o.price or PRICE }) })
	local c = w:addClient(CAL, { spot = SPOT, class = "MAGE", saved = saved(CAL, {
		crew = { { name = ANA, role = "lock", app = true }, { name = BEA, role = role, app = true }, { name = DEE, role = "helper", app = false } }, captain = ANA }) })
	w:addBot(DEE, { spot = SPOT, class = "ROGUE" })
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE" })
	local all = { BEA, ANA, CAL, DEE }
	if o.lead == ANA then all[1], all[2] = ANA, BEA elseif o.lead == CAL then all[1], all[3] = CAL, BEA end
	w:group(all)
	local s = { w = w, a = a, b = b, c = c, A = a.W.Drive, B = b.W.Drive, C = c.W.Drive, said = {} }
	if o.older then -- (a Wuber before 3.0.0 says 17 fields and reads no more)
		local send = s.B.Send
		s.B.Send = function(kind, ...)
			if kind ~= "CFG" then return send(kind, ...) end
			return send(kind, unpack({ ... }, 1, 17))
		end
		s.B.HeardSign = function() end
	end
	function s.listen()
		local print = s.a.W.Print
		s.a.W.Print = function(text, ...) s.said[#s.said + 1] = tostring(text) return print(text, ...) end
	end
	function s.lines(what)
		local n = 0
		for _, t in ipairs(s.said) do if t:find(what, 1, true) then n = n + 1 end end
		return n
	end
	function s.marks() return s.lines("can't change your settings") end
	function s.opened() return s.lines("pressed Open") end
	function s.wait(t) w:advance(t or 3) end
	-- Bea's CFG with these fields changed
	function s.cfg(open, price)
		s.B.Send("CFG", open, price or PRICE, s.A.MaxGroup(), 0, s.A.opts().whisperMode, "", "", "sell", 0, 0, 0)
	end
	s.listen()
	w:advance(20)
	return s
end

local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

-- A rider with Wuber asks `who`, is invited, is summoned by `caster` with one press and pays them `fare`.
local function ride(s, who, caster, fare)
	local w, name = s.w, "Eve Moss"
	local r = w:addClient(name, { spot = "Orgrimmar", class = "ROGUE", money = 90000000 })
	r.W.Char().frontDoor = true
	w:advance(20)
	ok(r.W.RequestRide(key(who)), "setup: the rider asks " .. who)
	local presses, clients = 0, { [ANA] = s.a, [BEA] = s.b }
	for _ = 1, 40 do
		w:advance(1)
		if r.popups.PARTY_INVITE then r.env.AcceptGroup() end
		for n, c in pairs(clients) do
			local p = c.W.Drive.Plan()
			if p.type and tostring(p.title):find("^Summon ") then
				eq(n, caster, "who summons")
				press(c)
				presses = presses + 1
			end
		end
		for _, rit in pairs(w.rituals) do
			if rit.stage == "channel" then w:clickPortal(s.c) w:clickPortal(DEE) end
		end
		if r.popups.CONFIRM_SUMMON and w:player(name).zone == "Orgrimmar" then r.env.C_SummonInfo.ConfirmSummon() end
		if r.W.ride and r.W.ride.state == "arrived" then break end
	end
	eq(w:player(name).zone, SPOT, "the rider is here")
	eq(presses, 1, "with one press")
	eq(key(r.W.ride.payee or r.W.ride.driver), key(caster), "pays who summoned")
	eq(r.W.ride.price, fare, "the fare they were told")
	ok(w:openTrade(r, w:player(caster)), "setup: a trade")
	w:advance(1)
	w:tradeMoney(r, fare)
	w:advance(1)
	w:tradeAccept(r) w:tradeAccept(w:player(caster))
	w:advance(3)
	eq(clients[caster].W.Drive.customers[key(name)].state, "paid", "paid")
end

test("open sign 296: the crew's second Warlock leads and presses Open: riders are invited, summoned by the captain and pay them", function()
	local s = crew()
	ok(s.B.SetOpen(true), "setup: Bea presses Open")
	s.wait()
	eq(s.A.IsOpen(), true, "the captain is open too")
	eq(s.opened(), 1, "and is told who pressed it")
	eq(s.marks(), 0, "nothing was left alone: nothing more to say")
	ride(s, BEA, ANA, PRICE)
	T.clean(s.w)
end)

test("open sign 296: two Warlocks, each the captain of a crew of their own: the one who leads and opens has no shards, the other summons", function()
	local s = crew({ captain = true, shards = 0, price = 40000 })
	ok(s.B.SetOpen(true), "setup: Bea presses Open")
	s.wait(10)
	eq(s.A.IsOpen(), true, "open")
	eq(s.A.char().price, PRICE, "at my own price")
	eq(s.marks(), 0, "a friend's window is not mine to mark: not a word about it")
	ride(s, BEA, ANA, 40000)
	T.clean(s.w)
end)

test("open sign 296: only Open counts: price, words and the rest stay the driver's own", function()
	local s = crew()
	local service, mode = s.A.char().service, s.A.opts().whisperMode
	s.B.Send("CFG", 1, 6000, 9, 2, mode == "off" and "auto" or "off", "Orgrimmar", "undercity:0", "sell", 0, 0, 0)
	s.B.Send("SVC", "Moonlit Rides", "taxi", "-", "")
	s.B.Send("TPL", "thanks", "Thank you and see you soon")
	s.wait(8)
	local ch = s.A.char()
	eq(ch.drive, true, "open")
	eq(ch.price, PRICE, "my price")
	eq(ch.dest or "", "", "my place")
	eq(ch.service, service, "my service name")
	eq(s.A.opts().whisperMode, mode, "my whisper setting")
	eq(s.A.db.templates.thanks, nil, "my text")
	eq(s.A.crewStations, nil, "my stations")
	eq(s.marks(), 1, "said once, because something was left alone")
	T.clean(s.w)
end)

test("open sign 296: their Close ends what they opened, never what the driver opened", function()
	local s = crew()
	s.B.SetOpen(true)
	s.wait()
	s.B.SetOpen(false)
	s.wait()
	eq(s.A.IsOpen(), false, "closed with them")
	s.B.SetOpen(true)
	s.wait()
	eq(s.A.IsOpen(), true, "and open with them again")
	s.A.SetOpen(false)
	ok(s.A.SetOpen(true), "setup: Ana opens by hand")
	s.wait()
	s.cfg(0)
	s.wait()
	eq(s.A.IsOpen(), true, "mine to close")
	T.clean(s.w)
end)

test("open sign 296: after another leader, a reload or leaving the crew the open window is the driver's own to close", function()
	for _, how in ipairs({ "lead", "reload", "crew" }) do
		local s = crew()
		s.B.SetOpen(true)
		s.wait()
		eq(s.A.OpenedBy() ~= nil, true, how .. ": setup, opened by Bea")
		if how == "lead" then
			s.w:group({ ANA, BEA, CAL, DEE }) s.wait()
			s.w:group({ BEA, ANA, CAL, DEE }) s.wait()
		elseif how == "reload" then
			s.a = s.w:reload(s.a)
			s.A = s.a.W.Drive
			s.wait(10)
		else
			local m = s.A.CrewEntry(key(BEA))
			s.A.DropCrewMember(key(BEA))
			table.insert(s.A.char().crew, m)
		end
		eq(s.A.OpenedBy(), nil, how .. ": nobody else's any more")
		s.cfg(0)
		s.wait()
		eq(s.A.char().drive, true, how .. ": still open")
		T.clean(s.w)
	end
end)

test("open sign 296: one click closes and it stays closed, also after a reload, until the driver opens", function()
	for _, captain in ipairs({ false, true }) do
		local tag = captain and "two captains: " or "one crew: "
		local s = crew({ captain = captain })
		s.B.SetOpen(true)
		s.wait()
		s.a.W.Driver.SetOnline(false)
		eq(s.A.IsOpen(), false, tag .. "one click")
		s.wait()
		eq(s.B.IsOpen(), captain, tag .. "a member's window closes with the captain's, another captain's does not")
		for _ = 1, 3 do s.cfg(1) s.wait(2) end
		eq(s.A.IsOpen(), false, tag .. "stays closed")
		s.a = s.w:reload(s.a)
		s.A = s.a.W.Drive
		s.wait(15)
		s.cfg(1)
		s.wait()
		eq(s.A.IsOpen(), false, tag .. "after a reload too")
		ok(s.A.SetOpen(true), tag .. "my own Open")
		s.wait()
		eq(s.A.IsOpen(), true, tag .. "opens")
		T.clean(s.w)
	end
end)

test("open sign 296: when the driver has closed, the member's window that opens hears it, so nobody is invited for a closed driver", function()
	local s = crew({ older = true })
	s.B.SetOpen(true)
	s.wait()
	s.A.SetOpen(false)
	s.wait()
	ok(s.B.SetOpen(true), "setup: Bea opens again")
	s.wait()
	eq(s.A.IsOpen(), false, "Ana stays closed")
	eq(s.B.IsOpen(), false, "and Bea's window shows it")
	eq(s.C.IsOpen(), false, "the clicker's too")
	eq(s.opened(), 1, "nothing opened, nothing said about it")
	s.wait(5)
	eq(s.marks(), 1, "the driver reads why")
	T.clean(s.w)
end)

test("open sign 296: the driver's Close holds for this group; in the next one the leader's Open counts again", function()
	local s = crew()
	s.A.SetOpen(true)
	s.wait()
	s.A.SetOpen(false)
	s.wait()
	for _, n in ipairs({ CAL, DEE, ANA }) do s.w:leave(n) end
	s.wait()
	s.w:group({ BEA, ANA, CAL, DEE })
	s.wait(10)
	s.B.SetOpen(true)
	s.wait()
	eq(s.A.IsOpen(), true, "open")
	T.clean(s.w)
end)

test("open sign 296: a leading member who is no Warlock opens and closes nothing, whatever the crew list says", function()
	for _, role in ipairs({ "helper", "lock" }) do
		local s = crew({ class = "MAGE", role = role })
		s.cfg(1)
		s.wait()
		eq(s.A.IsOpen(), false, role .. ": not opened")
		s.A.SetOpen(true)
		s.wait()
		s.cfg(0)
		s.wait()
		eq(s.A.IsOpen(), true, role .. ": not closed")
		T.clean(s.w)
	end
end)

test("open sign 296: a Warlock who does not lead, and a runner who is no Warlock: as before", function()
	local s = crew({ lead = ANA })
	s.cfg(1)
	s.wait()
	eq(s.A.IsOpen(), false, "only the leader's Open counts")
	T.clean(s.w)
	s = crew({ runner = true, older = true })
	s.B.SetOpen(true)
	s.wait()
	eq(s.A.IsOpen(), false, "a runner opens alone")
	ok(s.A.SetOpen(true), "setup: the runner opens")
	s.wait()
	s.cfg(0)
	s.wait()
	eq(s.A.IsOpen(), true, "and closes alone")
	T.clean(s.w)
end)

test("open sign 296: settings that say nothing new are no reason for a word", function()
	local s = crew({ older = true })
	s.B.SetOpen(true)
	s.wait()
	for _ = 1, 2 do
		s.B.SendConfig()
		s.B.SendService()
		s.wait(4)
	end
	s.wait(5)
	eq(s.marks(), 0, "the crew's settings said again")
	s.B.char().price = 60000
	s.B.SendConfig()
	s.wait(8)
	eq(s.A.char().price, PRICE, "my price stays")
	eq(s.marks(), 1, "a price changed there: said")
	T.clean(s.w)
end)

test("open sign 296: the Close button's tip says who opened", function()
	local s = crew()
	local D = s.a.W.Driver
	s.a.W.UI.Show("drive")
	s.wait(2)
	local button = D.ui.console.open
	local tip = { text = function() return button.wuberTip.text(button) end } -- (version 3's tips are told which button they are for)
	s.B.SetOpen(true)
	s.wait()
	ok(tip.text():find("Bea Jones pressed Open, so you are open too.", 1, true), "named: " .. tostring(tip.text()))
	s.A.SetOpen(true)
	ok(not tip.text():find("pressed Open", 1, true), "not once the driver opened")
	T.clean(s.w)
end)

test("open sign 296: a rider comes off the driver's list by the crew's Warlocks and own windows, not by a member who only clicks", function()
	for _, o in ipairs({ { class = "MAGE", goes = false }, { class = "MAGE", own = true, goes = true }, { class = "WARLOCK", goes = true } }) do
		local s = crew({ class = o.class, lead = ANA })
		if o.own then s.A.SetBookOwn(key(BEA), true) end
		local tag = o.class .. (o.own and ", my own window: " or ": ")
		s.A.SetOpen(true)
		s.w:group({ ANA, BEA, CAL, DEE, DAN })
		s.wait(1)
		s.A.Do("ADD", DAN)
		s.wait(2)
		ok(s.A.customers[key(DAN)], tag .. "setup: Dan is on the list")
		s.B.Send("DROP", DAN)
		s.wait()
		eq(s.A.customers[key(DAN)] == nil, o.goes, tag .. "off the list")
		eq(s.A.ignored[key(DAN)] == true, o.goes, tag .. "left alone from now on")
		T.clean(s.w)
	end
end)

test("open sign 296: the captain takes a rider off every crew window's list, as before", function()
	local s = crew({ lead = ANA })
	s.A.SetOpen(true)
	s.w:group({ ANA, BEA, CAL, DEE, DAN })
	s.wait(1)
	s.A.Do("ADD", DAN)
	s.wait(2)
	ok(s.B.customers[key(DAN)] and s.C.customers[key(DAN)], "setup: on every list")
	s.A.NotRider(s.A.customers[key(DAN)])
	s.wait()
	eq(s.B.customers[key(DAN)], nil, "the Warlock's")
	eq(s.C.customers[key(DAN)], nil, "the clicker's")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The Warlock who leads closes while the driver is open: riders see nobody, and the driver's window says so
---------------------------------------------------------------------------

local UNSEEN = "Riders can't see you"
local ASK_LEAD = "Bea leads the group: only the leader can invite. Ask Bea to make you leader."
local WAITING = "Open · waiting for riders"

-- what a rider in Orgrimmar has on the list: the drivers' names
local function rider(s)
	local r = s.w:addClient("Eve Moss", { spot = "Orgrimmar", class = "ROGUE" })
	r.W.Char().frontDoor = true
	s.w:advance(20)
	r.W.UI.Toggle(true)
	return function()
		local t = {}
		for _, d in pairs(r.W.drivers) do t[#t + 1] = d.name end
		return table.concat(t, ",")
	end
end

local function unseen(s, tag, yes, title)
	local p = s.A.Plan()
	eq(s.A.IsOpen(), true, tag .. "the driver is still open")
	eq(p.title, yes and (title or UNSEEN) or WAITING, tag .. "the button's words")
	eq(p.sub == ASK_LEAD, yes, tag .. "what to do: " .. tostring(p.sub))
	eq(s.A.CanInvite(), not yes, tag .. "somebody invites")
	local ready = false
	for _, l in ipairs(s.A.Readiness()) do ready = ready or l.ok == false and l.text:find("Bea Jones leads the group", 1, true) ~= nil end
	eq(ready, yes, tag .. "the readiness list")
end

test("open sign 296: the driver opened, the Warlock who leads closes: the driver's window says that riders can't see them", function()
	for _, o in ipairs({ { older = true }, { captain = true }, { reload = true, older = true } }) do
		local tag = o.captain and "two captains: " or o.reload and "after a reload: " or "one crew: "
		local s = crew({ captain = o.captain, older = o.older })
		local sees = rider(s)
		if o.reload then
			ok(s.B.SetOpen(true), "setup: Bea opens")
			s.wait()
			s.a = s.w:reload(s.a)
			s.A = s.a.W.Drive
			s.listen()
		else
			ok(s.A.SetOpen(true), "setup: Ana opens")
			if o.captain then s.B.SetOpen(true) end
		end
		local alerts = {}
		s.a.W.Listen("DRIVE_ALERT", function(text) if text:find(UNSEEN, 1, true) then alerts[#alerts + 1] = text end end)
		s.wait(45)
		eq(sees(), BEA, tag .. "setup: riders see the leader's window")
		unseen(s, tag .. "open, ", false)
		s.B.SetOpen(false)
		s.wait(3)
		unseen(s, tag .. "closed, ", true)
		eq(s.lines(UNSEEN .. ". Bea Jones leads the group: only the leader can invite. Ask Bea Jones to make you leader."), 1, tag .. "said once in chat")
		eq(#alerts, 1, tag .. "and shown once")
		s.wait(60)
		eq(sees(), "", tag .. "nobody on the riders' list")
		unseen(s, tag .. "a minute later, ", true)
		-- it comes back by itself
		s.B.SetOpen(true)
		s.wait(45)
		unseen(s, tag .. "open again, ", false)
		eq(sees(), BEA, tag .. "riders see them again")
		s.B.SetOpen(false)
		s.wait(3)
		unseen(s, tag .. "closed again, ", true)
		s.w:group({ ANA, BEA, CAL, DEE })
		s.wait(45)
		unseen(s, tag .. "the driver leads, ", false)
		eq(sees(), ANA, tag .. "riders see the driver")
		eq(#alerts, 1, tag .. "the same line not again within 5 minutes")
		T.clean(s.w)
	end
end)

test("open sign 296: another captain leads and is closed when the driver presses Open: said at once", function()
	local s = crew({ captain = true })
	s.B.SendConfig()
	s.wait()
	ok(s.A.SetOpen(true), "setup: Ana opens")
	s.wait(2)
	unseen(s, "", true)
	eq(s.lines(UNSEEN), 1, "said")
	T.clean(s.w)
end)

test("open sign 296: a runner's Warlock who leads closes: riders see the runner as paused, and the runner's window says so", function()
	local s = crew({ runner = true, older = true })
	ok(s.A.SetOpen(true), "setup: the runner opens")
	s.wait()
	eq(s.B.IsOpen(), true, "setup: their Warlock follows")
	s.B.SetOpen(false)
	s.wait()
	unseen(s, "", true, "Riders see you as paused")
	eq(s.A.NetBeacon().state, "paused", "what riders hear")
	s.B.SetOpen(true)
	s.wait()
	unseen(s, "open again, ", false)
	eq(s.A.NetBeacon().state, "open", "what riders hear then")
	T.clean(s.w)
end)

test("open sign 296: a member's window that follows the driver's word again counts as open", function()
	local s = crew({ older = true })
	s.A.SetOpen(true)
	s.wait(5)
	s.B.SetOpen(false)
	s.wait()
	unseen(s, "closed, ", true)
	s.A.SetPrice(60000)
	s.wait()
	eq(s.B.IsOpen(), true, "the driver's settings open it, as before")
	unseen(s, "told again, ", false)
	-- their "closed" crossed the driver's "open" on the way: the member's window is told again
	s.wait(10)
	s.A.SendConfig()
	s.cfg(0)
	s.wait(4)
	eq(s.B.IsOpen(), true, "open")
	unseen(s, "crossed, ", false)
	T.clean(s.w)
end)

test("open sign 296: the words fit the Drive tab in every language, and the status word is not Open", function()
	local old = H.textMetrics
	H.textMetrics = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' widths)
	local good, why = pcall(function()
		for _, locale in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
			local s = crew({ locale = locale, older = true })
			s.A.SetOpen(true)
			s.wait(4)
			s.B.SetOpen(false)
			s.wait()
			s.a.W.UI.ShowDrive("console")
			s.wait(1)
			local v, L = s.a.W.Driver.ui.console, s.a.W.L
			eq(v.status.word:GetText(), L["Paused"], locale .. ": the status word")
			eq(v.slot.title:GetText(), L[UNSEEN], locale .. ": the title")
			for _, f in ipairs({ v.slot, s.a.env.WuberDriveButton }) do
				for _, part in ipairs({ "title", "sub" }) do
					ok(not f[part]:IsTruncated(), locale .. ": " .. part .. " is whole: " .. tostring(f[part]:GetText()))
				end
			end
			T.clean(s.w)
		end
	end)
	H.textMetrics = old
	if not good then error(why, 0) end
end)

test("open sign 296: a group that ends while the driver's screen loads ends the driver's own Close too", function()
	local s = crew()
	s.A.SetOpen(true)
	s.wait()
	s.A.SetOpen(false)
	s.wait()
	local p, saved = s.a, s.a.env.WuberDB
	s.w:closeClient(p, false)
	for _, n in ipairs({ CAL, DEE, ANA }) do s.w:leave(n) end
	s.wait()
	s.a = s.w:addClient(ANA, { saved = { Wuber = saved }, class = "WARLOCK", reload = true, keepChannels = true, realm = p.realm })
	s.A = s.a.W.Drive
	s.wait(15)
	s.w:group({ BEA, ANA, CAL, DEE })
	s.wait(10)
	s.B.SetOpen(true)
	s.wait()
	eq(s.A.IsOpen(), true, "open")
	eq(s.B.IsOpen(), true, "and Bea's window stays open")
	T.clean(s.w)
end)

test("open sign 296: a leading window that opens and closes all the time: one line each in 5 minutes, one answer in 5 seconds", function()
	local s = crew()
	for i = 1, 120 do s.cfg(i % 2) s.wait(1) end
	eq(s.opened(), 1, "who pressed Open")
	s.A.SetOpen(true)
	for i = 1, 60 do s.cfg(i % 2) s.wait(1) end
	eq(s.lines(UNSEEN), 1, "riders can't see you")
	s.A.SetOpen(false)
	local from = #s.w.addonLog
	for _ = 1, 60 do s.cfg(1) s.wait(1) end
	eq(s.A.IsOpen(), false, "closed all the time")
	local n = 0
	for i = from + 1, #s.w.addonLog do
		local e = s.w.addonLog[i]
		if e.from == ANA and e.text:find("^CFG~") then n = n + 1 end
	end
	ok(n >= 2 and n <= 13, "answers in a minute: " .. n)
	s.wait(6)
	eq(s.B.IsOpen(), false, "and the last one gets its answer")
	T.clean(s.w)
end)
