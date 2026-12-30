-- A long paragraph can lose its last line: T.Para sets its height from Wuber's own line estimate (Inter's widths x 1.07)
-- and the game was never asked. When the game wraps one line later than the estimate, the height holds one line too few
-- and the last words end in "...". The cure (Theme/Forms.lua T.ParaFit): the estimate is the first guess, then the game's
-- own answer (IsTruncated, GetNumLines) decides the lines. Where the game does not say "cut", nothing changes.
-- Tests 1 and 2 use the shipped fonts' real metrics (tools/preview/textlayout.lua) at small drawn sizes, the way the layout
-- check turns them on (tests/layout/run.lua); every value they change is put back, also when a test fails.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

local TL = dofile("tools/preview/textlayout.lua")

-- the shipped fonts' metrics at a screen screenH pixels high; restored afterwards whatever happens
local function withMetrics(screenH, fn)
	local old = { tm = H.textMetrics, px = TL.PX, snap = TL.SNAP, size = TL.SIZE_SNAP }
	H.textMetrics = TL
	TL.PX = screenH / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	if TL.resetCache then TL.resetCache() end
	local good, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = old.tm, old.px, old.snap, old.size
	if TL.resetCache then TL.resetCache() end
	if not good then error(err, 0) end
end

local function rider()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {})
	T.settle(w)
	return w, c, c.W.Theme
end

-- a frame drawn at the given size (Wuber's window size), the paragraphs go under it
local function host(c, scale)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 0, 0)
	f:SetSize(800, 600)
	f:SetScale(scale or 1)
	return f
end

-- the label's height for n lines, as T.Para sets it (n lines of one letter each: the estimate counts each line)
local function heightFor(Th, parent, size, n)
	local probe = Th.Para(parent, size, "muted", 300)
	local t = {}
	for i = 1, n do t[i] = "a" end
	return probe:SetPara(table.concat(t, "\n"))
end

-- the Settings page as a driver sees it, folded or unfolded: its rows, and the words of the disclosure row
local function settings(wide)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(c)
	w:advance(5)
	if wide then c.wide = true c.W.db.fold = { v = 1, pages = {}, narrow = false } end
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	return w, c, c.W.UI.settings
end
local function seenRow(st, LW)
	for _, r in ipairs(st.rows) do
		if r.titleText == LW.seenName then return r end
	end
end

