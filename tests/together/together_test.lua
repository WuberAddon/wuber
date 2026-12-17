-- What the 2.8 lines do to each other when several of them show at once ("Can riders see you?", the line while Wuber is off its own
-- channel, "Where to drive now", the checks before a summon, the quiet rules). Riders come first: a waiting rider never moves down
-- for any of them, and no check costs the driver a second click. Everything is read off the screen.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA = T.ANITA
local FULL = "Too many chat channels for Wuber. Leave one: type /leave and its number."
local NOBODY = "No driver heard there right now"

local function sees(a, text)
	for _, t in ipairs(a:visibleTexts()) do if t:find(text, 1, true) then return true end end
	return false
end

-- a driver with the console up; riders: how many wait
local function console(open, riders)
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity", saved = { Wuber = { chars = { [ANITA:lower()] = { captain = "", wizard = true, crew = {} } } } } })
	T.settle(w)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.db.holdTip, W.db.coach = true, true
	W.Char().frontDoor = true
	local st = { open = open, full = false }
	DR.IsOpen = function() return st.open end
	W.ChannelNote = function() if st.full then return W.L[FULL], "full" end end
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local cs = {}
	for i, name in ipairs({ "Dan Rider", "Eve Night", "Gus Hill" }) do
		if i <= riders then cs[i] = { name = name, key = name:lower(), state = "queued", at = -10 * i, wantsPrice = true } end
	end
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	local function draw() D.RefreshNow() w:advance(1) D.RefreshNow() end
	draw()
	return w, a, W, DR, D, st, draw
end

for _, open in ipairs({ true, false }) do
	test("together: the line about Wuber's channel never moves a waiting rider down (" .. (open and "open" or "closed") .. ")", function()
		for _, oldFiles in ipairs({ false, true }) do -- (oldFiles: after a /reload with the old file list there is no "Can riders see you?")
			local w, a, W, DR, D, st, draw = console(open, 3)
			if oldFiles then D.DrawReach = nil draw() end
			local v = D.ui.console
			local before = {}
			for i = 1, 3 do
				ok(v.rows[i] and v.rows[i]:IsShown(), "setup: rider " .. i .. " is listed")
				before[i] = v.rows[i]:GetTop()
			end
			st.full = true
			draw()
			for i = 1, 3 do eq(v.rows[i]:GetTop(), before[i], "rider " .. i .. " has not moved") end
			T.clean(w)
		end
	end)
end

test("together: with nobody waiting the closed console does say it is off the channel", function()
	local w, a, W, DR, D, st, draw = console(false, 0)
	st.full = true
	draw()
	ok(sees(a, FULL), "the line")
	T.clean(w)
end)

-- the real channels (no stubs): an Open driver whose chat list is full, or who is kept off the channel
for _, case in ipairs({ { "full", "Your chat has too many channels" }, { "kept off", "Type /join " } }) do
	test("together: while Open the channel trouble is said once, by \"Can riders see you?\" (" .. case[1] .. ")", function()
		local w = T.newWorld()
		w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
		local c = T.driver(w, ANITA, case[1] == "full" and { channels = 0 } or nil)
		if case[1] == "full" then
			c.player.channels = {}
			for i = 1, 20 do c.player.channels[i] = { index = i, name = (i == 1 and "General") or (i == 2 and "Trade") or ("Friends" .. i) } end
		else
			c.joinFails, w.joinFails = true, true
		end
		T.settle(w, 10)
		T.goOnline(c)
		c.W.UI.Toggle(true)
		c.W.UI.SelectTab("Drive")
		w:advance(130)
		ok(c.W.ChannelNote() ~= nil, "setup: Wuber is off its channel")
		ok(sees(c, "You're not on the riders' channel"), "the row says it")
		ok(sees(c, case[2]), "and what to do")
		ok(not sees(c, FULL) and not sees(c, "Wuber isn't on its channel"), "the line does not say it again")
		T.clean(w)
	end)
end

local function wish(w, who, place) w:inject(who, "W~1~" .. place .. "~6000~H~30", "CHANNEL") end

test("together: where to drive now says what Wuber heard, and is silent while Wuber is off its channel or a rider's card is up", function()
	local w, a, W, DR, D, st, draw = console(false, 0)
	for _, r in ipairs({ "Dan Rider", "Eva Rider" }) do
		w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" })
		wish(w, r, "Gadgetzan")
	end
	w:advance(2)
	draw()
	ok(sees(a, NOBODY), "what it heard")
	ok(not sees(a, "Nobody summons there right now"), "never that nobody summons")
	st.full = true
	draw()
	ok(sees(a, FULL) and not sees(a, NOBODY), "off the channel Wuber hears nobody anywhere: it does not say where nobody drives")
	st.full = false
	draw()
	ok(sees(a, NOBODY), "back on it: said again")
	DR.LeftEarlyList = function() return { { key = "dan moss", name = "Dan Moss", why = "left" } } end
	draw()
	ok(not sees(a, NOBODY), "a card about a rider who left: the page is about them")
	T.clean(w)
end)

