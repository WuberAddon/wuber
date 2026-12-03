-- Wuber Lab (developer only, never ship): the language round by itself (2.5.0 languages, round L3).
-- The maintainer's round L2 asked 32 questions by hand in up to eight languages (is the list bar in the language, is a text
-- whole inside its button, is the zone name the client's own, the English switch and back). The game answers them itself here,
-- in the Auto check (local only, nothing sent, WuberDB put back by the tour's snapshot), each result carrying its hidden step id:
--   a_lang_home     rider     LNG-1 the list bar ("Sort: Price") is in the client's language and whole
--                             LNG-2 the "Tell me when ..." line is in the language and whole (not cut)
--                             LNG-3 W.PlaceLabel gives the client's own name of a zone (The Barrens -> Brachland)
--   a_lang_tabs     driver    LNG-4 the two Drive tabs ("Sell summons", "Raid summons") are whole with a gap between their words
--                             LNG-6 the hero card's Skip pill: its word whole and inside the pill, the pill inside the card
--   a_lang_crew     driver    LNG-12 "Run the setup again": whole and inside its button (wrapped is fine)
--                             LNG-13 the page title "Your crew" in the language
--   a_lang_wizard   driver    LNG-5 "Run the setup again" pressed (its own OnClick: D.ShowScreen("wizard"), local): the first card
--                             offers "Just me" in the language, whole
--   a_lang_messages driver    LNG-7 "Greeting" in the language, whole
--   a_lang_reset    driver    LNG-8 the editor's "Reset to default" whole and inside its button
--   a_lang_row      settings  LNG-9 This window's "Show Wuber in English" row: whole, inside its row (wrapped is fine)
-- Then, after a targeted Auto check that walked these screens on a client whose language Wuber shows (Locale.Offered), the
-- English switch and back (LNG-10, LNG-11): /wuber language off, a Reload, Wuber must show English (Locale.Code() == "enUS");
-- /wuber language on (or the player's own earlier choice), a Reload, Wuber must show the client's language again. The game blocks
-- ReloadUI() from addon code (2.4.4 run 1), so each Reload is one click on a big secure /reload button the Lab shows (made at
-- login, out of combat, like the Lab bar's own Reload). A screenshot of Wuber's home after each Reload. When both are done, the
-- full Photo tour starts by itself (hands off) for the screenshot reader.
-- Results: WuberLabDB.autoCheck (LNG-1..9, 12, 13, as every Auto check) and WuberLabDB.langRound
--   { v, locale, client, started, orig, phase = "english" | "back" | "done", steps = { ["LNG-10"] = "pass" | "look" },
--     details = { ["LNG-10"] = "..." }, shots = { { id, at } }, tour = true }
-- /lab lang: what the language round knows; /lab lang start: the targeted Auto check of these screens (the switch follows);
-- /lab lang stop: forget a switch half-way (the saved choice stays as it is; /wuber language on|off sets it).
-- New file: needs a full game restart (a /reload does not find it).

local _, L = ...

local K, P, X = L.PhotoKit, L.PhotoShotKit, L.AutoKit
local str, num = L.str, L.num
local fn = K.fn

L.LANG_SCREENS = { "a_lang_home", "a_lang_tabs", "a_lang_crew", "a_lang_wizard", "a_lang_messages", "a_lang_reset", "a_lang_row" }
L.LANG_IDS = { ENG = "LNG-10", BACK = "LNG-11" }

local SCREENS = L.AUTO_SCREENS
local function screen(s)
	s.auto = true
	SCREENS[#SCREENS + 1] = s
	return s
end
local function tourScreen(id)
	for _, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == id then return s end end
	return nil
end
local function runOf(id)
	return function(W, view)
		local s = tourScreen(id)
		if not s then return "the tour has no screen " .. id end
		return s.run(W, view)
	end
end
local function callm(o, name, ...)
	if type(o) ~= "table" or not fn(o, name) then return nil end
	local r = { pcall(o[name], o, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end

---------------------------------------------------------------------------
-- The language: shown, client, a key's words
---------------------------------------------------------------------------

local function locale(W)
	local Lc = type(W) == "table" and W.Locale
	local code = fn(Lc, "Code") and Lc.Code() or "enUS"
	local client = fn(Lc, "Client") and Lc.Client() or (type(GetLocale) == "function" and GetLocale()) or "enUS"
	local offered = fn(Lc, "Offered") and Lc.Offered() == true
	return code, client, offered
end
L.LangOf = locale
-- the words Wuber shows for a key now (W.L), and whether that is the English key itself
local function words(W, key)
	local own = P.say(W, key)
	return own, own == key
end
local function active(W)
	local code = locale(W)
	return code ~= "enUS"
end

---------------------------------------------------------------------------
-- Geometry of a drawn text: its rectangle, the part the words take, inside a frame
---------------------------------------------------------------------------

local function rect(o)
	local l, r, t, b = num(callm(o, "GetLeft")), num(callm(o, "GetRight")), num(callm(o, "GetTop")), num(callm(o, "GetBottom"))
	if not (l and r and t and b) then return nil end
	local es = num(callm(o, "GetEffectiveScale")) or 1
	return { l = l * es, r = r * es, t = t * es, b = b * es }
end
-- the part of a FontString's box its words take (one line: its width by its justification; wrapped or wider: the whole box)
local function inkOf(fs)
	local box = rect(fs)
	if not box then return nil end
	local es = num(callm(fs, "GetEffectiveScale")) or 1
	local sw = (num(callm(fs, "GetStringWidth")) or 0) * es
	local w = box.r - box.l
	local lines = num(callm(fs, "GetNumLines")) or 1
	if lines > 1 or sw >= w then return box, lines end
	local j = str(callm(fs, "GetJustifyH")) or "CENTER"
	if j == "LEFT" then return { l = box.l, r = box.l + sw, t = box.t, b = box.b }, lines end
	if j == "RIGHT" then return { l = box.r - sw, r = box.r, t = box.t, b = box.b }, lines end
	local c = (box.l + box.r) / 2
	return { l = c - sw / 2, r = c + sw / 2, t = box.t, b = box.b }, lines
end
local SLOP = 1
local function inside(a, b, margin)
	margin = margin or 0
	return a and b and a.l >= b.l + margin - SLOP and a.r <= b.r - margin + SLOP and a.b >= b.b + margin - SLOP and a.t <= b.t - margin + SLOP
end
local function cut(fs) return callm(fs, "IsTruncated") == true end

-- every drawn text with exactly these words (else containing them), shown
local function found(W, S, text)
	local exact
	for _, t in ipairs(S.texts) do
		if not t.hidden and t.text == text then exact = t break end
	end
	return exact or X.find(S, text, true)
end

-- one result for "a Wuber text in the language, whole (and inside its button)": key, step id, the frame it must sit in
-- (a function of the FontString), what to call it
local function wholeText(W, S, key, step, name, holder)
	local own, english = words(W, key)
	local t = found(W, S, own)
	local res = { name = name, steps = { step } }
	if not t then
		local en = (not english) and found(W, S, key) or nil
		res.status = "look"
		res.detail = en and ('English on screen: "' .. X.short(en.text, 80) .. '" (wanted "' .. X.short(own, 80) .. '")')
			or ('"' .. X.short(own, 80) .. '" is not on screen')
		return res, nil
	end
	local ink, lines = inkOf(t.obj)
	local bad = {}
	if cut(t.obj) then bad[#bad + 1] = "cut (IsTruncated)" end
	local box = holder and holder(t.obj) or nil
	if box and ink and not inside(ink, rect(box)) then bad[#bad + 1] = "its words run past their button or row" end
	if active(W) and english then bad[#bad + 1] = "English: the key has no words in this language" end
	res.status = #bad == 0 and "pass" or "look"
	res.detail = (#bad == 0 and "whole" or table.concat(bad, ", ")) .. (": \"%s\", %d line%s"):format(X.short(t.text, 80), lines or 1, (lines or 1) == 1 and "" or "s")
	return res, t
end
local function parentOf(fs) return callm(fs, "GetParent") end
local function rowOf(levels)
	return function(fs)
		local f = fs
		for _ = 1, levels do f = callm(f, "GetParent") or f end
		return f
	end
end

-- on an English client (or a language Wuber does not show) nothing here can be judged
local function englishClient(W, steps)
	local code, client = locale(W)
	if client == "enUS" or client == "enGB" then
		return { { name = "the language round", status = "skip", detail = "an English client (" .. tostring(client) .. "): nothing to judge", steps = steps } }
	end
	if code == "enUS" then
		return { { name = "the language round", status = "look", detail = ("client %s but Wuber shows English (the saved choice of English, or the language is off)"):format(tostring(client)), steps = steps } }
	end
	return nil
end

---------------------------------------------------------------------------
-- The screens
---------------------------------------------------------------------------

-- the rider's home looking for Undercity: the list bar, the "tell me" line, and the client's own zone names
screen({ id = "a_lang_home", side = "rider", steps = { "LNG-1", "LNG-2", "LNG-3" }, unfold = true, title = "Language round: the rider's list bar, the tell-me line, a zone's name",
	run = runOf("home_search"),
	verify = function(W)
		local e = englishClient(W, { "LNG-1", "LNG-2", "LNG-3" })
		if e then return e end
		local S = X.scan(W)
		local out = {}
		out[#out + 1] = (wholeText(W, S, "Sort: Price", "LNG-1", "the list bar"))
		local tell
		for _, key in ipairs({ "Tell me when a driver comes online", "Tell me when one opens", "Tell me" }) do
			local r, t = wholeText(W, S, key, "LNG-2", "the tell-me line")
			if t then tell = r break end
			tell = tell or r
		end
		out[#out + 1] = tell
		-- the client's own map names (W.PlaceLabel: C_Map.GetMapInfo of the zone's map), for up to four zones
		local named, same = {}, {}
		for _, p in ipairs(type(W.PLACES) == "table" and W.PLACES or {}) do
			if #named + #same >= 4 then break end
			if type(p) == "table" and p.kind == "zone" and p.mapID and fn(W, "PlaceLabel") then
				local shown = W.PlaceLabel(p.name)
				if type(shown) == "string" and shown ~= p.name then named[#named + 1] = p.name .. " = " .. shown
				else same[#same + 1] = p.name end
			end
		end
		out[#out + 1] = { name = "a zone's name", steps = { "LNG-3" }, status = (#named > 0 and #same == 0) and "pass" or "look",
			detail = (#named > 0 and table.concat(named, "; ") or "no zone has a name of the client's own")
				.. (#same > 0 and ("; still English: " .. table.concat(same, ", ")) or "") }
		return out
	end })

-- the Drive console: the two tabs with a gap between their words, and the hero card's Skip pill
screen({ id = "a_lang_tabs", side = "driver", steps = { "LNG-4", "LNG-6" }, unfold = true, title = "Language round: the Drive tabs and the Skip pill",
	run = runOf("console_open"),
	verify = function(W)
		local e = englishClient(W, { "LNG-4", "LNG-6" })
		if e then return e end
		local S = X.scan(W)
		local out = {}
		local a, ta = wholeText(W, S, "Sell summons", "LNG-4", "the tab Sell summons")
		local b, tb = wholeText(W, S, "Raid summons", "LNG-4", "the tab Raid summons")
		out[#out + 1], out[#out + 1] = a, b
		if ta and tb then
			local ia, ib = inkOf(ta.obj), inkOf(tb.obj)
			if ia and ib then
				local left, right = ia, ib
				if ib.l < ia.l then left, right = ib, ia end
				local gap = right.l - left.r
				out[#out + 1] = { name = "the gap between the tabs' words", steps = { "LNG-4" }, status = gap >= 6 and "pass" or "look",
					detail = ("%.0f px between the two tabs' words (at least 6 wanted)"):format(gap) }
			end
		end
		local s, ts = wholeText(W, S, "Skip", "LNG-6", "the Skip pill", parentOf)
		out[#out + 1] = s
		if ts then
			local pill = parentOf(ts.obj)
			local card = callm(pill, "GetParent")
			local pr, cr = rect(pill), rect(card)
			if pr and cr then
				local ok = inside(pr, cr, 1)
				out[#out + 1] = { name = "the Skip pill inside its card", steps = { "LNG-6" }, status = ok and "pass" or "look",
					detail = ok and "the pill sits inside the card, clear of its edge" or ("the pill reaches or passes the card's edge (pill %.0f..%.0f, card %.0f..%.0f)"):format(pr.l, pr.r, cr.l, cr.r) }
			end
		end
		return out
	end })

-- Crew: its title, and the "Run the setup again" button's words inside it (the page scrolled to its end, where the button is)
local function crewScreen(W)
	local d = type(W.UI) == "table" and type(W.UI.drive) == "table" and W.UI.drive
	local s = d and type(d.screens) == "table" and d.screens.crew
	return type(s) == "table" and s or nil
end
local function crewToEnd(W)
	local s = crewScreen(W)
	local sc = s and s.scroll
	if type(sc) == "table" and fn(sc, "ScrollTo") then pcall(sc.ScrollTo, sc, num(sc.max) or 9999, true) end
	return true
end
screen({ id = "a_lang_crew", side = "driver", title = "Language round: Crew, Run the setup again", steps = { "LNG-12", "LNG-13" },
	run = runOf("crew"), post = crewToEnd,
	verify = function(W)
		local e = englishClient(W, { "LNG-12", "LNG-13" })
		if e then return e end
		local S = X.scan(W)
		return { (wholeText(W, S, "Run the setup again", "LNG-12", "Run the setup again", parentOf)),
			(wholeText(W, S, "Your crew", "LNG-13", "the Crew title")) }
	end })

-- Crew, then "Run the setup again" pressed (its own OnClick: the setup's first step, local only)
local function pressSetup(W)
	local s = crewScreen(W)
	local pill = s and s.wizard
	if type(pill) ~= "table" then
		local t = found(W, X.scan(W), (words(W, "Run the setup again")))
		pill = t and parentOf(t.obj)
	end
	if type(pill) ~= "table" then return "no Run the setup again button" end
	local okP, why = X.press(pill)
	if not okP then return "Run the setup again: " .. tostring(why) end
	return true
end
screen({ id = "a_lang_wizard", side = "driver", steps = { "LNG-5" }, title = "Language round: the setup's first card after Run the setup again",
	run = runOf("crew"), post = pressSetup, wait = 0.6,
	ready = function(W)
		local w = P.wizardScreen and P.wizardScreen(W)
		return w == nil or (num(callm(w, "GetEffectiveAlpha")) or 1) > 0.95
	end,
	verify = function(W)
		local e = englishClient(W, { "LNG-5" })
		if e then return e end
		return { (wholeText(W, X.scan(W), "Just me", "LNG-5", "the first card's Just me")) }
	end })

screen({ id = "a_lang_messages", side = "driver", steps = { "LNG-7" }, unfold = true, title = "Language round: Messages, Greeting",
	run = runOf("messages"),
	verify = function(W)
		local e = englishClient(W, { "LNG-7" })
		if e then return e end
		return { (wholeText(W, X.scan(W), "Greeting", "LNG-7", "Greeting")) }
	end })

screen({ id = "a_lang_reset", side = "driver", steps = { "LNG-8" }, unfold = true, title = "Language round: the Greeting editor, Reset to default",
	run = runOf("messages_edit"),
	verify = function(W)
		local e = englishClient(W, { "LNG-8" })
		if e then return e end
		return { (wholeText(W, X.scan(W), "Reset to default", "LNG-8", "Reset to default", parentOf)) }
	end })

-- Settings, This window: the "Show Wuber in English" row (only on a client whose language Wuber shows)
local function rowControl(W)
	local st = type(W.UI) == "table" and type(W.UI.settings) == "table" and W.UI.settings
	local c = st and type(st.controls) == "table" and st.controls.showEnglish
	return type(c) == "table" and c or nil
end
screen({ id = "a_lang_row", side = "settings", steps = { "LNG-9" }, unfold = true, wait = 0.15, maxWait = 0.5,
	title = "Language round: Settings, This window, Show Wuber in English",
	run = function(W)
		return P.settings(W, function(UI, Pn)
			local own = words(W, "Show Wuber in English")
			local r = L.PhotoOpenSetting(UI, Pn, own)
			if r ~= true and own ~= "Show Wuber in English" then r = L.PhotoOpenSetting(UI, Pn, "Show Wuber in English") end
			if r ~= true then
				local _, _, offered = locale(W)
				if not offered then return true end -- (no such row on this client: verify says why)
			end
			return r
		end)
	end,
	verify = function(W)
		local e = englishClient(W, { "LNG-9" })
		if e then return e end
		local c = rowControl(W)
		local row = c and c.row
		local holder = row and function() return row end or rowOf(1)
		return { (wholeText(W, X.scan(W), "Show Wuber in English", "LNG-9", "the row Show Wuber in English", holder)) }
	end })

---------------------------------------------------------------------------
-- The English switch and back (two Reload clicks)
---------------------------------------------------------------------------

local function db() return type(L.db) == "table" and L.db or nil end
local function epoch() return math.floor(L.Epoch and L.Epoch() or 0) end
local function say(text) L.Say(text) end

-- the big Reload button: a secure /reload macro button made at login (out of combat), shown only out of combat
local reloadBtn
local function makeButton()
	if reloadBtn or type(CreateFrame) ~= "function" then return reloadBtn end
	if L.InCombat and L.InCombat() then return nil end
	local ok, b = pcall(CreateFrame, "Button", "WuberLabLangReload", UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	if not ok or type(b) ~= "table" then return nil end
	b:SetSize(460, 64)
	b:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	if fn(b, "RegisterForClicks") then b:RegisterForClicks("AnyUp", "AnyDown") end
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "/reload")
	b:Hide()
	reloadBtn = b
	return b
end
local function showButton(text)
	local b = makeButton()
	if not b then
		say(text .. " - click More on the Lab bar, then Reload")
		return false
	end
	if L.InCombat and L.InCombat() then
		say("after the fight: " .. text)
		L.After(3, function() showButton(text) end)
		return false
	end
	if fn(b, "SetText") then b:SetText(text) end
	b:Show()
	say(text .. " - click the big Reload button")
	return true
end
L.LangReloadButton = function() return reloadBtn end

local function shot(lr, id)
	local W = L.W()
	if W and type(W.UI) == "table" and fn(W.UI, "Show") then pcall(W.UI.Show) end
	L.After(1.5, function()
		local okS, _, at = false, nil, nil
		if L.PhotoShoot then okS, _, at = L.PhotoShoot("lang " .. id) end
		lr.shots = lr.shots or {}
		lr.shots[#lr.shots + 1] = { id = id, at = at or epoch(), ok = okS and true or false }
	end)
end

local function mark(lr, step, status, detail)
	lr.steps = lr.steps or {}
	lr.details = lr.details or {}
	lr.steps[step], lr.details[step] = status, detail
	L.Log("auto", ("language round %s %s: %s"):format(step, status, detail))
end

-- after a targeted Auto check that walked the language screens: the switch to English (AutoCheck.lua calls this at its end)
function L.AutoAfter(saved, reason)
	if reason or type(saved) ~= "table" then return false end
	local subset = str(saved.subset) or ""
	if not subset:find("a_lang_", 1, true) then return false end
	local d = db()
	local W = L.W()
	if not (d and W and type(W.Locale) == "table" and fn(W.Locale, "Command")) then return false end
	local code, client, offered = locale(W)
	if not offered then
		d.langRound = { v = 1, locale = code, client = client, started = epoch(), phase = "done",
			steps = { [L.LANG_IDS.ENG] = "skip", [L.LANG_IDS.BACK] = "skip" }, details = { [L.LANG_IDS.ENG] = "not a client whose language Wuber shows" } }
		return false
	end
	local wdb = rawget(_G, "WuberDB")
	d.langRound = { v = 1, locale = code, client = client, started = epoch(), orig = type(wdb) == "table" and wdb.showEnglish == true or false,
		phase = "english", steps = {}, details = {}, shots = {} }
	pcall(W.Locale.Command, "off")
	showButton("Reload (1 of 2): Wuber comes back in English")
	return true
end

local function afterReload()
	local d = db()
	local lr = d and d.langRound
	if type(lr) ~= "table" or (lr.phase ~= "english" and lr.phase ~= "back") then return end
	local W = L.W()
	if not (W and type(W.Locale) == "table") then return end
	local code, client = locale(W)
	local probe = P.say(W, "Show Wuber in English")
	if lr.phase == "english" then
		local okE = code == "enUS" and probe == "Show Wuber in English"
		mark(lr, L.LANG_IDS.ENG, okE and "pass" or "look", ("after the Reload Wuber shows %s (client %s); the row reads \"%s\""):format(tostring(code), tostring(client), tostring(probe)))
		shot(lr, "english")
		lr.phase = "back"
		L.After(3, function()
			pcall(W.Locale.Command, lr.orig and "off" or "on")
			showButton("Reload (2 of 2): Wuber goes back to " .. tostring(client))
		end)
	else
		local want = lr.orig and "enUS" or client
		local okB = code == want and (want == "enUS" or probe ~= "Show Wuber in English")
		mark(lr, L.LANG_IDS.BACK, okB and "pass" or "look", ("after the second Reload Wuber shows %s (wanted %s); the row reads \"%s\""):format(tostring(code), tostring(want), tostring(probe)))
		shot(lr, "back")
		lr.phase = "done"
		lr.ended = epoch()
		say(("Language switch: English %s, back %s. The Photo tour starts in 10 seconds: leave the mouse and keys alone until chat says it is done, then log out.")
			:format(tostring(lr.steps[L.LANG_IDS.ENG]), tostring(lr.steps[L.LANG_IDS.BACK])))
		L.After(10, function()
			if L.TourFull and not (L.Touring and L.Touring()) then
				local okT, why = L.TourFull({})
				lr.tour = okT and true or tostring(why)
			end
		end)
	end
end

L.OnLogin(function()
	makeButton()
	L.After(6, function()
		local okA, err = pcall(afterReload)
		if not okA and L.Bug then L.Bug("language round", err) end
	end)
end)

function L.LangSlash(rest)
	local a = (str(rest) or ""):lower()
	local d = db()
	if a == "start" then
		if not L.AutoStart then return say("Auto check isn't loaded") end
		return L.AutoStart({ words = L.LANG_SCREENS, shotWords = L.LANG_SCREENS })
	elseif a == "stop" then
		if d and type(d.langRound) == "table" then d.langRound.phase = "done" d.langRound.stopped = epoch() end
		if reloadBtn and not (L.InCombat and L.InCombat()) then reloadBtn:Hide() end
		return say("language round: stopped (the saved choice of English stays as it is)")
	end
	local W = L.W()
	local code, client, offered = locale(W)
	local lr = d and d.langRound
	say(("language round: client %s, Wuber shows %s%s; switch %s%s"):format(tostring(client), tostring(code), offered and "" or " (no Show Wuber in English row here)",
		type(lr) == "table" and tostring(lr.phase) or "not run",
		type(lr) == "table" and type(lr.steps) == "table" and (" (English " .. tostring(lr.steps[L.LANG_IDS.ENG]) .. ", back " .. tostring(lr.steps[L.LANG_IDS.BACK]) .. ")") or ""))
end
