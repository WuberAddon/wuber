-- Group M of the language fixes from the six in-game language rounds (deDE ruRU frFR ptBR esES esMX): the Messages
-- page (its list and its editor's Reset to default) and the setup wizard (its Skip pill and its close X), plus the
-- coach card's buttons. Each check runs on a client in the language that showed the fault, and on English, whose
-- layout must stay exactly as it was. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in loc (the real language pack, the saved test switch on), or English (nil)
local function client(w, name, class, loc)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return c
end

local LOCALES = { "deDE", "ruRU", "frFR", "esES", "esMX", "ptBR" }

-- a driver on the Messages page, folded (wide false) or unfolded
local function messagesPage(loc, wide)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.SelectTab("Drive")
	w:advance(1)
	W.Drive.SetMode("sell")
	w:advance(1)
	d.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
	w:advance(1)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = (W.Driver.ui.subs and W.Driver.ui.subs.messages) or W.UI.drive.screens.messages
	ok(s and s.rows, "the Messages screen")
	return w, d, s
end

---------------------------------------------------------------------------
-- 1. the Messages list: every row shows its whole title (ruRU showed only "·" on the rows with a when-text)
---------------------------------------------------------------------------

local function rowsProbe(loc, wide)
	local w, d, s = messagesPage(loc, wide)
	local out = {}
	for _, r in ipairs(s.rows) do
		local t = r.title
		out[#out + 1] = { kind = r.id, text = plain(t:GetText()), width = t:GetWidth(), cut = H.truncation(t),
			need = d.W.Theme.TextWidth(t), row = r }
	end
	T.clean(w)
	return out
end

test("locale rounds m: every Messages row shows its whole title, folded and unfolded, in six languages and English", function()
	local bad = {}
	for _, loc in ipairs({ false, "ruRU", "deDE", "frFR", "esES", "esMX", "ptBR" }) do
		for _, wide in ipairs({ false, true }) do
			for _, r in ipairs(rowsProbe(loc or nil, wide)) do
				local tag = ("%s %s %s"):format(loc or "enUS", wide and "unfolded" or "folded", r.kind)
				-- the fake measures a label in the client's own font by its bytes (H measureFS): a Cyrillic letter is two
				-- bytes, so it reads a Russian word about twice as wide as the game draws it; half its answer is the game's
				if r.cut and loc == "ruRU" and r.cut.need / 2 <= r.cut.room * math.max(1, tonumber(r.cut.max) or 1) then r.cut = nil end
				if r.text == "" then bad[#bad + 1] = tag .. ": no title"
				elseif r.cut then bad[#bad + 1] = ("%s: '%s' is cut (needs %s, room %s, stale %s, %s of %s lines)"):format(tag, r.text, tostring(r.cut.need), tostring(r.cut.room), tostring(r.cut.stale), tostring(r.cut.lines), tostring(r.cut.max))
				elseif r.width < 20 then bad[#bad + 1] = tag .. ": the title is " .. r.width .. " wide" end
			end
		end
	end
	eq(#bad, 0, "titles:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- 2. the editor's Reset to default: whole on its button, folded and unfolded (deDE, esES, esMX were cut folded)
---------------------------------------------------------------------------

local function resetProbe(loc, wide)
	local w, d, s = messagesPage(loc, wide)
	s.edit("greet")
	w:advance(1)
	local b = s.editor.reset
	local lab = b.label
	local out = { text = plain(lab:GetText()), cut = H.truncation(lab), cutGame = H.truncation(lab, true), w = b:GetWidth(), h = b:GetHeight(),
		px = lab.wuberPx, base = lab.wuberBase, wrapped = lab.wuberWrapped or false, shown = H.visible(b), room = H.textRoom(lab),
		need = d.W.Theme.MeasureText(lab:GetText(), lab.wuberBase, lab.wuberWeight) }
	T.clean(w)
	return out
end

test("locale rounds m: Reset to default holds its words on one line, folded and unfolded; English keeps its 150 px pill", function()
	local bad = {}
	for _, loc in ipairs({ false, "deDE", "esES", "esMX", "frFR", "ptBR", "ruRU" }) do
		for _, wide in ipairs({ false, true }) do
			local r = resetProbe(loc or nil, wide)
			local tag = ("%s %s"):format(loc or "enUS", wide and "unfolded" or "folded")
			if not r.shown then bad[#bad + 1] = tag .. ": the button is not shown" end
			if r.cut or r.cutGame then bad[#bad + 1] = tag .. ": '" .. r.text .. "' is cut" end
			-- one line with room to spare: the game drew the folded label wider than measured and cut it
			if r.need * 1.08 > (r.room or 0) then bad[#bad + 1] = ("%s: '%s' needs %d, its pill leaves %d"):format(tag, r.text, r.need, r.room or 0) end
			if r.px ~= r.base then bad[#bad + 1] = tag .. ": shrunk to " .. tostring(r.px) end
			if r.w > (wide and 324 or 340) then bad[#bad + 1] = tag .. ": wider than the editor (" .. r.w .. ")" end
			if not loc then
				ok(r.w >= 150, tag .. ": the pill's width, no less than before (3.0.0: as wide as Save)")
				eq(r.h, 34, tag .. ": the pill's height, as before")
			end
		end
	end
	eq(#bad, 0, "Reset to default:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- 3. the folded editor's header: a long message name takes two lines (ruRU and ptBR cut Welcome, please pay)
---------------------------------------------------------------------------

test("locale rounds m: the folded message editor's header shows the whole name; English keeps one line", function()
	local bad = {}
	for _, loc in ipairs({ false, "ruRU", "ptBR", "deDE", "frFR", "esES", "esMX" }) do
		local w, d, s = messagesPage(loc or nil, false)
		for _, kind in ipairs({ "greet", "price", "offer", "next", "pay", "thanks", "tip", "short", "busy", "refuse", "oops", "advert",
			"where", "getapp", "callsum", "raidsum", "raidclick" }) do
			s.edit(kind)
			w:advance(1)
			local t = s.title
			local tag = (loc or "enUS") .. " " .. kind
			local cut = H.truncation(t)
			if cut and loc == "ruRU" and cut.need / 2 <= cut.room * math.max(1, tonumber(cut.max) or 1) then cut = nil end
			if cut then bad[#bad + 1] = ("%s: '%s' is cut (needs %s, room %s)"):format(tag, plain(t:GetText()), tostring(cut.need), tostring(cut.room)) end
			if not loc then
				ok(d.W.Theme.TextWidth(t) <= t:GetWidth(), tag .. ": English titles keep one line, as before")
				ok(t:GetWidth() >= 196, tag .. ": the title's width, no less than before")
			end
		end
		s.list()
		w:advance(1)
		ok(not H.truncation(s.title), (loc or "enUS") .. ": back on the list, the header reads whole")
		T.clean(w)
	end
	eq(#bad, 0, "headers:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- 4. the console's Skip pill holds its word (deDE "Überspringen" ran past the pill to the card's edge). (2.9.1, the
-- compact card) Skip is at the status line's right end now, in the place of today's take: it ends at the line's edge
---------------------------------------------------------------------------

local function skipProbe(loc)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc)
	local W = d.W
	T.openDrive(d)
	w:advance(1)
	local v = W.Driver.ui.console
	ok(v and v.skip and v.status, "the console's status line and its Skip pill")
	local sk, lab = v.skip, v.skip.label
	local need = W.Theme.MeasureText(lab:GetText(), lab.wuberBase, lab.wuberWeight)
	local out = { text = plain(lab:GetText()), w = sk:GetWidth(), h = sk:GetHeight(), need = need, gameW = lab:GetStringWidth(),
		right = (v.status:GetRight() or 0) - (sk:GetRight() or 0), left = (sk:GetLeft() or 0) - (v.status:GetLeft() or 0) }
	T.clean(w)
	return out
end

test("locale rounds m: the console's Skip pill is as wide as its word and stays inside the status line; English keeps 58 px", function()
	local en = skipProbe(nil)
	eq(en.text, "Skip", "English: the word")
	eq(en.w, 58, "English: the pill's width, as before")
	eq(en.h, 26, "English: the pill's height, as before")
	ok(math.abs(en.right) < 1e-6, "English: it ends at the status line's right edge: " .. tostring(en.right))
	local bad = {}
	for _, loc in ipairs(LOCALES) do
		local r = skipProbe(loc)
		local need = (loc == "ruRU") and r.gameW or r.need -- no Inter in Russian: the game's width
		if r.w < need + 16 then bad[#bad + 1] = ("%s: '%s' needs %d, the pill is %d"):format(loc, r.text, need, r.w) end
		-- (text fit) give or take the float rounding of two edges taken apart
		if r.right < -1e-6 then bad[#bad + 1] = loc .. ": the pill reaches past the status line's right edge" end
		if r.left < -1e-6 then bad[#bad + 1] = loc .. ": the pill reaches past the status line's left edge" end
	end
	eq(#bad, 0, "Skip:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- 5. the setup's top (3.0.0: no steps, so no step dots: the portal, the clickers' dots under it, the headline): nothing under the window's x
--    (an edge of a dot peeked out beside it, in every language), nor on the title
---------------------------------------------------------------------------

local function overlaps(a, b)
	return a and b and a.l < b.l + b.w and a.l + a.w > b.l and a.b < b.b + b.h and a.b + a.h > b.b
end

local function dotsProbe(loc, step, wide)
	local w = T.newWorld()
	local d = client(w, "Vexy", "MAGE", loc)
	local W = d.W
	W.db.coach = true
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.SelectTab("Drive")
	w:advance(1)
	d.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
	w:advance(1)
	if step == 3 then W.Drive.SetOpt("chooseCaster", true) end -- ("Who summons?" is there only with it)
	W.UI.ShowDrive("wizard", step == 3 and 3 or nil)
	w:advance(2)
	local wz = W.Driver.ui.subs.wizard
	ok(wz and H.visible(wz.frame), "the setup shows")
	local ui = W.Mod("UI.Kit").ui
	eq(wz.step, step, "the page asked for")
	local out = { hits = {}, seen = 0 }
	local portal = wz.hero.portal
	for name, part in pairs({ portal = portal, dots = portal.dotRow, headline = wz.head }) do
		local dr = H.rect(part)
		ok(H.visible(part) and dr, name .. " shows")
		out.seen = out.seen + 1
		for what, b in pairs({ x = ui.close, cog = ui.gear, fold = ui.phone and ui.phone.fold, back = wz.back }) do
			if b and H.visible(b) and overlaps(dr, H.rect(b)) then out.hits[#out.hits + 1] = ("the %s under the %s"):format(name, what) end
		end
		-- (version 3: they stand under the title, clear of the font's whole box: the tail of a Russian letter reaches its foot)
		if H.visible(wz.title) and plain(wz.title:GetText()) ~= "" and overlaps(dr, H.rect(wz.title)) then out.hits[#out.hits + 1] = ("the %s over the title"):format(name) end
		local fr = H.rect(wz.frame)
		if dr.l < fr.l or dr.l + dr.w > fr.l + fr.w then out.hits[#out.hits + 1] = ("the %s outside the page"):format(name) end
	end
	T.clean(w)
	return out
end

test("locale rounds m: the setup's portal, its dots and its headline stay clear of the window's x and the title, folded and unfolded", function()
	local bad = {}
	for _, loc in ipairs({ false, "deDE", "ruRU", "frFR", "esES", "ptBR" }) do
		for _, step in ipairs({ 1, 3 }) do
			for _, wide in ipairs({ false, true }) do
				local r = dotsProbe(loc or nil, step, wide)
				eq(r.seen, 3, "looked at the portal, its dots and the headline")
				for _, h in ipairs(r.hits) do bad[#bad + 1] = ("%s step %d %s: %s"):format(loc or "enUS", step, wide and "unfolded" or "folded", h) end
			end
		end
	end
	eq(#bad, 0, "the setup's top:\n  " .. table.concat(bad, "\n  "))
end)

---------------------------------------------------------------------------
-- 6. the first-open guide's card: Skip tips and Next / Got it hold their words (deDE "Tipps üb...", frFR "Passer le...",
--    ruRU "Без подск...", esES "Omitir co...")
---------------------------------------------------------------------------

local function coachProbe(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(2.5)
	W.UI.ReplayCoach()
	w:advance(1)
	local b = W.UI.state.coach
	ok(b and b:IsShown(), "the coach card is up")
	local out = { pills = {} }
	for i = 1, #W.UI.COACH do
		W.UI.CoachStep(i)
		w:advance(0.5)
		if b:IsShown() then
			for _, name in ipairs({ "next", "skip" }) do
				local p = b[name]
				if not H.visible(p) then break end -- (nothing is left to skip on the last tip)
				local lab = p.label
				-- Russian has no Inter: the game's width, which the fake reads by bytes (two a Cyrillic letter), so half of it
				local need = (loc == "ruRU") and lab:GetStringWidth() / 2 or W.Theme.MeasureText(lab:GetText(), lab.wuberBase, lab.wuberWeight)
				local pr, br = H.rect(p), H.rect(b)
				out.pills[#out.pills + 1] = { tip = i, name = name, text = plain(lab:GetText()), w = p:GetWidth(), h = p:GetHeight(),
					room = H.textRoom(lab) or 0, need = need, cut = H.truncation(lab), px = lab.wuberPx, base = lab.wuberBase,
					inside = pr.l >= br.l and pr.l + pr.w <= br.l + br.w }
			end
			local sr, nr = H.rect(b.skip), H.rect(b.next)
			if H.visible(b.skip) and sr.l < nr.l + nr.w - 0.5 and nr.l < sr.l + sr.w - 0.5 and sr.b < nr.b + nr.h - 0.5 and nr.b < sr.b + sr.h - 0.5 then out.pills[#out.pills + 1] = { tip = i, name = "skip", overlap = true, text = "", w = 0, h = 0, room = 1, need = 0 } end
		end
	end
	T.clean(w)
	return out
end

test("locale rounds m: the guide card's Skip tips and Next hold their words in six languages; in English they keep their widths from tip to tip", function()
	local first = {}
	for _, p in ipairs(coachProbe(nil).pills) do
		if p.text ~= "Got it" then -- (3.0.0: the last tip has that one button)
			first[p.name] = first[p.name] or p
			eq(p.w, first[p.name].w, "English tip " .. p.tip .. ": the " .. p.name .. " pill's width, as on tip 1")
			eq(p.h, first[p.name].h, "English: the pill's height, as on tip 1")
		end
	end
	ok(first.skip and first.next, "both pills were read")
	local bad = {}
	for _, loc in ipairs(LOCALES) do
		for _, p in ipairs(coachProbe(loc).pills) do
			local tag = ("%s tip %d %s"):format(loc, p.tip, p.name)
			if p.overlap then bad[#bad + 1] = tag .. ": Skip tips runs under Next"
			else
				if p.cut and loc ~= "ruRU" then bad[#bad + 1] = tag .. ": '" .. p.text .. "' is cut" end
				if p.need * 1.08 > p.room then bad[#bad + 1] = ("%s: '%s' needs %d, its pill leaves %d"):format(tag, p.text, p.need, p.room) end
				if not p.inside then bad[#bad + 1] = tag .. ": the pill reaches past the card" end
			end
		end
	end
	eq(#bad, 0, "guide card:\n  " .. table.concat(bad, "\n  "))
end)