-- a crew of three Warlocks with Dan in the group, next to summon
local ANA, BEA, CAL, SPOT = "Ana Smith", "Bea Jones", "Cal Brown", "Undercity"
local function crew(greeting)
	local w = H.NewWorld({ restricted = true })
	local names = { ANA, BEA, CAL }
	local function saved(me)
		local list = {}
		for _, n in ipairs(names) do if n ~= me then list[#list + 1] = { name = n, role = "lock", app = true } end end
		return { Wuber = { chars = { [me:lower()] = { crew = list, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local c = {}
	for _, n in ipairs(names) do c[n] = w:addClient(n, { spot = SPOT, class = "WARLOCK", saved = saved(n) }) end
	w:group(names)
	w:advance(1)
	local ana = c[ANA]
	if greeting then
		local text = ana.W.Drive.Text
		ana.W.Drive.Text = function(kind, ...) if kind == "greet" then return greeting end return text(kind, ...) end
	end
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	w:addBot("Dan Miller")
	w:botWhisper("Dan Miller", ana, "summon pls")
	w:advance(3.5)
	return w, ana, ana.env.WuberDriveButton, c
end

test("together: on a mount the summon never takes one click more, however long the greeting is", function()
	for n = 150, 190, 5 do
		local w, ana, b = crew(("x"):rep(n))
		ok(tostring(b:GetAttribute("macrotext")):find("/cast ", 1, true), n .. ": setup: on foot one click greets and casts")
		ana.mounted = true
		w:advance(1.2)
		local macro = tostring(b:GetAttribute("macrotext"))
		ok(macro:find("/cast ", 1, true), n .. ": mounted: the same click still casts: " .. macro)
		ok(#macro <= 255, n .. ": and fits")
		eq(b.sub:GetText():find("dismounts", 1, true) ~= nil, macro:find("/dismount", 1, true) ~= nil, n .. ": the button says it dismounts only when it does")
		T.clean(w)
	end
end)

test("together: the button says a rider is dead and the rider's row does not call them ready to summon", function()
	local w, ana, b = crew()
	local c = ana.W.Drive.customers["dan miller"]
	local D = ana.W.Driver
	eq((D.Describe(c)), "ready to summon", "alive")
	w:player("Dan Miller").dead = true
	w:advance(1.2)
	eq(b.sub:GetText(), "they are dead: no summon can reach them", "the button")
	ok(not (D.Describe(c)):find("summon", 1, true), "the row: " .. tostring((D.Describe(c))))
	w:player("Dan Miller").dead = nil
	w:advance(1.2)
	eq((D.Describe(c)), "ready to summon", "alive again")
	T.clean(w)
end)

-- two Warlocks, two clickers, two riders in the group; "Take the next rider while one is on the way" on
test("together: the second Warlock's next summon is offered at once and cast with one click, whatever the checks say", function()
	local BOB, CAM, DAN, EVE = "Bob Helper", "Cam Helper", "Dan Miller", "Eve Moss"
	for what, trouble in pairs({
		nothing = function() end,
		["not enough mana for the summon"] = function(_, bea) bea.noMana = true end,
		["stand still to cast"] = function(_, bea) bea.moving = true end,
		["click: dismounts, targets and casts"] = function(_, bea) bea.mounted = true end,
	}) do
		local w = H.NewWorld({})
		w.helperEvents = false
		local function client(me, other)
			local list = { { name = other, role = "lock", app = true }, { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } }
			return w:addClient(me, { spot = SPOT, class = "WARLOCK", shards = 10,
				saved = { Wuber = { chars = { [me:lower()] = { crew = list, captain = me == ANA and "" or ANA, wizard = true } } } } })
		end
		local ana, bea = client(ANA, BEA), client(BEA, ANA)
		for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
		for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "ROGUE" }) end
		w:group({ ANA, BEA, BOB, CAM, DAN, EVE })
		w:advance(1)
		ana.W.Drive.SetOpen(true)
		ana.W.Drive.SetOpt("takeNextRider", true)
		w:advance(3)
		for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
		w:advance(1)
		trouble(w, bea)
		ana.W.Drive.Button.Refresh()
		ana:clickOn(ana.env.WuberDriveButton)
		w:advance(2)
		bea.W.Drive.Button.Refresh()
		local b = bea.env.WuberDriveButton
		eq(b.title:GetText(), "Summon Eve", what .. ": offered while the first portal is up")
		if what ~= "nothing" then ok(b.sub:GetText():find(what, 1, true), what .. ": said: " .. b.sub:GetText()) end
		bea:clickOn(b)
		w:advance(2)
		eq(w.casts, 2, what .. ": one click, the second cast")
		eq(b.title:GetText(), "Summoning Eve", what .. ": casting")
		T.clean(w)
	end
end)

test("together: a rider heard on WuberNet is no proof that riders on the faction channel see this driver", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Undercity" })
	w:advance(30)
	d.W.net.riderAskAt = nil
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, "Q~1~~~", "CHANNEL", "Dan Rider", nil, nil, 5, "WuberNet")
	eq(d.W.net.riderAskAt, nil, "WuberNet: no proof")
	d:fire("CHAT_MSG_ADDON", d.W.PREFIX, "Q~1~~~", "CHANNEL", "Dan Rider", nil, nil, 5, "WuberRideH")
	ok(d.W.net.riderAskAt ~= nil, "the riders' channel: proof")
	T.clean(w)
end)

local L = assert(loadfile(T.dir .. "/mayopen/lib.lua"))(T)

test("together: news held back from before the names were hidden for a stream is never shown on the stream", function()
	local w, c = L.settled()
	L.noNews(w, c)
	w:advance(5)
	c.player.instance = "party"
	c.W.UI.Toast("Mia is online", "favonline")
	w:advance(2)
	c.W.db.streamHide = true
	c.W.UI.Toast("Driver 2 is online", "favonline")
	c.player.instance = nil
	local mia, two
	for _ = 1, 30 do
		w:advance(0.5)
		mia, two = mia or sees(c, "Mia is online"), two or sees(c, "Driver 2 is online")
	end
	ok(not mia, "the note with the real name is dropped")
	ok(two, "the one written since then shows")
	T.clean(w)
end)
