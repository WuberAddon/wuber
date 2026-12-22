-- Module: UI.Settings.Pages
-- Purpose: Small parts of the Settings pages: the realm type, the window's size and height, the effects row.
--   The pages frame, its moves, Help's words and the credits are in UI.Settings.Panel.
-- API: (none)
-- Internals: Mod.timeFormat, Mod.scaleNow, Mod.badgeMotion, Mod.realmTypeRow, Mod.syncRealmType, Mod.SetRealmTypePickerOpen,
--   Mod.winHeightRow, Mod.syncWinHeight, Mod.sizeRow, Mod.syncSizes, Mod.fxRow; UI.Settings.Panel also puts the old names of its
--   page movement, options page, credits and sections here
-- Uses: UI.Settings.Rows
-- Later: UI.Settings.Panel (UI.UpdateSettings and UI.LayoutSettings are called through UI at run time)
-- Events: listens Listen SETTINGS (scale, miniScale); fires SETTINGS
-- Standalone: no
-- Test: tests/ui/settings/pages_test.lua
-- From: UI.Settings.Panel (Wuber 2.4.2)
--
local _, W = ...
local Mod = W.Module("UI.Settings.Pages", { "UI.Settings.Rows" })
local RowsMod = W.Mod("UI.Settings.Rows")
local N = RowsMod.N
local INNER = RowsMod.INNER
local db = RowsMod.db
local safeScript = RowsMod.safeScript
local st = RowsMod.st
local T = W.Theme
local UI = W.UI

