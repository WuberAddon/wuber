-- The marks Wuber draws: the crown, a driver's badge and the medal of their title, their picture files and books; who gets which over the head
-- and on the tooltip; the tile on a milestone's line. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H, S = T.test, T.eq, T.ok, T.H, T.S

local MEDIA = T.dir .. "/../Wuber/Media"

local function tgaInfo(path)
	local t = T.readFile(path)
	if not t then return nil end
	return { w = t:byte(13) + t:byte(14) * 256, h = t:byte(15) + t:byte(16) * 256, bpp = t:byte(17) }
end
local function near(a, b, eps)
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (eps or 1e-4)
end
local function art(tex) return S[tex].texture:lower() end

test("marks look: sheets, books and art files: dimensions, and the frames of a wide sheet", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local FX = r.W.FX
	for _, f in ipairs({
		{ sheet = "crown", w = 512, h = 256, cell = 64, cols = 8 },
		{ sheet = "badges", w = 512, h = 512, cell = 64, cols = 8 },
		{ sheet = "marks_gold", w = 512, h = 128, cell = 64, cols = 8 },
		{ sheet = "title_emblems", w = 512, h = 512, cell = 64, cols = 8 },
		{ sheet = "title_emblems_top", w = 1024, h = 512, cell = 64, cols = 16 },
	}) do
		local g = tgaInfo(MEDIA .. "/fx/" .. f.sheet .. ".tga")
		ok(g, f.sheet .. ".tga exists")
		eq(g.bpp, 32, f.sheet .. " 32-bit")
		eq(g.w, f.w, f.sheet .. " width")
		eq(g.h, f.h, f.sheet .. " height")
		local s = FX.SheetInfo(f.sheet)
		ok(s, f.sheet .. " sheet")
		eq(s.w, f.w); eq(s.h, f.h); eq(s.cell, f.cell); eq(s.cols, f.cols); eq(s.blend, "BLEND")
	end
	local ms, msg = FX.SheetInfo("milestone"), FX.SheetInfo("milestone_gold")
	ok(msg, "milestone_gold sheet")
	eq(msg.w, ms.w); eq(msg.h, ms.h); eq(msg.cell, ms.cell); eq(msg.cols, ms.cols); eq(msg.blend, ms.blend)

	local crown = FX.BookInfo("crown")
	ok(crown and crown.count == 32 and crown.fps == 16 and crown.loop == true, "crown book")
	-- (2.6.5) the milestone is the after-dark art, the gold version tinted in the game
	local gold = FX.BookInfo("milestone_gold")
	ok(gold and gold.count == 32 and (gold.fps or 0) > 0 and not gold.loop, "milestone_gold book")
	for _, id in ipairs(FX.BADGE_IDS) do
		local b = FX.BookInfo("badge_" .. id)
		ok(b, "badge_" .. id .. " exists")
		eq(b.sheet, "badges"); eq(b.first, FX.BadgeFirst(id)); eq(b.count, 10)
	end
	for _, id in ipairs(FX.TITLE_IDS) do
		local b = FX.BookInfo("title_" .. id)
		ok(b, "title_" .. id .. " exists")
		eq(b.first, FX.TitleFirst(id)); eq(b.count, 10)
	end

	local l, r_, t, b_ = FX.FrameCoords("title_emblems_top", 17)
	ok(near(l, 64 / 1024) and near(r_, 128 / 1024) and near(t, 64 / 512) and near(b_, 128 / 512), "title_emblems_top frame 17 is row 2 col 2")
	l, r_, t, b_ = FX.FrameCoords("marks_gold", 6)
	ok(near(l, 384 / 512) and near(r_, 448 / 512) and near(t, 0) and near(b_, 64 / 128), "the gold tile is cell 6 of marks_gold")
	T.clean(w)
end)

test("marks look: FX.Crown, FX.Badge, FX.TitleEmblem, T.DriverBadge", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W, FX, Th = r.W, r.W.FX, r.W.Theme
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:Show()

	local c = FX.Crown(host, 32, "a")
	c:Show()
	ok(art(c.tex):find("fx\\crown", 1, true), "the crown uses fx\\crown")

	local b = FX.Badge(host, "star", 20)
	b:Show()
	ok(art(b.tex):find("fx\\badges", 1, true), "a badge draws the badges")
	local before = table.concat(S[b.tex].texCoord, ",")
	b:SetBadge("flame")
	ok(art(b.tex):find("fx\\badges", 1, true), "another one too")
	ok(table.concat(S[b.tex].texCoord, ",") ~= before, "with its own frame")
	eq(b:SetBadge("nothing"), false, "an unknown one changes nothing")
	eq(FX.Badge(host, "nothing", 20), nil, "nor is one made")

	local te = FX.TitleEmblem(host, 24, 24)
	for _, id in ipairs({ "cabbie", "founder" }) do
		te:SetTitle(id)
		ok(te:IsShown() and art(te.emblem.tex):find("fx\\title_emblems", 1, true), id .. ": its medal")
	end
	te:SetTitle(nil)
	eq(te:IsShown(), false, "none: hidden")

	-- T.DriverBadge still and not still, plus missing W.FX fallback
	local dbStill = Th.DriverBadge(host, "bolt", 24, true)
	ok(art(dbStill.icon):find("badge_bolt", 1, true), "still: the face-on icon")
	local dbAnim = Th.DriverBadge(host, "bolt", 24, false)
	ok(art(dbAnim.tex):find("fx\\badges", 1, true), "turning: the badges' sheet")
	local realFX = W.FX
	W.FX = nil
	local dbFallback = Th.DriverBadge(host, "bolt", 24, false)
	W.FX = realFX
	ok(art(dbFallback.icon):find("badge_bolt", 1, true), "T.DriverBadge falls back when W.FX missing")
	T.clean(w)
end)

