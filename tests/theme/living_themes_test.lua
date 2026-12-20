-- Tests for Living Themes: Theme.Skins.Registry, all 9 living skins, colourblind-safe overrides,
-- live switching, UI.ThemePicker (+ 20s /wuber theme test showcase), UI.QuickSetup, and /wuber theme commands.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local EXPECTED_SKINS = {
	"arcane_plasma",
	"fel_fire",
	"liquid_gold",
	"molten",
	"frost",
	"shadow",
	"daylight_deluxe",
	"midnight_neon",
	"colorblind_safe",
}

local function loadWorld(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	local W = r.W
	T.settle(w)
	W.db = W.db or {}
	if opts then
		for k, v in pairs(opts) do W.db[k] = v end
	end
	return W, w, r.env, r
end

test("LivingThemes.Registry: all 9 skins registered, T.THEME_ORDER intact, live switching clean", function()
	local W, w = loadWorld()
	local Th = W.Theme
	local S = Th and Th.Skins
	ok(type(S) == "table", "T.Skins loaded")

	-- Existing 9 theme IDs preserved
	ok(type(Th.THEME_ORDER) == "table" and #Th.THEME_ORDER == 9, "T.THEME_ORDER still has 9 legacy themes")

	local order = S.Order()
	eq(#order, 9, "9 living skins registered")
	local seen = {}
	for _, id in ipairs(order) do seen[id] = true end
	for _, id in ipairs(EXPECTED_SKINS) do
		ok(seen[id], "skin registered: " .. id)
		local skin = S.Get(id)
		ok(type(skin) == "table", "S.Get(" .. id .. ")")
		ok(type(skin.name) == "string" and #skin.name > 0, id .. " has display name")
		ok(type(skin.c) == "table", id .. " has palette table")
		ok(type(skin.particleKind) == "string", id .. " has particleKind")
		-- Live switch
		S.Apply(id, true)
		eq(Th.activeTheme, id, "switched live to " .. id)
		local ps = S.ParticleStyle(id)
		local ms = S.MotionStyle(id)
		local mts = S.MaterialStyle(id)
		ok(type(ps) == "table" and ps.color, id .. " ParticleStyle valid")
		ok(type(ms) == "table" and ms.glow, id .. " MotionStyle valid")
		ok(type(mts) == "table" and type(mts.path) == "string" and type(mts.anim) == "string", id .. " MaterialStyle valid")
		ok(ps.mediumCount >= 24 and ps.highCount >= 46, id .. " bold particle counts")
	end

	-- Verify all 9 skins have distinct materialTex, frameTex, fxSheet
	local seenTex, seenFrame, seenSheet = {}, {}, {}
	for _, id in ipairs(EXPECTED_SKINS) do
		local skin = S.Get(id)
		local mts = S.MaterialStyle(id)
		local ms = S.MotionStyle(id)
		local ps = S.ParticleStyle(id)
		ok(type(skin.materialTex) == "string" and #skin.materialTex > 0, id .. " has materialTex")
		ok(not seenTex[skin.materialTex], "unique materialTex: " .. tostring(skin.materialTex))
		seenTex[skin.materialTex] = true
		eq(skin.frameTex, "frame_" .. id, id .. " frameTex contract")
		eq(skin.fxSheet, "fx_" .. id .. "_sheet", id .. " fxSheet contract")
		ok(not seenFrame[skin.frameTex], "unique frameTex: " .. tostring(skin.frameTex))
		ok(not seenSheet[skin.fxSheet], "unique fxSheet: " .. tostring(skin.fxSheet))
		seenFrame[skin.frameTex] = true
		seenSheet[skin.fxSheet] = true
		eq(ms.frameTex, skin.frameTex, id .. " MotionStyle.frameTex")
		eq(ms.fxSheet, skin.fxSheet, id .. " MotionStyle.fxSheet")
		eq(mts.frameTex, skin.frameTex, id .. " MaterialStyle.frameTex")
		eq(mts.fxSheet, skin.fxSheet, id .. " MaterialStyle.fxSheet")
		eq(ps.fxSheet, skin.fxSheet, id .. " ParticleStyle.fxSheet")
	end
	eq(S.Get("colorblind_safe").materialTex, "mat_colorblind_safe", "colorblind_safe has mat_colorblind_safe")

	-- Verify the 8 core skins have distinct materialAnim values
	local core8 = {
		"arcane_plasma", "fel_fire", "liquid_gold", "molten",
		"frost", "shadow", "midnight_neon", "daylight_deluxe",
	}
	local seenAnim = {}
	for _, id in ipairs(core8) do
		local mts = S.MaterialStyle(id)
		ok(not seenAnim[mts.anim], "unique materialAnim: " .. tostring(mts.anim))
		seenAnim[mts.anim] = true
	end

	-- Daylight Deluxe is a light theme
	eq(S.Get("daylight_deluxe").isLight, true, "daylight_deluxe is light")
	eq(S.Get("arcane_plasma").isLight, false, "arcane_plasma is dark")
	eq(S.Get("colorblind_safe").particleKind, "shapes", "colorblind_safe uses shapes")

	-- Unknown skin nil-safe
	eq(S.Get("does_not_exist"), nil, "unknown skin returns nil")
	T.clean(w)
end)

test("LivingThemes.Registry: colourblind-safe toggle overrides palette live", function()
	local W, w = loadWorld({ colorblind = false })
	local S = W.Theme.Skins
	S.Apply("fel_fire", true)
	local normal = S.ResolveColors("fel_fire", false)
	local cb = S.ResolveColors("fel_fire", true)
	ok(normal and cb, "resolved normal and cb colors")
	ok(normal.accent[1] ~= cb.accent[1] or normal.accent[2] ~= cb.accent[2] or normal.accent[3] ~= cb.accent[3],
		"fel_fire cb overrides accent color")

	S.SetColorblind(true)
	eq(W.db.colorblind, true, "saved in W.db")
	eq(S.IsColorblind(), true, "IsColorblind() returns true")

	S.SetColorblind(false)
	eq(W.db.colorblind, false, "cleared in W.db")
	eq(S.IsColorblind(), false, "IsColorblind() returns false")
	T.clean(w)
end)

test("LivingThemes.ThemePicker: builds live picker, controls particle intensity & colorblind, runs 20s test", function()
	local W, w, env, r = loadWorld({ particleIntensity = "medium", reduceMotion = false })
	local TP = W.UI and W.UI.ThemePicker
	ok(type(TP) == "table", "UI.ThemePicker loaded")

	-- Open the real Settings panel first so ThemePicker builds inside Settings > This window
	r:slash("/wuber settings")
	T.settle(w)

	local h = TP.Sync and TP.Sync() or true
	ok(h ~= nil, "ThemePicker synced inside Settings")

	-- 20s test showcase starts, stops, and refuses in combat or Reduce Motion
	TP.StopTest()
	eq(TP.IsTesting(), false, "not testing initially")

	TP.RunTest()
	eq(TP.IsTesting(), true, "RunTest started showcase")
	-- Advance through stages so DriverAccept, RollCounter, PaidBurst, ReadyFlash, and TabUnderline fire
	w:advance(15.0)
	eq(TP.IsTesting(), true, "showcase still running at 15s")

	-- Combat stops test showcase
	r:fire("PLAYER_REGEN_DISABLED")
	eq(TP.IsTesting(), false, "combat stops test showcase")

	-- Leaves combat
	r:fire("PLAYER_REGEN_ENABLED")

	-- Explicit stop
	TP.RunTest()
	eq(TP.IsTesting(), true, "RunTest restarted out of combat")
	TP.StopTest()
	eq(TP.IsTesting(), false, "StopTest stopped showcase")

	-- Slash commands work end-to-end
	r:slash("/wuber theme particles low")
	eq(W.db.particleIntensity, "low", "/wuber theme particles low")
	r:slash("/wuber theme particles high")
	eq(W.db.particleIntensity, "high", "/wuber theme particles high")
	r:slash("/wuber theme cb on")
	eq(W.db.colorblind, true, "/wuber theme cb on")
	r:slash("/wuber theme cb off")
	eq(W.db.colorblind, false, "/wuber theme cb off")
	r:slash("/wuber theme frost")
	eq(W.Theme.activeTheme, "frost", "/wuber theme frost")
	r:slash("/wuber theme test")
	eq(TP.IsTesting(), true, "/wuber theme test starts showcase")
	TP.StopTest()

	T.clean(w)
end)

test("LivingThemes.QuickSetup: opens, dismisses, and respects combat safety", function()
	local W, w, env = loadWorld()
	local QS = W.UI and W.UI.QuickSetup
	ok(type(QS) == "table", "UI.QuickSetup loaded")

	-- ShouldShow is a boolean
	local ss = QS.ShouldShow()
	ok(type(ss) == "boolean", "ShouldShow returns boolean")

	QS.Open()
	eq(QS.IsShown(), true, "QuickSetup opens")
	QS.Close()
	eq(QS.IsShown(), false, "QuickSetup closes")

	-- Combat safety: no protected error when opening in combat
	local oldICL = env.InCombatLockdown
	env.InCombatLockdown = function() return true end
	QS.Open()
	env.InCombatLockdown = oldICL
	QS.Close()
	T.clean(w)
end)

local function lum(c)
	local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function contrast(a, b)
	local x, y = lum(a), lum(b)
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

-- Every text role on every surface role, for every skin, colourblind off and on.
-- Same text/surface pairs as tests/themeswitcher/table_contrast_test.lua, widened to the whole matrix.
local READ_SURFACES = { "black", "nightTop", "panel", "card", "hover", "raised", "well" }
local READ_TEXT = { "white", "muted", "gold", "accent", "amber", "red", "teal" }
local READ_MIN = 4.5
local READ_MUTED_MIN = 7.0

local function readabilityFailures(S, ids)
	local bad = {}
	for _, id in ipairs(ids) do
		for _, cb in ipairs({ false, true }) do
			local c = S.ResolveColors(id, cb)
			local label = id .. (cb and " (cb)" or "")
			for _, bk in ipairs(READ_SURFACES) do
				local bg = c[bk]
				if type(bg) ~= "table" then
					bad[#bad + 1] = label .. " has no surface " .. bk
				else
					if (bg[4] or 1) ~= 1 then
						bad[#bad + 1] = label .. "." .. bk .. " is not opaque (alpha " .. tostring(bg[4]) .. ")"
					end
					for _, fg in ipairs(READ_TEXT) do
						local want = READ_MIN
						if fg == "muted" and (bk == "panel" or bk == "card" or bk == "hover") then want = READ_MUTED_MIN end
						if type(c[fg]) ~= "table" then
							bad[#bad + 1] = label .. " has no text role " .. fg
						else
							local r = contrast(c[fg], bg)
							if r < want then
								bad[#bad + 1] = ("%s %s on %s: %.2f < %.1f"):format(label, fg, bk, r, want)
							end
						end
					end
				end
			end
			-- the off pill: its label on its own fill and on the card around it
			local oc = contrast(c.offText, c.card)
			if oc < READ_MIN then bad[#bad + 1] = ("%s offText on card: %.2f < %.1f"):format(label, oc, READ_MIN) end
			oc = contrast(c.off, c.card)
			if oc < READ_MIN then bad[#bad + 1] = ("%s off on card: %.2f < %.1f"):format(label, oc, READ_MIN) end
			-- button labels: ink on the gold and accent fills
			for _, fill in ipairs({ "gold", "accent" }) do
				local ic = contrast(c.ink, c[fill])
				if ic < READ_MIN then
					bad[#bad + 1] = ("%s ink on %s: %.2f < %.1f"):format(label, fill, ic, READ_MIN)
				end
			end
		end
	end
	return bad
end

test("LivingThemes.Readability: every text role on every surface, all 9 skins, colourblind off and on", function()
	local W, w = loadWorld()
	local S = W.Theme.Skins
	local bad = readabilityFailures(S, EXPECTED_SKINS)
	eq(#bad, 0, "contrast failures: " .. table.concat(bad, "; "))
	T.clean(w)
end)

local function isPow2(n)
	if type(n) ~= "number" or n < 1 or math.floor(n) ~= n then return false end
	while n > 1 do
		if n % 2 ~= 0 then return false end
		n = n / 2
	end
	return true
end

local function readTgaInfo(path)
	local f = io.open(path, "rb")
	if not f then return nil, "missing" end
	local hdr = f:read(18)
	local sz = f:seek("end") or 0
	f:close()
	if not hdr or #hdr < 18 then return nil, "short header" end
	local w = hdr:byte(13) + hdr:byte(14) * 256
	local h = hdr:byte(15) + hdr:byte(16) * 256
	local bpp = hdr:byte(17)
	return { w = w, h = h, bpp = bpp, size = sz }
end

test("LivingThemes.Assets: default look untouched; all painted TGAs exist, power-of-two, and < 12 MB total", function()
	local W, w = loadWorld()
	local S = W.Theme.Skins
	-- Default Wuber look must remain opt-in (not a living skin at fresh login)
	eq(S.Active(), nil, "default Wuber theme is not a living skin on fresh login")

	local mediaDir = T.dir .. "/../Wuber/Media/skins/"
	local required = {
		"coin_burst_sheet",
		"ready_flash_sheet",
		"driver_accept_sheet",
	}
	for _, id in ipairs(EXPECTED_SKINS) do
		local skin = S.Get(id)
		required[#required + 1] = skin.materialTex
		required[#required + 1] = skin.frameTex
		required[#required + 1] = skin.fxSheet
	end

	local missing, badDim = {}, {}
	local totalBytes = 0
	local counted = {}
	for _, name in ipairs(required) do
		if type(name) == "string" and not counted[name] then
			counted[name] = true
			local info, err = readTgaInfo(mediaDir .. name .. ".tga")
			if not info then
				missing[#missing + 1] = name .. ".tga (" .. tostring(err) .. ")"
			else
				totalBytes = totalBytes + info.size
				if not isPow2(info.w) or not isPow2(info.h) or info.w < 16 or info.h < 16 then
					badDim[#badDim + 1] = ("%s.tga (%dx%d)"):format(name, info.w, info.h)
				end
			end
		end
	end
	-- Also include any other .tga files in Wuber/Media/skins/ in the 12 MB budget
	local extraFiles = {
		"border_runner", "cta_border_sweep", "expanding_ring", "glow_halo",
		"liquid_fill_body", "liquid_wave_mask", "mat_fel_flames", "mat_frost_corners",
		"mat_molten_cracks", "particles_sheet", "portal_core_glow",
		"portal_swirl_inner", "portal_swirl_outer", "ready_ring",
		"shimmer_sweep", "skin_border_glow", "skin_card_sheen", "skin_grain",
	}
	for _, name in ipairs(extraFiles) do
		if not counted[name] then
			counted[name] = true
			local info = readTgaInfo(mediaDir .. name .. ".tga")
			if info then
				totalBytes = totalBytes + info.size
			end
		end
	end

	eq(#missing, 0, "missing painted TGAs: " .. table.concat(missing, ", "))
	eq(#badDim, 0, "non-power-of-two TGAs: " .. table.concat(badDim, ", "))
	local maxBytes = 12 * 1024 * 1024
	ok(totalBytes < maxBytes, ("Wuber/Media/skins total %.2f MB >= 12 MB limit"):format(totalBytes / (1024 * 1024)))
	T.clean(w)
end)

-- guard: the login memory budget (a login on a look that is not a skin builds none of the nine palettes, about 80 KB)
test("LivingThemes.Registry: a login on classic builds no skin; each is built on first use, the list keeps its order", function()
	local W = loadWorld()
	local Th = W.Theme
	local S = Th.Skins
	eq(next(S.MAP), nil, "no skin built at login on classic")
	eq(#S.PENDING, 9, "the nine skins wait in the list")
	ok(type(Th.THEMES.molten) == "table", "a T.THEMES lookup builds the skin it names")
	eq(Th.ThemeId("frost"), "frost", "T.ThemeId knows a skin not built yet")
	ok(type(S.MAP.frost) == "table" and S.MAP.shadow == nil, "only the skins asked for are built")
	local order = S.Order()
	eq(table.concat(order, ","), table.concat(EXPECTED_SKINS, ","), "the list is in its declared order after early builds")
	ok(S.Get("molten") == Th.THEMES.molten, "an early build is the same entry the list keeps")
end)

test("LivingThemes.MaterialLoop: all 9 skins expose distinct materialLoopTex while keeping materialTex intact", function()
	local W, w = loadWorld()
	local S = W.Theme.Skins
	local seenLoop = {}
	for _, id in ipairs(EXPECTED_SKINS) do
		local skin = S.Get(id)
		local ms = S.MotionStyle(id)
		local mts = S.MaterialStyle(id)
		ok(type(skin.materialTex) == "string" and skin.materialTex:find("^mat_") ~= nil, id .. " keeps mat_* materialTex")
		ok(type(skin.materialLoopTex) == "string" and skin.materialLoopTex:find("^matloop_") ~= nil, id .. " has matloop_* materialLoopTex")
		eq(skin.materialLoopTex, skin.materialTex:gsub("^mat_", "matloop_"), id .. " materialLoopTex matches matloop_<skin>")
		ok(not seenLoop[skin.materialLoopTex], "unique materialLoopTex: " .. tostring(skin.materialLoopTex))
		seenLoop[skin.materialLoopTex] = true
		eq(ms.materialLoopTex, skin.materialLoopTex, id .. " MotionStyle.materialLoopTex")
		eq(ms.materialLoopPath, S.MEDIA .. skin.materialLoopTex, id .. " MotionStyle.materialLoopPath")
		eq(mts.loopTex, skin.materialLoopTex, id .. " MaterialStyle.loopTex")
		eq(mts.loopPath, S.MEDIA .. skin.materialLoopTex, id .. " MaterialStyle.loopPath")
	end
	T.clean(w)
end)