-- 1. the #387 row without its stopgap: a plain list row holding the disclosure text
test("para fit: a plain list row holding the Settings disclosure text is never cut at 768 pixels and default size", function()
	local widths, seen = {}, nil
	for _, wide in ipairs({ false, true }) do
		local w, c, st = settings(wide)
		local LW = c.W.Mod("UI.Settings.Rows").LISTWORDS
		local r = seenRow(st, LW)
		ok(r and r.group and r.group.width, "the row 'What riders see about you' is on the Driving page")
		seen = LW.seenText
		widths[#widths + 1] = r.group.width
		T.clean(w)
	end
	for gw = 280, 420, 4 do widths[#widths + 1] = gw end
	local w, c, Th = rider()
	local cut = {}
	withMetrics(768, function()
		local f = host(c, Fit.defaultScale(c))
		local made = {}
		for i, gw in ipairs(widths) do
			local g = Th.RowGroup(f, gw)
			g:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			made[i] = { g = g, r = g:Row({ title = "What riders see about you", sub = seen }), gw = gw }
		end
		w:advance(1) -- past the moment the game measures a new string with Arial Narrow (TL.LOADING)
		for _, m in ipairs(made) do
			m.r.laySig = nil
			m.g:Layout()
			if m.r.sub:IsTruncated() or m.r.title:IsTruncated() then cut[#cut + 1] = tostring(m.gw) end
		end
	end)
	T.clean(w)
	eq(table.concat(cut, ", "), "", "group widths where the row is cut")
end)

-- 2. property: the longest second lines of Settings plus the longest login tip, across Fit.SIZES
local CONFIGS = {}
for _, sh in ipairs({ 768, 1080 }) do
	for _, sc in ipairs(Fit.SIZES) do
		CONFIGS[#CONFIGS + 1] = { sh, sc }
	end
end
test("para fit: the longest Settings lines and the longest login tip are never cut at small drawn sizes", function()
	local texts, have = {}, {}
	for _, page in ipairs({ "driving", "riding" }) do
		local w, c, st = settings(false)
		c.W.UI.OpenSettings(page)
		w:advance(1)
		for _, r in ipairs(st.rows) do
			local s = r.subText
			if type(s) == "string" and s ~= "" and not have[s] then have[s] = true texts[#texts + 1] = s end
		end
		T.clean(w)
	end
	table.sort(texts, function(a, b) return #a > #b end)
	for i = #texts, 11, -1 do texts[i] = nil end
	ok(#texts == 10, "ten second lines found on the Settings pages: " .. #texts)
	local w, c, Th = rider()
	local long = ""
	for _, tip in ipairs(c.W.Mod("UI.TipTexts").list) do if #tip.text > #long then long = tip.text end end
	ok(#long > 60, "the longest login tip")
	texts[#texts + 1] = long
	local bad, n = {}, 0
	for _, cfg in ipairs(CONFIGS) do
		withMetrics(cfg[1], function()
			local f = host(c, cfg[2])
			local labels = {}
			for _, size in ipairs({ "caption", "sub" }) do
				for width = 200, 400, 10 do
					local fs = Th.Para(f, size, "muted", width)
					fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
					fs:SetPara("a")
					labels[#labels + 1] = { fs = fs, size = size, width = width }
				end
			end
			w:advance(1)
			for ti, text in ipairs(texts) do
				for _, l in ipairs(labels) do
					l.fs:SetPara(text)
					n = n + 1
					local lines = tonumber(l.fs:GetNumLines()) or 0
					if l.fs:IsTruncated() or (l.fs.paraLines or 0) < lines then
						bad[#bad + 1] = ("%d@%s text %d %s %d"):format(cfg[1], cfg[2], ti, l.size, l.width)
					end
				end
			end
		end)
	end
	T.clean(w)
	ok(n > 2000, "cases looked at: " .. n)
	eq(#bad, 0, "cut paragraphs: " .. table.concat(bad, "; ", 1, math.min(#bad, 8)))
end)

-- a label whose game answers as told: cut until its height holds needLines, GetNumLines says numLines
local function scripted(Th, parent, text, needLines, numLines, counts)
	local fs = Th.Para(parent, "caption", "muted", 300)
	local need = heightFor(Th, parent, "caption", needLines)
	fs.IsTruncated = function(self)
		counts.trunc = counts.trunc + 1
		return (tonumber(self:GetHeight()) or 0) < need - 0.01
	end
	fs.GetNumLines = function()
		counts.num = counts.num + 1
		return numLines
	end
	return fs
end

-- 3. the game wraps into more lines than the estimate
test("para fit: when the game wraps into more lines than the estimate, the paragraph takes them in one step", function()
	local w, c, Th = rider()
	local f = host(c)
	local counts = { trunc = 0, num = 0 }
	local fs = scripted(Th, f, nil, 5, 5, counts)
	local est = Th.ParaLines("one two three\nfour five", "caption", "regular", 300)
	eq(est, 2, "the estimate is two lines")
	local h = fs:SetPara("one two three\nfour five")
	eq(fs.paraLines, 5, "the game's five lines")
	eq(h, heightFor(Th, f, "caption", 5), "SetPara returns the height for five lines")
	eq(fs.paraH, h, "and stores it")
	eq(counts.num, 1, "the game is asked for its lines once")
	eq(counts.trunc, 2, "cut, then whole: no step line by line")
	T.clean(w)
end)

-- 4. the game's lines stand further apart than the height formula assumes
test("para fit: when the game's lines stand further apart, the paragraph grows line by line until whole, and stops", function()
	local w, c, Th = rider()
	local f = host(c)
	local counts = { trunc = 0, num = 0 }
	local fs = scripted(Th, f, nil, 5, 2, counts)
	local h = fs:SetPara("one two three\nfour five")
	eq(fs.paraLines, 5, "grown to five lines")
	eq(h, heightFor(Th, f, "caption", 5), "the height for five")
	eq(counts.trunc, 4, "cut at 2, 3 and 4 lines, whole at 5, then nothing more")
	T.clean(w)
end)

-- 5. a list row whose second line grew: the row and the card grow, the next row moves down
test("para fit: a list row whose second line grew makes the card taller and pushes the next row down", function()
	local w, c, Th = rider()
	local f = host(c)
	local g = Th.RowGroup(f, 320)
	g:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	local r1 = g:Row({ title = "Alpha", sub = "one two three" })
	local r2 = g:Row({ title = "Beta" })
	local h0 = g:Layout()
	local est = r1.sub.paraLines
	local need = heightFor(Th, f, "caption", est + 2)
	r1.sub.IsTruncated = function(self) return (tonumber(self:GetHeight()) or 0) < need - 0.01 end
	r1.sub.GetNumLines = function() return est + 2 end
	r1.laySig = nil
	local h1 = g:Layout()
	eq(r1.sub.paraLines, est + 2, "the second line holds the game's lines")
	local grown = need - heightFor(Th, f, "caption", est)
	ok(h1 >= h0 + grown - 0.5, ("the card's height includes the extra lines: %s -> %s (+%s wanted)"):format(h0, h1, grown))
	ok(r2:GetTop() <= r1:GetBottom() + 0.01, ("the next row starts at or below the grown row: top %s, bottom %s"):format(r2:GetTop(), r1:GetBottom()))
	ok(r1.sub:GetBottom() >= r1:GetBottom() - 0.01, "the grown words stay inside their row")
	T.clean(w)
end)

-- guard: a word wider than the row is cut whatever the height; on main the estimate's height stands too, and the cure
-- must not add empty lines for it
test("para fit: a word wider than the row keeps exactly the estimate's height", function()
	local w, c, Th = rider()
	local f = host(c)
	local fs = Th.Para(f, "caption", "muted", 60)
	local text = "Supercalifragilisticexpialidocious and a few more words"
	local est = Th.ParaLines(text, "caption", "regular", 60)
	local h = fs:SetPara(text)
	eq(fs.paraLines, est, "the estimate's lines")
	eq(h, heightFor(Th, f, "caption", est), "the estimate's height")
	T.clean(w)
end)

local TEXTS = {
	"Short.", "Two words", "Summon to Orgrimmar", "A driver near you is ready to summon you now.",
	"Pay what you like after the summon; nothing is taken before.", "Your note is shown to every Wuber user on your realm.",
	"Line one\nLine two", "First\n\nThird after an empty line",
	"The quick brown fox jumps over the lazy dog, again and again, until the line has to wrap twice at least.",
	"Riders see your name, your level, your zone and the price you asked for, and nothing else at all.",
	"Open", "Closed for now", "Ready", "Waiting for a driver", "You are in the queue: third of five.",
	"Drivers with a warlock summon you to them; a group invite comes first, then the summon.",
	"Earnings this week: 12 rides, 4 tips, 1 badge.", "Tips are thanks, never a price.",
	"Settings are saved for this character only unless you say so.", "A summon needs two more players to click the portal.",
	"Hearthstone ready", "Out of range", "Flying: requests wait until you land.", "In an instance: you are paused.",
	"Your crew of three keeps one driver open at a time, and the others rest until their turn comes round.",
	"Ask nearby players for clickers", "Wuber keeps your choices between sessions and between characters of this account.",
	"Whispers from riders arrive here; nothing is sent until you press a button.", "x", "Done",
}
-- guard: the ordinary fake game is narrower than the estimate, so main passes too; the cure must change no height here
-- and ask the game for nothing beyond one IsTruncated
test("para fit: in the ordinary fake game every height is today's and GetNumLines is never asked", function()
	local w, c, Th = rider()
	local f = host(c)
	eq(#TEXTS, 30, "thirty texts")
	local asked, wrong = 0, {}
	for _, width in ipairs({ 120, 180, 240, 300, 360 }) do
		for _, text in ipairs(TEXTS) do
			local fs = Th.Para(f, "caption", "muted", width)
			local num = fs.GetNumLines
			fs.GetNumLines = function(self, ...) asked = asked + 1 return num(self, ...) end
			local est = Th.ParaLines(text, "caption", "regular", width)
			local h = fs:SetPara(text)
			local want = heightFor(Th, f, "caption", est)
			if fs.paraLines ~= est or h ~= want then wrong[#wrong + 1] = ("%d %q: %s/%s lines, %s/%s high"):format(width, text, tostring(fs.paraLines), est, h, want) end
		end
	end
	eq(table.concat(wrong, "; "), "", "heights unchanged")
	eq(asked, 0, "GetNumLines was never called")
	T.clean(w)
end)

-- guard: a client without the methods: the estimate stands and nothing throws (main never asks, so it passes there too)
test("para fit: a label without IsTruncated or GetNumLines keeps the estimate and throws nothing", function()
	local w, c, Th = rider()
	local f = host(c)
	local text = "one two three\nfour five"
	local est = Th.ParaLines(text, "caption", "regular", 300)
	local a = Th.Para(f, "caption", "muted", 300)
	a.IsTruncated, a.GetNumLines = false, false
	local ha = a:SetPara(text)
	local b = Th.Para(f, "caption", "muted", 300)
	b.IsTruncated = function() return true end
	b.GetNumLines = false
	local hb = b:SetPara(text)
	local want = heightFor(Th, f, "caption", est)
	eq(a.paraLines, est, "no methods: the estimate's lines")
	eq(ha, want, "no methods: the estimate's height")
	eq(b.paraLines, est, "always cut, no line count: back to the estimate")
	eq(hb, want, "and its height")
	T.clean(w)
end)
