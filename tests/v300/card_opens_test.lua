-- The big card on the Drive page does what it says: a mouse click on "Closed" opens and one on "Paused" goes on, by the same checks as the
-- small Open and Resume buttons. Never a key, never in a fight, and that click casts, invites and whispers nothing. Closed and refused, the
-- card says why.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o.simple, shards = o.shards })
	w:advance(15)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	return w, a, a.W.Drive, a.env.WuberDriveButton
end
-- the button beside its small window, the phone shut
local function float(w, a)
	a.W.Drive.Button.KeepClosed(true)
	a.W.UI.Toggle(false)
	w:advance(2)
	ok(a.W.Drive.Button.Floating(), "control: the button floats")
	ok(a.env.WuberDriveMini:IsVisible(), "control: with its small window")
end
local function shut(w, DR)
	DR.SetOpen(false)
	w:advance(1)
	eq(DR.IsOpen(), false, "control: closed")
end
local function plain(fs) return fs.wuberText or fs:GetText() end
-- what the game was told to do since the last look
local function sent(w)
	return #w.macros + w.casts + #w.whispers + #w.invites
end

for _, place in ipairs({ "docked", "floating" }) do
	test("v300 card: a click on Closed opens, one on Paused goes on, " .. place, function()
		local w, a, DR, b = driver()
		shut(w, DR)
		if place == "floating" then float(w, a) end
		eq(plain(b.title), "Closed")
		eq(plain(b.sub), "Click here to start taking riders")
		local before = sent(w)
		eq(a:clickOn(b), b, "control: the card takes the click")
		eq(DR.IsOpen(), true, "open")
		eq(sent(w), before, "nothing cast, invited or whispered")
		w:advance(2)
		DR.SetPaused(true)
		w:advance(1)
		eq(plain(b.title), "Paused")
		eq(plain(b.sub), "Click here to take riders again")
		a:clickOn(b)
		eq(DR.IsPaused(), false, "goes on")
		eq(DR.IsOpen(), true, "and is still open")
		eq(#w.violations, 0, T.list(w.violations))
		T.clean(w)
	end)
end

test("v300 card: a key never opens and never resumes, nor does a click in a fight", function()
	local w, a, DR, b = driver()
	DR.SetKey("F6")
	w:advance(1)
	shut(w, DR)
	ok(a:pressKey("F6"), "control: the key clicks the button")
	w:advance(1)
	eq(DR.IsOpen(), false, "the key does not open")
	a:moveMouse(select(1, b:GetCenter()), select(2, b:GetCenter()))
	a:pressKey("F6")
	eq(DR.IsOpen(), false, "nor with the mouse resting on the card")
	-- a mouse click somewhere else, then the key
	a:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
	a:fire("GLOBAL_MOUSE_UP", "LeftButton")
	w:advance(1)
	a:pressKey("F6")
	eq(DR.IsOpen(), false, "nor after a press that is over")
	w:enterCombat(a)
	w:advance(1)
	a:clickOn(b)
	eq(DR.IsOpen(), false, "a mouse click in a fight does nothing")
	w:leaveCombat(a)
	w:advance(1)
	DR.SetOpen(true)
	DR.SetPaused(true)
	w:advance(1)
	a:pressKey("F6")
	eq(DR.IsPaused(), true, "the key does not resume")
	a:clickOn(b)
	eq(DR.IsPaused(), false, "control: the mouse does")
	T.clean(w)
end)

test("v300 card: the click that opens does no more: a double click casts nothing, and words that have just changed open nothing", function()
	local w, a, DR, b = driver()
	T.goOnline(a, { price = 10000 })
	w:addBot("Dan Rider")
	w:botWhisper("Dan Rider", a, "summon pls")
	w:advance(4)
	eq(plain(b.title), "Summon Dan", "control: a rider is next")
	DR.SetOpen(false)
	w:advance(1)
	eq(plain(b.title), "Closed", "control")
	local casts = w.casts
	a:clickOn(b)
	eq(DR.IsOpen(), true, "open")
	local title = plain(b.title)
	a:clickOn(b)
	eq(DR.cast, nil, "the second click of a double click casts nothing (the card says " .. tostring(title) .. ")")
	eq(w.casts, casts, "no cast")
	-- the words change under the finger: closed by itself a moment ago
	w:advance(2)
	DR.SetOpen(false)
	DR.Button.Refresh()
	a:clickOn(b)
	eq(DR.IsOpen(), false, "nobody read Closed yet")
	w:advance(1)
	a:clickOn(b)
	eq(DR.IsOpen(), true, "now they did")
	T.clean(w)
end)

test("v300 card: paused by itself for a reason that still holds: the card says the reason, and a click does not resume", function()
	local w, a, DR, b = driver()
	DR.SetOpen(true)
	DR.SetPaused(true)
	local why = "away" -- (stub: how the game says Away is tests/drive's)
	local line = DR.AutoPauseLine
	DR.AutoPauseReason = function() return why end
	DR.Changed()
	w:advance(1)
	eq(plain(b.title), line(), "the reason")
	ok(plain(b.sub) ~= "Click here to take riders again", "and nothing to click")
	a:clickOn(b)
	eq(DR.IsPaused(), true, "still paused")
	why = nil
	DR.Changed()
	w:advance(1)
	eq(plain(b.title), "Paused", "the reason is gone")
	a:clickOn(b)
	eq(DR.IsPaused(), false)
	T.clean(w)
end)

test("v300 card: closed and refused, the card says why, and the click says it with the buttons that help", function()
	local w, a, DR, b = driver()
	shut(w, DR)
	DR.CrewStops = function() return true end -- (stub: nobody of the crew is here)
	DR.Changed()
	w:advance(1)
	eq(plain(b.sub), DR.CrewLine(), "docked: the crew")
	local said
	local toast = a.W.UI.Toast
	a.W.UI.Toast = function(text, ...) said = text return toast(text, ...) end
	a:clickOn(b)
	eq(DR.IsOpen(), false, "the same checks as Open")
	eq(said, DR.CrewLine(), "and the same words")
	T.clean(w)
end)

test("v300 card: raid summons: the card starts them, and while Start is grey it says why", function()
	local w, a, DR, b = driver()
	shut(w, DR)
	DR.SetMode("raid")
	w:advance(1)
	eq(plain(b.title), "Raid summons stopped")
	eq(plain(b.sub), select(2, DR.CanRunRaid()), "alone: no raid to summon for")
	a:clickOn(b)
	eq(DR.IsOpen(), false)
	w:advance(1)
	w:addBot("Raider Ra", { spot = "Orgrimmar", class = "WARRIOR" })
	w:group({ T.ANITA, "Raider Ra" })
	w:advance(2)
	eq(plain(b.sub), "Click here to start raid summons")
	a:clickOn(b)
	eq(DR.IsOpen(), true, "started")
	w:advance(1)
	DR.SetPaused(true)
	w:advance(1)
	eq(plain(b.sub), "Click here to summon again")
	a:clickOn(b)
	eq(DR.IsPaused(), false)
	T.clean(w)
end)

test("v300 small window: closed with no crew here, its button brings the crew instead of a grey Open", function()
	local w, a, DR, b = driver()
	shut(w, DR)
	DR.CrewStops = function() return true end
	DR.CrewGuests = function() return nil end
	DR.Changed()
	float(w, a)
	local m = a.env.WuberDriveMini
	eq(plain(b.sub), "You need two others in your group to click the portal before you can open.", "no word of a Crew button that is not there")
	local crew = {}
	DR.Crew = function() return crew end
	DR.Changed()
	w:advance(6)
	eq(plain(m.close.label), "Crew", "nobody saved")
	ok(not m.close.inactive, "and it is not grey")
	crew = { { name = "Bea Friend", here = false } }
	DR.Changed()
	w:advance(6)
	eq(plain(m.close.label), "Invite my crew", "a saved friend who is not here")
	local n = #w.invites
	a:clickOn(m.close)
	eq(#w.invites, n + 1, "one invite")
	eq(w.invites[n + 1].to, "Bea Friend")
	crew = {}
	DR.Changed()
	w:advance(6)
	a:clickOn(m.close)
	w:advance(1)
	eq(a.W.UI.state.tab, "Drive", "with nobody saved it leads to the Drive tab")
	eq(a.W.Driver.sub, "crew", "to its Crew page")
	T.clean(w)
end)

test("v300 card: no Soul Shards with one Warlock says so, and nothing of another window", function()
	local w, a, DR, b = driver()
	T.goOnline(a, { price = 10000 })
	DR.CastOrder = function() return { a.W.myKey } end
	w:addBot("Dan Rider")
	w:botWhisper("Dan Rider", a, "summon pls")
	DR.Shards = function() return 0 end
	DR.Changed()
	w:advance(2)
	eq(plain(b.title), "You need a Soul Shard")
	eq(plain(b.sub), "Drain Soul a mob as it dies to make more.")
	DR.CastOrder = function() return { a.W.myKey, "bea lock" } end
	DR.Changed()
	w:advance(1)
	eq(plain(b.title), "You need a Soul Shard", "the other one cannot summon now")
	local can = DR.CanCast
	DR.CanCast = function(k) if k == "bea lock" then return true end return can(k) end
	DR.Changed()
	w:advance(1)
	eq(plain(b.sub), "summon Dan from another window", "with two Warlocks as before")
	T.clean(w)
end)
