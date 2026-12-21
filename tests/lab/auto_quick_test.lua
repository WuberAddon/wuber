-- Lab Auto Quick Mode: verifies login clean, main window open/close, touched-scenes filtering (< 3 min),
-- one-line PASS/FAIL output, WuberLabDB.autoCheck fields, WuberDB exact restoration, zero network traffic,
-- /lab auto all full tour, and Lab bar Auto check / Full Auto check wiring.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(LAB_DIR .. "/AutoCheck.lua") then
	test("lab auto quick: AutoCheck.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function serialize(v, out)
	local ty = type(v)
	if ty == "string" then
		out[#out + 1] = string.format("%q", v)
	elseif ty == "number" or ty == "boolean" or ty == "nil" then
		out[#out + 1] = tostring(v)
	elseif ty == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
			return type(a) < type(b)
		end)
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			out[#out + 1] = "["
			serialize(k, out)
			out[#out + 1] = "]="
			serialize(v[k], out)
			out[#out + 1] = ","
		end
		out[#out + 1] = "}"
	else
		out[#out + 1] = "<" .. ty .. ">"
	end
end

local function dbText(c)
	local out = {}
	serialize(c.env.WuberDB, out)
	return table.concat(out)
end

local function noClock(W)
	local lg = W.db and W.db.drive and W.db.drive.log
	if type(lg) == "table" then
		for _, k in ipairs({ "seen", "open", "rivals", "wreq", "wdec" }) do
			if type(lg[k]) == "table" then lg[k] = {} end
		end
	end
end

local SENT_LOGS = { "addonLog", "whispers", "chatPosts", "invites" }
local function sentMarks(w)
	local m = {}
	for _, k in ipairs(SENT_LOGS) do m[k] = #(w[k] or {}) end
	return m
end

local function sentDuring(w, name, marks, endAt)
	local n = 0
	for _, k in ipairs(SENT_LOGS) do
		local log = w[k] or {}
		for i = (marks[k] or 0) + 1, #log do
			local e = log[i]
			local isRoutePing = k == "addonLog" and endAt and (e.at or 0) >= endAt
				and (e.chatType == "GUILD" or e.chatType == "PARTY" or e.chatType == "RAID")
				and type(e.text) == "string" and (e.text:find("^Q~") or e.text:find("^K~"))
			if e.from == name and not isRoutePing then n = n + 1 end
		end
	end
	return n
end

local function client(w)
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.1, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	return c
end

local function runAuto(c, w, opts, stopAfter)
	local L = c.ns.WuberLab
	local started, why = L.AutoStart(opts)
	ok(started, "AutoStart succeeded: " .. tostring(why))
	local endAt = w.time
	for i = 1, 1000 do
		if not L.AutoRunning() then break end
		if stopAfter and i >= stopAfter then L.AutoStop("test") break end
		endAt = w.time
		w:advance(1)
	end
	ok(not L.AutoRunning(), "Auto check ended")
	return L.db.autoCheck or L.lastAuto or {}, endAt
end

local function chatHas(c, pattern)
	for _, line in ipairs(c.chatLines or {}) do
		if tostring(line):find(pattern) then return tostring(line) end
	end
	return nil
end

local function screenIds(ac)
	local set, list = {}, {}
	for _, s in ipairs(ac.screens or {}) do
		if not set[s.id] then
			set[s.id] = true
			list[#list + 1] = s.id
		end
	end
	table.sort(list)
	return set, list
end

test("auto_quick: clean quick run checks login, window open/close, touched scenes, estimate < 180 s, restores WuberDB, zero network", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w)
	local W = c.W
	c.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home", "console_open" } }
	noClock(W)
	local before = dbText(c)
	local sentAt = sentMarks(w)

	local ac, endAt = runAuto(c, w, { mode = "quick" })
	eq(ac.mode, "quick", "mode is quick")
	eq(ac.quickSource, "steps.quick", "used WuberLabBarSteps.quick")
	ok(type(ac.summaryLine) == "string", "summaryLine stored")
	ok(ac.loginClean and ac.loginClean.ok == true and ac.loginClean.count == 0, "loginClean passed")
	ok(ac.windowCheck and ac.windowCheck.ok == true and ac.windowCheck.opened == true and ac.windowCheck.closed == true, "windowCheck opened and closed")
	eq(ac.windowCheck.errors, 0, "windowCheck had 0 errors")
	eq(ac.runErrors, 0, "0 errors during run")
	ok(type(ac.windowCheck.tabs) == "table" and #ac.windowCheck.tabs >= 1, "windowCheck exercised core tabs")
	ok(ac.planSecs and ac.planSecs > 0 and ac.planSecs < 180, "quick estimate under 3 minutes: " .. tostring(ac.planSecs))
	eq(ac.verdict == "PASS" or ac.verdict == "FAIL", true, "verdict is PASS or FAIL")
	if (ac.counts.look or 0) == 0 then
		eq(ac.verdict, "PASS", "PASS verdict when 0 looks")
		ok(ac.summaryLine:find("^Auto check %(quick%): PASS — "), "PASS summary format: " .. tostring(ac.summaryLine))
	else
		eq(ac.verdict, "FAIL", "FAIL verdict when findings exist")
		ok(ac.summaryLine:find("^Auto check %(quick%): FAIL — "), "FAIL summary format: " .. tostring(ac.summaryLine))
	end
	ok(chatHas(c, "Auto check %(quick%): " .. ac.verdict .. " — "), "one-line verdict printed in chat")
	local _, ids = screenIds(ac)
	eq(table.concat(ids, ","), "console_open,home", "walked only quick scenes")
	eq(sentDuring(w, "Anita Lift", sentAt, endAt), 0, "zero network traffic sent")
	noClock(W)
	eq(dbText(c), before, "WuberDB restored identically")
end)

test("auto_quick: emits PASS line cleanly when login, window, and screen checks all pass", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w)
	local L = c.ns.WuberLab
	-- Make AutoScan return an empty scene so the probe tests a pure PASS end-to-end
	local origHook = L.TourStart
	L.TourStart = function(o)
		if type(o) == "table" and type(o.auto) == "table" and type(o.auto.audit) == "function" then
			o.auto = setmetatable({
				audit = function() end,
			}, { __index = o.auto })
		end
		return origHook(o)
	end
	c.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac = runAuto(c, w, { mode = "quick" })
	L.TourStart = origHook
	eq(ac.verdict, "PASS", "pure quick run verdict PASS: " .. tostring(ac.summaryLine))
	ok(ac.summaryLine:find("^Auto check %(quick%): PASS — "), "PASS summary line: " .. tostring(ac.summaryLine))
	ok(chatHas(c, "Auto check %(quick%): PASS — "), "PASS line emitted to chat")
end)

test("auto_quick: login clean FAILS on session Lua error, ignores other addons", function()
	-- Third-party addon error ignored
	local w0 = newWorld()
	w0:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c0 = client(w0)
	local L0 = c0.ns.WuberLab
	L0.LuaError("Interface/AddOns/OtherAddon/Foo.lua:1: third party", "handler")
	c0.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac0 = runAuto(c0, w0, { mode = "quick" })
	eq(ac0.loginClean.ok, true, "third-party addon error ignored")

	-- Wuber Lua error fails loginClean and overall verdict
	local w1 = newWorld()
	w1:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c1 = client(w1)
	local L1 = c1.ns.WuberLab
	L1.LuaError("Interface/AddOns/Wuber/Core/Base.lua:10: injected boom", "handler")
	c1.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac1 = runAuto(c1, w1, { mode = "quick" })
	eq(ac1.loginClean.ok, false, "Wuber Lua error fails loginClean")
	ok(ac1.loginClean.count >= 1, "error count recorded")
	eq(ac1.verdict, "FAIL", "overall verdict is FAIL")
	ok(ac1.summaryLine:find("^Auto check %(quick%): FAIL — ") and ac1.summaryLine:find("Lua error"), "FAIL summary cites Lua error: " .. tostring(ac1.summaryLine))
	ok(chatHas(c1, "Auto check %(quick%): FAIL — "), "FAIL line emitted to chat")
end)

test("auto_quick: only saved errors of this session and this Wuber version fail login clean, old ones are shown as old", function()
	local w = newWorld()
	local c = client(w)
	local L = c.ns.WuberLab
	local BOOM = "Interface/AddOns/Wuber/Core/Base.lua:10: injected boom"
	local now, ver = L.Epoch(), L.RunWuberVersion()
	ok(ver ~= "none", "Wuber is loaded: " .. tostring(ver))
	local function check(errors)
		L.db.errors = errors
		return L.AutoErrorCount()
	end

	-- the shape older Labs saved: one record per session, most of them with no error at all
	local r = check({ { at = now - 86400, over = 0, list = {} }, { at = now - 80000, over = 0, list = {} } })
	eq(r.ok, true, "sessions without errors are no errors: " .. r.detail)
	eq(r.old, 0, "and nothing old either")
	r = check({ { at = now - 86400, over = 0, list = { { msg = BOOM, first = now - 86000, last = now - 86000, count = 1 } } } })
	eq(r.ok, true, "an earlier session's error does not fail: " .. r.detail)
	eq(r.count, 0, "it is not counted")
	eq(r.old, 1, "it is known as old")
	ok(r.detail:find("1 old one from earlier sessions", 1, true), "it is shown as old: " .. r.detail)

	-- no time on it: cannot be placed in this session
	eq(check({ "saved error" }).ok, true, "a bare message is old")
	eq(check(3).ok, true, "a bare number is old")
	eq(check(3).old, 3, "and shown as that many")

	-- this session: fails, in both shapes; another version or another addon does not
	r = check({ { msg = BOOM, at = now + 1, wuber = ver } })
	eq(r.ok, false, "an error of this session and version fails")
	eq(r.count, 1, "counted once")
	eq(check({ { at = now, list = { { msg = BOOM, last = now + 1 } } } }).ok, false, "a session record with an error of this session fails")
	r = check({ { msg = BOOM, at = now + 1, wuber = "0.0.1" } })
	eq(r.ok, true, "an error of another Wuber version does not fail")
	eq(r.old, 1, "it is old")
	r = check({ { msg = "Interface/AddOns/OtherAddon/Foo.lua:1: x", at = now + 1 } })
	eq(r.ok and r.old == 0, true, "another addon's error is neither")

	-- a new error of this session still fails with old ones around, and a whole quick run passes the login check with old ones only
	L.db.errors = { { at = now - 86400, over = 0, list = { { msg = BOOM, last = now - 86000 } } } }
	c.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac = runAuto(c, w, { mode = "quick" })
	eq(ac.loginClean.ok, true, "the quick run's login check passes: " .. tostring(ac.loginClean.detail))
	eq(ac.runErrors, 0, "no run errors")
	ok(not ac.summaryLine:find("Lua error,", 1, true) and not ac.summaryLine:find("injected boom", 1, true), "the old error is no reason: " .. ac.summaryLine)
	L.LuaError(BOOM, "handler")
	eq(L.AutoErrorCount().ok, false, "the same error happening now fails")
end)

test("auto_quick: main window open/close FAILS when open fails, close fails, or SelectTab errors", function()
	-- Open fails
	local w1 = newWorld()
	w1:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c1 = client(w1)
	local origToggle1 = c1.W.UI.Toggle
	c1.W.UI.Toggle = function(show)
		if show == true then return end
		return origToggle1(show)
	end
	c1.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac1 = runAuto(c1, w1, { mode = "quick" })
	c1.W.UI.Toggle = origToggle1
	eq(ac1.windowCheck.ok, false, "open failure detected")
	eq(ac1.windowCheck.opened, false, "opened=false")
	eq(ac1.verdict, "FAIL", "overall verdict FAIL on open failure")
	ok(ac1.summaryLine:find("did not open", 1, true), "summary mentions did not open: " .. tostring(ac1.summaryLine))

	-- Close fails
	local w2 = newWorld()
	w2:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c2 = client(w2)
	local origToggle2 = c2.W.UI.Toggle
	c2.W.UI.Toggle = function(show)
		if show == false then return end
		return origToggle2(show)
	end
	c2.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac2 = runAuto(c2, w2, { mode = "quick" })
	c2.W.UI.Toggle = origToggle2
	eq(ac2.windowCheck.ok, false, "close failure detected")
	eq(ac2.windowCheck.closed, false, "closed=false")
	eq(ac2.verdict, "FAIL", "overall verdict FAIL on close failure")
	ok(ac2.summaryLine:find("did not close", 1, true), "summary mentions did not close: " .. tostring(ac2.summaryLine))

	-- SelectTab raises error
	local w3 = newWorld()
	w3:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c3 = client(w3)
	local origTab3 = c3.W.UI.SelectTab
	c3.W.UI.SelectTab = function(name)
		if name == "Trips" then error("tab exploded") end
		return origTab3(name)
	end
	c3.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	local ac3 = runAuto(c3, w3, { mode = "quick" })
	c3.W.UI.SelectTab = origTab3
	eq(ac3.windowCheck.ok, false, "SelectTab error detected")
	ok(ac3.windowCheck.errors >= 1, "windowCheck.errors >= 1")
	eq(ac3.verdict, "FAIL", "overall verdict FAIL on tab error")
end)

test("auto_quick: fallback order is steps.quick -> steps.auto -> core, and /lab auto all still runs full tour", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w)
	local L = c.ns.WuberLab

	-- steps.auto fallback
	c.env.WuberLabBarSteps = { name = "STEPS-A", auto = { "trips" } }
	local acAuto = runAuto(c, w, { mode = "quick" })
	eq(acAuto.quickSource, "steps.auto", "fell back to steps.auto")
	eq(acAuto.subset, "trips", "subset from steps.auto")

	-- stale unknown IDs in steps.quick fall back to core cleanly instead of failing
	c.env.WuberLabBarSteps = { name = "STEPS-STALE", quick = { "nonexistent_scene_id" } }
	local acStale = runAuto(c, w, { mode = "quick" })
	eq(acStale.quickSource, "core", "stale steps.quick fell back to core")
	eq(acStale.subset, "home console_open", "stale steps.quick used core subset")

	-- core fallback when neither quick nor auto set
	c.env.WuberLabBarSteps = { name = "STEPS-NONE" }
	local acCore = runAuto(c, w, { mode = "quick" })
	eq(acCore.quickSource, "core", "fell back to core")
	eq(acCore.subset, "home console_open", "core subset is home console_open")

	-- /lab auto quick via slash command
	c:slash("/lab auto quick")
	for _ = 1, 1000 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	eq((L.db.autoCheck or {}).mode, "quick", "/lab auto quick ran quick mode")

	-- /lab auto all still runs full tour even when quick is set
	c.env.WuberLabBarSteps = { name = "STEPS-Q", quick = { "home" } }
	c:slash("/lab auto all")
	ok(L.AutoRunning(), "/lab auto all started")
	L.AutoStop("test")
	w:advance(2)
	local acFull = L.db.autoCheck or {}
	eq(acFull.mode, nil, "/lab auto all is not quick mode")
	eq(acFull.subset, nil, "/lab auto all has no subset")
	ok((acFull.planned or 0) > 50, "/lab auto all planned full tour: " .. tostring(acFull.planned))
end)

test("auto_quick: Lab bar Auto check runs /lab auto quick and More > Full Auto check runs /lab auto all", function()
	if not H.exists(BAR_DIR .. "/Bar.lua") then return end
	H.KNOWN_EVENTS.SCREENSHOT_FAILED = true
	local w = newWorld()
	local c = client(w)
	c.env.Screenshot = function() end
	local origHook = c.env.hooksecurefunc
	c.env.hooksecurefunc = function(a, b, fn)
		if a == "Screenshot" and type(b) == "function" then
			local old = c.env.Screenshot
			c.env.Screenshot = function(...) local r = { old(...) }; b(...); return unpack(r) end
			return
		end
		return origHook(a, b, fn)
	end
	local fn1 = assert(loadfile(BAR_DIR .. "/StepsData.lua"))
	setfenv(fn1, c.env)
	fn1("WuberLabBar", {})
	ok(type(c.env.WuberLabBarSteps.quick) == "table" and #c.env.WuberLabBarSteps.quick > 0, "StepsData.lua has quick list")
	local fn2 = assert(loadfile(BAR_DIR .. "/Bar.lua"))
	setfenv(fn2, c.env)
	fn2("WuberLabBar", {})
	c:fire("PLAYER_LOGIN")
	settle(w)

	local seen = {}
	c.env.SlashCmdList.WUBERLAB = function(cmd) seen[#seen + 1] = cmd end
	local function findButton(parent, label)
		for _, ch in ipairs({ parent:GetChildren() }) do
			if ch.GetText and ch:GetText() == label then return ch end
		end
	end

	local bar = c.env.WuberLabBarFrame
	local autoBtn = findButton(bar, "Auto check")
	ok(autoBtn, "Auto check button exists on Lab bar")
	c:clickOn(autoBtn)
	ok(seen[#seen] == "auto quick", "Auto check button ran auto quick (got " .. tostring(seen[#seen]) .. ")")

	local moreBtn = findButton(bar, "More")
	local reloadBtn = c.env.WuberLabBarReload
	ok(moreBtn and reloadBtn, "More and Reload exist")
	local fullBtn = findButton(reloadBtn:GetParent(), "Full Auto check")
	ok(fullBtn, "Full Auto check item exists in More menu")
	c:clickOn(moreBtn)
	c:clickOn(fullBtn)
	ok(seen[#seen] == "auto all", "Full Auto check ran auto all (got " .. tostring(seen[#seen]) .. ")")
end)
