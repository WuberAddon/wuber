-- (2.8.0) "You Drive, You Decide" (UI.Driver.Decide): the drivers' setup, and the driver console's drag grip (UI.Driver.Mini,
-- Drive.Button). A new driver said setup was a headache: they could not tell how to move the small driver window, and
-- whispering, invites and blocking were on without their knowing they could be changed. (3.0.0) One page in place of ten: five rows
-- of short answers, the current one lit; a click sets the same setting Settings does, at once. It never comes by itself and pauses nobody.
-- The harness keeps the setup off for older tests (client.youDecide); these tests opt in.
-- lua tests/run.lua "you decide"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA = "Ana Smith"
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver who has set up driving (no crew rule), the setup on; o.char: their saved char fields; o.drive: their saved driver settings; o.locale; o.screen = { width, height }
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local char = { captain = "", wizard = true, frontDoor = true }
	for k, v in pairs(o.char or {}) do char[k] = v end
	local opts = { spot = "Undercity", class = "WARLOCK", youDecide = true, saved = { Wuber = { drive = o.drive and { opts = o.drive }, chars = { [key(ANA)] = char } } } }
	if o.screen then opts.screenW, opts.screenH = o.screen[1], o.screen[2] end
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

-- the answer showing value v in the row called id
local function answerFor(a, id, v)
	for _, r in ipairs(card(a).rows) do
		for _, b in ipairs(r.id == id and r.seg.buttons or {}) do
			if b.value == v then return b end
		end
	end
end
-- the value lit in the row called id (one, no more)
local function lit(a, id)
	local n, v = 0, nil
	for _, r in ipairs(card(a).rows) do
		for _, b in ipairs(r.id == id and r.seg.buttons or {}) do
			if H.visible(b) and not b.chosen.hidden then n, v = n + 1, b.value end
		end
	end
	eq(n, 1, id .. ": one answer is lit")
	return v
end
local function click(w, a, f)
	ok(f ~= nil and H.visible(f), "the button is there to click")
	a:clickOn(f)
	w:advance(0.5)
end

-- (3.0.0) The first Open asks nothing any more: it opens, and the questions stand in Settings ("Run the setup again").
-- An Open that waits for the setup's end is still in the setup itself: D.ShowSetup("open").
test("you decide: the first Open opens at once and asks nothing", function()
	local w, a, DR, D = setup()
	ok(D.SetupDue(), "a driver who never saw it")
	eq(D.SetOnline(true), true, "the first Open opens")
	w:advance(1)
	ok(DR.IsOpen() == true, "open")
	ok(not shown(a), "no setup came")
	T.clean(w)
end)

local ASKED = { "autoReply", "autoInvite", "skipLowOffers", "autoBlock", "tellBlocked", "clickersOffline" }

test("you decide: an Open that waits for the setup: nothing opens and nothing is sent until it ends; Done opens", function()
	local w, a, DR, D = setup()
	local sent = sends(w, a)
	eq(D.ShowSetup("open"), true, "the setup comes")
	w:advance(1)
	ok(shown(a), "the setup shows")
	eq(D.SetupPage(), 0, "its one page")
	eq(card(a).done.label:GetText(), a.W.L["Start driving"], "the button says what it does")
	ok(DR.IsOpen() ~= true, "not open while the setup shows")
	asks(w, a)
	eq(sent.count(), 0, "no chat line and no invite while the setup shows")
	ok(DR.IsOpen() ~= true, "still not open")
	click(w, a, card(a).done)
	ok(not shown(a), "Done closes the setup")
	ok(DR.IsOpen() == true, "Done opens (the Open that waited): driving starts when it ends")
	eq(a.W.Char().youDecide, D.SETUP_VERSION, "seen, saved on the character")
	-- shown once
	D.SetOnline(false, nil, true)
	w:advance(1)
	ok(not D.SetupDue(), "not due after it ended")
	eq(D.SetOnline(true), true, "the next Open opens at once")
	ok(not shown(a), "no setup the second time")
	T.clean(w)
end)

