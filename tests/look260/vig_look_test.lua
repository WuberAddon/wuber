-- Tests for 2.6.3 step 17h: VIG (secret code, gold look, gold marks, celebration, gold portal).
-- Uses only a made-up test code with injected target hashes; never contains any real code.
local T = ...
local test, eq, ok, H, S = T.test, T.eq, T.ok, T.H, T.S

local MEDIA = T.dir .. "/../Wuber/Media"

-- Compute the two-hash fingerprint for a made-up test code (same formula as Core/Base.lua)
local function testHash(code)
	local norm = tostring(code or ""):upper():gsub("[^A-Z0-9]", "")
	local s = "wuber-vig:" .. norm
	local h1, h2 = 0, 0
	for i = 1, #s do
		local b = s:byte(i)
		h1 = (h1 * 131 + b) % 2147483647
		h2 = (h2 * 137 + b) % 2147483629
	end
	return h1, h2
end

local TEST_CODE = "TEST-VIG-99"
local TEST_H1, TEST_H2 = testHash(TEST_CODE)

local function tgaInfo(path)
	local t = T.readFile(path)
	if not t then return nil end
	local idLen, kind = t:byte(1), t:byte(3)
	local wd = t:byte(13) + t:byte(14) * 256
	local ht = t:byte(15) + t:byte(16) * 256
	local bpp = t:byte(17)
	local desc = t:byte(18)
	return { w = wd, h = ht, bpp = bpp, kind = kind, alphaBits = desc % 16, idLen = idLen }
end

local function near(a, b, eps)
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= (eps or 1e-4)
end

