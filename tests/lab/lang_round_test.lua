-- Lab, the Auto round (LangRound.lua, job 4575): one press runs the Auto check walk with the photo tour's screenshots in it,
-- answers the language round's questions on the tour's own screens (LNG-1..9, 12, 13) on a German client, then the English
-- switch and back over two reloads (LNG-10, LNG-11) into the same report, and says "Auto round finished". An English client:
-- no language answers, no switch, the same last line.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
if not H.exists(LAB_DIR .. "/LangRound.lua") then
	test("lab language round: LangRound.lua not found (skipped)", function() end)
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

local function runRound(c, w)
	local L = c.ns.WuberLab
	c.W.UI.Toggle(true)
	w:advance(2)
	L.RoundStart({ words = L.LANG_SCREENS, mode = "full" }) -- (job 4579) the whole round's way (the language run: lang_run_test.lua)
	ok(L.AutoRunning(), "the Auto round started")
	for _ = 1, 3000 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto round's walk ended")
	return L.lastAuto or {}
end

local ASKED = { "LNG-1", "LNG-2", "LNG-3", "LNG-4", "LNG-5", "LNG-6", "LNG-7", "LNG-8", "LNG-9", "LNG-12", "LNG-13" }

test("lab language round: a German client answers every question, then switches to English and back over two reloads", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, "deDE")
	eq(c.W.Locale.Code(), "deDE", "the fake client shows German")
	-- (2.8.1) Sort and Open now chips are off by default; turn them on so LNG-1 can check "Sortierung: Preis"
	c.env.WuberDB.listButtons = true
	local last = runRound(c, w)
	local steps = last.steps or {}
	local seen = {}
	for _, r in ipairs(last.results or {}) do
		if r.steps and r.steps:find("LNG", 1, true) and r.status ~= "pass" then seen[#seen + 1] = "[" .. tostring(r.id) .. " " .. tostring(r.view) .. " " .. tostring(r.status) .. ": " .. tostring(r.detail) .. "]" end
	end
	for _, id in ipairs(ASKED) do
		ok(steps[id] ~= nil, "question " .. id .. " has an answer (" .. table.concat(seen, " ") .. ")")
		seen[#seen + 1] = id .. "=" .. tostring(steps[id])
	end
	-- the words are German on this client: these are answered by the translation alone (not by the fake's geometry)
	for _, id in ipairs({ "LNG-1", "LNG-5", "LNG-7", "LNG-13" }) do
		eq(steps[id], "pass", id .. " (" .. table.concat(seen, " ") .. ")")
	end
	local L = c.ns.WuberLab
	ok(last.round, "the report says it was an Auto round")
	-- one set of screenshots: every walked tour screen once per view, no second pass
	local seenShot, dup = {}, nil
	for _, s in ipairs(last.shots or {}) do
		local k = tostring(s.id) .. "+" .. tostring(s.view)
		if seenShot[k] then dup = k end
		seenShot[k] = true
	end
	ok(dup == nil, "no screen was shot twice: " .. tostring(dup))
	for _, id in ipairs({ "home_search", "console_open", "crew", "messages", "a_lang_row" }) do
		ok(seenShot[id .. "+folded"] or seenShot[id .. "+unfolded"], "the round shot " .. id)
	end
	local lr = L.db.langRound
	ok(type(lr) == "table" and lr.phase == "english", "the English switch is under way")
	eq(c.env.WuberDB.showEnglish, true, "Show Wuber in English is saved for the first reload")
	local b = L.LangReloadButton()
	ok(b and b:IsShown(), "the big Reload button shows")
	eq(b:GetAttribute("macrotext"), "/reload", "it is a /reload macro button")
	-- the click: a reload
	c = reloadKeep(w, c, "deDE")
	w:advance(12)
	L = c.ns.WuberLab
	lr = L.db.langRound
	eq(c.W.Locale.Code(), "enUS", "after the reload Wuber shows English")
	eq(lr.steps["LNG-10"], "pass", "LNG-10: " .. tostring(lr.details and lr.details["LNG-10"]))
	eq(lr.phase, "back", "then the way back")
	ok(c.env.WuberDB.showEnglish == nil, "the saved choice of English is taken away for the second reload")
	c = reloadKeep(w, c, "deDE")
	w:advance(12)
	L = c.ns.WuberLab
	lr = L.db.langRound
	eq(c.W.Locale.Code(), "deDE", "after the second reload Wuber shows German again")
	eq(lr.steps["LNG-11"], "pass", "LNG-11: " .. tostring(lr.details and lr.details["LNG-11"]))
	eq(lr.phase, "done", "the switch is done")
	w:advance(6)
	ok(not L.Touring() and not L.AutoRunning(), "nothing else starts: the round is one run")
	ok(#(lr.shots or {}) >= 2, "a screenshot after each reload: " .. #(lr.shots or {}))
	local ac = L.db.autoCheck
	eq(ac.steps["LNG-10"], "pass", "the switch's answers are in the same report (LNG-10)")
	eq(ac.steps["LNG-11"], "pass", "the switch's answers are in the same report (LNG-11)")
	ok(ac.roundEnded, "the report says when the round ended")
	local said = false
	for _, line in ipairs(c.chatLines or {}) do if tostring(line):find("Auto round finished", 1, true) then said = true end end
	ok(said, "chat says Auto round finished")
end)

test("lab language round: an English client has no language answers and no switch, and the round ends at once", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, nil)
	local last = runRound(c, w)
	ok(last.round, "an Auto round")
	for _, id in ipairs(ASKED) do ok((last.steps or {})[id] == nil, id .. " is not asked on an English client") end
	local L = c.ns.WuberLab
	ok(c.env.WuberDB.showEnglish == nil, "nothing was switched")
	local b = L.LangReloadButton()
	ok(not (b and b:IsShown()), "no Reload button")
	local said = false
	for _, line in ipairs(c.chatLines or {}) do if tostring(line):find("Auto round finished", 1, true) then said = true end end
	ok(said, "chat says Auto round finished")
end)

-- guard: a plain Auto check (not a round) on an English client is as before: no language results, no switch, its own last line
test("lab language round: a plain Auto check is not a round", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, nil)
	local L = c.ns.WuberLab
	c.W.UI.Toggle(true)
	w:advance(2)
	L.AutoStart({ words = { "home_search" } })
	for _ = 1, 600 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	local last = L.lastAuto or {}
	ok(not last.round, "not a round")
	ok(L.db.langRound == nil, "no switch")
	local said = false
	for _, line in ipairs(c.chatLines or {}) do if tostring(line):find("Auto check: ", 1, true) then said = true end end
	ok(said, "the Auto check's own last line")
end)
