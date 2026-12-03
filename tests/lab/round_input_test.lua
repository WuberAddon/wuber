-- Lab job 4578: an Auto check, Auto round or photo tour started by hand (the Lab bar, /lab auto, /lab tour) never stops and never
-- changes a verdict when the maintainer moves the mouse, clicks, turns the wheel, presses a key or holds Shift. The stops that stay:
-- combat, a loading screen, a trade, a whisper, invite or summon from a real player, /lab auto stop and /lab tour stop, each said in
-- one chat line and saved. Passive play's own tour still stops on any input. Times are the fake game's clock.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab round input: AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function client(w, name, class)
	local c = w:addClient(name or "Anita Lift", { spot = "Undercity", class = class or "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	return c
end

local function world()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w)
	c.env.IsInGuild = function() return true end
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c, c.ns.WuberLab, c.W
end

local function said(c, text)
	for _, line in ipairs(c.chatLines) do if line:find(text, 1, true) then return true end end
	return false
end

local function checksOf(last)
	local out = {}
	for _, r in ipairs(last.results or {}) do out[#out + 1] = r.id .. "|" .. r.view .. "|" .. r.kind .. "|" .. r.status end
	table.sort(out)
	return table.concat(out, "\n")
end

-- the maintainer at the desk: every half second the mouse goes somewhere (half the time over Wuber's window), and in turn a click
-- there, a turn of the wheel, a key, Escape, Shift held for a second, a target, moving
local function fidget(c, k, state)
	local win = c.env.WuberFrame
	local x, y
	state.seed = (state.seed * 1103515245 + 12345) % 2147483648
	local r1 = state.seed % 1000 / 1000
	state.seed = (state.seed * 1103515245 + 12345) % 2147483648
	local r2 = state.seed % 1000 / 1000
	if k % 2 == 0 and win and win:IsVisible() and win:GetLeft() then
		x, y = win:GetLeft() + r1 * win:GetWidth(), win:GetBottom() + r2 * win:GetHeight()
	else
		x, y = 20 + r1 * 1880, 20 + r2 * 1040
	end
	local f = c:moveMouse(x, y)
	if k % 3 == 0 and f then c:click(f, "LeftButton", true) state.clicks = state.clicks + 1 end -- direct-click: f is what Client:moveMouse hit-tested at the cursor
	if k % 3 == 1 and f then c:click(f, "RightButton", true) end -- direct-click: f is what Client:moveMouse hit-tested at the cursor
	if k % 4 == 0 then c:wheel(x, y, k % 8 == 0 and 1 or -1) end
	if k % 5 == 0 then c:pressKey("W") end
	if k % 7 == 0 then
		-- Escape: a frame that holds it back keeps it from the game's own handler (Wuber's window would close)
		if not c:keyTaken("ESCAPE") then c:pressEscape() end
	end
	if k % 6 == 0 then c.mods.shift = true c:fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1) end
	if k % 6 == 2 then c.mods.shift = false c:fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0) end
	if k % 9 == 0 then c:fire("PLAYER_TARGET_CHANGED") end
	if k % 11 == 0 then c:fire("PLAYER_STARTED_MOVING") c:fire("PLAYER_STOPPED_MOVING") end
end

local function runAuto(c, w, opts, noisy)
	local L = c.ns.WuberLab
	local started, why = L.AutoStart(opts)
	ok(started, "the Auto check started: " .. tostring(why))
	local state = { seed = 4578, clicks = 0 }
	local k = 0
	for _ = 1, 12000 do
		if not L.AutoRunning() then break end
		if noisy then k = k + 1 fidget(c, k, state) end
		w:advance(0.5)
	end
	c.mods.shift = false
	ok(not L.AutoRunning(), "the Auto check reached its end")
	return L.lastAuto or {}, state
end

