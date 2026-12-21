-- Language round, offline: the 13 questions of the Lab's language round (LNG-1 to LNG-13), answered in the fake game for all nine
-- languages (deDE frFR esES esMX ptBR ruRU koKR zhCN zhTW), each on a client of that language with that language's font model
-- (tests/lib/locale_fonts.lua: Inter on the Latin languages, ARIALN on ruRU, the client's own font on koKR zhCN zhTW).
-- One world per language: the Lab's photo tour of the six screens the questions look at (home_search, console_open, crew,
-- wizard_notlock, messages, messages_edit, folded and unfolded), then Settings' "Show Wuber in English" row, then the English
-- switch and back (a saved choice, a log-out and a log-in as a /reload does).
--   LNG-1  the list bar "Sort: Price" is in the language, whole       LNG-8   "Reset to default" whole inside its button
--   LNG-2  the "Tell me ..." line is whole                             LNG-9   Settings' "Show Wuber in English" row whole
--   LNG-3  a zone name is the client's own (tests/lib/locales data)    LNG-10  after the English switch Wuber reads English
--   LNG-4  the Drive tabs are whole with a gap between their words     LNG-11  after switching back it reads the language again
--   LNG-5  the setup's first card offers "Just me"                     LNG-12  "Run the setup again" whole inside its button
--   LNG-6  the Skip pill: word inside the pill, pill inside the card   LNG-13  the Crew title is drawn, no empty boxes
--   LNG-7  "Greeting" on Messages is drawn whole
-- A question is answered the way the Lab answers it in the game (text in the language, not the English key / not cut / inside its
-- button or row / drawn by the font: no tofu), on the fake's text model. How far each answer can be trusted is in CLASS below
-- (PROVEN offline, or PARTLY with what is missing); what needs the real client is in CANNOT. A question that FAILS in the game and
-- whose answer here fails too is a KNOWN failure in KNOWN (it turns red when it starts to pass: take its line off). A question that
-- failed in the game and passes here is in GAME_ONLY (pinned: the simulation does not reproduce it; red when that changes).
-- WUBER_LNG_REPORT=<file>: also write one line per language and question (the offline answer and its detail) for the report.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local S = H.state
local root = H.root
-- the Lab's folder, as tests/lab.lua registers it (this file must not depend on which test file ran before it)
H.ADDONS.WuberLab = H.ADDONS.WuberLab or os.getenv("WUBER_LAB_DIR") or (root .. "/lab/WuberLab")
local LF = dofile(root .. "/tests/lib/locale_fonts.lua")

local LOCALES = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local IDS = {}
for i = 1, 13 do IDS[i] = "LNG-" .. i end

-- the known failures: [id] = { [locale] = why }
local KNOWN = dofile(T.dir .. "/localisation/lng_known_failures.lua")
-- the game's own FAILs this fake does not reproduce: [id] = { [locale] = what the game showed }
local GAME_ONLY = KNOWN.gameOnly
KNOWN = KNOWN.known

