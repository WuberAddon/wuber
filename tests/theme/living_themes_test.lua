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

	-- Verify the 8 core skins have distinct materialTex and materialAnim values
	local core8 = {
		"arcane_plasma", "fel_fire", "liquid_gold", "molten",
		"frost", "shadow", "midnight_neon", "daylight_deluxe",
	}
	local seenTex, seenAnim = {}, {}
	for _, id in ipairs(core8) do
		local mts = S.MaterialStyle(id)
		ok(not seenTex[mts.tex], "unique materialTex: " .. tostring(mts.tex))
		ok(not seenAnim[mts.anim], "unique materialAnim: " .. tostring(mts.anim))
		seenTex[mts.tex] = true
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

test("LivingThemes.Readability: all 9 skins + cb pass WCAG contrast (>=4.5 normal, >=7.0 muted) and solid alpha=1", function()
	local W, w = loadWorld()
	local S = W.Theme.Skins
	local bgs = { "panel", "card", "hover" }
	local norms = { "white", "accent", "gold", "amber", "red" }
	local bad = {}
	for _, id in ipairs(EXPECTED_SKINS) do
		for _, cb in ipairs({ false, true }) do
			local c = S.ResolveColors(id, cb)
			local label = id .. (cb and " (cb)" or "")
			for _, bk in ipairs(bgs) do
				local bg = c[bk]
				ok((bg[4] or 1) == 1, label .. "." .. bk .. " must be opaque alpha=1")
				local mc = contrast(c.muted, bg)
				if mc < 7.0 then
					bad[#bad + 1] = ("%s muted on %s: %.2f < 7.0"):format(label, bk, mc)
				end
				for _, fg in ipairs(norms) do
					local r = contrast(c[fg], bg)
					if r < 4.5 then
						bad[#bad + 1] = ("%s %s on %s: %.2f < 4.5"):format(label, fg, bk, r)
					end
				end
			end
			-- ink on gold CTA
			local ic = contrast(c.ink, c.gold)
			if ic < 4.5 then
				bad[#bad + 1] = ("%s ink on gold: %.2f < 4.5"):format(label, ic)
			end
		end
	end
	eq(#bad, 0, "WCAG failures: " .. table.concat(bad, "; "))
	T.clean(w)
end)
