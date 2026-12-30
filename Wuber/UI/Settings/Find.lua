-- Module: UI.Settings.Find
-- Purpose: The way into Settings: its first page (folded: a row for each section with what it is set to, and the most used
--   switches), the list of sections beside the rows (wide), the search with its matches, and the brief highlight of the row a match opens.
-- API: (none: Settings' own parts, on Mod)
-- Internals: Mod.Data, Mod.Acts, Mod.match, Mod.searchable, Mod.summary, Mod.build, Mod.buildList, Mod.place, Mod.paint, Mod.summaries,
--   Mod.flash, Mod.why, Mod.lit, L, QUICK
-- What a match is: every Settings row (UI.Settings.Rows' row() lists it in st.index: label, its
--   description and tooltip) plus its hidden search words (RowsMod.KEYWORDS[label]) and its
--   section's name; every typed word must be in one of them (label matches first, then top to
--   bottom). A row in a hidden part (Driving for a Mage) is never a match. The search box never
--   takes the keyboard by itself (no autofocus, no SetFocus): only the player's click does.
-- A question works too (Polestar 18): with two or more words typed, question and filler words ("how do I",
--   "turn off", "the", "?") are left out and the rest must match; one word is searched exactly as typed.
-- The home (design 2): T.RowGroup cards in a scroll (f.groups: the section rows; f.quick, the most used switches, each
--   the same setting as the switch on its page; this window, Help; Advanced mode last; Bug report over all of them: 3.0.0), then the
--   version line. A match's row is washed by the row itself (row:Wash: soft violet that fades away).
-- The matches (3.0.0): rows of one card with a thin line between them. A click opens the match that stood in the row when the
--   button went down; when the list changed meanwhile it does nothing.
-- Why it matched (2.3.2, I30): a match whose name doesn't hold every typed word gets a grey line
--   under its section, "matches: price" (the words that aren't in its name, fitted, never cut with
--   "..."), and its tooltip lights those words in gold.
-- Uses: UI.Settings.Rows, UI.Kit
-- Later: UI.Settings.Panel (SECTIONS, SectionShows, Acts: every click but a switch is an act of Panel)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/settings/find_test.lua
-- From: new in Wuber 2.3.0 round 9 (TEST-FINDINGS G1)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Find", { "UI.Settings.Rows", "UI.Kit" })
local RowsMod = W.Mod("UI.Settings.Rows")
local KitMod = W.Mod("UI.Kit")
local INNER = RowsMod.INNER
local N = RowsMod.N
local PAD = RowsMod.PAD
local S = RowsMod.S
local WIN_W = RowsMod.WIN_W
local call = RowsMod.call
local db = RowsMod.db
local safeScript = RowsMod.safeScript
local st = RowsMod.st
local T = W.Theme
local Try = T.Try
local UI = W.UI

-- fieldY, listY: the search box and what stands under it (the home, the wide list); resH: a match with one line of name and no "why"
local L = { fieldY = 104, fieldH = 32, listY = 152, resH = 56, most = 40, flash = 1.6, flashA = 0.18, between = 16, whyH = 16, whyPx = "caption",
	rowH = 44, rowGap = 4, linkGap = 16, cards = INNER, icon = 16 }
Mod.L = L
local ICONS = { riding = "ride", driving = "wheel", map = "pin", sound = "speaker", window = "phone_glyph", help = "question", bug = "bug" }
-- the switches on the home: { the setting, its icon, only in Advanced mode }
local QUICK = { { "advanced", "gear" }, { "autoAccept", "ride", true }, { "sound", "speaker" } }
Mod.QUICK = QUICK

-- the placeholder: the longest of these that fits the box on one line (never cut, never wrapped)
local HINTS = W.LWords(function() return { W.L["Ask or search: how do I mute sounds?"], W.L["Ask or search settings"], W.L["Search settings"] } end)
Mod.HINTS = HINTS

local function Panel() return W.Mod("UI.Settings.Panel") end
local function advanced() return type(W.Advanced) == "function" and W.Advanced() == true end
-- the window's size while none is chosen
local function windowScale()
	local win = UI.state and UI.state.win
	return win and N(win:GetScale()) or 1
end

-- on or off for one switch. on and off (optional) are that switch's own words (W.LC("auto-accept", "on")), so a
-- language can make them agree with the switch's name (French "activée", "activés"); where its file has none
-- (the English comes back), the plain "on" / "off"
local function onOff(v, on, off)
	local own = v and on or off
	if own and own ~= (v and "on" or "off") then return own end
	return v and W.L["on"] or W.L["off"]
end

