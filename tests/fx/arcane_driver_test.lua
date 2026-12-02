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
