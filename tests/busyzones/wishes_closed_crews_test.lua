-- Wishes reach closed crews (2.6.5 step 05a): a Warlock who is online with a full crew in their group (265-D14:
-- DR.on and DR.Mode() == "sell" and not DR.CrewShort()), not open, not in combat or an instance, gets one quiet toast
-- when BOUNTY "demand" fires and a place has 2 or more riders: "2 riders want Gadgetzan  [Open my shift]".
-- Caps: once per place per hour; at most three notes per hour; saved with time() across /reload; off when watchBounty
-- is off. [Open my shift] calls the same function as the Open button (W.Driver.SetOnline(true)).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOCK = "Mia Warlock"
local C1, C2 = "Bea Helper", "Cal Helper"
local R1, R2, R3, R4 = "Dan Rider", "Eva Rider", "Fay Rider", "Gus Rider"
local R5, R6, R7, R8 = "Hal Rider", "Ivy Rider", "Jay Rider", "Kay Rider"
local SPOT = "Undercity"

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

local function installCapture(client)
	local captured = {}
	local origToast = client.W.UI.Toast
	client.W.UI.Toast = function(text, kind, onClick, direct, button)
		local t = origToast(text, kind, onClick, direct, button)
		if t and kind == "ask" then
			captured[#captured + 1] = { text = text, kind = kind, frame = t }
		end
		return t
	end
	return captured
end

local function makeWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local class = opts.class or "WARLOCK"
	local captain = opts.captain or ""
	local crew = opts.crew or {
		{ name = C1, role = "helper", app = false },
		{ name = C2, role = "helper", app = false },
	}
	local chars = {
		[key(LOCK)] = { captain = captain, wizard = true, crew = crew, mode = opts.mode or "sell" },
	}
	local d = w:addClient(LOCK, {
		spot = SPOT,
		class = class,
		crewRule = true,
		saved = { Wuber = { chars = chars } },
	})
	d.crewRule = true
	w:addBot(C1, { spot = SPOT, class = "MAGE" })
	w:addBot(C2, { spot = SPOT, class = "PRIEST" })
	for _, r in ipairs({ R1, R2, R3, R4, R5, R6, R7, R8 }) do
		w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" })
	end
	T.settle(w)
	if opts.grouped ~= false then
		if opts.shortGroup then
			w:group({ LOCK, C1 })
		else
			w:group({ LOCK, C1, C2 })
		end
	end
	w:advance(2)
	local captured = installCapture(d)
	return w, d, captured
end

local function pinWish(w, riderName, place, copper)
	w:inject(riderName, string.format("W~1~%s~%d~H~30", place, copper or 6000), "CHANNEL")
end

test("wishes closed crews: 1 rider gives none, 2 riders give one toast, repeat within hour gives none, 4th place in hour gives none, after hour gives again", function()
	local w, d, captured = makeWorld()
	eq(d.W.Drive.IsOpen(), false, "Warlock starts closed")
	eq(d.W.Drive.CrewShort(), false, "full crew is in the group")

	-- 1 rider for Gadgetzan -> no note
	pinWish(w, R1, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "one rider: no note")

	-- 2nd rider for Gadgetzan -> 1st note
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "two riders: one note")
	eq(captured[1].text, "2 riders want Gadgetzan", "note text names count and place")
	local t1 = captured[1].frame
	ok(t1 and t1.action and t1.action:IsShown(), "Open my shift action pill is shown")
	eq(t1.action.label:GetText(), "Open my shift", "button reads Open my shift")

	-- Same place again within the hour (3rd rider pins Gadgetzan 10 min later) -> none
	w:advance(600)
	pinWish(w, R3, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "same place again within the hour: no second note")

	-- 2nd place within the hour (Booty Bay, 2 riders; 31s past R3's previous send for Net.Bounty's CHANGE_GAP) -> 2nd note
	w:advance(31)
	pinWish(w, R3, "Booty Bay")
	pinWish(w, R4, "Booty Bay")
	w:advance(1)
	eq(#captured, 2, "second place within the hour: second note")
	eq(captured[2].text, "2 riders want Booty Bay", "names second place")

	-- 3rd place within the hour (Everlook, 2 riders) -> 3rd note
	pinWish(w, R5, "Everlook")
	pinWish(w, R6, "Everlook")
	w:advance(1)
	eq(#captured, 3, "third place within the hour: third note")
	eq(captured[3].text, "2 riders want Everlook", "names third place")

	-- 4th place within the hour (Ratchet, 2 riders) -> capped at 3 per hour
	pinWish(w, R7, "Ratchet")
	pinWish(w, R8, "Ratchet")
	w:advance(1)
	eq(#captured, 3, "fourth place within the hour: capped at three notes an hour")

	-- Advance past 1 hour from the first note -> both the 3/hour cap and Gadgetzan's 1-hour place cap lift
	w:advance(3100)
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 4, "after an hour: note allowed again")
	eq(captured[4].text, "2 riders want Gadgetzan", "Gadgetzan allowed again after an hour")
	T.clean(w)
end)

test("wishes closed crews: 265-D14 crew online but not in group gives none; short group gives none; full group gives note", function()
	-- Crew bots C1 and C2 are online in Undercity, NOT in the Warlock's group
	local w, d, captured = makeWorld({ grouped = false })
	eq(d.W.Drive.CrewShort(), true, "crew online outside group is still CrewShort")
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "crew online but not in group: no note (265-D14)")

	-- Only 1 clicker in group (short crew: 2 of 3) -> still no note
	w:group({ LOCK, C1 })
	w:advance(2)
	eq(d.W.Drive.CrewShort(), true, "1 clicker in group is still CrewShort")
	pinWish(w, R3, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "short crew in group: no note")

	-- Full crew joins the group (3 of 3) -> next wish update gives the note
	w:group({ LOCK, C1, C2 })
	w:advance(2)
	eq(d.W.Drive.CrewShort(), false, "2 clickers + Warlock in group is full crew")
	pinWish(w, R4, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "full crew in group: note fires")
	eq(captured[1].text, "4 riders want Gadgetzan", "counts all four riders")
	T.clean(w)
end)

test("wishes closed crews: open, raid mode, DR.on, watchBounty, combat, instance, MayOpen, and sticky portal tested both ways", function()
	local w, d, captured = makeWorld()
	local W, DR, D = d.W, d.W.Drive, d.W.Driver

	-- 1. Open vs closed
	eq(D.SetOnline(true), true, "open shift")
	eq(DR.IsOpen(), true, "driver is open")
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "while open: no note")

	eq(D.SetOnline(false, nil, true), true, "close shift")
	eq(DR.IsOpen(), false, "driver is closed again")

	-- 2. Raid mode vs sell mode
	DR.char().mode = "raid"
	pinWish(w, R3, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "raid mode: no note")
	DR.char().mode = "sell"

	-- 3. DR.on false vs true
	DR.on = false
	pinWish(w, R4, "Gadgetzan")
	w:advance(1)
	eq(#captured, 0, "DR.on false: no note")
	DR.on = true

	-- 4. watchBounty switch off vs on
	DR.SetOpt("watchBounty", false)
	pinWish(w, R5, "Booty Bay")
	pinWish(w, R6, "Booty Bay")
	w:advance(1)
	eq(#captured, 0, "watchBounty off: no note")
	DR.SetOpt("watchBounty", true)

	-- 5. Combat vs out of combat (does not queue for after combat or spend cap)
	w:enterCombat(d)
	pinWish(w, R5, "Everlook")
	pinWish(w, R6, "Everlook")
	w:advance(2)
	eq(#captured, 0, "in combat: no note")
	w:leaveCombat(d)
	w:advance(3)
	eq(#captured, 0, "leaving combat does not pop a queued stale note")

	-- 6. Instance vs outside instance
	d.env.IsInInstance = function() return true, "party" end
	pinWish(w, R7, "Ratchet")
	pinWish(w, R8, "Ratchet")
	w:advance(1)
	eq(#captured, 0, "in an instance: no note")
	d.env.IsInInstance = function() return false, "none" end

	-- 7. UI.MayOpen("toast") false vs true (31s past R1..R4's earlier Gadgetzan sends for Net.Bounty's CHANGE_GAP)
	w:advance(31)
	local origMay = W.UI.MayOpen
	W.UI.MayOpen = function(what)
		if what == "toast" then return false, "map" end
		return origMay(what)
	end
	pinWish(w, R1, "Booty Bay")
	pinWish(w, R2, "Booty Bay")
	w:advance(1)
	eq(#captured, 0, "MayOpen(toast) false: no note and no cap spent")
	W.UI.MayOpen = origMay

	-- 8. Sticky portal toast up suppresses without spending cap
	local portal = W.UI.Toast("Click the portal", "portal", function() end)
	ok(portal ~= nil, "sticky portal toast is up")
	pinWish(w, R3, "Booty Bay")
	w:advance(1)
	eq(#captured, 0, "sticky portal toast suppresses ask toast without spending cap")
	d:clickOn(portal)
	w:advance(1)

	-- Now all guards are clear -> note fires!
	pinWish(w, R4, "Booty Bay")
	w:advance(1)
	eq(#captured, 1, "all guards clear: note fires")
	eq(captured[1].text, "4 riders want Booty Bay", "Booty Bay note shows")
	T.clean(w)
end)

test("wishes closed crews: non-Warlock and follower crew member get no note; captain Warlock gets note", function()
	-- Non-Warlock class
	local w1, _, capMage = makeWorld({ class = "MAGE" })
	pinWish(w1, R1, "Gadgetzan")
	pinWish(w1, R2, "Gadgetzan")
	w1:advance(1)
	eq(#capMage, 0, "non-Warlock: no note")
	T.clean(w1)

	-- Follower crew Warlock (captain ~= "")
	local w2, d2, capFollower = makeWorld({ captain = "Anita Lift" })
	pinWish(w2, R1, "Gadgetzan")
	pinWish(w2, R2, "Gadgetzan")
	w2:advance(1)
	eq(#capFollower, 0, "follower crew Warlock: no note")

	-- Promote to captain ("") -> gets note
	d2.W.Drive.char().captain = ""
	pinWish(w2, R3, "Gadgetzan")
	w2:advance(1)
	eq(#capFollower, 1, "captain Warlock: gets note")
	T.clean(w2)
end)

test("wishes closed crews: clicking [Open my shift] calls W.Driver.SetOnline(true), same as the Open button, and respects combat", function()
	local w, d, captured = makeWorld()
	local D, DR = d.W.Driver, d.W.Drive

	-- Verify what the console's real Open button calls when clicked
	if d.W.UI.WindowWide then d.W.UI.WindowWide(false) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(2)
	D.RefreshNow()
	local consoleCalls = {}
	local realSetOnline = D.SetOnline
	D.SetOnline = function(on, ...)
		consoleCalls[#consoleCalls + 1] = on
		return realSetOnline(on, ...)
	end
	local openBtn = D.ui and D.ui.console and D.ui.console.open
	ok(openBtn and openBtn:IsShown(), "console Open button is visible")
	d:clickOn(openBtn)
	eq(#consoleCalls, 1, "console Open button called D.SetOnline once")
	eq(consoleCalls[1], true, "console Open button passed true to D.SetOnline")
	eq(DR.IsOpen(), true, "console Open button opened the shift")

	-- Close shift again so the Warlock is closed for the wish toast
	realSetOnline(false, nil, true)
	eq(DR.IsOpen(), false, "shift closed again")
	w:advance(5) -- (the "Shift closed" note has its time: news does not push it off)

	-- Trigger wish toast
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "wish toast shown")
	local toastFrame = captured[1].frame
	ok(toastFrame and toastFrame.action and toastFrame.action:IsShown(), "[Open my shift] pill is visible")

	-- Click the real [Open my shift] pill while out of combat
	local toastCalls = {}
	D.SetOnline = function(on, ...)
		toastCalls[#toastCalls + 1] = on
		return realSetOnline(on, ...)
	end
	d:clickOn(toastFrame.action)
	w:advance(1)
	eq(#toastCalls, 1, "[Open my shift] called D.SetOnline once")
	eq(toastCalls[1], true, "[Open my shift] passed true to D.SetOnline (same as Open button)")
	eq(DR.IsOpen(), true, "shift is now open")

	-- Also verify combat guard if Warlock enters combat after toast appears
	realSetOnline(false, nil, true)
	pinWish(w, R3, "Booty Bay")
	pinWish(w, R4, "Booty Bay")
	w:advance(1)
	eq(#captured, 2, "second toast shown out of combat")
	w:enterCombat(d)
	d:clickOn(captured[2].frame.action)
	w:advance(1)
	eq(#toastCalls, 1, "clicking [Open my shift] in combat does not call D.SetOnline")
	eq(DR.IsOpen(), false, "stays closed in combat")
	w:leaveCombat(d)
	T.clean(w)
end)

test("wishes closed crews: per-place cap and 3-per-hour cap are saved with time and survive /reload", function()
	local w, d, captured = makeWorld()

	-- 1st note: Gadgetzan
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "first note before reload")
	local saved = d.W.db and d.W.db.drive and d.W.db.drive.wishToast
	ok(type(saved) == "table" and type(saved.at) == "table" and type(saved.byPlace) == "table", "caps saved in W.db.drive.wishToast with timestamps")

	-- /reload after 5 minutes: Gadgetzan re-broadcasts -> must NOT repeat
	w:advance(300)
	d = w:reload(d)
	d.crewRule = true
	w:advance(2)
	local capAfter1 = installCapture(d)
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#capAfter1, 0, "/reload does not repeat Gadgetzan within the hour")

	-- 2nd and 3rd places after reload -> allowed (up to 3 total in the hour)
	pinWish(w, R3, "Booty Bay")
	pinWish(w, R4, "Booty Bay")
	w:advance(1)
	eq(#capAfter1, 1, "2nd place allowed after reload")

	pinWish(w, R5, "Everlook")
	pinWish(w, R6, "Everlook")
	w:advance(1)
	eq(#capAfter1, 2, "3rd place allowed after reload (3 total in the hour)")

	-- Second /reload: 4th place within the hour -> still blocked by saved 3/hour cap
	w:advance(120)
	d = w:reload(d)
	d.crewRule = true
	w:advance(2)
	local capAfter2 = installCapture(d)
	pinWish(w, R7, "Ratchet")
	pinWish(w, R8, "Ratchet")
	w:advance(1)
	eq(#capAfter2, 0, "3-an-hour cap survives /reload")

	-- Advance past 1 hour from the first note -> 4th place now allowed
	w:advance(3300)
	pinWish(w, R7, "Ratchet")
	pinWish(w, R8, "Ratchet")
	w:advance(1)
	eq(#capAfter2, 1, "after 1 hour expires, new note allowed after reload")
	eq(capAfter2[1].text, "2 riders want Ratchet", "Ratchet note fires")
	T.clean(w)
end)

test("wishes closed crews: pooled toast frame keeps its dynamic tooltip for later toasts", function()
	local w, d, captured = makeWorld()
	pinWish(w, R1, "Gadgetzan")
	pinWish(w, R2, "Gadgetzan")
	w:advance(1)
	eq(#captured, 1, "wish toast shown")
	local t1 = captured[1].frame
	local S = T.H.state
	S[t1].scripts.OnEnter(t1)
	local card = d.env.WuberTip
	ok(card and card:IsShown(), "tip card shows on wish toast")
	eq(card.lines[1].words, "Click to open your driver console.", "wish toast tip opens driver console")
	S[t1].scripts.OnLeave(t1)

	-- Let t1 expire and fade out so it returns to UI.Toasts's toastPool
	w:advance(5)

	-- Show a favourite-driver toast that reuses the pooled frame
	local t2 = d.W.UI.Toast("Mia is online", "favonline", function() end)
	eq(t2, t1, "pooled toast frame reused")
	S[t2].scripts.OnEnter(t2)
	ok(card and card:IsShown(), "tip card shows on reused toast")
	eq(card.lines[1].words, "Click to see this driver and book a ride.", "reused pooled toast keeps its own dynamic tooltip")
	S[t2].scripts.OnLeave(t2)
	T.clean(w)
end)
