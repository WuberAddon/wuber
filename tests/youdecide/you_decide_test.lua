-- (2.8.0) "You Drive, You Decide" (UI.Driver.Decide): the drivers' first-time setup, one question a page, and the driver
-- console's drag grip (UI.Driver.Mini, Drive.Button). A new driver said setup was a headache: they could not tell how to
-- move the small driver window, and whispering, portal answers, invites and blocking were on without their knowing they
-- could be changed. The setup asks once per character before the first Open (and once after the update to a driver
-- already open); each answer sets the same setting Settings does; Settings marks those rows and can run it again.
-- The harness keeps the setup off for older tests (client.youDecide); these tests opt in.
-- lua tests/run.lua "you decide"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA = "Ana Smith"
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver who has set up driving (no crew rule), the setup on; o.char: their saved char fields; o.locale
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local char = { captain = "", wizard = true, frontDoor = true }
	for k, v in pairs(o.char or {}) do char[k] = v end
	local opts = { spot = "Undercity", class = "WARLOCK", youDecide = true, saved = { Wuber = { chars = { [key(ANA)] = char } } } }
	if o.locale then
		w:setLocale(o.locale)
		opts.locale = o.locale
		opts.saved.Wuber.languageTest = true
		opts.prepare = function(env) env.GetLocale = function() return o.locale end end
	end
	local a = w:addClient(ANA, opts)
	T.settle(w)
	return w, a, a.W.Drive, a.W.Driver
end

local function card(a) return rawget(a.env, "WuberYouDecide") end
local function shown(a) local c = card(a) return c ~= nil and H.visible(c) end

