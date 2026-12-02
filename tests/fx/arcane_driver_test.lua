-- The arcane fx pack on the driver's screens: every book the driver side uses is registered and lies inside its
-- sheet, and each driver-side effect (the summoning circle and the landing flourish on a rider's row, the title emblem
-- with its ring) stands still or is not drawn with effects off or Reduce motion on, and moves on Full.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- book -> sheet, as the driver side uses them
local DRIVER_BOOKS = {
	summon_build = "summon", summon_loop = "summon", dimensional_rift = "dimensional_rift", wisp_swarm = "wisp_swarm",
	hourglass = "hourglass", soulshard = "soulshard", portal_key = "portal_key", constellation = "constellation",
	title_learner = "title_emblems", title_cabbie = "title_emblems", title_black_cab = "title_emblems",
	title_chauffeur = "title_emblems", title_knowledge = "title_emblems", title_founder = "title_emblems",
}

local function driver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a, a.W
end

test("fx.arcane driver: every book the driver side uses is registered, inside its sheet, with its cell and columns", function()
	local w, _, W = driver()
	local FX = W.FX
	for name, sheet in pairs(DRIVER_BOOKS) do
		local b = FX.BookInfo(name)
		ok(b, name .. " is a book")
		if b then
			eq(b.sheet, sheet, name .. " sheet")
			local s = FX.SheetInfo(sheet)
			ok(s and s.cell > 0 and s.cols > 0, sheet .. " has a cell and columns")
			if s then
				ok(s.cols * s.cell <= s.w, sheet .. ": its columns fit across")
				ok(b.first + b.count <= s.cols * math.floor(s.h / s.cell), name .. "'s frames are inside the sheet")
			end
		end
	end
	ok(type(FX.TitleEmblem) == "function" and type(FX.MyTitle) == "function", "the title emblem helpers")
	ok(type(W.Driver.RowArcane) == "function", "the row's arcane accents")
	T.clean(w)
end)

local function setMode(W, how)
	if how == "off" then W.db.fx, W.db.reduceMotion = "off", false
	elseif how == "reduce" then W.db.fx, W.db.reduceMotion = nil, true
	else W.db.fx, W.db.reduceMotion = nil, false end
	W.FX.Refresh()
end

test("fx.arcane driver: the row circle, the landing flourish and the title emblem hold still with effects off or Reduce motion on", function()
	local w, a, W = driver()
	local D, FX = W.Driver, W.FX
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	for i, how in ipairs({ "off", "reduce" }) do
		setMode(W, how)
		eq(FX.Mode(), "off", how .. ": FX.Mode reads off")
		local r = D.Row(parent, 340)
		r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		local c = { name = "Dan Rider", key = "dan rider" .. i, state = "summoning", caster = W.myKey, at = 1 }
		D.PaintRow(r, c, 10)
		ok(r.arcCircle and r.arcCircle:IsShown(), how .. ": the summoning circle is on the summoning row")
		eq(r.arcCircle and r.arcCircle.name, "summon_loop", how .. ": it shows its resting seal, no build-up")
		local p0 = r.arcCircle and r.arcCircle.pos
		w:advance(0.6)
		eq(r.arcCircle and r.arcCircle.pos, p0, how .. ": the circle holds still")
		-- the rider takes the summon and lands: no rift, no key
		c.state = "arrived"
		W.Fire("DRIVE_STATE", c, "summoning")
		D.PaintRow(r, c, 11)
		ok(not r.arcCircle:IsShown(), how .. ": the circle goes once the rider landed")
		eq(r.arcKey, nil, how .. ": no portal key flourish")
		local host = FX.TitleEmblem(parent, 30, 52)
		host:SetPoint("CENTER")
		host:SetTitle("cabbie")
		local e0 = host.emblem and host.emblem.pos
		w:advance(0.6)
		eq(host.emblem and host.emblem.pos, e0, how .. ": the title emblem holds still")
		ok(not (host.ring and host.ring.tex:IsShown()), how .. ": the constellation ring is not drawn")
		eq(FX.Stats().live, 0, how .. ": nothing moves")
		host:Hide()
		r:Hide()
	end
	-- Full: the circle draws itself, the landing plays the rift and shows the key, the emblem turns
	setMode(W, "full")
	eq(FX.Mode(), "full", "full")
	local r = D.Row(parent, 340)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local c = { name = "Eve Night", key = "eve night", state = "summoning", caster = W.myKey, at = 1 }
	D.PaintRow(r, c, 10)
	eq(r.arcCircle and r.arcCircle.name, "summon_build", "full: the circle starts with its build-up")
	w:advance(0.3)
	ok((r.arcCircle and r.arcCircle.pos or 0) > 0, "full: the circle moves")
	c.state = "arrived"
	W.Fire("DRIVE_STATE", c, "waiting")
	D.PaintRow(r, c, 11)
	ok(r.arcKey and r.arcKey:IsShown(), "full: the portal key shows when the rider lands")
	local host = FX.TitleEmblem(parent, 30, 52)
	host:SetPoint("CENTER")
	host:SetTitle("chauffeur")
	w:advance(0.3)
	ok((host.emblem and host.emblem.pos or 0) > 0, "full: the emblem turns")
	ok(FX.Stats().live <= 12, "full: live within MAX_LIVE (" .. FX.Stats().live .. ")")
	host:SetTitle(nil)
	ok(not host:IsShown(), "no title: the emblem is hidden")
	T.clean(w)
end)

