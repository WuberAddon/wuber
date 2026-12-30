-- (2.6.0, text fit group F5: stacks and titles; design 4597 "Migration plan" row 5, plan 3.1) T.Stack (Wuber/Theme/Stack.lua):
-- a column whose items follow each other's real heights, so a title may take two lines and what lies below starts at its
-- real bottom, and text under a picture hangs from the picture's edge, not from a typed offset that assumed one line.
-- The sites: Confirm's headline (headExtra, no typed 14), Done's "Thank you for riding" under the crest (no typed -42),
-- Home's heading, the Wrapped head, the Trips milestone names under their tiles, the Help title (Settings), the Messages
-- edit header. Before this change tests 1-4 failed (no Theme/Stack.lua, no T.Stack); 5 guards English (one line: unmoved).
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r
end

local function src(rel) return T.readFile(H.ADDONS.Wuber .. "/" .. rel) or "" end

-- a point's y offset (the stack places every item by one point)
local function yOf(region)
	local _, _, _, _, y = region:GetPoint(1)
	return tonumber(y)
end

test("f5 stack 1: Theme/Stack.lua is in the TOC after the Theme files and gives T.Stack, T.TextHeight, T.LineExtra", function()
	local toc = src("Wuber.toc")
	local forms, stack, fx = toc:find("Theme\\Forms%.lua"), toc:find("Theme\\Stack%.lua"), toc:find("FX\\Effects%.lua")
	ok(stack ~= nil, "Theme\\Stack.lua is listed in Wuber.toc")
	ok(stack and forms and stack > forms and (not fx or stack < fx), "after Theme\\Forms.lua, before the FX files")
	local w, r = world()
	local Th = r.W.Theme
	eq(type(Th.Stack), "function", "T.Stack")
	eq(type(Th.TextHeight), "function", "T.TextHeight")
	eq(type(Th.LineExtra), "function", "T.LineExtra")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("f5 stack 2: a title on two lines moves what is under it down by exactly its second line; a hidden item takes no room", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env
	if type(Th.Stack) ~= "function" then ok(false, "no T.Stack") T.clean(w) return end
	local holder = env.CreateFrame("Frame", nil, env.UIParent)
	holder:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	holder:SetSize(160, 300)
	local title = Th.Text(holder, "title", "white", "LEFT", "bold")
	title:SetWidth(120)
	Th.Lines(title, 2)
	local note = Th.Text(holder, "caption", "muted", "LEFT", "regular")
	note:SetText("x")
	local box = env.CreateFrame("Frame", nil, holder)
	box:SetSize(120, 20)
	local st = Th.Stack(holder, { top = 10, x = 8 })
	st:Add(title)
	st:Add(note, { gap = 4 })
	st:Add(box, { gap = 6 })
	title:SetText("Short")
	local one = st:Layout()
	local d22 = Th.DrawnSize("title")
	local d11 = Th.DrawnSize("caption")
	eq(yOf(title), -10, "the first item at the stack's top")
	eq(yOf(box), -(10 + d22 + 4 + d11 + 6), "one line: the box under the title's one line and the note")
	eq(one, 10 + d22 + 4 + d11 + 6 + 20, "the stack's bottom")
	title:SetText("Summon to Undercity")
	ok(title.wuberWrapped == true, "the longer title wraps (it may take two lines)")
	-- the second line at the size the title is drawn at (T.Fit may draw it a step smaller first)
	local px = title.wuberPx or "title"
	local dpx, spx = Th.DrawnSize(px), Th.Spacing(px)
	ok(dpx + spx >= 14, "a second line is a real line, at least the old typed 14")
	local two = st:Layout()
	eq(yOf(box), -(10 + dpx + 4 + d11 + 6) - (dpx + spx), "two lines: the box moved down by the second line (its size and the spacing)")
	eq(Th.LineExtra(title), dpx + spx, "T.LineExtra: the second line")
	eq(two, 10 + 2 * dpx + spx + 4 + d11 + 6 + 20, "and so did the stack's bottom")
	note:Hide()
	st:Layout()
	eq(yOf(box), -(10 + 2 * dpx + spx + 6), "a hidden note takes no room (nor its gap)")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("f5 stack 3: text under a picture hangs from the picture's real bottom edge (Done's crest: 8 under it, the old -42)", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env
	if type(Th.Stack) ~= "function" then ok(false, "no T.Stack") T.clean(w) return end
	local card = env.CreateFrame("Frame", nil, env.UIParent)
	card:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	card:SetSize(300, 198)
	local av = env.CreateFrame("Frame", nil, card)
	av:SetSize(68, 68)
	av:SetPoint("CENTER", card, "TOP", 0, 0)
	local q = Th.Text(card, "title", "white", "CENTER", "bold")
	local st = Th.Stack(av, { edge = "BOTTOM", point = "TOP", top = 8 })
	st:Add(q)
	st:Layout()
	q:SetText("Thank you for riding")
	eq(math.floor(av:GetBottom() - q:GetTop() + 0.5), 8, "8 under the crest's bottom edge")
	eq(math.floor(card:GetTop() - q:GetTop() + 0.5), 42, "which is where the typed -42 put it with the 68 px crest (English unchanged)")
	av:SetSize(80, 80)
	eq(math.floor(av:GetBottom() - q:GetTop() + 0.5), 8, "a bigger picture: the words still start 8 under it, never under it")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("f5 stack 4: the six sites lay their titles out by real heights, no typed one-line numbers", function()
	local done, confirm, home = src("UI/Rider/Done.lua"), src("UI/Rider/Confirm.lua"), src("UI/Rider/Home.lua")
	local wrapped, trips, pages, msgs = src("UI/Rider/Wrapped.lua"), src("UI/Rider/Trips.lua"), src("UI/Settings/Panel.lua"), src("UI/Driver/Messages.lua")
	ok(not done:find('rate.q:SetPoint("TOP", rate, "TOP", 0, -42)', 1, true), "Done: rate.q no longer at a typed -42 under the crest")
	ok(done:find("T.FitPart(fs, room)", 1, true) ~= nil and not done:find("rate.q:SetPoint", 1, true), "Done: every line of words is as tall as the game draws it, and stands in the page's column")
	ok(not confirm:find("math.max(14, T.DrawnSize(px)", 1, true), "Confirm: the headline's typed floor of 14 is gone")
	ok(confirm:find("Ride.buildPage(body, true)", 1, true) ~= nil and not confirm:find("s.title:SetPoint", 1, true), "Confirm: the headline stands in the page's column, as tall as it is drawn")
	ok(not home:find("math.max(18, (lines - 1)", 1, true), "Home: the heading's typed floor of 18 is gone")
	ok(home:find("T.FitPart(self.title, room)", 1, true) ~= nil, "Home: the heading's real height")
	ok(home:find("W.Eats.HomeSlot", 1, true) == nil or home:find("s.listTop", 1, true) ~= nil, "Home: s.listTop (the Eats card's slot) is kept")
	-- (3.0.0) the head and the rows are parts of one T.Column, which places each under the one before by its real height
	ok(wrapped:find('f.head = c:Add(T.Text(c.body, "heading"', 1, true) ~= nil and wrapped:find("list.rows[i] = c:Add(row", 1, true) ~= nil and not wrapped:find("%f[%w]row:SetPoint"),
		"Wrapped: the rows start under the head's real bottom")
	ok(trips:find('cell.words:SetPoint("TOP", cell.medal, "BOTTOM"', 1, true) ~= nil and trips:find('cell.name:SetPoint("TOP", cell.words, "TOP"', 1, true) ~= nil and not trips:find('c.name:SetPoint("TOP", c, "TOP", 0, -60)', 1, true),
		"Trips: a milestone's name hangs from its tile's bottom edge, not a typed -60")
	ok(pages:find('T.TextHeight(title, math.max(lines, N(Try(title, "GetNumLines")) or 1))', 1, true) ~= nil, "Help: the cards start under the title's real bottom")
	ok(msgs:find("local e = T.Column(body", 1, true) ~= nil and msgs:find("e:Add(e.when,", 1, true) ~= nil and not msgs:find("paraH or 0) - 18", 1, true), "Messages: the edit header by its real lines (3.0.0: a part of a column)")
end)

test("f5 stack 5: English on one line: T.LineExtra is 0 and T.TextHeight is the drawn size (nothing moves)", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env
	if type(Th.Stack) ~= "function" then ok(false, "no T.Stack") T.clean(w) return end
	local holder = env.CreateFrame("Frame", nil, env.UIParent)
	holder:SetSize(300, 100)
	for _, size in ipairs({ "title", "heading", "body", "caption" }) do
		local fs = Th.Text(holder, size, "white", "LEFT", "bold")
		fs:SetWidth(280)
		fs:SetText("Summon to Undercity")
		eq(Th.LineExtra(fs), 0, size .. ": one line, no extra")
		eq(Th.TextHeight(fs), Th.DrawnSize(size), size .. ": one line is its drawn size")
	end
	local para = Th.Para(holder, "caption", "muted", 280)
	para:SetPara("One short line")
	eq(Th.LineExtra(para), 0, "a paragraph on one line: no extra")
	-- a paragraph on more lines: all it measured beyond T.Para's one line (the Messages editor's line moved the box down by
	-- its height less 18, the caption's one line; the box must still clear it)
	local narrow = Th.Para(holder, "caption", "muted", 120)
	narrow:SetPara("Sent in public chat when you click Advertise, and again every few minutes while you stay open")
	ok((narrow.paraLines or 1) >= 2, "the long paragraph wraps")
	eq(Th.LineExtra(narrow), narrow.paraH - 18, "its extra: its measured height less the caption's one line (18)")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