-- every chat line (a secure macro or SendChatMessage) and every invite this client makes from now on
local function sends(w, a)
	local n = { lines = 0 }
	local realRun = w.runMacro
	w.runMacro = function(self, c, text, ...)
		if c == a then n.lines = n.lines + 1 end
		return realRun(self, c, text, ...)
	end
	local realSend = a.env.SendChatMessage
	a.env.SendChatMessage = function(...)
		n.lines = n.lines + 1
		return realSend(...)
	end
	n.invites0 = #w.invites
	function n.count() return n.lines + (#w.invites - n.invites0) end
	return n
end

-- a public request and a whisper for a summon to the driver's place
local function asks(w, a)
	local faction = (a.player and a.player.faction) or "Horde"
	w:addBot("Rida Vale", { spot = "Ratchet", acceptsInvites = true })
	w:chatFrom("Rida Vale", "LF summon to Undercity", "CHANNEL", "Trade", faction)
	w:addBot("Dan Moss", { spot = "Ratchet", acceptsInvites = true })
	w:advance(0.5)
	w:botWhisper("Dan Moss", a, "summ to Undercity pls")
	w:advance(20)
end

-- the answer pill showing value v on the page shown now
local function answerFor(a, v)
	for _, b in ipairs(card(a).answers) do
		if b:IsShown() and b.value == v then return b end
	end
end
local function click(w, a, f)
	ok(f ~= nil and H.visible(f), "the button is there to click")
	a:clickOn(f)
	w:advance(0.5)
end

test("you decide: the first Open shows the setup; nothing opens and nothing is sent until it ends; Skip opens", function()
	local w, a, DR, D = setup()
	ok(D.SetupDue(), "a driver who never saw it: due")
	local sent = sends(w, a)
	eq(D.SetOnline(true), false, "the first Open waits")
	w:advance(1)
	ok(shown(a), "the setup shows")
	eq(D.SetupPage(), 0, "on its first page")
	ok(H.visible(card(a).start) and H.visible(card(a).skip), "Start and Skip on the first page")
	ok(DR.IsOpen() ~= true, "not open while the setup shows")
	asks(w, a)
	eq(sent.count(), 0, "no chat line and no invite while the setup shows")
	ok(DR.IsOpen() ~= true, "still not open")
	click(w, a, card(a).skip)
	ok(not shown(a), "Skip closes the setup")
	ok(DR.IsOpen() == true, "Skip opens (the Open that waited): driving starts when it ends")
	eq(a.W.Char().youDecide, D.SETUP_VERSION, "seen, saved on the character")
	-- shown once
	D.SetOnline(false, nil, true)
	w:advance(1)
	ok(not D.SetupDue(), "not due after it ended")
	eq(D.SetOnline(true), true, "the next Open opens at once")
	ok(not shown(a), "no setup the second time")
	T.clean(w)
end)

test("you decide: Skip keeps every default; the x counts as Skip", function()
	local w, a, DR, D = setup()
	local before = {}
	for _, k in ipairs({ "autoReply", "answerPortals", "autoInvite", "skipLowOffers", "autoBlock", "tellBlocked", "clickersOffline" }) do before[k] = DR.opts()[k] end
	D.SetOnline(true)
	w:advance(1)
	click(w, a, card(a).skip)
	for k, v in pairs(before) do eq(DR.opts()[k], v, k .. " kept") end
	for _, k in ipairs({ "autoReply", "answerPortals", "autoInvite", "skipLowOffers", "autoBlock", "tellBlocked", "clickersOffline" }) do
				local def = DR.OPT_DEFAULTS[k]
		if def == nil then def = DR.OPT_LATE[k] end
		eq(DR.Opt(k), def, k .. " is the default")
	end
	T.clean(w)
	-- the x, mid-way: what was answered stays, the rest as it was, and driving starts
	local w2, a2, DR2, D2 = setup()
	D2.SetOnline(true)
	w2:advance(1)
	click(w2, a2, card(a2).start)
	eq(D2.SetupPage(), "reply", "the first question")
	click(w2, a2, answerFor(a2, false))
	click(w2, a2, card(a2).close)
	ok(not shown(a2), "the x closes it")
	eq(DR2.opts().autoReply, false, "the answer given is kept")
	eq(DR2.opts().autoInvite ~= false, true, "the rest as it was")
	ok(DR2.IsOpen() == true, "the x opens, as Skip does")
	ok(not D2.SetupDue(), "seen")
	T.clean(w2)
end)

test("you decide: the Drive tab's Open pill shows the setup with no advert (the secure go button stays off it)", function()
	local w, a, DR, D = setup()
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	eq(D.AdvertTarget("go"), nil, "no advert overlay over Open while the setup is due")
	local sent = sends(w, a)
	T.clickGo(a)
	w:advance(1)
	ok(shown(a), "the click showed the setup")
	ok(DR.IsOpen() ~= true, "not open")
	eq(sent.count(), 0, "no advert went out")
	T.clean(w)
end)

test("you decide: every answer sets the real setting (and the SETTINGS event Settings sends); the count; Start driving", function()
	local w, a, DR, D = setup()
	local fired = {}
	a.W.Listen("SETTINGS", function(k) fired[#fired + 1] = k end)
	D.SetOnline(true)
	w:advance(1)
	click(w, a, card(a).start)
	eq(D.SetupPage(), "reply", "1: whisper back")
	eq(card(a).count:GetText(), a.W.Lf("%d of %d", 1, 10), "1 of 10")
	ok(card(a).where:GetText():find(a.W.L["Whisper back to public requests"], 1, true), "names the setting: " .. tostring(card(a).where:GetText()))
	eq(card(a).where:GetText(), (a.W.Lf("Change this any time in Settings (Advanced): %s", a.W.L["Whisper back to public requests"]):gsub(": ", ":\n")), "a row Advanced mode shows: says so")
	click(w, a, answerFor(a, true))
	eq(DR.opts().autoReply, true, "whisper back: on")
	eq(D.SetupPage(), "portals", "2: portal requests (asked while whisper back is on)")
	eq(card(a).count:GetText(), a.W.Lf("%d of %d", 2, 10), "2 of 10")
	click(w, a, answerFor(a, false))
	eq(DR.opts().answerPortals, false, "portal requests: off")
	eq(D.SetupPage(), "invite", "3: invites")
	click(w, a, answerFor(a, false))
	eq(DR.opts().autoInvite, false, "invites: off")
	eq(D.SetupPage(), "price", "4: offers below my price")
	click(w, a, answerFor(a, false))
	eq(DR.opts().skipLowOffers, false, "answer anyway: skipLowOffers off")
	eq(D.SetupPage(), "leavers", "5: riders who leave without paying")
	ok(H.visible(card(a).note), "the note: Wuber's own list, Undo")
	click(w, a, answerFor(a, "quiet"))
	eq(DR.opts().autoBlock, true, "block quietly: blocks")
	eq(DR.opts().tellBlocked, false, "block quietly: no whisper")
	eq(D.SetupPage(), "clickers-what", "6: what a summon needs")
	click(w, a, card(a).finish)
	eq(D.SetupPage(), "clickers-where", "7: where clickers come from")
	click(w, a, card(a).finish)
	eq(D.SetupPage(), "clickers-none", "8: clickers offline")
	click(w, a, answerFor(a, true))
	eq(DR.opts().clickersOffline, true, "keep driving with clickers offline: on")
	eq(D.SetupPage(), "window", "9: the driver window")
	ok(H.visible(card(a).sample), "the grip as the window shows it")
	eq(card(a).finish.label:GetText(), a.W.L["Next"], "Next")
	click(w, a, card(a).finish)
	eq(D.SetupPage(), "ready", "10: ready")
	eq(card(a).count:GetText(), a.W.Lf("%d of %d", 10, 10), "10 of 10")
	eq(card(a).finish.label:GetText(), a.W.L["Start driving"], "the Open waits: Start driving")
	local all = table.concat(fired, " ")
	for _, k in ipairs({ "drive.autoReply", "drive.answerPortals", "drive.autoInvite", "drive.skipLowOffers", "drive.autoBlock", "drive.tellBlocked", "drive.clickersOffline" }) do
		ok(all:find(k, 1, true), "the same SETTINGS event as Settings: " .. k)
	end
	click(w, a, card(a).finish)
	ok(not shown(a), "ended")
	ok(DR.IsOpen() == true, "driving started")
	T.clean(w)
end)

test("you decide: the price page says what the setting does (skipLowOffers on: skipped; off: answered at the driver's own price)", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	click(w, a, card(a).start)
	click(w, a, answerFor(a, true))
	click(w, a, answerFor(a, true))
	click(w, a, answerFor(a, true))
	eq(D.SetupPage(), "price", "the price page")
	DR.char().price = 10000 -- 1g
	ok(H.visible(card(a).note), "the note says the answered riders are asked the driver's own price")
	ok(card(a).note:GetText():find(a.W.L["Lowest price I accept"], 1, true), "and names the lowest price setting")
	eq(answerFor(a, true).label:GetText(), a.W.Lf("%s (recommended)", a.W.L["Yes, skip offers below my price"]), "skipping is today's default")
	ok(DR.OfferBelowPrice("LF summon to Undercity 50s", "Undercity"), "on: a request naming 50s is skipped")
	click(w, a, answerFor(a, false))
	eq(DR.opts().skipLowOffers, false, "off")
	ok(not DR.OfferBelowPrice("LF summon to Undercity 50s", "Undercity"), "off: answered, at the driver's own price")
	eq(DR.OfferVerdict(5000, "Undercity"), "tell", "off, no lowest price: no lower deal, they hear the normal price before any invite (3.0.0)")
	click(w, a, card(a).back)
	click(w, a, answerFor(a, true))
	eq(DR.opts().skipLowOffers, true, "back on")
	T.clean(w)
end)

test("you decide: the clickers page asks Keep driving with clickers offline and says it is an Advanced setting", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	eq(DR.opts().clickersOffline ~= true, true, "off to begin with (today's default)")
	click(w, a, card(a).start)
	for _ = 1, 12 do
		if D.SetupPage() == "clickers-none" then break end
		local first = card(a).answers[1]
		click(w, a, H.visible(first) and first or card(a).finish)
	end
	eq(D.SetupPage(), "clickers-none", "the page")
	eq(answerFor(a, false).label:GetText(), a.W.Lf("%s (recommended)", a.W.L["Wait until two clickers are back"]), "waiting is today's default")
	eq(answerFor(a, true).label:GetText(), a.W.L["Keep driving with clickers offline"], "the other answer is the setting's own name")
	eq(card(a).where:GetText(), (a.W.Lf("Change this any time in Settings (Advanced): %s", a.W.L["Keep driving with clickers offline"]):gsub(": ", ":\n")), "says Settings, Advanced")
	click(w, a, answerFor(a, true))
	eq(DR.opts().clickersOffline, true, "on")
	eq(D.SetupPage(), "window", "the next page")
	click(w, a, card(a).back)
	ok(answerFor(a, true).chosen, "the answer given is the chosen one")
	click(w, a, answerFor(a, false))
	eq(DR.opts().clickersOffline, false, "off again")
	T.clean(w)
end)

test("you decide: the two clickers pages are info only: they set nothing, name the tab, and Got it goes on", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	click(w, a, card(a).start)
	for _ = 1, 8 do
		if D.SetupPage() == "clickers-what" then break end
		click(w, a, card(a).answers[1])
	end
	local snap = {}
	for k, v in pairs(DR.opts()) do snap[k] = v end
	eq(D.SetupPage(), "clickers-what", "the first info page")
	ok(not answerFor(a, true) and not answerFor(a, false), "no answers")
	eq(card(a).finish.label:GetText(), a.W.L["Got it"], "Got it")
	eq(card(a).where:GetText(), a.W.Lf("Find this in the %s tab.", a.W.L["Drive"]), "the tab")
	click(w, a, card(a).finish)
	eq(D.SetupPage(), "clickers-where", "the second info page")
	ok(card(a).line:GetText():find(a.W.L["Crew"], 1, true), "names Crew")
	ok(card(a).line:GetText():find(a.W.L["Add anyway"], 1, true), "names Add anyway")
	ok(card(a).note:GetText():find(a.W.L["I need clickers"], 1, true), "names I need clickers")
	ok(card(a).note:GetText():find(a.W.L["Raid summons"], 1, true), "names Raid summons")
	click(w, a, card(a).finish)
	eq(D.SetupPage(), "clickers-none", "on to the question")
	for k, v in pairs(DR.opts()) do eq(snap[k], v, "the info pages changed nothing: " .. k) end
	T.clean(w)
end)

test("you decide: the last page lists what was chosen; Done when nothing waits", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	click(w, a, card(a).start)
	click(w, a, answerFor(a, true)) -- whisper back: yes
	click(w, a, answerFor(a, false)) -- portals: no
	click(w, a, answerFor(a, true)) -- invite: yes
	click(w, a, answerFor(a, false)) -- price: answer anyway
	click(w, a, answerFor(a, "off")) -- leavers: nothing
	click(w, a, card(a).finish)
	click(w, a, card(a).finish)
	click(w, a, answerFor(a, false)) -- wait for clickers
	click(w, a, card(a).finish) -- window: Next
	eq(D.SetupPage(), "ready", "the last page")
	local lines = {}
	for _, fs in ipairs(card(a).sums) do if H.visible(fs) then lines[#lines + 1] = fs:GetText() end end
	eq(#lines, 6, "one line for each answered setting")
	eq(lines[1], a.W.Lf("Whisper back: %s", a.W.L["Yes"]), "whisper back")
	eq(lines[2], a.W.Lf("Portal requests: %s", a.W.L["No"]), "portals")
	eq(lines[3], a.W.Lf("Invite riders: %s", a.W.L["Yes"]), "invite")
	eq(lines[4], a.W.Lf("Offers below my price: %s", a.W.L["Answered at my price"]), "price")
	eq(lines[5], a.W.Lf("Riders who leave: %s", a.W.L["Do nothing"]), "leavers")
	eq(lines[6], a.W.Lf("Clickers offline: %s", a.W.L["Wait for two clickers"]), "clickers")
	eq(card(a).finish.label:GetText(), a.W.L["Done"], "nothing waits: Done")
	ok(not H.visible(card(a).where), "no 'change this' line on the last page")
	ok(not answerFor(a, true) and not answerFor(a, false), "no answers on it")
	click(w, a, card(a).finish)
	ok(not shown(a), "Done ends it")
	T.clean(w)
end)

test("you decide: Do nothing turns blocking off; with whisper back off the portal page is not asked (9 pages); Back walks back", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	click(w, a, card(a).start)
	click(w, a, answerFor(a, false))
	eq(DR.opts().autoReply, false, "whisper back: off")
	eq(D.SetupPage(), "invite", "the portal page is skipped (Settings greys it too)")
	eq(card(a).count:GetText(), a.W.Lf("%d of %d", 2, 9), "2 of 9")
	click(w, a, answerFor(a, true))
	click(w, a, answerFor(a, true))
	click(w, a, answerFor(a, "off"))
	eq(DR.opts().autoBlock, false, "Do nothing: no blocking")
	eq(D.SetupPage(), "clickers-what", "on to the clickers pages")
	-- Back all the way: clickers-what, leavers, price, invite, then (portals skipped) whisper back, then the start
	click(w, a, card(a).back)
	eq(D.SetupPage(), "leavers", "Back: leavers")
	click(w, a, card(a).back)
	eq(D.SetupPage(), "price", "Back: price")
	click(w, a, card(a).back)
	eq(D.SetupPage(), "invite", "Back: invites")
	click(w, a, card(a).back)
	eq(D.SetupPage(), "reply", "Back: whisper back (the portal page is still not asked)")
	click(w, a, card(a).back)
	eq(D.SetupPage(), 0, "Back: the first page")
	eq(DR.opts().autoReply, false, "Back changed nothing")
	eq(DR.opts().autoBlock, false, "Back changed nothing else")
	T.clean(w)
end)

test("you decide: Back on the portal page goes to whisper back, the answer kept", function()
	local w, a, DR, D = setup()
	D.ShowSetup("open")
	w:advance(1)
	click(w, a, card(a).start)
	click(w, a, answerFor(a, true))
	eq(D.SetupPage(), "portals", "on the portal page")
	click(w, a, card(a).back)
	eq(D.SetupPage(), "reply", "back on whisper back")
	ok(answerFor(a, true).chosen, "the answer given is the one marked as chosen")
	T.clean(w)
end)

test("you decide: today's default is marked (recommended) and the current value is the chosen one (drivers from before)", function()
	local w, a, DR, D = setup()
	DR.SetOpt("autoInvite", false)
	DR.SetOpt("tellBlocked", true)
	D.ShowSetup("open")
	w:advance(1)
	click(w, a, card(a).start)
	click(w, a, answerFor(a, true))
	click(w, a, answerFor(a, true))
	eq(D.SetupPage(), "invite", "invites")
	local yes, no = answerFor(a, true), answerFor(a, false)
	eq(yes.label:GetText(), a.W.Lf("%s (recommended)", a.W.L["Yes, invite Grimble"]), "the default is marked")
	eq(no.label:GetText(), a.W.L["No, I'll invite myself"], "the other is not")
	ok(no.chosen and no.style == "violet", "their current value (off) is the chosen one")
	ok(not yes.chosen and yes.style == "dark", "the default is not shown as chosen")
	click(w, a, no)
	eq(D.SetupPage(), "price", "offers below my price")
	click(w, a, answerFor(a, true))
	eq(D.SetupPage(), "leavers", "leavers")
	ok(answerFor(a, "tell").chosen, "Block and tell them: their current value")
	eq(answerFor(a, "quiet").label:GetText(), a.W.Lf("%s (recommended)", a.W.L["Block quietly"]), "Block quietly: the default")
	eq(answerFor(a, "tell").label:GetText(), a.W.L["Block and tell them"], "Block and tell them: not marked")
	T.clean(w)
end)

test("you decide: a driver open from before the update is paused at login, sees it once, its end resumes", function()
	local w, a, DR, D = setup({ char = { drive = true } })
	w:advance(5)
	ok(shown(a), "the setup came after login")
	ok(DR.IsPaused() == true, "paused while it shows (nothing is sent)")
	eq(a.W.Char().youDecideHeld, true, "held is saved (a logout keeps it right)")
	local sent = sends(w, a)
	asks(w, a)
	eq(sent.count(), 0, "nothing whispered or invited while it shows")
	click(w, a, card(a).skip)
	ok(DR.IsPaused() ~= true, "the end: riders again")
	ok(DR.IsOpen() == true, "still open")
	eq(a.W.Char().youDecideHeld, nil, "held cleared")
	T.clean(w)
end)

test("you decide: helpers, raid summons and drivers who saw it never get it", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	ok(not D.SetupDue(), "seen before")
	eq(D.ShowSetup("open"), false, "not shown")
	T.clean(w)
	local w2, a2, DR2, D2 = setup()
	DR2.SetMode("raid")
	w2:advance(1)
	ok(not D2.SetupDue(), "raid summons: no setup")
	T.clean(w2)
end)

-- Settings, Driving (as tests/buttons/b7_settings_effect_test.lua opens it)
local function openDriving(a)
	local W = a.W
	W.SetAdvanced(true)
	if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then
		W.UI.Toggle(true)
		a.world:advance(1)
	end
	W.UI.OpenSettings("drive")
	a.world:advance(1)
	return W.UI.settings
end

test("you decide: Settings' Run the setup again shows it (also when seen); open, it pauses until the end", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	DR.SetOpen(true)
	w:advance(1)
	local st = openDriving(a)
	local b = st.controls["drive.youDecide"]
	ok(b ~= nil, "the button")
	a:scrollIntoView(b)
	eq(b.label:GetText(), a.W.L["Run the setup again"], "its words")
	local sent = sends(w, a)
	a:clickOn(b)
	w:advance(1)
	ok(shown(a), "the setup shows again")
	ok(DR.IsPaused() == true, "a driver who is open is paused while it shows")
	asks(w, a)
	eq(sent.count(), 0, "nothing whispered or invited while it shows")
	click(w, a, card(a).start)
	click(w, a, answerFor(a, false))
	eq(DR.opts().autoReply, false, "the answer is the setting")
	local sw = st.controls["drive.autoReply"]
	eq(sw.on, false, "Settings' switch follows (one source of truth)")
	click(w, a, card(a).close)
	ok(DR.IsPaused() ~= true, "riders again")
	ok(DR.IsOpen() == true, "still open")
	T.clean(w)
end)

test("you decide: in Settings the rows the setup asks about carry its mark over their bold names", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	local st = openDriving(a)
	local want = {
		[a.W.L["Invite riders who whisper me"]] = true, [a.W.L["Whisper back to public requests"]] = true,
		[a.W.L["Also answer portal requests"]] = true, [a.W.L["Riders who leave without paying"]] = true,
		[a.W.L["Lock the big button"]] = true, [a.W.L["Skip requests that offer less than my price"]] = true,
		[a.W.L["Keep driving with clickers offline"]] = true,
	}
	local seen = 0
	for _, r in ipairs(st.youDecideRows or {}) do
		local name = r.titleText
		ok(want[name], "a row the setup asks about: " .. tostring(name))
		want[name] = nil
		seen = seen + 1
		eq(r.markLine and r.markLine:GetText(), a.W.L["You Drive, You Decide"], name .. ": the mark")
		eq(r.markLine and r.markLine.wuberWeight, "bold", name .. ": the mark is bold")
		eq(r.title.wuberWeight, "bold", name .. ": the name in the Theme's bold weight")
		local mr, tr = H.rect(r.markLine), H.rect(r.title)
		ok(mr and tr and mr.b >= tr.b + tr.h - 0.5, name .. ": the mark is over the name")
		ok(mr.l >= H.rect(r).l and mr.l + mr.w <= H.rect(r).l + H.rect(r).w + 0.5, name .. ": the mark inside its row")
	end
	eq(seen, 7, "seven rows marked")
	for name in pairs(want) do ok(false, "not marked: " .. name) end
	T.clean(w)
end)

-- the floating console (as tests/ui/driver/mini_test.lua puts it on screen)
local function floating(a)
	local DR, D = a.W.Drive, a.W.Driver
	DR.Button.Floating = function() return true end
	H.state[DR.button].shown = true
	DR.button:Show()
	local m0 = a.W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	a.world:advance(1)
	return a.W.UI.drive.mini
end

test("you decide: the console's grip moves the big button with no key held, the place is saved, Drag to move goes", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	local m = floating(a)
	ok(m and H.visible(m), "the console shows")
	ok(m.grip and H.visible(m.grip), "the grip shows")
	ok(H.visible(m.gripTip), "the first-time tip shows")
	eq(m.gripTip:GetText(), a.W.L["Drag to move"], "its words")
	local gr, mr = H.rect(m.grip), H.rect(m)
	ok(gr.l >= mr.l and gr.l + gr.w <= mr.l + mr.w and gr.b >= mr.b, "the grip is inside the console")
	ok(gr.l + gr.w <= H.rect(m.main).l, "the grip is left of Main window, not over it")
	local before = H.rect(DR.button)
	a:drag(m.grip, 60, -40)
	w:advance(1)
	local after = H.rect(DR.button)
	ok(math.abs((after.l - before.l) - 60) < 1 and math.abs((after.b - before.b) + 40) < 1,
		"the button moved by the drag (" .. (after.l - before.l) .. ", " .. (after.b - before.b) .. ")")
	ok(type(a.W.Drive.PlacedPosition()) == "table", "the place is saved (this character's)")
	eq(a.W.db.dragTipSeen, true, "the tip is seen")
	m.dirty = true
	D.UpdateMini()
	w:advance(1)
	ok(not H.visible(m.gripTip), "the tip does not come back")
	-- far across the screen: anywhere
	a:drag(m.grip, 600, 300)
	w:advance(1)
	local far = H.rect(DR.button)
	ok(math.abs((far.l - after.l) - 600) < 1, "dragged far (" .. (far.l - after.l) .. ")")
	T.clean(w)
end)

test("you decide: a locked button has no grip; in a fight the grip moves nothing", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	local m = floating(a)
	-- (the fake puts the console on screen again each time: the button's own ticker hides an idle floating button)
	DR.Button.SetLocked(true)
	m = floating(a)
	ok(m and H.visible(m), "locked: the console shows")
	ok(not H.visible(m.grip), "locked: no grip")
	DR.Button.SetLocked(false)
	m = floating(a)
	ok(H.visible(m.grip), "unlocked: the grip")
	local realCombat = a.W.InCombat
	a.W.InCombat = function() return true end -- stub: the real one reads InCombatLockdown(); this only needs "in combat" for the grip's refusal, no fight in the fake world
	local before = H.rect(DR.button)
	a:drag(m.grip, 60, -40)
	a.W.InCombat = realCombat
	w:advance(1)
	local after = H.rect(DR.button)
	ok(math.abs(after.l - before.l) < 0.5 and math.abs(after.b - before.b) < 0.5, "nothing moved in a fight")
	T.clean(w)
end)

-- every shown line of the page whole and inside it; nothing overlaps
local function checkPage(a, what)
	local c = card(a)
	ok(c and H.visible(c), what .. ": shows")
	local cr = H.rect(c)
	local sr = H.rect(a.env.UIParent)
	ok(cr.l >= sr.l - 0.5 and cr.l + cr.w <= sr.l + sr.w + 0.5 and cr.b >= sr.b - 0.5 and cr.b + cr.h <= sr.b + sr.h + 0.5, what .. ": on screen")
	local texts = { c.title, c.line, c.note, c.where, c.count, c.sums[1], c.sums[2], c.sums[3], c.sums[4], c.sums[5], c.sums[6] }
	for _, fs in ipairs(texts) do
		if H.visible(fs) then
			local t = tostring(fs:GetText())
			local okT, isT = pcall(fs.IsTruncated, fs)
			local tr = H.truncation(fs)
			ok(not ((tr and tr.stale) or (okT and isT)), what .. ": cut: " .. t)
			local r = H.rect(fs)
			ok(r and r.l >= cr.l - 0.5 and r.l + r.w <= cr.l + cr.w + 0.5 and r.b >= cr.b - 0.5, what .. ": inside: " .. t)
		end
	end
	-- the stack, top to bottom: the line, the note, the answers, the grip, the setting's name, the foot
	local stack = {}
	for _, f in ipairs({ c.art, c.line, c.note, c.answers[1], c.answers[2], c.answers[3], c.sums[1], c.sums[2], c.sums[3], c.sums[4], c.sums[5], c.sums[6], c.sample, c.where }) do
		if H.visible(f) then stack[#stack + 1] = f end
	end
	for _, b in ipairs({ c.start, c.back }) do if H.visible(b) then stack[#stack + 1] = b break end end
	for i = 2, #stack do
		local up, dn = H.rect(stack[i - 1]), H.rect(stack[i])
		ok(up.b >= dn.b + dn.h - 0.5, what .. ": item " .. (i - 1) .. " clear of item " .. i)
	end
	local tt, ct = H.rect(c.title), H.rect(c.count)
	if H.visible(c.count) then ok(tt.l + math.min(tt.w, (tonumber(c.title:GetStringWidth()) or tt.w)) <= ct.l + ct.w - (tonumber(c.count:GetStringWidth()) or 0) + 0.5, what .. ": the title clear of the count") end
	for _, b in ipairs({ c.answers[1], c.answers[2], c.answers[3], c.start, c.skip, c.back, c.finish }) do
		if H.visible(b) then
			local okT, isT = pcall(b.label.IsTruncated, b.label)
			ok(not (okT and isT), what .. ": button words cut: " .. tostring(b.label:GetText()))
			local r = H.rect(b)
			ok(r.l >= cr.l - 0.5 and r.l + r.w <= cr.l + cr.w + 0.5 and r.b >= cr.b - 0.5, what .. ": button inside: " .. tostring(b.label:GetText()))
		end
	end
	if H.visible(c.start) and H.visible(c.skip) then
		local s, k = H.rect(c.start), H.rect(c.skip)
		ok(s.l + s.w <= k.l + 0.5 or s.b >= k.b + k.h - 0.5, what .. ": Start clear of Skip")
	end
	if H.visible(c.back) and H.visible(c.finish) then
		local s, k = H.rect(c.back), H.rect(c.finish)
		ok(s.l + s.w <= k.l + 0.5, what .. ": Back clear of the last button")
	end
end

-- every page: the first, then each of the ten (whisper back on, so all are asked); the ask pages answered with their first answer
local function everyPage(w, a, D, what)
	D.ShowSetup("open")
	w:advance(1)
	checkPage(a, what .. " first page")
	click(w, a, card(a).start)
	for _ = 1, 12 do
		local id = D.SetupPage()
		checkPage(a, what .. " " .. tostring(id))
		if id == "ready" then break end
		local first = card(a).answers[1]
		click(w, a, H.visible(first) and first or card(a).finish)
	end
	eq(D.SetupPage(), "ready", what .. ": reached the last page")
end

test("you decide: every page fits in English", function()
	local w, a, DR, D = setup()
	everyPage(w, a, D, "enUS")
	T.clean(w)
end)

-- (3.0.0) measured with the shipped fonts' own widths, on as many lines as the words take: the plain rule of the harness counts
-- a Russian or Chinese letter two or three times and never wraps
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local function realWidths(fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
	TL.LF.installCaseModel()
	local went, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not went then error(err, 0) end
end

for _, loc in ipairs(NINE) do
	test("you decide: every page fits in " .. loc .. " with its own words", function() realWidths(function()
		local w, a, DR, D = setup({ locale = loc })
		everyPage(w, a, D, loc)
		ok(card(a).where:GetText() ~= "Change this any time in Settings (Advanced): Lock the big button", loc .. ": translated")
		T.clean(w)
	end) end)
end

test("you decide: under Daylight UI every page fits and the grip shows", function()
	local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")
	local w, a, DR, D = setup()
	Daylight.attach(H, w, a, { unitFrames = true, flightTimer = false })
	w:advance(1)
	everyPage(w, a, D, "Daylight")
	D.SetupDone()
	local m = floating(a)
	ok(m.grip and H.visible(m.grip), "the grip shows under Daylight UI")
	T.clean(w)
end)

test("you decide: every page has its picture; the slot shows only where a page has art; with none no gap is left", function()
	local w, a, DR, D = setup()
	for _, id in ipairs({ "start", "reply", "portals", "invite", "price", "leavers", "clickers-what", "clickers-where",
		"clickers-none", "window", "ready" }) do
		eq(D.SETUP_ART[id], "Interface\\AddOns\\Wuber\\Media\\drive\\" .. id, "the picture of " .. id)
		local f = io.open(T.dir .. "/../Wuber/Media/drive/" .. id .. ".tga", "rb")
		ok(f ~= nil, "its file is there: " .. id)
		if f then f:close() end
	end
	local saved = D.SETUP_ART.reply
	D.SETUP_ART.reply = nil
	D.ShowSetup("again")
	w:advance(1)
	click(w, a, card(a).start)
	local c = card(a)
	ok(not H.visible(c.art), "no entry: the slot is hidden")
	local function lineFromTop() local cr, lr = H.rect(c), H.rect(c.line) return (cr.b + cr.h) - (lr.b + lr.h) end
	local top0 = lineFromTop()
	local h0 = H.rect(c).h
	D.SETUP_ART.reply = "Interface\\AddOns\\Wuber\\Media\\badge.tga"
	click(w, a, card(a).back)
	click(w, a, card(a).start)
	ok(H.visible(c.art), "an entry: the slot shows")
	local r = H.rect(c.art)
	ok(r.w == r.h and r.w >= 56 and r.w <= 96, "square: " .. tostring(r.w) .. "x" .. tostring(r.h))
	local cr, tr = H.rect(c), H.rect(c.title)
	ok(r.l >= cr.l and r.l + r.w <= cr.l + cr.w, "inside the page")
	ok(r.b + r.h <= tr.b + 0.5, "under the title")
	ok(H.rect(c.line).b + H.rect(c.line).h <= r.b + 0.5, "the words below it")
	ok(H.rect(c).h > h0, "the page grew by the slot")
	checkPage(a, "with art")
	D.SETUP_ART.reply = nil
	click(w, a, card(a).back)
	click(w, a, card(a).start)
	ok(not H.visible(c.art), "the entry gone: hidden again")
	eq(H.rect(c).h, h0, "and the gap is gone: the page is as tall as before")
	eq(lineFromTop(), top0, "the words sit where they did")
	D.SETUP_ART.reply = saved
	T.clean(w)
end)