test("lab round input: a hand-started Auto check with the mouse, wheel, keys, Escape, Shift, a target and moving going on all the time ends with the same verdicts", function()
	local w, c, L, W = world()
	L.PassiveSet(true) -- passive play on too: its input watch must not stop a tour it did not start
	local heard = 0
	W.On("GLOBAL_MOUSE_DOWN", function() if L.photo then heard = heard + 1 end end)
	local quiet = runAuto(c, w, { words = { "ride" } })
	eq(quiet.reason, nil, "the quiet run ran to its end")
	local noisy, state = runAuto(c, w, { words = { "ride" } }, true)
	eq(noisy.reason, nil, "the busy run ran to its end too (not stopped by: " .. tostring(noisy.reason) .. ")")
	ok(state.clicks > 10, "the mouse clicked " .. state.clicks .. " times")
	eq(#noisy.screens, #quiet.screens, "every screen was checked")
	eq(checksOf(noisy), checksOf(quiet), "the same verdict on every check")
	eq(heard, 0, "no real press reached Wuber while the Auto check ran")
	local cursorRows = 0
	for _, r in ipairs(noisy.results or {}) do
		for _, v in pairs(r) do if type(v) == "string" and v:find("the cursor is over it", 1, true) then cursorRows = cursorRows + 1 end end
	end
	eq(cursorRows, 0, "no row reads where the real cursor rests")
	ok(said(c, "clicks, keys and the mouse are ignored"), "the start line says the mouse and keys are ignored")
	ok(not said(c, "a click anywhere stops it"), "and not that a click stops it")
	L.PassiveSet(false)
	clean(w)
end)

test("lab round input: a hand-started tour ignores a click on the catcher (one log line), keeps Escape from Wuber's window and passes other keys on", function()
	local w, c, L, W = world()
	ok(L.TourStart({ only = { "home", "trips" } }), "the tour started")
	w:advance(1)
	local catcher = c.env.WuberLabPhotoCatcher
	c:clickOn(catcher)
	c:clickOn(catcher, "RightButton")
	c:wheel(960, 540, 1)
	w:advance(0.5)
	ok(L.Touring(), "a click and the wheel did not stop it")
	eq(c:keyTaken("ESCAPE"), catcher, "Escape is held back")
	eq(c:keyTaken("W"), nil, "W is passed on (the player can still move or type)")
	eq(c:keyTaken("ENTER"), nil, "Enter is passed on (/lab tour stop can be typed)")
	ok(c.env.WuberFrame:IsShown(), "Wuber's window is still open")
	local n = 0
	for _, line in ipairs(L.db and L.db.log or {}) do if tostring(line):find("a click during the tour: ignored", 1, true) then n = n + 1 end end
	ok(n <= 1, "at most one log line for the clicks: " .. n)
	c:slash("/lab tour stop")
	ok(not L.Touring(), "/lab tour stop stops it")
	eq(L.lastTour.reason, "/lab tour stop", "the reason")
	eq(c.env.WuberLabDB.photoTour.stopped, "/lab tour stop", "the reason is saved")
	ok(said(c, "photo tour stopped (/lab tour stop)"), "one chat line says why")
	eq(c:keyTaken("ESCAPE"), nil, "after the tour Escape is the game's again")
	eq(catcher:IsKeyboardEnabled(), false, "the catcher takes no keys after the tour")
	clean(w)
end)

-- the stops that stay: name, what happens, the reason
local STOPS = {
	{ "combat", function(w, c) w:enterCombat(c) end, "combat started" },
	{ "a loading screen", function(w, c) c:fire("LOADING_SCREEN_ENABLED") end, "a loading screen" },
	{ "a trade", function(w, c) c:fire("TRADE_SHOW") end, "a trade" },
	{ "a whisper", function(w, c) c:fire("CHAT_MSG_WHISPER", "hi, are you about?", "Bob Stone") end, "a whisper from a real player" },
	{ "an invite", function(w, c) c:fire("PARTY_INVITE_REQUEST", "Bob Stone") end, "an invite from a real player" },
	{ "a summon", function(w, c) c:fire("CONFIRM_SUMMON") end, "a summon from a real player" },
	{ "/lab auto stop", function(w, c) c:slash("/lab auto stop") end, "/lab auto stop" },
}

test("lab round input: combat, a loading screen, a trade, a whisper, an invite, a summon and /lab auto stop still stop it, each with one chat line and the reason saved", function()
	for _, case in ipairs(STOPS) do
		local w, c, L, W = world()
		local whispers = 0
		W.On("CHAT_MSG_WHISPER", function() whispers = whispers + 1 end)
		ok(L.AutoStart({ words = { "ride" } }), case[1] .. ": the Auto check started")
		w:advance(3)
		ok(L.AutoRunning(), case[1] .. ": under way")
		case[2](w, c)
		w:advance(0.5)
		ok(not L.AutoRunning(), case[1] .. ": stopped")
		eq(L.lastAuto and L.lastAuto.reason, case[3], case[1] .. ": the reason")
		eq(c.env.WuberLabDB.autoCheck and c.env.WuberLabDB.autoCheck.reason, case[3], case[1] .. ": the reason is saved")
		ok(said(c, "Auto check stopped (" .. case[3] .. ")"), case[1] .. ": one chat line says why")
		if case[1] == "a whisper" then eq(whispers, 1, "Wuber heard the whisper once the tour had put its data back") end
		if case[1] == "combat" then w:leaveCombat(c) end
		clean(w)
	end
end)

test("lab round input: passive play's own tour still stops on a click and on the wheel", function()
	for _, case in ipairs({ { "a click", function(c) c:clickOn(c.env.WuberLabPhotoCatcher) end }, { "the mouse wheel", function(c) c:wheel(960, 540, 1) end } }) do
		local w, c, L = world()
		ok(L.TourStart({ passive = true, only = { "home", "trips" } }), case[1] .. ": passive play's tour started")
		w:advance(1)
		case[2](c)
		ok(not L.Touring(), case[1] .. ": stopped")
		eq(L.lastTour.reason, case[1], case[1] .. ": the reason")
		clean(w)
	end
end)

test("lab round input: a tour started by hand right after passive play's own ended is not stopped by a key or a click", function()
	local w = newWorld()
	local c = client(w, "Wuber Rocks", "MAGE")
	local L = c.ns.WuberLab
	L.PASSIVE.IDLE, L.PASSIVE.COUNTDOWN = 10, 2
	c.env.IsResting = function() return true end
	L.PassiveSet(true)
	for _ = 1, 160 do
		if L.Touring() then break end
		w:advance(0.25)
	end
	ok(L.Touring() and L.TourPassive(), "passive play's own tour started")
	w:advance(3)
	L.TourStop("test") -- it ends; the next one is started by hand before passive play's clock has noticed
	ok(L.TourStart({ only = { "home", "trips" } }), "a tour started by hand")
	ok(not L.TourPassive(), "not a passive tour")
	c:fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
	c.cursorX = (c.cursorX or 960) + 80
	w:advance(0.5)
	c:clickOn(c.env.WuberLabPhotoCatcher)
	w:advance(0.5)
	ok(L.Touring(), "the hand-started tour goes on (stopped by: " .. tostring(L.lastTour and L.lastTour.reason) .. ")")
	L.TourStop("test")
	L.PassiveSet(false)
	clean(w)
end)

-- (job 4587) the Lab's own window-to-window messages are never "a real player": a four-window run's WLAB whisper from another
-- window stopped a hand-started tour after 16 shots (tests/lab_run.lua). Wuber's own addon whisper still counts.
test("lab round input: the Lab's own addon whispers never stop a tour; Wuber's still do", function()
	local w, c, L, W = world()
	local wp = W.PREFIX or "WUBER"
	for _, p in ipairs({ L.PLAN_PREFIX or "WLAB", "WLABSM", "WuberLabT" }) do
		eq(L.PhotoIsReal("CHAT_MSG_ADDON", p, "SIM~hi", "WHISPER", "Farra Way"), nil, p .. " is the Lab's own")
	end
	ok(L.PhotoIsReal("CHAT_MSG_ADDON", wp, "x", "WHISPER", "Mia Runner"), "Wuber's addon whisper from a real player")
	eq(L.PhotoIsReal("CHAT_MSG_ADDON", wp, "x", "PARTY", "Mia Runner"), nil, "not a whisper")
	ok(L.PhotoIsReal("CHAT_MSG_WHISPER", "hi", "Mia Runner"), "a whisper")
	clean(w)
end)

-- (job 4588) other addons' whispers never stop a tour (a capital city is full of them); only Wuber's own prefixes count
test("lab round input: only Wuber's own addon whispers stop a tour, other addons' never do", function()
	local w, c, L, W = world()
	eq(L.PhotoIsReal("CHAT_MSG_ADDON", "OtherAddon", "x", "WHISPER", "Mia Runner"), nil, "another addon's whisper")
	eq(L.PhotoIsReal("CHAT_MSG_ADDON", "WLAB", "SIM~hi", "WHISPER", "Farra Way"), nil, "the Lab's own")
	eq(L.PhotoIsReal("CHAT_MSG_ADDON", "WUBER", "x", "PARTY", "Mia Runner"), nil, "not a whisper")
	local why = L.PhotoIsReal("CHAT_MSG_ADDON", "WUBER", "x", "WHISPER", "Mia Runner-SomeRealm")
	eq(why, "a Wuber message from Mia Runner", "WUBER whisper names the sender, realm cut off")
	ok(L.PhotoIsReal("CHAT_MSG_ADDON", "WUBERT", "x", "WHISPER", "Mia Runner"), "WUBERT (the driver one) counts")
	ok(L.PhotoIsReal("CHAT_MSG_WHISPER", "hi", "Mia Runner"), "a plain whisper")
	clean(w)
end)
