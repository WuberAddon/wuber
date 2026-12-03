-- Lab, language round L3 (LangRound.lua): the round's questions answered by the game itself. A targeted Auto check of the
-- language screens gives each question (LNG-1..9, 12, 13) a verdict on a German client; then the English switch and back
-- runs over two reloads (LNG-10, LNG-11) and the Photo tour starts by itself. An English client: nothing to judge, no switch.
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
	L.LangSlash("start")
	ok(L.AutoRunning(), "the language round's Auto check started")
	for _ = 1, 3000 do
		if not L.AutoRunning() then break end
		w:advance(1)
	end
	ok(not L.AutoRunning(), "the Auto check ended")
	return L.lastAuto or {}
end

local ASKED = { "LNG-1", "LNG-2", "LNG-3", "LNG-4", "LNG-5", "LNG-6", "LNG-7", "LNG-8", "LNG-9", "LNG-12", "LNG-13" }

test("lab language round: a German client answers every question, then switches to English and back over two reloads", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, "deDE")
	eq(c.W.Locale.Code(), "deDE", "the fake client shows German")
	local last = runRound(c, w)
	local steps = last.steps or {}
	local seen = {}
	for _, r in ipairs(last.results or {}) do
		if r.steps and r.steps:find("LNG", 1, true) and r.status ~= "pass" then seen[#seen + 1] = "[" .. tostring(r.id) .. " " .. tostring(r.view) .. " " .. tostring(r.status) .. ": " .. tostring(r.detail) .. "]" end
	end
	for _, id in ipairs(ASKED) do
		ok(steps[id] ~= nil, "question " .. id .. " has an answer")
		seen[#seen + 1] = id .. "=" .. tostring(steps[id])
	end
	-- the words are German on this client: these are answered by the translation alone (not by the fake's geometry)
	for _, id in ipairs({ "LNG-1", "LNG-5", "LNG-7", "LNG-13" }) do
		eq(steps[id], "pass", id .. " (" .. table.concat(seen, " ") .. ")")
	end
	local L = c.ns.WuberLab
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
	w:advance(12)
	ok(L.Touring(), "the Photo tour started by itself")
	L.TourStop("test")
	ok(#(lr.shots or {}) >= 2, "a screenshot after each reload: " .. #(lr.shots or {}))
end)

test("lab language round: an English client has nothing to judge and no switch", function()
	local w = newWorld()
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK" })
	local c = client(w, nil)
	local last = runRound(c, w)
	for _, id in ipairs(ASKED) do eq((last.steps or {})[id], "skip", id .. " is skipped on an English client") end
	local L = c.ns.WuberLab
	ok(c.env.WuberDB.showEnglish == nil, "nothing was switched")
	local b = L.LangReloadButton()
	ok(not (b and b:IsShown()), "no Reload button")
end)
