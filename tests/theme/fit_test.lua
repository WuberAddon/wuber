-- Tests of the kit's fit rule (Theme.Tokens T.Fit, T.Box, T.Reserve, T.FitReport, T.FIT; Theme.Widgets T.Pill):
-- a label bound to the box that holds it grows the box, then wraps, then takes one size smaller, then reports, and
-- in every language, English too (2.6.0, text fit group 6: words that fit keep the size given). Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a client showing a language (nil: English), and a host frame of the given width in the middle of the screen
local function client(locale)
	local w = T.newWorld()
	if locale then w:setLocale(locale) end
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = locale,
		languageOn = locale ~= nil, allowMissing = not T.HAVE_UI })
	T.settle(w)
	return w, c
end
local function host(c, width, height)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	f:SetSize(width, height or 120)
	return f
end
local function lines(fs) return H.textLines(fs) end
local function cut(fs) return fs:IsTruncated() == true end

test("Theme fit: a 90x28 pill with 'Tipps überspringen' grows and is whole in German; in English 'Skip tips' keeps 90 and long words grow", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local p = Th.Pill(host(c, 328), "Tipps überspringen", "dark", 90, 28)
	p:SetPoint("RIGHT", p:GetParent(), "RIGHT", -12, 0)
	w:advance(0.1) -- (sized once it is placed)
	ok(p:GetWidth() > 90, "German: the pill grew from 90: " .. tostring(p:GetWidth()))
	ok(not cut(p.label), "German: the words are whole")
	eq(p:GetHeight(), 28, "German: one line, the height it was given")
	T.clean(w)
	local w2, c2 = client(nil)
	local Th2 = c2.W.Theme
	local q = Th2.Pill(host(c2, 328), "Skip tips", "dark", 90, 28)
	q:SetPoint("RIGHT", q:GetParent(), "RIGHT", -12, 0)
	w2:advance(0.1)
	eq(q:GetWidth(), 90, "English: 90 as given")
	local r = Th2.Pill(host(c2, 328), "Tipps überspringen", "dark", 90, 28)
	r:SetPoint("RIGHT", r:GetParent(), "RIGHT", -12, 0)
	w2:advance(0.1)
	ok(r:GetWidth() > 90, "English client, long words: the same rule grows it (2.6.0): " .. tostring(r:GetWidth()))
	ok(not cut(r.label), "English client, long words: whole")
	T.clean(w2)
end)

test("Theme fit: a 150x34 pill with 'Auf Standard zurücksetzen' in a 328 host is one whole line in German", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local p = Th.Pill(host(c, 328), "Auf Standard zurücksetzen", "dark", 150, 34)
	p:SetPoint("BOTTOM", p:GetParent(), "BOTTOM", 0, 12)
	w:advance(0.1)
	eq(lines(p.label), 1, "one line, width " .. tostring(p:GetWidth()))
	ok(not cut(p.label), "whole")
	ok(p:GetWidth() <= 328 - 2 * Th.FIT.side, "within the host less its side padding: " .. tostring(p:GetWidth()))
	T.clean(w)
end)

test("Theme fit: at its largest size a tall box wraps to two lines and grows taller, and says so", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local p = Th.Pill(host(c, 328), "Tipps", "dark", 90, 28)
	p:SetPoint("LEFT", p:GetParent(), "LEFT", 12, 0)
	local grown
	Th.Box(p.label, p, { min = 90, max = 160, pad = 28, lines = 2, tall = true, onGrow = function(f) grown = f end })
	p:SetLabel("Tipps für Fahrer überspringen")
	eq(p:GetWidth(), 160, "as wide as its largest size")
	eq(lines(p.label), 2, "two lines")
	ok(not cut(p.label), "whole")
	ok(p:GetHeight() > 28, "taller than 28: " .. tostring(p:GetHeight()))
	eq(grown, p, "onGrow was called with the box")
	T.clean(w)
end)

