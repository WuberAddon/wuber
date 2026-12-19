-- 2.9.0 GLOW UP over heads and the moment (brief BRIEF-TIP-GLOW.md sections 6, 7 "The moment", 8 "tests/fx"), as the
-- maintainer redesigned it on 19 Dec 2026: FIVE gold stars at every tier (never fewer, never counting bars), no roof light,
-- the painted sheets in W.GLOW.ART and the screens' 256 x 64 atlas W.GLOW.TEX. Here: the atlas and its cells, the pooled
-- holders (one per lit plate, eight at most, three moving at most), where they never show, the stack (glow above shades
-- above mark, small stars with both, the backdrop under every mark, the shades' sparkle resting at tier 3-4), the parts
-- of each tier, the readable rule (stars never leave the holder, nothing of the head parts under the plate's top + GL.GAP,
-- the BLAZING and SUPERNOVA parts bigger and centred on the body under the plate, whole, behind the name),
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
	ok(not h.calmIn[1]:IsPlaying() and not h.calmIn[2]:IsPlaying(), "not the calm fade")
	local starShots, burstShot = 0, false
	for _, s in ipairs(h.shot) do
		if s.kind == "star" then starShots = starShots + 1 end
		if s.kind == "tex" and s.what == h.burstTex then burstShot = true end
	end
	eq(starShots, W.GLOW.STARS, "the five stars light up one after another")
	ok(burstShot, "the burst sheet plays")
	for i = 1, W.GLOW.STARS do ok(h.busyStar[i], "star " .. i .. " is in its light-up") end
	eq(#h.ins, 2, "the new tier's two parts (aura, sparks) fade in")
	ok(GL.driver and GL.driver:GetScript("OnUpdate"), "the one shared driver runs it")
	-- the white pop is for BALLER only
	local r, g, b = h.popF.tex:GetVertexColor()
	ok(g < 0.9 and b < 0.5, "a gold pop for a bystander (" .. tostring(r) .. " " .. tostring(g) .. " " .. tostring(b) .. ")")
	w:advance(GL.BURST_DONE + 0.1)
	for _, g2 in ipairs(h.burstGroups) do
		if g2 ~= h.calmIn[1] and g2 ~= h.calmIn[2] then ok(not g2:IsPlaying(), "a burst group is done by BURST_DONE") end
	end
	eq(#h.shot, 0, "no one-shot left")
	eq(#h.ins, 0, "no fade-in left")
	ok(not h.burstTex:IsShown(), "the burst sheet is hidden again")
	for _, g2 in ipairs(h.burstGroups) do ok(g2:GetDuration() <= GL.BURST_DONE + 1e-6, "a burst group lasts at most BURST_DONE") end
	eq(GL.BURST_DONE, 1.0, "BURST_DONE is a second")
	ok(h.aura:GetAlpha() == h.aura.base and h.sparks:GetAlpha() == h.sparks.base, "the new parts arrived at their full alpha")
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
	ok(h.calmIn[1]:IsPlaying() and h.calmIn[2]:IsPlaying(), "both frames fade in")
	ok(not h.pop:IsPlaying() and not h.bloom:IsPlaying(), "no pop, no bloom")
	eq(h.calmIn[1]:GetDuration(), GL.CALM, "0.6 s")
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
	eq(#h.ins, 1, "one new part: the beam")
	ok(h.ins[1] and h.ins[1].t == h.beam, "the beam fades in")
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

test("glow up: the parts of each tier: beam from 2, aura and sparks from 3, the SUPERNOVA sheet and rays at 4, the nova stars at 4, tinted per tier", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local S = T.S or T.H.S
	local names = bots(w, obs, 1)
	local function check(tier, label, bars)
		w:advance(1.2) -- (a tier-up's burst lights the stars with its own sheet for a second)
		litHolder(obs, names[1], bars) -- (heard again: a row not heard for a while is let go)
		local h = GL.byUnit["nameplate" .. obs:plateIndexOf(names[1])]
		eq(h.tier, tier, label .. ": tier")
		ok(shown(h.glow), label .. ": the soft glow always shows")
		eq(shown(h.beam), tier >= 2, label .. ": beam")
		eq(shown(h.aura), tier >= 3, label .. ": aura")
		eq(shown(h.sparks), tier >= 3, label .. ": sparks")
		eq(shown(h.rays), tier >= 4, label .. ": rays")
		eq(shown(h.snova), tier >= 4, label .. ": the SUPERNOVA sheet")
		if h.beam then
			local r, g, b = h.beam:GetVertexColor()
			local col = tier >= 4 and GL.NOVA or GL.GOLD
			ok(math.abs(r - col[1]) < 1e-6 and math.abs(g - col[2]) < 1e-6 and math.abs(b - col[3]) < 1e-6,
				label .. ": the white beam is tinted " .. (tier >= 4 and "white-gold" or "gold") .. " (" .. r .. " " .. g .. " " .. b .. ")")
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
	eq(S[h.beam].texture, W.GLOW.ART .. "beam_v3", "the beam's painted sheet")
	eq(S[h.snova].texture, W.GLOW.ART .. "supernova_body_v3", "the SUPERNOVA sheet")
	eq(S[h.aura].texture, W.GLOW.ART .. "aura_body_v3", "the aura's sheet")
	eq(S[h.rays].texture, W.GLOW.ART .. "starburst", "the picked starburst under it")
	eq(h.lights, nil, "no separate searchlights (one flipbook)")
	eq(h.ring, nil, "no spark rings")
	eq(h.wave, nil, "no shockwave texture")
	local r, g, b = h.aura:GetVertexColor()
	ok(math.abs(r - GL.AMBER[1]) < 1e-6 and math.abs(g - GL.AMBER[2]) < 1e-6 and math.abs(b - GL.AMBER[3]) < 1e-6, "the white aura is tinted amber")
	r, g, b = h.snova:GetVertexColor()
	ok(math.abs(r - GL.GOLD[1]) < 1e-6 and math.abs(g - GL.GOLD[2]) < 1e-6 and math.abs(b - GL.GOLD[3]) < 1e-6, "the SUPERNOVA sheet is tinted gold")
	local loops = 0
	for _, g in ipairs(h.groups) do if g.tier == 4 then loops = loops + 1 end end
	eq(loops, 1, "SUPERNOVA turns one texture only (the starburst); the rest is the flipbook")
	-- a fall takes the parts away again
	litHolder(obs, names[1], 6) check(3, "back to BLAZING", 6)
	litHolder(obs, names[1], 1) check(1, "back to LIT", 1)
	-- SUPERNOVA moves by its flipbook: its frames change with time, and no one-shot recurs (no gold glint on nova stars)
	h = litHolder(obs, names[1], 10)
	w:advance(1.2) -- (the tier-up's own burst is over)
	h = litHolder(obs, names[1], 10)
	ok(h.moving, "it moves")
	local t0 = obs.env.GetTime()
	GL.step(t0 + 0.1)
	local f1 = h.snova.fi
	GL.step(t0 + 0.1 + 1 / GL.SHEETS.snova.fps)
	ok(h.snova.fi ~= f1, "the SUPERNOVA sheet steps its frames (" .. tostring(f1) .. " -> " .. tostring(h.snova.fi) .. ")")
	GL.step(t0 + GL.GLINT_MAX + 5)
	eq(#h.shot, 0, "no recurring one-shot under SUPERNOVA")
	-- GLOWING: the rare glint still comes
	h = litHolder(obs, names[1], 3)
	w:advance(1.2)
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
-- the BLAZING and SUPERNOVA parts (around the body) and their first sizes (before the maintainer's 19 Dec "bigger")
local BODY = { aura = 96, sparks = 72, rays = 110, snova = 150 }

test("glow up: readable: the stars never leave the holder, the head parts never reach under the plate's top + GAP, at every step", function()
	local w = T.newWorld()
	local obs, W, P, GL = observer(w)
	local names = bots(w, obs, 1)
	for _, bars in ipairs({ 3, 6, 10 }) do
		local h = litHolder(obs, names[1], bars)
		ok(h.coreY, "tier " .. h.tier .. ": a plate holder knows its height over the plate")
		-- a burst puts the burst sheet (at the chest) and the shine (over the head) on the stage too
		h.burstAt = nil
		GL.burst(h, false)
		ok(h.burstTex:GetNumPoints() >= 1, "tier " .. h.tier .. ": the burst sheet has its place on the very first burst")
		ok(h.popF:GetNumPoints() >= 1, "tier " .. h.tier .. ": the shine has its place on the very first burst")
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
			for _, name in ipairs({ "glow", "beam", "popF" }) do
				local t = h[name]
				if t and (t:IsShown() or name == "popF") then
					seen = seen + 1
					ok(over(t, h.plate) >= GL.GAP - 1e-6, "tier " .. h.tier .. " t+" .. dt .. ": " .. name .. " bottom " .. over(t, h.plate) .. " over the plate's top >= " .. GL.GAP)
				end
			end
			for name in pairs(BODY) do
				if h[name] and h[name]:IsShown() then seen = seen + 1 end
			end
			if h.burstTex:IsShown() then
				seen = seen + 1
				ok(h.burstTex.frac == nil or h.burstTex.frac == 1, "tier " .. h.tier .. " t+" .. dt .. ": the burst is whole (at the chest, never cut)")
			end
		end
		ok(seen >= 10, "tier " .. h.tier .. ": the parts were looked at")
		w:advance(1.2)
	end
	-- BLAZING and SUPERNOVA: around the body, not on the head (the maintainer, 19 Dec 2026: "bigger but positioned
	-- lower"): every part 1.6x-2x its first size, whole, on the body (the plate's height plus BODY_DROP under the
	-- plate's top: the SUPERNOVA core there; the aura's ground ring FEET lower, at the feet), under the stars, and drawn
	-- behind the plate and its name
	local h = litHolder(obs, names[1], 10)
	local plateTop, plateH = h.plate:GetTop(), h.plate:GetHeight()
	ok(plateH and plateH > 0, "the plate has a height")
	local body = plateTop - plateH - GL.BODY_DROP
	local starsY = mid(h)
	for name, first in pairs(BODY) do
		local t = h[name]
		ok(t and t:IsShown(), "SUPERNOVA shows " .. name)
		local wd = t:GetWidth()
		ok(wd >= 1.6 * first - 1e-6 and wd <= 2 * first + 1e-6, name .. " is 1.6x-2x its first size (" .. wd .. " vs " .. first .. ")")
		ok(t.frac == nil or t.frac == 1, name .. " is whole (never cut at the plate)")
		local y, x = mid(t)
		local want = body + (name == "snova" and GL.NOVA_BODY * GL.NOVA_CORE or name == "sparks" and GL.SPARKS * 0.2
			or name == "aura" and GL.AURA * GL.AURA_RING - GL.FEET or 0)
		ok(math.abs(y - want) < 1e-6, name .. " sits on the body: middle " .. y .. ", want " .. want)
		ok(math.abs(x - select(2, mid(h.plate))) < 1e-6, name .. " is centred under the plate")
		if name ~= "sparks" then
			ok(y < plateTop and y < starsY, name .. "'s middle is under the plate's top and the stars")
		end
	end
	ok(math.abs(select(1, mid(h)) - starsY) < 1e-6 and h:GetBottom() >= plateTop - 1e-6, "the five stars stay over the head")
	-- the aura's ground ring at the feet (under the SUPERNOVA core), the tier-up burst at the chest
	local ring = mid(h.aura) - GL.AURA * GL.AURA_RING
	ok(math.abs(ring - (body - GL.FEET)) < 1e-6, "the aura's ground ring is at the feet (" .. ring .. ")")
	ok(ring < mid(h.snova) - GL.NOVA_BODY * GL.NOVA_CORE, "the feet are under the SUPERNOVA core")
	h.burstAt = nil
	GL.burst(h, false)
	ok(math.abs(mid(h.burstTex) - body) < 1e-6, "the tier-up burst is at the chest")
	ok(h.burstTex:GetWidth() >= 1.6 * 120 - 1e-6 and h.burstTex:GetWidth() <= 2 * 120 + 1e-6, "the burst is 1.6x-2x its first size")
	local br, bg, bb = h.burstTex:GetVertexColor()
	ok(math.abs(br - GL.GOLD[1]) < 1e-6 and math.abs(bg - GL.GOLD[2]) < 1e-6 and math.abs(bb - GL.GOLD[3]) < 1e-6, "a bystander's burst is gold")
	w:advance(1.2)
	local lv, plv = h.back:GetFrameLevel(), h.plate:GetFrameLevel()
	ok(lv and plv and lv <= plv, "the backdrop is drawn behind the plate's name (level " .. tostring(lv) .. " <= " .. tostring(plv) .. ")")
	-- BLAZING (another driver): its aura and sparks on the body too
	local blazeName = "Glowblaze"
	w:addBot(blazeName)
	obs:showPlate(blazeName, { force = true })
	h = litHolder(obs, blazeName, 6)
	eq(h.tier, 3, "6 bars: BLAZING")
	ok(math.abs(mid(h.aura) - (h.plate:GetTop() - h.plate:GetHeight() - GL.BODY_DROP + GL.AURA * GL.AURA_RING - GL.FEET)) < 1e-6, "BLAZING's aura sits on the feet")
	ok(h.aura:GetWidth() >= 1.6 * BODY.aura - 1e-6, "BLAZING's aura is bigger")
	-- your own head: no name under it, nothing cut
	local DR = W.Drive
	local oldNow, oldSell = DR.GlowTierNow, DR.Selling
	DR.GlowTierNow = function() return 4, 10 end -- stub: Drive.Glow's count is part A's; this test owns the picture
	DR.Selling = function() return true end -- stub: on the road without a whole driver session
	W.Fire("DRIVE_GLOW", 4, 3, "tip")
	local me = P.GlowSelf()
	ok(me and me.coreY == nil, "your own head: no plate, nothing cut")
	for _, name in ipairs({ "glow", "beam", "aura", "snova", "rays" }) do
		ok(me[name].frac == nil or me[name].frac == 1, "your own " .. name .. " is whole")
	end
	ok(mid(me.aura) < mid(me) and mid(me.snova) < mid(me), "your own BLAZING and SUPERNOVA parts sit lower than your stars, on your body")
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
	ok(h.calmIn[1]:IsPlaying() and h.calmIn[2]:IsPlaying(), "the calm fade plays")
	ok(not h.pop:IsPlaying() and not h.bloom:IsPlaying(), "no pop, no bloom")
	eq(#h.shot, 0, "no star sheet shot, no burst sheet")
	ok(not (GL.driver and GL.driver:GetScript("OnUpdate")), "still no OnUpdate")
	eq(h.posed, "row", "still a row")
	w:advance(GL.CALM + 0.05)
	ok(not h.calmIn[1]:IsPlaying() and not h.calmIn[2]:IsPlaying(), "the fade is done")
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
