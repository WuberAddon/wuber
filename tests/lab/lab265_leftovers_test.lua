-- Wuber Lab, the four older "look" rows of the 2.6.5 Auto round (12 Dec 2026). Each was the check's own fault, not Wuber's:
--   264-07 / 264-06a  the 2.6.4 Realm type and Driving Trophy shelf checks asked for W.RealmType and a module "UI.Shelf", names Wuber
--                     never had ("check returned false" on every Wuber). They now read the real thing: W.Ruleset and the Settings >
--                     Window row; UI.OpenShelf over the Trips tab and its Driving group.
--   BUTTONS-CLICK     Earnings' "30 days" was held to the heat map's title, which Simple mode does not draw; the round was in Simple
--                     mode because a check that broke half-way (11b) never put Advanced, the crew functions and the character's
--                     flags back. Both are mended: a broken check is put back, and the click is held to the lit range in either mode.
--   GL-04             the key binding check looked 0.7 s after the key's action; in the real game the close call alone took 0.75 s
--                     with every tour screen built, so the window still counted as shown and the second action shut it again
--                     ("true, true, false"). It now waits until the window has changed (3 s at most).
-- On the Lab as it was six of the eight tests fail (the four fixes, and the two 2.6.4 guards, whose rows named nothing); the guards for
-- the click and the key pass on both. Skipped with one passing note when the Lab isn't there.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/AutoSteps7.lua") then
	test("lab 2.6.5 leftovers: AutoSteps7.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

-- a Wuber with one line changed: the exact text must be in the file (a changed file fails the test loudly, not silently)
local function undo(file, find, repl)
	return function(addon, f, text)
		if addon ~= "Wuber" or not f:gsub("\\", "/"):find(file, 1, true) then return text end
		text = text:gsub("\r\n", "\n")
		local s, e = text:find(find, 1, true)
		if not s then error("the changed copy's text is not in " .. file .. ": " .. find) end
		return text:sub(1, s - 1) .. repl .. text:sub(e + 1)
	end
end

local function world(rewrite)
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080, rewrite = rewrite })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	c.W.UI.Toggle(true)
	w:advance(2)
	return w, c
end

-- the Auto check over the named screens, to its end: the saved result
local function auto(w, c, words)
	local L = c.ns.WuberLab
	local started, why = L.AutoStart({ words = words })
	ok(started, "the Auto check started: " .. tostring(why))
	for _ = 1, 3000 do
		if not L.AutoRunning() then break end
		w:advance(0.25)
	end
	ok(not L.AutoRunning(), "the Auto check reached its end")
	return L.lastAuto or {}
end

local function row(last, kind)
	for _, r in ipairs(last.results or {}) do
		if r.kind == "verify " .. kind then return r end
	end
	return nil
end
local function says(r) return r and (tostring(r.status) .. ": " .. tostring(r.detail)) or "no such row" end

-- ---------------------------------------------------------------------------
-- 264-07 / 264-06a
-- ---------------------------------------------------------------------------

test("lab 2.6.5 leftovers: the 2.6.4 local checks pass on the current Wuber (Realm type row, Driving Trophy shelf)", function()
	local w, c = world()
	local last = auto(w, c, { "a_264_checks" })
	for _, kind in ipairs({ "2.6.4 Realm type", "2.6.4 Pioneer wiring", "2.6.4 Clickers tab", "2.6.4 Driving Trophy shelf" }) do
		local r = row(last, kind)
		eq(r and r.status, "pass", kind .. ": " .. says(r))
	end
	local shelf = row(last, "2.6.4 Driving Trophy shelf")
	ok(shelf and tostring(shelf.detail):find("Driving group", 1, true), "the shelf row says what it proved: " .. says(shelf))
	ok(not (c.W.UI.ShelfShown and c.W.UI.ShelfShown()), "the shelf is put away again")
	clean(w)
end)

test("lab 2.6.5 leftovers: guard, a Wuber whose Settings lost the Realm type row says look for 264-07", function()
	local w, c = world(undo("UI/Settings/ThemePicker.lua", "st.realmTypeRow = r", "st.realmTypeRowGone = r"))
	local r = row(auto(w, c, { "a_264_checks" }), "2.6.4 Realm type")
	eq(r and r.status, "look", says(r))
	ok(r and tostring(r.detail):find("Realm type row", 1, true), "and names the row: " .. says(r))
	clean(w)
end)

test("lab 2.6.5 leftovers: guard, a Wuber whose Trophy shelf lost its Driving group says look for 264-06a", function()
	local w, c = world(undo("UI/Rider/Shelf.lua", '{ id = "driving", title = W.L["Driving"] },', ""))
	local r = row(auto(w, c, { "a_264_checks" }), "2.6.4 Driving Trophy shelf")
	eq(r and r.status, "look", says(r))
	ok(r and tostring(r.detail):find("Driving", 1, true), "and names the group: " .. says(r))
	clean(w)
end)

-- ---------------------------------------------------------------------------
-- BUTTONS-CLICK: Earnings > 30 days
-- ---------------------------------------------------------------------------