-- where a row sits in the scroll content: y, page key, advLocked (nil: hidden for another reason, or not in the scroll)
local function rowInfo(rec)
	local f = rec.frame
	if not f then return nil end
	-- (3.0.0) a row of a page everybody has that waits for Advanced mode: it is hidden, and its card too where no other row is left
	local waits = f.waits == true and f.group ~= nil
	local g, pageFrame = waits and f.group:GetParent() or f, nil
	while g and g ~= st.content do
		local parent = g:GetParent()
		if parent and parent.isRoom then
			pageFrame = g
			break
		end
		if not g:IsShown() then return nil end
		g = parent
	end
	if not pageFrame or not pageFrame.page then return nil end
	local page = pageFrame.page
	local advLocked = waits
	if not pageFrame:IsShown() then
		if not pageFrame.adv then return nil end
		local pageShown = false
		for _, fr in ipairs(st.chain or {}) do
			if fr.page == page and not fr.adv and fr:IsShown() then
				pageShown = true
				break
			end
		end
		if not pageShown then return nil end
		advLocked = true
	end
	local par = f:GetParent()
	local _, _, _, _, oy = f:GetPoint(1)
	-- (design 2) a row sits in its group's card: the card's place in the page, then the row's place in the card
	if f.group and par == f.group then
		par = par:GetParent()
		oy = (N(oy) or 0) - (N(f.group.topY) or 0)
	end
	local base = (st.frameTop and st.frameTop[par]) or 0
	return (N(base) or 0) - (N(oy) or 0), page, advLocked
end