local REALM_TYPE_LABELS = { PvE = "PvE", PvP = "PvP", RP = "RP", RPPvP = "RP-PvP", HC = "Hardcore" }
local REALM_TYPES = {
	{ id = "PvE", label = "PvE" },
	{ id = "PvP", label = "PvP" },
	{ id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" },
	{ id = "HC", label = "Hardcore" },
}

local function formatRuleset(rs)
	if type(rs) ~= "string" then return nil end
	local reg, typ = rs:match("^([A-Z]+)%-(.+)$")
	if not (reg and typ) then return rs end
	return W.Lf("%s %s", W.L[reg], W.L[REALM_TYPE_LABELS[typ] or typ])
end

local function realmTypeDesc()
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	if not rs then return W.L["Not known"] end
	local label = formatRuleset(rs)
	if type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true then
		return W.Lf("%s · Set by you.", label)
	end
	return label
end

function Mod.syncRealmType()
	local r = st.realmTypeRow
	if not r then return end
	local rs = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
	local chosen = rs ~= nil and type(W.RulesetChosen) == "function" and RowsMod.call(W.RulesetChosen) == true
	if r.SetSub then r:SetSub(realmTypeDesc()) end
	-- 2.7.1: whenever the game names no realm type, so a wrong remembered one can be put right
	local named = type(W.NamedRuleset) == "function" and RowsMod.call(W.NamedRuleset) or nil
	local canChoose = (rs == nil) or chosen or named == nil
	if r.button then
		r.button:SetShown(canChoose)
		if canChoose and r.SetValue then
			r:SetValue(rs == nil and W.L["Choose"] or W.L["Change"])
		end
	end
end

function Mod.SetRealmTypePickerOpen() end

function Mod.realmTypeRow(parent, y)
	local r, open, picker, regSeg, selRegion
	local function setOpen(want)
		open = want and true or false
		if open then
			local cur = type(W.Ruleset) == "function" and RowsMod.call(W.Ruleset) or nil
			selRegion = (type(cur) == "string" and cur:match("^([A-Z]+)%-")) or "EU"
			if not picker then
				local w = RowsMod.INNER - 28
				picker = CreateFrame("Frame", nil, r)
				picker:SetSize(w, 102)
				regSeg = RowsMod.segmented(picker, {
					{ value = "EU", label = W.L["EU"] },
					{ value = "US", label = W.L["US"] },
				}, selRegion, function(v) selRegion = v end, w, 28)
				regSeg:SetPoint("TOPLEFT", picker, "TOPLEFT", 0, -2)
				regSeg.buttonsByVal = { EU = regSeg.buttons[1], US = regSeg.buttons[2] }
				st.controls.realmTypeRegion = regSeg
				local cols, gap, btnH = 3, 6, 28
				local btnW = math.floor((w - gap * (cols - 1)) / cols)
				local typeBtns = {}
				for i, t in ipairs(REALM_TYPES) do
					local colIdx = (i - 1) % cols
					local rowIdx = math.floor((i - 1) / cols)
					local tb = T.Pill(picker, W.L[t.label], "dark", btnW, btnH)
					tb:SetPoint("TOPLEFT", picker, "TOPLEFT", colIdx * (btnW + gap), -(36 + rowIdx * (btnH + gap)))
					tb.fill:SetColor("raised")
					tb:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
					safeScript(tb, "OnClick", function()
						if type(W.SetRuleset) == "function" then RowsMod.call(W.SetRuleset, selRegion .. "-" .. t.id) end
						setOpen(false)
						Mod.syncRealmType()
						if type(UI.UpdateSettings) == "function" then UI.UpdateSettings() end
					end)
					typeBtns[t.id] = tb
				end
				st.controls.realmTypeTypes = typeBtns
				st.controls.realmTypePicker = picker
			elseif regSeg and regSeg.SetValue then
				regSeg:SetValue(selRegion, true)
			end
		end
		if picker then picker:SetShown(open) end
		r.below = open and picker or nil
		if r.group then r.group:Layout() end
		if type(UI.LayoutSettings) == "function" then UI.LayoutSettings() end
	end
	Mod.SetRealmTypePickerOpen = setOpen
	local realmTip = W.L["The game no longer names your realm. Choose the realm type your character plays on, so Wuber shows drivers and Pioneer Drivers from your own world."]
	r, y = RowsMod.row(parent, y, W.L["Realm type"], realmTypeDesc(), realmTip,
		nil, nil, { right = "button", value = W.L["Choose"], onClick = function() setOpen(not open) end })
	st.realmTypeRow = r
	st.controls.realmTypeBtn = r.button
	Mod.syncRealmType()
	return y
end

function Mod.syncWinHeight()
	local seg = st.controls.winHeight
	if not seg then return end
	local v = db().winHeight == "tall" and "tall" or "normal"
	if seg.value ~= v and seg.SetValue then seg:SetValue(v, true) end
end

-- (2.9.0) "Size": the window's size by name, as the size card asks it (UI.SetSize); one click, the window changes at once.
-- The Window size slider under it stays for any size between.
function Mod.sizeRow(parent, y)
	local sizeTip = W.L["Small, Medium and Large are fixed sizes, and the game's own UI scale makes them smaller or bigger with the rest of your interface. Fit my screen picks a size for your screen by itself."]
	local fitTip = W.L["A size made for your screen by itself."]
	local sr
	sr, y = RowsMod.row(parent, y, W.L["Size"], W.L["Small, Medium, Large, or a size made for your screen."], sizeTip, 84)
	local seg = RowsMod.segmented(sr, {
		{ value = "small", label = W.L["Small"], tip = sizeTip },
		{ value = "medium", label = W.L["Medium"], tip = sizeTip },
		{ value = "large", label = W.L["Large"], tip = sizeTip },
		{ value = "fit", label = W.L["Fit my screen"], tip = fitTip },
	}, UI.SizeChoice and UI.SizeChoice() or "fit", function(v)
		if UI.SetSize then UI.SetSize(v) end
	end, INNER - 12, 30, { byLabel = true, pad = 6 })
	seg:SetPoint("BOTTOMLEFT", sr, "BOTTOMLEFT", 6, 12)
	seg.row = sr
	st.controls.sizeChoice = seg
	return y
end

-- (2.9.0) the sizes by name show the saved ones (the window's, the driving window's), wherever they were set; the slider too
function Mod.syncSizes()
	local c = st.controls or {}
	if c.sizeChoice and UI.SizeChoice and c.sizeChoice.value ~= UI.SizeChoice() then c.sizeChoice:SetValue(UI.SizeChoice()) end
	local dsz = c["drive.miniSize"]
	if dsz and UI.DriveSizeChoice and dsz.value ~= UI.DriveSizeChoice() then dsz:SetValue(UI.DriveSizeChoice()) end
	if c.scale and not c.scale.pending and Mod.scaleNow and math.abs((c.scale.value or 0) - Mod.scaleNow()) > 0.001 then c.scale:Set(Mod.scaleNow()) end
end
W.Listen("SETTINGS", function(key)
	if (key == "scale" or key == "miniScale") and st.panel then Mod.syncSizes() end
end)

function Mod.winHeightRow(parent, y)
	local tip = W.L["Tall makes the window taller so lists show more rows, within your screen height."]
	local hr
	hr, y = RowsMod.row(parent, y, W.L["Window height"], W.L["Taller lists show more rows."], tip, 84)
	local cur = db().winHeight == "tall" and "tall" or "normal"
	local seg = RowsMod.segmented(hr, {
		{ value = "normal", label = W.L["Normal"], tip = tip },
		{ value = "tall", label = W.L["Tall"], tip = tip },
	}, cur, function(v)
		db().winHeight = v == "tall" and "tall" or "normal"
		W.Fire("SETTINGS", "winHeight")
	end, INNER - 28, 30, { byLabel = false })
	seg:SetPoint("BOTTOMLEFT", hr, "BOTTOMLEFT", 16, 12)
	st.controls.winHeight = seg
	return y
end

-- (2.7.1) Effects (Full / Light / Off) on This window: the same W.db.fx setting as Sound and effects.
function Mod.fxRow(parent, y)
	local er; er, y = RowsMod.row(parent, y, W.L["Effects"], W.L["Portals, sparkles and celebrations."], W.L["Full: every effect. Light: no full-screen effects, still badges. Off: no effects at all. Only the minimap button still pulses, while your summon is up or the big button has a click for you."], 84)
	local fxTip1, fxTip2, fxTip3 = W.L["Every effect, full screen portals included."], W.L["Effects in the window only, still badges."], W.L["No effects. Calm and quick."]
	local fx = RowsMod.segmented(er, { { value = "full", label = W.L["Full"], tip = fxTip1 }, { value = "light", label = W.L["Light"], tip = fxTip2 }, { value = "off", label = W.L["Off"], tip = fxTip3 } }, T.FxLevel(), function(v) RowsMod.set("fx", v) end, INNER - 28, 30)
	fx:SetPoint("BOTTOMLEFT", er, "BOTTOMLEFT", 16, 12)
	st.controls.fxWindow = fx
	fx.row = er
	local tp = UI.ThemePicker
	if type(tp) == "table" and type(tp.Build) == "function" then
		local ok, ny = pcall(tp.Build, parent, y)
		if ok and type(ny) == "number" then y = ny end
	end
	return y
end

function Mod.timeFormat(copper)
	return W.Lf("%dg / hour", math.floor(copper / 10000 + 0.5))
end

function Mod.scaleNow()
	local s = N(db().scale)
	if s then return s end
	local win = UI.state and UI.state.win
	return win and N(win:GetScale()) or 1
end

-- (round 13, I2) a badge in the picker turns only when chosen or under the mouse; else face-on, still
function Mod.badgeMotion(b)
	local p = b and b.preview
	if p and type(p.SetStill) == "function" then pcall(p.SetStill, p, not (b.chosen or b.hover)) end
end
