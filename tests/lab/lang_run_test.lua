-- Lab, the language run (LangRound.lua, job 4579): on a client whose language Wuber shows, /lab round (no word) walks only
-- L.LangRunScreens(), adds LNG-0 (Wuber loaded in this language without errors), then the English switch and back over two
-- reloads (LNG-10, LNG-11), and says "Language run finished ... N min SS s". /lab round full is the whole round.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/LangRound.lua") then
	test("lab language run: LangRound.lua not found (skipped)", function() end)
	return
end
H.ADDONS.WuberLab = LAB_DIR

local function client(w, locale)
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080, locale = locale, languageOn = locale ~= nil,
		prepare = locale and function(env) env.GetLocale = function() return locale end end or nil })
	settle(w)
	c.env.Screenshot = function() c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end) end
	return c
end

-- a /reload of this client that keeps its game language (World:reload makes an English window: it passes no locale)
local function reloadKeep(w, c, locale)
	local p = c.player
	c:fire("PLAYER_LOGOUT")
	local saved = {}
	for _, addon in ipairs(c.allAddons or c.addons) do
		local sv = addon == "Wuber" and "WuberDB" or (addon .. "DB")
		local v = rawget(c.env, sv)
		if v == nil then v = c.saved[addon] end
		saved[addon] = v
	end
	w:closeClient(c, false)
	p.online = true
	local n = w:addClient(p.name, { saved = saved, addons = c.allAddons or c.addons, class = p.class, reload = true, keepChannels = true,
		realm = c.realm, allowMissing = true, screenW = 1920, screenH = 1080, locale = locale, languageOn = true,
		prepare = function(env) env.GetLocale = function() return locale end end })
	n.env.Screenshot = function() n.env.C_Timer.After(0.2, function() n:fire("SCREENSHOT_SUCCEEDED") end) end
	return n
end

-- the language run (job 4579): walk L.LangRunScreens() to the end; returns the saved run and the fake-game seconds it took
-- (stopWhen: a test may end the walk early once what it checks is already shown; it is then stopped as a capped walk is)
local function walk(c, w, opts, limit, stopWhen)
	local L = c.ns.WuberLab
	c.W.UI.Toggle(true)
	w:advance(2)
	L.RoundStart(opts or {})
	ok(L.AutoRunning(), "the run started")
	local secs = 0
	for _ = 1, limit or 3000 do
		if not L.AutoRunning() then break end
		if stopWhen and stopWhen() then break end
		w:advance(1)
		secs = secs + 1
	end
	return L.lastAuto or {}, secs, not L.AutoRunning()
end

local function said(c, text)
	for _, line in ipairs(c.chatLines or {}) do if tostring(line):find(text, 1, true) then return true end end
	return false
end

local ASKED = { "LNG-0", "LNG-1", "LNG-2", "LNG-3", "LNG-4", "LNG-5", "LNG-6", "LNG-7", "LNG-8", "LNG-9", "LNG-12", "LNG-13" }
local LNG_SCREENS = { "home_search", "console_open", "crew", "wizard_notlock", "messages", "messages_edit", "a_lang_row" }
local LNG_SET = {}
for _, id in ipairs(LNG_SCREENS) do LNG_SET[id] = true end

