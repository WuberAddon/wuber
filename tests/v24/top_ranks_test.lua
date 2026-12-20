-- Wuber 2.9.2: New top driver ranks (rungs 6..11, 2,500..75,000 verified summons).
-- Covers: thresholds, FX.TitleForRung / FX.TitleEmblem / title_emblems_top.tga, Reduce motion still frame,
-- gold driver name & badge display on rider row / Confirm / over-head nameplate while selling,
-- VIG & Founder precedence, Map pins, Driver Console, Trophy Shelf, DRIVE_RANK pop-up, and all 9 locales.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, S, test, eq, ok = T.H, T.S, T.test, T.eq, T.ok

local ROOT = T.dir .. "/../"
local FX_DIR = ROOT .. "Wuber/Media/fx/"

local TOP_STEPS = {
	{ rung = 6,  at = 2500,  prev = 2499,  title = "Shard Baron",      id = "shard_baron",    first = 0,  nextAt = 5000  },
	{ rung = 7,  at = 5000,  prev = 4999,  title = "Rift Captain",     id = "rift_captain",   first = 10, nextAt = 10000 },
	{ rung = 8,  at = 10000, prev = 9999,  title = "Soul Conductor",   id = "soul_conductor", first = 20, nextAt = 25000 },
	{ rung = 9,  at = 25000, prev = 24999, title = "Portal Tycoon",    id = "portal_tycoon",  first = 30, nextAt = 50000 },
	{ rung = 10, at = 50000, prev = 49999, title = "Grand Summoner",   id = "grand_summoner", first = 40, nextAt = 75000 },
	{ rung = 11, at = 75000, prev = 74999, title = "Lord of the Rift", id = "rift_lord",      first = 50, nextAt = nil   },
}

local function texName(o) return tostring((o and S[o] and S[o].texture) or "") end

local function textRegion(client, want)
	for _, o in ipairs(client.widgets) do
		local s = S[o]
		if s.otype == "FontString" and s.text == want and H.visible(o) then return o end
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

local function cellSlice(tga, cellIdx)
	-- Uncompressed 32-bit TGA (bottom-up or top-down): extract 64x64 cell bytes for frame comparison
	if tga.kind ~= 2 then return nil end
	local col, row = cellIdx % 8, math.floor(cellIdx / 8)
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
-- 1. Thresholds, W.RankOf, W.IsTopRank, DR.RankInfo
---------------------------------------------------------------------------