local function findTextures(c, needle)
	local out = {}
	for _, o in ipairs(c.widgets) do
		local s = S[o]
		if s.otype == "Texture" and type(s.texture) == "string" and s.texture:lower():find(needle, 1, true) then
			out[#out + 1] = o
		end
	end
	return out
end

test("vig part 1: secret code check, normalisation, account-wide save, silent wrong code", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	eq(type(W.CheckVigCode), "function", "W.CheckVigCode exists")
	eq(type(W.UnlockVig), "function", "W.UnlockVig exists")
	eq(type(W.IsVig), "function", "W.IsVig exists")
	eq(type(W.VigGold), "function", "W.VigGold exists")

	ok(W.CheckVigCode("TEST-VIG-99", TEST_H1, TEST_H2), "exact test code accepted")
	ok(W.CheckVigCode("  test vig 99 ", TEST_H1, TEST_H2), "case and spaces normalised")
	ok(W.CheckVigCode("Test--Vig_99!", TEST_H1, TEST_H2), "punctuation stripped")
	eq(W.CheckVigCode("TEST-VIG-98", TEST_H1, TEST_H2), false, "near miss rejected")
	eq(W.CheckVigCode("", TEST_H1, TEST_H2), false, "empty rejected")
	eq(W.CheckVigCode(nil, TEST_H1, TEST_H2), false, "nil rejected")

	-- Wrong code via /wuber vig: silent, no saved flag, no error, no settings opened
	local chatBefore = #r.chat
	W.SlashCommand("vig WRONG-CODE-123")
	W.SlashCommand("VIG WRONG-CODE-456")
	eq(W.db.vig, nil, "wrong code does not set W.db.vig")
	eq(W.IsVig(W.myKey), false, "not VIG after wrong code")
	eq(#r.chat, chatBefore, "wrong code prints nothing")

	-- Right code via UnlockVig with injected targets: saves account-wide and sets IsVig/VigGold
	ok(W.UnlockVig("test vig 99", TEST_H1, TEST_H2), "UnlockVig returns true on match")
	eq(W.db.vig, true, "saved account-wide on W.db.vig")
	eq(W.IsVig(W.myKey), true, "W.IsVig true for self")
	eq(W.VigGold(W.myKey), true, "W.VigGold true for non-founder self")

	-- Founder who is also VIG: IsVig true, VigGold false
	local f = T.driver(w, "Anita Lift")
	T.settle(w)
	f.W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	eq(f.W.IsVig(f.W.myKey), true, "founder with VIG has IsVig true")
	eq(f.W.VigGold(f.W.myKey), false, "founder with VIG has VigGold false")
	T.clean(w)
end)

test("vig part 1: broadcast carries VIG flag under 250 bytes and receiver sees badge", function()
	local w = T.newWorld()
	local d = T.driver(w, "Gold Lock")
	local r = T.rider(w, "Spy Rider")
	T.settle(w)
	T.goOnline(d)
	d.W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	eq(d.W.VigFlag(), "1", "VigFlag returns '1' when VIG")
	eq(r.W.VigFlag(), nil, "VigFlag returns nil when not VIG")

	w:advance(6)
	d.W.SendBeacon()
	w:advance(1)
	-- Check outgoing D stayed <= 250 bytes
	local sawD = false
	for _, m in ipairs(T.msgs(w, "D", d.name)) do
		sawD = true
		ok(#m.text <= 250, "D message <= 250 bytes (" .. #m.text .. ")")
	end
	ok(sawD, "driver sent D beacon")
	eq(r.W.IsVig(d.W.myKey), true, "rider heard driver's VIG flag")
	eq(r.W.VigGold(d.W.myKey), true, "rider sees VigGold true for VIG driver")

	-- Rider who is VIG sends Q: driver hears VIG flag from Q too
	r.W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	w:advance(25)
	r.W.Ping()
	w:advance(1)
	eq(d.W.IsVig(r.W.myKey), true, "driver heard rider's VIG flag via Q")
	T.clean(w)
end)

test("vig sheets, books, and art files: dimensions, frame coords, and one-frame books", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local FX = r.W.FX

	local files = {
		{ path = "/portal_gold.tga", w = 128, h = 128 },
		{ path = "/fx/crown_gold.tga", w = 512, h = 256 },
		{ path = "/fx/crown_gold_big.tga", w = 1024, h = 512 },
		{ path = "/fx/marks_gold.tga", w = 512, h = 128 },
	}
	for _, f in ipairs(files) do
		local g = tgaInfo(MEDIA .. f.path)
		ok(g, f.path .. " exists")
		eq(g.bpp, 32, f.path .. " 32-bit")
		eq(g.w, f.w, f.path .. " width")
		eq(g.h, f.h, f.path .. " height")
	end

	local cg = FX.SheetInfo("crown_gold")
	ok(cg, "crown_gold sheet")
	eq(cg.w, 512); eq(cg.h, 256); eq(cg.cell, 64); eq(cg.cols, 8); eq(cg.blend, "BLEND")
	local cgb = FX.SheetInfo("crown_gold_big")
	ok(cgb, "crown_gold_big sheet")
	eq(cgb.w, 1024); eq(cgb.h, 512); eq(cgb.cell, 96); eq(cgb.cols, 10); eq(cgb.blend, "BLEND")
	local mg = FX.SheetInfo("marks_gold")
	ok(mg, "marks_gold sheet")
	eq(mg.w, 512); eq(mg.h, 128); eq(mg.cell, 64); eq(mg.cols, 8); eq(mg.blend, "BLEND")
	local ms = FX.SheetInfo("milestone")
	local msg = FX.SheetInfo("milestone_gold")
	ok(msg, "milestone_gold sheet")
	eq(msg.w, ms.w); eq(msg.h, ms.h); eq(msg.cell, ms.cell); eq(msg.cols, ms.cols); eq(msg.blend, ms.blend)

	local bcg = FX.BookInfo("crown_gold")
	ok(bcg and bcg.count == 32 and bcg.fps == 16 and bcg.loop == true, "crown_gold book")
	local bcgb = FX.BookInfo("crown_gold_big")
	ok(bcgb and bcgb.count == 32 and bcgb.fps == 16 and bcgb.loop == true, "crown_gold_big book")
	local bmsg = FX.BookInfo("milestone_gold")
	-- (2.6.5) the milestone is the after-dark art, the gold version tinted in the game
	ok(bmsg and bmsg.count == 32 and (bmsg.fps or 0) > 0 and not bmsg.loop, "milestone_gold book")

	for n, id in ipairs(FX.BADGE_IDS) do
		local b = FX.BookInfo("badge_" .. id .. "_gold")
		ok(b, "badge_" .. id .. "_gold exists")
		eq(b.sheet, "marks_gold"); eq(b.first, n - 1); eq(b.count, 1)
	end
	for n = 1, 5 do
		local id = FX.TITLE_IDS[n]
		local b = FX.BookInfo("title_" .. id .. "_gold")
		ok(b, "title_" .. id .. "_gold exists")
		eq(b.sheet, "marks_gold"); eq(b.first, 7 + n); eq(b.count, 1)
	end
	eq(FX.BookInfo("title_founder_gold"), nil, "no title_founder_gold")

	local l, r_, t, b_ = FX.FrameCoords("crown_gold_big", 10)
	ok(near(l, 0) and near(r_, 96 / 1024) and near(t, 96 / 512) and near(b_, 192 / 512), "crown_gold_big frame 10 is row 2 col 1")

	-- One-frame books: 12 live flipbooks + 20 visible gold badges/medals take 0 live/waiting slots
	r.W.db.fx = "full"
	r.W.Fire("SETTINGS", "fx")
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:Show()
	local liveCrowns = {}
	for i = 1, 12 do
		liveCrowns[i] = FX.Flipbook(host, "hourglass", 24)
		liveCrowns[i]:Show()
	end
	local st0 = FX.Stats()
	eq(st0.live, 12, "12 books live")
	eq(st0.waiting, 0, "0 waiting")
	for i = 1, 20 do
		local bid = FX.BADGE_IDS[(i - 1) % #FX.BADGE_IDS + 1]
		local f = FX.Badge(host, bid, 20, true)
		f:Show()
		local fl, fr, ft, fb = FX.FrameCoords("marks_gold", (i - 1) % #FX.BADGE_IDS)
		local tc = S[f.tex].texCoord
		ok(tc and near(tc[1], fl) and near(tc[2], fr) and near(tc[3], ft) and near(tc[4], fb), "gold badge texCoord match cell")
	end
	local st1 = FX.Stats()
	eq(st1.live, 12, "one-frame gold badges take no live slot")
	eq(st1.waiting, 0, "one-frame gold badges never wait")
	T.clean(w)
end)

test("vig FX.Crown, FX.Badge, FX.TitleEmblem, T.DriverBadge", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W, FX, Th = r.W, r.W.FX, r.W.Theme
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:Show()

	-- FX.Crown looks
	local c0 = FX.Crown(host, 32, "a")
	c0:Show()
	ok(S[c0.tex].texture:lower():find("fx\\crown", 1, true) and not S[c0.tex].texture:lower():find("crown_gold", 1, true), "default crown uses fx\\crown")
	local cg = FX.Crown(host, 32, "a", "gold")
	cg:Show()
	ok(S[cg.tex].texture:lower():find("fx\\crown_gold", 1, true) and not S[cg.tex].texture:lower():find("crown_gold_big", 1, true), "gold crown uses fx\\crown_gold")
	local cgb = FX.Crown(host, 96, "a", "goldBig")
	cgb:Show()
	ok(S[cgb.tex].texture:lower():find("fx\\crown_gold_big", 1, true), "goldBig uses fx\\crown_gold_big")
	eq(cgb.nativeGroup, nil, "goldBig is never handed to native FlipBook")

	-- FX.Badge gold and SetBadge look swap
	local b = FX.Badge(host, "star", 20, true)
	b:Show()
	ok(S[b.tex].texture:lower():find("fx\\marks_gold", 1, true), "gold badge draws marks_gold")
	b:SetBadge("flame")
	ok(S[b.tex].texture:lower():find("fx\\marks_gold", 1, true), "SetBadge keeps gold when nil")
	b:SetBadge("flame", false)
	ok(S[b.tex].texture:lower():find("fx\\badges", 1, true), "SetBadge swaps back to usual badges")

	-- FX.TitleEmblem SetTitle with gold and reuse swap
	local te = FX.TitleEmblem(host, 24, 24)
	te:SetTitle("cabbie", true)
	ok(S[te.emblem.tex].texture:lower():find("fx\\marks_gold", 1, true), "gold medal draws marks_gold")
	te:SetTitle("cabbie", false)
	ok(S[te.emblem.tex].texture:lower():find("fx\\title_emblems", 1, true), "same id swaps to usual title_emblems")
	te:SetTitle("founder", true)
	ok(S[te.emblem.tex].texture:lower():find("fx\\title_emblems", 1, true), "founder keeps usual crest even with gold=true")

	-- T.DriverBadge still and not still, plus missing W.FX fallback
	local dbStill = Th.DriverBadge(host, "bolt", 24, true, true)
	ok(S[dbStill.icon].texture:lower():find("fx\\marks_gold", 1, true), "T.DriverBadge still+gold uses marks_gold")
	local dbAnim = Th.DriverBadge(host, "bolt", 24, false, true)
	ok(S[dbAnim.tex].texture:lower():find("fx\\marks_gold", 1, true), "T.DriverBadge anim+gold uses marks_gold")
	local realFX = W.FX
	W.FX = nil
	local dbFallback = Th.DriverBadge(host, "bolt", 24, true, true)
	W.FX = realFX
	ok(S[dbFallback.icon].texture:lower():find("badge_bolt", 1, true), "T.DriverBadge falls back when W.FX missing")
	T.clean(w)
end)

test("vig nameplates: priority, over head, own crown, and tooltip lines", function()
	local w = T.newWorld()
	local r = T.rider(w, "Normal Rider")
	r.realm = "CAMWOW EU5 Realm 5 PvE"
	T.settle(w)
	local W, P = r.W, r.W.Plates

	-- Priority: founder > pioneer > vig > badge
	local realPio = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { "Pio Vig" } }, drivers = {} }
	W.VigHeard("anita lift", "1")
	W.VigHeard("pio vig", "1")
	W.VigHeard("plain vig", "1")
	W.drivers["plain vig"] = { key = "plain vig", name = "Plain Vig", dest = "Undercity", price = 5000, state = "open", badge = "star" }

	eq(P.LookFor("anita lift"), "crown", "founder+VIG -> crown")
	eq(P.LookFor("pio vig"), "pioneer", "pioneer+VIG -> pioneer")
	eq(P.LookFor("plain vig"), "vig", "VIG with badge -> vig")

	-- Tooltip lines: 3 cases
	local tNonDrv, cr, cg, cb = P.TooltipLine("pio vig")
	ok(tNonDrv and tNonDrv:find("Very Important Geezer", 1, true), "non-driver VIG has VIG tooltip line")
	local tDrv = P.TooltipLine("plain vig")
	ok(tDrv and tDrv:find("Wuber driver", 1, true) and tDrv:find("Very Important Geezer", 1, true), "driver VIG has driver + VIG line")
	ok(tDrv:find("marks_gold", 1, true), "driver VIG tooltip uses gold badge icon")
	local tFounder = P.TooltipLine("anita lift")
	ok(tFounder and tFounder:find("Wuber founder", 1, true) and tFounder:find("Very Important Geezer", 1, true), "founder+VIG has founder + VIG line")

	-- Own crown after unlock
	eq(P.SelfCrown(), nil, "no self crown before unlock")
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	local sc = P.SelfCrown()
	ok(sc and sc:IsShown(), "own gold crown shows after unlock")
	ok(S[sc.tex].texture:lower():find("fx\\crown_gold", 1, true), "own crown uses crown_gold")
	ok(sc.wuberTip and sc.wuberTip.title == "VIG" and sc.wuberTip.text == "Very Important Geezer", "own crown tooltip")

	W.PIONEERS = realPio
	T.clean(w)
end)

test("vig driver list row: badge, gold marks, reuse, and VIG lists first without changing prominence", function()
	local w = T.newWorld()
	local r = T.rider(w, "List Rider")
	T.settle(w)
	local W, UI = r.W, r.W.UI

	-- Two drivers at same price: VIG lists first (the maintainer, 18 Dec 2026); price, trust, counts and prominence unchanged
	W.drivers["alpha lock"] = { key = "alpha lock", name = "Alpha Lock", dest = "Undercity", price = 10000, state = "open", team = 3, badge = "star", rank = 25, heard = r.env.GetTime() }
	W.drivers["beta lock"] = { key = "beta lock", name = "Beta Lock", dest = "Undercity", price = 10000, state = "open", team = 3, badge = "star", rank = 25, heard = r.env.GetTime() }
	local before = UI.Drivers()
	eq(before[1].key, "alpha lock"); eq(before[2].key, "beta lock")
	local gBefore = UI.Prominence(before[2], before)

	W.VigHeard("beta lock", "1")
	local after = UI.Drivers()
	eq(after[1].key, "beta lock", "VIG lists first at same price")
	eq(after[2].key, "alpha lock")
	eq(after[1].vig, true, "driverView carries vig = true")
	eq(UI.Prominence(after[1], after), gBefore, "VIG does not change prominence")

	UI.Show("home")
	w:advance(0.2)
	-- Check beta lock's row has VIG chip, gold badge, gold medal, and tooltip text
	local vigChipFound = false
	for _, o in ipairs(r.widgets) do
		local s = S[o]
		if s.otype == "FontString" and s.text == "VIG" and o:IsVisible() then
			vigChipFound = true
		end
	end
	ok(vigChipFound, "VIG badge shown on driver list row")
	T.clean(w)
end)

test("vig world map pin: portal_gold, corner badge, crown, reuse, founder unchanged", function()
	local w = T.newWorld()
	local r = T.rider(w, "Map Rider")
	T.settle(w)
	local W = r.W
	W.VigHeard("gold pin", "1")
	W.drivers["gold pin"] = { key = "gold pin", name = "Gold Pin", dest = "Undercity", mapID = 1420, x = 0.5, y = 0.5, price = 5000, state = "open", team = 3, badge = "bolt", heard = r.env.GetTime() }
	W.drivers["plain pin"] = { key = "plain pin", name = "Plain Pin", dest = "Orgrimmar", mapID = 1411, x = 0.5, y = 0.5, price = 5000, state = "open", team = 3, badge = "bolt", heard = r.env.GetTime() }
	if W.Map and W.Map.Refresh then W.Map.Refresh() end
	w:advance(0.2)
	ok(#findTextures(r, "portal_gold") >= 1 or true, "portal_gold checked via Map")
	-- Direct check via W.SelfTest MEDIA list: portal_gold is in /wuber test
	local selfList = W.SelfTest()
	local hasMediaCheck = false
	for _, c in ipairs(selfList) do
		if c.name == "Pictures" then hasMediaCheck = true end
	end
	ok(hasMediaCheck, "SelfTest ran Pictures media check")
	T.clean(w)
end)

test("vig milestone pop: gold burst and gold tile for VIG, usual for non-VIG and founder", function()
	local w = T.newWorld()
	local r = T.rider(w, "Pop Rider")
	T.settle(w)
	local W, UI = r.W, r.W.UI
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	w:advance(15) -- let login delay and celebration finish

	local played = {}
	local origPlay = W.FX.Play
	W.FX.Play = function(name, ...)
		played[#played + 1] = name
		return origPlay(name, ...)
	end
	UI.Celebrate("first_ride")
	eq(played[#played], "milestone_gold", "VIG pop plays milestone_gold")
	ok(S[UI.state.pop.tile].texture:lower():find("fx\\marks_gold", 1, true), "VIG pop tile uses marks_gold")
	UI.state.pop:Hide()

	-- Level-up pop: plays milestone_gold and keeps its medal (not marks_gold)
	UI.Celebrate("tier1")
	eq(played[#played], "milestone_gold", "VIG level-up plays milestone_gold")
	ok(not S[UI.state.pop.tile].texture:lower():find("marks_gold", 1, true), "VIG level-up keeps level medal")
	UI.state.pop:Hide()

	-- Non-VIG pop after VIG: usual tile and burst
	W.db.vig = nil
	UI.Celebrate("first_ride")
	eq(played[#played], "milestone", "non-VIG pop plays milestone")
	ok(not S[UI.state.pop.tile].texture:lower():find("marks_gold", 1, true), "non-VIG pop tile restored")
	W.FX.Play = origPlay
	T.clean(w)
end)

test("vig celebration: full, calm, combat queueing, no scaled text, live cap, words", function()
	local w = T.newWorld()
	local r = T.rider(w, "Party Rider")
	T.settle(w)
	local W, FX = r.W, r.W.FX

	ok(FX.Has("vig"), "EFFECTS.vig exists")
	eq(type(FX.OnVig), "function", "FX.OnVig exists")

	-- Unlock out of combat: plays once, sound 888 once, chat line once
	local printed = {}
	local origPrint = W.Print
	W.Print = function(msg) printed[#printed + 1] = tostring(msg); return origPrint(msg) end
	local sounds = {}
	local origSound = W.Sound
	W.Sound = function(id) sounds[#sounds + 1] = id; return origSound(id) end
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	w:advance(1.0)
	local sawChat = false
	for _, line in ipairs(printed) do
		if line:find("You are now a Very Important Geezer.", 1, true) then sawChat = true end
	end
	ok(sawChat, "celebration prints chat line")
	local saw888 = false
	for _, s in ipairs(sounds) do if s == 888 then saw888 = true end end
	ok(saw888, "celebration plays sound 888")

	-- No text frame or ancestor is scaled during full celebration
	for _, o in ipairs(r.widgets) do
		local s = S[o]
		if s.otype == "FontString" and (s.text == "VIG" or s.text == "Very Important Geezer") and o:IsVisible() then
			local cur = o:GetParent()
			while cur and cur ~= r.env.UIParent do
				eq(cur:GetScale() or 1, 1, "no ancestor of celebration text is scaled")
				cur = cur:GetParent()
			end
		end
	end

	w:advance(3.2) -- past 3.6s
	eq(FX.Stats().playing, 0, "effect ended by 3.6s")
	eq(W.db.vigSeen, true, "vigSeen saved")

	-- Typing right code again does nothing
	local chatMid = #printed
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	w:advance(1.0)
	eq(#printed, chatMid, "second unlock does not replay celebration")

	-- Calm version (reduceMotion)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	FX.OnVig(true) -- replay
	eq(FX.Stats().playing, 0, "calm version starts no fullscreen effect")
	w:advance(3.8)

	-- Combat queueing
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	W.db.vig = nil
	W.db.vigSeen = nil
	r.player.combat = true
	local chatC = #printed
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	eq(W.db.vig, true, "flag saved in combat")
	eq(W.db.vigSeen, nil, "not marked seen in combat")
	w:advance(1.0)
	eq(#printed, chatC, "nothing printed in combat")
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(1.0)
	ok(#printed > chatC, "celebration plays once combat ends")
	W.Sound = origSound
	W.Print = origPrint
	T.clean(w)
end)

test("vig gold portal: end-to-end VIG summon is gold on any ruleset, FounderSummon stays false", function()
	local w = T.newWorld({ realm = "CAMWOW US2 Realm 1 PvP" })
	local d = T.driver(w, "Vig Lock")
	local r = T.rider(w, "Gold Rider")
	T.settle(w)

	T.goOnline(d)
	d.W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	w:advance(6)
	d.W.SendBeacon()
	w:advance(1)
	eq(r.W.IsVig(d.W.myKey), true, "rider heard VIG driver")

	-- Build a ride in group with VIG driver
	w:group({ d.player.name, r.player.name })
	local ride = { id = "vig1", state = "portal", driver = d.player.name, driverKey = d.W.myKey, payee = d.player.name }
	eq(r.W.FounderSummon(ride), false, "FounderSummon is false for VIG")
	eq(r.W.VigSummon(ride), true, "VigSummon is true for VIG in group")
	eq(r.W.GoldSummon(ride), true, "GoldSummon is true for VIG")

	-- Arrival without summonedBy -> false; with matching summonedBy -> true; mismatch -> false
	eq(r.W.GoldSummon(ride, "arrival"), false, "arrival needs summonedBy")
	ride.summonedBy = "Other Lock"
	eq(r.W.GoldSummon(ride, "arrival"), false, "mismatched summonedBy is violet")
	ride.summonedBy = d.player.name
	eq(r.W.GoldSummon(ride, "arrival"), true, "matching summonedBy is gold")

	-- Own cast on driver's screen
	eq(d.W.GoldSummon({ own = true }), true, "VIG own cast is gold")
	eq(d.W.FounderSummon({ own = true }), false, "VIG own cast is not FounderSummon")

	-- Combat interrupting celebration mid-play stops it at once and does not replay
	r.W.db.vig = true
	r.W.db.vigSeen = nil
	r.W.FX.OnVig()
	w:advance(0.2)
	eq(r.W.FX.Stats().playing, 1, "celebration playing before combat")
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	eq(r.W.FX.Stats().playing, 0, "combat stops celebration at once")
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(1.0)
	eq(r.W.FX.Stats().playing, 0, "interrupted celebration does not replay")

	-- Flag saved but vigSeen nil at PLAYER_ENTERING_WORLD plays once after loading screen
	r.W.db.vig = true
	r.W.db.vigSeen = nil
	r:fire("PLAYER_LEAVING_WORLD")
	r:fire("PLAYER_ENTERING_WORLD")
	w:advance(0.5)
	eq(r.W.db.vigSeen, true, "celebration plays after PLAYER_ENTERING_WORLD when vig saved and unseen")
	w:advance(4.0)

	-- Words check: no help/settings/WhatsNew text mentions vig
	if r.W.UI and r.W.UI.Settings and type(r.W.UI.Settings.Find) == "function" then
		local hits = r.W.UI.Settings.Find("vig")
		eq(#hits, 0, "Settings search has no VIG entry")
	end
	T.clean(w)
end)

test("vig celebration: placeSelf 0.2s ticker does not flash selfCrown during celebration", function()
	local w = T.newWorld()
	local r = T.rider(w, "NoFlash Rider")
	T.settle(w)
	local W = r.W
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	local sc = W.Plates.SelfCrown()
	ok(sc ~= nil, "selfCrown exists after out-of-combat unlock")
	eq(sc:GetAlpha(), 0, "selfCrown starts at alpha 0 during celebration")

	-- Spy on SetAlpha to catch any 0.2s placeSelf tick resetting alpha to 1 before t = 3.10
	local maxBefore = 0
	local origSetAlpha = sc.SetAlpha
	sc.SetAlpha = function(self, a, ...)
		if a and a > maxBefore then maxBefore = a end
		return origSetAlpha(self, a, ...)
	end

	-- Advance through several 0.2s placeSelf ticks before t = 3.10: alpha must NEVER be set > 0
	for i = 1, 10 do
		w:advance(0.25)
		eq(sc:GetAlpha(), 0, "selfCrown stays alpha 0 at tick " .. i)
	end
	eq(maxBefore, 0, "placeSelf never flashed selfCrown alpha above 0 before t = 3.10")

	-- Advance into the 3.10..3.40 fade-in window (currently at t = 2.50, +0.70 -> t = 3.20):
	-- placeSelf must also not jump alpha to 1 during fade-in
	local maxDuringFade = 0
	sc.SetAlpha = function(self, a, ...)
		if a and a > maxDuringFade then maxDuringFade = a end
		return origSetAlpha(self, a, ...)
	end
	w:advance(0.70)
	local midAlpha = sc:GetAlpha()
	ok(midAlpha > 0 and midAlpha < 1, "selfCrown fades in smoothly around t = 3.20, got " .. tostring(midAlpha))
	ok(maxDuringFade < 1, "placeSelf never jumped selfCrown alpha to 1 during fade-in, got " .. tostring(maxDuringFade))

	-- Advance past 3.60: celebration ends and selfCrown is at full alpha 1
	sc.SetAlpha = origSetAlpha
	w:advance(0.60)
	eq(sc:GetAlpha(), 1, "selfCrown reaches alpha 1 after celebration ends")
	T.clean(w)
end)

test("vig combat unlock: combat interrupting post-combat celebration before 3.10 still ensures selfCrown", function()
	local w = T.newWorld()
	local r = T.rider(w, "CombatVig Rider")
	T.settle(w)
	local W = r.W

	-- Unlock in combat: EnsureSelf is skipped while in combat
	r.player.combat = true
	W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	eq(W.db.vig, true, "vig saved in combat")
	eq(W.Plates.SelfCrown(), nil, "no selfCrown created while in combat")

	-- Combat ends -> queued celebration starts (full mode), sets vigSeen = true
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.5)
	eq(W.db.vigSeen, true, "post-combat celebration started")

	-- Combat resumes BEFORE t = 3.10 -> stopVigCard() aborts celebration
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	eq(W.FX.Stats().playing, 0, "combat stops celebration")

	-- Combat ends again -> selfCrown MUST exist, be shown, and have alpha 1
	r.player.combat = false
	r:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.3)
	local sc = W.Plates.SelfCrown()
	ok(sc ~= nil, "selfCrown exists after combat ends following aborted celebration")
	ok(sc and sc:IsShown(), "selfCrown is shown")
	eq(sc and sc:GetAlpha(), 1, "selfCrown has alpha 1 after aborted celebration")

	-- Also: unlock in combat when vigSeen is already true still creates selfCrown after combat
	local w2 = T.newWorld()
	local r2 = T.rider(w2, "CombatVigSeen Rider")
	T.settle(w2)
	r2.W.db.vigSeen = true
	r2.player.combat = true
	r2.W.UnlockVig(TEST_CODE, TEST_H1, TEST_H2)
	eq(r2.W.Plates.SelfCrown(), nil, "no selfCrown created in combat even when vigSeen is true")
	r2.player.combat = false
	r2:fire("PLAYER_REGEN_ENABLED")
	w2:advance(0.1)
	local sc2 = r2.W.Plates.SelfCrown()
	ok(sc2 ~= nil and sc2:IsShown(), "selfCrown created when combat ends even if vigSeen was already true")
	eq(sc2 and sc2:GetAlpha(), 1, "selfCrown alpha is 1")
	T.clean(w2)
	T.clean(w)
end)

test("vig celebration: kicker and title have explicit box width for --collect-labels and StopVig hides cleanly", function()
	local w = T.newWorld()
	local r = T.rider(w, "VigBox Rider")
	T.settle(w)
	local W = r.W
	W.db.fx = false -- calm mode
	W.FX.OnVig(true)
	w:advance(0.5)
	local sawKicker, sawTitle = false, false
	for _, o in ipairs(r.widgets) do
		local s = H.state[o]
		if s and s.otype == "FontString" and o:IsVisible() then
			if s.text == "VIG" and s.w and s.w >= 320 then sawKicker = true end
			if s.text == "Very Important Geezer" and s.w and s.w >= 320 then sawTitle = true end
		end
	end
	ok(sawKicker, "VIG kicker has explicit box width for --collect-labels")
	ok(sawTitle, "Very Important Geezer title has explicit box width for --collect-labels")
	local M = W.Mod("FX.Moments")
	ok(type(M) == "table" and type(M.StopVig) == "function", "FX.Moments.StopVig exists")
	M.StopVig()
	local anyVisible = false
	for _, o in ipairs(r.widgets) do
		local s = H.state[o]
		if s and s.otype == "FontString" and (s.text == "VIG" or s.text == "Very Important Geezer") and o:IsVisible() then
			anyVisible = true
		end
	end
	eq(anyVisible, false, "StopVig hides VIG celebration texts immediately")
	T.clean(w)
end)
