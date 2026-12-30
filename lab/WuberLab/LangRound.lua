-- Wuber Lab (developer only, never ship): the Auto round (job 4575, the maintainer 3 Dec 21:50: "Do everything in one go, no
-- duplicates, nothing that wastes my time"). ONE press runs the Auto check over every screen (the photo tour's own and the Auto
-- check's extra ones) with every check, and takes the photo tour's screenshots in the same walk (each tour screen, folded and
-- unfolded, once; an extra screen only when it needs a look, is new, or is a language screen), then on a client whose language
-- Wuber shows the English switch and back, then says "Auto round finished". One report (WuberLabDB.autoCheck, round = true) and
-- one set of screenshots (WuberLabDB.photoTour's shot list). The old Auto check (/lab auto) and Photo tour (/lab tour) still work.
-- Dropped as duplicates: the separate Photo tour pass (it walked every tour screen a second time only to shoot it); the language
-- questions are verdicts on the tour's own screens, not screens of their own (one new screen, a_lang_row, shows a row no tour
-- screen shows).
-- The language round's questions (round L2: 32 questions in up to eight languages), each a result with its hidden step id:
--   home_search     LNG-1 the list bar ("Sort: Price") in the client's language and whole; LNG-3 W.PlaceLabel gives the client's own name of a zone (The Barrens -> Brachland)
--   home_empty      LNG-2 the "Tell me when ..." button in the language and whole (3.0.0: a searched place with an open driver has none)
--   console_open    LNG-4 the two Drive tabs whole with a gap between their words; LNG-6 the hero card's Skip pill: its word
--                   whole and inside the pill, the pill inside the card
--   crew            LNG-12 "Run the setup again" whole and inside its button (wrapped is fine); LNG-13 the title "Your crew"
--   wizard_notlock  LNG-5 the setup says "You need a Warlock" in the language, whole
--   messages        LNG-7 "Greeting" in the language, whole
--   messages_edit   LNG-8 the editor's "Reset to default" whole and inside its button
--   a_lang_row      LNG-9 Settings, This window: the "Show Wuber in English" row whole, inside its row (wrapped is fine)
--   (after the walk) LNG-10 /wuber language off, a Reload: Wuber shows English; LNG-11 /wuber language on (or the player's own
--                   earlier choice), a Reload: Wuber shows the client's language again. The game blocks a reload called from addon
--                   code (2.4.4 run 1), so each Reload is one click on a big secure /reload button (made at login, out of combat,
--                   like the Lab bar's own Reload). A screenshot of Wuber's home after each. Their results join the same report.
-- WuberLabDB.langRound { v, locale, client, started, orig, phase = "english" | "back" | "done", steps, details, shots } keeps the
-- switch's state over the reloads. /lab round: the Auto round. /lab lang: what the switch knows; /lab lang stop: forget a switch
-- half-way (the saved choice stays as it is; /wuber language on|off sets it).
-- (job 4579, the maintainer 3 Dec 22:33: "I have to do this 9 times") THE LANGUAGE RUN: on a client whose language Wuber shows,
-- the Lab bar's Auto round button (or /lab round lang) walks only L.LANG_RUN: the screens with translated words (the LNG
-- questions' own screens, the main window, Settings, Help, the long-text screens), adds "Wuber loaded in this
-- language without errors" (LNG-0), then the English switch and back as before. Everything else (button presses, keys, speed,
-- combat/trade/passive checks, maps and screens whose words are the same in every language) is left out. /lab round full is the
-- whole round (release rounds; the English client's default). The keep/skip list with timings: lab/README.md "Language run".
-- New file: needs a full game restart (a /reload does not find it).

local _, L = ...

local K, P, X = L.PhotoKit, L.PhotoShotKit, L.AutoKit
local str, num = L.str, L.num
local fn = K.fn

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

-- on an English client nothing here can be judged: no results at all (an Auto check on an English client is unchanged)
local function englishClient(W, steps)
	local code, client = locale(W)
	if client == "enUS" or client == "enGB" then return {} end
	if code == "enUS" then
		return { { name = "the language round", status = "look", detail = ("client %s but Wuber shows English (the saved choice of English, or the language is off)"):format(tostring(client)), steps = steps } }
	end
	return nil
end

---------------------------------------------------------------------------
-- The questions, as verdicts on the tour's own screens (and one screen of their own)
---------------------------------------------------------------------------

-- a tour screen's verify gets these results too (after its own, if it has one); a skipped screen names the steps
local function ask(id, steps, f)
	local s = tourScreen(id)
	if not s then return end
	local old = s.verify
	s.steps = s.steps or {}
	for _, st in ipairs(steps) do s.steps[#s.steps + 1] = st end
	s.verify = function(W, view, ...)
		local out = {}
		if type(old) == "function" then
			local okO, a, b = pcall(old, W, view, ...)
			if okO and type(a) == "table" then
				for _, r in ipairs(a) do out[#out + 1] = r end
			elseif okO and a ~= nil then
				out[#out + 1] = { name = "the screen's own check", status = a, detail = b }
			end
		end
		local okM, mine = pcall(f, W, view)
		if not okM then
			out[#out + 1] = { name = "the language check", status = "look", detail = "it broke: " .. tostring(mine):sub(1, 160), steps = steps }
		elseif type(mine) == "table" then
			for _, r in ipairs(mine) do out[#out + 1] = r end
		end
		return out
	end
end

-- the rider's home looking for Undercity: the list bar, and the client's own zone names
ask("home_search", { "LNG-1", "LNG-3" }, function(W)
	local e = englishClient(W, { "LNG-1", "LNG-3" })
	if e then return e end
	local S = X.scan(W)
	local out = {}
	local sort -- (the order the player has: "Best" until they pick another)
	for _, key in ipairs({ "Sort: Best", "Sort: Price", "Sort: Ready now" }) do
		local r, t = wholeText(W, S, key, "LNG-1", "the list bar")
		sort = t and r or sort or r
		if t then break end
	end
	out[#out + 1] = sort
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
end)

-- the rider's home with nobody online: the big button that tells of a driver
ask("home_empty", { "LNG-2" }, function(W)
	local e = englishClient(W, { "LNG-2" })
	if e then return e end
	return { (wholeText(W, X.scan(W), "Tell me when a driver opens", "LNG-2", "the tell-me button")) }
end)

-- the Drive console: the two tabs with a gap between their words, and the hero card's Skip pill
ask("console_open", { "LNG-4", "LNG-6" }, function(W)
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
			local okIn = inside(pr, cr, 1)
			out[#out + 1] = { name = "the Skip pill inside its card", steps = { "LNG-6" }, status = okIn and "pass" or "look",
				detail = okIn and "the pill sits inside the card, clear of its edge" or ("the pill reaches or passes the card's edge (pill %.0f..%.0f, card %.0f..%.0f)"):format(pr.l, pr.r, cr.l, cr.r) }
		end
	end
	return out
end)

-- Crew: its title, and the "Run the setup again" button's words inside it (the button is at the page's end: when it is
-- scrolled out of sight the page is scrolled to its end for the look, then back to the top before the screenshot)
local function crewScreen(W)
	local d = type(W.UI) == "table" and type(W.UI.drive) == "table" and W.UI.drive
	local s = d and type(d.screens) == "table" and d.screens.crew
	return type(s) == "table" and s or nil
end
local function crewScroll(W, bottom)
	local s = crewScreen(W)
	local sc = s and s.scroll
	if type(sc) == "table" and fn(sc, "ScrollTo") then pcall(sc.ScrollTo, sc, bottom and (num(sc.max) or 9999) or 0, true) return true end
	return false
end
ask("crew", { "LNG-12", "LNG-13" }, function(W)
	local e = englishClient(W, { "LNG-12", "LNG-13" })
	if e then return e end
	local S = X.scan(W)
	local title = (wholeText(W, S, "Your crew", "LNG-13", "the Crew title"))
	local again, t = wholeText(W, S, "Run the setup again", "LNG-12", "Run the setup again", parentOf)
	if not t and crewScroll(W, true) then
		again = (wholeText(W, X.scan(W), "Run the setup again", "LNG-12", "Run the setup again", parentOf))
		crewScroll(W, false)
	end
	return { title, again }
end)

-- the setup of somebody who is no Warlock (the tour's own wizard shot): "You need a Warlock" in the language
ask("wizard_notlock", { "LNG-5" }, function(W)
	local e = englishClient(W, { "LNG-5" })
	if e then return e end
	return { (wholeText(W, X.scan(W), "You need a Warlock", "LNG-5", "the setup's You need a Warlock")) }
end)

ask("messages", { "LNG-7" }, function(W)
	local e = englishClient(W, { "LNG-7" })
	if e then return e end
	return { (wholeText(W, X.scan(W), "Greeting", "LNG-7", "Greeting")) }
end)

ask("messages_edit", { "LNG-8" }, function(W)
	local e = englishClient(W, { "LNG-8" })
	if e then return e end
	return { (wholeText(W, X.scan(W), "Reset to default", "LNG-8", "Reset to default", parentOf)) }
end)

-- Settings, This window: the "Show Wuber in English" row (only on a client whose language Wuber shows); no tour screen shows it
local function rowControl(W)
	local st = type(W.UI) == "table" and type(W.UI.settings) == "table" and W.UI.settings
	local c = st and type(st.controls) == "table" and st.controls.showEnglish
	return type(c) == "table" and c or nil
end
screen({ id = "a_lang_row", side = "settings", unfold = true, wait = 0.15, maxWait = 0.5, lang = true, steps = { "LNG-9" },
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

L.LANG_SCREENS = { "home_search", "home_empty", "console_open", "crew", "wizard_notlock", "messages", "messages_edit", "a_lang_row" }

-- (job 4579) the language run's screens, in walk order: the LNG screens plus every other screen whose words come from the
-- language files and can run long (the keep list in lab/README.md "Language run"; a screen id here that the Lab does not know
-- is left out, never an error)
L.LANG_RUN = {
	"home", "home_search", "home_empty", "confirm", "portal", "pay", "done_paid", "trips", "wrapped",
	"console_open", "button_waiting", "console_closed", "menu_chat", "note", "customers", "crew", "wizard_notlock",
	"wizard_summoner", "pvp", "earnings", "earnings_empty", "shift", "messages", "messages_edit", "settings",
	"settings_driving", "settings_bug", "settings_invite_warning", "help", "help_bug", "wuber_test", "bug_window",
	"float_open", "float_trade_accept_hand", "float_crew_summons", "float_no_shards", "a_set_riding",
	"a_set_driving", "a_set_map", "a_set_sound", "a_set_window", "a_minimap_tip", "a_home_long", "a_welcome",
	"a_crew_justyou", "a_bird_card", "a_settings_adv", "a_coach_2", "tipcard", "confirm_usual_long",
	"finding_grouped", "blocked_off", "blocked_full", "settings_check_long", "confirm_dial_zeppelin",
	"wizard_noanswer_long", "crew_noanswer_long", "home_busy_long", "home_search_long",
	"console_summon_long", "done_unpaid_mail", "customers_serve", "d4c_ride_pay", "sheet_home_online",
	"gf_console_still", "sheet_gf_list", "settings_sending", "settings_undo_card",
	"toast_long", "messages_line_greet", "messages_line_pay", "messages_line_next", "simple_home",
	"simple_confirm", "simple_pay", "simple_settings", "simple_console_open", "rank_card", "settings_merged",
	"settings_merged_big", "tip_long", "home_gf", "home_gf_empty_tall", "home_heard_few", "pay_part", "a_lang_row",
}

-- the language run's ids that exist (tour screens and Auto check screens), in L.LANG_RUN order
function L.LangRunScreens()
	local known = {}
	for _, s in ipairs(L.AutoScreens and L.AutoScreens() or {}) do known[s.id] = true end
	local out = {}
	for _, id in ipairs(L.LANG_RUN) do if known[id] then out[#out + 1] = id end end
	return out
end

-- (job 4579) LNG-0: Wuber loaded in this language without errors. The Lab's error handler (Log.lua) sees every Lua error from
-- its own load on; Wuber loads first, so a load error shows as Wuber or its language missing (W.Locale, W.UI), and a later one
-- as an error naming Wuber's folder.
L.LANG_IDS.LOAD = "LNG-0"
local wuberErrors = {}
do
	local orig = L.LuaError
	if type(orig) == "function" then
		L.LuaError = function(msg, source, ...)
			local m = tostring(msg)
			if m:find("AddOns[\/]Wuber[\/]") or m:find("^Wuber[\/]") then
				if #wuberErrors < 20 then wuberErrors[#wuberErrors + 1] = m:sub(1, 160) end
			end
			return orig(msg, source, ...)
		end
	end
end
L.LangWuberErrors = function() return wuberErrors end
function L.LangLoadCheck(W)
	W = W or L.W()
	local bad = {}
	if type(W) ~= "table" then return "look", "Wuber is not loaded" end
	if type(W.Locale) ~= "table" or not fn(W.Locale, "Code") then bad[#bad + 1] = "no language module (W.Locale)" end
	if type(W.UI) ~= "table" then bad[#bad + 1] = "no window (W.UI)" end
	if #wuberErrors > 0 then bad[#bad + 1] = #wuberErrors .. " Lua error(s) in Wuber: " .. wuberErrors[1] end
	local code, client = locale(W)
	if #bad > 0 then return "look", table.concat(bad, "; ") end
	return "pass", ("Wuber %s loaded, shows %s on a %s client, no Lua error from Wuber"):format(tostring(W.VERSION), tostring(code), tostring(client))
end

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
		local ac = db() and db().autoCheck
		if okS and type(ac) == "table" then
			ac.shots = ac.shots or {}
			ac.shots[#ac.shots + 1] = { n = #ac.shots + 1, id = "language_" .. id, view = "-", at = at or epoch() }
		end
	end)
end

local function mark(lr, step, status, detail)
	lr.steps = lr.steps or {}
	lr.details = lr.details or {}
	lr.steps[step], lr.details[step] = status, detail
	L.Log("auto", ("Auto round %s %s: %s"):format(step, status, detail))
	-- the same report: the Auto check's saved run gets the result and the step
	local ac = db() and db().autoCheck
	if type(ac) == "table" then
		ac.steps = ac.steps or {}
		ac.results = ac.results or {}
		ac.counts = ac.counts or {}
		ac.steps[step] = status
		ac.results[#ac.results + 1] = { id = "language_switch", view = "-", kind = "verify", status = status, detail = detail, steps = step }
		ac.counts[status] = (ac.counts[status] or 0) + 1
	end
end

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function finished(extra)
	local ac = db() and db().autoCheck
	local c = type(ac) == "table" and ac.counts or {}
	if type(ac) == "table" then ac.roundEnded = epoch() end
	local shots = type(ac) == "table" and type(ac.shots) == "table" and #ac.shots or 0
	local rm = db() and db().roundMode
	local took = type(rm) == "table" and num(rm.t0) and (epoch() - rm.t0) or nil
	if type(rm) == "table" and took then rm.took = took end
	local what = (type(ac) == "table" and ac.lang) and "Language run" or "Auto round"
	if took then extra = (extra or "") .. (", %d min %02d s"):format(math.floor(took / 60), took % 60) end
	say(("%s finished: %d passed, %s%s; %s. Log out (that saves it), then tell Claude \"done\".")
		:format(what, c.pass or 0, (c.look or 0) == 0 and "nothing needs a look" or plural(c.look, "needs a look", "need a look"),
			extra or "", plural(shots, "screenshot", "screenshots")))
end

-- The Auto round: the whole Auto check walk with the photo tour's screenshots (AutoCheck.lua: opts.round), then the switch.
-- opts.words (tests, /lab round <ids>): only those screens.
function L.RoundStart(opts)
	opts = opts or {}
	if not L.AutoStart then return false, "no Auto check" end
	if L.AutoRunning and L.AutoRunning() then say("the Auto round is running (/lab round stop stops it)") return false, "running" end
	local d = db()
	if d and type(d.langRound) == "table" and (d.langRound.phase == "english" or d.langRound.phase == "back") then
		showButton(d.langRound.phase == "english" and "Reload (1 of 2): Wuber comes back in English" or "Reload (2 of 2): Wuber goes back to " .. tostring(d.langRound.client))
		return false, "a Reload is waiting"
	end
	local words = type(opts.words) == "table" and #opts.words > 0 and opts.words or nil
	-- (job 4579) which round: "lang" (the language run), "full" (everything); none named: the language run on a client whose
	-- language Wuber shows, else the whole round. Screen ids given (tests, /lab round <ids>) walk only those, in either mode.
	local W = L.W()
	local code, client, offered = locale(W)
	local mode = opts.mode
	if mode ~= "lang" and mode ~= "full" then mode = (offered and client ~= "enUS" and client ~= "enGB") and "lang" or "full" end
	local lang = mode == "lang"
	if lang and not words then words = L.LangRunScreens() end
	local t0 = L.Now and L.Now() or 0
	local okA, why = L.AutoStart({ round = true, lang = lang or nil, full = words == nil, words = words, exact = lang or nil })
	if okA then
		local d2 = db()
		if d2 then d2.roundMode = { mode = mode, t0 = epoch(), client = client, code = code } end
		L.roundT0 = t0
		if lang then
			say(("Language run (%s): only the screens with translated words (%d), then two Reload clicks for the English switch. The whole round is /lab round full. Mouse and keys are safe to touch."):format(tostring(client), words and #words or 0))
		else
			say("Auto round: every check and every screenshot in one go" .. (offered and (", then two Reload clicks for the English switch (" .. tostring(client) .. ")") or "")
				.. ". Mouse and keys are safe to touch.")
		end
	end
	return okA, why
end

-- the end of an Auto check walk (AutoCheck.lua calls this): a round goes on with the switch, or ends here. true: said it all.
function L.AutoAfter(saved, reason)
	if type(saved) ~= "table" or not saved.round then return false end
	if reason then
		say("Auto round stopped (" .. tostring(reason) .. "). Press Auto round again when you can leave the game alone.")
		return true
	end
	local d = db()
	local W = L.W()
	local code, client, offered = locale(W)
	if saved.lang then
		-- (job 4579) the language run: LNG-0 (Wuber loaded in this language without errors) joins the report
		local okL, st, det = pcall(L.LangLoadCheck, W)
		if not okL then st, det = "look", "the check itself broke: " .. tostring(st) end
		saved.results = saved.results or {}
		saved.steps = saved.steps or {}
		saved.counts = saved.counts or {}
		saved.results[#saved.results + 1] = { id = "language_load", view = "-", kind = "verify", status = st, detail = det, steps = L.LANG_IDS.LOAD }
		saved.steps[L.LANG_IDS.LOAD] = st
		saved.counts[st] = (saved.counts[st] or 0) + 1
		saved.mode = "lang"
	else
		saved.mode = "full"
	end
	if not (d and offered and W and type(W.Locale) == "table" and fn(W.Locale, "Command")) then
		if d then d.langRound = { v = 1, locale = code, client = client, started = epoch(), phase = "done",
			steps = { [L.LANG_IDS.ENG] = "skip", [L.LANG_IDS.BACK] = "skip" }, details = { [L.LANG_IDS.ENG] = "not a client whose language Wuber shows" } } end
		finished("")
		return true
	end
	local wdb = rawget(_G, "WuberDB")
	d.langRound = { v = 1, locale = code, client = client, started = epoch(), orig = type(wdb) == "table" and wdb.showEnglish == true or false,
		phase = "english", steps = {}, details = {}, shots = {} }
	pcall(W.Locale.Command, "off")
	local c = saved.counts or {}
	say(("Auto round: the checks are done (%d passed, %d need a look). Two Reloads are left for the English switch."):format(c.pass or 0, c.look or 0))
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
		L.After(2.5, function()
			finished((", English switch %s, back %s"):format(tostring(lr.steps[L.LANG_IDS.ENG]), tostring(lr.steps[L.LANG_IDS.BACK])))
		end)
	end
end

L.OnLogin(function()
	makeButton()
	L.After(6, function()
		local okA, err = pcall(afterReload)
		if not okA and L.Bug then L.Bug("Auto round", err) end
	end)
end)

function L.LangSlash(rest)
	local a = (str(rest) or ""):lower()
	local d = db()
	if a == "start" then return L.RoundStart() end
	if a == "stop" then
		if d and type(d.langRound) == "table" then d.langRound.phase = "done" d.langRound.stopped = epoch() end
		if reloadBtn and not (L.InCombat and L.InCombat()) then reloadBtn:Hide() end
		return say("language switch: stopped (the saved choice of English stays as it is)")
	end
	local W = L.W()
	local code, client, offered = locale(W)
	local lr = d and d.langRound
	say(("language switch: client %s, Wuber shows %s%s; %s%s"):format(tostring(client), tostring(code), offered and "" or " (no Show Wuber in English row here)",
		type(lr) == "table" and tostring(lr.phase) or "not run",
		type(lr) == "table" and type(lr.steps) == "table" and (" (English " .. tostring(lr.steps[L.LANG_IDS.ENG]) .. ", back " .. tostring(lr.steps[L.LANG_IDS.BACK]) .. ")") or ""))
end
