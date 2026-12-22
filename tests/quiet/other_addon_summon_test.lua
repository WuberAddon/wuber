-- (2.9.5) Leatrix Plus and Naowh Forever can accept a summon by themselves. A rider who switched Wuber's auto-accept off is told once,
-- when a ride is booked or the summon is up, and where to switch it off; their settings are never written.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function readonly(t)
	return setmetatable({}, { __index = t, __newindex = function() error("Wuber wrote to another addon's table") end })
end
local function leatrix(c, value)
	c.addons[#c.addons + 1] = "Leatrix_Plus"
	c.env.LeaPlusDB = readonly({ AutoAcceptSummon = value })
end
local function naowh(c, set, pad)
	c.addons[#c.addons + 1] = "NaowhForever_QoL"
	c.env.NaowhForever = readonly({
		QoLSettings = readonly({ Get = function(k) if set[k] == nil then error("no switch " .. tostring(k)) end return set[k] end }),
		GamepadStandDown = function() return pad == true end,
	})
end

-- a rider with a requested ride; every toast text shown is written down
local function world(autoAccept)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000, lockEngine = true })
	T.netOnly(a)
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	local own = {}
	for i, n in ipairs(r.addons) do own[i] = n end
	r.addons = own
	r.W.db.autoAccept = autoAccept == true
	T.goOnline(a)
	T.settle(w, 2)
	w:advance(15)
	local notes, toast = {}, r.W.UI.Toast
	r.W.UI.Toast = function(text, kind, ...)
		local t = toast(text, kind, ...)
		if kind == "autosummon" and t then notes[#notes + 1] = text end
		return t
	end
	return w, a, r, notes
end
local function book(w, a, r)
	T.requestVia(r, a.player.name)
	w:inject(T.ANITA, "A~1~" .. r.W.ride.id .. "~5000~5", "WHISPER", r)
	w:advance(0.5)
	eq(r.W.ride.state, "accepted", "setup: booked")
end

test("other addon's summons: Leatrix Plus on, Wuber's auto-accept off: told once, after the booking, with the way to switch it off", function()
	local w, a, r, notes = world()
	leatrix(r, "On")
	w:advance(30)
	eq(#notes, 0, "nothing before a ride")
	book(w, a, r)
	w:advance(3)
	eq(#notes, 0, "the ride's own note first")
	w:advance(12)
	eq(#notes, 1, "told")
	ok(notes[1]:find("Leatrix Plus", 1, true), "names the addon: " .. notes[1])
	ok(notes[1]:find("/ltp > Automation > Accept summon", 1, true), "and the place: " .. notes[1])
	w:advance(40)
	r.W.Fire("RIDE", r.W.ride)
	w:advance(40)
	eq(#notes, 1, "once")
	eq(r.W.db.summonTold.leatrix, r.W.Me(), "remembered for the next login")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("other addon's summons: Naowh Forever on: told with its own path; both on: one note each, never at the same time", function()
	local w, a, r, notes = world()
	naowh(r, { enabled = true, acceptSummons = true })
	leatrix(r, "On")
	book(w, a, r)
	w:advance(12)
	eq(#notes, 1, "one first")
	ok(notes[1]:find("Naowh Forever", 1, true) and notes[1]:find("/naowh > Dungeons & Groups > Group Tools > Accept Summons", 1, true), notes[1])
	w:advance(20)
	eq(#notes, 2, "then the other")
	ok(notes[2]:find("Leatrix Plus", 1, true), notes[2])
	T.clean(w)
end)

test("other addon's summons: the summon arriving starts it when nothing was said at the booking", function()
	local w, a, r, notes = world()
	book(w, a, r)
	w:advance(15)
	eq(#notes, 0, "no such addon yet")
	naowh(r, { enabled = true, acceptSummons = true })
	r:fire("CONFIRM_SUMMON")
	w:advance(0.5)
	eq(r.W.ride.state, "portal", "setup: the summon is up")
	eq(#notes, 0, "the Accept the summon note stays first")
	w:advance(8)
	eq(#notes, 1, "told")
	T.clean(w)
end)

test("other addon's summons: a note the ride's own news pushed off is said again; one that was read is not", function()
	local w, a, r, notes = world()
	leatrix(r, "On")
	book(w, a, r)
	local guard = 0
	while #notes == 0 and guard < 40 do w:advance(0.5) guard = guard + 1 end
	eq(#notes, 1, "up")
	r.W.UI.Toast("Anita invited you. Accept the invite.", "info")
	w:advance(20)
	eq(#notes, 2, "again after the ride's note")
	w:advance(40)
	eq(#notes, 2, "then never again")
	T.clean(w)
end)

test("other addon's summons: silent when Wuber's auto-accept is on, their switch is off, or they are absent or changed", function()
	local cases = {
		{ "Wuber's auto-accept on", true, function(r) leatrix(r, "On") end },
		{ "Leatrix off", false, function(r) leatrix(r, "Off") end },
		{ "Leatrix table of another shape", false, function(r) leatrix(r, { "On" }) end },
		{ "Leatrix table gone", false, function(r) leatrix(r, "On") r.env.LeaPlusDB = "x" end },
		{ "a saved table with the addon not loaded", false, function(r) r.env.LeaPlusDB = { AutoAcceptSummon = "On" } end },
		{ "Naowh switch off", false, function(r) naowh(r, { enabled = true, acceptSummons = false }) end },
		{ "Naowh module off", false, function(r) naowh(r, { enabled = false, acceptSummons = true }) end },
		{ "Naowh stands down on a gamepad", false, function(r) naowh(r, { enabled = true, acceptSummons = true }, true) end },
		{ "Naowh's switch renamed (its Get raises)", false, function(r) naowh(r, { enabled = true }) end },
		{ "Naowh without settings", false, function(r) naowh(r, {}) r.env.NaowhForever = {} end },
		{ "neither addon", false, function() end },
	}
	for _, c in ipairs(cases) do
		local w, a, r, notes = world(c[2])
		c[3](r)
		book(w, a, r)
		w:advance(25)
		eq(#notes, 0, c[1])
		eq(#w.errors, 0, c[1] .. ": " .. table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

test("other addon's summons: switched off and on again later, it is said again", function()
	local w, a, r, notes = world()
	local set = { enabled = true, acceptSummons = false }
	naowh(r, set)
	r.W.db.summonTold = { naowh = r.W.Me() }
	book(w, a, r)
	w:advance(10)
	eq(#notes, 0, "off: nothing to say")
	set.acceptSummons = true
	r.W.Fire("RIDE", r.W.ride)
	w:advance(15)
	eq(#notes, 1, "on again: said")
	T.clean(w)
end)

test("other addon's summons: a character without the addon does not make the rider hear it again", function()
	local w, a, r, notes = world()
	r.W.db.summonTold = { naowh = r.W.Me(), leatrix = r.W.Me() }
	book(w, a, r)
	w:advance(10)
	naowh(r, { enabled = true, acceptSummons = true })
	leatrix(r, "On")
	r.W.Fire("RIDE", r.W.ride)
	w:advance(20)
	eq(#notes, 0, "told before, on another character")
	T.clean(w)
end)

test("other addon's summons: a cinematic holds it and it still comes only once", function()
	local w, a, r, notes = world()
	leatrix(r, "On")
	book(w, a, r)
	w:advance(1) -- (the ride's own note is out)
	r.env.CinematicFrame = { IsShown = function() return true end }
	w:advance(20)
	r.env.CinematicFrame = { IsShown = function() return false end }
	w:advance(45)
	eq(#notes, 1, "once, after it")
	T.clean(w)
end)

test("other addon's summons: it waits while an NPC window hides the interface", function()
	local w, a, r, notes = world()
	leatrix(r, "On")
	r.env.DUIQuestFrame = { IsShown = function() return true end }
	book(w, a, r)
	w:advance(20)
	eq(#notes, 0, "nobody could see it")
	r.env.DUIQuestFrame = nil
	w:advance(3)
	eq(#notes, 1, "shown after the talk")
	T.clean(w)
end)

test("other addon's summons: another character whose own profile has the switch off does not make the rider hear it again", function()
	local w, a, r, notes = world()
	local set = { enabled = true, acceptSummons = false }
	naowh(r, set)
	r.W.db.summonTold = { naowh = "Someone Else" } -- told on another character (Naowh Forever keeps a profile per character)
	book(w, a, r)
	w:advance(10)
	set.acceptSummons = true
	r.W.Fire("RIDE", r.W.ride)
	w:advance(20)
	eq(#notes, 0, "told once, on the other character")
	eq(r.W.db.summonTold.naowh, "Someone Else", "and still remembered")
	T.clean(w)
end)

test("other addon's summons: the note never lies over the game's own summon box, also when the box opens under it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = "ruRU" }) -- (the tallest note)
	w:advance(15)
	local W, env = r.W, r.env
	local t = W.UI.Toast(W.Lf("%s accepts summons for you. To check the fare first, switch that off: %s", "Naowh Forever",
		"/naowh > Dungeons & Groups > Group Tools > Accept Summons"), "autosummon")
	ok(t, "setup: the note is up")
	w:advance(1)
	-- the game's box: top centre, 135 under the screen's top
	local box = env.CreateFrame("Frame", "StaticPopup1", env.UIParent)
	box:SetSize(320, 100)
	box:SetPoint("TOP", env.UIParent, "TOP", 0, -135)
	box:Show()
	w:advance(2)
	ok(t:IsShown(), "setup: still up")
	local apart = t:GetBottom() >= box:GetTop() or t:GetTop() <= box:GetBottom() or t:GetLeft() >= box:GetRight() or t:GetRight() <= box:GetLeft()
	ok(apart, ("the note (bottom %.0f) clear of the box (top %.0f)"):format(t:GetBottom(), box:GetTop()))
	T.clean(w)
end)
