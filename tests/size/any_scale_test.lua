-- (2.9.0) Layout at every size a player can pick: the size card's Small 0.8 / Medium 1.0 / Large 1.25, the Window size
-- slider from 0.6 to 1.6, and a size changed while the window is up. The whole sweep is the layout check's
-- (tools/layout-check.lua --sizes); these are the proofs of the faults that sweep found, each failing before its fix.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "any size"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the slider's two ends, the size card's Small, Medium and Large (the layout check's --sizes walks every screen at seven sizes)
local SIZES = { 0.6, 0.8, 1.0, 1.25, 1.6 }
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- the layout check's text model (tests/layout/run.lua): the shipped fonts' real widths, every letter on whole screen
-- pixels at the label's effective scale. px = screen pixels per UI unit (1080 / 1082 at 1920x1080, UI scale 0.71).
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local function pixels(px, loc)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX = px
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = 1
	if loc then TL.LF.installCaseModel() end
	return function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end

-- a client on a 1920x1080 screen at the game's UI scale 0.71 (1082 units high: every size up to 1.6 fits), in loc (nil:
-- English), with the window size saved (nil: none saved, the default)
local function client(w, name, class, loc, scale, more)
	local saved = { coach = true, sizeAsked = true, tipsOn = false, scale = scale, scaleV = 2 }
	for k, v in pairs(more or {}) do saved[k] = v end
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI,
		saved = { Wuber = saved }, screenW = 1920 / 1080 * 1082, screenH = 1082, physW = 1920, physH = 1080 }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		saved.languageTest = true
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	return c
end

-- a frame's or label's box in screen pixels (H.rect) as left, right, bottom, top
local function box(o)
	local r = H.rect(o)
	return r and { l = r.l, r = r.l + r.w, b = r.b, t = r.b + r.h } or nil
end
local function apart(a, b) return not (a and b) or a.r <= b.l + 0.01 or b.r <= a.l + 0.01 or a.t <= b.b + 0.01 or b.t <= a.b + 0.01 end

---------------------------------------------------------------------------
-- 1. the driver setup page: its title ends before the step dots, and the dots stand clear of the window's buttons, at
--    every size, in every language, folded and unfolded ("Configurar la conducción" ran under the first dot)
---------------------------------------------------------------------------

