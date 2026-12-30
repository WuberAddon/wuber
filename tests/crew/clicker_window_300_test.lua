-- (3.0.0) The window of a clicker whose game sends nothing (it hears everything), a Warlock too low for the summoning spell or any other
-- class. It stands in a driver's group, on the driver's list, and never said Yes. It must not act like a second driver (Closed, "Open needs",
-- "Add to crew" for the driver and a rider): it says whose clicker it is, and its one button is the Yes to that driver. After the Yes it is
-- a clicker's window. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM, DAN = "Ana Smith", "Bob Helper", "Cam Helper", "Dan Rider"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
-- how many WUBERT messages of this kind that player's window sent (to: whispered to that player)
local function sent(w, from, kind, to)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.from == from and e.text:match("^%u+") == kind and (not to or e.target == to) then n = n + 1 end
	end
	return n
end

-- o: class (of the two clickers), can (they know the summoning spell), old (they are on Ana's list from an evening before), app (with their
-- own Wuber, as the list has it), sends (their messages do leave), open (false: Ana stays closed), crewRule (false: she needs nobody),
-- level, no group (later)
local function world(o)
	local w = T.newWorld()
	local mute = not o.sends and { [BOB] = true, [CAM] = true } or {}
	local real = w.sendAddon
	function w:sendAddon(client, ...)
		if mute[client.player.name] then return 0 end
		return real(self, client, ...)
	end
	local ana = T.driver(w, ANA, { spot = SPOT, simple = true })
	ana.crewRule = true
	for _, n in ipairs(o.old and { BOB, CAM } or {}) do
		ana.W.Drive.SetCrewMember(n, (o.class or "WARLOCK") == "WARLOCK" and "lock" or "helper", o.app ~= false)
	end
	local c = {}
	for _, n in ipairs({ BOB, CAM }) do
		c[n] = w:addClient(n, { spot = SPOT, class = o.class or "WARLOCK", level = o.level or 1, knowsRitual = o.can == true, shards = 0, simple = true })
		c[n].crewRule = true
		c[n].W.Drive.Button.KeepClosed(true) -- (the big button stays up while closed, as on the testers' screens)
	end
	w:addBot(DAN, { spot = SPOT, class = "ROGUE" })
	w:advance(12) -- (the spellbook is believed from here on)
	if not o.later then
		w:group({ ANA, BOB, CAM, DAN })
		w:advance(1)
	end
	return w, ana, c[BOB], c[CAM]
end
local function take(w, ana)
	for _, n in ipairs({ BOB, CAM }) do eq(ana.W.Drive.TakeHelper(ana.W.Key(n)), true, "Add for " .. n) end
	w:advance(1)
end
local function open(w, ana)
	eq(ana.W.Drive.SetOpen(true) ~= false, true, "Ana opens")
	eq(ana.W.Drive.CrewHere(), 3, "with both counted")
	w:advance(10)
end
local function texts(c)
	local b, m = c.env.WuberDriveButton, c.env.WuberDriveMini
	if not (b and b:IsVisible()) then return nil, nil, "" end
	local out = {}
	for _, k in ipairs({ "pause", "close", "skip", "gift", "stop", "main" }) do
		if m and m[k]:IsVisible() then out[#out + 1] = m[k].label.wuberText ~= "" and m[k].label.wuberText or k end
	end
	return b.title.wuberText, b.sub.wuberText, table.concat(out, ", "), m
end
-- nothing on that window offers anybody here as crew: not the small window, not the Drive tab, not the crew page, not the setup
local function offersNobody(w, c, when)
	local D = c.W.Drive
	eq(D.CrewGuests(), nil, when .. ": nobody to add")
	eq(#D.HelpersHere(), 0, when .. ": nobody to take")
	c.W.UI.Toggle(true)
	w:advance(1)
	c.W.UI.SelectTab("Drive")
	for _, page in ipairs({ "console", "crew", "wizard" }) do
		c.W.UI.ShowDrive(page)
		w:advance(1)
		for _, words in ipairs({ "Add to crew", "not in your crew yet", "Open needs", "Dan", "Ready to drive", "Start", "Add all" }) do
			eq(#c:findText(words == "Start" and "^Start$" or words), 0, when .. ", " .. page .. " says: " .. words)
		end
	end
	c.W.UI.ShowDrive("console")
	w:advance(1)
	c.W.UI.Toggle(false)
	w:advance(1)
end
-- the window of a clicker before the Yes
local function asks(w, c, when)
	local title, sub, foot = texts(c)
	eq(title, "Ana Smith's crew", when)
	eq(sub, "click the portal when it opens", when)
	eq(foot, "Yes, join, Main window", when .. ": the Yes, and nothing of a driver's")
	offersNobody(w, c, when)
end
local function clicks(w, c, when)
	eq(c.W.Drive.CaptainKey(), key(ANA), when .. ": in Ana's crew")
	eq(c.W.Drive.OnlyClicks(), true, when .. ": only clicks")
	local title, sub, foot = texts(c)
	eq(title, "Wait here", when)
	eq(sub, "click the portal when it opens", when)
	eq(foot, "Stop helping, Main window", when)
end
local function pressYes(w, c)
	local _, _, _, m = texts(c)
	c:clickOn(m.stop)
	w:advance(1)
end
-- what Ana's window counts and says of the two is what it was
local function driverSame(ana, when)
	local D = ana.W.Drive
	ok(D.IsOpen() and not D.CrewShort(), when .. ": Ana is open, with her crew")
	eq(D.CrewGuests(), nil, when)
end
-- a /reload (the fake game would teach a Warlock the spell with it)
local function reload(w, c)
	local n = c.player.name
	c = w:reload(c)
	c.crewRule, w:player(n).knowsRitual = true, false
	return c
end
local function cards(c) return c.env.WuberCrewOffer and c.env.WuberCrewOffer:IsVisible() and 1 or 0 end

for _, app in ipairs({ true, false }) do
	test("clicker window: on the list from an evening before (" .. (app and "with" or "without") .. " their own Wuber): asked once by itself, one Yes, and they click", function()
		local w, ana, bob, cam = world({ old = true, app = app })
		local D = ana.W.Drive
		local said = #ana.chat
		open(w, ana)
		driverSame(ana, "open")
		for _, c in ipairs({ bob, cam }) do
			eq(cards(c), 1, "the Yes card came by itself")
			ok(c.W.Drive.pendingOffers[key(ANA)], "and waits")
			asks(w, c, "before the Yes")
		end
		for i = said + 1, #ana.chat do ok(not tostring(ana.chat[i].text or ana.chat[i]):find("offer", 1, true), "nothing is printed at the driver's") end
		if app then
			eq(D.MayAsk(key(BOB)), true, "the driver's rows are as before")
			w:advance(25)
			eq(D.NoWord(key(BOB)), false, "and no red line comes from it")
		end
		eq(sent(w, ANA, "TO", BOB), 1, "one question")
		pressYes(w, bob)
		eq(cards(bob), 0, "the card went with it")
		clicks(w, bob, "after the Yes")
		w:advance(400)
		eq(sent(w, ANA, "TO", BOB), 1, "never asked again")
		eq(sent(w, ANA, "TO", CAM), 1, "nor the one who did not answer")
		asks(w, cam, "the question ran out: the list still names them")
		pressYes(w, cam)
		clicks(w, cam, "Yes all the same")
		driverSame(ana, "at the end")
		T.clean(w)
	end)
end

for _, class in ipairs({ "WARLOCK", "MAGE" }) do
	test("clicker window: taken with Add, a " .. class .. ": before the Yes, after the question ran out, over a /reload, and after the Yes", function()
		local w, ana, bob, cam = world({ class = class })
		take(w, ana)
		w:advance(8)
		open(w, ana)
		eq(sent(w, ANA, "TO", BOB), 1, "one question")
		if class == "WARLOCK" then asks(w, bob, "asked") else offersNobody(w, bob, "asked") end
		w:advance(400)
		eq(next(bob.W.Drive.pendingOffers), nil, "control: the question is over")
		if class == "WARLOCK" then asks(w, bob, "later") else offersNobody(w, bob, "later") end
		bob = reload(w, bob)
		w:advance(12)
		if class == "WARLOCK" then asks(w, bob, "after a /reload") else offersNobody(w, bob, "after a /reload") end
		eq(bob.W.Drive.WantedBy(), key(ANA), "still Ana's clicker")
		eq(bob.W.Drive.AnswerOffer(ANA, true), true, "Yes")
		w:advance(1)
		clicks(w, bob, "after the Yes")
		bob = reload(w, bob)
		w:advance(3)
		clicks(w, bob, "after a /reload in the crew")
		driverSame(ana, "at the end")
		T.clean(w)
	end)
end

test("clicker window: the first seconds after a login, the spellbook not read yet: a level 1 Warlock in a crew only clicks", function()
	local w, ana, bob = world({ old = true })
	open(w, ana)
	pressYes(w, bob)
	local player = w:player(BOB)
	bob = reload(w, bob)
	eq(bob.W.Drive.CantSummon(bob.W.myKey), true, "control")
	bob.env.IsPlayerSpell, bob.env.IsSpellKnown = function() return false end, function() return false end
	eq(select(3, bob.W.Drive.Ritual()), true, "control: not sure yet")
	eq(bob.W.Drive.OnlyClicks(), true, "sure all the same")
	player.level = 20
	eq(bob.W.Drive.OnlyClicks(), false, "level 20: it may know the spell")
	T.clean(w)
end)

test("clicker window: a clicker who learns the spell in the crew has the summoner's window, open as the driver is; Stop helping opens nothing", function()
	local w, ana, bob = world({ old = true })
	open(w, ana)
	pressYes(w, bob)
	clicks(w, bob, "control")
	w:player(BOB).knowsRitual = true
	bob:fire("SPELLS_CHANGED")
	w:advance(1)
	eq(bob.W.Drive.OnlyClicks(), false, "summons now")
	eq(bob.W.Drive.IsOpen(), true, "the crew is open, and so is this window")
	bob.W.Drive.LeaveCrew()
	w:advance(1)
	eq(bob.W.Drive.IsOpen(), false, "alone it is no open driver")
	T.clean(w)
end)

test("clicker window: No is a No: the window is as it was, also after the next list; hidden or blocked is the same", function()
	for _, how in ipairs({ "no", "hide", "block" }) do
		local w, ana, bob = world({ old = true })
		open(w, ana)
		eq(bob.W.Drive.WantedBy(), key(ANA), "control")
		if how == "no" then bob.W.Drive.AnswerOffer(ANA, false)
		elseif how == "hide" then bob.W.HideDriver(ANA)
		else bob.W.Drive.Blacklist(ANA, "by hand") end
		w:advance(1)
		ana.W.Drive.SendCrew()
		w:advance(35) -- (a closed window redraws every 30 s when nothing happens)
		eq(bob.W.Drive.WantedBy(), nil, how)
		local title = texts(bob)
		eq(title, "Closed", how .. ": a window of their own")
		eq(bob.W.Drive.IsCaptain(), true, how)
		T.clean(w)
	end
end)

test("clicker window: Stop helping, and the window does not ask at once to help again", function()
	local w, ana, bob = world({ old = true })
	open(w, ana)
	pressYes(w, bob)
	bob.W.Drive.LeaveCrew()
	w:advance(1)
	ana.W.Drive.SendCrew()
	w:advance(2)
	eq(bob.W.Drive.WantedBy(), nil)
	T.clean(w)
end)

test("clicker window: the driver takes them off the list: nobody's clicker any more", function()
	local w, ana, bob = world({ old = true, open = false })
	w:advance(8)
	eq(bob.W.Drive.WantedBy(), key(ANA), "closed too, the list says whose clicker they are")
	eq(cards(bob), 0, "but no card comes while the driver is closed")
	ana.W.Drive.RemoveCrew(BOB)
	w:advance(2)
	eq(bob.W.Drive.WantedBy(), nil)
	T.clean(w)
end)

test("clicker window: they came with a driver on their own list by a click of an earlier evening: still a clicker's window", function()
	local w, ana, bob = world({ old = true })
	bob.W.Drive.AddPlainHelper(ANA, "lock")
	bob.W.Drive.AddPlainHelper(CAM)
	open(w, ana)
	asks(w, bob, "before the Yes")
	pressYes(w, bob)
	clicks(w, bob, "after it")
	T.clean(w)
end)

test("clicker window: whose messages do leave: the same window, the same Yes, and the driver's list says they are linked", function()
	for _, class in ipairs({ "WARLOCK", "MAGE" }) do
		local w, ana, bob, cam = world({ old = true, sends = true, class = class })
		open(w, ana)
		for _, c in ipairs({ bob, cam }) do
			eq(c.W.Drive.WantedBy(), key(ANA), class)
			offersNobody(w, c, class)
			eq(c.W.Drive.AnswerOffer(ANA, true), true)
		end
		w:advance(3)
		clicks(w, bob, class)
		for _, n in ipairs({ BOB, CAM }) do eq(ana.W.Drive.Unlinked(key(n)), false, class .. ": " .. n .. " is linked") end
		driverSame(ana, class)
		eq(#w.violations, 0, T.list(w.violations))
		T.clean(w)
	end
end)

test("clicker window: two real drivers in one group: each with a crew of their own here, or open, keeps a driver's window", function()
	local w, ana, bob, cam = world({ old = true, can = true, level = 40, sends = true })
	-- Bob has Cam in a crew of his own
	bob.W.Drive.AddPlainHelper(CAM, "lock")
	open(w, ana)
	eq(bob.W.Drive.WantedBy(), nil, "a crew of his own stands here")
	eq(texts(bob), "Closed")
	eq(bob.W.Driver.Role(), "driver")
	T.clean(w)
	w, ana, bob = world({ old = true, can = true, level = 40 })
	bob.crewRule = false
	eq(bob.W.Drive.SetOpen(true) ~= false, true, "Bob opens alone")
	open(w, ana)
	eq(bob.W.Drive.WantedBy(), nil, "open")
	eq(bob.W.Drive.IsOpen(), true)
	T.clean(w)
	-- a Warlock who can summon and says Yes keeps the summoner's window
	w, ana, bob = world({ old = true, can = true, level = 40 })
	open(w, ana)
	eq(bob.W.Drive.AnswerOffer(ANA, true), true)
	w:advance(1)
	eq(bob.W.Drive.OnlyClicks(), false)
	eq(bob.W.Drive.Role(), "driver")
	T.clean(w)
end)

test("clicker window: nobody is asked by itself in raid summons, while closed, when blocked, or by a window that is not their driver's", function()
	local w, ana, bob = world({ old = true })
	w:advance(30)
	eq(sent(w, ANA, "TO", BOB), 0, "closed")
	T.clean(w)
	w, ana, bob = world({ old = true })
	ana.W.Drive.db.blocklist[key(BOB)] = { reason = "by hand", at = 1, hand = true }
	ana.W.Drive.SetOpen(true)
	w:advance(30)
	eq(sent(w, ANA, "TO", BOB), 0, "blocked")
	eq(sent(w, ANA, "TO", CAM), 1, "the other one is")
	T.clean(w)
	w, ana, bob = world({ old = true })
	ana.W.Drive.SetMode("raid")
	ana.W.Drive.SetOpen(true)
	w:advance(30)
	eq(sent(w, ANA, "TO", BOB), 0, "raid summons")
	T.clean(w)
end)

test("clicker window: a crew that is linked hears nothing more than before", function()
	local w, ana, bob, cam = world({ sends = true, class = "MAGE" })
	take(w, ana)
	w:advance(2)
	for _, c in ipairs({ bob, cam }) do c.W.Drive.AnswerOffer(ANA, true) end
	open(w, ana)
	w:advance(20)
	local n = sent(w, ANA, "CRW")
	w:advance(300)
	eq(sent(w, ANA, "CRW"), n, "no list is said again")
	T.clean(w)
end)
