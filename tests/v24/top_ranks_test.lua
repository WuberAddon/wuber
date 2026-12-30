-- Wuber 2.9.2: Top Ranks V2 (11 new tiers, rungs 6..16, 2,000..99,999 verified summons; gold from rung 9 / 5,000+).
-- Covers: all 11 thresholds (below/at/above), gold boundary (4,999 non-gold vs 5,000 gold), >= 99,999 cap,
-- FX.TitleForRung / FX.TitleEmblem / 1024x512 title_emblems_top.tga, Reduce motion still frame,
-- rider row / Confirm / over-head nameplate while selling, VIG & Founder precedence,
-- Map pins, Driver Console, Trophy Shelf, DRIVE_RANK pop-up & brag grammar for all 11 titles, and all 9 locales.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, S, test, eq, ok = T.H, T.S, T.test, T.eq, T.ok

local ROOT = T.dir .. "/../"
local FX_DIR = ROOT .. "Wuber/Media/fx/"

local TOP_STEPS = {
	{ rung = 6,  at = 2000,  prev = 1999,  after = 2001,   title = "Been Busy, Mate?",     id = "night_shift",    first = 0,   nextAt = 3000,  gold = false, brag = "[Wuber] Bob has summoned 2,000 riders and Been Busy, Mate?" },
	{ rung = 7,  at = 3000,  prev = 2999,  after = 3001,   title = "2 Mins Away",           id = "surge_pricing",  first = 10,  nextAt = 4000,  gold = false, brag = "[Wuber] Bob has summoned 3,000 riders and is 2 Mins Away." },
	{ rung = 8,  at = 4000,  prev = 3999,  after = 4001,   title = "Free Mints",            id = "five_stars",     first = 20,  nextAt = 5000,  gold = false, brag = "[Wuber] Bob has summoned 4,000 riders and has Free Mints." },
	{ rung = 9,  at = 5000,  prev = 4999,  after = 5001,   title = "Knows a Shortcut",      id = "rift_captain",   first = 30,  nextAt = 10000, gold = true,  brag = "[Wuber] Bob has summoned 5,000 riders and Knows a Shortcut." },
	{ rung = 10, at = 10000, prev = 9999,  after = 10001,  title = "Card Machine's Broken", id = "shard_baron",    first = 40,  nextAt = 20000, gold = true,  brag = "[Wuber] Bob has summoned 10,000 riders and the Card Machine's Broken." },
	{ rung = 11, at = 20000, prev = 19999, after = 20001,  title = "High Mileage",          id = "portal_tycoon",  first = 50,  nextAt = 30000, gold = true,  brag = "[Wuber] Bob has summoned 20,000 riders and reached High Mileage." },
	{ rung = 12, at = 30000, prev = 29999, after = 30001,  title = "Epic Wuber Driver",     id = "closet_captain", first = 60,  nextAt = 40000, gold = true,  brag = "[Wuber] Bob has summoned 30,000 riders and is now an Epic Wuber Driver." },
	{ rung = 13, at = 40000, prev = 39999, after = 40001,  title = "The Dispatcher",        id = "grand_summoner", first = 70,  nextAt = 50000, gold = true,  brag = "[Wuber] Bob has summoned 40,000 riders and is now The Dispatcher." },
	{ rung = 14, at = 50000, prev = 49999, after = 50001,  title = "Lord of the Rift",      id = "rift_lord",      first = 80,  nextAt = 75000, gold = true,  brag = "[Wuber] Bob has summoned 50,000 riders and is now Lord of the Rift." },
	{ rung = 15, at = 75000, prev = 74999, after = 75001,  title = "Cosmic Cabbie",         id = "astral_cablord", first = 90,  nextAt = 99999, gold = true,  brag = "[Wuber] Bob has summoned 75,000 riders and is now a Cosmic Cabbie." },
	{ rung = 16, at = 99999, prev = 99998, after = 100000, title = "Literally Uber",        id = "owns_fleet",     first = 100, nextAt = nil,   gold = true,  brag = "[Wuber] Bob has summoned 99,999 riders and is Literally Uber." },
}

local function texName(o) return tostring((o and S[o] and S[o].texture) or "") end

local function textRegion(client, want, top)
	for _, o in ipairs(client.widgets) do
		local s = S[o]
		if s.otype == "FontString" and s.text == want and H.visible(o) then
			local p = o
			while top and p and p ~= top do p = p:GetParent() end
			if p then return o end
		end
	end
	return nil
end

