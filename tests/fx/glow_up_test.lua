-- 2.9.0 GLOW UP over heads and the moment (brief BRIEF-TIP-GLOW.md sections 6, 7 "The moment", 8 "tests/fx"): the atlas
-- and its helpers, the pooled holders (one per lit plate, eight at most, three moving at most), where they never show,
-- the stack (glow above shades above mark, small with both, the backdrop under every mark, the shades' sparkle
-- resting at tier 3-4), the tier-up burst (on a rise only, done by 1.6 s, calm 0.6 s, never in combat), no OnUpdate and no
-- Scale on a frame with text, your own head, and FX.OnGlow (kicker, line, toast, sound, the queue).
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

test("glow up: the atlas loads and FX.GlowBadge / FX.GlowSign set its cells", function()
	local w = T.newWorld()
	local obs, W = observer(w)
	local FX = W.FX
	local f = io.open("Wuber/Media/fx/glow_up.tga", "rb")
	ok(f, "Media/fx/glow_up.tga ships")
	local head = f:read(18)
	f:close()
	eq(head:byte(13) + head:byte(14) * 256, 512, "512 wide")
	eq(head:byte(15) + head:byte(16) * 256, 256, "256 high")
	eq(head:byte(17), 32, "32-bit")
	local tex = obs.env.UIParent:CreateTexture()
	eq(FX.GlowBadge(tex, 3), true, "badge 3")
	local S = T.S or T.H.S
	eq(S[tex].texture, W.GLOW.TEX, "the atlas")
	local l, r, t, b = tex:GetTexCoord()
	eq(l .. " " .. r .. " " .. t .. " " .. b, (256 / 512) .. " " .. (288 / 512) .. " 0 " .. (32 / 256), "badge 3's cell")
	for tier = 1, 4 do
		local c = FX.GLOW_CELLS["badge" .. tier]
		eq(c[3] .. "x" .. c[4], "32x32", "badge " .. tier .. " is 32 px")
	end
	eq(FX.GlowSign(tex, "lit"), true, "lit sign")
	l, r, t, b = tex:GetTexCoord()
	eq(l .. " " .. r .. " " .. t .. " " .. b, (64 / 512) .. " " .. (128 / 512) .. " 0 " .. (32 / 256), "the lit roof light's cell")
	eq(FX.GlowSign(tex, "off"), true, "off")
	eq(FX.GlowSign(tex, "baller"), true, "white-gold")
	eq(FX.GlowSign(tex, "nope"), false, "unknown state")
	eq(FX.GlowBadge(tex, 0), false, "no badge for tier 0")
	eq(FX.GlowBadge(tex, 5), false, "no tier 5")
	-- every cell inside the atlas, none overlapping
	local cells = {}
	for name, c in pairs(FX.GLOW_CELLS) do
		ok(c[1] >= 0 and c[2] >= 0 and c[1] + c[3] <= 512 and c[2] + c[4] <= 256, name .. " inside the atlas")
		for other, d in pairs(cells) do
			ok(c[1] >= d[1] + d[3] or d[1] >= c[1] + c[3] or c[2] >= d[2] + d[4] or d[2] >= c[2] + c[4], name .. " / " .. other .. " overlap")
		end
		cells[name] = c
	end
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

test("glow up: the stack: glow above shades above mark, small with both, the backdrop under every mark, sparkle rests", function()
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
	eq(h:GetWidth() .. "x" .. h:GetHeight(), GL.ROOF_W .. "x" .. GL.ROOF_H, "40 x 20 with nothing under it")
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
	eq(h:GetWidth() .. "x" .. h:GetHeight(), GL.SMALL_W .. "x" .. GL.SMALL_H, "small with a mark and shades under it")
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

test("glow up: the burst plays on a rise, not on the first beacon or a fall, done by 1.6 s, calm 0.6 s, never in combat", function()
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
	ok(h.burst[1]:IsPlaying() and h.burst[4]:IsPlaying() and h.burst[7]:IsPlaying(), "rings, chevrons and the dip play")
	ok(h.auraIn:IsPlaying(), "the aura snaps in")
	ok(not h.burst[3]:IsPlaying(), "no third ring for a bystander")
	w:advance(1.61)
	for i, g in ipairs(h.burst) do ok(not g:IsPlaying(), "burst part " .. i .. " done by 1.6 s") end
	ok(not h.auraIn:IsPlaying(), "the arrival done by 1.6 s")
	for _, g in ipairs(h.groups) do
		if g.kind == "once" then ok(g:GetDuration() <= GL.BURST_DONE + 1e-6, "a burst group lasts at most 1.6 s") end
	end
	-- a fall: no burst
	h.burstAt = nil
	light(obs, names[1], 3)
	P.GlowSweep()
	eq(h.burstAt, nil, "no burst on a fall")
	-- calm (Reduce motion): one 0.6 s fade, and stills only
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	eq(moving(GL), 0, "stills under Reduce motion")
	light(obs, names[1], 10)
	P.GlowSweep()
	eq(h.burstCalm, true, "the calm one")
	ok(h.burst[9]:IsPlaying() and not h.burst[1]:IsPlaying(), "only the fade")
	eq(h.burst[9]:GetDuration(), 0.6, "0.6 s")
	ok(h.coneHold[1]:IsPlaying(), "the searchlights held at their still angle")
	eq(select(1, h.coneHold[1]:GetAnimations()):GetDegrees(), GL.CONE_STILL, "27 degrees")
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
	-- BALLER: the third ring
	tier = 3
	W.Fire("DRIVE_GLOW", 3, 2, "baller")
	ok(h.burst[3]:IsPlaying(), "the white ring for a BALLER tier-up")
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
	ok(h.burstAt and h.burst[3]:IsPlaying(), "the burst with the BALLER ring")
	ok(h.beamIn:IsPlaying(), "the beam grows")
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
	ok(h and h.burst[1]:IsPlaying(), "its rings grow")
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
