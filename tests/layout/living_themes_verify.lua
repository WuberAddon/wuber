-- tests/layout/living_themes_verify.lua
-- Verifies layout & 10-language fit across all 9 living skins, main screens,
-- Settings ThemePicker, and QuickSetup at UI scales 0.64 and 1.15.
-- Run: lua5.1 tests/layout/living_themes_verify.lua [--locales enUS,deDE,...] [--scales 0.64,1.15]

local SCRIPT = (arg and arg[0] or "tests/layout/living_themes_verify.lua"):gsub("\\", "/")
local root
do
	local dir = SCRIPT:match("^(.*)/[^/]*$") or "."
	if dir == "tests/layout" then root = "."
	elseif dir:match("/tests/layout$") then root = dir:sub(1, -14)
	else root = "." end
end

package.path = root .. "/tests/?.lua;" .. package.path
arg = { [0] = root .. "/tests/run.lua" }

local H = require("harness")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Fit = dofile(root .. "/tests/lib/fit.lua")
local TL = dofile(root .. "/tools/preview/textlayout.lua")
local TYPE = dofile(root .. "/tests/layout/type.lua")

E.tag({ Wuber = H.ADDONS.Wuber, WuberLab = H.ADDONS.WuberLab })

local ALL_SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten",
	"frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