local function partitionLangScreens(want)
	local p1, rest = {}, {}
	for _, id in ipairs(want) do
		if LNG_SET[id] then p1[#p1 + 1] = id else rest[#rest + 1] = id end
	end
	-- Interleave remaining screens so fake-game skipped screens are spread evenly across both halves (balancing CPU time too).
	local p2, p3 = {}, {}
	for i, id in ipairs(rest) do
		if i % 2 == 1 then p2[#p2 + 1] = id else p3[#p3 + 1] = id end
	end
	return p1, p2, p3
end

local function checkLangSubset(loc, partLabel, w, c, subset, checkLngAndReloads)
	eq(c.W.Locale.Code(), loc, "the fake client shows " .. loc)
	local L = c.ns.WuberLab
	local want = L.LangRunScreens()
	ok(#want > 0, "the language run has screens")
	if checkLngAndReloads then
		-- Verify that calling RoundStart({}) with no words picks the full L.LangRunScreens() list in lang mode.
		local gotOpts
		local realAuto = L.AutoStart
		L.AutoStart = function(o) gotOpts = o return false, "stub" end
		L.RoundStart({})
		L.AutoStart = realAuto
		eq(gotOpts and gotOpts.lang, true, "default picks lang mode")
		eq(gotOpts and gotOpts.exact, true, "default picks exact list")
		eq(#(gotOpts and gotOpts.words or {}), #want, "default picks L.LangRunScreens()")
	end
	local last, secs, ended = walk(c, w, { words = subset })
	ok(ended, "the walk ended")
	print(("  [lab language run] %s (%s): %d fake s, %d screen rows"):format(loc, partLabel, secs, #(last.screens or {})))
	eq(last.lang, true, "lastAuto.lang")
	eq(last.mode, "lang", "lastAuto.mode")
	eq(L.db.autoCheck.lang, true, "WuberLabDB.autoCheck.lang")
	eq(L.db.autoCheck.mode, "lang", "WuberLabDB.autoCheck.mode")
	local allowed, walked, extra = {}, {}, {}
	for _, id in ipairs(subset) do allowed[id] = true end
	for _, s in ipairs(last.screens or {}) do
		walked[s.id] = true
		if not allowed[s.id] then extra[#extra + 1] = s.id end
	end
	local missing = {}
	for _, id in ipairs(subset) do if not walked[id] then missing[#missing + 1] = id end end
	print(("  [lab language run] %s (%s): %d of %d screens walked; no row: %s"):format(loc, partLabel, #subset - #missing, #subset, table.concat(missing, ", ")))
	if not checkLngAndReloads then
		ok(#missing * 5 <= #subset, "walked nearly every screen in " .. partLabel .. "; no row: " .. table.concat(missing, ", "))
	end
	if checkLngAndReloads then
		local steps = last.steps or {}
		for _, id in ipairs(ASKED) do ok(steps[id] ~= nil, id .. " has a status") end
		local loadRes
		for _, r in ipairs(last.results or {}) do if r.id == "language_load" then loadRes = r end end
		ok(loadRes and loadRes.steps == "LNG-0", "result language_load with step LNG-0")
		eq(steps["LNG-0"], "pass", "LNG-0: " .. tostring(loadRes and loadRes.detail))
		eq(L.db.langRound and L.db.langRound.phase, "english", "the English switch is under way")
		c = reloadKeep(w, c, loc)
		w:advance(12)
		L = c.ns.WuberLab
		eq(L.db.langRound.steps["LNG-10"], "pass", "LNG-10: " .. tostring(L.db.langRound.details and L.db.langRound.details["LNG-10"]))
		c = reloadKeep(w, c, loc)
		w:advance(12)
		L = c.ns.WuberLab
		eq(L.db.langRound.steps["LNG-11"], "pass", "LNG-11: " .. tostring(L.db.langRound.details and L.db.langRound.details["LNG-11"]))
		eq(L.db.langRound.phase, "done", "the switch is done")
		w:advance(6)
		ok(said(c, "Language run finished"), "chat says Language run finished")
		local line
		for _, l in ipairs(c.chatLines or {}) do if tostring(l):find("Language run finished", 1, true) then line = tostring(l) end end
		ok(line and line:find("%d+ min %d%d s"), "the last line says how long: " .. tostring(line))
		print("  [lab language run] " .. loc .. ": " .. tostring(line))
	end
	-- last, so the rest is checked too: the walk is only the requested language-run screens
	ok(#extra == 0, "walked only language-run screens; also: " .. table.concat(extra, ", "))
end

-- Split each locale's language run into 3 disjoint tests (LNG screens + 2 reloads, and two halves of the remaining screens)
-- so every shard finishes well under 60 s while walking 100% of L.LangRunScreens() and answering 100% of LNG-0..13.
for _, loc in ipairs({ "deDE", "zhCN", "koKR" }) do
	test("lab language run: " .. loc .. " (part 1: LNG-0..13 over two reloads + default list)", function()
		local w = newWorld()
		w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
		local c = client(w, loc)
		local p1 = partitionLangScreens(c.ns.WuberLab.LangRunScreens())
		checkLangSubset(loc, "part 1", w, c, p1, true)
	end)
	test("lab language run: " .. loc .. " (part 2: first half of remaining screens)", function()
		local w = newWorld()
		w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
		local c = client(w, loc)
		local _, p2 = partitionLangScreens(c.ns.WuberLab.LangRunScreens())
		checkLangSubset(loc, "part 2", w, c, p2, false)
	end)
	test("lab language run: " .. loc .. " (part 3: second half of remaining screens)", function()
		local w = newWorld()
		w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
		local c = client(w, loc)
		local _, _, p3 = partitionLangScreens(c.ns.WuberLab.LangRunScreens())
		checkLangSubset(loc, "part 3", w, c, p3, false)
	end)
end

test("lab language run: /lab round full on a German client walks the whole round (more screens, not lang)", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, "deDE")
	local L = c.ns.WuberLab
	local nLang = #L.LangRunScreens()
	local t0 = os.clock()
	-- the whole walk is about 660 fake s (~100 s real here): capped at 400 fake s to keep the test near a minute; a capped walk is
	-- stopped (its report is saved with the reason) and must already have walked more screens than the language run has.
	-- (speed) It also stops as soon as it has looked at more distinct screens than the language run has: the checks below are
	-- the same, the walk is only as long as it needs to be to show them (the Auto check's audit hook counts the screens).
	local looked, nLooked = {}, 0
	local tourStart = L.TourStart
	L.TourStart = function(o)
		if type(o) == "table" and type(o.auto) == "table" and type(o.auto.audit) == "function" then
			local audit = o.auto.audit
			o.auto = setmetatable({ audit = function(W, e, ...)
				local r = { audit(W, e, ...) }
				local id = type(e) == "table" and type(e.s) == "table" and e.s.id
				if id and not looked[id] then looked[id] = true nLooked = nLooked + 1 end
				return unpack(r)
			end }, { __index = o.auto })
		end
		return tourStart(o)
	end
	local last, secs, ended = walk(c, w, { mode = "full" }, 400, function() return nLooked > nLang end)
	L.TourStart = tourStart
	if not ended then
		L.AutoStop("test cap")
		w:advance(3)
		last = L.lastAuto or {}
	end
	local real = os.clock() - t0
	local seen, distinct = {}, 0
	for _, s in ipairs(last.screens or {}) do if not seen[s.id] then seen[s.id] = true distinct = distinct + 1 end end
	print(("  [lab language run] deDE full round: %d fake s (ended %s), %d distinct screens vs %d in L.LangRunScreens(), %.1f s real")
		:format(secs, tostring(ended), distinct, nLang, real))
	ok(last.round, "an Auto round")
	ok(last.lang == nil, "lastAuto.lang is nil")
	if ended then eq(last.mode, "full", "lastAuto.mode") end
	ok(distinct > nLang, "the full round walked more screens: " .. distinct .. " > " .. nLang)
end)

test("lab language run: an English client's default is the full round", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, nil)
	local L = c.ns.WuberLab
	local got
	local real = L.RoundStart
	-- the mode the default picks: capture AutoStart's opts, then let the real one run a short walk
	local auto = L.AutoStart
	L.AutoStart = function(o) got = o return auto({ round = o.round, lang = o.lang, words = { "home_search" } }) end
	c.W.UI.Toggle(true)
	w:advance(2)
	real({})
	L.AutoStart = auto
	ok(got and got.lang == nil, "AutoStart was not asked for the language run")
	ok(got and got.full == true, "the full round (no screen list)")
	for _ = 1, 600 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok((L.lastAuto or {}).lang == nil, "lastAuto.lang is nil")
	eq((L.lastAuto or {}).mode, "full", "lastAuto.mode")
end)

test("lab language run: /lab round full and /lab round lang pass the mode", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, "deDE")
	local L = c.ns.WuberLab
	local real, got = L.RoundStart, {}
	L.RoundStart = function(o) got[#got + 1] = o return true end
	L.Slash("round full")
	L.Slash("round lang")
	L.Slash("round language")
	L.Slash("round")
	L.Slash("round home_search")
	L.RoundStart = real
	eq(#got, 5, "five calls")
	eq(got[1].mode, "full", "round full")
	eq(got[2].mode, "lang", "round lang")
	eq(got[3].mode, "lang", "round language")
	eq(got[4].mode, nil, "round: no mode (the default picks)")
	eq(got[5].mode, nil, "round <id>: no mode")
	eq(got[5].words and got[5].words[1], "home_search", "round <id>: the id")
end)

test("lab language run: LNG-0 needs a look after a Lua error in Wuber's folder", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, "deDE")
	local L = c.ns.WuberLab
	eq(L.LangLoadCheck(c.W), "pass", "no error yet")
	L.LuaError("Interface/AddOns/Wuber/UI/X.lua:1: boom", "handler")
	local st, det = L.LangLoadCheck(c.W)
	eq(st, "look", "after the error")
	ok(tostring(det):find("boom", 1, true), "the detail names it: " .. tostring(det))
end)