test("you decide: only looking and pressing Done keeps every default, and they were lit; the x does the same", function()
	local w, a, DR, D = setup()
	local before = {}
	for k, v in pairs(DR.opts()) do before[k] = v end
	D.ShowSetup("open")
	w:advance(1)
	eq(lit(a, "reply"), DR.OPT_DEFAULTS.autoReply) eq(lit(a, "invite"), DR.OPT_DEFAULTS.autoInvite)
	eq(lit(a, "price"), DR.OPT_DEFAULTS.skipLowOffers) eq(lit(a, "clickers-none"), DR.OPT_LATE.clickersOffline)
	eq(lit(a, "leavers"), "quiet", "blocked, without a word")
	click(w, a, card(a).done)
	for k, v in pairs(DR.opts()) do eq(before[k], v, k .. " kept") end
	for _, k in ipairs({ "autoReply", "answerPortals", "autoInvite", "skipLowOffers", "autoBlock", "tellBlocked", "clickersOffline" }) do
		local def = DR.OPT_DEFAULTS[k]
		if def == nil then def = DR.OPT_LATE[k] end
		eq(DR.Opt(k), def, k .. " is the default")
	end
	T.clean(w)
	-- the x, after one answer: that one stays, the rest as it was, and driving starts
	local w2, a2, DR2, D2 = setup()
	D2.ShowSetup("open")
	w2:advance(1)
	click(w2, a2, answerFor(a2, "reply", false))
	click(w2, a2, card(a2).close)
	ok(not shown(a2), "the x closes it")
	eq(DR2.opts().autoReply, false, "the answer given is kept")
	eq(DR2.opts().autoInvite ~= false, true, "the rest as it was")
	ok(DR2.IsOpen() == true, "the x opens, as Done does")
	ok(not D2.SetupDue(), "seen")
	T.clean(w2)
end)

