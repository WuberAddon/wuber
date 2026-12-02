-- The arcane fx pack, wired: every picked sheet is registered in W.FX with the grid its generator packs
-- (tools/make_fx.py --arcane, tools/fx_arcane.py --arcane2), every book's frames lie inside its sheet, and every
-- new effect stands still (no live flipbook, no screen effect) with effects off or Reduce motion on.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MEDIA = T.dir .. "/../Wuber/Media/fx/"

-- sheet -> w, h, cell (with the gutter), cols, blend: as the generators pack them
local GRIDS = {
	summon = { 1024, 512, 96, 10, "ADD" },          -- fx_arcane.py: pack_grid(fr, 10, 5, 96) placed in 1024x512
	dimensional_rift = { 512, 512, 84, 6, "ADD" },  -- make_fx.py: pack_arcane(dr_frames, 512, 512, 6, 84)
	wisp_swarm = { 512, 256, 84, 6, "ADD" },        -- pack_arcane(ws_frames, 512, 256, 6, 84)
	hourglass = { 512, 256, 64, 8, "BLEND" },       -- pack_arcane(hg_frames, 512, 256, 8, 64)
	title_emblems = { 512, 512, 64, 8, "BLEND" },   -- pack_arcane(te_frames, 512, 512, 8, 64)
	portal_key = { 512, 256, 64, 8, "BLEND" },      -- pack_arcane(pk_frames, 512, 256, 8, 64)
	soulshard = { 512, 256, 64, 8, "BLEND" },       -- fx_arcane.py: pack_grid(fr, 8, 4, 64)
	constellation = { 512, 128, 64, 8, "ADD" },     -- pack_grid(..., 8, 2, 64)
	arcane_tether = { 256, 512, 256, 1, "ADD" },    -- the strip/cap atlas (FX.Tether)
}

-- book -> sheet, first, count, fps (the wiring proposal)
local BOOKS = {
	summon_build = { "summon", 0, 24, 20 }, summon_loop = { "summon", 24, 16, 16 },
	dimensional_rift = { "dimensional_rift", 0, 32, 20 }, wisp_swarm = { "wisp_swarm", 0, 16, 18 },
	hourglass = { "hourglass", 0, 24, 12 }, portal_key = { "portal_key", 0, 24, 16 },
	soulshard = { "soulshard", 0, 32, 16 }, constellation = { "constellation", 0, 16, 16 },
	title_learner = { "title_emblems", 0, 10, 12 }, title_cabbie = { "title_emblems", 10, 10, 12 },
	title_black_cab = { "title_emblems", 20, 10, 12 }, title_chauffeur = { "title_emblems", 30, 10, 12 },
	title_knowledge = { "title_emblems", 40, 10, 12 }, title_founder = { "title_emblems", 50, 10, 12 },
}

local function tgaSize(path)
	local t = T.readFile(path)
	if not t or #t < 18 then return nil end
	return t:byte(13) + t:byte(14) * 256, t:byte(15) + t:byte(16) * 256
end

test("fx.arcane wired: every picked sheet is registered with its generator's grid and matches its file", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local FX = r.W.FX
	for name, g in pairs(GRIDS) do
		local s = FX.SheetInfo(name)
		ok(s, name .. " is registered")
		if s then
			eq(s.file, name, name .. " file")
			eq(s.w, g[1], name .. " width") eq(s.h, g[2], name .. " height")
			eq(s.cell, g[3], name .. " cell") eq(s.cols, g[4], name .. " cols")
			eq(s.blend, g[5], name .. " blend")
			ok(s.cols * s.cell <= s.w, name .. ": its columns fit across")
			local fw, fh = tgaSize(MEDIA .. name .. ".tga")
			eq(fw, s.w, name .. ".tga width on disk") eq(fh, s.h, name .. ".tga height on disk")
		end
	end
	for name, b in pairs(BOOKS) do
		local d = FX.BookInfo(name)
		ok(d, name .. " is a book")
		if d then
			eq(d.sheet, b[1], name .. " sheet") eq(d.first, b[2], name .. " first") eq(d.count, b[3], name .. " count")
			eq(d.fps, b[4], name .. " fps")
			local s = FX.SheetInfo(d.sheet)
			local rows = math.floor(s.h / s.cell)
			ok(d.first + d.count <= s.cols * rows, name .. "'s frames are inside the sheet")
		end
	end
	eq(#FX.TITLE_IDS, 6, "six title emblems")
	eq(FX.TitleForRung(1), "learner") eq(FX.TitleForRung(5), "knowledge") eq(FX.TitleForRung(3, true), "founder")
	ok(FX.Has("dimensional_rift"), "the rift plays as an effect")
	T.clean(w)
end)

local function makeAll(FX, parent)
	local made = {}
	for name in pairs(BOOKS) do made[#made + 1] = FX.Flipbook(parent, name, 32) end
	made[#made + 1] = FX.Tether(parent, 120, 18, "gold")
	return made
end

test("fx.arcane wired: every new effect stands still with effects off or Reduce motion on, and moves on Full", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local FX = W.FX
	local parent = W.UIParent or UIParent
	for _, how in ipairs({ "off", "reduce" }) do
		if how == "off" then W.db.fx = "off" else W.db.fx = nil; W.db.reduceMotion = true end
		FX.Refresh()
		eq(FX.Mode(), "off", how .. ": FX.Mode reads off")
		local made = makeAll(FX, parent)
		eq(#made, 15, how .. ": 14 books and the tether made")
		w:advance(1)
		eq(FX.Stats().live, 0, how .. ": no flipbook moves")
		for _, b in ipairs(made) do
			local p0 = b.pos
			w:advance(0.5)
			eq(b.pos, p0, how .. ": " .. tostring(b.name) .. " holds still")
		end
		eq(FX.Play("dimensional_rift", parent, { size = 100 }), nil, how .. ": the rift does not play")
		eq(FX.Fullscreen("dimensional_rift"), nil, how .. ": nor on the screen")
		for _, b in ipairs(made) do b:Hide() end
	end
	-- Full: they move (the overlays drawn again); the cap keeps it to MAX_LIVE
	W.db.fx, W.db.reduceMotion = nil, false
	FX.Refresh()
	eq(FX.Mode(), "full", "full")
	local made = { FX.Flipbook(parent, "hourglass", 32), FX.Flipbook(parent, "wisp_swarm", 32), FX.Tether(parent, 120, 18, "pulse") }
	w:advance(0.5)
	ok(made[1].pos > 0, "full: the hourglass turns")
	ok(made[2].pos > 0, "full: the wisps move")
	ok(FX.Stats().live >= 3 and FX.Stats().live <= 12, "full: live within MAX_LIVE (" .. FX.Stats().live .. ")")
	-- Light: decorations hold still and the overlays are not drawn
	W.db.fx = "light"
	FX.Refresh()
	local held = made[1].pos
	w:advance(0.5)
	eq(made[1].pos, held, "light: the hourglass holds still")
	T.clean(w)
end)