test("lab 2.6.5 leftovers: Earnings' 30 days click passes in Simple mode too (no heat map there), and in Advanced as before", function()
	for _, adv in ipairs({ false, true }) do
		local w, c = world()
		c.W.SetAdvanced(adv)
		w:advance(1)
		local r = row(auto(w, c, { "a_click_earnings" }), "click earnings > 30 days")
		eq(r and r.status, "pass", (adv and "Advanced: " or "Simple: ") .. says(r))
		eq(c.W.Advanced(), adv, "the mode is left as it was")
		clean(w)
	end
end)

test("lab 2.6.5 leftovers: guard, a dead 30 days tab still fails the click pass in Simple mode", function()
	local w, c = world(undo("UI/Driver/Earnings.lua", '}, "today", function(v) s.range = v s.update() end, segW, 26, { byLabel = true })',
		'}, "today", function(v) end, segW, 26, { byLabel = true })'))
	c.W.SetAdvanced(false)
	w:advance(1)
	local r = row(auto(w, c, { "a_click_earnings" }), "click earnings > 30 days")
	eq(r and r.status, "look", says(r))
	clean(w)
end)

-- ---------------------------------------------------------------------------
-- a check that breaks half-way is put back
-- ---------------------------------------------------------------------------

test("lab 2.6.5 leftovers: a check that breaks half-way (11b) is put back: Advanced, the crew functions and the character's flags, and Earnings' 30 days still passes after it", function()
	local w, c = world()
	local W, L = c.W, c.ns.WuberLab
	W.SetAdvanced(true)
	w:advance(1)
	local UI, D, DR = W.UI, W.Driver, W.Drive
	local function snap()
		local ch = W.Char()
		return { adv = W.Advanced(), crew = DR.Crew, here = DR.CrewHere, isOpen = DR.IsOpen, sorted = DR.Sorted, count = D.CrewCount,
			inGroup = W.InGroup, door = ch.frontDoor, welcomed = ch.welcomed, wizard = ch.wizard }
	end
	local screen
	for _, s in ipairs(L.AUTO_SCREENS) do if s.id == "a_263_settings" then screen = s end end
	ok(screen and type(screen.post) == "function", "the 2.6.3 Settings screen is there")
	-- the game stops the script inside check 11b, after it switched to Simple mode and replaced the crew functions
	-- (the real game's "script ran too long"): the check's first move to the Drive tab breaks
	local post, select0, inPost, before, after, broke = screen.post, UI.SelectTab, false, nil, nil, 0
	local inGroup0 = W.InGroup
	UI.SelectTab = function(tab, ...)
		local r = select0(tab, ...)
		if inPost and tab == "Drive" and W.InGroup ~= inGroup0 then
			broke = broke + 1
			error("script ran too long")
		end
		return r
	end
	screen.post = function(...)
		before = snap()
		inPost = true
		local r = post(...)
		inPost = false
		after = snap()
		return r
	end
	local last = auto(w, c, { "a_263_settings", "a_click_earnings" })
	screen.post, UI.SelectTab = post, select0
	ok(broke >= 1, "the check was broken half-way")
	local r11 = row(last, "11b Solo Warlock Simple Drive tab")
	eq(r11 and r11.status, "look", says(r11))
	ok(r11 and tostring(r11.detail):find("check broke", 1, true), "and says it broke: " .. says(r11))
	ok(before and after, "the screen's checks ran")
	eq(before.adv, true, "Advanced before the checks")
	for _, k in ipairs({ "adv", "crew", "here", "isOpen", "sorted", "count", "inGroup", "door", "welcomed", "wizard" }) do
		ok(after[k] == before[k], k .. " is as it was before the broken check (" .. tostring(before[k]) .. " -> " .. tostring(after[k]) .. ")")
	end
	local r30 = row(last, "click earnings > 30 days")
	eq(r30 and r30.status, "pass", "the screen after it: " .. says(r30))
	clean(w)
end)

-- ---------------------------------------------------------------------------
-- GL-04: the key binding
-- ---------------------------------------------------------------------------

test("lab 2.6.5 leftovers: the key binding check passes when the close takes longer than 0.7 s to show (the real game's slow close)", function()
	local w, c = world()
	local W = c.W
	-- the real game: the window is still on screen 0.7 s after the key's action (a 0.75 s close call, then the animation)
	local A = W.Theme.Animate
	local zoomOut = A.ZoomOut
	A.ZoomOut = function(frame, x, y, _, to, onDone) return zoomOut(frame, x, y, 1.0, to, onDone) end
	W.UI.Toggle(false)
	w:advance(0.75)
	ok(W.UI.IsShown(), "the slowed close is still on screen 0.75 s later")
	w:advance(1)
	ok(not W.UI.IsShown(), "and gone a second after that")
	W.UI.Toggle(true)
	w:advance(2)
	local r = row(auto(w, c, { "a_keybinding" }), "binding runs")
	A.ZoomOut = zoomOut
	eq(r and r.status, "pass", says(r))
	ok(r and tostring(r.detail):find("run once the window closed, run again it opened", 1, true), "closed, then opened: " .. says(r))
	clean(w)
end)

test("lab 2.6.5 leftovers: guard, a key whose action does nothing still fails the key binding check", function()
	local w, c = world()
	c.env.SlashCmdList["WUBER"] = function() end
	local r = row(auto(w, c, { "a_keybinding" }), "binding runs")
	eq(r and r.status, "look", says(r))
	ok(r and tostring(r.detail):find("the window was true, after the key's action true", 1, true), "and says the window never moved: " .. says(r))
	clean(w)
end)
