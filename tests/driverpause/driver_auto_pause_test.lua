-- Pause driving when I am away, in an instance or on a flight: while the driver is AFK, inside an instance or on a
-- flight path, Wuber invites and whispers nobody by itself (a runtime pause, never saved); it carries on when the
-- driver is back. The setting "Pause driving when I am away, in an instance or on a flight" is on by default.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

-- an open driver whose AFK flag and flight a test sets: state.afk, state.taxi
local function openDriver(saved)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = saved })
	T.settle(w)
	local state = { afk = false, taxi = false }
	a.env.UnitIsAFK = function() return state.afk end
	a.env.UnitOnTaxi = function() return state.taxi end
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, state, (a.player and a.player.faction) or "Horde"
end

local function say(w, faction, text, name)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
	return name
end

-- what the driver did about one public line: invites, automatic whispers, and whether a lead was kept
local function publicOutcome(w, DR, faction, name, text)
	say(w, faction, text, name)
	return invitesTo(w, name), #w:whispersTo(name, "reply"), DR.customers[key(name)] ~= nil
end

test("driver pause 1: AFK pauses and clearing it resumes (public line: no invite, no whisper, no lead)", function()
	local w, a, DR, st, f = openDriver()
	local i, r, lead
	st.afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), "away", "AFK is the reason")
	i, r, lead = publicOutcome(w, DR, f, "Pat Two", "lf port uc")
	eq(i, 0, "AFK: not invited")
	eq(r, 0, "AFK: not whispered")
	eq(lead, false, "AFK: not kept as a lead (like a skipped low price)")
	st.afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), nil, "back: no reason")
	i = publicOutcome(w, DR, f, "Pat Three", "lf port uc")
	eq(i, 1, "back: invited again")
	T.clean(w)
end)

test("driver pause 2: an instance pauses (dungeon, raid, battleground, arena) and leaving it resumes", function()
	local w, a, DR, st, f = openDriver()
	for _, kind in ipairs({ "party", "raid", "pvp", "arena" }) do
		a.player.instance = kind
		a:fire("PLAYER_ENTERING_WORLD", false, false)
		eq(DR.AutoPauseReason(), "instance", kind .. ": paused")
	end
	local i, r, lead = publicOutcome(w, DR, f, "Pat Inst", "lf port uc")
	eq(i, 0, "instance: not invited")
	eq(r, 0, "instance: not whispered")
	eq(lead, false, "instance: no lead")
	a.player.instance = nil
	a:fire("PLAYER_ENTERING_WORLD", false, false)
	eq(DR.AutoPauseReason(), nil, "left the instance: no reason")
	eq(publicOutcome(w, DR, f, "Pat Out", "lf port uc"), 1, "left the instance: invited again")
	T.clean(w)
end)

test("driver pause 3: a flight pauses and landing resumes", function()
	local w, a, DR, st, f = openDriver()
	st.taxi = true
	w:advance(1.5) -- a flight has no event of its own: the queue timer sees it
	eq(DR.AutoPauseReason(), "flight", "on a flight path")
	eq(DR.AutoPauseLine(), "Paused: on a flight", "and the Drive screen says so")
	local i, r, lead = publicOutcome(w, DR, f, "Pat Fly", "lf port uc")
	eq(i, 0, "flight: not invited")
	eq(r, 0, "flight: not whispered")
	eq(lead, false, "flight: no lead")
	st.taxi = false
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "landed")
	eq(publicOutcome(w, DR, f, "Pat Land", "lf port uc"), 1, "landed: invited again")
	T.clean(w)
end)

test("driver pause 4: the one plain line, for each reason, and none when not paused or closed", function()
	local w, a, DR, st = openDriver()
	eq(DR.AutoPauseLine(), nil, "no line while driving")
	st.afk = true
	eq(DR.AutoPauseLine(), "Paused: away", "away")
	st.afk = false
	a.player.instance = "party"
	eq(DR.AutoPauseLine(), "Paused: in an instance", "instance")
	a.player.instance = nil
	st.taxi = true
	eq(DR.AutoPauseLine(), "Paused: on a flight", "flight")
	local plan = DR.Plan()
	eq(plan.title, "Paused: on a flight", "the Drive screen's title says it")
	DR.SetOpen(false)
	eq(DR.AutoPauseLine(), nil, "closed: nothing to pause, no line")
	T.clean(w)
end)

test("driver pause 5: the setting off means no pause", function()
	local w, a, DR, st, f = openDriver()
	DR.SetOpt("autoPause", false)
	st.afk = true
	a.player.instance = "raid"
	st.taxi = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(DR.AutoPauseReason(), nil, "off: no reason")
	eq(DR.AutoPauseLine(), nil, "off: no line")
	-- (an instance still stops the whisper by its own older rule; the invite is what shows the setting)
	eq(publicOutcome(w, DR, f, "Pat Off", "lf port uc"), 1, "off: still invited while AFK")
	T.clean(w)
end)