local function setupProbeOn(w, d, scale, step, wide)
	local W = d.W
	W.db.scale = scale
	W.Fire("SETTINGS", "scale")
	d.wide = wide
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
	W.UI.ShowDrive("wizard", step == 3 and 3 or nil)
	w:advance(1)
	local wz = W.Driver.ui.subs.wizard
	ok(wz and H.visible(wz.frame), "the setup shows")
	local ui = W.Mod("UI.Kit").ui
	local out = { hits = {}, text = plain(wz.title:GetText()), winScale = d.env.WuberFrame:GetScale() }
	local title = box(wz.title)
	-- the words' own box: the title's left edge and the width the game draws them at (in the label's units, so times its
	-- effective scale for screen pixels); two lines: the label's own width
	local e = wz.title:GetEffectiveScale()
	local drawn = math.max(W.Theme.MeasureText(wz.title:GetText(), wz.title.wuberPx or 17, wz.title.wuberWeight), wz.title:GetStringWidth() or 0)
	if wz.title.wuberWrapped then drawn = wz.title:GetWidth() end
	local words = { l = title.l, r = title.l + math.min(drawn, wz.title:GetWidth() + 0.01) * e, b = title.b, t = title.t }
	-- cut: the layout check's own rule (tests/layout/engine.lua): the game says the string is cut short, or it was laid out
	-- before its font loaded
	local okT, isT = pcall(wz.title.IsTruncated, wz.title)
	local tr = H.truncation(wz.title)
	if (tr and tr.stale) or (okT and isT and not rawget(wz.title, "wuberEllipsis")) then out.hits[#out.hits + 1] = "the title is cut" end
	-- (3.0.0: one page, so no step dots: what stands beside the title is the way back and the window's own buttons)
	local frame, beside = box(wz.frame), 0
	for name, b in pairs({ x = ui.close, cog = ui.gear, fold = ui.phone and ui.phone.fold, back = wz.back }) do
		if b and H.visible(b) then
			beside = beside + 1
			local r = box(b)
			if not apart(r, words) then out.hits[#out.hits + 1] = ("the title is under the %s (the words %.1f to %.1f, the button %.1f to %.1f)"):format(name, words.l, words.r, r.l, r.r) end
		end
	end
	ok(beside >= 2, "control: buttons stand beside the title")
	if words.l < frame.l or words.r > frame.r then out.hits[#out.hits + 1] = "the title is outside the page" end
	return out
end

for _, loc in ipairs({ false, "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("any size: the titles of the setup and of Who summons? end before the buttons beside them at every window size, folded and unfolded: " .. (loc or "enUS"), function()
		local undo = pixels(1080 / 1082, loc or nil)
		local bad = {}
		local okRun, err = pcall(function()
			-- Share one world and client per locale across all (scale, wide) combinations (8x fewer world setups).
			local w = T.newWorld()
			local d = client(w, "Vexy", "WARLOCK", loc or nil, SIZES[1])
			d.W.Drive.SetOpt("chooseCaster", true)
			d.W.UI.Toggle(true)
			w:advance(3)
			d.W.UI.SelectTab("Drive")
			w:advance(1)
			for _, scale in ipairs(SIZES) do
				-- (unfolded at the two ends and at the default: the dots stand 16 from the pane's edge there, at every size alike)
				for _, wide in ipairs((scale == 0.6 or scale == 1.0 or scale == 1.6) and { false, true } or { false }) do
					for _, step in ipairs({ 1, 3 }) do
						local r = setupProbeOn(w, d, scale, step, wide)
						ok(math.abs(r.winScale - scale) < 0.001, "the window is drawn at " .. scale .. ": " .. tostring(r.winScale))
						ok(r.text ~= "", "control: page " .. step .. " has a title")
						for _, h in ipairs(r.hits) do bad[#bad + 1] = ("%s at %s: '%s': %s"):format(wide and "unfolded" or "folded", scale, r.text, h) end
					end
				end
			end
			T.clean(w)
		end)
		undo()
		if not okRun then error(err, 0) end
		eq(#bad, 0, "setup page:\n  " .. table.concat(bad, "\n  "))
	end)
end

---------------------------------------------------------------------------
-- 2. words are measured at the size they are drawn at, and fitted again when that size changes.
--    The game draws a label at a whole number of screen pixels: an 11 caption at a 0.6 window is 6.6 pixels high and is
--    drawn at 7, with every letter on whole pixels, so its words are 11 to 16 per cent wider (in the label's own units)
--    than the width table says; a 17 heading at 0.8 is 13.6 and is drawn at 14, 5 per cent wider.
---------------------------------------------------------------------------

local WORDS = { "Open · waiting for riders", "Last ride: 2 riders to go", "3g 80s", "today (16)", "Summon the next rider", "Price and place" }

-- a rider's window at `scale`, and a label of the kit's own in it (bold, at the size named)
local function labelAt(scale, size)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", nil, scale)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	local win = r.env.WuberFrame
	ok(math.abs(win:GetScale() - scale) < 0.001, "the window is drawn at " .. scale)
	local fs = W.Theme.Text(win, size, "white", "LEFT", "bold")
	fs:SetPoint("TOPLEFT", win, "TOPLEFT", 20, -80)
	w:advance(0.5) -- (the game answers with another font's widths for a moment after a string first gets its font)
	return w, r, fs
end

test("any size: T.FitWidth is the game's width at the window's own size, not the screen's (a caption at 0.6 draws a tenth wider)", function()
	local undo = pixels(1080 / 1082)
	local okRun, err = pcall(function()
		local wider = 0
		local w, r, fs = labelAt(0.6, "caption")
		local Th = r.W.Theme
		for i, scale in ipairs({ 0.6, 0.8, 1.0, 1.25 }) do
			if i > 1 then
				r.W.db.scale = scale
				r.W.Fire("SETTINGS", "scale")
				w:advance(0.5)
				ok(math.abs(r.env.WuberFrame:GetScale() - scale) < 0.001, "the window is drawn at " .. scale)
			end
			for _, words in ipairs(WORDS) do
				fs:SetWidth(400)
				fs:SetText(words)
				local game = fs:GetStringWidth()
				ok(game > 0, "the game measures '" .. words .. "'")
				-- for the label itself, for words measured before any label has them (`at`: a frame of the window), and for words
				-- measured with no frame named at all (the phone's window is the size they are for)
				for how, got in pairs({ label = Th.FitWidth(fs, words), at = Th.FitWidth(nil, words, "caption", "bold", r.env.WuberFrame), window = Th.FitWidth(nil, words, "caption", "bold") }) do
					ok(got >= game - 0.01, ("at %s the width given for '%s' (%s) holds what the game draws there: %.2f of %.2f"):format(scale, words, how, got, game))
				end
				ok(Th.GameWidth(fs, words) >= game - 0.01, "T.GameWidth says what the game draws at " .. scale .. ": '" .. words .. "'")
				-- (the old answer: the wider of the screen-scale probe and the table, with the kit's margin)
				if scale == 0.6 and game > Th.MeasureText(words, "caption", "bold") * Th.FIT.margin * 1.03 then wider = wider + 1 end
			end
		end
		T.clean(w)
		ok(wider > 0, "at 0.6 some of the words draw wider than the width table with the kit's margin says (the case the fix is for)")
	end)
	undo()
	if not okRun then error(err, 0) end
end)

-- the first of WORDS (as a heading) that the game draws wider (in the label's units) at `to` than at `from`, with the room
-- that holds it at `from` (by the table and by the game) and not at `to`
local tightCache = {}
local function tightWords(from, to)
	local k = from .. "->" .. to
	if tightCache[k] then return tightCache[k] end
	local w, r, fs = labelAt(from, "heading")
	local rooms = {}
	for i, words in ipairs(WORDS) do
		fs:SetWidth(400) fs:SetText(words)
		local wa = fs:GetStringWidth()
		rooms[i] = math.ceil(math.max(wa, r.W.Theme.MeasureText(words, "heading", "bold"))) + 0.5
	end
	r.W.db.scale = to
	r.W.Fire("SETTINGS", "scale")
	w:advance(0.5)
	local found
	for i, words in ipairs(WORDS) do
		fs:SetWidth(400) fs:SetText(words)
		local wb = fs:GetStringWidth()
		if not found and wb > rooms[i] + 1 then found = { words = words, room = rooms[i], there = wb } end
	end
	T.clean(w)
	tightCache[k] = found
	return found
end

for _, case in ipairs({ { 1.0, 0.8, "Small picked in the size card", "small" }, { 1.25, 0.8, "Large, then the slider" } }) do
	test(("any size: a label that fits at %s is fitted again when the window goes to %s (%s): not cut"):format(case[1], case[2], case[3]), function()
		local undo = pixels(1080 / 1082)
		local okRun, err = pcall(function()
			local tight = tightWords(case[1], case[2])
			ok(tight, "words the game draws wider at " .. case[2] .. " than at " .. case[1])
			local w, r, fs = labelAt(case[1], "heading")
			local W = r.W
			fs:SetWidth(tight.room)
			fs:SetText(tight.words)
			eq(fs.wuberPx, fs.wuberBase, "at " .. case[1] .. " the words fit their room at full size")
			ok(not fs:IsTruncated(), "and the game shows them whole")
			if case[4] then
				ok(W.UI.SetSize(case[4]), "the size card's pick") -- (UI.Coach's choice calls this)
			else
				W.db.scale = case[2] -- the Window size slider, as Settings moves it
				W.Fire("SETTINGS", "scale")
			end
			w:advance(1)
			ok(math.abs(r.env.WuberFrame:GetScale() - case[2]) < 0.001, "the window is drawn at " .. case[2])
			ok(not fs:IsTruncated(), ("'%s' is whole at %s (room %s, the game needs %.1f at full size): fitted again, size %s of %s"):format(tight.words, case[2], tight.room, tight.there, tostring(fs.wuberPx), tostring(fs.wuberBase)))
			ok(fs.wuberPx < fs.wuberBase, "by a smaller size, as a label fitted at that size from the start")
			-- and back: the room holds the words at full size again
			W.db.scale = case[1]
			W.Fire("SETTINGS", "scale")
			w:advance(1)
			eq(fs.wuberPx, fs.wuberBase, "back at " .. case[1] .. " the words are at full size again")
			T.clean(w)
		end)
		undo()
		if not okRun then error(err, 0) end
	end)
end

test("any size: the game's own UI scale changing fits every label again (UI_SCALE_CHANGED), once for a run of events", function()
	local undo = pixels(1080 / 1082)
	local okRun, err = pcall(function()
		local tight = tightWords(1.0, 0.8)
		ok(tight, "words the game draws wider at 0.8 than at 1")
		local w, r, fs = labelAt(1.0, "heading")
		local W = r.W
		fs:SetWidth(tight.room)
		fs:SetText(tight.words)
		ok(not fs:IsTruncated(), "whole at the game's UI scale as it was")
		local fired = 0
		W.Listen("TEXT_SCALE", function() fired = fired + 1 end)
		-- the player drags the game's UI scale down: everything is drawn at 0.8 of what it was (the window keeps its own 1.0)
		r.env.UIParent:SetScale(0.8)
		for _ = 1, 5 do r:fire("UI_SCALE_CHANGED") end
		w:advance(1)
		ok(fired >= 1, "the pages were told to measure again")
		ok(fired <= 2, "once for the run of events (the window's own fit may add one): " .. fired)
		ok(not fs:IsTruncated(), "'" .. tight.words .. "' is whole at the new UI scale: size " .. tostring(fs.wuberPx) .. " of " .. tostring(fs.wuberBase))
		T.clean(w)
	end)
	undo()
	if not okRun then error(err, 0) end
end)

---------------------------------------------------------------------------
-- 3. the layout check's own shots at the sizes and in the languages where the size sweep found a fault (tools/layout-check.lua
--    --sizes, and --sizes --languages-only). Each names the fault; the shot must not show it again.
---------------------------------------------------------------------------

-- the layout check's hits on these screens: a client in `locale` (nil: English) with the window at `scale`; stretch: the
-- languages pass's margin in per cent (the words that much wider), as the gate's own run of that language; drive: the
-- driving window's own size (1.25: Large)
local function shoot(locale, scale, screens, stretch, drive)
	local keep = { H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD }
	local lab, untag = H.ADDONS.WuberLab, nil
	H.ADDONS.WuberLab = H.root .. "/lab/WuberLab" -- (as tools/layout-check.lua sets it: the tour takes the shots)
	local good, res = pcall(function()
		local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
		local tag = E.tag
		E.tag = function(...) untag = tag(...) return untag end
		local Run = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
		-- 1920x1080 at the game's UI scale 0.71, as the sweep: every size fits the screen there
		return Run.config({ w = 1920, h = 1080, ui = 0.71, scale = scale, drive = drive }, { screens = screens, scenes = false, locale = locale, stretch = stretch, sizeLang = locale ~= nil and not stretch })
	end)
	H.ADDONS.WuberLab = lab
	if type(untag) == "function" then untag() end
	H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD = keep[1], keep[2], keep[3] -- (the layout run turns its own measure on)
	if not good then error(res, 0) end
	eq(table.concat(res.broken, " | "), "", "every shot was taken")
	eq(table.concat(res.errors, " | "), "", "no Lua error")
	ok(res.shots >= 1, "the screen was shot")
	return res
end

-- the hits of these kinds on a label whose name has `label` (a Lua pattern on "File.lua:123(Tokens.lua) name"), one line
-- each; seen: how many labels of that name the shots showed at all (0: the pattern or the screen is wrong, the test proves nothing)
local function faults(res, kinds, label)
	local bad = {}
	for _, h in ipairs(res.hits) do
		if not h.allowed and kinds[h.kind] and tostring(h.what):find(label) then
			bad[#bad + 1] = h.shot .. " " .. h.kind .. ": " .. tostring(h.what) .. " " .. tostring(h.detail)
		end
	end
	return table.concat(bad, "\n  ")
end

test("any size: at the smallest window size the console's status strip shows its words whole (English: gold, today's rides, Last ride)", function()
	local res = shoot(nil, 0.6, { "console_open", "console_last_ride", "customers_mail" })
	eq(faults(res, { cut = true, overlap = true }, "Build%.lua:%d+"), "", "the strip's words at 0.6")
	eq(faults(res, { cut = true, overlap = true }, "State%.lua:%d+"), "", "the strip's words at 0.6 (UI/Driver/State.lua draws the strip since 3.0)")
	eq(faults(res, { cut = true }, "Customers%.lua:%d+"), "", "a customer's line at 0.6")
end)

test("any size: the crew page's long lines are whole and clear of their button in Portuguese at the slider's two ends", function()
	-- 0.6: "You need two others in your group..." was cut (three lines in a box two and a half lines high);
	-- 1.6: "No answer: ..." took a second line the row was not sized for, and stood on Add anyway under it
	for _, scale in ipairs({ 0.6, 1.6 }) do
		local res = shoot("ptBR", scale, { "crew_noanswer_long" })
		eq(faults(res, { cut = true, under = true, overlap = true }, "Wizard%.lua:%d+%(.-%) sub "), "", "the crew rows' lines at " .. scale)
	end
end)

test("any size: the long 'You need two others' line is whole in French and Russian with the languages pass's margin (three lines)", function()
	for _, case in ipairs({ { "frFR", 8 }, { "ruRU", 15 } }) do
		local res = shoot(case[1], 1.0, { "crew_noanswer_long" }, case[2])
		eq(faults(res, { cut = true }, "Wizard%.lua:%d+%(.-%) sub "), "", case[1] .. ": the line is not cut")
	end
end)

-- (2.9.15, 3.0.0) "No answer? Press Add anyway.": in the setup, on the Crew page, and on the row of a member with Remove beside it
test("any size: a clicker who does not answer: the whole line in every language, with the languages pass's margin", function()
	local start = { enUS = "No answer", deDE = "Keine Antwort", frFR = "Pas de r", esES = "Sin respuesta", esMX = "Sin respuesta", ptBR = "Sem resposta",
		ruRU = "Нет ответа", koKR = "응답이 없나요", zhCN = "没有回应", zhTW = "沒有回應" }
	for _, case in ipairs({ { "enUS" }, { "deDE", 8 }, { "frFR", 8 }, { "esES", 8 }, { "esMX", 8 }, { "ptBR", 8 }, { "ruRU", 15 }, { "koKR", 15 }, { "zhCN", 15 }, { "zhTW", 15 } }) do
		local res = shoot(case[1] ~= "enUS" and case[1] or nil, 1.0, { "crew_noanswer_long", "wizard_noanswer_long", "crew_silent" }, case[2])
		local bad = {}
		for _, h in ipairs(res.hits) do
			-- (a row at the lower edge of the scrolled page is whole once scrolled)
			local edge = h.kind == "clipped" and tostring(h.detail):find("scroll (bottom", 1, true)
			if not edge and tostring(h.what):find(start[case[1]], 1, true) then bad[#bad + 1] = h.shot .. " " .. h.kind .. ": " .. tostring(h.what) .. " " .. tostring(h.detail) end
		end
		eq(table.concat(bad, "\n  "), "", case[1])
	end
end)

test("any size: today's takings in Korean and Chinese: the line under the gold figure starts under it at the large sizes", function()
	for _, case in ipairs({ { "koKR", 1.15 }, { "zhCN", 1.3 }, { "zhTW", 1.6 } }) do
		local res = shoot(case[1], case[2], { "console_open" })
		eq(faults(res, { overlap = true }, "%) gold "), "", case[1] .. " at " .. case[2] .. ": the gold figure and the line under it")
	end
end)

test("any size: the ride card in Chinese: the place stands under the fare at the large sizes", function()
	local res = shoot("zhCN", 1.6, { "portal" })
	eq(faults(res, { overlap = true }, "%) price "), "", "the fare and the place under it")
end)

test("any size: a raid row in Chinese at 1.15 shows a form of its words that fits (chosen by the game's width, not a new label's first answer)", function()
	local res = shoot("zhCN", 1.15, { "raid" })
	eq(faults(res, { cut = true }, "Rows%.lua:%d+%(.-%) what "), "", "the row's words are not cut")
end)

test("any size: in a language at another size, a row across a scrolled list's edge is not a fault; a text cut at a side still is", function()
	-- (the rule itself, on made-up hits: tests/layout/run.lua allowed())
	local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
	local Run = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
	local function hit(scrolled, detail) return { kind = "clipped", key = "Nowhere.lua:1(Tokens.lua) x clipped", what = "Nowhere.lua:1(Tokens.lua) x", detail = detail, scrolled = scrolled } end
	local bottom, side = "cut by its view Nowhere.lua:2(Forms.lua) Frame (bottom by 9)", "cut by its view Nowhere.lua:2(Forms.lua) Frame (right by 9)"
	Run.sizeLang = nil
	eq(Run.allowed("nowhere/folded", hit(true, bottom)), nil, "the gate's own runs judge a scrolled list's edge as before")
	Run.sizeLang = true
	ok(Run.allowed("nowhere/folded", hit(true, bottom)), "a language at another size: the edge of a list that scrolls is not judged")
	eq(Run.allowed("nowhere/folded", hit(nil, side)), nil, "a text cut at a side, or by a view that does not scroll, is")
	eq(Run.allowed("nowhere/folded", { kind = "cut", key = "Nowhere.lua:1(Tokens.lua) x cut", what = "x", detail = "cut short", scrolled = true }), nil, "and so is a text cut short")
	Run.sizeLang = nil
end)

test("any size: a Large driving window beside the unfolded window keeps on the screen and off the window (the room kept is the console's width)", function()
	-- the console hangs from the button's left and at Large is a quarter wider than it: the button's place kept room
	-- for its own width only, so beside the wide window the console ran 19 off the screen's right edge
	local res = shoot(nil, 1, { "console_open", "settings_glow" }, nil, 1.25)
	local seen = 0
	for _, s in ipairs(res.words or {}) do if tostring(s.shot):find("settings_glow/unfolded", 1, true) then seen = seen + 1 end end
	eq(seen, 1, "the unfolded Settings shot was taken")
	eq(faults(res, { offscreen = true, windows = true }, "."), "", "nothing off the screen, no window over another")
end)