test("Theme fit: words too long for two lines at the largest size give one T.FitReport() line and no Lua error", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local before = #Th.FitReport()
	local long = "Donaudampfschifffahrtsgesellschaftskapitänsmützenabzeichensammlung"
	local okMake, p = pcall(Th.Pill, host(c, 200), long, "dark", 90, 28)
	ok(okMake, "no Lua error: " .. tostring(p))
	p:SetPoint("CENTER", p:GetParent(), "CENTER", 0, 0)
	p:SetLabel(long)
	Th.Fit(p.label)
	local rep = Th.FitReport()
	eq(#rep, before + 1, "one line in the report")
	local last = rep[#rep]
	eq(last.text, long, "the line names the words")
	ok(tonumber(last.need) and tonumber(last.room) and last.need > last.room, "needed more than the room")
	ok(p:GetWidth() <= 200, "never wider than its host")
	T.clean(w)
end)

test("Theme fit: on a Russian client a pill of 34 high wraps where it never did", function()
	local w, c = client("ruRU")
	local Th = c.W.Theme
	eq(Th.poppins, false, "Russian: the client's own font")
	local p = Th.Pill(host(c, 328), "Сбросить настройки по умолчанию", "dark", 150, 34)
	p:SetPoint("CENTER", p:GetParent(), "CENTER", 0, 0)
	w:advance(0.1)
	eq(lines(p.label), 2, "two lines")
	ok(not cut(p.label), "whole")
	ok(p:GetWidth() >= 150 and p:GetWidth() <= 328 - 2 * Th.FIT.side, "between its minimum and its largest size: " .. tostring(p:GetWidth()))
	T.clean(w)
end)

test("Theme fit: a reserved pill takes the widest of its words once and keeps that size through SetLabel", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local p = Th.Pill(host(c, 328), "Werben", "dark", 90, 28)
	p:SetPoint("RIGHT", p:GetParent(), "RIGHT", -12, 0)
	local texts = { "Werben", "Im Kampf: später werben", "Kein Kanal" }
	Th.Reserve(p, texts)
	local wide, high = p:GetWidth(), p:GetHeight()
	ok(wide > 90, "sized for the widest words: " .. tostring(wide))
	for _, t in ipairs({ "Werben", "Im Kampf: später werben", "Kein Kanal", "Werben" }) do
		p:SetLabel(t)
		eq(p:GetWidth(), wide, "same width with '" .. t .. "'")
		eq(p:GetHeight(), high, "same height with '" .. t .. "'")
		ok(not cut(p.label), "'" .. t .. "' whole")
	end
	T.clean(w)
end)

test("Theme fit: a pill another one is placed off keeps its width, and a pill never grows past its parent's edge", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local hst = host(c, 328)
	local a = Th.Pill(hst, "Tipps überspringen", "dark", 90, 28)
	a:SetPoint("LEFT", hst, "LEFT", 16, 0)
	local b = Th.Pill(hst, "Tipps überspringen", "dark", 90, 28)
	b:SetPoint("LEFT", a, "RIGHT", 8, 0)
	local edge = Th.Pill(hst, "Tipps überspringen jetzt sofort", "dark", 90, 28)
	edge:SetPoint("RIGHT", hst, "RIGHT", -16, 30)
	w:advance(0.1)
	eq(a:GetWidth(), 90, "the first of a row keeps 90 (its neighbour is placed off it)")
	ok(b:GetWidth() > 90, "the last of the row grows: " .. tostring(b:GetWidth()))
	ok(b:GetRight() <= hst:GetRight() - Th.FIT.side + 0.5, "and stops at the host's edge less its padding")
	ok(edge:GetLeft() >= hst:GetLeft() + Th.FIT.side - 0.5, "a right-anchored pill grows left, no further than the edge")
	T.clean(w)
end)

test("Theme fit: in English words that fit keep every size (bound or wrapped), longer words take the same ladder; a reserved pill is sized too", function()
	local w, c = client(nil)
	local Th = c.W.Theme
	local hst = host(c, 200)
	local cases = { { "Skip tips", 90, 28 }, { "Reset to default", 150, 34 } }
	for _, cs in ipairs(cases) do
		local p = Th.Pill(hst, cs[1], "dark", cs[2], cs[3])
		p:SetPoint("CENTER", hst, "CENTER", 0, 0)
		eq(p:GetWidth(), cs[2], cs[1] .. ": width")
		eq(p:GetHeight(), cs[3], cs[1] .. ": height")
		-- the label: the same size and wrap a plain label of the same room gets (today's T.Fit)
		local ref = Th.Text(hst, cs[3] >= 36 and "body" or "sub", "white", "CENTER", "medium")
		if cs[3] >= 34 then ref.wuberLines = 2 end
		ref:SetWidth(cs[2] - cs[3])
		ref:SetText(cs[1])
		eq(p.label.wuberPx, ref.wuberPx, cs[1] .. ": label size as today")
		eq(p.label.wuberWrapped, ref.wuberWrapped, cs[1] .. ": wrap as today")
	end
	-- (2.6.0) longer words on an English client: the pill grows from its given width, as in any language
	local long = Th.Pill(hst, "Tipps überspringen", "dark", 90, 28)
	long:SetPoint("CENTER", hst, "CENTER", 0, 0)
	w:advance(0.1)
	ok(long:GetWidth() > 90, "English client, longer words: grown, " .. tostring(long:GetWidth()))
	ok(not cut(long.label), "English client, longer words: whole")
	local r = Th.Pill(hst, "Advertise", "dark", 90, 28)
	Th.Reserve(r, { "Advertise", "Share after combat, please wait", "No channel" })
	-- (2.6.0) a click-protected overlay lies on a reserved pill: sized for its widest word in English too, then locked
	local wide = r:GetWidth()
	ok(wide > 90, "reserved in English: wider for its widest word, " .. wide)
	ok(wide <= 200 - 2 * Th.FIT.side, "reserved in English: no wider than its host allows, " .. wide)
	r:SetLabel("Advertise")
	eq(r:GetWidth(), wide, "reserved in English: locked")
	local b = Th.Pill(hst, "Tips", "dark", 90, 28)
	b:SetPoint("BOTTOM", hst, "BOTTOM", 0, 8)
	Th.Box(b.label, b, { min = 90, max = 130, pad = 28, lines = 2, tall = true })
	b:SetLabel("Tipps für Fahrer jetzt überspringen")
	eq(b:GetWidth(), 130, "a tall box in English: as wide as its largest size")
	ok(b:GetHeight() > 28, "a tall box in English: taller for its second line, " .. tostring(b:GetHeight()))
	T.clean(w)
end)

test("Theme fit: an unplaced bound pill on a German client stops asking to be fitted, and fits once placed and given its text", function()
	local w, c = client("deDE")
	local Th = c.W.Theme
	local hst = host(c, 328)
	local asks, After = 0, c.W.After
	c.W.After = function(...) asks = asks + 1 return After(...) end
	local p = Th.Pill(hst, "", "dark", 100, 26)
	p:Hide()
	p:SetLabel("Tipps überspringen")
	for _ = 1, 120 do w:advance(0.05) end -- many frames, never placed
	ok(asks <= 5, "at most a few re-fit timers while unplaced (not one a frame): " .. tostring(asks))
	p:SetPoint("RIGHT", hst, "RIGHT", -12, 0)
	p:SetLabel("Tipps überspringen")
	w:advance(0.1)
	ok(p:GetWidth() > 100, "placed and given its text, it fits as before: " .. tostring(p:GetWidth()))
	ok(not cut(p.label), "whole")
	-- placed long after it stopped asking, and only shown (no new text): it is fitted when shown
	local q = Th.Pill(hst, "", "dark", 100, 26)
	q:Hide()
	q:SetLabel("Tipps überspringen")
	for _ = 1, 40 do w:advance(0.05) end
	q:SetPoint("LEFT", hst, "LEFT", 12, 0)
	q:Show()
	w:advance(0.1)
	ok(q:GetWidth() > 100, "placed late then shown: fitted without a new SetText: " .. tostring(q:GetWidth()))
	c.W.After = After
	T.clean(w)
end)

-- (2.6.0) T.Reserve in a fight: a click-protected pill built while the player is in combat (a page built lazily on its
-- first open mid-fight) cannot be sized then, and is held at its build width. Once the fight ends it is sized once for
-- all its words, as it would have been out of combat, so "Share after combat" is never cut, in any language. Never
-- resized during the fight itself.
do
	local LOCALES = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

	local function rcClient(locale)
		local w = T.newWorld()
		local other = locale ~= "enUS"
		if other then w:setLocale(locale) end
		local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = other and locale or nil,
			languageOn = other, allowMissing = not T.HAVE_UI })
		T.settle(w)
		return w, c
	end
	local function rcHost(c)
		local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		f:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
		f:SetSize(328, 120)
		return f
	end
	local function rcSharePill(c, hst)
		local p = c.W.Theme.Pill(hst, c.W.L["Share"], "violet", 92, 30)
		p:SetPoint("TOPRIGHT", hst, "TOPRIGHT", -20, -20)
		return p
	end

	for _, loc in ipairs(LOCALES) do
		test("reserve combat: " .. loc .. ": a share pill built in a fight holds its size then, and gets its full width once the fight ends", function()
			local w, c = rcClient(loc)
			local Th, L = c.W.Theme, c.W.L
			local words = { L["Share"], L["Share after combat"] }
			local hst = rcHost(c)
			-- the width the pill gets when it is built out of a fight
			local control = rcSharePill(c, hst)
			Th.Reserve(control, words)
			local full = control:GetWidth()
			control:SetLabel(L["Share after combat"])
			local fullPx = control.label.wuberPx
			control:Hide()
			-- the same pill, built in a fight
			w:enterCombat(c)
			local p = rcSharePill(c, hst)
			Th.Reserve(p, words)
			eq(p:GetWidth(), 92, "in the fight: its build width, never resized")
			p:SetLabel(L["Share after combat"])
			eq(p:GetWidth(), 92, "in the fight: SetLabel does not resize it")
			w:leaveCombat(c)
			w:advance(0.5)
			eq(p:GetWidth(), full, "after the fight: the width it would have had out of one")
			-- the next fight: the words change, the size does not, and the words are whole
			w:enterCombat(c)
			p:SetLabel(L["Share"])
			p:SetLabel(L["Share after combat"])
			eq(p:GetWidth(), full, "the next fight: the same width")
			ok(p.label:IsTruncated() ~= true, "the next fight: '" .. L["Share after combat"] .. "' is whole")
			eq(p.label.wuberPx, fullPx, "the next fight: the size it has out of one (not shrunk)")
			w:leaveCombat(c)
			T.clean(w)
		end)
	end

	test("reserve combat: a pill reserved in a fight is sized once, at the fight's end; a later fight's end changes nothing", function()
		local w, c = rcClient("enUS")
		local Th, L = c.W.Theme, c.W.L
		local hst = rcHost(c)
		w:enterCombat(c)
		local p = rcSharePill(c, hst)
		Th.Reserve(p, { L["Share"], L["Share after combat"] })
		w:leaveCombat(c)
		local wide = p:GetWidth()
		ok(wide > 92, "sized at the end of the fight: " .. tostring(wide))
		-- once sized, a later fight's end changes nothing
		w:enterCombat(c)
		w:leaveCombat(c)
		eq(p:GetWidth(), wide, "a second fight's end: the same width")
		T.clean(w)
	end)
end