test("driver pause 6: saved data without the key gets on, a saved off stays off", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { drive = { opts = { autoReply = true } } } } })
	T.settle(w)
	eq(a.W.Drive.OPT_DEFAULTS.autoPause, true, "default on")
	eq(a.W.Drive.opts().autoPause, true, "an old db without the key gets on")
	local b = T.driver(w, T.BOB, { spot = "Undercity", saved = { Wuber = { drive = { opts = { autoPause = false } } } } })
	T.settle(w)
	eq(b.W.Drive.opts().autoPause, false, "a saved off stays off")
	T.clean(w)
end)

test("driver pause 7: the pause never touches what is saved", function()
	local w, a, DR, st = openDriver()
	local ch = DR.char()
	eq(ch.drive, true, "driving on before")
	eq(ch.paused, false, "not paused by hand before")
	st.afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(5)
	eq(DR.AutoPauseReason(), "away", "paused")
	eq(ch.drive, true, "driving still on (saved)")
	eq(ch.paused, false, "the hand pause is not set")
	eq(DR.IsPaused(), false, "the hand pause reads off")
	eq(DR.opts().autoPause, true, "the setting is untouched")
	st.afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(1)
	eq(ch.drive, true, "driving on after")
	eq(ch.paused, false, "still not paused by hand")
	T.clean(w)
end)

test("driver pause 8: a whisper request during the pause waits, and is invited by itself when the driver is back", function()
	local w, a, DR, st = openDriver()
	st.afk = true
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:addBot("Dan Miller", { spot = "Ratchet", acceptsInvites = false })
	a:chatEvent("CHAT_MSG_WHISPER", "summon pls", "Dan Miller")
	w:advance(3)
	eq(invitesTo(w, "Dan Miller"), 0, "paused: no invite")
	st.afk = false
	a:fire("PLAYER_FLAGS_CHANGED", "player")
	w:advance(3)
	eq(invitesTo(w, "Dan Miller"), 1, "back: the waiting rider is invited by itself")
	T.clean(w)
end)

test("driver pause 9: a clicker who is away still passes on who asks in chat (3.0.4), and the driver who is away pauses", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = T.BOB, role = "lock", app = true } }, captain = "", wizard = true },
	} } } })
	local helper = T.driver(w, T.BOB, { spot = "Undercity", saved = { Wuber = { chars = {
		[key(T.BOB)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	w:group({ T.ANITA, T.BOB })
	T.settle(w)
	local afk = false
	helper.env.UnitIsAFK = function() return afk end
	for _, d in ipairs({ lead, helper }) do d.W.Drive.opts().autoInvite, d.W.Drive.opts().watchPublic = true, true end
	lead.W.Drive.opts().autoPublic, helper.W.Drive.opts().autoPublic = true, false
	ok(lead.W.Drive.SetOpen(true), "leader open")
	ok(helper.W.Drive.SetOpen(true), "helper open")
	lead.W.Drive.SetBookOwn(helper.W.myKey, true) -- (2.9.6: the helper is the player's own window, marked on the Crew page)
	w:advance(3)
	local function heard(text, who, guid)
		w:addBot(who, { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
		helper:fire("CHAT_MSG_CHANNEL", text, who, "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, guid)
		w:advance(3)
	end
	afk = true
	helper:fire("PLAYER_FLAGS_CHANGED", "player")
	heard("lf port uc", "Awaya Relay", "Player-1-0021")
	eq(helper.W.Drive.AutoPauseReason(), nil, "a clicker's window does not pause for being away")
	eq(invitesTo(w, "Awaya Relay"), 1, "away clicker: the relay works")
	afk = false
	helper:fire("PLAYER_FLAGS_CHANGED", "player")
	heard("lf port uc", "Backa Relay", "Player-1-0022")
	eq(invitesTo(w, "Backa Relay"), 1, "back: the relay works")
	-- the driver is away, and so is the clicker: paused, as ever
	afk = true
	lead.env.UnitIsAFK = function() return true end
	lead:fire("PLAYER_FLAGS_CHANGED", "player")
	eq(lead.W.Drive.AutoPauseReason(), "away", "the driver's own pause stays")
	heard("lf port uc", "Nota Relay", "Player-1-0023")
	eq(invitesTo(w, "Nota Relay"), 0, "the driver is away: nobody invited")
	T.clean(w)
end)

test("driver pause 10: Settings, Driving has the switch, on by default, with its exact words", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local sw = d.W.UI.settings.controls["drive.autoPause"]
	ok(sw ~= nil, "the control exists")
	if sw then
		eq(sw.on, true, "on at first")
		local row = sw.row or sw:GetParent()
		eq(row.label:GetText(), "Pause driving when I am away, in an instance or on a flight", "exact row label")
		d.W.Drive.SetOpt("autoPause", false)
		w:advance(1)
		eq(d.W.Drive.opts().autoPause, false, "the option follows")
	end
	T.clean(w)
end)