test("marks look: nameplates: priority, over head, own crown, and tooltip lines", function()
	local w = T.newWorld()
	local r = T.rider(w, "Rita Rider")
	r.realm = "CAMWOW EU5 Realm 5 PvE"
	T.settle(w)
	local W, P = r.W, r.W.Plates
	local founder = "nia walker"
	W.IsCreator = function(k) return W.Key(k) == founder end -- (stub: no name has the founder's look by itself)

	-- founder > pioneer > badge
	local realPio = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { "Pio Rider", "Nia Walker" } }, drivers = {} }
	W.drivers["bob stone"] = { key = "bob stone", name = "Bob Stone", dest = "Undercity", price = 15000, state = "open", badge = "star" }
	W.drivers["nia walker"] = { key = "nia walker", name = "Nia Walker", dest = "Undercity", price = 15000, state = "open", badge = "star" }
	eq(P.LookFor("nia walker"), "crown", "the founder -> crown, a Pioneer with a badge too")
	eq(P.LookFor("pio rider"), "pioneer", "pioneer -> pioneer")
	eq(P.LookFor("bob stone"), "badge", "a driver with a badge -> the badge they chose")
	eq(P.LookFor("cy plain"), nil, "somebody with nothing -> nothing")

	eq(P.TooltipLine("cy plain"), nil, "no line for somebody who does not drive")
	ok(P.TooltipLine("pio rider"):find(W.L["Pioneer: one of Wuber's first riders"], 1, true), "a Pioneer's line")
	local line = P.TooltipLine("bob stone")
	ok(line:find("Wuber driver", 1, true) and not line:find("\n", 1, true), "a driver has the driver's line alone: " .. line)
	ok(line:find("fx\\badges", 1, true), "with their badge")
	ok(P.TooltipLine("nia walker"):find("Wuber founder", 1, true), "the founder's line")

	-- the founder's own crown
	eq(P.SelfCrown(), nil, "nobody else has one")
	founder = W.myKey
	P.EnsureSelf()
	local sc = P.SelfCrown()
	ok(sc and sc:IsShown(), "the founder's own crown shows")
	eq(sc.wuberTip, nil, "own crown has no tooltip (3.0: it lets the mouse through)")
	founder = nil
	P.EnsureSelf()
	eq(sc:IsShown(), false, "gone again with the founder")

	W.PIONEERS = realPio
	T.clean(w)
end)

test("marks look: /wuber test looks at the pictures", function()
	local w = T.newWorld()
	local r = T.rider(w, "Map Rider")
	T.settle(w)
	local found
	for _, c in ipairs(r.W.SelfTest()) do
		if c.name == r.W.L["Pictures"] then found = c end
	end
	ok(found, "SelfTest ran the check of the pictures")
	T.clean(w)
end)

test("marks look: a milestone's line in the open window has the tile of its family, a level its medal, and a driver's first fare the gold tile", function()
	local w = T.newWorld()
	local r = T.rider(w, "Rita Rider")
	T.settle(w)
	local W, UI = r.W, r.W.UI
	UI.Toggle(true)
	w:advance(2)
	-- the picture on the line that shows now, and the line put away
	local function tile(what, words)
		w:advance(2)
		local line = UI.state.pop
		ok(line and H.visible(line), what .. ": its line shows")
		ok(line.words:GetText():find(words, 1, true), what .. ": " .. tostring(line.words:GetText()))
		local pic = line.pic.tile
		local out = art(pic) .. " " .. table.concat(S[pic].texCoord or {}, ",")
		r:clickOn(line.x)
		w:advance(2)
		return out
	end
	UI.Celebrate("first")
	local first = tile("a milestone", "unlocked!")
	ok(not first:find("marks_gold", 1, true), "the usual tile: " .. first)
	UI.Celebrate("tier1")
	local level = tile("a level", "rider!")
	ok(not level:find("marks_gold", 1, true) and level ~= first, "a level keeps its medal: " .. level)
	W.Char().firstFare, W.Char().firstFareSeen = { copper = 15000, who = "Dan Miller" }, nil
	UI.ShowNextPop()
	local fare = tile("a driver's first fare", "First fare!")
	local l, r_, t, b = W.FX.FrameCoords("marks_gold", 6)
	eq(fare, "interface\\addons\\wuber\\media\\fx\\marks_gold " .. table.concat({ l, r_, t, b }, ","), "the gold tile")
	T.clean(w)
end)