-- (placement) every driver-side accent lies inside the card or row it decorates, folded and unfolded: the soul shard in
-- the hero card's top band (clear of the rounded corner and Skip), the wisps in a box that clips them to the status
-- strip, the row's circle and portal key in a box that clips them to the row, the emblems inside their pages and cards.
local function inside(child, parent, what, slack)
	slack = slack or 0.01
	local l, r, t, b = child:GetLeft(), child:GetRight(), child:GetTop(), child:GetBottom()
	local pl, pr, pt, pb = parent:GetLeft(), parent:GetRight(), parent:GetTop(), parent:GetBottom()
	ok(l and pl and l >= pl - slack and r <= pr + slack and t <= pt + slack and b >= pb - slack,
		what .. (" inside (%s,%s,%s,%s) of (%s,%s,%s,%s)"):format(tostring(l), tostring(r), tostring(t), tostring(b),
			tostring(pl), tostring(pr), tostring(pt), tostring(pb)))
end

test("fx.arcane driver: placement - the shard, the wisps, the row accents and the emblems lie inside their cards, folded and unfolded", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local D = W.Driver
	W.db.fx, W.db.reduceMotion = nil, false
	W.Drive.SetOpen(true)
	w:advance(2)
	for _, wide in ipairs({ false, true }) do
		local how = wide and "unfolded" or "folded"
		if wide then a.wide = true end
		W.UI.WindowWide(wide)
		T.openDrive(a)
		w:advance(2)
		D.ShowScreen("console")
		w:advance(1)
		D.RefreshNow()
		local v = D.ui.console
		ok(v.hero.shard == nil, how .. ": no crystal on the hero card any more")
		local g = v.status.fuel
		ok(g.crystal and g.crystalBox:IsShown(), how .. ": the crystal shows beside the count (a Warlock, open)")
		eq(g.crystal:GetParent(), g.crystalBox, how .. ": the crystal turns in its box")
		ok(g.crystalBox:DoesClipChildren(), how .. ": the box clips")
		inside(g.crystalBox, g, how .. ": the crystal's box in the shard gauge")
		inside(g, v.status, how .. ": the shard gauge in the status strip")
		ok(g.crystalBox:GetLeft() >= g.num:GetLeft() + 4, how .. ": the crystal after the count")
		ok(g.crystalBox:GetRight() + 2 <= v.fare:GetLeft(), how .. ": a clear gap before the place chip")
		ok(g.num:GetLeft() > v.status.dot:GetRight(), how .. ": the count clear of the status dot")
		local s = v.status
		ok(s.wisps and s.wisps:IsShown(), how .. ": the wisps show while open")
		eq(s.wisps:GetParent(), s.wispBox, how .. ": the wisps in their box")
		ok(s.wispBox:DoesClipChildren(), how .. ": the wisps' box clips")
		inside(s.wispBox, s, how .. ": the wisps' box in the status strip")
		ok(s.wispBox:GetRight() <= s.word:GetLeft() + 0.01, how .. ": the wisps stop before the status word")
	end
	-- paused: no crystal, and the gauge gives its room back; open again: it is back beside the count
	local g = D.ui.console.status.fuel
	local wOpen = g:GetWidth()
	W.Drive.SetPaused(true)
	D.RefreshNow()
	ok(not g.crystalBox:IsShown() and g:GetWidth() < wOpen, "paused: the crystal hides and its room goes")
	W.Drive.SetPaused(false)
	D.RefreshNow()
	ok(g.crystalBox:IsShown(), "open again: the crystal is back")
	-- the mini console's gauge (the same D.FuelGauge): the crystal inside it, in the panel
	local panel = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	panel:SetSize(240, 40)
	panel:SetPoint("CENTER")
	panel:Show()
	local mg = D.FuelGauge(panel, 24, 16, "caption")
	D.PaintFuel(mg)
	mg:SetPoint("CENTER", panel, "TOPLEFT", 120, -20)
	ok(mg.crystal and mg.crystalBox:IsShown(), "mini: the crystal beside its count")
	inside(mg.crystalBox, mg, "mini: the crystal's box in the gauge")
	inside(mg, panel, "mini: the gauge in the panel")
	-- a rider's row: the circle and the portal key in a box that clips them to the row
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local r = D.Row(parent, 340)
	r:SetHeight(52)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	local c = { name = "Dan Rider", key = "dan rider", state = "summoning", caster = W.myKey, at = 1 }
	D.PaintRow(r, c, 10)
	ok(r.arcClip and r.arcClip:DoesClipChildren(), "the row's clip box")
	inside(r.arcClip, r, "the row's clip box in the row")
	eq(r.arcCircle:GetParent(), r.arcClip, "the circle in the clip box")
	inside(r.arcCircle, r, "the circle in the row")
	c.state = "arrived"
	W.Fire("DRIVE_STATE", c, "summoning")
	D.PaintRow(r, c, 11)
	ok(r.arcKey and r.arcKey:GetParent() == r.arcClip, "the portal key in the clip box")
	inside(r.arcKey, r, "the portal key in the row")
	ok(r.arcHost and r.arcHost:GetParent() == r.arcClip, "the rift's host in the clip box")
	-- the Earnings title emblem: inside the page, its right end inside the title's room
	D.ShowScreen("earnings")
	w:advance(1)
	local e = W.UI.drive.screens.earnings
	if e and e.emblem and e.emblem:IsShown() then
		inside(e.emblem, e.frame, "the Earnings emblem in its page")
		ok(e.emblem:GetRight() <= e.title:GetRight() + 0.01, "the Earnings emblem inside the title's room")
	end
	-- its ring (52) is taller than the title row: a box the title's height clips it, so it never reaches the header
	-- buttons above or the take's figures below
	ok(e and e.emblemBox and e.emblemBox:DoesClipChildren(), "the Earnings emblem in a clip box")
	if e and e.emblemBox then
		eq(e.emblem:GetParent(), e.emblemBox, "the emblem's host in the clip box")
		ok(e.emblemBox:GetTop() <= e.title:GetTop() + 0.01 and e.emblemBox:GetBottom() >= e.title:GetBottom() - 0.01,
			"the clip box within the title's row")
	end
	T.clean(w)
end)
