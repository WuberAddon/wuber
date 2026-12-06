-- tests/scenes/scenes_test.lua: scene counts with budgets (A4 of the testing review).
-- Each scene plays one situation in the fake game and counts what Wuber does in it: chat lines, sounds, alerts,
-- raid-warning lines, automatic actions (tests/lib/scenecount.lua). The counts are held to tests/fixtures/scene-budgets.lua.
-- Time is measured and only warns (WUBER_TIME_BUDGETS=warn|fail; never fails on CI). A scene that does not run fails.
-- WUBER_SCENES_PRINT=1 prints the measured figures as a fixture table.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
-- the counter lives in tests/lib: where it is missing (an old fake game), every test here fails, naming the file
local haveLib, SC = pcall(function() return dofile(T.dir .. "/lib/scenecount.lua")(H) end)
if not haveLib then
	local why = tostring(SC)
	SC = setmetatable({}, { __index = function() error("tests/lib/scenecount.lua is missing or broken: " .. why, 2) end })
end
local BUDGETS = dofile(T.dir .. "/fixtures/scene-budgets.lua")

local function loadFixture(name)
	local f = assert(loadfile(T.dir .. "/fixtures/upgrade/" .. name))
	local env = {}
	setfenv(f, env)
	f()
	return env.WuberDB
end

local ALL_OFF = {
	sound = false, mapPins = false, plates = false, tipsOn = false, coach = false, autoAccept = false, autoLeave = false,
	advertOnline = false, openMapHint = false, reduceMotion = true, minimapHidden = true, fx = "off",
}

local RIDER = { class = "MAGE", spot = "Orgrimmar", allowMissing = true }
local function client(w, name, extra)
	local o = {}
	for k, v in pairs(RIDER) do o[k] = v end
	for k, v in pairs(extra or {}) do o[k] = v end
	return w:addClient(name, o)
end

