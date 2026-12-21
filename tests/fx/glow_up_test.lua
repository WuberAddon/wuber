-- 2.9.0 GLOW UP over heads and the moment (brief BRIEF-TIP-GLOW.md sections 6, 7 "The moment", 8 "tests/fx"), as the
-- maintainer redesigned it on 19 Dec 2026: FIVE gold stars at every tier (never fewer, never counting bars), no roof light,
-- the painted sheets in W.GLOW.ART and the screens' 256 x 64 atlas W.GLOW.TEX. Here: the atlas and its cells, the pooled
-- holders (one per lit plate, eight at most, three moving at most), where they never show, the stack (glow above shades
-- above mark, small stars with both, the backdrop under every mark, the shades' sparkle resting at tier 3-4), the parts
-- of each tier (Google's v4 layers, three at most at once), the readable rule (stars never leave the holder, the halo never
-- under the plate's top + GL.GAP, the body parts where the v4 pack says, centred under the plate, whole, behind the name),
-- the one shared driver (OnUpdate only while something moves), the tier-up burst (on a rise only, done by GL.BURST_DONE,
-- calm: the fade only, never in combat), a release in the middle of a burst, no Scale on a frame with text, your own
-- head, old clients and the two switches, and FX.OnGlow (kicker, line, toast, sound, the queue).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

-- a heard driver row with field 30 (bars) on this client, as Net.Beacons' heardBeacon leaves it
local function light(client, name, bars)
	local W = client.W
	local key = W.Key(name)
	local d = W.drivers[key] or { name = name, short = name, key = key, state = "open", price = 5000, dest = "Undercity", service = name }
	d.at, d.seen, d.ver = W.Now(), W.Now(), W.GLOW.VER
	if bars == nil or bars == 0 then d.glow, d.glowTier = nil, nil
	else d.glow = bars >= 10 and "X" or tostring(bars) d.glowTier = W.GlowTier(d.glow) end
	W.drivers[key] = d
	W.Plates.GLOW.dirty = true
	return key
end

local function observer(w)
	local obs = T.rider(w, TESTCHAR)
	T.settle(w)
	return obs, obs.W, obs.W.Plates, obs.W.Plates.GLOW
end

local function bots(w, obs, n, prefix)
	local names = {}
	for i = 1, n do
		local name = (prefix or "Glowbot") .. string.char(96 + i)
		w:addBot(name)
		obs:showPlate(name, { force = true })
		names[i] = name
	end
	return names
end

local function moving(GL)
	local n = 0
	for _, h in pairs(GL.byUnit) do if h.moving then n = n + 1 end end
	if GL.self and GL.self:IsShown() and GL.self.moving then n = n + 1 end
	return n
end

local function noErrors(w) eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; ")) end

local function readTga(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local head = f:read(18)
	f:close()
	return head and (head:byte(13) + head:byte(14) * 256), head and (head:byte(15) + head:byte(16) * 256), head and head:byte(17)
end

test("glow up: the screens' atlas (256 x 64) loads and FX.GlowBadge / FX.GlowSign set its cells; every painted sheet ships", function()
	local w = T.newWorld()
	local obs, W = observer(w)
	local FX = W.FX
	local aw, ah, bits = readTga("Wuber/Media/fx/glow_ui.tga")
	ok(aw, "Media/fx/glow_ui.tga ships")
	eq(aw, 256, "256 wide")
	eq(ah, 64, "64 high")
	eq(bits, 32, "32-bit")
	eq(W.GLOW.TEX, "Interface\\AddOns\\Wuber\\Media\\fx\\glow_ui", "W.GLOW.TEX is the screens' atlas")
	local tex = obs.env.UIParent:CreateTexture()
	eq(FX.GlowBadge(tex, 3), true, "badge 3")
	local S = T.S or T.H.S
	eq(S[tex].texture, W.GLOW.TEX, "the atlas")
	local l, r, t, b = tex:GetTexCoord()
	eq(l .. " " .. r .. " " .. t .. " " .. b, (64 / 256) .. " " .. (96 / 256) .. " " .. (32 / 64) .. " 1", "badge 3's cell")
	for tier = 1, 4 do
		local c = FX.GLOW_CELLS["badge" .. tier]
		eq(c[3] .. "x" .. c[4], "32x32", "badge " .. tier .. " is 32 px")
		eq(c[2], 32, "badge " .. tier .. " is on the second row")
	end
	for _, name in ipairs({ "sign_off", "sign_lit", "sign_baller" }) do
		local c = FX.GLOW_CELLS[name]
		eq(c[3] .. "x" .. c[4], "64x32", name .. " is 64 x 32")
		eq(c[2], 0, name .. " is on the first row")
	end
	eq(FX.GlowSign(tex, "lit"), true, "lit sign")
	l, r, t, b = tex:GetTexCoord()
	eq(l .. " " .. r .. " " .. t .. " " .. b, (64 / 256) .. " " .. (128 / 256) .. " 0 " .. (32 / 64), "the lit sign's cell")
	eq(FX.GlowSign(tex, "off"), true, "off")
	eq(FX.GlowSign(tex, "baller"), true, "white-gold")
	eq(FX.GlowSign(tex, "nope"), false, "unknown state")
	eq(FX.GlowBadge(tex, 0), false, "no badge for tier 0")
	eq(FX.GlowBadge(tex, 5), false, "no tier 5")
	-- no cell of the old atlas is left
	for _, old in ipairs({ "spark", "beam", "cone", "aura", "sparkring", "ring", "roof_off", "roof_lit", "roof_baller" }) do
		eq(FX.GLOW_CELLS[old], nil, "the old cell " .. old .. " is gone")
	end
	eq(W.GLOW.ROOF_W, nil, "no roof light constant")
	-- every cell inside the atlas, none overlapping
	local cells = {}
	for name, c in pairs(FX.GLOW_CELLS) do
		ok(c[1] >= 0 and c[2] >= 0 and c[1] + c[3] <= 256 and c[2] + c[4] <= 64, name .. " inside the atlas")
		for other, d in pairs(cells) do
			ok(c[1] >= d[1] + d[3] or d[1] >= c[1] + c[3] or c[2] >= d[2] + d[4] or d[2] >= c[2] + c[4], name .. " / " .. other .. " overlap")
		end
		cells[name] = c
	end
	-- every painted sheet of the heads ships, as a file, and its grid holds its frames
	local GL = W.Plates.GLOW
	local n = 0
	for name, sh in pairs(GL.SHEETS) do
		n = n + 1
		local fw, fh = readTga("Wuber/" .. W.GLOW.ART:gsub("^Interface\\AddOns\\Wuber\\", ""):gsub("\\", "/") .. sh.file .. ".tga")
		ok(fw and fw > 0 and fh > 0, "sheet " .. name .. " (" .. sh.file .. ") ships")
		ok(sh.n <= sh.cols * sh.rows and #sh.c == sh.n, "sheet " .. name .. ": its grid holds its frames")
		ok(sh.still >= 0 and sh.still < sh.n, "sheet " .. name .. ": its still frame exists")
		for i, c in ipairs(sh.c) do
			ok(c[1] >= 0 and c[2] <= 1 and c[3] >= 0 and c[4] <= 1 and c[1] < c[2] and c[3] < c[4], "sheet " .. name .. " frame " .. i .. " inside 0..1")
		end
	end
	ok(n >= 11, "the sheets are listed (11 since SUPERNOVA became one flipbook)")
	eq(next(w.missingFiles), nil, "no missing file")
	noErrors(w)
	T.clean(w)
end)

test("glow up: the fake game has Rotation with an origin and a looping Translation", function()
	local w = T.newWorld()
	local obs = observer(w)
	local f = obs.env.CreateFrame("Frame", nil, obs.env.UIParent)
	f:SetSize(10, 10)
	f:SetPoint("CENTER")
	local tex = f:CreateTexture()
	local g = tex:CreateAnimationGroup()
	local r = g:CreateAnimation("Rotation")
	r:SetDegrees(30)
	r:SetOrigin("BOTTOM", 0, 0)
	r:SetDuration(1)
	local tr = g:CreateAnimation("Translation")
	tr:SetOffset(0, 60)
	tr:SetDuration(1)
	g:SetLooping("REPEAT")
	g:Play()
	w:advance(2.5)
	ok(g:IsPlaying(), "a looping group still plays after two of its turns")
	eq(r:GetDegrees(), 30, "rotation degrees")
	eq(select(2, tr:GetOffset()), 60, "translation offset")
	g:Stop()
	ok(not g:IsPlaying(), "stops")
	T.clean(w)
end)

test("glow up: one holder per lit plate, eight at most, three moving at most, released at tier 0", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 9)
	light(obs, names[1], 1)
	P.GlowSweep()
	eq(P.GlowCount(), 1, "one lit driver: one holder")
	local h = P.GlowHolder("nameplate" .. obs:plateIndexOf(names[1]))
	ok(h and h:IsShown() and h.back:IsShown(), "on the driver's plate")
	eq(h:GetScript("OnUpdate"), nil, "no OnUpdate on the holder")
	eq(h.back:GetScript("OnUpdate"), nil, "no OnUpdate on the backdrop")
	eq(h:IsMouseEnabled(), false, "mouse-off")
	for i = 2, 9 do light(obs, names[i], 10) end
	P.GlowSweep()
	eq(P.GlowCount(), W.GLOW.MAX_PLATES, "nine lit: eight holders")
	eq(moving(GL), W.GLOW.MAX_MOVING, "three of them move")
	for _, hh in pairs(GL.byUnit) do
		eq(hh:GetScript("OnUpdate"), nil, "no OnUpdate")
		eq(hh.back:GetScript("OnUpdate"), nil, "no OnUpdate on a backdrop")
	end
	for _, hh in ipairs(GL.free) do eq(hh:GetScript("OnUpdate"), nil, "no OnUpdate in the pool") end
	w:advance(3)
	ok(moving(GL) <= W.GLOW.MAX_MOVING, "never four animated")
	-- tier 0: released
	for i = 1, 9 do light(obs, names[i], 0) end
	P.GlowSweep()
	eq(P.GlowCount(), 0, "nobody lit: no holders")
	ok(#GL.free >= W.GLOW.MAX_PLATES, "back in the pool")
	noErrors(w)
	T.clean(w)
end)

test("glow up: never in combat, in an instance, with badges or other players' glows off, or for a hidden driver", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	local key = light(obs, names[1], 3)
	P.GlowSweep()
	eq(P.GlowCount(), 1, "lit")
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	-- combat: hidden at once, nothing new
	w:enterCombat(obs)
	ok(not h:IsShown() and not h.back:IsShown(), "hidden in combat")
	P.GlowSweep()
	ok(not h:IsShown(), "the sweep does nothing in combat")
	w:leaveCombat(obs)
	ok(h:IsShown(), "back after the fight")
	-- an instance
	local oldInst = W.InInstance
	W.InInstance = function() return true end -- stub: W.InInstance reads IsInInstance; the fake game has no instance to walk into
	P.GlowSweep()
	eq(P.GlowCount(), 0, "none inside an instance")
	W.InInstance = oldInst
	P.GlowSweep()
	eq(P.GlowCount(), 1, "back outside")
	-- "Badges over heads" off
	W.db.plates = false
	W.Fire("SETTINGS", "plates")
	eq(P.GlowCount(), 0, "none with badges over heads off")
	W.db.plates = true
	W.Fire("SETTINGS", "plates")
	light(obs, names[1], 3)
	P.GlowSweep()
	eq(P.GlowCount(), 1, "back on")
	-- "Show GLOW UP on other players" off
	W.db.glowOthers = false
	W.Fire("SETTINGS", "glowOthers")
	eq(P.GlowCount(), 0, "none with other players' glows off")
	W.db.glowOthers = true
	W.Fire("SETTINGS", "glowOthers")
	eq(P.GlowCount(), 1, "back on")
	-- a driver the player hid
	W.db.hidden = W.db.hidden or {}
	W.db.hidden[key] = true
	P.GlowSweep()
	eq(P.GlowCount(), 0, "none for a hidden driver")
	W.db.hidden[key] = nil
	noErrors(w)
	T.clean(w)
end)

test("glow up: the stack: glow above shades above mark, small stars with both, the backdrop under every mark, sparkle rests", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local obs, W, P, GL = observer(w)
	local key = W.Key(BOB)
	obs:showPlate(BOB, { force = true })
	w:advance(0.5)
	light(obs, BOB, 1)
	P.GlowSweep()
	local unit = "nameplate" .. obs:plateIndexOf(BOB)
	local h = P.GlowHolder(unit)
	ok(h, "a holder on the driver's plate")
	local _, rel, _, _, y = h:GetPoint(1)
	eq(rel, h.plate, "anchored to the plate")
	eq(y, P.StackBottom(key, "glow"), "at the glow layer")
	local _, _, bigW, bigH = GL.dims(GL.starPx(false))
	eq(h:GetWidth() .. "x" .. h:GetHeight(), bigW .. "x" .. bigH, "the big stars' holder with nothing under it")
	eq(GL.starPx(false), 18, "the big star: 14 px boosted 1.25 times")
	eq(GL.starPx(true), 13, "the small star: 10 px boosted 1.25 times")
	-- a VIG crown under it, then the shades: crown < shades < glow, small size with both
	W.IsVig = function(k) return k == key end -- stub: W.IsVig reads the shipped VIG list; the test driver is on no list
	P.Sweep()
	W.BallerMark(BOB, "2")
	P.GlowSweep()
	local markTop = P.MarkTop(key)
	ok(markTop > 0, "a mark")
	local shadesBottom = P.StackBottom(key, "shades")
	ok(shadesBottom >= markTop, "shades above the mark")
	_, _, _, _, y = h:GetPoint(1)
	ok(y >= shadesBottom + 44, "glow above the shades (" .. tostring(y) .. " >= " .. (shadesBottom + 44) .. ")")
	local _, _, smallW, smallH = GL.dims(GL.starPx(true))
	eq(h:GetWidth() .. "x" .. h:GetHeight(), smallW .. "x" .. smallH, "small stars with a mark and shades under it")
	ok(smallW < bigW and smallH < bigH, "the small holder is smaller")
	local n = 0
	for _, s in ipairs(h.stars) do if s:IsShown() and s:GetWidth() == GL.starPx(true) then n = n + 1 end end
	eq(n, W.GLOW.STARS, "all five stars are small, none dropped")
	-- the backdrop: one frame, a lower level than every mark on the plate
	local lowest = math.huge
	for _, f in ipairs(obs:onPlate(BOB)) do
		if f ~= h.back then lowest = math.min(lowest, f:GetFrameLevel()) end
	end
	ok(h.back:GetFrameLevel() < lowest, "backdrop level " .. h.back:GetFrameLevel() .. " under every mark's (" .. lowest .. ")")
	eq(h.back:GetFrameStrata(), "BACKGROUND", "background strata")
	-- tier 3: the shades' sparkle rests; tier 1: it comes back
	local shades = P.BallerHolder(unit)
	ok(shades, "shades on the plate")
	light(obs, BOB, 6)
	P.GlowSweep()
	eq(shades.glowRest, true, "sparkle resting at tier 3")
	W.db.reduceMotion = false
	w:advance(0.3)
	eq(shades.sparkle:GetAlpha(), 0.35, "the still alpha")
	light(obs, BOB, 3)
	P.GlowSweep()
	eq(shades.glowRest, nil, "back at tier 2")
	light(obs, BOB, 0)
	P.GlowSweep()
	eq(P.GlowCount(), 0, "released")
	eq(shades.glowRest, nil, "sparkle back when the glow goes")
	noErrors(w)
	T.clean(w)
end)

test("glow up: the burst plays on a rise, not on the first beacon or a fall, done by BURST_DONE, calm is a fade only, never in combat", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	light(obs, names[1], 3)
	P.GlowSweep()
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	eq(h.burstAt, nil, "first beacon heard: no burst")
	light(obs, names[1], 6)
	P.GlowSweep()
	ok(h.burstAt and h.burstCalm == false, "a rise: the burst")
	ok(h.pop:IsPlaying() and h.bloom:IsPlaying(), "the shine pop and the stars' bloom play")
	ok(not h.calmStars:IsPlaying(), "not the calm fade")
	local starShots, burstShot = 0, false
	for _, s in ipairs(h.shot) do
		if s.kind == "star" then starShots = starShots + 1 end
		if s.kind == "tex" and s.what == h.burstTex then burstShot = true end
	end
	eq(starShots, W.GLOW.STARS, "the five stars light up one after another")
	ok(burstShot, "the burst sheet plays")
	for i = 1, W.GLOW.STARS do ok(h.busyStar[i], "star " .. i .. " is in its light-up") end
	eq(#h.ins, 3, "the new tier's three parts (beam, aura, embers) come in after the tier-up")
	local shockShot = false
	for _, s in ipairs(h.shot) do if s.kind == "tex" and s.what == h.shockTex then shockShot = true end end
	ok(shockShot, "the floor shockwave plays with it")
	for _, e in ipairs(h.ins) do ok(e.t:GetAlpha() == 0, "a part of the tier waits, see-through, for the tier-up's own three") end
	ok(GL.driver and GL.driver:GetScript("OnUpdate"), "the one shared driver runs it")
	-- the white pop is for BALLER only
	local r, g, b = h.popF.tex:GetVertexColor()
	ok(g < 0.9 and b < 0.5, "a gold pop for a bystander (" .. tostring(r) .. " " .. tostring(g) .. " " .. tostring(b) .. ")")
	-- (v4) never more than W.GLOW.MAX_LAYERS effect layers at once, through the whole tier-up
	local most = 0
	for _ = 1, math.ceil((GL.BURST_DONE + 0.1) / 0.05) do
		most = math.max(most, GL.layers(h))
		ok(GL.layers(h) <= W.GLOW.MAX_LAYERS, "at most " .. W.GLOW.MAX_LAYERS .. " effect layers at once (" .. GL.layers(h) .. ")")
		w:advance(0.05)
	end
	eq(W.GLOW.MAX_LAYERS, 3, "three at most (Google's v4 pack)")
	ok(most >= 2, "control: the tier-up's layers were counted (" .. most .. ")")
	for _, g2 in ipairs(h.burstGroups) do
		ok(not g2:IsPlaying(), "a burst group is done by BURST_DONE")
	end
	eq(#h.shot, 0, "no one-shot left")
	eq(#h.ins, 0, "no fade-in left")
	ok(not h.burstTex:IsShown(), "the burst sheet is hidden again")
	for _, g2 in ipairs(h.burstGroups) do ok(g2:GetDuration() <= GL.BURST_DONE + 1e-6, "a burst group lasts at most BURST_DONE") end
	eq(GL.BURST_DONE, 1.3, "BURST_DONE: the tier-up's 0.8 s sheets, then the tier's three parts one after another")
	ok(h.aura:GetAlpha() == h.aura.base and h.embers:GetAlpha() == h.embers.base and h.beam:GetAlpha() == h.beam.base, "the new parts arrived at their full alpha")
	ok(not h.shockTex:IsShown(), "the shockwave is hidden again")
	eq(GL.layers(h), 3, "BLAZING: three layers")
	-- a fall: no burst
	h.burstAt = nil
	light(obs, names[1], 3)
	P.GlowSweep()
	eq(h.burstAt, nil, "no burst on a fall")
	-- BALLER: the white pop
	light(obs, names[1], 6)
	P.GlowSweep()
	h.burstAt = nil
	ok(GL.burst(h, true), "a BALLER burst")
	r, g, b = h.popF.tex:GetVertexColor()
	ok(g > 0.99 and b > 0.99, "white for a BALLER tier-up")
	w:advance(GL.BURST_DONE + 0.1)
	-- calm (Reduce motion): one fade, no mover, no OnUpdate
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	eq(moving(GL), 0, "stills under Reduce motion")
	light(obs, names[1], 10)
	P.GlowSweep()
	eq(h.burstCalm, true, "the calm one")
	for _, name in ipairs({ "snova", "vortex", "flares" }) do
		ok(h.calmIn[name] and h.calmIn[name]:IsPlaying(), "SUPERNOVA's new " .. name .. " fades in")
		eq(h.calmIn[name]:GetDuration(), GL.CALM, name .. ": 0.6 s")
	end
	ok(not h.calmStars:IsPlaying(), "the stars stay: no fade of the stars' frame")
	ok(not h.pop:IsPlaying() and not h.bloom:IsPlaying(), "no pop, no bloom")
	eq(#h.shot, 0, "no one-shot sheet in calm")
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	-- combat: skipped
	light(obs, names[1], 3)
	P.GlowSweep()
	h.burstAt = nil
	w:enterCombat(obs)
	eq(GL.burst(h, false), false, "no burst in combat")
	w:leaveCombat(obs)
	-- no Scale animation ever on a frame that holds text (the holders hold none; the moment's card holds text)
	for _, hh in ipairs({ h, h.back }) do
		local regions = { hh:GetRegions() }
		for _, rg in ipairs(regions) do ok(rg:GetObjectType() ~= "FontString", "no text in a holder") end
	end
	noErrors(w)
	T.clean(w)
end)

test("glow up: your own head, mid-screen over your shades, and its tier-up from DRIVE_GLOW", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local DR = W.Drive
	local tier, selling = 2, true
	local oldNow, oldSell = DR.GlowTierNow, DR.Selling
	DR.GlowTierNow = function() return tier, 3 end -- stub: Drive.Glow's count is part A's (tests/drive); this test owns the picture
	DR.Selling = function() return selling end -- stub: on the road without a whole driver session
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	local h = P.GlowSelf()
	ok(h and h:IsShown(), "your own glow shows with no nameplate")
	local _, rel, relPt = h:GetPoint(1)
	ok(rel == obs.env.UIParent and relPt == "CENTER", "over the middle of the screen")
	ok(h.burstAt ~= nil, "your tier-up plays the burst")
	eq(h.moving, true, "yours moves first")
	-- your shades: the glow goes above them
	W.BallerMark(W.myKey or W.Key(TESTCHAR), "2")
	w:advance(0.5)
	local sh = P.BallerSelf()
	ok(sh and h.lastUp >= sh.lastUp + 44, "above your shades (" .. tostring(h.lastUp) .. ")")
	-- BALLER: the white pop
	tier = 3
	W.Fire("DRIVE_GLOW", 3, 2, "baller")
	ok(h.pop:IsPlaying(), "a BALLER tier-up pops")
	local _, pg, pb = h.popF.tex:GetVertexColor()
	ok(pg > 0.99 and pb > 0.99, "white for a BALLER tier-up")
	eq(sh.glowRest, true, "your shades' sparkle rests at tier 3")
	-- off the road: gone
	selling = false
	P.GlowSweep()
	eq(P.GlowSelf(), nil, "off the road: no glow over your head")
	selling = true
	tier = 0
	P.GlowSweep()
	eq(P.GlowSelf(), nil, "tier 0: nothing")
	DR.GlowTierNow, DR.Selling = oldNow, oldSell
	noErrors(w)
	T.clean(w)
end)

test("glow up: your own glow's feet follow your race's height (GL.raceK): a Gnome's ring sits higher, an unknown race is medium", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local DR = W.Drive
	local oldNow, oldSell, oldRace = DR.GlowTierNow, DR.Selling, obs.env.UnitRace
	DR.GlowTierNow = function() return 2, 3 end -- stub: Drive.Glow's count is part A's (tests/drive); this test owns the picture
	DR.Selling = function() return true end -- stub: on the road without a whole driver session
	local race = "Orc"
	obs.env.UnitRace = function() return race, race, 2 end -- stub: the race the game reports for "player"
	eq(GL.raceK("player"), 1, "Orc: medium height")
	eq(GL.raceK(nil), 1, "no unit: medium height")
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	local h = P.GlowSelf()
	ok(h and h:IsShown(), "your own glow shows")
	GL.placeSelf()
	local orcY = h.bodyY
	race = "Gnome"
	eq(GL.raceK("player"), GL.RACE_H.Gnome, "Gnome: the table's height")
	GL.placeSelf()
	local gnomeY = h.bodyY
	local want = (GL.SELF_BODY - GL.CHAR_H / 2) * (GL.RACE_H.Gnome - 1)
	ok(math.abs((gnomeY - orcY) - want) < 0.01, "a Gnome's body sits " .. tostring(want) .. " higher (got " .. tostring(gnomeY - orcY) .. ")")
	ok(gnomeY > orcY, "a Gnome's feet are higher on the screen than an Orc's")
	race = "Martian"
	eq(GL.raceK("player"), 1, "an unknown race: medium height")
	obs.env.UnitRace = nil
	eq(GL.raceK("player"), 1, "no UnitRace at all: medium height")
	DR.GlowTierNow, DR.Selling, obs.env.UnitRace = oldNow, oldSell, oldRace
	noErrors(w)
	T.clean(w)
end)

test("glow up: the paying rider sees the driver's head go up at once from RIDE_GLOW", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	local key = light(obs, names[1], 2)
	P.GlowSweep()
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	eq(h.tier, 1, "LIT")
	W.Fire("RIDE_GLOW", { id = "g1", driver = names[1], driverKey = key, glow = { tier = 2, up = true, baller = true } })
	eq(h.tier, 2, "GLOWING at once")
	ok(h.burstAt and h.pop:IsPlaying(), "the burst")
	local _, pg, pb = h.popF.tex:GetVertexColor()
	ok(pg > 0.99 and pb > 0.99, "with the BALLER white pop")
	eq(#h.ins, 2, "GLOWING's two parts come in after the tier-up: the halo and the beam")
	ok(h.ins[1] and h.ins[1].t == h.halo and h.ins[2] and h.ins[2].t == h.beam, "the halo, then the beam")
	eq(#h.stars, W.GLOW.STARS, "still five stars")
	P.GlowSweep()
	eq(h.tier, 2, "the forecast holds until the beacon says it")
	noErrors(w)
	T.clean(w)
end)

test("glow up: the moment: rider kicker, line and sound; same tier a toast only; driver kicker and gold toast", function()
	local w = T.newWorld()
	local obs, W = observer(w)
	local FX, M = W.FX, W.Mod("FX.Moments")
	W.db.sound = true
	w:advance(30) -- past the login wait (UI.MayOpen)
	local before = #obs.sounds
	eq(FX.OnGlow({ side = "rider", tier = 3, up = true }, "Bob"), "queued", "queued")
	local run = M.GlowRun()
	ok(run, "plays now")
	local card = M.GlowCard()
	eq(card.kicker:GetText(), "GLOW UP", "the kicker")
	eq(card.line:GetText(), "Your tip took Bob to BLAZING", "the line")
	ok(card.panel.bg:IsShown(), "on a solid panel")
	eq(obs.sounds[#obs.sounds], "Interface\\AddOns\\Wuber\\Media\\sound\\glow_up_silver.ogg", "BLAZING's sound")
	-- no Scale animation on the card (it holds text)
	for _, g in ipairs({ card:GetAnimationGroups() }) do
		for _, a in ipairs({ g:GetAnimations() }) do ok(a:GetObjectType() ~= "Scale", "no Scale on the card") end
	end
	w:advance(2.05)
	ok(not card:IsShown(), "gone by 2.0 s")
	-- the same tier: a toast only, no kicker, no sound
	local n = #obs.sounds
	eq(FX.OnGlow({ side = "rider", tier = 2 }, "Bob"), "toast", "a toast")
	eq(#obs.sounds, n, "no sound")
	ok(not card:IsShown(), "no kicker")
	-- BALLER
	FX.OnGlow({ side = "rider", tier = 4, up = true, baller = true }, "Bob")
	eq(card.kicker:GetText(), "BALLER GLOW UP", "BALLER kicker")
	eq(obs.sounds[#obs.sounds], "Interface\\AddOns\\Wuber\\Media\\sound\\glow_up_gold.ogg", "SUPERNOVA's sound")
	w:advance(2.1)
	-- the driver's own tier-up from DRIVE_GLOW
	W.Fire("DRIVE_GLOW", 1, 0, "tip")
	ok(M.GlowRun() and M.GlowRun().info.side == "driver", "the driver's moment")
	eq(card.line:GetText(), "You're LIT", "You're LIT")
	eq(obs.sounds[#obs.sounds], "Interface\\AddOns\\Wuber\\Media\\sound\\glow_up_bronze.ogg", "LIT's sound")
	w:advance(2.1)
	-- the same tier on the driver's side: nothing from the moment
	M.StopGlow()
	n = #obs.sounds
	W.Fire("DRIVE_GLOW", 2, 2, "tip")
	eq(M.GlowRun(), nil, "no moment for a kept tier")
	eq(#obs.sounds, n, "no sound")
	eq(next(w.missingFiles), nil, "the sound files ship")
	noErrors(w)
	T.clean(w)
end)

test("glow up: the moment waits behind the paid flash, never plays in combat, calm under Reduce motion", function()
	local w = T.newWorld()
	local obs, W = observer(w)
	local FX, M = W.FX, W.Mod("FX.Moments")
	W.db.sound = true
	w:advance(30)
	-- the paid flash just burst: it waits its turn
	FX.paidAt = obs.env.GetTime()
	FX.OnGlow({ side = "rider", tier = 2, up = true }, "Bob")
	eq(M.GlowRun(), nil, "waits behind the paid flash")
	ok(M.GlowPending(), "pending")
	w:advance(2)
	ok(M.GlowRun(), "plays after it")
	w:advance(2.1)
	-- combat: waits; no sound in a fight
	local n = #obs.sounds
	w:enterCombat(obs)
	FX.OnGlow({ side = "rider", tier = 3, up = true }, "Bob")
	eq(M.GlowRun(), nil, "not in combat")
	eq(#obs.sounds, n, "no sound in combat")
	w:leaveCombat(obs)
	w:advance(1)
	ok(M.GlowRun(), "after the fight")
	w:advance(2.1)
	-- Reduce motion: one 0.6 s fade
	W.db.reduceMotion = true
	FX.OnGlow({ side = "rider", tier = 1, up = true }, "Bob")
	local run = M.GlowRun()
	ok(run and run.calm, "calm")
	eq(M.GlowCard().calm:GetDuration(), 0.6, "0.6 s")
	w:advance(0.65)
	ok(not M.GlowCard():IsShown(), "gone after 0.6 s")
	-- sound off: no sound
	W.db.sound = false
	n = #obs.sounds
	W.db.reduceMotion = false
	FX.OnGlow({ side = "rider", tier = 4, up = true }, "Bob")
	eq(#obs.sounds, n, "sound off: none")
	noErrors(w)
	T.clean(w)
end)

-- a D as this client hears it from name (Net.Beacons heardBeacon, the real decode), field 30 = glow (nil: 29 fields)
local function hearD(client, name, glow)
	local W = client.W
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", W.Faction(), W.GLOW.VER, "", "0", "0", "", "1" }
	for i = 17, 29 do f[i] = "" end
	f[30] = glow
	W.Mod("Net.Beacons").heardBeacon(name, name, W.Key(name), f, "2", "CHANNEL", false)
	W.Plates.GLOW.dirty = true
	W.Plates.GlowSweep()
end

test("glow up: bystanders: unlit then LIT bursts, the first beacon heard lit does not, a fall does not", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 3, "Beaconbot")
	-- (1) a 2.9.0 driver heard first with no field 30, then "0", then "1" with the plate up: a holder and the burst
	hearD(obs, names[1], nil)
	eq(P.GlowCount(), 0, "not lit: no holder")
	hearD(obs, names[1], "0")
	eq(P.GlowCount(), 0, "switched off: no holder")
	hearD(obs, names[1], "1")
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	ok(h and h:IsShown(), "LIT: a holder appears")
	ok(h and h.burstAt ~= nil, "0 to LIT: the burst plays for a bystander")
	ok(h and h.pop:IsPlaying(), "its pop plays")
	-- (2) the first beacon ever heard carries "3": a holder, no burst
	hearD(obs, names[2], "3")
	local h2 = GL.byUnit["nameplate" .. obs:plateIndexOf(names[2])]
	ok(h2 and h2:IsShown(), "lit on the first beacon: a holder")
	eq(h2 and h2.tier, 2, "GLOWING")
	eq(h2 and h2.burstAt, nil, "the first beacon heard: no burst")
	-- (3) a fall 3 -> 1: no burst
	hearD(obs, names[3], "3")
	local h3 = GL.byUnit["nameplate" .. obs:plateIndexOf(names[3])]
	eq(h3 and h3.burstAt, nil, "first heard: quiet")
	hearD(obs, names[3], "1")
	eq(h3 and h3.tier, 1, "fell to LIT")
	eq(h3 and h3.burstAt, nil, "a fall: no burst")
	eq(W.drivers[W.Key(names[3])].glowRoseAt, nil, "a fall marks no rise")
	noErrors(w)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (2.9.0, the redesign) five stars at every tier, the parts of each tier, the readable rule, the shared driver, a release
-- in the middle of a burst, calm, the old client and the two switches
---------------------------------------------------------------------------

local BARS_OF_TIER = { 1, 3, 6, 10 } -- LIT, GLOWING, BLAZING, SUPERNOVA

local function litHolder(obs, name, bars)
	local P, GL = obs.W.Plates, obs.W.Plates.GLOW
	light(obs, name, bars)
	P.GlowSweep()
	return GL.byUnit["nameplate" .. obs:plateIndexOf(name)]
end

local function shownStars(h)
	local n = 0
	for _, s in ipairs(h.stars) do if s:IsShown() and s:GetWidth() > 0 and s:GetHeight() > 0 then n = n + 1 end end
	return n
end

local function shown(t) return t ~= nil and t:IsShown() end

test("glow up: every tier shows exactly five stars, never fewer, also at 1 and 9 bars and for a driver's own head", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	eq(W.GLOW.STARS, 5, "five stars")
	local names = bots(w, obs, 1)
	-- every bar count 1..10 (a bar count never counts stars): LIT at 1 and 2, GLOWING 3-5, BLAZING 6-9, SUPERNOVA at 10
	local want = { 1, 1, 2, 2, 2, 3, 3, 3, 3, 4 }
	for bars = 1, 10 do
		local h = litHolder(obs, names[1], bars)
		ok(h and h:IsShown(), bars .. " bars: a holder")
		eq(h.tier, want[bars], bars .. " bars: the tier")
		eq(#h.stars, W.GLOW.STARS, bars .. " bars: five star textures")
		eq(shownStars(h), W.GLOW.STARS, bars .. " bars: five shown stars")
		eq(#h.bright, W.GLOW.STARS, bars .. " bars: five bright copies")
		for i = 1, W.GLOW.STARS do ok(h.bright[i]:IsShown(), bars .. " bars: bright copy " .. i .. " shown") end
		w:advance(1.2)
		eq(shownStars(h), W.GLOW.STARS, bars .. " bars, a second on: still five")
	end
	-- the same on a stack with shades under it (small stars): still five
	local h = litHolder(obs, names[1], 6)
	W.IsVig = function(k) return k == W.Key(names[1]) end -- stub: W.IsVig reads the shipped VIG list; the test driver is on no list
	P.Sweep()
	W.BallerMark(names[1], "2")
	P.GlowSweep()
	eq(shownStars(h), W.GLOW.STARS, "small stars: five")
	-- your own head: five at every tier
	local DR = W.Drive
	local tier, oldNow, oldSell = 1, DR.GlowTierNow, DR.Selling
	DR.GlowTierNow = function() return tier, 1 end -- stub: Drive.Glow's count is part A's; this test owns the picture
	DR.Selling = function() return true end -- stub: on the road without a whole driver session
	for t = 1, 4 do
		tier = t
		W.Fire("DRIVE_GLOW", t, 0, "tip")
		P.GlowSweep()
		local me = P.GlowSelf()
		ok(me, "tier " .. t .. ": your head")
		eq(me and shownStars(me), W.GLOW.STARS, "tier " .. t .. ": your own head has five stars")
		w:advance(1.2)
	end
	DR.GlowTierNow, DR.Selling = oldNow, oldSell
	noErrors(w)
	T.clean(w)
end)

test("glow up: the parts of each tier (v4): halo; halo and beam; beam, aura and embers; the SUPERNOVA sheet, vortex and flares; three at most, tinted per tier", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local S = T.S or T.H.S
	local names = bots(w, obs, 1)
	local want = { { halo = true }, { halo = true, beam = true }, { beam = true, aura = true, embers = true },
		{ snova = true, vortex = true, flares = true } }
	local function same(col, r, g, b) return math.abs(r - col[1]) < 1e-6 and math.abs(g - col[2]) < 1e-6 and math.abs(b - col[3]) < 1e-6 end
	local function check(tier, label, bars)
		w:advance(1.5) -- (a tier-up's burst lights the stars with its own sheet, then brings the parts in)
		litHolder(obs, names[1], bars) -- (heard again: a row not heard for a while is let go)
		local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
		eq(h.tier, tier, label .. ": tier")
		for name in pairs(GL.PART) do
			eq(shown(h[name]), want[tier][name] == true, label .. ": " .. name)
		end
		ok(GL.layers(h) <= W.GLOW.MAX_LAYERS, label .. ": at most three effect layers (" .. GL.layers(h) .. ")")
		eq(h.glow, nil, label .. ": no v3 soft glow")
		eq(h.sparks, nil, label .. ": no v3 sparks")
		eq(h.rays, nil, label .. ": no v3 starburst")
		if tier == 2 then local r, g, b = h.beam:GetVertexColor() ok(same(GL.WARM, r, g, b), label .. ": the beam warm gold") end
		if tier == 3 then
			local r, g, b = h.beam:GetVertexColor() ok(same(GL.AMBER, r, g, b), label .. ": the beam amber")
			r, g, b = h.aura:GetVertexColor() ok(same(GL.AMBER, r, g, b), label .. ": the aura amber")
		end
		local sheet = tier >= 4 and GL.SHEETS.nova or GL.SHEETS.shimmer
		for i = 1, W.GLOW.STARS do
			eq(h.stars[i].sheet, sheet, label .. ": star " .. i .. " draws the " .. (tier >= 4 and "nova" or "gold") .. " sheet")
			eq(S[h.stars[i]].texture, W.GLOW.ART .. sheet.file, label .. ": star " .. i .. "'s texture file")
			eq(S[h.bright[i]].texture, W.GLOW.ART .. sheet.file, label .. ": its bright copy's file")
		end
		return h
	end
	litHolder(obs, names[1], 1) check(1, "LIT", 1)
	litHolder(obs, names[1], 3) check(2, "GLOWING", 3)
	litHolder(obs, names[1], 6) check(3, "BLAZING", 6)
	local h = litHolder(obs, names[1], 10) check(4, "SUPERNOVA", 10)
	-- the v4 sheets (Google's pack), and the five head stars kept
	local files = { halo = "glow_halo_v4", beam = "beam_epic_v4", aura = "aura_epic_v4", embers = "embers_wrap_v4",
		snova = "supernova_epic_v4", vortex = "nova_vortex_v4", flares = "nova_flares_front_v4" }
	for name, f in pairs(files) do
		eq(GL.SHEETS[name].file, f, name .. "'s v4 sheet")
		if h[name] then eq(S[h[name]].texture, W.GLOW.ART .. f, name .. "'s texture") end
	end
	-- Google's grids and frames a second (README), and the still frames Reduce motion shows
	local grid = { halo = { 1, 1, 1, 0, 0 }, beam = { 8, 2, 16, 16, 0 }, aura = { 4, 4, 16, 14, 4 }, embers = { 8, 4, 32, 24, 0 },
		snova = { 4, 4, 16, 14, 4 }, vortex = { 4, 4, 16, 14, 4 }, flares = { 8, 4, 32, 24, 0 }, burst = { 4, 4, 16, 20, 6 },
		shock = { 4, 4, 16, 20, 6 }, lightup = { 4, 2, 8, 12, 6 }, shimmer = { 4, 2, 8, 8, 3 }, nova = { 4, 2, 8, 12, 3 }, fade = { 4, 2, 8, 10, 0 } }
	for name, g in pairs(grid) do
		local sh = GL.SHEETS[name]
		eq(sh.cols .. "x" .. sh.rows .. " " .. sh.n, g[1] .. "x" .. g[2] .. " " .. g[3], name .. ": grid and frames")
		if g[3] > 1 then eq(sh.fps, g[4], name .. ": frames a second") end
		eq(sh.still, g[5], name .. ": the still frame")
	end
	-- the front layers are dimmed (never hide the armour close up); no turning texture: every part is a flipbook
	ok(h.flares.base <= 0.5 and GL.PART.embers.a <= 0.5, "the front layers are dimmed")
	eq(GL.PART.embers.layer .. GL.PART.flares.layer, "BORDERBORDER", "the front layers draw over the back ones")
	eq(#h.groups, 0, "no turning texture")
	-- SUPERNOVA's colour turns gold, white-hot, violet-prism while it moves
	w:advance(1.5)
	h = litHolder(obs, names[1], 10)
	ok(h.moving, "it moves")
	local t0 = obs.env.GetTime()
	GL.step(t0 + 0.1)
	local f1 = h.snova.fi
	GL.step(t0 + 0.1 + 1 / GL.SHEETS.snova.fps)
	ok(h.snova.fi ~= f1, "the SUPERNOVA sheet steps its frames (" .. tostring(f1) .. " -> " .. tostring(h.snova.fi) .. ")")
	local tv = GL.NOVA_CYCLE * 2 / 3 -- (a whole cycle in: violet-prism)
	GL.step(math.floor(t0 / GL.NOVA_CYCLE + 1) * GL.NOVA_CYCLE + tv)
	local r, g, b = h.snova:GetVertexColor()
	ok(same(GL.VIOLET, r, g, b), "SUPERNOVA turns violet-prism (" .. r .. " " .. g .. " " .. b .. ")")
	r, g, b = h.flares:GetVertexColor()
	ok(same(GL.VIOLET, r, g, b), "its flares too")
	GL.step(t0 + GL.GLINT_MAX + 5)
	eq(#h.shot, 0, "no recurring one-shot under SUPERNOVA")
	-- Reduce motion: every sheet shows its still frame, SUPERNOVA stays gold, still three layers
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	for _, p in ipairs(h.loops) do eq(p.fi, p.sheet.still, "Reduce motion: " .. p.sheet.file .. " on its still frame") end
	r, g, b = h.snova:GetVertexColor()
	ok(same(GL.GOLD, r, g, b), "Reduce motion: SUPERNOVA gold, no turn")
	eq(GL.layers(h), 3, "Reduce motion: the same three layers, still")
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	-- a fall takes the parts away again
	litHolder(obs, names[1], 6) check(3, "back to BLAZING", 6)
	litHolder(obs, names[1], 1) check(1, "back to LIT", 1)
	-- GLOWING: the rare glint still comes
	h = litHolder(obs, names[1], 3)
	w:advance(1.5)
	h = litHolder(obs, names[1], 3)
	t0 = obs.env.GetTime()
	GL.step(t0 + GL.GLINT_MAX + 1)
	local glints = 0
	for _, s in ipairs(h.shot) do if s.kind == "star" then glints = glints + 1 end end
	eq(glints, 1, "GLOWING: a rare glint")
	noErrors(w)
	T.clean(w)
end)

-- the lowest edge (bottom) of a texture or frame, in the plate's units, over the plate's top
local function over(t, plate) return (t:GetBottom() or -999) - plate:GetTop() end

-- the middle of a texture or frame, up and across
local function mid(t) return ((t:GetTop() or 0) + (t:GetBottom() or 0)) / 2, ((t:GetLeft() or 0) + (t:GetRight() or 0)) / 2 end
-- (v4) the body parts and where Google's pack puts them (GL.PLACE: over the feet, against the character's height)
local BODY = { "beam", "aura", "embers", "snova", "vortex", "flares" }

test("glow up: readable: the stars never leave the holder, the halo never reaches under the plate's top + GAP, the body parts sit as the v4 pack says", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	for _, bars in ipairs({ 3, 6, 10 }) do
		local h = litHolder(obs, names[1], bars)
		ok(h.coreY, "tier " .. h.tier .. ": a plate holder knows its height over the plate")
		h.burstAt = nil
		GL.burst(h, false)
		ok(h.burstTex:GetNumPoints() >= 1, "tier " .. h.tier .. ": the burst sheet has its place on the very first burst")
		ok(h.shockTex:GetNumPoints() >= 1, "tier " .. h.tier .. ": the shockwave has its place on the very first burst")
		ok(h.popF:GetNumPoints() >= 1, "tier " .. h.tier .. ": the core flash has its place on the very first burst")
		local t0 = obs.env.GetTime()
		local seen = 0
		for _, dt in ipairs({ 0, 0.2, 0.45, 0.8, 1.3, 1.9, 2.7, 3.4, 4.6, 6.1, 9.9 }) do
			GL.step(t0 + dt)
			local hb = h:GetBottom()
			for i = 1, #h.stars do
				local s, bright = h.stars[i], h.bright[i]
				ok(s:GetBottom() >= hb - 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": star " .. i .. " bottom " .. s:GetBottom() .. " >= holder bottom " .. hb)
				ok(bright:GetBottom() >= hb - 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": bright copy " .. i .. " inside the holder")
				ok(s:GetTop() <= h:GetTop() + 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": star " .. i .. " top inside the holder")
				ok(s:GetLeft() >= h:GetLeft() - 1e-6 and s:GetRight() <= h:GetRight() + 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": star " .. i .. " sideways inside the holder")
			end
			if h.halo:IsShown() then
				seen = seen + 1
				ok(over(h.halo, h.plate) >= GL.GAP - 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": the halo's bottom " .. over(h.halo, h.plate) .. " over the plate's top >= " .. GL.GAP)
			end
			for _, name in ipairs(BODY) do
				if h[name] and h[name]:IsShown() then
					seen = seen + 1
					ok(h[name].frac == nil or h[name].frac == 1, "tier " .. h.tier .. " t+" .. dt .. ": " .. name .. " is whole (on the body, never cut)")
				end
			end
			-- (the core flash is a frame group on the game's own clock, which these GL.step times do not move: past its
			-- 0.65 s it is over in the game, so it is not counted then; the burst test counts it on the game's clock)
			local flashOver = h.pop:IsPlaying() and dt >= GL.FLASH_IN + GL.FLASH_OUT
			ok(GL.layers(h) - (flashOver and 1 or 0) <= W.GLOW.MAX_LAYERS, "tier " .. h.tier .. " t+" .. dt .. ": at most three layers (" .. GL.layers(h) .. ")")
			if h.burstTex:IsShown() then
				seen = seen + 1
				ok(h.burstTex.frac == nil or h.burstTex.frac == 1, "tier " .. h.tier .. " t+" .. dt .. ": the burst is whole (at the chest, never cut)")
			end
		end
		ok(seen >= 10, "tier " .. h.tier .. ": the parts were looked at")
		w:advance(1.5)
	end
	-- every body part: centred under the plate, its middle UP x CHAR_H over the feet (CHAR_H / 2 under the body's middle,
	-- the plate's height plus BODY_DROP under the plate's top), S x CHAR_H big; drawn behind the plate and its name
	local function check(h, name)
		local t, pl, H = h[name], GL.PLACE[name], GL.CHAR_H
		local k = GL.SCALE[h.tier] or 1 -- (BLAZING and SUPERNOVA bigger; a ground part grows from the feet)
		ok(t and t:IsShown(), "tier " .. h.tier .. " shows " .. name)
		local body = h.plate:GetTop() - h.plate:GetHeight() - GL.BODY_DROP
		local y, x = mid(t)
		local hh = pl.h and pl.h * H or pl.s * H
		local wd = pl.w and pl.w * H or (pl.tall and hh / 2 or hh)
		hh, wd = math.floor(hh * k + 0.5), math.floor(wd * k + 0.5)
		-- (a RING part: its painted ring's centre, RING x its height under its middle, is on the feet)
		local want = body - H / 2 + (pl.ring and pl.ring * hh or pl.up * H * (pl.feet and k or 1))
		ok(math.abs(y - want) < 1e-6, name .. " sits where the pack says over the feet: middle " .. y .. ", want " .. want)
		ok(math.abs(x - select(2, mid(h.plate))) < 1e-6, name .. " is centred under the plate")
		ok(math.abs(t:GetHeight() - hh) < 1e-6 and math.abs(t:GetWidth() - wd) < 1e-6,
			name .. " is " .. wd .. " x " .. hh .. " (" .. t:GetWidth() .. " x " .. t:GetHeight() .. ")")
	end
	local h = litHolder(obs, names[1], 10)
	for _, name in ipairs({ "snova", "vortex", "flares" }) do check(h, name) end
	local plateTop = h.plate:GetTop()
	ok(mid(h.vortex) - GL.PLACE.vortex.ring * h.vortex:GetHeight() < mid(h.snova), "the vortex's ring is at the feet, under the SUPERNOVA sheet at the chest")
	ok(math.abs(select(1, mid(h)) - select(1, mid(h))) < 1e-6 and h:GetBottom() >= plateTop - 1e-6, "the five stars stay over the head")
	h.burstAt = nil
	GL.burst(h, false)
	w:advance(0.1) -- (the sheets show from their first step)
	check(setmetatable({ burst = h.burstTex }, { __index = h }), "burst")
	check(setmetatable({ shock = h.shockTex }, { __index = h }), "shock")
	ok(mid(h.shockTex) < mid(h.burstTex), "the shockwave on the floor, the burst at the chest")
	local br, bg, bb = h.burstTex:GetVertexColor()
	ok(math.abs(br - GL.GOLD[1]) < 1e-6 and math.abs(bg - GL.GOLD[2]) < 1e-6 and math.abs(bb - GL.GOLD[3]) < 1e-6, "a bystander's burst is gold")
	w:advance(1.1)
	h = litHolder(obs, names[1], 10) -- (heard again: a row not heard for a while is let go)
	local lv, plv = h.back:GetFrameLevel(), h.plate:GetFrameLevel()
	ok(lv and plv and lv <= plv, "the backdrop is drawn behind the plate's name (level " .. tostring(lv) .. " <= " .. tostring(plv) .. ")")
	-- BLAZING (another driver): its beam, aura and embers on the body too
	local blazeName = "Glowblaze"
	w:addBot(blazeName)
	obs:showPlate(blazeName, { force = true })
	h = litHolder(obs, blazeName, 6)
	eq(h.tier, 3, "6 bars: BLAZING")
	for _, name in ipairs({ "beam", "aura", "embers" }) do check(h, name) end
	-- your own head: no name under it, nothing cut
	local DR = W.Drive
	local oldNow, oldSell = DR.GlowTierNow, DR.Selling
	DR.GlowTierNow = function() return 4, 10 end -- stub: Drive.Glow's count is part A's; this test owns the picture
	DR.Selling = function() return true end -- stub: on the road without a whole driver session
	W.Fire("DRIVE_GLOW", 4, 3, "tip")
	local me = P.GlowSelf()
	ok(me and me.coreY == nil, "your own head: no plate, nothing cut")
	for _, name in ipairs({ "halo", "beam", "aura", "embers", "snova", "vortex", "flares" }) do
		if me[name] then ok(me[name].frac == nil or me[name].frac == 1, "your own " .. name .. " is whole") end
	end
	ok(mid(me.vortex) < mid(me) and mid(me.snova) < mid(me), "your own SUPERNOVA parts sit lower than your stars, on your body")
	DR.GlowTierNow, DR.Selling = oldNow, oldSell
	noErrors(w)
	T.clean(w)
end)

test("glow up: the one shared driver: OnUpdate only while something moves, off when all are still, calm or released", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 5)
	local function running() return GL.driver and GL.driver:GetScript("OnUpdate") ~= nil end
	ok(not running(), "nothing lit: no driver script")
	light(obs, names[1], 6)
	P.GlowSweep()
	ok(running(), "a moving holder: the driver runs")
	for _, hh in pairs(GL.byUnit) do eq(hh:GetScript("OnUpdate"), nil, "the holder has no OnUpdate of its own") end
	eq(GL.driver:IsMouseEnabled(), false, "the driver takes no mouse")
	-- the driver steps at most GL.FPS times a second
	local steps, real = 0, GL.step
	GL.step = function(t) steps = steps + 1 return real(t) end -- stub: counts the steps; the real one runs
	w:advance(2)
	GL.step = real
	ok(steps > 0 and steps <= GL.FPS * 2 + 2, "at most FPS steps a second (" .. steps .. " in 2 s)")
	-- released: it goes to sleep on its next step
	light(obs, names[1], 0)
	P.GlowSweep()
	w:advance(0.3)
	ok(not running(), "everything released: no OnUpdate")
	eq(next(GL.active), nil, "nothing active")
	-- five lit, three moving, two still: the driver runs; then calm: nothing moves, no OnUpdate
	for i = 1, 5 do light(obs, names[i], 6) end
	P.GlowSweep()
	eq(moving(GL), W.GLOW.MAX_MOVING, "three move")
	ok(running(), "the driver runs")
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	w:advance(0.3)
	eq(moving(GL), 0, "calm: none moves")
	ok(not running(), "calm: the driver is off")
	-- a one-shot on a still holder wakes it, and it sleeps again when the shot is done
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	GL.play(h, "star", "lightup", 0, 1)
	ok(running(), "a one-shot wakes the driver")
	ok(h.busyStar[1], "star 1 is in its sheet")
	w:advance(1.2)
	ok(not running(), "the shot is done: asleep again")
	ok(not h.busyStar[1] and #h.shot == 0, "nothing left of the shot")
	-- motion back on: it wakes
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	P.GlowSweep()
	ok(running(), "Reduce motion off: the driver runs again")
	P.GlowReleaseAll()
	w:advance(0.3)
	ok(not running(), "released all: off")
	noErrors(w)
	T.clean(w)
end)

test("glow up: a release in the middle of a burst, then the holder for another driver: nothing of the burst is left", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 2)
	light(obs, names[1], 6)
	P.GlowSweep()
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
	light(obs, names[1], 10)
	P.GlowSweep()
	ok(h.burstAt and h.burstCalm == false, "SUPERNOVA: a burst")
	light(obs, names[1], 0) -- (the driver is gone from the list too, or the sweep would light the plate again)
	w:advance(0.35) -- (in the middle of it)
	ok(h.pop:IsPlaying() or h.bloom:IsPlaying(), "the burst is playing")
	ok(#h.shot > 0 and #h.ins > 0, "shots and fade-ins in flight")
	-- the plate goes away mid-burst
	P.GlowDrop("nameplate" .. obs:plateIndexOf(names[1]))
	eq(P.GlowCount(), 0, "released")
	ok(not h:IsShown() and not h.back:IsShown(), "hidden")
	for i, g in ipairs(h.groups) do ok(not g:IsPlaying(), "group " .. i .. " stopped") end
	for i, g in ipairs(h.burstGroups) do ok(not g:IsPlaying(), "burst group " .. i .. " stopped") end
	eq(#h.shot, 0, "no one-shot")
	eq(#h.ins, 0, "no fade-in")
	eq(next(h.busyStar), nil, "no star busy")
	ok(not h.burstTex:IsShown(), "the burst sheet hidden")
	eq(GL.active[h], nil, "not active")
	local fi = h.snova.fi
	GL.step(obs.env.GetTime() + 0.5)
	eq(h.snova.fi, fi, "the released SUPERNOVA sheet no longer steps")
	eq(h:GetNumPoints(), 0, "no points left on the holder")
	for _, p in ipairs({ h.aura, h.sparks, h.rays, h.snova }) do eq(p:GetAlpha(), p.base, "a part left half-faded in is whole again") end
	-- the same holder for another driver (the pool hands it out)
	local h2 = litHolder(obs, names[2], 3)
	eq(h2, h, "the pooled holder is reused")
	ok(not h2.pop:IsPlaying() and not h2.bloom:IsPlaying(), "no burst plays on the new driver")
	eq(#h2.shot, 0, "no shot")
	eq(#h2.ins, 0, "no fade-in")
	ok(not h2.burstTex:IsShown(), "no burst sheet")
	eq(h2.tier, 2, "its own tier")
	eq(shownStars(h2), W.GLOW.STARS, "five stars")
	ok(not shown(h2.aura) and not shown(h2.rays) and not shown(h2.snova), "no part of the old tier")
	w:advance(1.5)
	eq(#h2.shot, 0, "still no shot after a second")
	for i = 1, W.GLOW.STARS do eq(h2.stars[i]:GetAlpha() > 0.7, true, "star " .. i .. " is back at its alpha") end
	noErrors(w)
	T.clean(w)
end)

test("glow up: calm: five stars in a row, no OnUpdate, a tier-up is the fade only", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 3)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	for i = 1, 3 do light(obs, names[i], BARS_OF_TIER[i + 1]) end
	P.GlowSweep()
	eq(P.GlowCount(), 3, "three lit")
	w:advance(1)
	eq(moving(GL), 0, "no mover")
	ok(not (GL.driver and GL.driver:GetScript("OnUpdate")), "no OnUpdate")
	for i = 1, 3 do
		local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[i])]
		eq(h.posed, "row", "a row")
		eq(shownStars(h), W.GLOW.STARS, "five stars")
		local S = h.star
		local sumX = 0
		for k = 1, W.GLOW.STARS do
			local _, rel, _, x, y = h.stars[k]:GetPoint(1)
			eq(rel, h, "star " .. k .. " is anchored to the holder")
			eq(y, 0, "star " .. k .. " is on the row's line")
			eq(x, (k - 3) * (S + GL.STAR_GAP), "star " .. k .. " is in its place in the row")
			eq(h.stars[k]:GetWidth(), S, "star " .. k .. " is the still size")
			sumX = sumX + x
		end
		eq(sumX, 0, "the row is centred")
		ok(h.pop == nil or (not h.pop:IsPlaying() and not h.bloom:IsPlaying()), "nothing plays")
	end
	-- a tier-up under calm: the fade only
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])] -- (tier 2 -> 3)
	light(obs, names[1], 6)
	P.GlowSweep()
	eq(h.tier, 3, "BLAZING")
	eq(h.burstCalm, true, "the calm tier-up")
	ok(h.calmIn.aura and h.calmIn.aura:IsPlaying() and h.calmIn.embers and h.calmIn.embers:IsPlaying(), "the calm fade plays on BLAZING's new aura and embers")
	ok(not (h.calmIn.beam and h.calmIn.beam:IsPlaying()), "the beam stays from GLOWING: no fade")
	ok(not h.calmStars:IsPlaying(), "the stars stay: no fade")
	ok(not h.pop:IsPlaying() and not h.bloom:IsPlaying(), "no pop, no bloom")
	eq(#h.shot, 0, "no star sheet shot, no burst sheet")
	ok(not (GL.driver and GL.driver:GetScript("OnUpdate")), "still no OnUpdate")
	eq(h.posed, "row", "still a row")
	w:advance(GL.CALM + 0.05)
	for _, g in ipairs(h.burstGroups) do ok(not g:IsPlaying(), "the fade is done") end
	-- effects off the "full" mode is calm too
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	P.GlowSweep()
	ok(moving(GL) > 0, "motion back on: movers again")
	noErrors(w)
	T.clean(w)
end)

test("glow up: the five-star sign and badges: FX.GlowSign / FX.GlowBadge use W.GLOW.TEX and a cell of the 256 x 64 atlas", function()
	local w = T.newWorld()
	local obs, W = observer(w)
	local FX = W.FX
	local S = T.S or T.H.S
	local function inside(l, r, t, b, what)
		ok(l and r and t and b, what .. ": four texcoords")
		ok(l >= 0 and r <= 1 and t >= 0 and b <= 1 and l < r and t < b, what .. ": inside 0..1 (" .. table.concat({ l, r, t, b }, " ") .. ")")
	end
	local tex = obs.env.UIParent:CreateTexture()
	for _, state in ipairs({ "off", "lit", "baller" }) do
		eq(FX.GlowSign(tex, state), true, "sign " .. state)
		eq(S[tex].texture, W.GLOW.TEX, "sign " .. state .. ": the screens' atlas")
		local l, r, t, b = tex:GetTexCoord()
		inside(l, r, t, b, "sign " .. state)
		eq(t, 0, "sign " .. state .. ": the first row")
		eq(b, 0.5, "sign " .. state .. ": 32 of 64 px high")
		eq(r - l, 0.25, "sign " .. state .. ": 64 of 256 px wide")
	end
	for tier = 1, 4 do
		eq(FX.GlowBadge(tex, tier), true, "badge " .. tier)
		eq(S[tex].texture, W.GLOW.TEX, "badge " .. tier .. ": the screens' atlas")
		local l, r, t, b = tex:GetTexCoord()
		inside(l, r, t, b, "badge " .. tier)
		eq(t, 0.5, "badge " .. tier .. ": the second row")
		eq(b, 1, "badge " .. tier .. ": to the bottom")
		eq(r - l, 0.125, "badge " .. tier .. ": 32 of 256 px wide")
		eq(l, (tier - 1) * 0.125, "badge " .. tier .. ": its column")
	end
	-- the coords themselves
	for name in pairs(FX.GLOW_CELLS) do
		local l, r, t, b = FX.GlowCoords(name)
		inside(l, r, t, b, "cell " .. name)
	end
	ok(FX.GLOW_CELLS.chevron, "the chevron (the pay card's up arrow) is in the atlas")
	eq(FX.GLOW_CELLS.chevron and (FX.GLOW_CELLS.chevron[1] .. " " .. FX.GLOW_CELLS.chevron[2] .. " " .. FX.GLOW_CELLS.chevron[3] .. " " .. FX.GLOW_CELLS.chevron[4]), "192 0 32 16", "its cell")
	eq(FX.GlowCoords("roof_lit"), nil, "no roof cell")
	-- the real widgets use them
	local UI = W.UI
	local f = UI.GlowSignFrame(obs.env.UIParent)
	ok(f and f.Paint, "the sign frame")
	f:Paint("lit", false)
	eq(S[f.sign].texture, W.GLOW.TEX, "the pay card's sign is drawn from the screens' atlas")
	local sl, sr, st, sb = f.sign:GetTexCoord()
	inside(sl, sr, st, sb, "the pay card's lit sign")
	local badge = UI.GlowBadgeFrame(obs.env.UIParent, 18)
	ok(badge, "the badge frame")
	noErrors(w)
	T.clean(w)
end)

test("glow up: an old client's beacon (no glow field) shows nothing; the two switches hide a lit driver", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 2, "Oldbot")
	-- a driver on 2.8.x sends 29 fields: no glow at all
	hearD(obs, names[1], nil)
	eq(P.GlowCount(), 0, "an old client's beacon: no holder")
	eq(W.GlowOf(W.Key(names[1])), 0, "no tier")
	eq(next(GL.byUnit), nil, "no holder anywhere")
	eq(GL.driver and GL.driver:GetScript("OnUpdate"), nil, "nothing runs")
	ok(not W.drivers[W.Key(names[1])].glow, "no glow stored for it")
	-- a 2.9.0 driver lit at 6 bars shows five stars...
	hearD(obs, names[2], "6")
	local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[2])]
	ok(h and h:IsShown() and h.back:IsShown(), "a lit driver: a holder")
	eq(h and shownStars(h), W.GLOW.STARS, "with five stars")
	-- ..."Show GLOW UP on other players" off: nothing, and nothing left on screen
	W.db.glowOthers = false
	W.Fire("SETTINGS", "glowOthers")
	eq(P.GlowCount(), 0, "glowOthers off: no holder")
	ok(not h:IsShown() and not h.back:IsShown(), "and the old one is hidden")
	hearD(obs, names[2], "6")
	eq(P.GlowCount(), 0, "a new beacon does not bring it back")
	W.db.glowOthers = true
	W.Fire("SETTINGS", "glowOthers")
	eq(P.GlowCount(), 1, "glowOthers on: back")
	-- ..."Badges over heads" off: nothing
	W.db.plates = false
	W.Fire("SETTINGS", "plates")
	eq(P.GlowCount(), 0, "badges over heads off: no holder")
	hearD(obs, names[2], "X")
	eq(P.GlowCount(), 0, "a new beacon does not bring it back")
	W.db.plates = true
	W.Fire("SETTINGS", "plates")
	hearD(obs, names[2], "X")
	eq(P.GlowCount(), 1, "both on: back, at SUPERNOVA")
	-- your own head: the glowMine switch (DR.GlowTierNow reads 0 when it is off)
	local DR = W.Drive
	local oldSell = DR.Selling
	DR.Selling = function() return true end -- stub: on the road without a whole driver session
	W.db.glowMine = false
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	P.GlowSweep()
	eq(P.GlowSelf(), nil, "Show my GLOW UP off: nothing over your head")
	DR.Selling = oldSell
	noErrors(w)
	T.clean(w)
end)

-- (2.9.0) BLAZING and SUPERNOVA bigger, round the body (the maintainer: "MAKE BLAZING AND SUPER NOVA BIGGER BUT POSITIONED
-- LOWER SO THEY BOTH APPEAR AROUND THE PLAYER"): BLAZING clearly bigger than GLOWING, SUPERNOVA the biggest and at least
-- as wide as the old SUPERNOVA sheet (262); the ground rings stay at the feet. And the five stars never sit on top of
-- each other while they move: each keeps its own place in the row at every tier.
test("glow up: BLAZING and SUPERNOVA bigger round the body; the moving stars never overlap", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	local function widest(h)
		local m = 0
		for _, name in ipairs({ "beam", "aura", "embers", "snova", "vortex", "flares" }) do
			if shown(h[name]) then m = math.max(m, h[name]:GetWidth()) end
		end
		return m
	end
	local wide, feet = {}, {}
	for tier, bars in ipairs(BARS_OF_TIER) do
		local h = litHolder(obs, names[1], bars)
		eq(h.tier, tier, bars .. " bars: tier " .. tier)
		wide[tier] = widest(h)
		feet[tier] = h.plate:GetTop() - h.plate:GetHeight() - GL.BODY_DROP - GL.CHAR_H / 2
		-- the stars while they move: 8 frames over a few seconds, every pair apart
		h.moving = true
		GL.wake(h)
		local t0 = obs.env.GetTime()
		for f = 0, 7 do
			GL.step(t0 + 0.37 * f)
			for i = 1, #h.stars do
				for j = i + 1, #h.stars do
					local a, b = h.stars[i], h.stars[j]
					local apart = a:GetRight() <= b:GetLeft() + 1e-6 or b:GetRight() <= a:GetLeft() + 1e-6
					ok(apart, "tier " .. tier .. " frame " .. f .. ": stars " .. i .. " and " .. j .. " do not overlap ("
						.. a:GetLeft() .. ".." .. a:GetRight() .. " / " .. b:GetLeft() .. ".." .. b:GetRight() .. ")")
				end
				if i > 1 then
					ok(h.stars[i]:GetLeft() > h.stars[i - 1]:GetLeft(), "tier " .. tier .. " frame " .. f .. ": star " .. i .. " right of star " .. (i - 1))
				end
			end
		end
		if tier == 3 then
			ok(h.aura:GetBottom() < feet[3] and h.aura:GetTop() > feet[3], "BLAZING: the aura round the feet")
			ok(h.embers:GetBottom() < feet[3] + GL.CHAR_H / 2 and h.embers:GetTop() > feet[3] + GL.CHAR_H / 2, "BLAZING: the embers round the body")
		elseif tier == 4 then
			ok(h.snova:GetWidth() >= 262, "SUPERNOVA at least as wide as the old sheet: " .. h.snova:GetWidth() .. " >= 262")
			ok(h.vortex:GetBottom() < feet[4] and h.vortex:GetTop() > feet[4], "SUPERNOVA: the vortex round the feet")
			local chest = feet[4] + GL.CHAR_H * GL.PLACE.snova.up
			ok(math.abs(select(1, mid(h.snova)) - chest) < 1, "SUPERNOVA: its sheet on the chest")
		end
		w:advance(1.5)
	end
	ok(wide[3] >= wide[2] * 1.3, "BLAZING clearly bigger than GLOWING (" .. wide[3] .. " against " .. wide[2] .. ")")
	ok(wide[4] > wide[3], "SUPERNOVA the biggest (" .. wide[4] .. " against " .. wide[3] .. ")")
	noErrors(w)
	T.clean(w)
end)

-- (5780) the tier-up's three faults the animated preview showed: a drop-out between the burst and the new tier, the floor
-- parts' rings under the feet, and a calm tier-up that blinked everything out and back

-- a 32-bit TGA (raw or RLE, either origin): width, height and get(x, y) (y from the top) -> r, g, b, a (0..255)
local tgaCache = {}
local function tgaPixels(path)
	if tgaCache[path] then return unpack(tgaCache[path]) end
	local f = io.open(path, "rb")
	if not f then return nil end
	local data = f:read("*a")
	f:close()
	local idLen, kind = data:byte(1), data:byte(3)
	local wd, ht, bpp, desc = data:byte(13) + data:byte(14) * 256, data:byte(15) + data:byte(16) * 256, data:byte(17), data:byte(18)
	if bpp ~= 32 or (kind ~= 2 and kind ~= 10) then return nil end
	local px, n, pos, total = {}, 0, 19 + idLen, wd * ht
	local byte = string.byte
	while n < total do
		if kind == 2 then
			px[n] = pos pos, n = pos + 4, n + 1
		else
			local c = byte(data, pos)
			pos = pos + 1
			local count = c % 128 + 1
			if c >= 128 then
				for _ = 1, count do px[n] = pos n = n + 1 end
				pos = pos + 4
			else
				for _ = 1, count do px[n] = pos pos, n = pos + 4, n + 1 end
			end
		end
	end
	local top = math.floor(desc / 32) % 2 == 1
	local get = function(x, y)
		local p = px[(top and y or (ht - 1 - y)) * wd + x]
		local b, g, r, a = byte(data, p, p + 3)
		return r, g, b, a
	end
	tgaCache[path] = { wd, ht, get }
	return wd, ht, get
end

-- the painted ring's centre in a sheet's frame, as a share of the cell's height from its top: the ellipse's widest row
local function ringRow(GL, name, frame)
	local sh = GL.SHEETS[name]
	local wd, ht, get = tgaPixels("Wuber/Media/fx/glow_up/" .. sh.file .. ".tga")
	if not wd then return nil end
	local cw, ch = wd / sh.cols, ht / sh.rows
	local x0, y0 = (frame % sh.cols) * cw, math.floor(frame / sh.cols) * ch
	local widths, most = {}, 0
	for y = 0, ch - 1 do
		local lo, hi
		for x = 0, cw - 1 do
			local r, g, b, a = get(x0 + x, y0 + y)
			if (r + g + b) / 765 * a / 255 > 0.08 then lo = lo or x hi = x end
		end
		widths[y] = lo and (hi - lo) or 0
		most = math.max(most, widths[y])
	end
	local sum, cnt = 0, 0
	for y = 0, ch - 1 do if widths[y] >= most * 0.97 then sum, cnt = sum + y, cnt + 1 end end
	return (sum / cnt) / ch
end

test("glow up: the floor parts' rings are ON the feet (the beam's foot ring, BLAZING's aura, SUPERNOVA's vortex)", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	-- the RING constants are the art's: the painted ellipse's widest row, on the frame a still shows and on another
	for _, name in ipairs({ "beam", "aura", "vortex" }) do
		local ring = GL.PLACE[name].ring
		ok(ring, name .. " is placed by its ring")
		for _, frame in ipairs({ GL.SHEETS[name].still, 9 }) do
			local row = ringRow(GL, name, frame)
			ok(row, name .. ": the sheet reads")
			if row then ok(math.abs((0.5 + ring) - row) < 0.02, name .. " frame " .. frame .. ": the ring is painted " .. row .. " down the cell, RING says " .. (0.5 + ring)) end
		end
	end
	-- the shockwave's ring is at its cell's middle: on the feet with its own UP
	local srow = ringRow(GL, "shock", GL.SHEETS.shock.still)
	ok(srow and math.abs(srow - 0.5) < 0.04, "the shockwave's ring is painted at its cell's middle (" .. tostring(srow) .. ")")
	-- on a plate at every tier that has them: the ring's centre within a pixel of the feet, the part reaching over them
	for _, bars in ipairs({ 3, 6, 10 }) do
		local h = litHolder(obs, names[1], bars)
		local feet = h.plate:GetTop() - h.plate:GetHeight() - GL.BODY_DROP - GL.CHAR_H / 2
		for _, name in ipairs({ "beam", "aura", "vortex" }) do
			local t = h[name]
			if t and t:IsShown() then
				local ringY = mid(t) - GL.PLACE[name].ring * t:GetHeight()
				ok(math.abs(ringY - feet) < 1, "tier " .. h.tier .. ": the " .. name .. "'s ring centre " .. ringY .. " is on the feet " .. feet)
				ok(t:GetBottom() < feet and t:GetTop() > feet + GL.CHAR_H / 2, "tier " .. h.tier .. ": the " .. name .. " is round the feet and up the body")
			end
		end
		if h.tier >= 3 then
			h.burstAt = nil
			GL.burst(h, false)
			w:advance(0.1)
			local sy = mid(h.shockTex) - (srow - 0.5) * h.shockTex:GetHeight()
			ok(math.abs(sy - feet) < 3, "tier " .. h.tier .. ": the shockwave's ring on the feet (" .. sy .. " / " .. feet .. ")")
		end
		w:advance(1.5)
	end
	noErrors(w)
	T.clean(w)
end)

test("glow up: the tier-up never drops out: the new tier fades in while the burst still burns, three layers at most", function()
	local w = T.newWorld()
	w.frameStep = 1 / 60 -- (the game's frames: the shared driver steps at its own 30 a second, as in the game)
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 3)
	local sheetsEnd = GL.SHEETS.burst.n / GL.SHEETS.burst.fps
	eq(GL.SHEETS.shock.n / GL.SHEETS.shock.fps, sheetsEnd, "the burst and the shockwave end together")
	ok(GL.IN_FIRST >= GL.FLASH_IN + GL.FLASH_OUT, "the first new part only once the core flash is over (three layers)")
	ok(GL.IN_FIRST < sheetsEnd, "the first new part starts while the burst still burns (" .. GL.IN_FIRST .. " < " .. sheetsEnd .. ")")
	ok(GL.IN_AFTER >= sheetsEnd, "the others as the burst's sheets end (three layers)")
	for k, from in ipairs({ { 3, 6 }, { 6, 10 }, { 1, 3 } }) do
		local name = names[k] -- (each rise on its own driver: a row not heard for a while is let go)
		local h = litHolder(obs, name, from[1])
		w:advance(1.5)
		h = litHolder(obs, name, from[1]) -- (heard again: the holder of now)
		eq(h.tier, W.GlowTier(from[1] >= 10 and "X" or tostring(from[1])), "the tier before")
		light(obs, name, from[2])
		P.GlowSweep()
		local label = "tier " .. (h.tier - 1) .. " to " .. h.tier
		ok(h.burstAt and h.burstCalm == false, label .. ": the burst")
		ok(h.burstTex:IsShown() and h.shockTex:IsShown(), label .. ": the burst and the shockwave show at once (no empty first step)")
		local parts = GL.tierParts(h, h.tier)
		local function body()
			local n = 0
			if h.burstTex:IsShown() then n = n + 1 end
			if h.shockTex:IsShown() then n = n + 1 end
			for _, p in ipairs(parts) do if p:IsShown() and p:GetAlpha() > 0.001 then n = n + 1 end end
			return n
		end
		local overlap, lastBurst = false, nil
		local steps = math.ceil((GL.BURST_DONE + 0.1) / 0.05)
		for i = 0, steps do
			ok(GL.layers(h) <= W.GLOW.MAX_LAYERS, label .. " t+" .. (i * 0.05) .. ": at most three layers (" .. GL.layers(h) .. ")")
			ok(body() >= 1, label .. " t+" .. (i * 0.05) .. ": something round the body (never an empty moment)")
			if h.burstTex:IsShown() then
				lastBurst = i
				if parts[1]:GetAlpha() > 0.001 then overlap = true end
			end
			w:advance(0.05)
		end
		ok(lastBurst and lastBurst * 0.05 >= GL.IN_FIRST, label .. ": the burst still shows after the first part began")
		ok(overlap, label .. ": the new tier's first part fades in under the burst's last frames")
		for _, p in ipairs(parts) do -- (the halo then pulses gently: 0.7 to 1 x its own alpha)
			ok(p:GetAlpha() >= p.base * 0.7 - 1e-6 and p:GetAlpha() <= p.base + 1e-6, label .. ": every new part at its full alpha (" .. p:GetAlpha() .. " / " .. p.base .. ")")
		end
		w:advance(1.5)
	end
	noErrors(w)
	T.clean(w)
end)

test("glow up: a calm tier-up keeps the stars and what stays; only the new parts fade in", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 2)
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	-- LIT -> GLOWING: the halo stays, only the beam fades in
	local h = litHolder(obs, names[1], 1)
	w:advance(1)
	ok(h.halo:IsShown(), "LIT: the halo")
	light(obs, names[1], 3)
	P.GlowSweep()
	eq(h.tier, 2, "GLOWING")
	eq(h.burstCalm, true, "the calm tier-up")
	ok(h.calmIn.beam and h.calmIn.beam:IsPlaying(), "the new beam fades in")
	eq(h.calmIn.beam:GetDuration(), GL.CALM, "over 0.6 s")
	ok(not (h.calmIn.halo and h.calmIn.halo:IsPlaying()), "the halo stays: no fade")
	ok(not h.calmStars:IsPlaying(), "the stars stay: no fade")
	local function noFrameFade(f, what)
		for _, g in ipairs({ f:GetAnimationGroups() }) do
			local alpha = false
			for _, a in ipairs({ g:GetAnimations() }) do if a.SetFromAlpha then alpha = true end end
			ok(not (alpha and g:IsPlaying()), what .. ": no fade plays on it")
		end
		eq(f:GetAlpha(), 1, what .. " at full alpha")
	end
	noFrameFade(h, "the stars' frame")
	noFrameFade(h.back, "the backdrop")
	eq(h.halo:GetAlpha(), h.halo.base, "the halo at its own alpha all along")
	eq(shownStars(h), W.GLOW.STARS, "five stars all along")
	eq(GL.layers(h), 2, "halo and beam")
	ok(not (GL.driver and GL.driver:GetScript("OnUpdate")), "no OnUpdate")
	w:advance(GL.CALM + 0.05)
	for _, g in ipairs(h.burstGroups) do ok(not g:IsPlaying(), "the fade is done") end
	eq(h.beam:GetAlpha(), h.beam.base, "the beam at its own alpha")
	-- GLOWING -> BLAZING: the beam stays, the aura and the embers fade in
	light(obs, names[1], 6)
	P.GlowSweep()
	ok(h.calmIn.aura:IsPlaying() and h.calmIn.embers:IsPlaying(), "BLAZING's aura and embers fade in")
	ok(not h.calmIn.beam:IsPlaying(), "the beam stays")
	ok(not h.calmStars:IsPlaying(), "the stars stay")
	w:advance(GL.CALM + 0.05)
	-- a head that just lit (0 to LIT): its stars are new, so they fade in with the halo
	local key = light(obs, names[2], 1)
	W.drivers[key].glowRoseAt = W.Now()
	P.GlowSweep()
	local h2 = GL.byUnit["nameplate" .. obs:plateIndexOf(names[2])]
	ok(h2 and h2.burstCalm == true, "0 to LIT: the calm tier-up")
	ok(h2.calmStars:IsPlaying(), "new stars: they fade in")
	ok(h2.calmIn.halo and h2.calmIn.halo:IsPlaying(), "the new halo fades in")
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	noErrors(w)
	T.clean(w)
end)

-- (5787) a pooled holder reused for a 0 -> tier rise: the parts its last driver showed must fade in too (calm), or come
-- in with the burst (normal motion); none may snap in at full alpha while the stars fade. And your own head the same
-- after it was hidden and shown again.
test("glow up: a reused holder (plate pool or your own head) fades in every part of a 0 -> tier rise, calm and normal", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 4)
	for _, calm in ipairs({ true, false }) do
		W.db.reduceMotion = calm
		W.Fire("SETTINGS", "reduceMotion")
		local mode = calm and "calm" or "normal"
		local a, b = calm and names[1] or names[3], calm and names[2] or names[4]
		-- the first driver at GLOWING (halo and beam shown), then the plate goes and the holder is pooled
		local h = litHolder(obs, a, 3)
		ok(h and shown(h.halo) and shown(h.beam), mode .. ": GLOWING shows the halo and the beam")
		w:advance(1)
		light(obs, a, 0)
		P.GlowDrop("nameplate" .. obs:plateIndexOf(a))
		P.GlowSweep()
		eq(P.GlowCount(), 0, mode .. ": released")
		-- another driver rises 0 -> GLOWING: the pool hands out the same holder
		local key = light(obs, b, 3)
		W.drivers[key].glowRoseAt = W.Now()
		P.GlowSweep()
		local h2 = GL.byUnit["nameplate" .. obs:plateIndexOf(b)]
		eq(h2, h, mode .. ": the pooled holder is reused")
		eq(h2.tier, 2, mode .. ": GLOWING")
		if calm then
			eq(h2.burstCalm, true, "calm: the calm tier-up")
			ok(h2.calmStars:IsPlaying(), "calm: the new stars fade in")
			for _, name in ipairs({ "halo", "beam" }) do
				ok(h2.calmIn[name] and h2.calmIn[name]:IsPlaying(), "calm: the reused holder's " .. name .. " fades in with the stars (no snap)")
			end
		else
			eq(h2.burstCalm, false, "normal: the burst")
			local inn = {}
			for _, e in ipairs(h2.ins) do inn[e.t] = true end
			for _, name in ipairs({ "halo", "beam" }) do
				ok(inn[h2[name]], "normal: the reused holder's " .. name .. " comes in after the burst")
				ok(h2[name]:GetAlpha() < 0.001, "normal: the reused holder's " .. name .. " starts see-through (no snap)")
			end
		end
		w:advance(GL.BURST_DONE + 0.5)
		for _, name in ipairs({ "halo", "beam" }) do
			ok(h2[name]:GetAlpha() >= h2[name].base * 0.7 - 1e-6, mode .. ": " .. name .. " at its alpha after the rise")
		end
		light(obs, b, 0)
		P.GlowDrop("nameplate" .. obs:plateIndexOf(b))
		P.GlowSweep()
	end
	-- your own head: shown at GLOWING, hidden (off the road), then 0 -> GLOWING again under calm
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	local DR = W.Drive
	local tier, selling = 2, true
	local oldNow, oldSell = DR.GlowTierNow, DR.Selling
	DR.GlowTierNow = function() return tier, 3 end
	DR.Selling = function() return selling end
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	local s = P.GlowSelf()
	ok(s and shown(s.halo) and shown(s.beam), "yours: GLOWING")
	w:advance(1)
	selling = false
	P.GlowSweep()
	eq(P.GlowSelf(), nil, "yours: hidden off the road")
	selling = true
	W.Fire("DRIVE_GLOW", 2, 1, "tip")
	s = P.GlowSelf()
	ok(s and s.burstCalm == true, "yours: the calm tier-up")
	ok(s.calmStars:IsPlaying(), "yours: the stars fade in")
	for _, name in ipairs({ "halo", "beam" }) do
		ok(s.calmIn[name] and s.calmIn[name]:IsPlaying(), "yours: the " .. name .. " fades in with the stars (no snap)")
	end
	DR.GlowTierNow, DR.Selling = oldNow, oldSell
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")
	noErrors(w)
	T.clean(w)
end)

test("glow up: real driver close hides own glow, ticker and OnUpdate immediately; reopen restores same tier with no burst, moment or bell", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W, DR, P, GL = d.W, d.W.Drive, d.W.Plates, d.W.Plates.GLOW
	local M = W.Mod("FX.Moments")
	W.db.sound = true
	DR.SetPrice(10000)
	T.goOnline(d)
	w:advance(30)
	W.Char().glow = { bars = 6, road = 0, seen = d.env.time(), top = 3, novas = 0 }
	P.GlowSweep()
	local h = P.GlowSelf()
	ok(h and h:IsShown() and h.back:IsShown(), "open: own glow and backdrop shown")
	eq(h.tier, 3, "open: BLAZING")
	ok(GL.selfTicker ~= nil, "open: selfTicker running")
	ok(GL.driver and GL.driver:GetScript("OnUpdate") ~= nil, "open: shared OnUpdate running")
	local soundsBefore = #d.sounds
	local seen = { prints = 0, toasts = 0, sounds = 0, rings = 0 }
	local oldPrint, oldToast, oldSound, oldRing = W.Print, W.UI.Toast, W.Sound, DR.Ring
	W.Print = function() seen.prints = seen.prints + 1 end
	W.UI.Toast = function() seen.toasts = seen.toasts + 1 end
	W.Sound = function(...) seen.sounds = seen.sounds + 1 return oldSound(...) end
	DR.Ring = function() seen.rings = seen.rings + 1 end
	-- close: immediate, no waiting for 0.05 s DRIVE or 2 s sweep
	ok(DR.SetOpen(false), "close driver")
	eq(P.GlowSelf(), nil, "closed: P.GlowSelf nil immediately")
	ok(not GL.self:IsShown() and not GL.self.back:IsShown(), "closed: holder and backdrop hidden immediately")
	eq(GL.selfTicker, nil, "closed: selfTicker cancelled immediately")
	eq(GL.driver and GL.driver:GetScript("OnUpdate"), nil, "closed: shared OnUpdate stopped immediately")
	eq(DR.GlowTierNow(), 0, "closed: DR.GlowTierNow 0")
	eq((W.GlowOf(W.myKey)), 0, "closed: W.GlowOf(myKey) 0")
	eq(W.Char().glow.bars, 6, "closed: saved bars unchanged")
	eq(M.GlowRun(), nil, "closed: no moment")
	eq(seen.prints + seen.toasts + seen.sounds + seen.rings, 0, "closed: no print, toast, sound or ring")
	eq(#d.sounds, soundsBefore, "closed: no sound played")
	-- reopen: same tier immediately, no burst/moment/bell
	ok(DR.SetOpen(true), "reopen driver")
	h = P.GlowSelf()
	ok(h and h:IsShown() and h.back:IsShown(), "reopened: own glow back immediately")
	eq(h.tier, 3, "reopened: same tier (BLAZING)")
	ok(GL.selfTicker ~= nil, "reopened: selfTicker back")
	eq(h.burstAt, nil, "reopened: no burstAt")
	eq(#h.shot, 0, "reopened: no burst shots")
	ok(not (h.pop and h.pop:IsPlaying()), "reopened: no pop")
	ok(not (h.bloom and h.bloom:IsPlaying()), "reopened: no bloom")
	ok(not (h.calmStars and h.calmStars:IsPlaying()), "reopened: no calm fade")
	eq(M.GlowRun(), nil, "reopened: no moment run")
	eq(M.GlowPending(), nil, "reopened: no moment pending")
	eq(seen.prints + seen.toasts + seen.sounds + seen.rings, 0, "reopened: no print, toast, sound or ring")
	eq(#d.sounds, soundsBefore, "reopened: no fanfare sound played")
	W.Print, W.UI.Toast, W.Sound, DR.Ring = oldPrint, oldToast, oldSound, oldRing
	noErrors(w)
	T.clean(w)
end)

test("glow up: other driver stops glowing on unlist (X) and beacon timeout, even with an active RIDE_GLOW forecast", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 2, "Closebot")
	local k1, k2 = W.Key(names[1]), W.Key(names[2])
	local u1, u2 = "nameplate" .. obs:plateIndexOf(names[1]), "nameplate" .. obs:plateIndexOf(names[2])
	-- (1) X unlist while a RIDE_GLOW forecast is active
	hearD(obs, names[1], "2")
	eq((W.GlowOf(k1)), 1, "bot 1 lit")
	ok(P.GlowHolder(u1) ~= nil, "bot 1 holder shown")
	W.Fire("RIDE_GLOW", { id = "rg1", driver = names[1], driverKey = k1, glow = { tier = 2, up = true } })
	ok(GL.forecast[k1] ~= nil, "bot 1 forecast active")
	eq(P.GlowHolder(u1).tier, 2, "bot 1 forecast raised holder to GLOWING")
	obs:fire("CHAT_MSG_ADDON", W.PREFIX, "X~" .. tostring(W.PROTO), "CHANNEL", names[1], "", 0, W.ChannelIndex(), W.CHANNEL)
	eq(W.drivers[k1], nil, "X unlisted bot 1")
	eq((W.GlowOf(k1)), 0, "X: W.GlowOf 0")
	eq(GL.forecast[k1], nil, "X: forecast cleared")
	eq(P.GlowHolder(u1), nil, "X: holder dropped immediately")
	-- RIDE_GLOW for an unlisted driver must not create a forecast
	W.Fire("RIDE_GLOW", { id = "rg1b", driver = names[1], driverKey = k1, glow = { tier = 3, up = true } })
	eq(GL.forecast[k1], nil, "no forecast for an unlisted driver")
	eq(GL.tierOf(k1), 0, "tierOf 0 for an unlisted driver")
	-- (2) beacon timeout while a RIDE_GLOW forecast is active
	hearD(obs, names[2], "2")
	W.Fire("RIDE_GLOW", { id = "rg2", driver = names[2], driverKey = k2, glow = { tier = 2, up = true } })
	ok(GL.forecast[k2] ~= nil and P.GlowHolder(u2) ~= nil, "bot 2 lit with forecast")
	W.drivers[k2].heard = W.Now() - (W.Mod("Net.Base").NETK.DRIVER_TTL + 5)
	W.drivers[k2].whisperAt = nil
	ok(W.ExpireDrivers(), "bot 2 expired")
	eq(W.drivers[k2], nil, "timeout removed bot 2")
	eq((W.GlowOf(k2)), 0, "timeout: W.GlowOf 0")
	eq(GL.forecast[k2], nil, "timeout: forecast cleared")
	eq(P.GlowHolder(u2), nil, "timeout: holder dropped")
	eq(P.GlowCount(), 0, "no glow holders left")
	noErrors(w)
	T.clean(w)
end)