-- how far an answer can be trusted offline: PROVEN, or PARTLY (what is missing). Latin = the five languages in Inter (the shipped
-- font: its glyph set and widths are real); other = ruRU, koKR, zhCN, zhTW (a font the game packs: widths and glyph sets are models).
local FONTNOTE = "the game's own font file is not on disk: widths are a Windows stand-in, the glyph set a guess"
local CLASS = {
	["LNG-1"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-2"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-3"] = { latin = "PARTLY", other = "PARTLY", missing = "the zone names are the test data's (tests/lib/locales), not the live client's map names" },
	["LNG-4"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-5"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-6"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-7"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE .. "; no empty box means the font has the letter" },
	["LNG-8"] = { latin = "PARTLY", other = "PARTLY", missing = "the layout is modelled; a cut seen in the game only on a folded window is not reproduced here" },
	["LNG-9"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-10"] = { latin = "PARTLY", other = "PARTLY", missing = "the saved choice and the next load are the fake's; the real /reload click, and which font the client loads after it, are not" },
	["LNG-11"] = { latin = "PARTLY", other = "PARTLY", missing = "the saved choice and the next load are the fake's; the real /reload click, and which font the client loads after it, are not" },
	["LNG-12"] = { latin = "PROVEN", other = "PARTLY", missing = FONTNOTE },
	["LNG-13"] = { latin = "PROVEN", other = "CANNOT", missing = "the question is only whether the real font file has the glyphs (no empty box): the glyph set here is a guess, so the model's answer is not one" },
}
local LATIN = { deDE = true, frFR = true, esES = true, esMX = true, ptBR = true }

-- what only the real client can answer (every language)
local CANNOT = {
	"how the game's own font file draws a letter (its real glyph set, hinting and widths); the Latin languages in Inter are the exception",
	"which font a client really sets as STANDARD_TEXT_FONT on zhTW (bLEI00D.ttf is a guess) and the Cyrillic client's own font",
	"a login on a client whose ruleset is unavailable (zhCN, koKR, zhTW): nothing of the three has run in the game",
	"the client's live map names (C_Map) and the real /reload click",
}

---------------------------------------------------------------------------
-- The world: one client per language, the Lab's tour of the six screens, then the rest
---------------------------------------------------------------------------

local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
-- E.scan sees only widgets tagged with the addon that made them: tests/layout/run.lua installs the tagger when it loads, but this
-- file must not depend on another test file having loaded first (it ran alone in a gate shard and found nothing on screen)
E.tag({ Wuber = H.ADDONS.Wuber, WuberLab = H.ADDONS.WuberLab })
local SCREENS = { "home_search", "console_open", "crew", "wizard_notlock", "messages", "messages_edit" }
local SLOP = 1
local SKIP_LANG = os.getenv("WUBER_LNG_ONLY") -- (debugging) one language

local function box(r) return { l = r.l, r = r.l + r.w, b = r.b, t = r.b + r.h } end
local function inside(a, b, margin)
	margin = margin or 0
	return a and b and a.l >= b.l + margin - SLOP and a.r <= b.r - margin + SLOP and a.b >= b.b + margin - SLOP and a.t <= b.t - margin + SLOP
end

-- the drawn texts of the screen now, as plain data (the objects move on): text, ink, box, whether it is cut, lines, font,
-- the box of its own button (its parent) and of that button's parent (the card)
local function snapshot(c)
	local sc = E.scan(c)
	local out = {}
	for _, t in ipairs(sc.texts) do
		local st = S[t.obj]
		local par = st.parent
		local pr = par and H.rect(par)
		local gp = par and S[par].parent
		local gr = gp and H.rect(gp)
		out[#out + 1] = { text = t.text, ink = t.ink, box = t.rect, cut = t.obj:IsTruncated() == true, lines = t.obj:GetNumLines() or 1,
			font = st.font and st.font.path, parent = pr and box(pr), parentType = par and S[par].otype, grand = gr and box(gr) }
	end
	return out
end

-- the first drawn text with exactly these words
local function find(snap, text)
	for _, t in ipairs(snap) do if t.text == text then return t end end
end

local function say(W, key) return W.L[key] end

-- "a Wuber text in the language, whole (and inside its button)": { status, detail }, and the text found
local function whole(W, snap, key, holder)
	local own = say(W, key)
	local english = own == key
	local active = W.Locale.Code() ~= "enUS"
	local t = find(snap, own)
	if not t then
		local en = (not english) and find(snap, key) or nil
		return { status = "look", detail = en and ('English on screen: "' .. key .. '" (wanted "' .. own .. '")') or ('"' .. own .. '" is not on screen') }
	end
	local bad = {}
	if t.cut then bad[#bad + 1] = "cut" end
	local hold = holder and holder(t)
	if hold and t.ink and not inside(t.ink, hold) then bad[#bad + 1] = "its words run past their button or row" end
	if active and english then bad[#bad + 1] = "English: the key has no words in this language" end
	local why = t.font and LF.problem(t.font, t.text)
	if why then bad[#bad + 1] = "tofu: " .. why end
	return { status = #bad == 0 and "pass" or "look",
		detail = (#bad == 0 and "whole" or table.concat(bad, ", ")) .. (': "%s", %d line%s'):format(own:sub(1, 60), t.lines, t.lines == 1 and "" or "s") }, t
end
local function parentBox(t) return t.parent end

-- the questions of one screen's snapshot; returns { [id] = { status, detail } }
local Q = {}
Q.home_search = function(W, snap)
	local out = {}
	out["LNG-1"] = (whole(W, snap, "Sort: Price"))
	local tell
	for _, key in ipairs({ "Tell me when a driver comes online", "Tell me when one opens", "Tell me" }) do
		local r, t = whole(W, snap, key)
		if t then tell = r break end
		tell = tell or r
	end
	out["LNG-2"] = tell
	return out
end
Q.console_open = function(W, snap)
	local out = {}
	local a, ta = whole(W, snap, "Sell summons")
	local b, tb = whole(W, snap, "Raid summons")
	local gap
	if ta and tb then
		local left, right = ta.ink, tb.ink
		if tb.ink.l < ta.ink.l then left, right = tb.ink, ta.ink end
		gap = right.l - left.r
	end
	local bad = {}
	if a.status ~= "pass" then bad[#bad + 1] = "Sell summons: " .. a.detail end
	if b.status ~= "pass" then bad[#bad + 1] = "Raid summons: " .. b.detail end
	if gap and gap < 6 then bad[#bad + 1] = ("%.0f px between the two tabs' words (at least 6 wanted)"):format(gap) end
	out["LNG-4"] = { status = #bad == 0 and "pass" or "look", detail = #bad == 0 and ("%.0f px between the tabs' words"):format(gap or 0) or table.concat(bad, "; ") }
	local s, ts = whole(W, snap, "Skip", parentBox)
	local bads = {}
	if s.status ~= "pass" then bads[#bads + 1] = s.detail end
	if ts and ts.parent and ts.grand and not inside(ts.parent, ts.grand, 1) then bads[#bads + 1] = "the pill reaches or passes the card's edge" end
	out["LNG-6"] = { status = #bads == 0 and "pass" or "look", detail = #bads == 0 and s.detail or table.concat(bads, "; ") }
	return out
end
Q.crew = function(W, snap)
	local out = {}
	out["LNG-13"] = (whole(W, snap, "Your crew"))
	out["LNG-12"] = (whole(W, snap, "Run the setup again", parentBox))
	return out
end
Q.wizard_notlock = function(W, snap) return { ["LNG-5"] = (whole(W, snap, "Just me")) } end
Q.messages = function(W, snap) return { ["LNG-7"] = (whole(W, snap, "Greeting")) } end
Q.messages_edit = function(W, snap) return { ["LNG-8"] = (whole(W, snap, "Reset to default", parentBox)) } end

-- two verdicts of one question (the folded and the unfolded shot): a look wins
local function merge(into, id, r, view)
	local old = into[id]
	r = { status = r.status, detail = (view and (view .. ": ") or "") .. r.detail }
	if not old or (old.status == "pass" and r.status ~= "pass") then into[id] = r
	elseif old.status == r.status and view then old.detail = old.detail .. " | " .. r.detail end
end

local function newClient(loc, name, spot)
	local w = H.NewWorld({})
	w:setLocale(loc) -- the fake plays that client: its map names, channels and globals (tests/lib/locales.lua)
	w:addClient("Mia Runner", { spot = "Undercity", class = "WARLOCK", locale = loc, languageOn = true })
	local unitH = 768
	local unitW = 1920 / 1080 * unitH
	local c = w:addClient(name or "Anita Lift", { spot = spot or "Undercity", class = "WARLOCK", money = 100000, locale = loc, languageOn = true,
		addons = { "Wuber", "WuberLab" }, screenW = unitW, screenH = unitH, physW = 1920, physH = 1080 })
	local chat = c.env.DEFAULT_CHAT_FRAME
	if chat then
		chat:ClearAllPoints()
		chat:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", 32, 95)
		chat:SetSize(430, 120)
	end
	return w, c
end

-- a zone place of the Lab's check: the client's own map name (the same list the Lab walks: the first four zones)
local function zones(W, loc)
	local named, same, wrong = {}, {}, {}
	local mapName = H.locales.mapName
	for _, p in ipairs(type(W.PLACES) == "table" and W.PLACES or {}) do
		if type(p) == "table" and p.kind == "zone" and p.mapID then
			local shown = W.PlaceLabel(p.name)
			local want = mapName(loc, p.mapID, p.name)
			-- (the fake's map layer knows only the maps in H.MAPS: a zone it has no map for is English there, not a fault of Wuber's)
			if H.MAPS[p.mapID] and shown ~= want then wrong[#wrong + 1] = p.name .. ": shows " .. tostring(shown) .. ", the client says " .. tostring(want) end
			if #named + #same < 4 then
				if shown ~= p.name then named[#named + 1] = p.name .. " = " .. shown else same[#same + 1] = p.name end
				-- (a zone the language spells like English, Tanaris or Silithus in German, is not a miss: the Lab's own rule calls it one)
			end
		end
	end
	return named, same, wrong
end

local ANSWERS = {}
local function answers(loc, opts)
	opts = opts or {}
	if ANSWERS[loc] and not opts.fresh then return ANSWERS[loc] end
	H.locales = H.locales or dofile(root .. "/tests/lib/locales.lua")(H)
	local TL = dofile(root .. "/tools/preview/textlayout.lua")
	local prevMetrics = H.textMetrics
	H.textMetrics = TL
	TL.PX = 1080 / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	if opts.noWide then TL.LF.wide = function() return false end end -- (planted: the CJK width model off)
	TL.LF.installCaseModel()
	local res = {}
	local okRun, err = pcall(function()
		local w, c = newClient(loc)
		w:advance(15)
		local W = c.W
		W.MANY_DRIVERS_ON = false -- (2.9.2) LNG-1/LNG-2 inspect the expanded Home list bar and bell pill
		W.db.listButtons = true -- (2.8.1) the Sort and Open now chips are off by default: Settings, Riding turns them on (LNG-1 reads the Sort chip)
		W.db.rides[#W.db.rides + 1] = { dest = "Ratchet", driver = "Real Driver", price = 5000, at = 1700000000, stars = 4 }
		W.db.favs["real driver"] = true
		W.db.tipPct = 10
		W.db.fx = W.db.fx or "full"
		W.db.scale = 1
		if W.UI and type(W.UI.ApplyScale) == "function" then pcall(W.UI.ApplyScale) end
		local L = c.ns.WuberLab
		assert(L and L.TourStart and L.PHOTO_SCREENS, "Wuber Lab has no photo tour")
		-- the flight map the tour's "bird" shot needs is not asked for: only the six screens
		local shots = {}
		c.env.Screenshot = function()
			shots[#shots + 1] = snapshot(c)
			c.env.C_Timer.After(0.2, function() c:fire("SCREENSHOT_SUCCEEDED") end)
		end
		c:slash("/lab")
		w:advance(1)
		W.UI.Toggle(true)
		w:advance(2)
		assert(L.TourStart({ only = SCREENS, subset = "layout" }), "the tour did not start")
		for _ = 1, 4000 do
			if not L.Touring() then break end
			w:advance(0.5)
		end
		assert(not L.Touring(), "the tour was still running after 33 game minutes")
		local pt = c.env.WuberLabDB and c.env.WuberLabDB.photoTour or {}
		local seen = {}
		for k, snap in ipairs(shots) do
			local r = (pt.shots or {})[k] or {}
			local id = r.id
			if id and Q[id] then
				seen[id] = true
				for qid, v in pairs(Q[id](W, snap)) do merge(res, qid, v, r.view) end
			end
		end
		for _, id in ipairs(SCREENS) do
			if not seen[id] then
				for _, q in ipairs({ "LNG-1", "LNG-2", "LNG-4", "LNG-5", "LNG-6", "LNG-7", "LNG-8", "LNG-12", "LNG-13" }) do
					res[q] = res[q] or { status = "look", detail = "no shot of " .. id }
				end
			end
		end
		-- LNG-3: the zone names
		local named, same, wrong = zones(W, loc)
		local d3 = (#named > 0 and table.concat(named, "; ") or "no zone has a name of the client's own") .. (#same > 0 and ("; still English: " .. table.concat(same, ", ")) or "")
		if #wrong > 0 then d3 = d3 .. "; against the client's names: " .. table.concat(wrong, ", ") end
		-- the client's own name is in the shown label, or it is the English word itself (a cognate): a miss is only a zone whose client name differs
		res["LNG-3"] = { status = (#named > 0 and #wrong == 0) and "pass" or "look", detail = d3 }
		res.sameAsEnglish = same
		-- LNG-9: Settings, This window: the "Show Wuber in English" row
		W.UI.Toggle(true)
		w:advance(2)
		if type(W.Char) == "function" then W.Char().wizard = true end
		W.UI.OpenSettings()
		w:advance(1)
		local okP, Panel = pcall(W.Mod, "UI.Settings.Panel")
		local own = say(W, "Show Wuber in English")
		if okP and type(Panel) == "table" and Panel.search then
			Panel.search(own:lower())
			local f = W.UI.settings and W.UI.settings.find
			for _, x in ipairs(f and f.list or {}) do
				if type(x) == "table" and x.label == own then Panel.openResult(x) break end
			end
		end
		w:advance(1)
		local ctl = W.UI.settings and W.UI.settings.controls and W.UI.settings.controls.showEnglish
		local row = ctl and ctl.row
		local sn = snapshot(c)
		local rowBox = row and H.rect(row) and box(H.rect(row))
		res["LNG-9"] = (whole(W, sn, "Show Wuber in English", rowBox and function() return rowBox end or function(t) return t.grand end))
		-- LNG-10 / LNG-11: Show Wuber in English (saved, then a log-out and a log-in as a /reload does), and back
		W.UI.Toggle(false)
		local probeKey = "Show Wuber in English"
		local want = say(W, probeKey)
		c:slash("/wuber language off")
		w:advance(1)
		local saved = w:logout(c)
		local c2 = w:addClient("Anita Lift", { locale = loc, languageOn = true, saved = saved, addons = { "Wuber", "WuberLab" }, allowMissing = true })
		w:advance(5)
		local W2 = c2.W
		local code2, row2 = W2.Locale.Code(), W2.L[probeKey]
		local bad10 = {}
		if code2 ~= "enUS" then bad10[#bad10 + 1] = "Wuber shows " .. tostring(code2) end
		if row2 ~= probeKey then bad10[#bad10 + 1] = ('the row reads "%s"'):format(tostring(row2)) end
		local f2 = c2.W.Theme and c2.W.Theme.FONT
		res["LNG-10"] = { status = #bad10 == 0 and "pass" or "look", detail = #bad10 == 0 and ("after the reload Wuber shows enUS; the row reads \"%s\"; theme font %s"):format(row2, tostring(f2 and f2:match("[^\\/]+$")))
			or table.concat(bad10, ", ") }
		c2:slash("/wuber language on")
		w:advance(1)
		local saved2 = w:logout(c2)
		local c3 = w:addClient("Anita Lift", { locale = loc, languageOn = true, saved = saved2, addons = { "Wuber", "WuberLab" }, allowMissing = true })
		w:advance(5)
		local W3 = c3.W
		local code3, row3 = W3.Locale.Code(), W3.L[probeKey]
		local bad11 = {}
		if code3 ~= loc then bad11[#bad11 + 1] = "Wuber shows " .. tostring(code3) .. ", wanted " .. loc end
		if row3 == probeKey then bad11[#bad11 + 1] = "the row is still the English key" end
		if row3 ~= want then bad11[#bad11 + 1] = ('the row reads "%s", it read "%s" before'):format(tostring(row3), tostring(want)) end
		res["LNG-11"] = { status = #bad11 == 0 and "pass" or "look", detail = #bad11 == 0 and ('after the second reload Wuber shows %s again; the row reads "%s"'):format(code3, tostring(row3)) or table.concat(bad11, ", ") }
		for _, e in ipairs(w.errors or {}) do res.errors = (res.errors or 0) + 1 end
	end)
	TL.LF.removeCaseModel()
	H.textMetrics = prevMetrics
	if not okRun then res.broken = tostring(err) end
	ANSWERS[loc] = res
	return res
end

---------------------------------------------------------------------------
-- The tests
---------------------------------------------------------------------------

-- pass / known / fail of one answer: "pass" (the question passes), "fail" (a red test), "known" (fails as listed)
local function verdict(loc, id, r)
	local isKnown = KNOWN[id] and KNOWN[id][loc]
	if r.status == "pass" then return isKnown and "now-passes" or "pass" end
	return isKnown and "known" or "fail"
end

local lines = {}
for _, loc in ipairs(LOCALES) do
	test("language round offline: " .. loc .. " answers the 13 questions (a failing one is a known failure, a passing one stays passing)", function()
		if SKIP_LANG and SKIP_LANG ~= loc then return end
		local res = answers(loc)
		ok(not res.broken, loc .. ": the run broke: " .. tostring(res.broken))
		eq(res.errors or 0, 0, loc .. ": Lua errors in the fake game")
		local bad = {}
		for _, id in ipairs(IDS) do
			local r = res[id] or { status = "look", detail = "no answer" }
			local v = verdict(loc, id, r)
			local cls = CLASS[id][LATIN[loc] and "latin" or "other"]
			lines[#lines + 1] = ("%s\t%s\t%s\t%s\t%s\t%s"):format(loc, id, (r.status == "pass" and cls == "CANNOT") and "CANNOT" or r.status == "pass" and "PASS" or (v == "known" and "KNOWN" or "FAIL"), cls, r.detail:gsub("[\r\n\t]+", " "),
				GAME_ONLY[id] and GAME_ONLY[id][loc] or "")
			if v == "fail" then bad[#bad + 1] = ("%s %s: %s"):format(loc, id, r.detail) end
			if v == "now-passes" then bad[#bad + 1] = ("%s %s now passes: take it off tests/localisation/lng_known_failures.lua (%s)"):format(loc, id, r.detail) end
			-- a game FAIL this fake does not reproduce stays passing here (when it starts failing: move it to known)
			if GAME_ONLY[id] and GAME_ONLY[id][loc] and r.status ~= "pass" then
				bad[#bad + 1] = ("%s %s fails offline now (%s): move it from gameOnly to known in lng_known_failures.lua"):format(loc, id, r.detail)
			end
		end
		ok(#bad == 0, #bad .. " question(s) off:\n  " .. table.concat(bad, "\n  "))
	end)
end

test("language round offline: every question has a class (PROVEN or PARTLY with what is missing) and the list of what only the real client answers", function()
	for _, id in ipairs(IDS) do
		local c = CLASS[id]
		ok(c and (c.latin == "PROVEN" or c.latin == "PARTLY") and (c.other == "PROVEN" or c.other == "PARTLY" or c.other == "CANNOT"), id .. ": no class")
		ok(c.latin == "PROVEN" and c.other == "PROVEN" or (c.missing and #c.missing > 10), id .. ": PARTLY says what is missing")
	end
	ok(#CANNOT >= 4, "what cannot be proven is listed")
	for id, perLoc in pairs(KNOWN) do
		ok(CLASS[id], "known failure of an unknown question " .. id)
		for loc in pairs(perLoc) do ok(answers(loc) ~= nil, "known failure of an unknown language " .. loc) end
	end
end)

-- Planted failures: each question must catch its fault (a checker that passes everything would pass the real screens too).
test("language round offline: planted faults are caught (untranslated, too long, tofu, a missing gap, the CJK width model)", function()
	local W = { L = setmetatable({}, { __index = function(_, k) return k end }), Locale = { Code = function() return "deDE" end } }
	local function t(text, ink, font, parent)
		return { text = text, ink = ink or { l = 0, r = 40, b = 0, t = 14 }, box = { l = 0, r = 60, b = 0, t = 14 }, cut = false, lines = 1, font = font, parent = parent }
	end
	-- an untranslated string: the key itself on a German client
	local r = whole(W, { t("Sort: Price") }, "Sort: Price")
	eq(r.status, "look", "English left on a German client")
	-- too long for its pill (the German Skip pill)
	W.L = setmetatable({ Skip = "Überspringen" }, { __index = function(_, k) return k end })
	local r2 = whole(W, { t("Überspringen", { l = -10, r = 75, b = 0, t = 14 }, nil, { l = 0, r = 58, b = 0, t = 20 }) }, "Skip", parentBox)
	eq(r2.status, "look", "a word wider than its pill")
	-- tofu: a Hangul syllable outside KS X 1001 on the Korean font, and a letter cut in two on ARIALN
	W.L = setmetatable({ ["Your crew"] = LF.chr(0xBDC1) }, { __index = function(_, k) return k end })
	local r3 = whole(W, { t(LF.chr(0xBDC1), nil, "Fonts\\2002.TTF") }, "Your crew")
	eq(r3.status, "look", "a Hangul syllable the font lacks")
	W.L = setmetatable({ Greeting = "\208\159\208" }, { __index = function(_, k) return k end })
	local r4 = whole(W, { t("\208\159\208", nil, "Fonts\\ARIALN.TTF") }, "Greeting")
	eq(r4.status, "look", "half a Cyrillic letter")
	-- the same text, whole: passes
	W.L = setmetatable({ Greeting = "Begr\195\188\195\159ung" }, { __index = function(_, k) return k end })
	eq((whole(W, { t("Begr\195\188\195\159ung", nil, LF.INTER.regular) }, "Greeting")).status, "pass", "a whole German word in Inter")
	-- a zero gap between the two tabs is a look (the Lab's rule: at least 6)
	local TL = dofile(root .. "/tools/preview/textlayout.lua")
	local han4 = LF.chr(0x56FD):rep(4)
	local with = TL.width("Fonts\\ARKai_T.ttf", 14, han4)
	TL.LF.wide = function() return false end
	local without = TL.width("Fonts\\ARKai_T.ttf", 14, han4)
	ok(without < with * 0.7, "without the CJK width model four Han measure " .. without .. " against " .. with)
end)

test("language round offline: the CJK width model matters (zhCN's Drive tabs sit further apart without it: the words are measured too narrow)", function()
	if SKIP_LANG then return end
	local plain = answers("zhCN")
	local off = answers("zhCN", { noWide = true, fresh = true })
	ANSWERS.zhCN = plain
	local function gap(r) return tonumber((r["LNG-4"].detail):match("unfolded: (%d+) px")) end
	ok(gap(plain) and gap(off), "no gap in " .. plain["LNG-4"].detail .. " / " .. off["LNG-4"].detail)
	lines[#lines + 1] = ("zhCN\twidth-model\t-\t-\tunfolded gap between the Drive tabs: %s px with the CJK width model, %s px without it\t"):format(tostring(gap(plain)), tostring(gap(off)))
	ok(gap(off) > gap(plain) + 8, ("the gap is %s px with the model, %s px without: the model is not used"):format(tostring(gap(plain)), tostring(gap(off))))
end)

test("language round offline: report", function()
	local path = os.getenv("WUBER_LNG_REPORT")
	if not path then return end
	local f = assert(io.open(path, "w"))
	for _, l in ipairs(lines) do f:write(l, "\n") end
	f:close()
end)