-- every row the search may find now, as plain facts: { label, desc, tip, find, key (its section), y (how far down), adv (locked until
-- Advanced mode is on), rec (its entry in st.index, for who opens it) }; Help's own: where (what the match says it is in), hidden (found by its
-- search words alone)
function Mod.searchable()
	local out = {}
	for _, rec in ipairs(st.index or {}) do
		local y, key, adv = rowInfo(rec)
		if key then
			out[#out + 1] = { label = S(rec.label) or "", desc = S(rec.desc) or "", tip = S(rec.tip) or "", find = S(rec.find) or "", key = key, y = y, adv = adv, rec = rec }
		end
	end
	-- answers that are no setting, found by their search words alone: they stand before the settings of the same words. A driver's price is
	-- changed on the Drive tab
	if Panel().SectionShows("driving") then out[#out + 1] = { label = W.L["Your price"], key = "price", y = -3, where = W.L["Drive"], hidden = true } end
	out[#out + 1] = { label = W.L["Pay when you land"], key = "help", y = -2, where = W.L["How Wuber works"], hidden = true }
	out[#out + 1] = { label = W.L["Bug report"], key = "bug", y = -1, where = Mod.summary("bug") }
	-- the home's row that opens Help, last, and by its search words alone: its name says "drivers" and would come with every such search
	out[#out + 1] = { label = W.L["Help: how Wuber finds drivers"], key = "help", y = math.huge, where = W.L["How Wuber works"], hidden = true }
	return out
end

-- [data]
local function badgeName()
	local ch = type(W.Char) == "function" and call(W.Char)
	local id = type(ch) == "table" and S(ch.badge) or nil
	if not id or id == "" then -- (r54 B) a founder with no pick shows the crown (no badge saved at all counts too)
		local mine = W.myKey
		if type(W.IsCreator) == "function" and mine and W.IsCreator(mine) == true then return W.L["Founder (automatic)"] end
		return W.L["none"]
	end
	for _, b in ipairs(type(W.BADGES) == "table" and W.BADGES or {}) do
		if type(b) == "table" and b.id == id then return S(b.name) and W.L[b.name] or id end
	end
	return id
end

local SUMMARY = {
	riding = function(d)
		if not advanced() then
			return W.Lf("Pop-ups %s · flight offers %s", onOff(d.onlyWhenOpened ~= true, W.LC("pop-ups", "on"), W.LC("pop-ups", "off")),
				onOff(d.birdTip ~= false and d.flightOffers ~= false, W.LC("flight offers", "on"), W.LC("flight offers", "off")))
		end
		return W.Lf("Auto-accept %s", onOff(d.autoAccept ~= false, W.LC("auto-accept", "on"), W.LC("auto-accept", "off")))
	end,
	driving = function(d)
		if not advanced() then return W.Lf("Advert %s", onOff(d.advertOnline ~= false, W.LC("advert", "on"), W.LC("advert", "off"))) end
		return W.Lf("Badge: %s · advert %s", badgeName(), onOff(d.advertOnline ~= false, W.LC("advert", "on"), W.LC("advert", "off")))
	end,
	map = function(d)
		return W.Lf("Map pins %s · minimap %s", onOff(d.mapPins ~= false, W.LC("map pins", "on"), W.LC("map pins", "off")),
			onOff(not d.minimapHidden, W.LC("minimap", "on"), W.LC("minimap", "off")))
	end,
	sound = function(d)
		local lvl = S(RowsMod.fxLevel()) or "full"
		local fx = lvl == "full" and W.L["full"] or lvl == "light" and W.L["calm"] or lvl == "off" and W.LC("effects level", "off") or lvl
		return W.Lf("Sound %s · effects %s · badges %s", onOff(d.sound ~= false), fx, onOff(d.plates ~= false, W.LC("badges", "on"), W.LC("badges", "off")))
	end,
	window = function(d)
		local pct = math.floor((N(d.scale) or windowScale()) * 100 + 0.5)
		if not advanced() then return d.winHeight == "tall" and W.Lf("Size %d%% · tall", pct) or W.Lf("Size %d%%", pct) end
		local narrow = type(d.fold) == "table" and d.fold.narrow == true
		return W.Lf("Size %d%% · wide pages %s", pct, narrow and W.LC("wide pages", "off") or W.L["auto"])
	end,
	help = function() return W.L["Why you might see few drivers"] end,
	bug = function() return W.L["A report to copy. Nothing is sent."] end,
}

-- the line under a section's name on the home (tests)
function Mod.summary(key)
	local fn = SUMMARY[key]
	if not fn then return "" end
	local ok, line = pcall(fn, db())
	return ok and S(line) or ""
end

-- words a question is wrapped in ("how do I turn off the sound?"): left out when other words are typed too
-- (the words of the language shown: this one key's translation is that language's list; built when first asked)
local FILLER, fillerCode = {}, nil
local function isFiller(w)
	if fillerCode ~= W.Locale.Code() then
		fillerCode, FILLER = W.Locale.Code(), {}
		for f in W.L["how do does did i me my we can could would should will to where is are was what whats which turn off on stop the a an it of for in get make why find change set"]:gmatch("%S+") do FILLER[f] = true end
	end
	return FILLER[w] == true
end

-- the typed words; with more than one word, the question's filler and "?" are dropped (never all of them,
-- and a one-word search is exactly as typed)
function Mod.searchWords(query)
	local words = {}
	for w in tostring(query or ""):lower():gmatch("%S+") do words[#words + 1] = w end
	if #words < 2 then return words end
	local keep = {}
	for _, w in ipairs(words) do
		local bare = w:gsub("^[%?!%.,:;]+", ""):gsub("[%?!%.,:;]+$", "")
		if bare ~= "" and not isFiller(bare) then keep[#keep + 1] = bare end
	end
	if #keep == 0 then return words end
	return keep
end

-- whether a word in text starts with w (a language that writes its words together: any place counts)
local function starts(text, w)
	if w:byte(1) >= 225 then return text:find(w, 1, true) ~= nil end
	local at = text:find(w, 1, true)
	while at do
		local before = at > 1 and text:sub(at - 1, at - 1) or " "
		if not before:find("%w") and before:byte() < 128 then return true end
		at = text:find(w, at + 1, true)
	end
	return false
end

-- the matches for what was typed: { rec, key, label, section, y, adv, tip, why (the typed words its name doesn't hold) }, label matches
-- first, words that start with what was typed before words that only hold it ("hat": Christmas hat, then chat). rows: Mod.searchable()'s list (none: as it is now)
function Mod.match(query, rows)
	local words = Mod.searchWords(query)
	if #words == 0 then return {} end
	local names, kw = {}, RowsMod.KEYWORDS or {}
	for _, s in ipairs(Panel().SECTIONS) do names[s[1]] = s[2] end
	local ranks = { {}, {}, {}, {} } -- its name starts with every word, some text of it does, its name holds them, the rest
	for i, r in ipairs(rows or Mod.searchable()) do
		local section = r.where or names[r.key] or r.key
		local label = r.label:lower()
		local hay = (r.hidden and S(kw[r.label]) or table.concat({ r.label, r.desc or "", r.tip or "", S(kw[r.label]) or "", r.find or "", section }, " ")):lower()
		local all, why, seen, inName, inText = true, {}, {}, true, true
		for _, w in ipairs(words) do
			if not hay:find(w, 1, true) then all = false break end
			inName, inText = inName and starts(label, w), inText and starts(hay, w)
			if not seen[w] and not label:find(w, 1, true) then why[#why + 1] = w end -- (I30)
			seen[w] = true
		end
		if all then
			local list = ranks[inName and 1 or inText and 2 or #why == 0 and 3 or 4]
			list[#list + 1] = { rec = r.rec, key = r.key, label = r.label, section = section, y = r.y, i = i, adv = r.adv, tip = r.tip or "", why = why }
		end
	end
	local function byY(a, b)
		if a.y ~= b.y then return a.y < b.y end
		return a.i < b.i
	end
	local out = {}
	for _, list in ipairs(ranks) do
		table.sort(list, byY)
		for _, m in ipairs(list) do out[#out + 1] = m end
	end
	return out
end

-- Mod.Data("home") -> { sections = { { id, title, tip, sub (what it is set to), icon, act, on (the one that is open), hidden } ... },
--   switches = { { id, icon, on, hidden } ... }, version, restart (W.RestartWords) }: the home, and the wide list (it shows the same sections; Help has a shorter name there)
-- Mod.Data({ find = words, rows = Mod.searchable() }) -> { rows = the matches as they are drawn, each { m, title, where, why } }
local function home()
	local out = { sections = {}, switches = {}, version = W.Lf("Wuber %s · /wuber opens this app", tostring(W.VERSION or "")),
		restart = W.RestartWords and W.RestartWords() or nil }
	local P = Panel()
	local function add(id, title, tip, act, short, shortTip)
		out.sections[#out.sections + 1] = { id = id, title = title, tip = tip, sub = Mod.summary(id), icon = ICONS[id] or "gear", act = act, short = short or title,
			shortTip = shortTip or tip, on = act == "open" and st.sec == id and st.view ~= "results", hidden = act == "open" and not P.SectionShows(id) }
	end
	add("bug", W.L["Bug report"], W.L["Opens a short report to copy. Nothing is sent."], "bug") -- (first of all: who looks for it has found it)
	for _, s in ipairs(P.SECTIONS) do add(s[1], s[2], s[3], "open") end
	local helpTip = W.L["How Wuber finds drivers: why you might see few or none, and what helps."]
	add("help", W.L["Help: how Wuber finds drivers"], W.L["Why you might see few or no drivers, and what helps."], "help",
		W.L["Help: finding drivers"], helpTip)
	for _, q in ipairs(QUICK) do
		local t = st.controls and st.controls[q[1]]
		out.switches[#out.switches + 1] = { id = q[1], icon = q[2], on = t ~= nil and t.get() and true or false, hidden = q[3] and not advanced() or false }
	end
	return out
end
function Mod.Data(arg)
	if type(arg) ~= "table" then return home() end
	local rows = {}
	for i, m in ipairs(Mod.match(arg.find, arg.rows)) do
		if i > L.most then break end
		rows[i] = { m = m, title = m.label, where = m.adv and W.Lf("%s · Advanced", m.section) or m.section, why = m.why }
	end
	return { rows = rows }
end

-- [acts]
Mod.Acts = {
	-- { id =, on = }: a switch of the home saves its page's own setting; every place that shows it follows
	switch = function(a)
		local t = st.controls and st.controls[a.id]
		if not (t and type(t.put) == "function") then return false, "gone" end
		t.put(a.on, t)
		UI.UpdateSettings()
		-- (rows come and go over it: the switch stays in view)
		if a.id == "advanced" and Mod.homeShows() then Mod.toAdvanced() end
		return true
	end,
}

-- [draw]
function Mod.homeShows() return st.find ~= nil and st.find.home:IsShown() end
-- the home, down at the "Advanced mode" switch -> its row
function Mod.toAdvanced()
	st.find.home:ScrollTo(math.huge, true)
	return st.find.advQuick
end

---------------------------------------------------------------------------
-- Building (once, from the panel's build)
---------------------------------------------------------------------------

local function showIf(fr, on)
	if on then fr:Show() else fr:Hide() end
end

-- a plain row of its own that lights under the mouse and when it is pressed
local function rowButton(parent, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.Rounded(b, T.ROW.clear, T.CORNER.radius, "BACKGROUND", 1, nil, "late")
	b.rest = T.ROW.clear
	b:SetScript("OnEnter", function(self) self.fill:SetColor("hover") end)
	b:SetScript("OnLeave", function(self) self.fill:SetColor(self.rest) end)
	T.Press(b, { fill = b.fill, pressed = "line", hover = "hover", rest = function(self) return self.rest end })
	return b
end

-- a section on the home: icon, name, what it is set to; a tap opens it
local function card(group, item)
	local b = group:Row({ title = item.title, icon = item.icon, right = "chevron", tip = { title = item.title, body = item.tip },
		onClick = function(self) UI.Act(Panel(), self.act, self.key) end })
	b.key, b.act, b.label, b.desc, b.chev = item.id, item.act, b.title, b.sub, b.chevron
	return b
end

-- one of the most used switches on the home: the SAME setting as the switch on its page (its title, its tooltip), so both places
-- stay in step
local function quick(group, item)
	local t = st.controls and st.controls[item.id]
	local src = t and t.row
	if not (src and type(t.get) == "function" and type(t.put) == "function") then return nil end
	local r = group:Row({ title = src.titleText, icon = item.icon, right = "switch", on = item.on,
		tip = { title = src.titleText, body = src.wuberTip and src.wuberTip.text },
		onChange = function(on) UI.Act(Mod, "switch", { id = item.id, on = on }) end })
	r.key, r.source = item.id, t
	return r
end

-- an update that waits for the next start of the game: one plain row over the settings on the home, and its words under the wide list. Made
-- only then
local function restartRow(f)
	local words = Mod.Data("home").restart
	if words and not f.restart then
		f.restart = T.RowGroup(f.home.content, INNER)
		f.restart:Row({ title = words, icon = "phone_glyph", tip = false })
	end
	if f.restart then showIf(f.restart, words ~= nil) end
	return words and f.restart or nil
end

-- a match: the setting's name and its section; a tap opens the section at it
local function item(f, i)
	local b = f.items[i]
	if b then return b end
	b = rowButton(f.sheet, L.cards, L.resH)
	b.label = T.Para(b, "body", "white", 100, "bold")
	b.where = T.Para(b, "caption", "muted", 100, "medium")
	b.where:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, 0)
	-- (I30) why it matched: the typed words that aren't in its name
	b.why = T.Text(b, L.whyPx, "muted", "LEFT", "regular")
	b.why:SetPoint("TOPLEFT", b.where, "BOTTOMLEFT", 0, -1)
	b.chev = T.Icon(b, "chevron", 12, "offText", "ARTWORK")
	b.chev:SetPoint("RIGHT", b, "RIGHT", -14, 0)
	b.line = T.Line(b, "hair", nil, "ARTWORK")
	b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", T.ROW.pad + 4, 0)
	b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	T.Tip(b, function(self) return self.m and self.m.label end, function(self)
		local m = self.m
		if not m then return nil end
		local where = m.adv and W.Lf("%s, Advanced", m.section) or m.section
		local text = W.Lf("In %s. %s", where, Mod.lit(m.tip, m.why))
		if #m.why > 0 then text = text .. "\n\n" .. W.Lf("Matches: %s", Mod.lit(table.concat(m.why, " "), m.why)) end
		return text
	end)
	b:HookScript("OnMouseDown", function(self) self.down = self.m end)
	safeScript(b, "OnClick", function(self)
		local down, m = self.down, self.m
		self.down = nil
		if m and (down == nil or down.key == m.key and down.label == m.label) then UI.Act(Panel(), "result", m) end
	end)
	f.items[i] = b
	return b
end

local function fitHint(box)
	local hint = box and box.hint
	if not hint then return end
	local w = N(box:GetWidth()) or INNER
	local room = w - 66 - 4 -- the typing room (32 left, 34 right) and a little spare
	local pick = HINTS[#HINTS]
	for _, text in ipairs(HINTS) do
		hint:SetText(text)
		-- (k4) at the font's own size and the game's 7% over its font table (a text already made smaller to fit does not count)
		local base = type(T.MeasureText) == "function" and hint.wuberBase and (N(T.MeasureText(text, hint.wuberBase, hint.wuberWeight)) or 0) or 0
		if math.max(T.TextWidth(hint, text), base) * 1.07 <= room then pick = text break end
	end
	-- none fits: the last one stays whole, a size smaller (T.Fit) or on two lines rather than cut
	if pick == HINTS[#HINTS] and not (hint.wuberBase and (N(T.MeasureText(pick, hint.wuberBase, hint.wuberWeight)) or 0) * 1.07 <= room) then
		hint.wuberRoom = room
		T.Lines(hint, 2) -- the box is tall enough for a second line
		Try(hint, "SetWordWrap", true)
	else
		hint.wuberRoom = nil
		if hint.wuberLines then hint.wuberLines = nil Try(hint, "SetWordWrap", false) end
	end
	hint:SetText(pick)
	box.hintText = pick
end
Mod.fitHint = fitHint

local function searchBox(p, f)
	local box = T.Field(p, INNER, L.fieldH, { placeholder = W.L["Search settings"], size = "sub", max = 40,
		get = function() return st.query or "" end,
		onChange = function(text) UI.Act(Panel(), "search", text) end })
	-- the magnifier left, the x right; the typing room between them
	local eb = box.edit
	eb:SetAutoFocus(false)
	eb:ClearAllPoints()
	eb:SetPoint("TOPLEFT", box, "TOPLEFT", 32, 0)
	eb:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -34, 0)
	fitHint(box)
	box.icon = T.Icon(box.inner, "search", 14, "muted", "ARTWORK")
	box.icon:SetPoint("LEFT", box, "LEFT", 12, 0)
	box.clear = T.RoundButton(box, "close", 22, "raised")
	box.clear:SetPoint("RIGHT", box, "RIGHT", -5, 0)
	box.clear:SetFrameLevel((N(box:GetFrameLevel()) or 0) + 5)
	safeScript(box.clear, "OnClick", function() UI.Act(Panel(), "search", "") end)
	T.Tip(box.clear, W.L["Clear"], W.L["Clears the search."])
	box.clear:Hide()
	-- Esc clears it (and lets go of the keyboard)
	safeScript(eb, "OnEscapePressed", function(self)
		box.focused = nil
		pcall(self.ClearFocus, self)
		Panel().search("")
		box:Sync()
	end)
	box:EnableMouse(true)
	T.Tip(box, W.L["Search settings"], W.L["Click and type a word (sound, invite, map, price) to find a setting. Esc or the x clears it."])
	T.Tip(eb, W.L["Search settings"], W.L["Click and type a word (sound, invite, map, price) to find a setting. Esc or the x clears it."])
	f.box = box
	-- (#203) the game leaves the keyboard in a box until Esc, whatever the player presses next, and then no key reaches the game
	-- (movement, bars, the big button's key). Let go when Settings shows or hides, on a tab switch, and on a press anywhere
	-- outside the box (its pill, its x, the box itself keep it: that is the player typing)
	local function release()
		if eb:HasFocus() then pcall(eb.ClearFocus, eb) box.focused = nil pcall(box.Sync, box) end
	end
	local function inBox(fr)
		local n = 0
		while type(fr) == "table" and n < 12 do
			if fr == box or fr == eb then return true end
			local okp, par = pcall(fr.GetParent, fr)
			if not okp then return false end
			fr, n = par, n + 1
		end
		return false
	end
	local function pressedInside()
		local foci
		if type(GetMouseFoci) == "function" then
			local okf, list = pcall(GetMouseFoci)
			if okf and type(list) == "table" then foci = list end
		elseif type(GetMouseFocus) == "function" then
			local okf, one = pcall(GetMouseFocus)
			if okf and one then foci = { one } end
		end
		for _, fr in ipairs(foci or {}) do
			if inBox(fr) then return true end
		end
		return false
	end
	p:HookScript("OnShow", release)
	p:HookScript("OnHide", release)
	local watch = CreateFrame("Frame", nil, p)
	pcall(watch.RegisterEvent, watch, "GLOBAL_MOUSE_DOWN")
	pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_DISABLED") -- (a fight: the keys are for moving and casting)
	watch:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" or eb:HasFocus() and not pressedInside() then release() end
	end)
	f.releaseKeys = release
end

-- made once at login (Window.lua), whether or not Settings is built yet: choosing a tab lets go of the search box's keyboard
local tabsHooked = false
function Mod.hookTabs()
	if tabsHooked then return end
	if type(hooksecurefunc) == "function" and type(W.UI) == "table" and type(W.UI.SelectTab) == "function" then
		tabsHooked = true
		pcall(hooksecurefunc, W.UI, "SelectTab", function()
			local f = st.find
			if f and f.releaseKeys then f.releaseKeys() end
		end)
	end
end

function Mod.build(p)
	local f = { items = {}, cards = {}, quick = {}, width = L.cards }
	st.find = f
	searchBox(p, f)
	local d = Mod.Data("home")
	-- the home: groups of rows; it scrolls when they are taller than the window
	local home = T.Scroll(p, { lift = 12 }) -- (it reaches down to the foot, as the pages of Settings do)
	home:SetSize(WIN_W, KitMod.BodyH() - L.listY)
	home:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -L.listY)
	f.home = home
	local inner = home.content
	f.top = T.RowGroup(inner, INNER) -- (Bug report)
	f.groups = { T.RowGroup(inner, INNER), T.RowGroup(inner, INNER), T.RowGroup(inner, INNER), T.RowGroup(inner, INNER) }
	for _, it in ipairs(d.switches) do
		local r = quick(f.groups[it.id == "advanced" and 4 or 2], it)
		if it.id == "advanced" then f.advQuick = r end
		f.quick[#f.quick + 1] = r
	end
	for _, it in ipairs(d.sections) do
		local own = it.act ~= "open" or it.id == "window"
		local b = card(it.id == "bug" and f.top or f.groups[own and 3 or 1], it)
		f.cards[#f.cards + 1] = b
		if it.act ~= "open" then f[it.id] = b end
	end
	f.ver = T.Text(inner, "caption", "muted", "CENTER", "regular")
	f.ver:SetWidth(INNER)
	f.ver:SetText(d.version)
	-- the matches: rows of one card, in a scroll with the shared soft edges; and the empty state
	f.results = T.Scroll(p)
	f.sheet = T.Card(f.results.content, L.cards, 10, { kind = "plain" })
	f.none = CreateFrame("Frame", nil, p)
	f.none.head = T.Text(f.none, "heading", "white", "CENTER", "bold")
	f.none.head:SetPoint("TOP", f.none, "TOP", 0, -56)
	f.none.head:SetWidth(INNER)
	T.Lines(f.none.head, 2)
	f.none.head:SetText(W.L["No settings match"])
	f.none.sub = T.Para(f.none, "sub", "muted", INNER, "regular")
	f.none.sub:SetJustifyH("CENTER")
	f.none.sub:SetPoint("TOP", f.none.head, "BOTTOM", 0, -6)
	f.none.sub:SetPara(W.L["Try another word, like sound, invite or map."])
	f.none.clear = T.Pill(f.none, W.L["Clear"], "dark", RowsMod.pillW(W.L["Clear"], 96, 36), 36)
	f.none.clear:SetPoint("TOP", f.none.sub, "BOTTOM", 0, -16)
	safeScript(f.none.clear, "OnClick", function() UI.Act(Panel(), "searchAway") end)
	T.Tip(f.none.clear, W.L["Clear"], W.L["Clears the search and shows every section again."])
	-- the highlight's fade (alpha only, never a scale)
	f.ticker = CreateFrame("Frame", nil, p)
	f.ticker:Hide()
	safeScript(f.ticker, "OnUpdate", function(self, elapsed)
		local fl = f.flashing
		if not fl or fl.row then self:Hide() return end
		fl.t = fl.t - (N(elapsed) or 0)
		if fl.t <= 0 then
			fl.tex:SetShown(false)
			f.flashing = nil
			self:Hide()
			return
		end
		fl.tex:SetAlpha(fl.t / L.flash) -- the wash keeps its colour's alpha; the region fades
	end)
	Mod.paint("")
	return f
end

-- The wide list of sections, left of the rows (made with the first unfold): an icon and a name; the open one lies on a soft violet
-- fill with a bar at its edge. Bug report over them and Help under them are links, never the open one.
function Mod.buildList(parent, w)
	local nav = CreateFrame("Frame", nil, parent)
	nav:SetAllPoints(parent)
	nav:Hide()
	nav.rows = {}
	for _, it in ipairs(Mod.Data("home").sections) do
		local link = it.act ~= "open"
		local b = rowButton(nav, w, L.rowH)
		b.key, b.act = it.id, it.act
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetColorTexture(T.RGB("accent"))
		b.bar:SetSize(3, L.rowH - 20)
		b.bar:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.bar:Hide()
		b.icon = T.Icon(b, it.icon, L.icon, link and "glow" or "muted", "ARTWORK")
		b.icon:SetPoint("LEFT", b, "LEFT", 16, 0)
		b.label = T.Para(b, "body", link and "glow" or "muted", w - 44 - 10, "medium")
		b.label:SetPoint("LEFT", b, "LEFT", 44, 0)
		b.label:SetPara(it.short)
		if b.label.paraLines == 1 then Try(b.label, "SetJustifyV", "MIDDLE") end
		b:SetHeight(math.max(L.rowH, b.label.paraH + 16))
		T.Tip(b, it.short, it.shortTip)
		b.tint = function() if not b.wuberOver then b.fill:SetColor(b.rest) end end
		safeScript(b, "OnClick", function(self) UI.Act(Panel(), link and self.act or "pick", self.key) end)
		if link then nav[it.id] = b else nav.rows[#nav.rows + 1] = b end
	end
	T.OnTheme(nav, function()
		for _, b in ipairs(nav.rows) do b.bar:SetColorTexture(T.RGB("accent")) end
		Mod.paintList()
	end)
	st.nav = nav
	return nav
end
-- how much lower the box and the list stand beside the rows: a hint of two lines over them
function Mod.low()
	local hint = st.wide and st.hint
	if not (hint and hint.wuberWrapped) then return 0 end
	return math.max(0, math.ceil((N(hint:GetHeight()) or 0) - T.DrawnSize("caption")))
end
function Mod.paintList()
	local nav = st.nav
	if not nav then return end
	local d = Mod.Data("home")
	local items, y, words = {}, L.listY + Mod.low(), d.restart
	local gap, linkGap = words and 0 or L.rowGap, words and L.rowGap or L.linkGap -- (closer together, so that the words have room under them)
	for _, it in ipairs(d.sections) do items[it.id] = it end
	local function stand(b)
		T.PlaceOnce(b, "TOPLEFT", nav, "TOPLEFT", PAD, -y)
		y = y + b:GetHeight() + gap
	end
	stand(nav.bug)
	y = y + linkGap - gap
	for _, b in ipairs(nav.rows) do
		local it = items[b.key]
		showIf(b, not it.hidden)
		if not it.hidden then stand(b) end
		showIf(b.bar, it.on)
		b.rest = it.on and { T.RGB("accent", T.ROW.wash) } or T.ROW.clear
		if T.Fades(b) then T.AfterFade(b, b.fill, b.tint) else b.tint() end -- (the game takes no new strength during a fade)
		b.label:SetTextColor(T.RGB(it.on and "white" or "muted"))
		b.icon:SetVertexColor(T.RGB(it.on and "accent" or "muted"))
	end
	y = y + linkGap - gap
	stand(nav.help)
	if words and not nav.restart then
		nav.restart = T.Para(nav, "caption", "white", N(nav.help:GetWidth()) or 100, "medium")
	end
	if nav.restart then
		showIf(nav.restart, words ~= nil)
		if words then
			nav.restart:SetPara(words)
			T.PlaceOnce(nav.restart, "TOPLEFT", nav, "TOPLEFT", PAD, -(y + L.rowGap))
		end
	end
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------

-- the home's lines and switches, from the saved values; true when a row came or went
function Mod.summaries()
	local f = st.find
	if not f then return end
	local d = Mod.Data("home")
	for i, it in ipairs(d.sections) do
		f.cards[i]:SetSub(it.sub)
		f.cards[i]:SetShown(not it.hidden)
	end
	local on = {}
	for _, it in ipairs(d.switches) do on[it.id] = it end
	for _, r in ipairs(f.quick) do
		local it = on[r.key]
		if r.switch.on ~= it.on then r.switch:SetOn(it.on) end
		r:SetShown(not it.hidden)
	end
end

-- what shows for the view ("home" | "results" | "section"), folded or unfolded. geo: the
-- panel's unfolded geometry (navW, paneX, paneW, clipTop, clipBottom).
function Mod.place(view, wide, geo)
	local f = st.find
	if not f then return end
	local p = st.panel
	local box = f.box
	T.PlaceOnce(box, "TOPLEFT", p, "TOPLEFT", PAD, -L.fieldY - Mod.low())
	local boxW = wide and (geo.navW - PAD) or INNER
	if box.fitW ~= boxW then
		box.fitW = boxW
		box:SetWidth(boxW)
		fitHint(box)
	end
	showIf(box, wide or view ~= "section")
	showIf(box.clear, (st.query or "") ~= "")
	local onHome = not wide and view == "home"
	showIf(f.home, onHome)
	if onHome then
		Mod.summaries()
		local y = 0
		local function stand(g)
			local h = g:Layout()
			showIf(g, h > 0)
			if h > 0 then
				T.PlaceOnce(g, "TOPLEFT", f.home.content, "TOPLEFT", PAD, -y)
				y = y + h + L.between
			end
		end
		stand(f.top)
		local restart = restartRow(f)
		if restart then stand(restart) end
		for _, g in ipairs(f.groups) do stand(g) end
		T.PlaceOnce(f.ver, "TOP", f.home.content, "TOPLEFT", WIN_W / 2, -y)
		f.home:SetHeight(KitMod.BodyH() - L.listY - geo.clipBottom)
		f.home:SetContentHeight(y + 16 + 8)
	end
	-- the matches: under the box folded, in the right pane unfolded
	local res, none = f.results, f.none
	local x, top, w = 0, L.listY - 4, WIN_W
	if wide then x, top, w = geo.paneX, geo.clipTop, geo.paneW end
	if f.width ~= w - PAD * 2 then
		f.width = w - PAD * 2
		Mod.paint(st.query)
	end
	for _, fr in ipairs({ res, none }) do
		T.PlaceOnce(fr, "TOPLEFT", p, "TOPLEFT", x, -top)
		fr:SetSize(w, KitMod.BodyH() - top - geo.clipBottom)
		fr:SetFrameLevel((N(p:GetFrameLevel()) or 0) + 12)
	end
	local searching = view == "results"
	showIf(res, searching and (f.count or 0) > 0)
	showIf(none, searching and (f.count or 0) == 0)
	if searching then
		res:SetContentHeight(f.contentH or 1)
	end
end

-- (I30) the grey "matches: price" line for a match's words (nil: its name holds them all). Fitted
-- to the row: words that don't fit are left off (never "..." from the game).
function Mod.why(words)
	if type(words) ~= "table" or #words == 0 then return nil end
	local room = (st.find and st.find.width or INNER) - 48
	local function fits(t) return (N(T.MeasureText(t, L.whyPx, "regular")) or 0) <= room end
	local list = {}
	for i = 1, #words do list[i] = words[i] end
	local text = W.Lf("matches: %s", table.concat(list, " "))
	while not fits(text) and #list > 1 do
		list[#list] = nil
		text = W.Lf("matches: %s", table.concat(list, " "))
	end
	-- one very long word: as much of it as fits
	while not fits(text) and #text > 10 do text = text:gsub("[^\128-\191][\128-\191]*$", "") end
	return text
end

-- (I30) text with the typed words lit in gold (any case; the text's own letters kept)
function Mod.lit(text, words)
	text = tostring(text or "")
	if type(words) ~= "table" or #words == 0 or text == "" then return text end
	local low, out, i = text:lower(), {}, 1
	local gold = T.Code("glow")
	while i <= #text do
		local hit
		for _, w in ipairs(words) do
			if #w > 0 and low:sub(i, i + #w - 1) == w and (not hit or #w > hit) then hit = #w end
		end
		if hit then
			out[#out + 1] = gold .. text:sub(i, i + hit - 1) .. "|r"
			i = i + hit
		else
			out[#out + 1] = text:sub(i, i)
			i = i + 1
		end
	end
	return table.concat(out)
end

-- fills the matches for what was typed
function Mod.paint(query)
	local f = st.find
	if not f then return end
	local rows = (query or "") ~= "" and Mod.Data({ find = query }).rows or {}
	local n, y, room = #rows, 0, f.width - 48
	f.list = {}
	for i, r in ipairs(rows) do
		local b = item(f, i)
		f.list[i], b.m = r.m, r.m
		b.label.paraW, b.where.paraW = room, room
		b.label:SetWidth(room)
		b.where:SetWidth(room)
		local words = b.label:SetPara(r.title) + 2 + b.where:SetPara(r.where)
		local why = Mod.why(r.why)
		b.why:SetWidth(room)
		b.why:SetText(why or "")
		showIf(b.why, why ~= nil)
		local h = math.max(L.resH, math.ceil(words + 14))
		T.PlaceOnce(b.label, "TOPLEFT", b, "TOPLEFT", T.ROW.pad + 4, -math.floor((h - words) / 2) - 4) -- (4: the box of a line has its spare room under the words)
		h = h + (why and L.whyH or 0)
		b:SetSize(f.width, h)
		T.PlaceOnce(b, "TOPLEFT", f.sheet, "TOPLEFT", 0, -y)
		showIf(b.line, i < n)
		b:Show()
		y = y + h
	end
	for i = n + 1, #f.items do
		f.items[i].m = nil
		f.items[i]:Hide()
	end
	f.count = n
	f.sheet:SetSize(f.width, math.max(1, y))
	local over = st.wide and 8 or 4 -- (where the first card of a page stands, or of the list it takes the place of)
	T.PlaceOnce(f.sheet, "TOPLEFT", f.results.content, "TOPLEFT", PAD, -over)
	f.contentH = y + over + 8
	f.results:ScrollTo(0, true)
	f.results:SetContentHeight(f.contentH)
end

-- a brief highlight on the row a match opened (a violet wash that fades out)
function Mod.flash(frame)
	local f = st.find
	if not (f and frame) then return end
	-- (design 2) a row of a group washes itself: soft violet (18%), held a moment, then it fades away
	if type(frame.Wash) == "function" then
		if f.flashing and f.flashing.frame ~= frame then
			if f.flashing.frame.Unwash then f.flashing.frame:Unwash() else f.flashing.tex:SetShown(false) end
		end
		frame:Wash()
		frame.wuberFlash = frame.wash.fill
		f.flashing = { tex = frame.wash.fill, frame = frame, row = true }
		return
	end
	frame.wuberFlash = frame.wuberFlash or T.Rounded(frame, { T.RGB("accent", L.flashA) }, 12, "BACKGROUND", 1)
	if f.flashing and f.flashing.tex ~= frame.wuberFlash then
		if f.flashing.row then f.flashing.frame:Unwash() else f.flashing.tex:SetShown(false) end
	end
	frame.wuberFlash:SetAlpha(1)
	frame.wuberFlash:SetShown(true)
	f.flashing = { tex = frame.wuberFlash, t = L.flash, frame = frame }
	f.ticker:Show()
end
-- [end]
