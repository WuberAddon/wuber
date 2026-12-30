-- Who said Yes to clicking has a window that says what to do, and none of the driver's buttons. A Warlock in the crew keeps the driver's
-- window. The open driver's big button in Simple says the price and the place, no whisper word.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOCK, AXE, OAK = "New Lock", "Annika Axe", "Borisa Oak"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
-- a driver, and two of the crew: Annika with Wuber (a Warrior, or class), Borisa without
local function crew(o)
	local w = T.newWorld()
	local function saved(me)
		local list = {}
		for _, c in ipairs({ { LOCK, "lock" }, { AXE, o.class == "WARLOCK" and "lock" or "helper" }, { OAK, "helper" } }) do
			if c[1] ~= me then list[#list + 1] = { name = c[1], role = c[2], app = c[1] ~= OAK } end
		end
		return { Wuber = { chars = { [key(me)] = { crew = list, captain = me ~= LOCK and LOCK or "", wizard = true, welcomed = true } } } }
	end
	local d = w:addClient(LOCK, { spot = "Ratchet", class = "WARLOCK", shards = 5, simple = true, saved = saved(LOCK) })
	local a = w:addClient(AXE, { spot = "Ratchet", class = o.class or "WARRIOR", simple = o.simple ~= false, saved = saved(AXE) })
	w:addBot(OAK, { spot = "Ratchet", class = "MAGE" })
	w:group({ LOCK, AXE, OAK })
	w:advance(5)
	if o.open ~= false then
		ok(d.W.Drive.SetOpen(true), "control: the driver opens")
		w:advance(6)
	end
	return w, d, a, a.W.Drive
end
local function words(a)
	local b, m = a.env.WuberDriveButton, a.env.WuberDriveMini
	ok(b and b:IsVisible(), "control: the big button shows")
	ok(m and m:IsVisible(), "control: with its small window")
	return b.title.wuberText, b.sub.wuberText, m
end
local function shown(m)
	local out = {}
	for _, k in ipairs({ "pause", "close", "skip", "gift", "stop", "main" }) do if m[k]:IsVisible() then out[#out + 1] = k end end
	return table.concat(out, " ")
end

test("v300 clicker: the window of somebody who said Yes says wait here, with Stop helping and Main window alone", function()
	local w, d, a, DR = crew({})
	eq(DR.OnlyClicks(), true, "control")
	local title, sub, m = words(a)
	eq(title, "Wait here")
	eq(sub, "click the portal when it opens")
	eq(shown(m), "stop main")
	eq(m.stop.label.wuberText, "Stop helping")
	ok(not m.fuel:IsVisible() and not m.openHeader:IsVisible(), "no shards and no YOU ARE OPEN")
	-- a rider comes and goes through a whole summon
	w:addBot("Dan Rider", { spot = "Orgrimmar" })
	w:botWhisper("Dan Rider", d, "summon pls")
	w:advance(5)
	title = words(a)
	eq(title, "New Lock summons Dan", "who is summoned")
	eq(m.rows[1]:IsVisible(), false, "no rider's row to mind in Simple")
	d:clickOn(d.env.WuberDriveButton)
	w:advance(1)
	eq(words(a), "CLICK THE PORTAL", "the one thing to do")
	eq(#w.violations, 0, T.list(w.violations))
	T.clean(w)
end)

test("v300 clicker: Stop helping asks once more, then leaves the crew; a driver paused or closed is no riddle", function()
	local w, d, a, DR = crew({})
	local _, _, m = words(a)
	d.W.Drive.SetPaused(true)
	w:advance(3)
	local title, sub = words(a)
	eq(title, "Wait here", "not: tap Resume")
	eq(sub, "click the portal when it opens")
	d.W.Drive.SetPaused(false)
	w:advance(2)
	a:clickOn(m.stop)
	w:advance(1)
	eq(DR.IsCaptain(), false, "one click only asks")
	eq(m.stop.label.wuberText, "Click again to leave")
	a:clickOn(m.stop)
	w:advance(1)
	eq(DR.OnlyClicks(), false, "out of the crew")
	eq(DR.char().captain, "")
	T.clean(w)
	local w2, _, a2 = crew({ open = false })
	eq(a2.W.Drive.Plan().title, "Wait here")
	eq(a2.W.Drive.Plan().sub, "your driver is closed right now")
	eq(a2.W.Drive.Plan().turnOn, nil, "nothing of theirs to open")
	T.clean(w2)
end)

test("v300 clicker: a Warlock in the crew keeps the driver's window; so does the driver", function()
	local w, d, a, DR = crew({ class = "WARLOCK" })
	eq(DR.OnlyClicks(), false)
	eq(d.W.Drive.OnlyClicks(), false)
	for _, c in ipairs({ a, d }) do
		local _, _, m = words(c)
		eq(shown(m), "pause close skip gift main", c.player.name)
	end
	T.clean(w)
end)

test("v300 clicker: in Advanced the clicker's window lists the riders, still without the driver's buttons", function()
	local w, d, a = crew({ simple = false })
	w:addBot("Dan Rider", { spot = "Orgrimmar" })
	w:botWhisper("Dan Rider", d, "summon pls")
	w:advance(6)
	local _, _, m = words(a)
	eq(shown(m), "stop main")
	T.clean(w)
end)

test("v300 big button: the open driver's line in Simple is the price and the place; the whisper word is Advanced's", function()
	for _, simple in ipairs({ true, false }) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = simple })
		w:advance(5)
		T.goOnline(a, { price = 10000 })
		local p = a.W.Drive.Plan()
		eq(p.title, "Open · waiting for riders")
		eq(p.sub, simple and "1g to Undercity" or "1g to Undercity · whisper word: summon")
		T.clean(w)
	end
end)