test("you decide: the Drive tab's Open pill opens at the first click, with no setup in the way", function()
	local w, a, DR, D = setup()
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	T.clickGo(a)
	w:advance(1)
	ok(not shown(a), "no setup")
	ok(DR.IsOpen() == true, "open")
	T.clean(w)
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

test("you decide: every answer sets the real setting, sends the SETTINGS event Settings sends, and Settings shows the same", function()
	local w, a, DR, D = setup()
	openDriving(a)
	local Pages = a.W.Mod("UI.Settings.Pages")
	local fired = {}
	a.W.Listen("SETTINGS", function(k) fired[#fired + 1] = k end)
	D.ShowSetup("again")
	w:advance(1)
	local ROWS = {
		{ "reply", "drive.autoReply", { false, true } }, { "invite", "drive.autoInvite", { false, true } },
		{ "price", "drive.skipLowOffers", { false, true } }, { "leavers", "drive.leavers", { "tell", "off", "quiet" } },
		{ "clickers-none", "drive.clickersOffline", { true, false } },
	}
	for _, r in ipairs(ROWS) do
		for _, v in ipairs(r[3]) do
			click(w, a, answerFor(a, r[1], v))
			eq(lit(a, r[1]), v, r[1] .. ": lit")
			eq(Pages.Value(r[2]), v, r[1] .. ": what Settings shows")
			ok(shown(a), r[1] .. ": the page stays")
		end
	end
	local all = table.concat(fired, " ")
	for _, k in ipairs(ASKED) do ok(all:find("drive." .. k, 1, true), "the same SETTINGS event as Settings: " .. k) end
	click(w, a, card(a).done)
	ok(not shown(a), "ended")
	ok(DR.IsOpen() ~= true, "nobody pressed Open")
	T.clean(w)
end)

test("you decide: the price row does what it says (skipLowOffers on: skipped; off: answered at the driver's own price)", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	DR.char().price = 10000 -- 1g
	eq(lit(a, "price"), true, "skipping is today's default")
	ok(DR.OfferBelowPrice("LF summon to Undercity 50s", "Undercity"), "on: a request naming 50s is skipped")
	local tell = answerFor(a, "price", false)
	ok(tostring(tell.wuberTip.text):find(a.W.L["Lowest price I accept"], 1, true), "the tooltip names the lowest price setting")
	click(w, a, tell)
	eq(DR.opts().skipLowOffers, false, "off")
	ok(not DR.OfferBelowPrice("LF summon to Undercity 50s", "Undercity"), "off: answered, at the driver's own price")
	eq(DR.OfferVerdict(5000, "Undercity"), "tell", "off, no lowest price: no lower deal, they hear the normal price before any invite (3.0.0)")
	click(w, a, answerFor(a, "price", true))
	eq(DR.opts().skipLowOffers, true, "back on")
	T.clean(w)
end)

test("you decide: the clickers row is Keep driving with clickers offline, there and back", function()
	local w, a, DR, D = setup()
	D.ShowSetup("again")
	w:advance(1)
	eq(DR.opts().clickersOffline ~= true, true, "off to begin with (today's default)")
	eq(answerFor(a, "clickers-none", lit(a, "clickers-none")).label:GetText(), a.W.L["Wait for them"], "waiting is lit")
	click(w, a, answerFor(a, "clickers-none", true))
	eq(DR.opts().clickersOffline, true, "on")
	click(w, a, answerFor(a, "clickers-none", false))
	eq(DR.opts().clickersOffline, false, "off again")
	T.clean(w)
end)

test("you decide: five rows and no more: portal requests, clicker pages and the window are left to Settings, and stay as they were", function()
	local w, a, DR, D = setup({ drive = { answerPortals = false } })
	D.ShowSetup("again")
	w:advance(1)
	local ids = {}
	for i, r in ipairs(card(a).rows) do ids[i] = r.id end
	eq(table.concat(ids, " "), "reply invite price leavers clickers-none")
	for _, r in ipairs(card(a).rows) do click(w, a, r.seg.buttons[2]) end
	eq(DR.opts().answerPortals, false, "never touched")
	eq(#card(a).rows, 5, "whisper back off takes no row away")
	click(w, a, answerFor(a, "leavers", "off"))
	eq(DR.opts().autoBlock, false, "Let it go: no blocking")
	T.clean(w)
end)

test("you decide: a driver from before sees their own choices lit, not the defaults", function()
	local w, a, DR, D = setup()
	DR.SetOpt("autoInvite", false)
	DR.SetOpt("tellBlocked", true)
	D.ShowSetup("open")
	w:advance(1)
	eq(lit(a, "invite"), false, "their current value (off)")
	eq(lit(a, "leavers"), "tell", "Block and tell them: their current value")
	eq(lit(a, "reply"), true, "never changed: the default")
	click(w, a, card(a).done)
	eq(DR.opts().autoInvite, false, "kept") eq(DR.opts().tellBlocked, true, "kept")
	T.clean(w)
end)

-- (3.0.0) Nothing comes by itself: a driver who was open before the update stays open, with their own price and their own choices, and the
-- setup waits in Settings.
test("you decide: a driver open from before the update stays open at login: no setup, no pause, their own price and choices", function()
	local CHOICES = { "autoReply", "answerPortals", "autoInvite", "skipLowOffers", "autoBlock", "tellBlocked", "clickersOffline" }
	local own = { { name = "nothing ever changed", drive = {} },
		{ name = "everything the other way", drive = { autoReply = false, answerPortals = false, autoInvite = false, skipLowOffers = false, autoBlock = true, tellBlocked = true, clickersOffline = true } } }
	for _, how in ipairs(own) do
		local char = { drive = true, price = 23400, dest = "Undercity" }
		local w, a, DR, D = setup({ char = char, drive = how.drive })
		w:advance(30)
		ok(not shown(a), how.name .. ": no setup after login")
		eq(DR.IsOpen(), true, how.name .. ": still open")
		ok(DR.IsPaused() ~= true, how.name .. ": not paused")
		eq(a.W.Char().youDecideHeld, nil, how.name .. ": nor held")
		eq(DR.PriceFor("Undercity"), 23400, how.name .. ": their own price")
		for _, k in ipairs(CHOICES) do
			local want = how.drive[k]
			if want == nil then want = DR.OPT_DEFAULTS[k] end
			if want == nil then want = DR.OPT_LATE[k] end
			eq(DR.Opt(k), want, how.name .. ": " .. k)
		end
		-- and they serve riders as they chose: who asks is invited by itself, or is not
		local sent = sends(w, a)
		asks(w, a)
		eq(#w.invites > sent.invites0, how.drive.autoInvite ~= false, how.name .. ": riders who ask are invited by themselves")
		-- a reload changes nothing of it
		a = w:reload(a)
		a.youDecide = true -- (the fake game keeps the setup away from every client that does not ask for it)
		w:advance(30)
		ok(not shown(a) and a.W.Drive.IsOpen() == true and a.W.Drive.IsPaused() ~= true, how.name .. ": the same after a reload")
		eq(a.W.Drive.PriceFor("Undercity"), 23400, how.name .. ": and the price")
		-- the next Open asks nothing either
		a.W.Driver.SetOnline(false, nil, true)
		w:advance(1)
		eq(a.W.Driver.SetOnline(true), true, how.name .. ": the next Open opens")
		w:advance(1)
		ok(not shown(a), how.name .. ": no setup")
		eq(a.W.Drive.IsOpen(), true, how.name .. ": open")
		eq(a.W.Drive.PriceFor("Undercity"), 23400, how.name .. ": the price is as it was")
		T.clean(w)
	end
end)

test("you decide: a driver whom 2.9.9 left paused for the setup takes riders again after the update", function()
	local w, a, DR, D = setup({ char = { drive = true, paused = true, youDecideHeld = true } })
	w:advance(5)
	ok(not shown(a), "no setup")
	eq(DR.IsOpen(), true, "open")
	ok(DR.IsPaused() ~= true, "and not paused")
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

test("you decide: Settings' Run the setup again shows it (also when seen); a driver who is open drives on", function()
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
	ok(DR.IsPaused() ~= true, "a driver who is open is not paused by it")
	asks(w, a)
	ok(sent.count() > 0, "riders who ask are served while it shows")
	click(w, a, answerFor(a, "reply", false))
	eq(DR.opts().autoReply, false, "the answer is the setting")
	local sw = st.controls["drive.autoReply"]
	eq(sw.on, false, "Settings' switch follows (one source of truth)")
	click(w, a, card(a).close)
	ok(DR.IsPaused() ~= true and DR.IsOpen() == true, "still open")
	T.clean(w)
end)

test("you decide: in Settings the rows the setup asks about carry its mark over their bold names", function()
	local w, a, DR, D = setup({ char = { youDecide = 1 } })
	DR.SetOpt("clickersOffline", true) -- (3.0.0: its row stands for whoever has it on, as the setup's answer does)
	local st = openDriving(a)
	local want = {
		[a.W.L["Invite riders who whisper me"]] = true, [a.W.L["Whisper back to public requests"]] = true,
		[a.W.L["Riders who leave without paying"]] = true,
		[a.W.L["Lowest price I accept"]] = true,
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
	eq(seen, 5, "five rows marked")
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

-- every shown word of the page whole and inside it; nothing overlaps, nothing scrolls
local function checkPage(a, what)
	local c = card(a)
	ok(c and H.visible(c), what .. ": shows")
	local cr = H.rect(c)
	local sr = H.rect(a.env.UIParent)
	ok(cr.l >= sr.l - 0.5 and cr.l + cr.w <= sr.l + sr.w + 0.5 and cr.b >= sr.b - 0.5 and cr.b + cr.h <= sr.b + sr.h + 0.5, what .. ": on screen")
	eq(c.column.scroll.max, 0, what .. ": nothing to scroll")
	local function inside(f, name)
		local r = H.rect(f)
		ok(r and r.l >= cr.l - 0.5 and r.l + r.w <= cr.l + cr.w + 0.5 and r.b >= cr.b - 0.5, what .. ": inside: " .. name)
	end
	local texts, stack = { c.title, c.intro }, { c.title, c.intro }
	for _, r in ipairs(c.rows) do
		texts[#texts + 1] = r.line
		stack[#stack + 1] = r
		ok(H.visible(r.art) and H.visible(r.line) and H.visible(r.seg), what .. ": the row shows: " .. r.id)
		inside(r.art, r.id)
		local lr, gr, ar = H.rect(r.line), H.rect(r.seg), H.rect(r.art)
		ok(lr.b >= gr.b + gr.h - 0.5, what .. ": the line clear of its answers: " .. r.id)
		ok(ar.l + ar.w <= lr.l + 0.5, what .. ": the picture clear of the line: " .. r.id)
		ok(ar.l + ar.w <= gr.l + 0.5 or ar.b >= gr.b + gr.h - 0.5, what .. ": the picture clear of the answers: " .. r.id)
		for i, b in ipairs(r.seg.buttons) do
			texts[#texts + 1] = b.label
			inside(b, r.id .. " " .. i)
			local before = i > 1 and H.rect(r.seg.buttons[i - 1])
			local me = H.rect(b)
			ok(not before or before.l + before.w <= me.l + 0.5 or before.b >= me.b + me.h - 0.5, what .. ": the answers side by side: " .. r.id)
		end
	end
	texts[#texts + 1], stack[#stack + 1] = c.done.label, c.done
	for _, fs in ipairs(texts) do
		local t = tostring(fs:GetText())
		ok(H.visible(fs), what .. ": shown: " .. t)
		local okT, isT = pcall(fs.IsTruncated, fs)
		local tr = H.truncation(fs)
		ok(not ((tr and tr.stale) or (okT and isT)), what .. ": cut: " .. t)
		inside(fs, t)
	end
	for i = 2, #stack do
		local up, dn = H.rect(stack[i - 1]), H.rect(stack[i])
		ok(up.b >= dn.b + dn.h - 0.5, what .. ": item " .. (i - 1) .. " clear of item " .. i)
	end
end

-- the page as it comes, and with the last answer of every row lit
local function everyPage(w, a, D, what)
	D.ShowSetup("open")
	w:advance(1)
	checkPage(a, what)
	for _, r in ipairs(card(a).rows) do click(w, a, r.seg.buttons[#r.seg.buttons]) end
	checkPage(a, what .. ", all changed")
end

test("you decide: the page fits in English", function()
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
	test("you decide: the page fits in " .. loc .. " with its own words", function() realWidths(function()
		for _, screen in ipairs({ { 1920, 1080 }, { 1024, 768 } }) do
			local w, a, DR, D = setup({ locale = loc, screen = screen })
			T.openDrive(a)
			everyPage(w, a, D, loc .. " " .. screen[1])
			for _, r in ipairs(card(a).rows) do
				if card(a).wide == 440 then eq(r.seg.stacked, false, loc .. ": the answers stand side by side: " .. r.id) end
			end
			ok(card(a).intro:GetText() ~= "Click what you want Wuber to do.", loc .. ": translated")
			T.clean(w)
		end
	end) end)
end

test("you decide: under Daylight UI the page fits and the grip shows", function()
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

test("you decide: every row has its picture; a row without one leaves no gap", function()
	local w, a, DR, D = setup()
	for _, id in ipairs({ "reply", "invite", "price", "leavers", "clickers-none" }) do
		eq(D.SETUP_ART[id], "Interface\\AddOns\\Wuber\\Media\\drive\\" .. id, "the picture of " .. id)
		local f = io.open(T.dir .. "/../Wuber/Media/drive/" .. id .. ".tga", "rb")
		ok(f ~= nil, "its file is there: " .. id)
		if f then f:close() end
	end
	local saved = D.SETUP_ART.reply
	D.SETUP_ART.reply = nil
	D.ShowSetup("again")
	w:advance(1)
	local c = card(a)
	local r = c.rows[1]
	ok(not H.visible(r.art), "no entry: no picture")
	eq(H.rect(r.line).l, H.rect(r).l, "and the words start at the edge")
	D.SETUP_ART.reply = saved
	click(w, a, answerFor(a, "reply", false))
	ok(H.visible(r.art), "an entry: the picture shows")
	local ar = H.rect(r.art)
	ok(math.abs(ar.w - ar.h) < 0.5 and ar.w >= 32, "square: " .. tostring(ar.w) .. "x" .. tostring(ar.h))
	checkPage(a, "with art")
	T.clean(w)
end)

test("you decide: a closed driver has a big button to the setup until it was seen, then one quiet row; both open it", function()
	local w, a, DR, D = setup({ char = { drive = false } })
	if DR.IsOpen() then D.SetOnline(false) w:advance(1) end
	eq(DR.IsOpen(), false, "control: closed")
	a.W.UI.Show() a.W.UI.SelectTab("Drive") a.W.UI.ShowDrive("console") w:advance(1)
	local own = function() return D.ui.console.parts end
	local yes = own().setupcard and own().setupcard.yes
	ok(yes and yes:IsVisible(), "the card with its button")
	ok(not (own().setuprow and own().setuprow:IsShown()), "and no row beside it")
	click(w, a, yes)
	eq(D.SetupShown(), true, "the button opens the setup")
	eq(D.SetupDue(), true, "looking is not seeing it to its end")
	D.SetupDone() w:advance(1)
	ok(not own().setupcard:IsShown(), "the card is gone")
	ok(own().setuprow:IsVisible(), "the row stands there")
	click(w, a, own().setuprow)
	eq(D.SetupShown(), true, "the row opens it too")
	D.SetupDone()
	D.SetOnline(true) w:advance(2)
	eq(DR.IsOpen(), true, "control: open")
	ok(not own().setuprow:IsShown() and not own().setupcard:IsShown(), "nothing of it while open")
	T.clean(w)
end)