local ALL_LOCALES = { "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local SCALES = Fit.SIZES

-- Parse optional CLI flags
local function parseList(s)
	local out = {}
	for item in tostring(s):gmatch("[^,%s]+") do out[#out + 1] = item end
	return out
end

local origArgs = {}
do
	local raw = os.getenv("WUBER_LTV_LOCALES")
	if raw and raw ~= "" then ALL_LOCALES = parseList(raw) end
	local rs = os.getenv("WUBER_LTV_SCALES")
	if rs and rs ~= "" then
		SCALES = {}
		for _, v in ipairs(parseList(rs)) do SCALES[#SCALES + 1] = tonumber(v) end
	end
end

local function makeClient(locale, scale)
	local cfg = { w = 1920, h = 1080, ui = 1.0, scale = scale }
	local unitH = 768 / cfg.ui
	local unitW = cfg.w / cfg.h * unitH
	H.textMetrics = TL
	TL.PX = cfg.h / unitH
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	if TL.resetCache then TL.resetCache() end
	local w = H.NewWorld({})
	local useLoc = (locale ~= "enUS") and locale or nil
	local c = w:addClient("Rider Test", {
		spot = "Undercity", class = "WARLOCK", money = 100000,
		locale = useLoc, languageOn = useLoc ~= nil,
		addons = { "Wuber" },
		screenW = unitW, screenH = unitH, physW = cfg.w, physH = cfg.h,
	})
	if c.W and c.W.db then
		c.W.db.scale = scale
		c.W.db.coach = true
		c.W.db.tipsOn = false
	end
	if c.W and c.W.UI and type(c.W.UI.Scale) == "function" then
		pcall(c.W.UI.Scale, scale)
	end
	return w, c
end

local function runCheck(c, label, hits)
	local res, _, _, fonts = E.check(c, { TL = TL })
	for _, h in ipairs(res or {}) do
		local kind = h.kind or "unknown"
		hits[#hits + 1] = {
			label = label,
			kind = kind,
			what = tostring(h.what or h.frame or ""),
			detail = tostring(h.detail or h.msg or ""),
		}
	end
	-- Also check font type rules
	local allowed = TYPE.allowed(c)
	local typeHits = TYPE.judge(fonts, allowed)
	for _, th in ipairs(typeHits or {}) do
		hits[#hits + 1] = {
			label = label,
			kind = "type",
			what = tostring(th.what or ""),
			detail = tostring(th.detail or ""),
		}
	end
end

local totalChecks = 0
local allHits = {}
local errors = {}

-- 1. Check all 9 living skins across UI scales 0.64 and 1.15 on enUS
--    checking QuickSetup, ThemePicker (Settings), Home, Trips
for _, sc in ipairs(SCALES) do
	local w, c = makeClient("enUS", sc)
	local W = c.W
	local T = W.Theme
	local S = T and T.Skins

	if not (S and type(S.Set) == "function") then
		errors[#errors + 1] = "T.Skins.Set missing"
	else
		for _, skinId in ipairs(ALL_SKINS) do
			totalChecks = totalChecks + 1
			local okSet, errSet = pcall(S.Set, skinId)
			if not okSet then
				errors[#errors + 1] = ("scale=%.2f skin=%s Set error: %s"):format(sc, skinId, tostring(errSet))
			end
			-- Verify skin actually registered
			if type(S.Get) == "function" and not S.Get(skinId) then
				errors[#errors + 1] = ("scale=%.2f skin=%s not registered"):format(sc, skinId)
			end
			-- Open Home
			if W.UI and type(W.UI.Show) == "function" then
				pcall(W.UI.Show, "home")
				runCheck(c, ("enUS@%.2f skin=%s screen=home"):format(sc, skinId), allHits)
			end
			-- Open QuickSetup (hide WuberFrame so standalone dialog is checked cleanly)
			if W.UI and type(W.UI.Hide) == "function" then pcall(W.UI.Hide) end
			if c.env.WuberFrame and c.env.WuberFrame.Hide then pcall(c.env.WuberFrame.Hide, c.env.WuberFrame) end
			local QS = W.UI and W.UI.QuickSetup
			if QS and type(QS.Open) == "function" then
				local okO, errO = pcall(QS.Open, true)
				if not okO then
					errors[#errors + 1] = ("scale=%.2f skin=%s QuickSetup.Open error: %s"):format(sc, skinId, tostring(errO))
				end
				runCheck(c, ("enUS@%.2f skin=%s screen=QuickSetup"):format(sc, skinId), allHits)
				if type(QS.Close) == "function" then pcall(QS.Close, true) end
			end
			-- Open Settings (with ThemePicker)
			if W.UI and type(W.UI.OpenSettings) == "function" then
				local okS, errS = pcall(W.UI.OpenSettings)
				if not okS then
					errors[#errors + 1] = ("scale=%.2f skin=%s OpenSettings error: %s"):format(sc, skinId, tostring(errS))
				end
				runCheck(c, ("enUS@%.2f skin=%s screen=Settings"):format(sc, skinId), allHits)
				if type(W.UI.CloseSettings) == "function" then pcall(W.UI.CloseSettings, true) end
			end
		end
	end
end

-- 2. Check QuickSetup + Settings/ThemePicker across all 10 locales at scale 0.64 and 1.15
for _, loc in ipairs(ALL_LOCALES) do
	for _, sc in ipairs(SCALES) do
		local w, c = makeClient(loc, sc)
		local W = c.W
		totalChecks = totalChecks + 1
		-- QuickSetup (standalone dialog)
		if W.UI and type(W.UI.Hide) == "function" then pcall(W.UI.Hide) end
		if c.env.WuberFrame and c.env.WuberFrame.Hide then pcall(c.env.WuberFrame.Hide, c.env.WuberFrame) end
		local QS = W.UI and W.UI.QuickSetup
		if QS and type(QS.Open) == "function" then
			local okO, errO = pcall(QS.Open, true)
			if not okO then
				errors[#errors + 1] = ("%s@%.2f QuickSetup.Open error: %s"):format(loc, sc, tostring(errO))
			end
			runCheck(c, ("%s@%.2f screen=QuickSetup"):format(loc, sc), allHits)
			if type(QS.Close) == "function" then pcall(QS.Close, true) end
		end
		-- Settings + ThemePicker
		if W.UI and type(W.UI.OpenSettings) == "function" then
			local okS, errS = pcall(W.UI.OpenSettings)
			if not okS then
				errors[#errors + 1] = ("%s@%.2f OpenSettings error: %s"):format(loc, sc, tostring(errS))
			end
			runCheck(c, ("%s@%.2f screen=Settings"):format(loc, sc), allHits)
			if type(W.UI.CloseSettings) == "function" then pcall(W.UI.CloseSettings, true) end
		end
	end
end

-- Deduplicate hits by (kind, what, detail) keeping first label + count
local seen, unique = {}, {}
for _, h in ipairs(allHits) do
	local key = h.kind .. "\1" .. h.what .. "\1" .. h.detail
	if not seen[key] then
		seen[key] = { h = h, count = 1 }
		unique[#unique + 1] = seen[key]
	else
		seen[key].count = seen[key].count + 1
	end
end

print(("LIVING-THEMES LAYOUT: checks=%d errors=%d raw_hits=%d unique_hits=%d"):format(
	totalChecks, #errors, #allHits, #unique))

for _, e in ipairs(errors) do
	print("ERROR | " .. e)
end
for _, u in ipairs(unique) do
	print(("HIT (x%d) | %s | %s | %s | %s"):format(
		u.count, u.h.label, u.h.kind, u.h.what, u.h.detail))
end

if #errors > 0 or #unique > 0 then
	os.exit(1)
end
os.exit(0)