local function tgaInfo(path)
	local t = T.readFile(path)
	if not t or #t < 18 then return nil end
	local w = t:byte(13) + t:byte(14) * 256
	local h = t:byte(15) + t:byte(16) * 256
	local idLen, kind, bpp, alphaBits = t:byte(1), t:byte(3), t:byte(17), t:byte(18) % 16
	return { raw = t, w = w, h = h, idLen = idLen, kind = kind, bpp = bpp, alphaBits = alphaBits }
end

local function cellSlice(tga, cellIdx, cols)
	-- Uncompressed 32-bit TGA (bottom-up or top-down): extract 64x64 cell bytes for frame comparison
	if tga.kind ~= 2 then return nil end
	cols = cols or 16
	local col, row = cellIdx % cols, math.floor(cellIdx / cols)
	local topOrigin = math.floor(tga.raw:byte(18) / 32) % 2 == 1
	local off = 18 + tga.idLen
	local out = {}
	for y = 0, 63 do
		local gy = row * 64 + y
		local py = topOrigin and gy or (tga.h - 1 - gy)
		local s0 = off + (py * tga.w + col * 64) * 4 + 1
		out[#out + 1] = tga.raw:sub(s0, s0 + 64 * 4 - 1)
	end
	return table.concat(out)
end

---------------------------------------------------------------------------
-- 1. Thresholds (below/at/above), gold boundary, >= 99999 cap, DR.RankInfo
---------------------------------------------------------------------------

test("v292 top ranks: all 11 new thresholds (below/at/above), gold boundary 4999/5000, cap >= 99999", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W, DR = d.W, d.W.Drive

	eq(#W.RANKS, 16, "16 total driver ranks (5 base + 11 v2)")
	eq(W.TOP_RANK_RUNG, 9, "gold top ranks start at rung 9 (5,000)")
	eq(W.IsTopRank(0), false, "0 is not top rank")
	eq(W.IsTopRank(1000), false, "1000 (Has The Knowledge) is not top rank")
	eq(W.IsTopRank(2000), false, "2000 (Been Busy, Mate?) is not gold top rank")
	eq(W.IsTopRank(3000), false, "3000 (2 Mins Away) is not gold top rank")
	eq(W.IsTopRank(4000), false, "4000 (Free Mints) is not gold top rank")
	eq(W.IsTopRank(4999), false, "4999 (Free Mints, rung 8) is NOT top rank / NOT gold")
	eq(W.IsTopRank(5000), true, "5000 (Knows a Shortcut, rung 9) IS top rank / IS gold")
	eq(W.IsTopRank(nil), false, "nil is not top rank")

	for _, step in ipairs(TOP_STEPS) do
		-- One below threshold
		local pr, _, pn = W.RankOf(step.prev)
		eq(pr, step.rung - 1, step.prev .. ": previous rung")
		eq(pn, step.at, step.prev .. ": nextAt points to " .. step.at)
		eq(W.IsTopRank(step.prev), step.rung - 1 >= 9, step.prev .. ": IsTopRank")

		-- Exact threshold
		local r, title, nxt = W.RankOf(step.at)
		eq(r, step.rung, step.at .. ": rung " .. step.rung)
		eq(title, step.title, step.at .. ": title " .. step.title)
		eq(nxt, step.nextAt, step.at .. ": nextAt")
		eq(W.IsTopRank(step.at), step.gold, step.at .. ": IsTopRank matches gold=" .. tostring(step.gold))

		-- One above threshold
		local ar, atitle, anxt = W.RankOf(step.after)
		eq(ar, step.rung, step.after .. ": stays on rung " .. step.rung)
		eq(atitle, step.title, step.after .. ": title " .. step.title)
		eq(anxt, step.nextAt, step.after .. ": nextAt")
		eq(W.IsTopRank(step.after), step.gold, step.after .. ": IsTopRank matches gold")

		W.Char().rank = { n = step.at, seen = {} }
		local info = DR.RankInfo()
		eq(info.n, step.at, "RankInfo.n at " .. step.at)
		eq(info.rung, step.rung, "RankInfo.rung at " .. step.at)
		eq(info.title, step.title, "RankInfo.title at " .. step.at)
		eq(info.nextAt, step.nextAt, "RankInfo.nextAt at " .. step.at)
		eq(info.toNext, step.nextAt and (step.nextAt - step.at) or nil, "RankInfo.toNext at " .. step.at)
	end

	-- Explicit >= 99999 cap check (99999 and 100000 both -> rung 16 Literally Uber, nextAt == nil)
	for _, n in ipairs({ 99999, 100000, 150000 }) do
		local r, title, nxt = W.RankOf(n)
		eq(r, 16, n .. " stays at rung 16")
		eq(title, "Literally Uber", n .. " title is Literally Uber")
		eq(nxt, nil, n .. " nextAt is nil")
		eq(W.IsTopRank(n), true, n .. " is top rank")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. FX sheet (1024x512, 16 cols), TitleForRung, TitleEmblem, Reduce motion, VIG & Founder
---------------------------------------------------------------------------

test("v292 top ranks: 1024x512 title_emblems_top.tga on disk, FX.TitleForRung, FX.TitleEmblem, Reduce motion and VIG/Founder precedence", function()
	local g = tgaInfo(FX_DIR .. "title_emblems_top.tga")
	ok(g, "Wuber/Media/fx/title_emblems_top.tga exists")
	if g then
		eq(g.w, 1024, "sheet width 1024")
		eq(g.h, 512, "sheet height 512")
		eq(g.bpp, 32, "32-bit RGBA")
		eq(g.alphaBits, 8, "8 alpha bits")
		ok(g.kind == 2 or g.kind == 10, "true colour TGA")
		if g.kind == 2 then
			for _, step in ipairs(TOP_STEPS) do
				local f0 = cellSlice(g, step.first, 16)
				local f5 = cellSlice(g, step.first + 5, 16)
				ok(f0 and f5 and #f0 == 64 * 64 * 4, step.id .. ": cell bytes present")
				ok(f0 ~= f5, step.id .. ": shine frame 5 differs from still frame 0")
			end
		end
	end

	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, FX = r.W, r.W.FX

	local sh = FX.SheetInfo("title_emblems_top")
	ok(sh, "title_emblems_top sheet registered")
	eq(sh.w, 1024) eq(sh.h, 512) eq(sh.cell, 64) eq(sh.cols, 16) eq(sh.blend, "BLEND")
	eq(#FX.TITLE_IDS, 17, "17 TITLE_IDS (16 driver rungs + founder last)")
	eq(FX.TITLE_IDS[17], "founder", "founder sits last")

	for _, step in ipairs(TOP_STEPS) do
		eq(FX.TitleForRung(step.rung, false), step.id, "TitleForRung(" .. step.rung .. ")")
		eq(FX.TitleForRung(step.rung, true), "founder", "Founder wins at rung " .. step.rung)
		eq(FX.TitleSheet(step.id), "title_emblems_top", step.id .. " TitleSheet is title_emblems_top")
		local b = FX.BookInfo("title_" .. step.id)
		ok(b, "book title_" .. step.id .. " exists")
		eq(b.sheet, "title_emblems_top", step.id .. " uses title_emblems_top")
		eq(b.first, step.first, step.id .. " first frame")
		eq(b.count, 10, step.id .. " 10 frames")
		eq(b.still, 0, step.id .. " still frame 0")
		eq(b.fps, 12, step.id .. " 12 fps")
		eq(b.loop, true, step.id .. " loops")
		-- rungs 1..5 have their gold medals in marks_gold, the top ladder in a sheet of its own
		eq((FX.BookInfo("title_" .. step.id .. "_gold") or {}).sheet, "title_emblems_top_gold", step.id .. "'s gold medal has its own sheet")
	end
	for _, baseId in ipairs({ "learner", "cabbie", "black_cab", "chauffeur", "knowledge", "founder" }) do
		eq(FX.TitleSheet(baseId), "title_emblems", baseId .. " TitleSheet is title_emblems")
	end
	eq(FX.TitleSheet("no_such"), nil, "unknown TitleSheet returns nil")
	eq(FX.TitleForRung(99, false), "owns_fleet", "clamps high rung to #W.RANKS (owns_fleet), never founder")

	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(200, 200)
	host:SetPoint("CENTER")
	host:Show()

	-- Reduce motion: top-tier emblem holds still on frame 0 with 0 live flipbooks
	W.db.fx, W.db.reduceMotion = nil, true
	FX.Refresh()
	eq(FX.Mode(), "off", "Reduce motion sets FX.Mode to off")
	local te = FX.TitleEmblem(host, 26, 26)
	te:SetPoint("CENTER")
	te:SetTitle("owns_fleet", false)
	ok(te:IsShown(), "top-tier TitleEmblem shows")
	ok(texName(te.emblem.tex):lower():find("title_emblems_top", 1, true), "uses title_emblems_top texture")
	eq(te.emblem.pos, 0, "Reduce motion starts at still frame 0")
	eq(FX.Stats().live, 0, "Reduce motion runs 0 live flipbooks")
	w:advance(0.8)
	eq(te.emblem.pos, 0, "Reduce motion stays on still frame 0")

	-- Full FX: top-tier emblem steps through its 10 shine frames
	W.db.reduceMotion = false
	FX.Refresh()
	eq(FX.Mode(), "full", "Full FX restored")
	w:advance(0.4)
	ok(te.emblem.pos > 0, "Full FX animates top-tier shine frames")

	-- VIG gold flag on rung 2 still uses marks_gold, rungs 6..16 have their own gold sheet, and founder keeps title_emblems
	te:SetTitle("cabbie", true)
	ok(texName(te.emblem.tex):lower():find("marks_gold", 1, true), "VIG keeps marks_gold on rung 2")
	for rung = 1, 16 do -- a VIG's medal is gold at every rank, not only up to 2,000 summons
		local id = FX.TitleForRung(rung)
		local usual, gold = FX.BookInfo("title_" .. id), FX.BookInfo("title_" .. id .. "_gold")
		ok(gold, "rank " .. rung .. " has a gold medal")
		te:SetTitle(id, true)
		ok(texName(te.emblem.tex):lower():find(rung <= 5 and "marks_gold" or "title_emblems_top_gold", 1, true), "rank " .. rung .. " shows it for a VIG")
		te:SetTitle(id, false)
		ok(not texName(te.emblem.tex):lower():find("gold", 1, true), "rank " .. rung .. " without VIG keeps the usual medal")
		if rung > 5 then eq(gold.first .. "/" .. gold.count .. "/" .. gold.fps, usual.first .. "/" .. usual.count .. "/" .. usual.fps, "rank " .. rung .. ": the same run of pictures") end
	end
	local gs = tgaInfo(FX_DIR .. "title_emblems_top_gold.tga")
	ok(gs, "the gold sheet is there")
	te:SetTitle("founder", true)
	ok(texName(te.emblem.tex):lower():find("title_emblems", 1, true) and not texName(te.emblem.tex):lower():find("title_emblems_top", 1, true), "founder keeps founder crest")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. Rider row (Cards.lua) & Confirm card (Confirm.lua): 4999 non-gold vs 5000+ gold
---------------------------------------------------------------------------

test("v292 top ranks: rider row and Confirm card gold boundary (4999 white/muted vs 5000/99999 gold) and founder precedence", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot("Bob Stone", { spot = "Undercity", class = "WARLOCK" })
	w:addBot("Cal Reed", { spot = "Ratchet", class = "WARLOCK" })
	w:addBot("Dan Moss", { spot = "Gadgetzan", class = "WARLOCK" })
	w:addBot(T.ANITA, { spot = "Booty Bay", class = "WARLOCK" })
	T.settle(w)
	local W = r.W
	local t0 = W.Now()

	W.drivers["bob stone"] = {
		name = "Bob Stone", key = "bob stone", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Bob's Portals", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "star", rank = 5000,
	}
	W.drivers["cal reed"] = {
		name = "Cal Reed", key = "cal reed", dest = "Ratchet", price = 5000, state = "open", team = 3,
		service = "Cal's Rides", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "bolt", rank = 4999,
	}
	W.drivers["dan moss"] = {
		name = "Dan Moss", key = "dan moss", dest = "Gadgetzan", price = 5000, state = "open", team = 3,
		service = "Dan's Fleet", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "flame", rank = 99999,
	}
	W.drivers[W.Key(T.ANITA)] = {
		name = T.ANITA, key = W.Key(T.ANITA), dest = "Booty Bay", price = 5000, state = "open", team = 3,
		service = "Anita's Rides", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "skull", rank = 99999,
	}
	W.Fire("DRIVERS")
	W.UI.Toggle(true)
	W.UI.Show("home")
	w:advance(1)
	W.UI.Refresh(true)

	local cards = W.UI.state.cards
	local bobRow = cards["bob stone"]
	local calRow = cards["cal reed"]
	local danRow = cards["dan moss"]
	local founderRow = cards[W.Key(T.ANITA)]
	ok(bobRow and calRow and danRow and founderRow, "all four driver rows built")

	-- Cal (4,999 -> Free Mints, rung 8): NOT gold! White name, muted chip, five_stars badge from title_emblems_top
	eq(calRow.title.wuberColor, "white", "4999 (Free Mints) driver row name stays white")
	ok(calRow.tip():find("Free Mints: 4999 verified summons", 1, true), "4999: the tooltip has the title and the count")
	eq(calRow.medal and calRow.medal.titleId, "five_stars", "4999 row medal is five_stars")
	ok(texName(calRow.medal.emblem.tex):lower():find("title_emblems_top", 1, true), "4999 medal draws from title_emblems_top")

	-- Bob (5,000 -> Knows a Shortcut, rung 9): GOLD begins here! Gold name, gold chip, rift_captain badge
	eq(bobRow.title.wuberColor, "gold", "5000 (Knows a Shortcut) driver row name is gold")
	ok(bobRow.tip():find("Knows a Shortcut: 5000 verified summons", 1, true), "5000: the tooltip has the title and the count")
	ok(bobRow.medal and bobRow.medal:IsShown(), "5000 medal shows on row")
	eq(bobRow.medal.titleId, "rift_captain", "row medal matches Knows a Shortcut")
	ok(texName(bobRow.medal.emblem.tex):lower():find("title_emblems_top", 1, true), "row medal draws from title_emblems_top")

	-- Dan (99,999 -> Literally Uber, rung 16): GOLD name, gold chip, owns_fleet badge
	eq(danRow.title.wuberColor, "gold", "99999 (Literally Uber) driver row name is gold")
	ok(danRow.tip():find("Literally Uber: 99999 verified summons", 1, true), "99999: the tooltip has the title and the count")
	eq(danRow.medal and danRow.medal.titleId, "owns_fleet", "row medal matches Literally Uber")

	-- Founder (99,999): founder crest wins over owns_fleet medal
	eq(founderRow.medal and founderRow.medal.titleId, "founder", "founder crest wins on driver row even at 99,999")

	-- Confirm card for Bob (5,000, rung 9): gold name, rift_captain medal, gold rank chip
	W.UI.Show("confirm", "bob stone")
	w:advance(1)
	W.UI.Refresh(true)
	local conf = W.UI.state.screens.confirm
	local card = conf and conf.card
	ok(card, "Confirm card built")
	-- (3.0.0: "fare" is the look's gold for words; the medal and the rank stand under the driver)
	eq(card.name.wuberColor, "fare", "Confirm driver name is gold at 5,000")
	-- (3.0.0: a rank as long as this one says it alone: its medal would push Block driver to a second line. The medal is set all the same, and shows
	-- beside the shorter rank below)
	ok(not H.visible(conf.medal) and H.visible(conf.block), "the long rank stands without its medal, Block driver beside it")
	local rk, bl = H.rect(conf.rank), H.rect(conf.block)
	ok(math.abs(rk.b + rk.h / 2 - bl.b - bl.h / 2) < 1, "on one line")
	eq(conf.medal.art.titleId, "rift_captain", "Confirm medal is rift_captain")
	ok(H.visible(conf.rank), "Confirm shows rank chip")
	eq(conf.rank.colour, "fare", "Confirm rank chip is gold at 5,000")
	eq(conf.rank.label:GetText(), "Knows a Shortcut · 5000", "Confirm rank chip text")

	-- Switch Confirm to Cal (4,999, rung 8): resets name to white, chip to muted, medal to five_stars
	W.UI.Show("confirm", "cal reed")
	w:advance(1)
	W.UI.Refresh(true)
	eq(card.name.wuberColor, "white", "Confirm driver name resets to white at 4,999")
	eq(conf.rank.colour, "muted", "Confirm rank chip resets to muted at 4,999")
	eq(conf.medal.art.titleId, "five_stars", "Confirm medal switches to five_stars")
	ok(H.visible(conf.medal), "Confirm shows the medal beside a rank with room for it")

	-- Switch Confirm to Founder (99,999): founder crest wins
	W.UI.Show("confirm", W.Key(T.ANITA))
	w:advance(1)
	W.UI.Refresh(true)
	eq(conf.medal.art.titleId, "founder", "Confirm founder crest wins even at 99,999")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. Over-head nameplate while selling (Nameplates.lua): 4999 no gold plate vs 5000+ gold plate
---------------------------------------------------------------------------

test("v292 top ranks: over-head nameplate boundary 4999 vs 5000/99999, Reduce motion, combat/instance/precedence rules", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot(T.BOB, { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot("Dan Moss", { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot(T.CAL, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local W, P = r.W, r.W.Plates
	local bob, dan, anita, cal = W.Key(T.BOB), "dan moss", W.Key(T.ANITA), W.Key(T.CAL)
	local sentBefore = #(w.addonLog or {})

	-- Dan selling at 4,999 (Five Stars, rung 8): NOT top rank, NO gold nameplate
	W.drivers[dan] = { name = "Dan Moss", key = dan, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "bolt", rank = 4999 }
	-- Bob selling at 5,000 (Rift Captain, rung 9): gold over-head nameplate begins here
	W.drivers[bob] = { name = T.BOB, key = bob, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "bolt", rank = 5000 }
	-- Anita (Founder) selling with 99,999: Founder crown wins
	W.drivers[anita] = { name = T.ANITA, key = anita, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "skull", rank = 99999 }
	-- Cal (VIG) selling with 99,999: VIG gold crown wins
	W.drivers[cal] = { name = T.CAL, key = cal, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "star", rank = 99999 }
	local origVig = W.IsVig
	W.IsVig = function(k) return k == cal or (origVig and origVig(k)) end -- stub: Cal is a VIG: (3.0.0) that changes nothing over the head

	-- Boundary check: 4,999 gets plain driver badge, NOT toprank
	local kindD, whatD = P.LookFor(dan)
	eq(kindD, "badge", "4999 selling driver gets ordinary badge, not gold toprank")
	eq(whatD, "bolt", "4999 driver keeps regular badge")
	local unitD = r:showPlate("Dan Moss", { force = true })
	eq(P.TopRankHolder(unitD), nil, "4999 selling driver gets NO gold toprank nameplate holder")
	local tipD, dr, dg, db = P.TooltipLine(dan)
	ok(tipD and not tipD:find("title_emblems_top", 1, true), "4999 tooltip does not use gold top-rank icon")
	ok(db and db > 0.9, "4999 tooltip stays violet, not gold")

	-- 5,000 gets toprank (Rift Captain)
	local kindB, whatB = P.LookFor(bob)
	eq(kindB, "toprank", "5000 selling driver gets toprank plate look")
	eq(whatB, "rift_captain", "toprank title id matches Rift Captain at 5,000")
	eq(P.LookFor(anita), "crown", "Founder crown wins over top-rank nameplate")
	eq(P.LookFor(cal), "toprank", "a VIG's top rank shows over the head, no crown")

	-- Tooltip line at 99,999 (Owns the Fleet) uses 1024:512 sheet coords, title, and gold colour
	W.drivers[bob].rank = 99999
	local kindMax, whatMax = P.LookFor(bob)
	eq(kindMax, "toprank", "99999 selling driver gets toprank plate look")
	eq(whatMax, "owns_fleet", "99999 title id matches owns_fleet")
	local tipText, tr, tg, tb = P.TooltipLine(bob)
	ok(tipText and tipText:find("title_emblems_top:14:14:0:0:1024:512:", 1, true), "tooltip line uses 1024:512 title_emblems_top icon")
	ok(tipText and tipText:find("Literally Uber", 1, true), "tooltip line includes Literally Uber")
	ok(tr and tr > 0.9 and tg > 0.7 and tb < 0.3, "tooltip line is gold")

	-- Show friendly nameplate: top-rank badge + gold driver name appears, no Scale animations
	local unit = r:showPlate(T.BOB, { force = true })
	local holder = P.TopRankHolder(unit)
	ok(holder and holder:IsShown(), "toprank holder shows over friendly nameplate")
	ok(holder.emblem and texName(holder.emblem.tex):lower():find("title_emblems_top", 1, true), "holder emblem uses title_emblems_top")
	-- (3.0: the gold of the look's dark plate; the theme's own is the brown of a price in a light theme)
	local nr, ng, nb = holder.name:GetTextColor()
	local gr, gg, gb = W.Theme.RGB(W.Theme.Look("island.tag"))
	eq(("%.3f %.3f %.3f"):format(nr, ng, nb), ("%.3f %.3f %.3f"):format(gr, gg, gb), "holder driver name in the look's gold")
	ok(nr > 0.9 and ng > 0.7 and nb < 0.3, "which is gold")
	eq(holder:GetScale(), 1, "holder fixed at scale 1 (no Scale animation on text)")

	-- Reduce motion: holder emblem stays still at frame 0
	W.db.reduceMotion = true
	W.FX.Refresh()
	holder.emblem:Refresh()
	local p0 = holder.emblem.pos
	w:advance(0.6)
	eq(holder.emblem.pos, p0, "nameplate top-rank badge holds still under Reduce motion")
	W.db.reduceMotion = false
	W.FX.Refresh()

	-- Combat hides the toprank holder; leaving combat restores it
	r.env.InCombatLockdown = function() return true end
	r:fire("PLAYER_REGEN_DISABLED")
	ok(not holder:IsShown(), "combat hides toprank nameplate holder")
	r.env.InCombatLockdown = function() return false end
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.5)
	ok(P.TopRankHolder(unit) ~= nil, "leaving combat restores toprank nameplate holder")

	-- Inside an instance: toprank nameplate holder is suppressed
	local origInst = W.InInstance
	W.InInstance = function() return true end -- stub: simulate instance entry to prove nameplate suppression
	P.Sweep()
	eq(P.TopRankHolder(unit), nil, "instance hides toprank nameplate holder")
	W.InInstance = origInst
	P.Sweep()
	ok(P.TopRankHolder(unit) ~= nil, "outside instance toprank nameplate holder shows again")

	-- Busy (still selling): keeps toprank look and MarkTop height; paused / closed drops it
	W.drivers[bob].state = "busy"
	W.Fire("DRIVERS")
	ok(P.TopRankHolder(unit) ~= nil, "busy selling driver keeps toprank nameplate holder")
	ok(P.MarkTop(bob) >= 28, "MarkTop reserves height for toprank holder")
	W.drivers[bob].state = "paused"
	W.Fire("DRIVERS")
	w:advance(1.1) -- (3.0.3: the marks follow the drivers once a second)
	eq(P.TopRankHolder(unit), nil, "paused driver loses toprank nameplate holder")
	W.drivers[bob].state = "closed"
	W.Fire("DRIVERS")
	w:advance(1.1)
	eq(P.TopRankHolder(unit), nil, "closed/non-selling driver gets no toprank nameplate holder")
	W.drivers[bob].state = "open"
	W.Fire("DRIVERS")
	w:advance(1.1)
	ok(P.TopRankHolder(unit) ~= nil, "re-opened driver regains toprank nameplate holder")

	-- No new network messages were sent for any of this
	eq(#(w.addonLog or {}), sentBefore, "zero new network messages sent")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 5. Map pins, Driver Console, Trophy Shelf, all 11 DRIVE_RANK brags, 9 Locales
---------------------------------------------------------------------------

test("v292 top ranks: Map pin, Driver Console, Trophy Shelf, all 11 DRIVE_RANK pop-ups & brags, and 9 locales", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.BOB, { spot = "Undercity" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	-- 5a. Map pin: 4999 gets no gold rim / no top medal; 5000 gets gold rim + rift_captain; 99999 gets owns_fleet; founder keeps crown
	local Pins = r.W.Mod("UI.Map.Pins")
	local MapBase = r.W.Mod("UI.Map.Base")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(400, 400)
	parent:Show()
	local pin = Pins.NewPin(parent)
	local row = { key = "bob stone", name = "Bob Stone", dest = "Undercity", price = 5000, state = "open", team = 3, badge = "bolt", rank = 4999 }
	r.W.drivers["bob stone"] = row
	Pins.Paint(pin, row, false, 0.5, false)
	eq(pin.topMedalId, nil, "4999 map pin has no gold top medal")
	ok(pin.rimSet ~= "opengold", "4999 map pin rim is NOT gold")

	row.rank = 5000
	Pins.Paint(pin, row, false, 0.5, false)
	eq(pin.rimSet, "opengold", "5000 map pin rim is gold")
	eq(pin.topMedalId, "rift_captain", "5000 map pin shows rift_captain top medal")
	ok(pin.topMedals and pin.topMedals.rift_captain and pin.topMedals.rift_captain:IsShown(), "5000 map pin top medal shown")

	row.rank = 99999
	Pins.Paint(pin, row, false, 0.5, false)
	eq(pin.rimSet, "opengold", "99999 map pin rim is gold")
	ok(pin.auraRing and pin.auraRing.gold == true, "map pin aura ring is gold")
	eq(pin.topMedalId, "owns_fleet", "99999 map pin shows owns_fleet top medal")
	ok(pin.topMedals and pin.topMedals.owns_fleet and pin.topMedals.owns_fleet:IsShown(), "99999 map pin top medal shown")
	-- Founder pin keeps crown, no top medal override
	Pins.Paint(pin, row, false, 1, true)
	eq(pin.topMedalId, nil, "founder map pin hides top medal so founder crown wins")

	-- 5b. Driver Console (wide): 4999 stays white, 5000+ turns gold
	d.W.Char().rank = { n = 4999, seen = {} }
	d.wide = true
	d.W.db.coach = true
	d.W.UI.WindowWide(true)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	d.W.Driver.RefreshNow()
	-- (3.0.0: the title on a line of its own, the count under it in the same card; the look's gold is its token "fare")
	local function titleOver(count, title)
		local under = textRegion(d, (count:gsub(" · ", "\n"))) -- (the way to the next title on a line of its own)
		for _, r in ipairs(under and { under:GetParent():GetRegions() } or {}) do
			if r.GetText and r:GetText() == title and H.visible(r) then return r end
		end
	end
	local rankFs4999 = titleOver("4999 summons · 1 to Knows a Shortcut", "Free Mints")
	ok(rankFs4999, "Console displays Free Mints progress at 4,999")
	if rankFs4999 then eq(rankFs4999.wuberColor, "white", "Console text at 4,999 stays white (not gold)") end

	d.W.Char().rank = { n = 5000, seen = {} }
	d.W.Driver.RefreshNow()
	local rankFs5000 = titleOver("5000 summons · 5000 to Card Machine's Broken", "Knows a Shortcut")
	ok(rankFs5000, "Console displays Knows a Shortcut progress at 5,000")
	if rankFs5000 then eq(rankFs5000.wuberColor, "fare", "Console text at 5,000 turns gold") end

	-- 5c. Trophy Shelf: all 16 driver titles listed, rungs 6..16 point to title_emblems_top; 8 earned white, 9 earned gold, 16 muted
	r.W.Char().rank = { n = 5000, seen = {} }
	r.W.UI.Toggle(true)
	r.W.UI.SelectTab("Trips")
	r.W.UI.OpenShelf()
	w:advance(1)
	local _, shelfRows = r.W.UI.ShelfFrame()
	local byId = {}
	for _, sr in ipairs(shelfRows) do if sr:IsShown() and sr.item then byId[sr.item.id] = sr end end
	ok(byId.title6 and byId.title8 and byId.title9 and byId.title16, "Trophy Shelf shows rungs 6, 8, 9 and 16")
	eq(byId.title8.earned, true, "Free Mints earned at 5,000")
	eq(byId.title8.name.wuberColor, "white", "earned non-gold tier (rung 8) stays white on Trophy Shelf")
	eq(byId.title9.earned, true, "Knows a Shortcut earned at 5,000")
	eq(byId.title9.name.wuberColor, "fare", "earned gold tier (rung 9) is gold on Trophy Shelf")
	eq(byId.title16.earned, false, "Literally Uber not earned at 5,000")
	eq(byId.title16.name.wuberColor, "quiet", "unearned top tier stays quiet on Trophy Shelf")
	ok(texName(byId.title6.tile):lower():find("title_emblems_top", 1, true), "Shelf rung 6 uses title_emblems_top")
	ok(texName(byId.title16.tile):lower():find("title_emblems_top", 1, true), "Shelf rung 16 uses title_emblems_top")

	-- 5d. DRIVE_RANK milestone pop & guild brag grammar for ALL 11 v2 titles
	w:player(T.BOB).guild = "Portal Guild"
	d.W.UI.Toggle(false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(3)
	local claim = d.W.UI.state.pop
	ok(claim and H.visible(claim) and claim.arg.view == "claim", "the Pioneer claim is said first")
	d:clickOn(claim.x)
	w:advance(1)
	for idx, step in ipairs(TOP_STEPS) do
		d.W.Char().rank = { n = step.at, seen = {} }
		d.W.Fire("DRIVE_RANK", step.at, step.rung, step.title, true)
		w:advance(1)
		-- (3.0.0) the open window says it in a line; a click on the line brings the card
		local line = d.W.UI.state.pop
		ok(line and H.visible(line) and line.arg.view == "title", step.title .. ": the window says it")
		d:clickOn(line)
		w:advance(1)
		local head = textRegion(d, step.title, d.W.UI.state.rankCard)
		ok(head, "New title pop card shows " .. step.title)
		if head then
			eq(head.wuberColor, step.gold and "gold" or "white", step.title .. ": heading colour matches gold=" .. tostring(step.gold))
		end
		local pill = textRegion(d, "Tell the guild")
		ok(pill, step.title .. ": shows Tell the guild share pill")
		if pill then
			d:clickOn(pill)
			eq(#(w.guildPosts or {}), idx, step.title .. ": guild brag post sent")
			eq(w.guildPosts[idx].text, step.brag, step.title .. ": brag grammar is natural English")
		end
		w:advance(1)
	end

	-- 5e. All 9 locale files translate all 11 v2 keys ABOVE 'No longer in the code' and drop unused 'Soul Conductor'
	local locales = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	for _, loc in ipairs(locales) do
		local raw = T.readFile(ROOT .. "Wuber/Locales/" .. loc .. ".lua")
		ok(raw, loc .. ".lua readable")
		local marker = raw:find("No longer in the code", 1, true)
		ok(marker, loc .. ": has 'No longer in the code' marker")
		local active = raw:sub(1, marker - 1)
		ok(not raw:find('L%["Soul Conductor"%]'), loc .. ": unused v1 key 'Soul Conductor' removed")
		for _, step in ipairs(TOP_STEPS) do
			local esc = step.title:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
			local pat = 'L%["' .. esc .. '"%]%s*=%s*"([^"]+)"'
			local count = 0
			for tr in active:gmatch(pat) do
				count = count + 1
				ok(tr ~= "", loc .. ": non-empty translation for '" .. step.title .. "'")
			end
			eq(count, 1, loc .. ": exactly one active entry for '" .. step.title .. "' above marker")
		end
	end
	T.clean(w)
end)