test("v292 top ranks: all 6 new thresholds and boundaries in W.RankOf, W.IsTopRank and DR.RankInfo", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W, DR = d.W, d.W.Drive

	eq(#W.RANKS, 11, "11 total driver ranks")
	eq(W.TOP_RANK_RUNG, 6, "top ranks start at rung 6")
	eq(W.IsTopRank(0), false, "0 is not top rank")
	eq(W.IsTopRank(1000), false, "1000 (Has The Knowledge) is not top rank")
	eq(W.IsTopRank(2499), false, "2499 is not top rank")
	eq(W.IsTopRank(nil), false, "nil is not top rank")

	for _, step in ipairs(TOP_STEPS) do
		local pr, pt, pn = W.RankOf(step.prev)
		eq(pr, step.rung - 1, step.prev .. ": previous rung")
		eq(pn, step.at, step.prev .. ": nextAt points to " .. step.at)

		local r, title, nxt = W.RankOf(step.at)
		eq(r, step.rung, step.at .. ": rung " .. step.rung)
		eq(title, step.title, step.at .. ": title " .. step.title)
		eq(nxt, step.nextAt, step.at .. ": nextAt")
		eq(W.IsTopRank(step.at), true, step.at .. ": is top rank")

		W.Char().rank = { n = step.at, seen = {} }
		local info = DR.RankInfo()
		eq(info.n, step.at, "RankInfo.n at " .. step.at)
		eq(info.rung, step.rung, "RankInfo.rung at " .. step.at)
		eq(info.title, step.title, "RankInfo.title at " .. step.at)
		eq(info.nextAt, step.nextAt, "RankInfo.nextAt at " .. step.at)
		eq(info.toNext, step.nextAt and (step.nextAt - step.at) or nil, "RankInfo.toNext at " .. step.at)
	end

	-- Beacon field 22 carries 75,000 cleanly (within 1..99999 wire cap, no new messages)
	local r, title, nxt = W.RankOf(99999)
	eq(r, 11, "99999 stays at rung 11")
	eq(title, "Lord of the Rift", "99999 title")
	eq(nxt, nil, "99999 nextAt nil")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. FX sheet, TitleForRung, TitleEmblem, Reduce motion, VIG & Founder
---------------------------------------------------------------------------

test("v292 top ranks: title_emblems_top.tga on disk, FX.TitleForRung, FX.TitleEmblem, Reduce motion and VIG/Founder precedence", function()
	local g = tgaInfo(FX_DIR .. "title_emblems_top.tga")
	ok(g, "Wuber/Media/fx/title_emblems_top.tga exists")
	if g then
		eq(g.w, 512, "sheet width 512")
		eq(g.h, 512, "sheet height 512")
		eq(g.bpp, 32, "32-bit RGBA")
		eq(g.alphaBits, 8, "8 alpha bits")
		ok(g.kind == 2 or g.kind == 10, "true colour TGA")
		if g.kind == 2 then
			for _, step in ipairs(TOP_STEPS) do
				local f0 = cellSlice(g, step.first)
				local f5 = cellSlice(g, step.first + 5)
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
	eq(sh.w, 512) eq(sh.h, 512) eq(sh.cell, 64) eq(sh.cols, 8) eq(sh.blend, "BLEND")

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
		-- VIG marks_gold stays strictly separate (rungs 1..5 only; top tiers have no marks_gold twin)
		eq(FX.BookInfo("title_" .. step.id .. "_gold"), nil, step.id .. " has no marks_gold override")
	end
	eq(FX.TitleSheet("learner"), "title_emblems", "base rung TitleSheet is title_emblems")
	eq(FX.TitleSheet("founder"), "title_emblems", "founder TitleSheet is title_emblems")
	eq(FX.TitleSheet("no_such"), nil, "unknown TitleSheet returns nil")
	eq(FX.TitleForRung(99, false), "rift_lord", "clamps high rung to #W.RANKS, never founder")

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
	te:SetTitle("rift_lord", false)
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

	-- VIG gold flag on rung 2 still uses marks_gold, while rung 11 keeps title_emblems_top and founder keeps title_emblems
	te:SetTitle("cabbie", true)
	ok(texName(te.emblem.tex):lower():find("marks_gold", 1, true), "VIG keeps marks_gold on rung 2")
	te:SetTitle("rift_lord", true)
	ok(texName(te.emblem.tex):lower():find("title_emblems_top", 1, true), "top rank keeps title_emblems_top even with gold=true")
	te:SetTitle("founder", true)
	ok(texName(te.emblem.tex):lower():find("title_emblems", 1, true) and not texName(te.emblem.tex):lower():find("title_emblems_top", 1, true), "founder keeps founder crest")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. Rider row (Cards.lua) & Confirm card (Confirm.lua): gold name, badge, chip
---------------------------------------------------------------------------

test("v292 top ranks: rider row and Confirm card show gold name, top-tier badge, gold chip and reset cleanly", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot("Bob Stone", { spot = "Undercity", class = "WARLOCK" })
	w:addBot("Cal Reed", { spot = "Ratchet", class = "WARLOCK" })
	w:addBot(T.ANITA, { spot = "Booty Bay", class = "WARLOCK" })
	T.settle(w)
	local W = r.W
	local t0 = W.Now()

	W.drivers["bob stone"] = {
		name = "Bob Stone", key = "bob stone", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Bob's Portals", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "star", rank = 25000,
	}
	W.drivers["cal reed"] = {
		name = "Cal Reed", key = "cal reed", dest = "Ratchet", price = 5000, state = "open", team = 3,
		service = "Cal's Rides", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "bolt", rank = 50,
	}
	W.drivers[W.Key(T.ANITA)] = {
		name = T.ANITA, key = W.Key(T.ANITA), dest = "Booty Bay", price = 5000, state = "open", team = 3,
		service = "Anita's Rides", heard = t0, whisperAt = t0, via = "WHISPER", ver = "2.9.2", badge = "skull", rank = 75000,
	}
	W.Fire("DRIVERS")
	W.UI.Toggle(true)
	W.UI.Show("home")
	w:advance(1)
	W.UI.Refresh(true)

	local cards = W.UI.state.cards
	local bobRow = cards["bob stone"]
	local calRow = cards["cal reed"]
	local founderRow = cards[W.Key(T.ANITA)]
	ok(bobRow and calRow and founderRow, "all three driver rows built")

	-- Bob (25,000 -> Portal Tycoon): gold name, top-tier medal, gold rank chip
	eq(bobRow.title.wuberColor, "gold", "top-rank driver row name is gold")
	eq(bobRow.rankTone, "gold", "top-rank driver row chip is gold")
	eq(bobRow.rankText, "Portal Tycoon · 25000", "top-rank driver row chip text")
	ok(bobRow.medal and bobRow.medal:IsShown(), "top-rank medal shows on row")
	eq(bobRow.medal.titleId, "portal_tycoon", "row medal matches Portal Tycoon")
	ok(texName(bobRow.medal.emblem.tex):lower():find("title_emblems_top", 1, true), "row medal draws from title_emblems_top")

	-- Cal (50 -> Black Cab): ordinary white name, muted chip, base title_emblems sheet
	eq(calRow.title.wuberColor, "white", "lower-rank driver row name stays white")
	eq(calRow.rankTone, "muted", "lower-rank driver row chip stays muted")
	eq(calRow.medal and calRow.medal.titleId, "black_cab", "lower-rank row medal is black_cab")

	-- Founder (75,000): founder crest wins over rift_lord medal
	eq(founderRow.medal and founderRow.medal.titleId, "founder", "founder crest wins on driver row even at 75,000")

	-- Confirm card for Bob (top rank): gold name, top-tier medal, gold rank chip
	W.UI.Show("confirm", "bob stone")
	w:advance(1)
	W.UI.Refresh(true)
	local conf = W.UI.state.screens.confirm
	local card = conf and conf.card
	ok(card, "Confirm card built")
	eq(card.service.wuberColor, "gold", "Confirm driver name is gold for top rank")
	ok(card.medal and card.medal:IsShown(), "Confirm shows top-tier medal")
	eq(card.medal.titleId, "portal_tycoon", "Confirm medal is portal_tycoon")
	ok(card.rankChip and card.rankChip:IsShown(), "Confirm shows rank chip")
	eq(card.rankChipTone, "gold", "Confirm rank chip is gold")
	eq(card.rankText, "Portal Tycoon · 25000", "Confirm rank chip text")

	-- Switch Confirm to Cal (50 -> Black Cab): resets name to white, chip to muted
	W.UI.Show("confirm", "cal reed")
	w:advance(1)
	W.UI.Refresh(true)
	eq(card.service.wuberColor, "white", "Confirm driver name resets to white for non-top-rank")
	eq(card.rankChipTone, "muted", "Confirm rank chip resets to muted")
	eq(card.medal and card.medal.titleId, "black_cab", "Confirm medal switches to black_cab")

	-- Switch Confirm to Founder (75,000): founder crest wins
	W.UI.Show("confirm", W.Key(T.ANITA))
	w:advance(1)
	W.UI.Refresh(true)
	eq(card.medal and card.medal.titleId, "founder", "Confirm founder crest wins even at 75,000")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. Over-head nameplate while selling (Nameplates.lua)
---------------------------------------------------------------------------

test("v292 top ranks: over-head nameplate while selling, gold name, Reduce motion, combat/instance/friendly/precedence rules", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot(T.BOB, { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot(T.CAL, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	local W, P = r.W, r.W.Plates
	local bob, anita, cal = W.Key(T.BOB), W.Key(T.ANITA), W.Key(T.CAL)
	local sentBefore = #(w.addonLog or {})

	-- Bob selling with 50,000 verified summons (Grand Summoner)
	W.drivers[bob] = { name = T.BOB, key = bob, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "bolt", rank = 50000 }
	-- Anita (Founder) selling with 75,000: Founder crown wins
	W.drivers[anita] = { name = T.ANITA, key = anita, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "skull", rank = 75000 }
	-- Cal (VIG) selling with 75,000: VIG gold crown wins
	W.drivers[cal] = { name = T.CAL, key = cal, dest = "Undercity", price = 5000, state = "open", team = 3, badge = "star", rank = 75000 }
	local origVig = W.IsVig
	W.IsVig = function(k) return k == cal or (origVig and origVig(k)) end -- stub: mark Cal as VIG to prove VIG crown precedence over top rank

	local kindB, whatB = P.LookFor(bob)
	eq(kindB, "toprank", "selling top-rank driver gets toprank plate look")
	eq(whatB, "grand_summoner", "toprank title id matches Grand Summoner")
	eq(P.LookFor(anita), "crown", "Founder crown wins over top-rank nameplate")
	eq(P.LookFor(cal), "vig", "VIG crown wins over top-rank nameplate")

	-- Tooltip line for top-rank driver includes title icon, title, and gold colour
	local tipText, tr, tg, tb = P.TooltipLine(bob)
	ok(tipText and tipText:find("title_emblems_top", 1, true), "tooltip line uses title_emblems_top icon")
	ok(tipText and tipText:find("Grand Summoner", 1, true), "tooltip line includes top rank title")
	ok(tr and tr > 0.9 and tg > 0.7 and tb < 0.3, "tooltip line is gold")

	-- Show friendly nameplate: top-rank badge + gold driver name appears, no Scale animations
	local unit = r:showPlate(T.BOB, { force = true })
	local holder = P.TopRankHolder(unit)
	ok(holder and holder:IsShown(), "toprank holder shows over friendly nameplate")
	ok(holder.emblem and texName(holder.emblem.tex):lower():find("title_emblems_top", 1, true), "holder emblem uses title_emblems_top")
	ok(holder.name and holder.name.wuberColor == "gold", "holder driver name is gold")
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

	-- Busy (still selling): keeps toprank look and MarkTop height; paused / unknown drops it
	W.drivers[bob].state = "busy"
	W.Fire("DRIVERS")
	ok(P.TopRankHolder(unit) ~= nil, "busy selling driver keeps toprank nameplate holder")
	ok(P.MarkTop(bob) >= 28, "MarkTop reserves height for toprank holder")
	W.drivers[bob].state = "paused"
	W.Fire("DRIVERS")
	eq(P.TopRankHolder(unit), nil, "paused driver loses toprank nameplate holder")
	W.drivers[bob].state = "closed"
	W.Fire("DRIVERS")
	eq(P.TopRankHolder(unit), nil, "closed/non-selling driver gets no toprank nameplate holder")
	W.drivers[bob].state = "open"
	W.Fire("DRIVERS")
	ok(P.TopRankHolder(unit) ~= nil, "re-opened driver regains toprank nameplate holder")

	-- No new network messages were sent for any of this
	eq(#(w.addonLog or {}), sentBefore, "zero new network messages sent")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 5. Map pins, Driver Console, Trophy Shelf, DRIVE_RANK pop-up, 9 Locales
---------------------------------------------------------------------------

test("v292 top ranks: Map pin, Driver Console, Trophy Shelf, and DRIVE_RANK milestone pop", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, T.BOB, { spot = "Undercity" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)

	-- 5a. Map pin: top-rank driver gets gold aura ring, gold tooltip line, and top medal (founder keeps crown)
	local Pins = r.W.Mod("UI.Map.Pins")
	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(400, 400)
	parent:Show()
	local pin = Pins.NewPin(parent)
	local row = { key = "bob stone", name = "Bob Stone", dest = "Undercity", price = 5000, state = "open", team = 3, badge = "bolt", rank = 75000 }
	r.W.drivers["bob stone"] = row
	Pins.Paint(pin, row, false, 0.5, false)
	ok(pin.auraRing and pin.auraRing.gold == true, "map pin aura ring is gold")
	eq(pin.topMedalId, "rift_lord", "map pin shows rift_lord top medal")
	ok(pin.topMedals and pin.topMedals.rift_lord and pin.topMedals.rift_lord:IsShown(), "map pin top medal shown")
	-- Founder pin keeps crown, no top medal override
	Pins.Paint(pin, row, false, 1, true)
	eq(pin.topMedalId, nil, "founder map pin hides top medal so founder crown wins")

	-- 5b. Driver Console (wide): gold rank text + gold progress bar + top-tier emblem
	d.W.Char().rank = { n = 10000, seen = {} }
	d.wide = true
	d.W.db.coach = true
	d.W.UI.WindowWide(true)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	d.W.Driver.RefreshNow()
	local rankFs = textRegion(d, "Soul Conductor · 10000 summons · 15000 to Portal Tycoon")
	ok(rankFs, "Console displays Soul Conductor progress")
	if rankFs then eq(rankFs.wuberColor, "gold", "Console top-rank text is gold") end

	-- 5c. Trophy Shelf: all 11 driver titles listed, top 6 point to title_emblems_top, earned top title in gold
	r.W.Char().rank = { n = 5000, seen = {} }
	r.W.UI.Toggle(true)
	r.W.UI.SelectTab("Trips")
	r.W.UI.OpenShelf()
	w:advance(1)
	local _, shelfRows = r.W.UI.ShelfFrame()
	local byId = {}
	for _, sr in ipairs(shelfRows) do if sr:IsShown() and sr.item then byId[sr.item.id] = sr end end
	ok(byId.title6 and byId.title7 and byId.title11, "Trophy Shelf shows rungs 6, 7 and 11")
	eq(byId.title7.earned, true, "Rift Captain earned at 5,000")
	eq(byId.title7.name.wuberColor, "gold", "earned top-tier title name is gold on Trophy Shelf")
	eq(byId.title11.earned, false, "Lord of the Rift not earned at 5,000")
	eq(byId.title11.name.wuberColor, "muted", "unearned top-tier title stays muted on Trophy Shelf")
	ok(texName(byId.title6.tile):lower():find("title_emblems_top", 1, true), "Shelf rung 6 uses title_emblems_top")
	ok(texName(byId.title11.tile):lower():find("title_emblems_top", 1, true), "Shelf rung 11 uses title_emblems_top")

	-- 5d. DRIVE_RANK milestone pop on reaching a new top tier (2,500 & 75,000)
	w:player(T.BOB).guild = "Portal Guild"
	d.W.UI.Toggle(false)
	w:advance(1)
	d.W.Char().rank = { n = 2500, seen = {} }
	d.W.Fire("DRIVE_RANK", 2500, 6, "Shard Baron", true)
	w:advance(1)
	local head = textRegion(d, "Shard Baron")
	ok(head, "New title pop card shows Shard Baron")
	if head then eq(head.wuberColor, "gold", "New title pop card heading is gold for top tier") end
	local pill = textRegion(d, "Tell the guild")
	ok(pill, "New title pop card shows Tell the guild share pill")
	if pill then
		d:clickOn(pill)
		eq(#(w.guildPosts or {}), 1, "one guild brag post sent")
		eq(w.guildPosts[1].text, "[Wuber] Bob has summoned 2,500 riders and is now a Shard Baron.", "brag line formats 2,500 cleanly")
	end

	-- 5e. All 9 locale files translate all 6 new keys ABOVE the 'No longer in the code' marker
	local locales = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	for _, loc in ipairs(locales) do
		local raw = T.readFile(ROOT .. "Wuber/Locales/" .. loc .. ".lua")
		ok(raw, loc .. ".lua readable")
		local marker = raw:find("No longer in the code", 1, true)
		ok(marker, loc .. ": has 'No longer in the code' marker")
		local active = raw:sub(1, marker - 1)
		for _, step in ipairs(TOP_STEPS) do
			local pat = 'L%["' .. step.title .. '"%]%s*=%s*"([^"]+)"'
			local tr = active:match(pat)
			ok(tr and tr ~= "", loc .. ": translates '" .. step.title .. "' above marker")
		end
	end
	T.clean(w)
end)