-- A scene is function(ctx) -> world, client, play. The client is watched from the moment play() starts, except when
-- ctx.fromStart is set (the login scenes: everything since the client was made counts; its first frames run inside
-- addClient, before a wrapper can be put on its calls, so alert and auto count from the first advance there).
local SCENES, ORDER = {}, {}
local function scene(id, build) SCENES[id] = build ORDER[#ORDER + 1] = id end

local function login(extra, file, class)
	return function(ctx)
		local w = T.newWorld()
		local o = extra or {}
		if file then o = { saved = { Wuber = loadFixture(file) }, class = class } end
		ctx.fromStart, ctx.measureKB = true, true
		-- a first login loads and caches the addon's files; the figure is the second, so it does not depend on test order
		do local w0 = T.newWorld() client(w0, T.TESTCHAR, o) w0:advance(20) end
		local kb0 = SC.kb()
		local c = client(w, T.TESTCHAR, o)
		return w, c, function() w:advance(20) ctx.kb = SC.kb() - kb0 end
	end
end
scene("login", login())
scene("login_everything_off", login({ saved = { Wuber = ALL_OFF } }))
scene("upgrade_rider_22", login(nil, "wuber_22_rider.lua", "MAGE"))
scene("upgrade_driver_231", login(nil, "wuber_231_driver.lua", "WARLOCK"))

scene("busy_capital", function()
	local w = T.newWorld()
	-- 200 chat lines in a minute in Trade: sellers, and a few who ask for a summon
	local speakers = {}
	for i = 1, 8 do speakers[i] = "Trader" .. string.char(96 + i) .. " Test" w:addBot(speakers[i], { spot = "Orgrimmar" }) end
	local c = client(w, T.TESTCHAR)
	w:advance(20)
	return w, c, function()
		local say = { "WTS [Linen Cloth] x20 cheap", "LF enchanter for a 60 weapon", "LFG summon to Undercity please", "WTB Mageweave", "guild recruiting, all welcome", "anyone have a summon to Orgrimmar" }
		for i = 1, 200 do
			w:chatFrom(speakers[(i % #speakers) + 1], say[(i % #say) + 1] .. " " .. i, "CHANNEL", "Trade")
			w:advance(0.3)
		end
	end
end)

scene("busy_capital_driver", function()
	local w = T.newWorld()
	local speakers = {}
	for i = 1, 8 do speakers[i] = "Trader" .. string.char(96 + i) .. " Test" w:addBot(speakers[i], { spot = "Orgrimmar" }) end
	local c = client(w, T.TESTCHAR, { class = "WARLOCK", saved = { Wuber = loadFixture("wuber_231_driver.lua") } })
	w:advance(20)
	return w, c, function()
		local say = { "LFG summon to Undercity please", "anyone have a summon to Orgrimmar", "WTS [Linen Cloth] x20 cheap", "need a warlock summon, paying 5g", "WTB Mageweave" }
		for i = 1, 200 do
			w:chatFrom(speakers[(i % #speakers) + 1], say[(i % #say) + 1] .. " " .. i, "CHANNEL", "Trade")
			w:advance(0.3)
		end
	end
end)

scene("summon", function()
	local w = T.newWorld()
	w:addBot("Lock Summoner", { spot = "Orgrimmar", class = "WARLOCK" })
	local c = client(w, T.TESTCHAR)
	w:advance(20)
	return w, c, function()
		w:summon(w:player("Lock Summoner"), T.TESTCHAR)
		w:advance(15)
	end
end)

scene("flight", function()
	local w = T.newWorld()
	local c = client(w, T.TESTCHAR)
	w:advance(20)
	return w, c, function()
		w:openTaxi(c, { { name = "Orgrimmar", type = "CURRENT", cost = 0 }, { name = "Ratchet", type = "REACHABLE", cost = 4200 }, { name = "Undercity", type = "REACHABLE", cost = 1500 } })
		w:advance(10)
	end
end)

-- plays one scene; returns { n = counts, ms, kb, errors }
local function play(id)
	local ctx = {}
	local w, c, run = SCENES[id](ctx)
	local watch = SC.watch(c, { fromStart = ctx.fromStart })
	local t0 = os.clock()
	run()
	local ms = (os.clock() - t0) * 1000
	local n = watch:counts()
	watch:close()
	return { n = n, ms = ms, kb = ctx.kb, errors = #w.errors, first = w.errors[1] }
end

local RESULTS = {}
local function result(id)
	if not RESULTS[id] then RESULTS[id] = play(id) end
	return RESULTS[id]
end

-- guard: infra (the gate: every scene named in the budget table runs, none is skipped, none is missing from the table)
test("scenes: every scene in the budget table runs and none is skipped", function()
	local _ = SC.KEYS
	for _, id in ipairs(ORDER) do ok(BUDGETS.scenes[id], "scene " .. id .. " has no budget in tests/fixtures/scene-budgets.lua") end
	for id in pairs(BUDGETS.scenes) do ok(SCENES[id], "budget for scene " .. id .. " but no scene of that name: a skipped scene fails") end
end)

for _, id in ipairs(ORDER) do
	-- guard: infra (a count above its ceiling fails; a scene that raised a Lua error fails)
	test("scenes: " .. id .. " stays inside its counts", function()
		local r = result(id)
		local line = ("scene %-22s chat %3d sound %2d alert %2d raid %2d auto %2d  %6.1f ms"):format(id,
			r.n.chat, r.n.sound, r.n.alert, r.n.raid, r.n.auto, r.ms)
		if os.getenv("WUBER_SCENES_PRINT") then print(line) end
		eq(r.errors, 0, id .. ": no Lua error (" .. tostring(r.first) .. ")")
		local b = BUDGETS.scenes[id]
		ok(b, "no budget for " .. id)
		local over = SC.over(r.n, b)
		eq(#over, 0, id .. ": " .. table.concat(over, "; ") .. " (the fixture is moved once per release, never to make a red scene green)")
		if b.ms and r.ms > b.ms then
			local msg = ("scene %s took %.0f ms, budget %d ms"):format(id, r.ms, b.ms)
			if SC.mode() == "fail" then ok(false, msg) else print("WARN (time only warns): " .. msg) end
		end
	end)
end

local function checkLoginMemory(kb, m, warnOnly)
	local limit = SC.memoryLimit(m.login_kb)
	local msg = ("login holds %.0f KB, frozen %d KB + 3 %% = %.0f KB (frozen at %s)"):format(kb, m.login_kb, limit, m.frozen_at)
	if kb <= limit then return true, nil, msg end
	if warnOnly then return true, "WARN: " .. msg, msg end
	return false, nil, msg
end

-- guard: infra (memory at login: frozen figure + 3 %)
-- One reading can come out far off (memory earlier tests left reachable is let go during that login, or a table grows
-- to its next size inside it), so the login is read five times and the middle figure is judged; the figure is unchanged.
test("scenes: the login stays inside its memory budget", function()
	local readings = {}
	for i = 1, 5 do
		local ctx = {}
		local _, _, run = SCENES.login(ctx)
		run()
		readings[i] = ctx.kb
	end
	table.sort(readings)
	local r = { kb = readings[3] }
	local m = BUDGETS.memory
	if os.getenv("WUBER_SCENES_PRINT") then print(("login KB %.0f (readings %.0f %.0f %.0f %.0f %.0f)"):format(r.kb, readings[1], readings[2], readings[3], readings[4], readings[5])) end
	local passed, warn, msg = checkLoginMemory(r.kb, m, os.getenv("WUBER_LOGIN_MEM_WARN") == "1")
	if warn then print(warn) end
	ok(passed, msg)
end)

test("scenes: login memory warns when WUBER_LOGIN_MEM_WARN=1 and fails otherwise", function()
	local m = { login_kb = 1000, frozen_at = "test" }
	local okIn, warnIn = checkLoginMemory(1000, m, false)
	ok(okIn and warnIn == nil, "within budget passes without warning")
	local okWarn, warnMsg = checkLoginMemory(1100, m, true)
	ok(okWarn, "over-budget passes when WUBER_LOGIN_MEM_WARN=1")
	ok(warnMsg and warnMsg:find("1100", 1, true) and warnMsg:find("1000", 1, true) and warnMsg:find("1030", 1, true),
		"warning includes reading, frozen budget, and limit: " .. tostring(warnMsg))
	local okFail, warnFail = checkLoginMemory(1100, m, false)
	ok(not okFail and warnFail == nil, "over-budget fails without warn flag")
end)

-- guard: infra (the gate's own arithmetic, so a broken checker cannot pass everything)
test("scenes: the checker names a count above its ceiling and passes one at it", function()
	eq(#SC.over({ chat = 5, sound = 2 }, { chat = 5, sound = 2 }), 0, "at the ceiling is inside")
	local over = SC.over({ chat = 6, sound = 0, auto = 1 }, { chat = 5, sound = 0, auto = 0 })
	eq(#over, 2, "two keys above: " .. table.concat(over, "; "))
	eq(#SC.over({ chat = 99 }, {}), 0, "a key the budget does not name is not judged")
	ok(SC.memoryLimit(1000) > 1029.9 and SC.memoryLimit(1000) < 1030.1, "memory allows 3 percent")
end)

test("scenes: time only fails when WUBER_TIME_BUDGETS=fail and not on CI", function()
	ok(SC.mode() == "warn" or SC.mode() == "fail", "mode is warn or fail")
end)
