-- Module: UI.Phone
-- Purpose: The splash and the handset round the window (bezel, island, status bar: UI.SignalBars,
--   UI.UpdateStatusBar; the 3-slice screen background and the fold button UI.Fold paints).
--   (3.0.0) The window's glass, frame, line of light, island and status line in the look and the theme of the moment (Glass),
--   once its pictures are there (T.HasArt); until the restart after the update the 2.9 handset is drawn.
-- API: UI.EndSplash, UI.SignalBars, UI.UpdateStatusBar (the island grows into the live pill while a ride runs:
--   Mod.pillWords gives its two parts, Mod.openRide is its click), UI.Halo (where the portal's light lies on the glass,
--   and where the page has no words)
-- Internals: buildPhone, buildSplash, startSplash, Glass, layLine
-- Uses: UI.Kit, UI.Secure, UI.Window
-- Later: UI.Fold (the fold button's click: UI.Fold.Toggle)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/phone_test.lua
-- From: UI.lua 4523-4807 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Phone", { "UI.Kit", "UI.Secure", "UI.Window" })
local KitMod = W.Mod("UI.Kit")
local SecureMod = W.Mod("UI.Secure")
local WindowMod = W.Mod("UI.Window")
local BEZEL = KitMod.BEZEL
local HOME_H = KitMod.HOME_H
local ISLAND_H = KitMod.ISLAND_H
local ISLAND_W = KitMod.ISLAND_W
local N = KitMod.N
local S = KitMod.S
local STATUS_H = KitMod.STATUS_H
local WIN_W = KitMod.WIN_W
local call = KitMod.call
local now = KitMod.now
local onNetwork = KitMod.onNetwork
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local threeSlice = KitMod.threeSlice
local ui = KitMod.ui
local hideOverlays = SecureMod.hideOverlays
local hold, letGo = WindowMod.hold, WindowMod.letGo
local screens = WindowMod.screens
local T = W.Theme
local A = T.Animate
local UI = W.UI

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------

-- (Design 2 B) the live pill's room: left of it the dot (9 + 6 + 6); at the right 12 (the lens hides while the pill
-- speaks, as in the mockup, so both parts fit beside the clock and the signal bars)
local PILL_LEFT, PILL_RIGHT, PILL_GAP, PILL_CLEAR = 19, 12, 8, 8

local function buildSplash(win)
	local sp = CreateFrame("Frame", nil, win)
	sp:SetAllPoints(win)
	sp:SetFrameLevel(win:GetFrameLevel() + 60)
	sp:EnableMouse(false) -- click-through: any click ends it (GLOBAL_MOUSE_DOWN)
	if ui.phone and ui.phone.glass then
		sp.ground = Mod.Glass.Ground(sp) -- (3.0.0) the whole glass, but not see-through: no page shows under the logo
	else
		sp.bg = T.Tex(sp, "winbg", "BACKGROUND")
		sp.bg:SetAllPoints(sp)
		sp.bg:SetTexCoord(0, 504 / 512, 0, 840 / 1024)
		T.RegisterBackdrop(sp, { art = { sp.bg }, layer = "BACKGROUND", sub = 0 })
	end
	sp.art = CreateFrame("Frame", nil, sp)
	sp.art:SetSize(250, 250)
	sp.art:SetPoint("CENTER", sp, "CENTER", 0, 30)
	local badge = T.Tex(sp.art, "badge", "ARTWORK")
	badge:SetAllPoints(sp.art)
	T.Try(sp.art, "SetClipsChildren", true) -- (2.6.0) the shimmer sweeps inside the logo's box only
	sp.caption = T.Text(sp, "sub", "muted", "CENTER", "medium")
	sp.caption:SetPoint("TOP", sp.art, "BOTTOM", 0, -22)
	sp.caption:SetText(W.L["Summons, on demand"])
	sp:Hide()
	return sp
end

-- (2.6.0, D7) the splash's glow and shimmer: alpha and movement only, never Scale (sp.art holds no text, and these
-- two are frames of their own with one texture each). The glow: a second copy of the logo on ADD blend, its alpha
-- 0 -> 0.35 -> 0 once; the shimmer: the soft tilted light streak (Media/shimmer, as the Driver hero's sweep) slides
-- once left to right across the logo (sp.art clips it). Both end by 1.1 s, inside the 1.2 s splash. Not made at all
-- under Reduce motion or effects Off.
local GLOW_PEAK, GLOW_IN, GLOW_OUT, GLOW_DELAY = 0.35, 0.45, 0.45, 0.2
local SHINE_W, SHINE_DELAY, SHINE_RUN, SHINE_FADE = 90, 0.35, 0.6, 0.15

local function splashMotion()
	if T.ReduceMotion and T.ReduceMotion() then return false end
	local FXm = W.FX
	if FXm and type(FXm.Mode) == "function" then
		local okM, mode = pcall(FXm.Mode)
		if okM and mode == "off" then return false end
	end
	return not (W.db and W.db.fx == "off")
end

local function splashAlpha(ag, order, from, to, duration, delay)
	local a = ag:CreateAnimation("Alpha")
	a:SetOrder(order)
	a:SetDuration(duration)
	if delay and delay > 0 then a:SetStartDelay(delay) end
	a:SetFromAlpha(from)
	a:SetToAlpha(to)
	return a
end

local function splashGroup(f)
	local ag = f:CreateAnimationGroup()
	T.Try(ag, "SetToFinalAlpha", true)
	ag:SetScript("OnFinished", function()
		f:Hide()
		if f.tex then f.tex:Hide() end -- (design round 1, B) no glow or shimmer picture stays shown in the window
	end)
	return ag
end

local function buildShine(sp)
	if sp.glow then return end
	local glow = CreateFrame("Frame", nil, sp.art)
	glow:SetAllPoints(sp.art)
	T.Try(glow, "EnableMouse", false)
	glow.tex = T.Tex(glow, "badge", "ARTWORK", 2)
	glow.tex:SetAllPoints(glow)
	T.Try(glow.tex, "SetBlendMode", "ADD")
	glow.ag = splashGroup(glow)
	splashAlpha(glow.ag, 1, 0, 0, 0) -- held clear until it starts (A.FadeIn's way)
	splashAlpha(glow.ag, 2, 0, GLOW_PEAK, GLOW_IN, GLOW_DELAY)
	splashAlpha(glow.ag, 3, GLOW_PEAK, 0, GLOW_OUT)
	glow.tex:Hide()
	glow:Hide()
	sp.glow = glow
	local shine = CreateFrame("Frame", nil, sp.art)
	shine:SetPoint("TOPRIGHT", sp.art, "TOPLEFT", 0, 0) -- starts just left of the logo, its full height
	shine:SetPoint("BOTTOMRIGHT", sp.art, "BOTTOMLEFT", 0, 0)
	shine:SetWidth(SHINE_W)
	T.Try(shine, "EnableMouse", false)
	shine.tex = T.Tex(shine, "shimmer", "OVERLAY")
	shine.tex:SetAllPoints(shine)
	T.Try(shine.tex, "SetBlendMode", "ADD")
	shine.tex:SetVertexColor(1, 0.95, 0.85, 0.55)
	shine.ag = splashGroup(shine)
	splashAlpha(shine.ag, 1, 0, 0, 0)
	splashAlpha(shine.ag, 2, 0, 1, SHINE_FADE, SHINE_DELAY)
	shine.move = shine.ag:CreateAnimation("Translation")
	shine.move:SetOrder(2)
	shine.move:SetDuration(SHINE_RUN)
	shine.move:SetStartDelay(SHINE_DELAY)
	splashAlpha(shine.ag, 3, 1, 0, SHINE_FADE)
	shine.tex:Hide()
	shine:Hide()
	sp.shine = shine
end

local function stopShine(sp)
	for _, f in ipairs({ sp.glow, sp.shine }) do
		if f then
			T.Try(f.ag, "Stop")
			f:Hide()
			f.tex:Hide()
		end
	end
end

function UI.EndSplash()
	local sp = ui.splash
	if not (sp and ui.splashing) then return end
	ui.splashing = false
	ui.splashToken = (ui.splashToken or 0) + 1
	stopShine(sp) -- a click mid-splash leaves nothing glowing
	A.SlideOut(sp.art, 0, 0.3, nil, 40)
	hold("splash", 0.45)
	A.FadeOut(sp, 0.4, function() letGo("splash") end)
	local home = screens.home
	if ui.screen == "home" and home then W.Safe("splash", home.enter) end
	-- the page unfolds as the splash fades (SPEC7 2.1: always folded under the splash)
	if UI.Fold then W.Safe("fold", UI.Fold.Apply) end
	-- (3.0.0) and it counts as the page that is open: a tab picked in the same moment is another one then (its Wide button comes or goes)
	WindowMod.notePage()
end

local function startSplash()
	local sp = ui.splash
	if not sp then return end
	ui.splashed, ui.splashing = true, true
	sp:SetAlpha(1)
	sp:Show()
	A.Pop(sp.art, 0.6)
	if splashMotion() then
		A.Move(sp.caption, 0, -6, 0.4, 0.3) -- the caption slides up 6 px as it fades in (no Scale: it is text)
		buildShine(sp)
		local reach = (N(sp.art:GetWidth()) or 250) + SHINE_W -- from just left of the logo to just right of it
		sp.shine.move:SetOffset(reach, 0)
		for _, f in ipairs({ sp.glow, sp.shine }) do
			f:SetAlpha(1)
			f.tex:Show()
			f:Show()
			f.ag:Play()
		end
	else
		A.FadeIn(sp.caption, 0.4, 0.3) -- Reduce motion / effects Off: the plain fade only
	end
	local token = (ui.splashToken or 0) + 1
	ui.splashToken = token
	W.After(1.2, function()
		if ui.splashToken == token then UI.EndSplash() end
	end)
end

---------------------------------------------------------------------------
-- The phone: a handset drawn round the window (bezel, Dynamic Island, status bar, home
-- indicator). WuberFrame stays the app's screen (360 x 600), so every screen, the secure
-- overlays and the tests keep their places; the phone's parts hang outside it.
---------------------------------------------------------------------------

-- Signal bars: 4 = on the network and drivers heard, 3 = on the network and Wuber messages
-- heard, 2 = on the network and nothing heard yet, 0 = not on the network (UI.Kit onNetwork: in the
-- channel, or able to whisper whatever the channel does).
function UI.SignalBars()
	if not onNetwork() then return 0 end
	if #UI.Drivers(1) > 0 then return 4 end
	local net = type(W.net) == "table" and W.net or nil
	if net and (N(net.heard) or 0) > 0 and not (W.AskingDrivers and W.AskingDrivers()) then return 3 end -- (2.9.15: "none heard yet" while told drivers are being asked)
	return 2
end

local SIGNAL_TIP = W.LWords(function() return {
	[0] = W.L["Wuber can't send messages yet. It keeps trying by itself."],
	[2] = W.L["On Wuber's network. No drivers heard yet."],
	[3] = W.L["On Wuber's network and hearing it. No drivers online right now."],
	[4] = W.L["On Wuber's network with drivers online. Full bars."],
} end)

local HELPER_COLOUR = { none = "helperRed", stale = "helperAmber", elsewhere = "helperAmber", nolist = "helperAmber", ok = "helperGreen" }
local function helperStatus()
	return type(W.HelperStatus) == "function" and W.HelperStatus() or "mac"
end

-- "EU-PvP Alliance" (the side in the game's own words).
local function realmSide(rs, fac)
	local side = fac == "A" and (S(rawget(_G, "FACTION_ALLIANCE")) or "Alliance") or (S(rawget(_G, "FACTION_HORDE")) or "Horde")
	return rs .. " " .. side
end

-- 2.8.2: the Helper's list is loaded but is for another realm type or side (W.HelperElsewhere): say which, and what to do.
local function elsewhereTip()
	local e = type(W.HelperElsewhere) == "function" and W.HelperElsewhere() or nil
	if type(e) ~= "table" or type(e.held) ~= "table" then return nil end
	local lists = {}
	for i = 1, #e.held do lists[#lists + 1] = realmSide(e.held[i].rs, e.held[i].fac) end
	local have = table.concat(lists, ", ")
	if e.rs then
		return W.Lf("Wuber Helper is running, but its list is for %s; this character is %s.", have, realmSide(e.rs, e.fac))
			.. "\n" .. W.L["Change it in the Helper, then type /reload."] -- (the signal bars' Tooltip)
	end
	return W.Lf("Wuber Helper is running, but its list is for %s, and Wuber doesn't know this character's server type yet.", have)
		.. "\n" .. W.L["Pick your server type in Settings, or change it in the Helper."] -- (the signal bars' Tooltip)
end

local function signalTip()
	local helperTip = (W.ChannelNote and W.ChannelNote()) or SIGNAL_TIP[UI.SignalBars()] or SIGNAL_TIP[0] -- (2.8: off Wuber's channel)
	local hs = helperStatus()
	if hs == "none" then
		helperTip = helperTip .. "\n" .. W.L["Wuber Helper: not installed."]
		helperTip = helperTip .. "\n" .. W.L["It finds open drivers on every layer in seconds. Free for Windows."]
		helperTip = helperTip .. "\n" .. W.L["Get it at wuber.io/helper"]
		return helperTip
	elseif hs == "elsewhere" then
		local why = elsewhereTip()
		if why then return helperTip .. "\n" .. why end
	elseif hs == "nolist" then
		-- (2.9.0) the Helper's file is there but holds no list: never "not installed"
		helperTip = helperTip .. "\n" .. W.L["Wuber Helper is installed, but no character is ticked in it."]
		helperTip = helperTip .. "\n" .. W.L["Open the Helper from its icon by your clock, tick this character, then type /reload."]
		return helperTip
	elseif hs == "stale" then
		helperTip = helperTip .. "\n" .. W.L["Wuber Helper: installed, but not updating."]
		helperTip = helperTip .. "\n" .. W.L["Make sure it is running (look for its icon by your clock), then type /reload."]
		return helperTip
	elseif hs == "ok" then
		helperTip = helperTip .. "\n" .. W.L["Wuber Helper: working. Drivers on every layer are found in seconds."]
		helperTip = helperTip .. "\n" .. W.L["Few drivers? Click to see how Wuber finds them"]
		return helperTip
	end
	return helperTip .. "\n" .. W.L["Few drivers? Click to see how Wuber finds them"]
end

local function gameClock()
	local h, m = call(GetGameTime)
	h, m = N(h), N(m)
	if h and m then return ("%02d:%02d"):format(h % 24, m % 60) end
	local d = call(date, "%H:%M")
	return S(d) or ""
end

local function dragFrom(f)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	if not f.wuberTip then T.Tip(f, "Wuber", W.L["Drag here to move the app."]) end
	safeScript(f, "OnDragStart", function()
		ui.moving = true
		hideOverlays()
		ui.win:StartMoving() W.Fire("WINDOW_DRAG", true)
	end)
	safeScript(f, "OnDragStop", WindowMod.endDrag)
end

local function sideKey(ph, side, y, len)
	local k = T.Tex(ph, "phonekey", "BACKGROUND", -6)
	k:SetSize(4, len)
	if side == "LEFT" then
		k:SetPoint("TOPRIGHT", ph, "TOPLEFT", 1.5, -y)
	else
		k:SetPoint("TOPLEFT", ph, "TOPRIGHT", -1.5, -y)
		k:SetTexCoord(1, 0, 0, 1)
	end
	k:Hide() -- (2.9.1) the side keys stay built but never show: they read as stray strips beside the window
	return k
end

-- The fold button: shown on the pages that unfold, painted by UI.Fold (glyph, dimmed
-- when there's no room or in combat, its tip). Built left of the signal bars; (round 9, S16)
-- UI.Window then docks it in the app header, a round button left of Settings (b:Dock), so it is
-- plain to see folded and unfolded.
local FOLD_TIP = W.LWords(function() return {
	small = W.L["Not enough room to unfold. Make the game window wider or Wuber smaller (Settings > Look and size)."],
	combat = W.L["After combat"],
	-- at its default place the wide window would cover the chat box (UI.Fold)
	chat = W.L["Kept narrow so it doesn't cover your chat box."],
} end)
local function foldButton(bar, right)
	local b = CreateFrame("Button", nil, bar)
	b:SetSize(22, 18)
	b:SetPoint("RIGHT", right, "LEFT", -6, 0)
	b:RegisterForClicks("LeftButtonUp")
	b.icon = T.Tex(b, "fold", "ARTWORK")
	b.icon:SetSize(16, 16)
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.icon:SetTexCoord(0, 0.5, 0, 1)
	b.icon:SetVertexColor(T.RGB("muted"))
	local function rest(self) return self.docked and "white" or "muted" end
	-- (round 9, S16) into the app header: round, a card circle like Settings and Close. (design 2, C) on the
	-- cog's level (over the pages), 8 left of it; UI.HeadLayout then places the header's buttons that show
	function b.Dock(self, top, gear)
		self:SetParent(top)
		self:SetFrameLevel(gear:GetFrameLevel())
		self:SetSize(26, 26)
		self:ClearAllPoints()
		self:SetPoint("RIGHT", gear, "LEFT", -8, 0)
		self.bg = self.bg or T.Circle(self, 26, "card", "BACKGROUND")
		self.bg:SetPoint("CENTER", self, "CENTER")
		self.icon:SetSize(16, 16)
		self.docked = true
		self.icon:SetVertexColor(T.RGB(rest(self)))
	end
	-- glyph: "unfold" (one tall rect and an arrow) while folded, "fold" (two rects) while unfolded
	function b.Paint(self, unfolded, why)
		self.unfolded, self.why = unfolded and true or false, why
		if unfolded then self.icon:SetTexCoord(0.5, 1, 0, 1) else self.icon:SetTexCoord(0, 0.5, 0, 1) end
		-- (2.9.0) dimmed, still readable: its word keeps 4.5:1 on every look (at 0.4 it was 3.5:1)
		self:SetAlpha(why and 0.7 or 1)
		self.icon:SetVertexColor(T.RGB((self.hover and not why) and "accent" or rest(self)))
		T.RefreshTip(self)
	end
	safeScript(b, "OnEnter", function(self)
		self.hover = true
		if not self.why then self.icon:SetVertexColor(T.RGB("accent")) end
		if self.bg and not self.why then self.bg:SetVertexColor(T.RGB("hover")) end
	end)
	safeScript(b, "OnLeave", function(self)
		self.hover = nil
		self.icon:SetVertexColor(T.RGB(rest(self)))
		if self.bg then self.bg:SetVertexColor(T.RGB("card")) end
	end)
	T.Press(b, { fill = function(self) return self.bg end })
	safeScript(b, "OnClick", function()
		if UI.Fold and UI.Fold.Toggle then UI.Fold.Toggle() end
	end)
	T.Tip(b, function(self) return self.unfolded and W.L["Fold"] or W.L["Unfold"] end, function(self)
		if self.why then return FOLD_TIP[self.why] end
		return self.unfolded and W.L["Back to the phone size: one page, 360 wide."] or W.L["Show this page wide, with the map or details beside it."]
	end, "ANCHOR_BOTTOM")
	b:Hide()
	return b
end

-- (3.0.0) the status line, in units: how high it is and how far down its middle is, from the glass's top; the clock's place from
-- the left and the battery's from the right, their widths and the room between them; in the island: its height, the portal's
-- width and place, and where its words and its tag stand, with the room between those two (at least "near"). With its frame it
-- takes just the room every window of ours keeps free above the page (UI.Kit's STATUS_H and BEZEL). The approved Riding screen
-- has 5 more, all over the island: they come by themselves when that room grows
local LINE = { strip = STATUS_H + 3, y = STATUS_H - 10, clock = 28, right = 24, battery = 22, signal = 18, apart = 6, tall = 24, portal = 22, spot = 13,
	words = 27, tag = 10, gap = 22, near = 10, clear = 8 }

---------------------------------------------------------------------------
-- (3.0.0) The window as glass: what the approved Riding screen has, at any size, corner, frame and scale
---------------------------------------------------------------------------
-- One box round the window (WuberFrame) with its status line above it and its home strip below: a shadow, a dark outline, the
-- glass (its own two colours, a fine grain, a shine, the living theme's colours, the portal's light, and the shade that keeps
-- words readable), the frame, and the line of light on the frame's edge. Everything lies on whole screen pixels and is laid
-- again when the window, the interface or the screen gets another size (Glass.Shape) or the look or the theme changes
-- (Glass.Paint). Every shape comes from the shared pictures (T.ART); no picture is cut for one size of window.
-- Glass.Build(win, ph) -> glass. glass.box: the glass; glass.hull: the glass with its frame, where the mouse finds it
-- Glass.Ground(frame): the same box filled with the glass's colours but not see-through (the splash)
local Glass = {}
do
	local V3 = T.MEDIA .. "v3\\"
	local floor, max, min, huge = math.floor, math.max, math.min, math.huge
	local glass -- the window's, once built
	local s = 1 -- screen pixels in one unit of the window
	local function snap(v) return floor(v * s + 0.5) / s end
	local function line(v) return max(1, floor(v * s + 0.5)) / s end
	local function corner(r, w, h) return max(1, min(floor(r * s + 0.5), floor(min(w, h) * s / 2 + 0.01))) / s end

	-- (a piece is hidden when it has no size, its picture misses it, or its owner hides it; the game hears only of changes)
	local function seen(t)
		local on = not (t.none or t.off or t.hid)
		if t.wuberOn ~= on then
			t.wuberOn = on
			t:SetShown(on)
		end
	end
	local function place(t, host, x, y, w, h)
		t.none = w < 0.001 or h < 0.001
		seen(t)
		if t.none then return end
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", host, "TOPLEFT", x, -y)
		t:SetSize(w, h)
	end
	local function setFile(t, file, wrap)
		if t.wuberFile == file then return end
		t.wuberFile = file
		t:SetTexture(V3 .. file, wrap or "CLAMP", wrap or "CLAMP")
	end
	local function tex(host, layer, sub, file, blend, wrap)
		local t = host:CreateTexture(nil, layer, nil, sub or 0)
		if file then setFile(t, file, wrap) end
		if blend then t:SetBlendMode(blend) end
		return t
	end
	local function free(t) -- a gliding picture, and a mask, must not jump from pixel to pixel
		t:SetSnapToPixelGrid(false)
		t:SetTexelSnappingBias(0)
		return t
	end
	local function mask(host) return free(host:CreateMaskTexture()) end
	-- a plain fill, cut out of the sheet the corners are on
	local function plain(t)
		local q, n = T.SheetAt("white", 16), T.ART.sheet
		setFile(t, "corner")
		t:SetTexCoord((q.x + 4) / n, (q.x + 12) / n, (q.y + 4) / n, (q.y + 12) / n)
		return t
	end
	local function white(host, layer, sub) return plain(tex(host, layer, sub)) end

	-- two colour objects, used again and again
	local low, high
	local function gradient(t, way, r0, g0, b0, a0, r1, g1, b1, a1)
		if not low then low, high = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1) end
		low:SetRGBA(r0, g0, b0, a0)
		high:SetRGBA(r1, g1, b1, a1)
		t:SetGradient(way, low, high)
	end

	-- a round mask, and one that leaves out a round hole: the drawn picture nearest to the size on screen
	local function discMask(m, r)
		local L = T.ART.disc
		local px = 2 * r * s
		local best, square = L[1], L[2]
		for i = 1, #L, 2 do if L[i] >= px * 0.88 then best, square = L[i], L[i + 1] end end
		setFile(m, "disc_" .. best, "CLAMPTOBLACKADDITIVE")
		m:SetSize(2 * r * square / best, 2 * r * square / best)
	end
	-- need: how far from its middle the square it cuts reaches. best: which picture, as this gave it back for the same r and need
	-- (the four corners of a shape are alike)
	local function holeMask(m, r, need, best)
		local H = T.ART.hole
		if not best then
			local off
			best, off = #H - 1, huge
			for i = 1, #H, 2 do
				if r / H[i] >= need - 0.01 then
					local d = H[i] * H[i + 1] / (2 * r * s)
					if d < 1 then d = 1 / d end
					if d < off then best, off = i, d end
				end
			end
		end
		setFile(m, "hole_" .. floor(H[best] * 1000 + 0.5) .. "_" .. H[best + 1])
		m:SetSize(2 * r / H[best], 2 * r / H[best])
		return best
	end
	local function middle(m, host, x, y)
		m:ClearAllPoints()
		m:SetPoint("CENTER", host, "TOPLEFT", x, -y)
	end

	-- Pane: a box with round corners. Each picture on it is seven pieces: four corner squares, each cut by one mask that all
	-- pictures share, and three strips. on: the frame that draws it; host: the frame it is measured from; flat: its two upper
	-- corners are square (the tab strip).
	local Pane, Sheet = {}, {}
	Pane.__index, Sheet.__index = Pane, Sheet
	local function newPane(on, host, flat)
		local o = setmetatable({ on = on, host = host, flat = flat, cut = {}, all = {}, at = {} }, Pane)
		for i = flat and 3 or 1, 4 do o.cut[i] = mask(on) end
		for i = 1, 7 do o.at[i] = { 0, 0, 0, 0 } end -- left, top, right, bottom
		return o
	end
	function Pane:Picture(layer, sub, file, wrap)
		local o = setmetatable({ pane = self, hold = wrap == "REPEAT" or not file }, Sheet)
		for i = 1, 7 do
			o[i] = free(tex(self.on, layer, sub, file, nil, wrap))
			if not file then plain(o[i]) end
			if self.cut[i] then o[i]:AddMaskTexture(self.cut[i]) end
		end
		self.all[#self.all + 1] = o
		return o
	end
	function Pane:Shape(x, y, w, h, R)
		R = corner(R, w, h)
		self.x, self.y, self.w, self.h, self.R = x, y, w, h, R
		local up = self.flat and 0 or R
		local at = self.at
		local function set(i, l, t, r, b) local q = at[i] q[1], q[2], q[3], q[4] = l, t, r, b end
		set(1, x, y, x + up, y + up)
		set(2, x + w - up, y, x + w, y + up)
		set(3, x, y + h - R, x + R, y + h)
		set(4, x + w - R, y + h - R, x + w, y + h)
		set(5, x + up, y, x + w - up, y + up)
		set(6, x, y + up, x + w, y + h - R)
		set(7, x + R, y + h - R, x + w - R, y + h)
		for i, m in pairs(self.cut) do
			discMask(m, R)
			middle(m, self.host, i % 2 == 0 and x + w - R or x + R, i > 2 and y + h - R or y + R)
		end
		for _, o in ipairs(self.all) do
			o.x0 = nil -- (the next Lay is done even with the same numbers)
			for i = 1, 7 do
				local q = at[i]
				place(o[i], self.host, q[1], q[2], q[3] - q[1], q[4] - q[2])
			end
		end
	end
	function Sheet:Paint(c, a)
		self.c = c
		a = (a or c[4] or 1) * (self.k or 1)
		for i = 1, 7 do self[i]:SetVertexColor(c[1], c[2], c[3], a) end
	end
	function Sheet:Dim(k) -- k of its colour's strength (a texture has one alpha: SetAlpha would throw the colour's own away)
		self.k = k
		self:Paint(self.c)
	end
	function Sheet:Fade(a, b, solid) -- colour a at the box's top, b at its foot; solid: not see-through
		local p = self.pane
		local aa, ba = solid and 1 or a[4] or 1, solid and 1 or b[4] or 1
		for i = 1, 7 do
			local q = p.at[i]
			local k0, k1 = (q[2] - p.y) / p.h, (q[4] - p.y) / p.h
			local function m(n, k) return a[n] + (b[n] - a[n]) * k end
			gradient(self[i], "VERTICAL", m(1, k1), m(2, k1), m(3, k1), aa + (ba - aa) * k1, m(1, k0), m(2, k0), m(3, k0), aa + (ba - aa) * k0)
		end
	end
	function Sheet:SetShown(on)
		for i = 1, 7 do
			self[i].hid = not on
			seen(self[i])
		end
	end
	function Sheet:Lay(x0, y0, x1, y1) -- the picture lies over this box
		if x0 == self.x0 and y0 == self.y0 and x1 == self.x1 and y1 == self.y1 then return end
		self.x0, self.y0, self.x1, self.y1 = x0, y0, x1, y1
		local kx, ky = 1 / (x1 - x0), 1 / (y1 - y0)
		for i = 1, 7 do
			local t, q = self[i], self.pane.at[i]
			if not t.none then
				local u0, u1, v0, v1 = (q[1] - x0) * kx, (q[3] - x0) * kx, (q[2] - y0) * ky, (q[4] - y0) * ky
				t.off = not self.hold and (u1 <= 0 or u0 >= 1 or v1 <= 0 or v0 >= 1)
				seen(t)
				if not t.off then t:SetTexCoord(u0, u1, v0, v1) end
			end
		end
	end

	-- Ring: the frame, and the line of light on it. The straight runs are strips; each corner is a square cut by two round
	-- masks, its outside edge and its inside edge.
	local Ring = {}
	Ring.__index = Ring
	local function newRing(on, host, layer, sub, parts, shine)
		local o = setmetatable({ host = host, parts = parts or 1, side = { {}, {} }, bend = {}, all = {} }, Ring)
		local function piece()
			local t = white(on, layer, sub)
			o.all[#o.all + 1] = t
			return t
		end
		for i = 1, 4 do
			local c = { t = piece(), out = mask(on), cut = mask(on) }
			o.bend[i] = c
			if shine then c.glint = free(tex(on, layer, sub + 1, "glow", "ADD")) end
			for _, t in ipairs({ c.t, c.glint }) do
				t:AddMaskTexture(c.out)
				t:AddMaskTexture(c.cut)
			end
		end
		o.top, o.low = piece(), piece()
		for i = 1, o.parts do o.side[1][i], o.side[2][i] = piece(), piece() end
		if shine then
			o.run = {}
			for i = 1, 4 do o.run[i] = free(tex(on, layer, sub + 1, "glow", "ADD")) end
			o:NoGlint()
		end
		return o
	end
	-- the outside edge's box, its corner, and how thick. cuts: where the sides change piece, from the top, left and right
	function Ring:Shape(x, y, w, h, R, t, cuts)
		R = max(corner(R, w, h), t)
		self.x, self.y, self.w, self.h, self.R, self.t = x, y, w, h, R, t
		local hole
		for i = 1, 4 do
			local c, right, lower = self.bend[i], i % 2 == 0, i > 2
			for _, p in ipairs({ c.t, c.glint }) do
				p:ClearAllPoints()
				p:SetPoint("TOPLEFT", self.host, "TOPLEFT", right and x + w - R or x, -(lower and y + h - R or y))
				p:SetSize(R, R)
			end
			-- (a quarter pixel more makes the soft edges of the bend as strong as the straight runs beside it)
			discMask(c.out, R + 0.25 / s)
			hole = holeMask(c.cut, max(1 / s, R - t - 0.25 / s), R, hole)
			middle(c.out, self.host, right and x + w - R or x + R, lower and y + h - R or y + R)
			middle(c.cut, self.host, right and x + w - R or x + R, lower and y + h - R or y + R)
		end
		place(self.top, self.host, x + R, y, w - 2 * R, t)
		place(self.low, self.host, x + R, y + h - t, w - 2 * R, t)
		for side = 1, 2 do
			local from = y + R
			for i = 1, self.parts do
				local to = i < self.parts and max(from, min(y + h - R, snap(cuts[side][i]))) or y + h - R
				local p = self.side[side][i]
				place(p, self.host, side == 1 and x or x + w - t, from, t, to - from)
				p.from, p.to = from, to
				from = to
			end
		end
		if self.run then
			local function strip(p, l, top, wide, tall)
				p:ClearAllPoints()
				p:SetPoint("TOPLEFT", self.host, "TOPLEFT", l, -top)
				p:SetSize(max(0.001, wide), max(0.001, tall))
			end
			strip(self.run[1], x + R, y, w - 2 * R, t)
			strip(self.run[2], x + w - t, y + R, t, h - 2 * R)
			strip(self.run[3], x + R, y + h - t, w - 2 * R, t)
			strip(self.run[4], x, y + R, t, h - 2 * R)
		end
	end
	function Ring:Paint(c, a) for _, t in ipairs(self.all) do t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end end
	function Ring:SetShown(on)
		for _, t in ipairs(self.all) do
			t.hid = not on
			seen(t)
		end
	end
	-- The line of light: bright at the top left, faint down the sides, the theme's accent at the foot, on a slant of 165 degrees
	local SX, SY, STOPS = 0.25882, 0.96593, { 0, 0.28, 0.62, 1 }
	local FADE = { 1, 0.26, 0.14, 0.88 } -- of the look's own strength (win.edgeLight), at the stops
	local cuts = { {}, {} }
	local function lineCuts(x, y, w, h)
		local L = w * SX + h * SY
		for side = 1, 2 do
			local px = (side == 1 and -w or w) / 2
			for i = 1, 2 do cuts[side][i] = y + h / 2 + ((STOPS[i + 1] - 0.5) * L - px * SX) / SY end
		end
		return cuts
	end
	function Ring:PaintLine(light, foot)
		local x, y, w, h, R = self.x, self.y, self.w, self.h, self.R
		local L = w * SX + h * SY
		local function at(px, py)
			local p = max(0, min(1, ((px - x - w / 2) * SX + (py - y - h / 2) * SY) / L + 0.5))
			for i = 1, 3 do
				if p <= STOPS[i + 1] then
					local k = (p - STOPS[i]) / (STOPS[i + 1] - STOPS[i])
					local a = FADE[i] + (FADE[i + 1] - FADE[i]) * k
					local m = i == 3 and min(1, k * FADE[4] / max(a, 0.001)) or 0 -- (colours are mixed by how much of each shows)
					return light[1] + (foot[1] - light[1]) * m, light[2] + (foot[2] - light[2]) * m, light[3] + (foot[3] - light[3]) * m, a * light[4]
				end
			end
		end
		local function run(t, x0, y0, x1, y1)
			local r, g, b, a = at(x0, y0)
			local r1, g1, b1, a1 = at(x1, y1)
			gradient(t, "VERTICAL", r1, g1, b1, a1, r, g, b, a)
		end
		for i, t in ipairs({ self.top, self.low }) do
			local py = i == 1 and y or y + h
			local r, g, b, a = at(x + R, py)
			local r1, g1, b1, a1 = at(x + w - R, py)
			gradient(t, "HORIZONTAL", r, g, b, a, r1, g1, b1, a1)
		end
		for i = 1, 4 do
			local px = i % 2 == 0 and x + w - R * 0.3 or x + R * 0.3
			local py = i > 2 and y + h - R or y
			run(self.bend[i].t, px, py, px, py + R)
		end
		for side = 1, 2 do
			local px = side == 1 and x or x + w
			for i = 1, self.parts do
				local t = self.side[side][i]
				run(t, px, t.from, px, t.to)
			end
		end
	end
	-- a spot of light round (bx, by) that shows on the line only: the picture slides inside each piece, nothing is made
	local function slide(p, l, top, wide, tall, bx, by, k)
		local u, v = (l - bx) * k + 0.5, (top - by) * k + 0.5
		local on = u < 1 and v < 1 and u + wide * k > 0 and v + tall * k > 0
		if p.wuberOn ~= on then
			p.wuberOn = on
			p:SetShown(on)
		end
		if on then p:SetTexCoord(u, u + wide * k, v, v + tall * k) end
	end
	function Ring:Glint(bx, by, size)
		local x, y, w, h, R, t = self.x, self.y, self.w, self.h, self.R, self.t
		local k = 1 / size
		slide(self.run[1], x + R, y, w - 2 * R, t, bx, by, k)
		slide(self.run[2], x + w - t, y + R, t, h - 2 * R, bx, by, k)
		slide(self.run[3], x + R, y + h - t, w - 2 * R, t, bx, by, k)
		slide(self.run[4], x, y + R, t, h - 2 * R, bx, by, k)
		for i = 1, 4 do slide(self.bend[i].glint, i % 2 == 0 and x + w - R or x, i > 2 and y + h - R or y, R, R, bx, by, k) end
	end
	function Ring:PaintGlint(c, a, add) -- (added light cannot be seen on white: there it is laid over)
		for i = 1, 4 do
			for _, p in ipairs({ self.run[i], self.bend[i].glint }) do
				p:SetBlendMode(add and "ADD" or "BLEND")
				p:SetVertexColor(c[1], c[2], c[3], a)
			end
		end
	end
	function Ring:NoGlint()
		for i = 1, 4 do
			for _, p in ipairs({ self.run[i], self.bend[i].glint }) do
				p.wuberOn = false
				p:Hide()
			end
		end
	end

	-- Shadow: soft, only outside the edge (the glass is see-through). Per corner one square inside the bend, cut by a hole mask,
	-- and two strips outside it; between them four long pieces.
	local Shadow = {}
	Shadow.__index = Shadow
	local OUT, IN, DROP, SPAN = 66, 110, 16, 176 -- reach outside, reach along the edge, how far it falls, the picture's width
	local function newShadow(on, host, layer, sub)
		local o = setmetatable({ host = host, all = {} }, Shadow)
		for i = 1, 16 do o.all[i] = tex(on, layer, sub, "shadow") end
		for i = 1, 4 do
			o.all[i].cut = mask(on)
			o.all[i]:AddMaskTexture(o.all[i].cut)
		end
		return o
	end
	function Shadow:Shape(x, y, w, h, R)
		R = corner(R, w, h)
		local drop, out, far = snap(DROP), snap(OUT), min(snap(IN), snap(w / 2))
		-- the two halves of a side meet where both show the same shade
		local topDeep, lowDeep = snap(IN + DROP), snap(IN - DROP)
		if topDeep + lowDeep > h then topDeep = min(h, snap(h / 2) + drop) lowDeep = h - topDeep end
		local hole
		for i = 1, 4 do
			local right, lower = i % 2 == 0, i > 2
			local reach, fall = lower and out + drop or out - drop, lower and drop or -drop
			local function piece(t, x0, y0, x1, y1) -- counted inwards from this corner
				place(t, self.host, right and x + w - x1 or x + x0, lower and y + h - y1 or y + y0, x1 - x0, y1 - y0)
				local u0, u1 = (x0 + OUT) / SPAN, min(1, (x1 + OUT) / SPAN)
				local v0, v1 = max(0, (y0 + fall + OUT) / SPAN), min(1, (y1 + fall + OUT) / SPAN)
				if right then u0, u1 = u1, u0 end
				if lower then v0, v1 = v1, v0 end
				t:SetTexCoord(u0, u1, v0, v1)
			end
			local c = self.all[i]
			piece(c, 0, 0, R, R)
			piece(self.all[4 + i], 0, -reach, right and min(far, w - far) or far, 0)
			piece(self.all[8 + i], -out, -reach, 0, lower and lowDeep or topDeep)
			hole = holeMask(c.cut, R, R, hole)
			middle(c.cut, self.host, right and x + w - R or x + R, lower and y + h - R or y + R)
		end
		local e, M = 0.999, self.all
		place(M[13], self.host, x + far, y - (out - drop), w - 2 * far, out - drop)
		place(M[14], self.host, x + far, y + h, w - 2 * far, out + drop)
		place(M[15], self.host, x - out, y + topDeep, out, h - topDeep - lowDeep)
		place(M[16], self.host, x + w, y + topDeep, out, h - topDeep - lowDeep)
		M[13]:SetTexCoord(e, e, 0, (OUT - DROP) / SPAN)
		M[14]:SetTexCoord(e, e, (OUT + DROP) / SPAN, 0)
		M[15]:SetTexCoord(0, OUT / SPAN, e, e)
		M[16]:SetTexCoord(OUT / SPAN, 0, e, e)
	end
	function Shadow:Paint(c, a) for i = 1, 16 do self.all[i]:SetVertexColor(c[1], c[2], c[3], a) end end

	-- Bloom: the walking light's soft glow on the world beside the window, never behind the glass (nothing may move under words):
	-- four strips outside the edge, and the four corner squares, cut by the shadow's own hole masks.
	local Bloom = {}
	Bloom.__index = Bloom
	local function newBloom(on, host, shadow, layer, sub)
		local o = setmetatable({ host = host }, Bloom)
		for i = 1, 8 do
			o[i] = free(tex(on, layer, sub, "glow"))
			o[i].at = { 0, 0, 0, 0 }
			if i <= 4 then o[i]:AddMaskTexture(shadow.all[i].cut) end
		end
		o:Hide()
		return o
	end
	function Bloom:Shape(x, y, w, h, R, out)
		R, out = corner(R, w, h), snap(out)
		local function set(i, l, t, wide, tall)
			local p = self[i]
			local q = p.at
			q[1], q[2], q[3], q[4] = l, t, wide, tall
			p:ClearAllPoints()
			p:SetPoint("TOPLEFT", self.host, "TOPLEFT", l, -t)
			p:SetSize(wide, tall)
		end
		for i = 1, 4 do set(i, i % 2 == 0 and x + w - R or x, i > 2 and y + h - R or y, R, R) end
		set(5, x - out, y - out, w + 2 * out, out)
		set(6, x - out, y + h, w + 2 * out, out)
		set(7, x - out, y, out, h)
		set(8, x + w, y, out, h)
	end
	function Bloom:At(bx, by, size)
		for i = 1, 8 do
			local q = self[i].at
			slide(self[i], q[1], q[2], q[3], q[4], bx, by, 1 / size)
		end
	end
	function Bloom:Paint(c, a) for i = 1, 8 do self[i]:SetVertexColor(c[1], c[2], c[3], a) end end
	function Bloom:Hide()
		for i = 1, 8 do
			self[i].wuberOn = false
			self[i]:Hide()
		end
	end

	-- What a sign of the status line is on screen: drawn pixel for pixel, nearest to units wide. -> its width and height
	function Glass.Sign(t, kind, units, share)
		local q, n = T.SheetAt(kind, floor(units * s + 0.5)), T.ART.sheet
		setFile(t, "glyph")
		share = share or 1
		t:SetTexCoord(q.x / n, (q.x + q.w * share) / n, q.y / n, (q.y + q.h) / n)
		t:SetSize(q.w * share / s, q.h / s)
		return q.w / s, q.h / s
	end
	Glass.Snap, Glass.Line = snap, line
	function Glass.Even(v) return max(2, 2 * floor(v * s / 2 + 0.5)) / s end

	-- how much of the window's own picture stands above WuberFrame: the status line, or in a look without one just what the
	-- round corners need, so that no page's square corner stands out beside them
	local function lineHeight(R, fr)
		if T.Look("clock") or T.Look("island") ~= "off" then return LINE.strip end
		local bend = fr + 0.75
		if R <= bend then return 0 end
		return min(LINE.strip, math.ceil(R - math.sqrt(R * R - (R - bend) * (R - bend))))
	end

	-- the walking light: seconds for a round, how wide, how wide its glow round the window, how strong both are, seconds to grow
	local SHINE = { round = 9, size = 240, bloom = 190, strength = 0.75, soft = 0.20, rise = 1.5 }
	-- the outline and the grain: the same in every look
	local OUTLINE = { dark = { 8 / 255, 5 / 255, 24 / 255, 0.50 }, light = { 60 / 255, 40 / 255, 110 / 255, 0.30 } }
	-- where the portal of a page stands, down from WuberFrame's top, and how strong its light is on a page that has none. (Words
	-- keep 100 units from the middle of a full one, tests/v3_foundation/glass_table_test.lua; at half its strength they may lie
	-- anywhere on it)
	local HALO = { x = 180, y = 134, r = 220 * 128 / 127, rest = 0.5 }

	-- The dark layer under the words (the look's text.shade) is one even layer, as words can stand anywhere on a page. A page with
	-- a portal says where it has none (Glass.Halo, from and to): there, over the whole width, the layer thins out to nothing and
	-- comes back, so the portal's light and the moving colours are as strong as on the approved Riding screen. Up to its first and
	-- from its last unit the layer is whole. out, back: how much of that place it takes to go and to come; least: a lower one is left dark
	local CLEAR = { out = 0.45, back = 0.35, least = 60 }
	local function paintClear(g)
		local c = g.clear and g.shade.c
		if c then for _, t in ipairs(g.clear) do t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end end
	end
	local function layClear(g)
		local at, p, mid = g.haloAt, g.pane, g.shade[6]
		local top, foot = p.at[6][2], p.at[6][4] -- (between the round corners)
		local from = at.from and max(top, min(foot, snap(at.from + g.top)))
		local to = from and at.to and max(from, min(foot, snap(at.to + g.top)))
		local on = to ~= nil and to - from >= CLEAR.least
		if mid.hid ~= on then
			mid.hid = on
			seen(mid)
		end
		if on and not g.clear then
			local a, b = p.on:CreateTexture(nil, "ARTWORK", nil, 2), p.on:CreateTexture(nil, "ARTWORK", nil, 2)
			setFile(a, "fade")
			setFile(b, "fade")
			a:SetTexCoord(0, 1, 1, 0)
			g.clear = { white(p.on, "ARTWORK", 2), a, b, white(p.on, "ARTWORK", 2) }
			paintClear(g)
		end
		if not g.clear then return end
		local x, w = p.at[6][1], on and p.at[6][3] - p.at[6][1] or 0
		if not on then from, to = top, top end
		local gone, comes = snap(from + (to - from) * CLEAR.out), snap(to - (to - from) * CLEAR.back)
		place(g.clear[1], p.host, x, top, w, from - top)
		place(g.clear[2], p.host, x, from, w, gone - from)
		place(g.clear[3], p.host, x, comes, w, to - comes)
		place(g.clear[4], p.host, x, to, w, foot - to)
	end

	local function layHalo(g)
		local at = g.haloAt
		local x, y = at.x, at.y + g.top
		g.halo:Lay(x - HALO.r, y - HALO.r, x + HALO.r, y + HALO.r)
	end

	-- the whole glass with its frame stays on the screen when the window is dragged, in every look. Not in a fight (the window
	-- holds places of buttons that cast): then once it is over
	local function keepOn(g)
		local side, up, low = g.fr, g.top + g.fr, HOME_H + g.fr
		if KitMod.inCombat() and g.keepUp or g.keepSide == side and g.keepUp == up and g.keepLow == low then return end
		g.keepSide, g.keepUp, g.keepLow = side, up, low
		ui.win:SetClampRectInsets(-side, side, up, -low)
	end

	-- every edge, for the look, the window's size and the screen's own pixels
	function Glass.Shape(force)
		local g, win = glass, ui.win
		if not g then return end
		local scale = T.PixelScale(win)
		s = scale
		local fr = snap(T.Look("frame"))
		local top = snap(lineHeight(T.Look("corner"), T.Look("frame")))
		local w = snap(N(win:GetWidth()) or WIN_W)
		local h = snap(top + (N(win:GetHeight()) or KitMod.WinH()) + HOME_H)
		local R = corner(T.Look("corner"), w, h)
		if not force and g.s == scale and g.fr == fr and g.top == top and g.w == w and g.h == h and g.R == R then return end
		g.s, g.fr, g.top, g.w, g.h, g.R = scale, fr, top, w, h, R
		local px = 1 / s
		g.box:SetPoint("TOPLEFT", win, "TOPLEFT", g.dx, top + g.dy)
		g.box:SetSize(w, h)
		g.hull:SetPoint("TOPLEFT", g.box, "TOPLEFT", -fr, fr)
		g.hull:SetPoint("BOTTOMRIGHT", g.box, "BOTTOMRIGHT", fr, -fr)
		keepOn(g)

		-- (under a frame the glass goes on for one pixel, so no light comes through between the two)
		local over = fr > 0 and px or 0
		g.pane:Shape(-over, -over, w + 2 * over, h + 2 * over, R + over)
		layClear(g)
		g.grain:Lay(0, 0, 128 * px, 128 * px)
		-- the shine: an ellipse of light from near the top left corner
		local rx, ry = w * 0.84 * 128 / 127, h * 0.322 * 128 / 127
		g.sheen:Lay(w * 0.08 - rx, -ry, w * 0.08 + rx, ry)
		layHalo(g)
		if g.living then g.living:Shape(-over, -over, w + 2 * over, h + 2 * over, R + over) end
		for _, p in ipairs(g.grounds) do p:Shape(-over, -over, w + 2 * over, h + 2 * over, R + over) end
		for _, p in ipairs(g.shapes) do p:Shape(-over, -over, w + 2 * over, h + 2 * over, R + over) end
		local foot = snap(HOME_H + (UI.TABBAR_H or 56))
		g.foot:Shape(-over, h - foot, w + 2 * over, foot + over, R + over)

		-- the frame lies round the glass, the line of light on its outside edge (without a frame: on the glass)
		g.shadow:Shape(-fr, -fr, w + 2 * fr, h + 2 * fr, R + fr)
		g.bloom:Shape(-fr, -fr, w + 2 * fr, h + 2 * fr, R + fr, SHINE.bloom / 2)
		g.outline:Shape(-fr - px, -fr - px, w + 2 * fr + 2 * px, h + 2 * fr + 2 * px, R + fr + px, px)
		if fr > 0 then g.frame:Shape(-fr, -fr, w + 2 * fr, h + 2 * fr, R + fr, fr) end
		g.frame:SetShown(fr > 0)
		g.light:Shape(-fr, -fr, w + 2 * fr, h + 2 * fr, R + fr, line(1.4), lineCuts(-fr, -fr, w + 2 * fr, h + 2 * fr))
		-- (a gradient goes on with its piece: these two are the colours that depend on the shape)
		g.base:Fade(T.Look("win.top"), T.Look("win.low"))
		for _, p in ipairs(g.grounds) do p.fill:Fade(T.Look("win.top"), T.Look("win.low"), true) end
		g.light:PaintLine(T.Look("win.edgeLight"), T.C.accent)
		if Mod.layLine then Mod.layLine(ui.phone) end
	end

	local function relight()
		glass.halo:Paint(glass.haloC, glass.haloC[4] * glass.haloAt.k)
		paintClear(glass)
	end

	function Glass.Paint()
		local g = glass
		if not g then return end
		g.fresh = ui.win:IsVisible() or nil -- (see Glass.Stand)
		local light = T.IsLight()
		g.grain:Paint(T.Look("win.edgeLight"), light and 0 or T.Look("win.grain"))
		g.sheen:Paint(T.Look("win.sheen"))
		g.haloC = T.Look("win.halo")
		g.shade:Paint(T.Look("text.shade"))
		relight()
		g.foot.fill:Paint(T.Look("tabbar.fill"))
		g.shadow:Paint(T.Look("win.shadow"), T.Look("win.shade"))
		g.outline:Paint(light and OUTLINE.light or OUTLINE.dark)
		g.frame:Paint(T.Look("win.edge"))
		local a = T.C.accent
		local hot = light and a or { a[1] + (1 - a[1]) * 0.6, a[2] + (1 - a[2]) * 0.6, a[3] + (1 - a[3]) * 0.6 }
		g.light:PaintGlint(hot, SHINE.strength, not light)
		g.bloom:Paint(a, SHINE.strength * SHINE.soft)
		-- (the drifting colours are made with the first living theme: a plain one builds nothing for them)
		local M = W.FX and W.FX.Motion
		if g.living == nil and T.IsLiving() and M and type(M.LivingGlass) == "function" then
			local ok, living = pcall(M.LivingGlass, ui.win, { from = g.box, strength = T.Look("win.living") })
			g.living = ok and living or false
			if not ok then W.Error("living glass", living) end
		elseif g.living then -- (as strong as the sum for readable words says, in this look and theme)
			g.lives.strength = T.Look("win.living")
			M.LivingGlass(ui.win, g.lives)
		end
		Glass.Shape(true)
	end

	-- The shine that walks round the frame: only with Effects on Full. It takes nine seconds for a round and is one script, which
	-- runs only while something may move here (T.MayMove): hidden, in a fight, with Reduce motion or a living theme's Intensity on
	-- Off: none. It begins as a point and grows (its strength never changes: under a window that fades in the game would not draw
	-- that).
	local function walk(_, elapsed)
		local g = glass
		local r = g.light
		g.shineA = min(1, (g.shineA or 0) + elapsed / SHINE.rise)
		g.shineK = ((g.shineK or 0) + elapsed / SHINE.round) % 1
		local w, h = r.w, r.h
		local d = g.shineK * 2 * (w + h)
		local x, y
		if d < w then x, y = r.x + d, r.y
		elseif d < w + h then x, y = r.x + w, r.y + d - w
		elseif d < 2 * w + h then x, y = r.x + 2 * w + h - d, r.y + h
		else x, y = r.x, r.y + 2 * (w + h) - d end
		local k = max(0.05, g.shineA * (2 - g.shineA))
		r:Glint(x, y, SHINE.size * k)
		g.bloom:At(x, y, SHINE.bloom * k)
		g.shining = true
	end
	local function rest(g)
		if g.walks then
			g.walks = nil
			g.edge:SetScript("OnUpdate", nil)
		end
		if g.shining then
			g.shining, g.shineA = nil, 0
			g.bloom:Hide()
			g.light:NoGlint()
		end
	end
	function Glass.Move(fight)
		local g = glass
		if not g then return end
		local still = W.db and W.db.particleIntensity == "off"
		local live = ui.phone.island and ui.phone.island.live
		if live and g.portalStill ~= still then -- (the rest it asks itself)
			g.portalStill = still
			if still then live:Stop() else live:Play() end
		end
		if not fight and not still and T.MayMove(g.edge) == "full" then
			if not g.walks then
				g.walks = true
				safeScript(g.edge, "OnUpdate", walk)
			end
		else
			rest(g)
		end
	end

	-- The glass on whole screen pixels: half a pixel beside them every edge would be soft. At Wuber's own place the window moves,
	-- by less than a pixel, and its anchor stays the same kind; never in a fight (it holds the buttons that cast). A place the
	-- player chose is never moved, not by a hair: there, and in a fight, only the picture moves.
	function Glass.Settle()
		local g, win = glass, ui.win
		if not g or ui.moving then return end
		Glass.Shape()
		local l, t = N(win:GetLeft()), N(win:GetTop())
		if not (l and t) then return end
		local dx, dy = snap(l) - l, snap(t) - t
		local p, rel, rp, x, y = win:GetPoint(1)
		if (math.abs(dx) * s >= 0.02 or math.abs(dy) * s >= 0.02) and not (W.db and W.db.pos) and not KitMod.inCombat()
			and win:GetNumPoints() == 1 and p and N(x) and N(y) then
			win:SetPoint(p, rel, rp, x + dx, y + dy)
			dx, dy = 0, 0
		end
		g.dx, g.dy = dx, dy
		g.box:SetPoint("TOPLEFT", win, "TOPLEFT", dx, g.top + dy)
	end

	-- The window stands (UI.Window calls this): what was asked while it faded in, the game did not draw. The portal's light once
	-- more as it was last asked for, and the whole glass when it got another look or theme meanwhile.
	function Glass.Stand()
		if not glass then return end
		if glass.fresh then Glass.Paint() else relight() end
		glass.fresh = nil
	end

	-- the portal's light lies on the glass where a page's portal stands: x, y from WuberFrame's top left, k its strength (1: words
	-- keep 100 units from its middle). from, to: between these two heights, down from the same top, the page has no words at all, on
	-- its whole width: there the dark layer behind the words is taken away (without them it is even, and words may stand anywhere).
	-- No numbers: as on a page without a portal. Makes nothing (but four pictures for the first place without words), so a page may
	-- move it in every frame. false: this window has no glass.
	function Glass.Halo(x, y, k, from, to)
		local g = glass
		if not g then return false end
		local at = g.haloAt
		at.x, at.y = N(x) or HALO.x, N(y) or HALO.y
		layHalo(g)
		from, to = N(from), N(to)
		if from ~= at.from or to ~= at.to then
			at.from, at.to = from, to
			layClear(g)
		end
		k = max(0, min(1.5, N(k) or N(x) and 1 or HALO.rest))
		if math.abs(k * g.haloC[4] - at.k * g.haloC[4]) >= 0.002 or k == 0 then -- (a smaller step can't be seen)
			at.k = k
			g.halo:Paint(g.haloC, g.haloC[4] * k)
		end
		return true
	end

	function Glass.Ground(frame)
		local g = glass
		if not g then return nil end
		local host = CreateFrame("Frame", nil, frame)
		host:SetAllPoints(g.box)
		host:SetFrameLevel(frame:GetFrameLevel())
		local p = newPane(host, host)
		p.fill = p:Picture("BACKGROUND", 0)
		g.grounds[#g.grounds + 1] = p
		Glass.Shape(true)
		return host
	end

	-- (3.0.0) a sheet's dim ends at the window's top: over it the status line stayed bright, with a hard edge across the phone. This lays the
	-- same dim on the glass there, as wide as the sheet and under the line's words. k: how dark now; nil or 0: gone (T.Sheet says so)
	function Glass.Veil(sheet, k)
		local g, win = glass, ui.win
		if not g then return end
		local v = g.veil
		k = N(k) or 0
		if k <= 0 then
			if v and v.by == sheet then v.by = nil v:Hide() end
			return
		end
		local top, left, x, over = N(sheet:GetTop()), N(sheet:GetLeft()), N(win:GetLeft()), N(win:GetTop())
		if not (top and left and x and over) or math.abs(top - over) > 2 then return end -- (a sheet further down, under a page's header)
		if not v then
			v = CreateFrame("Frame", nil, win)
			v:SetFrameLevel(win:GetFrameLevel() + 84)
			v:EnableMouse(false)
			T.Try(v, "SetClipsChildren", true)
			v.noEdgeFade = "the dim over the status line, cut on purpose" -- not a list (S6's check skips it)
			local pane = CreateFrame("Frame", nil, v)
			pane:SetAllPoints(g.box)
			local p = newPane(pane, pane)
			p.fill = p:Picture("BACKGROUND", 0)
			v.fill, g.veil = p.fill, v
			g.shapes[#g.shapes + 1] = p
			Glass.Shape(true)
		end
		v.by = sheet
		v:SetPoint("BOTTOMLEFT", win, "TOPLEFT", left - x, 0)
		v:SetSize(math.max(1, N(sheet:GetWidth()) or 1), g.top + 4)
		v.fill:Paint(T.Look("sheet.dim"))
		v:SetAlpha(math.min(1, k))
		v:Show()
	end

	function Glass.Build(win, ph)
		local function frame(at)
			local f = CreateFrame("Frame", nil, win)
			f:SetFrameLevel(win:GetFrameLevel() + at)
			f:EnableMouse(false)
			return f
		end
		local g = { grounds = {}, shapes = {}, lives = {}, dx = 0, dy = 0, haloAt = { x = HALO.x, y = HALO.y, k = HALO.rest } }
		-- (two frames that only measure: the window's own textures are the glass, so it lies under every page)
		g.box, g.hull = frame(1), frame(1)
		-- under the glass, seen only outside it
		g.shadow = newShadow(win, g.box, "BACKGROUND", -8)
		g.bloom = newBloom(win, g.box, g.shadow, "BACKGROUND", -7)
		g.outline = newRing(win, g.box, "BACKGROUND", -6)
		-- the glass, in this order. (BORDER 1 to 3: the living theme's colours)
		g.pane = newPane(win, g.box)
		g.base = g.pane:Picture("BACKGROUND", -5)
		g.grain = g.pane:Picture("BACKGROUND", -4, "grain", "REPEAT")
		g.sheen = g.pane:Picture("BACKGROUND", -3, "fall")
		g.halo = g.pane:Picture("ARTWORK", 0, "fall")
		g.shade = g.pane:Picture("ARTWORK", 2)
		-- the tab strip's fill, down to the glass's foot; the window fades it with the strip (UI.Window, barAt)
		g.foot = newPane(win, g.box, true)
		g.foot.fill = g.foot:Picture("ARTWORK", 3)
		-- over every page
		g.edge = frame(85)
		g.edge:SetAllPoints(g.box)
		g.frame = newRing(g.edge, g.box, "ARTWORK", 0)
		g.light = newRing(g.edge, g.box, "ARTWORK", 2, 3, true)
		glass = g
		ph.glass = g
		Glass.Paint()
		T.OnTheme(g, function() W.Safe("glass", Glass.Paint) end) -- (another look comes here too)
		win:HookScript("OnSizeChanged", function() W.Safe("glass", Glass.Shape) end)
		win:HookScript("OnShow", function()
			W.Safe("glass", Glass.Settle)
			W.Safe("glass", Glass.Shape)
			Glass.Move()
		end)
		g.edge:HookScript("OnHide", function() Glass.Move() end)
		Glass.Move()
		return g
	end
	W.On("PLAYER_REGEN_DISABLED", function() Glass.Move(true) end)
	W.On("PLAYER_REGEN_ENABLED", function()
		W.After(0, Glass.Move)
		if glass then keepOn(glass) end
	end)
	W.Listen("SETTINGS", function()
		if glass then
			W.Safe("glass", Glass.Shape)
			Glass.Move()
		end
	end)
	W.Listen("WINDOW_DRAG", function(on) if not on then W.Safe("glass", Glass.Settle) end end)
	W.Listen("RESIZE", function() W.Safe("glass", Glass.Settle) end) -- (another height: a window held by its middle moved its top)
	local function screenChanged()
		W.After(0, function()
			W.Safe("glass", Glass.Settle)
			W.Safe("glass", Glass.Shape)
		end)
	end
	W.On("UI_SCALE_CHANGED", screenChanged)
	W.On("DISPLAY_SIZE_CHANGED", screenChanged)
end
Mod.Glass = Glass
UI.Halo = Glass.Halo
UI.SheetTop = Glass.Veil

-- the island of the 2.9 handset
local function oldIsland(isl)
	isl.fill = T.PillFill(isl, { 0, 0, 0, 1 }, ISLAND_H, "ARTWORK", 0)
	isl.lens = T.Circle(isl, 8, { 0.07, 0.06, 0.13, 1 }, "OVERLAY")
	isl.lens:SetPoint("RIGHT", isl, "RIGHT", -7, 0)
	isl.glint = T.Circle(isl, 3, { 0.36, 0.33, 0.62, 0.7 }, "OVERLAY")
	isl.glint:SetPoint("CENTER", isl.lens, "CENTER", -1, 1)
	-- a ride under way: a little violet light in the island (a live activity)
	isl.live = T.Circle(isl, 6, "glow", "OVERLAY")
	isl.live:SetPoint("LEFT", isl, "LEFT", 9, 0)
	isl.live:Hide()
	-- (Design 2 B) the live pill: while a ride runs it grows and says the state (violet) and the step or price (gold)
	isl.words = CreateFrame("Frame", nil, isl)
	isl.words:SetAllPoints(isl)
	isl.state = T.Text(isl.words, "caption", "accent", "LEFT", "medium")
	isl.state:SetPoint("LEFT", isl, "LEFT", PILL_LEFT, 0)
	isl.step = T.Text(isl.words, "caption", "gold", "RIGHT", "medium")
	isl.step:SetPoint("RIGHT", isl, "RIGHT", -PILL_RIGHT, 0)
end

-- the 2.9 handset, with the pictures of 2.9
local function oldHandset(win, ph, base)
	-- under everything (the window's own textures): a soft drop shadow and a faint violet glow
	-- (22 px out at the sides; the top corners come 6 px down and the bottom corners 6 px up, so
	-- the shadow reaches 16 px above and 16 px below the handset: G62, no smudge at the bottom)
	win.shadow = T.NineSlice(win, "shadow", 40, 31 / 64, "BACKGROUND", -8, 22, ph)
	win.shadow:SetColor({ 0, 0, 0, 0.75 })
	for _, t in pairs(win.shadow.parts) do
		local p, rel, rp, x, y = t:GetPoint(1)
		if p and rel == ph then
			local dy = (p:sub(1, 3) == "TOP") and -6 or 6
			t:SetPoint(p, rel, rp, x, (y or 0) + dy)
		end
	end
	win.aura = T.NineSlice(win, "edge", 44, 0.4, "BACKGROUND", -7, 14, ph)
	win.aura:SetColor("accent", 0.22)
	-- the screen: the night gradient from the top of the status bar to the bottom of the home
	-- strip, its corners as round as the bezel's (nothing may show outside the handset)
	-- (three slices: a left cap, a middle that stretches and a right cap, so the window can
	-- unfold to WIDE_W without stretching the corners; folded it draws as the one texture did)
	win.slices = threeSlice(win.bg, win, T.MEDIA .. "screen", "BACKGROUND", -4, 504 / 512, 0, 898 / 1024, STATUS_H, -HOME_H)
	-- Home's bottom sheet carries on under the home indicator (shown with Home)
	local sheetEnd = CreateFrame("Frame", nil, win)
	sheetEnd:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, 90)
	sheetEnd:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, -HOME_H)
	ph.sheetEnd = T.NineSlice(win, "rounded", 43, 0.25, "BACKGROUND", -3, 0, sheetEnd)
	ph.sheetEnd:SetColor("panel")
	-- (2.9.1 RC) solid, as the Home sheet over it now is (Glass lays the skin's layers on the sheet, not through it)
	ph.sheetEnd:SetShown(false)

	-- the bezel: over the screen's corners (it rounds whatever is drawn under them)
	local bezel = CreateFrame("Frame", nil, win)
	bezel:SetAllPoints(ph)
	bezel:SetFrameLevel(base + 85)
	bezel:EnableMouse(false)
	ph.bezel = bezel
	ph.ring = T.NineSlice(bezel, "phone", 56, 112 / 256, "ARTWORK", 0)
	ph.ring.parts.M:Hide()
	ph.ring:SetColor({ 1, 1, 1, 1 })
	-- (2.9.0) a living skin paints only inside the screen (FX.Living.Motion AttachPhoneArt and ArtSpot); the handset
	-- stays the default phone. (19 Dec, the maintainer: "The edge of the phone needs to be crisp.") Nothing coloured
	-- round the handset under a skin: the aura above takes the skin's accent, so it is hidden while a skin is on and
	-- only the black shadow is left outside the outline.
	-- (the painted look is made on the first living skin only: the default look builds and binds nothing for it)
	function ph.paintArt()
		local FXM = W.FX and W.FX.Motion
		local skinned = FXM and type(FXM.PhoneSkin) == "function" and FXM.PhoneSkin(T.activeTheme) ~= nil
		win.aura:SetShown(not skinned)
		if ph.art then
			if type(ph.art.Refresh) == "function" then pcall(ph.art.Refresh, ph.art) end
			return
		end
		if not FXM or type(FXM.AttachPhoneArt) ~= "function" then return end
		if not skinned then return end
		local okArt, art = pcall(FXM.AttachPhoneArt, win, ph)
		if okArt then ph.art = art end
	end
	ph.paintArt()
	-- side keys: action button and volume on the left, power on the right
	ph.keys = {
		sideKey(ph, "LEFT", 112, 24), sideKey(ph, "LEFT", 158, 48), sideKey(ph, "LEFT", 214, 48),
		sideKey(ph, "RIGHT", 172, 76),
	}
end

local function buildPhone(win)
	local base = win:GetFrameLevel()
	local glassy = T.HasArt() -- (3.0.0) the pictures are there: the window is glass
	-- the handset's outline, for anchoring: the screen plus status bar, home strip and bezel
	local ph = CreateFrame("Frame", nil, win)
	ph:SetPoint("TOPLEFT", win, "TOPLEFT", -BEZEL, STATUS_H + BEZEL)
	ph:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", BEZEL, -(HOME_H + BEZEL))
	ph:SetFrameLevel(base + 1)
	ph:EnableMouse(false)
	ui.phone = ph

	if glassy then
		ph.bezel = Glass.Build(win, ph).edge
	else
		win:SetClampRectInsets(-BEZEL, BEZEL, STATUS_H + BEZEL, -(HOME_H + BEZEL))
		oldHandset(win, ph, base)
	end

	-- status bar: the time, the Dynamic Island, signal and battery
	local bar = CreateFrame("Frame", nil, win)
	bar:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", 0, 0)
	bar:SetHeight(STATUS_H)
	bar:SetFrameLevel(base + 86)
	dragFrom(bar)
	ph.status = bar
	local earW = (WIN_W - ISLAND_W) / 2
	local midY = -2
	ph.island = CreateFrame("Button", nil, bar)
	ph.island:SetSize(ISLAND_W, ISLAND_H)
	ph.island:SetPoint("CENTER", bar, "CENTER", 0, midY) -- (round 13, I19) the middle of the bar, folded or unfolded
	if glassy then
		-- (3.0.0) black in every theme: a small portal that opens with the ride, its words, and a short word in gold at the end
		local isl = ph.island
		isl:SetSize(ISLAND_W, LINE.tall)
		isl.fill = T.PillFill(isl, T.Look("island.fill"), LINE.tall, "BACKGROUND", 0, "island.radius")
		if W.FX and type(W.FX.Portal) == "function" then
			local ok, p = pcall(W.FX.Portal, isl, LINE.portal, { turn = 5 })
			if ok and p then
				isl.live = p
				p:SetPoint("CENTER", isl, "CENTER", 0, 0)
			end
		end
		isl.words = CreateFrame("Frame", nil, isl)
		isl.words:SetAllPoints(isl)
		isl.state = T.Text(isl.words, "caption", T.Look("island.text"), "LEFT", "medium")
		isl.state:SetPoint("LEFT", isl, "LEFT", LINE.words, 0)
		isl.step = T.Text(isl.words, "caption", T.Look("island.tag"), "RIGHT", "bold")
		isl.step:SetPoint("RIGHT", isl, "RIGHT", -LINE.tag, 0)
	else
		oldIsland(ph.island)
	end
	ph.island.words:SetAlpha(0)
	ph.island.words:Hide()
	dragFrom(ph.island) -- a drag on the pill still moves the window
	T.Tip(ph.island, W.L["Your ride"], W.L["Click to open your ride."], "ANCHOR_BOTTOM")
	ph.island:RegisterForClicks("LeftButtonUp")
	safeScript(ph.island, "OnClick", function() Mod.openRide() end)
	ph.island:EnableMouse(false) -- at rest it takes no mouse
	-- (#20) a fold or unfold changes the window's width, so the bar's: the live pill is fitted at once, not at the next 1 s refresh
	win:HookScript("OnSizeChanged", function() if Mod.fitPill then Mod.fitPill(ph) end end)
	ph.clock = T.Text(bar, glassy and "sub" or "body", "white", glassy and "LEFT" or "CENTER", "bold")
	if not glassy then ph.clock:SetPoint("CENTER", bar, "LEFT", earW / 2 - 4, midY) end -- (design 2) 10 further out, as the mockup: room for the live pill
	ph.clock:SetText(gameClock())
	-- the right ear: signal bars and battery, centred together
	local right = CreateFrame("Frame", nil, bar)
	right:SetSize(50, 14)
	right:SetPoint("CENTER", bar, "RIGHT", -(earW / 2 - 6), midY)
	ph.ear = right
	ph.signal = CreateFrame("Frame", nil, right)
	ph.signal:SetSize(20, 12)
	ph.signal:SetPoint("LEFT", right, "LEFT", 0, 0)
	ph.signal:EnableMouse(true)
	if glassy then
		ph.signal.dim, ph.signal.lit = ph.signal:CreateTexture(nil, "ARTWORK"), ph.signal:CreateTexture(nil, "OVERLAY")
	else
		ph.signal.dim = T.Tex(ph.signal, "signal", "ARTWORK")
		ph.signal.dim:SetAllPoints(ph.signal)
		ph.signal.lit = T.Tex(ph.signal, "signal", "OVERLAY")
		ph.signal.lit:SetPoint("TOPLEFT", ph.signal, "TOPLEFT", 0, 0)
		ph.signal.lit:SetPoint("BOTTOMLEFT", ph.signal, "BOTTOMLEFT", 0, 0)
	end
	ph.signal.dim:SetVertexColor(1, 1, 1, 0.28)
	local hs0 = helperStatus()
	ph.signal.helperStatus = hs0
	ph.signal.lit:SetVertexColor(T.RGB(HELPER_COLOUR[hs0] or "white"))
	T.Tip(ph.signal, W.L["Network"], signalTip, "ANCHOR_BOTTOM")
	safeScript(ph.signal, "OnMouseUp", function()
		local hs = helperStatus()
		if (hs == "none" or hs == "stale") and type(UI.ShowHelperCopy) == "function" then
			UI.ShowHelperCopy()
			return
		end
		if type(UI.OpenHelp) == "function" then UI.OpenHelp("status") end
	end)
	T.Press(ph.signal)
	if glassy then
		ph.battery, ph.charge = right:CreateTexture(nil, "ARTWORK"), right:CreateTexture(nil, "OVERLAY")
	else
		ph.battery = T.Tex(right, "battery", "ARTWORK")
		ph.battery:SetSize(26, 13)
		ph.battery:SetPoint("LEFT", ph.signal, "RIGHT", 5, 0)
		ph.charge = T.Tex(right, "battery_fill", "OVERLAY")
		ph.charge:SetPoint("TOPLEFT", ph.battery, "TOPLEFT", 0, 0)
		ph.charge:SetPoint("BOTTOMLEFT", ph.battery, "BOTTOMLEFT", 0, 0)
		ph.charge:SetWidth(26 * 0.72)
		ph.charge:SetTexCoord(0, 0.72, 0, 1)
	end
	ph.battery:SetVertexColor(1, 1, 1, 0.5)
	ph.charge:SetVertexColor(T.RGB("white"))
	ph.fold = foldButton(bar, right)

	-- the home indicator: closes the app
	local home = CreateFrame("Button", nil, win)
	home:SetSize(150, HOME_H + 4)
	home:SetPoint("TOP", win, "BOTTOM", 0, 2)
	home:SetFrameLevel(base + 86)
	home:RegisterForClicks("LeftButtonUp")
	home.bar = CreateFrame("Frame", nil, home)
	home.bar:SetSize(124, 5)
	home.bar:SetPoint("CENTER", home, "CENTER", 0, -1)
	home.bar.fill = T.PillFill(home.bar, { 1, 1, 1, 0.78 }, 5, "ARTWORK", 0)
	local function homeRest()
		if not glassy and T.activeTheme == T.DEFAULT_THEME then return { 1, 1, 1, 0.78 } end
		return "white", 0.55
	end
	local function homeHover()
		if not glassy and T.activeTheme == T.DEFAULT_THEME then return { 1, 1, 1, 1 } end
		return "white", 0.9
	end
	safeScript(home, "OnEnter", function(self) self.bar.fill:SetColor(homeHover()) end)
	safeScript(home, "OnLeave", function(self) self.bar.fill:SetColor(homeRest()) end)
	T.Press(home, { fill = home.bar.fill })
	if type(T.OnTheme) == "function" then
		T.OnTheme(ph, function()
			if ph.paintArt then ph.paintArt() end
			if glassy then ph.charge:SetVertexColor(T.RGB("white")) end
			if not glassy and T.activeTheme == T.DEFAULT_THEME then
				ph.signal.dim:SetVertexColor(1, 1, 1, 0.28)
				ph.battery:SetVertexColor(1, 1, 1, 0.5)
			else
				ph.signal.dim:SetVertexColor(T.RGB("white", 0.28))
				ph.battery:SetVertexColor(T.RGB("white", 0.5))
			end
			ph.signal.lit:SetVertexColor(T.RGB(HELPER_COLOUR[ph.signal.helperStatus or helperStatus()] or "white"))
			home.bar.fill:SetColor(homeRest())
		end)
	end
	safeScript(home, "OnClick", function() UI.Toggle(false) end)
	T.Tip(home, W.L["Close Wuber"], W.L["Swipe home: hides the app. Your ride carries on; the minimap button or /wuber opens it again."], "ANCHOR_BOTTOM")
	ph.home = home

	-- the bezel itself is a drag handle (left, right, bottom; the status bar covers the top)
	-- (3.0.0) round the glass: whatever of the frame and the home strip no page and no button lies on
	local around = glassy and ph.glass.hull or ph
	-- (3.0.0) each strip hangs by its upper left and its lower right corner: by two corners of the same side it had no size
	local function strip(p1, x1, y1, p2, x2, y2)
		local f = CreateFrame("Frame", nil, win)
		f:SetPoint("TOPLEFT", around, p1, x1, y1)
		f:SetPoint("BOTTOMRIGHT", around, p2, x2, y2)
		f:SetFrameLevel(base + 2)
		dragFrom(f)
		return f
	end
	ph.grips = {
		strip("TOPLEFT", 0, 0, "BOTTOMLEFT", BEZEL, 0),
		strip("TOPRIGHT", -BEZEL, 0, "BOTTOMRIGHT", 0, 0),
		strip("BOTTOMLEFT", 0, glassy and HOME_H + BEZEL or BEZEL, "BOTTOMRIGHT", 0, 0),
		strip("TOPLEFT", 0, 0, "TOPRIGHT", 0, -BEZEL),
	}
	if glassy then Mod.layLine(ph) end
	return ph
end

-- (Design 2 B) What the live pill says for the ride: state (violet), step or price (gold, may be nil); nil at rest.
--   requesting -> Finding a driver | accepted -> Accepted | invited, ingroup -> Invited | summoning -> Summoning
--   portal (or summoning with the summon up) -> Portal open + "n of m" clickers (only when both are known)
--   clickers still missing (tapped < need, both known) -> Portal opening + "n of m" (the mockup's line)
--   arrived, paying -> Arrived + the price in letters (W.Money of what is to pay; nothing when unknown or free)
local PILL_STATE = {
	requesting = "Finding a driver", accepted = "Accepted", invited = "Invited", ingroup = "Invited",
	summoning = "Summoning", portal = "Portal open", arrived = "Arrived", paying = "Arrived",
}
function Mod.pillWords(rv)
	if not (rv and rideActive(rv)) then return nil end
	local state = PILL_STATE[rv.state]
	if not state then return nil end
	if rv.portalUp then state = "Portal open" end
	local step
	local g = type(rv.raw) == "table" and rv.raw.ritual
	local tapped, need = type(g) == "table" and N(g.tapped), type(g) == "table" and N(g.need)
	if type(g) == "table" and g.phase == "s" and need then tapped = need end
	local counted = tapped and need and need >= 1
	if counted and tapped < need and (state == "Summoning" or state == "Portal open") then state = "Portal opening" end
	if state == "Portal open" or state == "Portal opening" then
		if counted then step = W.Lf("%s of %s", math.max(0, math.min(tapped, need)), need) end
	elseif state == "Arrived" then
		local due = type(UI.PayTotal) == "function" and N(UI.PayTotal(rv)) or N(rv.price)
		if due and due > 0 then step = W.Money(due) end
	end
	-- (the state words above stay the English ids compared in this function; only the returned label is translated)
	return state == "Finding a driver" and W.L["Finding a driver"] or state == "Accepted" and W.L["Accepted"]
		or state == "Invited" and W.L["Invited"] or state == "Summoning" and W.L["Summoning"]
		or state == "Portal open" and W.L["Portal open"] or state == "Portal opening" and W.L["Portal opening"]
		or state == "Arrived" and W.L["Arrived"] or W.L[state], step
end

-- A click on the pill: the ride, from any tab and from Settings.
function Mod.openRide()
	if not ui.win then return end
	if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end
	local rv = rideView()
	if rv then ui.peek = nil end
	if ui.tab ~= "Ride" then UI.SelectTab("Ride") end
	UI.Refresh(true)
	UI.UpdateStatusBar() -- now on the ride: the pill takes no more clicks
end

local function reduced() return T.ReduceMotion and T.ReduceMotion() and true or false end

-- how wide the island may be: it stands in the middle, clear of the clock and the signal bars
local function pillRoom(ph)
	local barW = N(ph.status:GetWidth()) or WIN_W
	local clockW = T.TextWidth(ph.clock, ph.clock.last or "") or 30
	if ph.glass then
		if not T.Look("clock") then return math.floor(barW - 2 * (ph.glass.R + LINE.clear)) end
		return math.floor(barW - 2 * (LINE.clear + math.max(LINE.clock + clockW, LINE.right + LINE.battery + LINE.apart + LINE.signal)))
	end
	local earW = (WIN_W - ISLAND_W) / 2
	local halfL = barW / 2 - (earW / 2 - 4 + clockW / 2) - PILL_CLEAR
	local halfR = (barW - (earW / 2 - 6) - 29) - barW / 2 - PILL_CLEAR
	return math.floor(2 * math.min(halfL, halfR))
end

-- the pill's width for its words: as wide as they need (the 2.9 handset: about 200 when there is room), within what the bar allows
local function pillWidth(ph, state, step)
	local isl = ph.island
	isl.state:SetText(state)
	isl.step:SetText(step or "")
	local room = pillRoom(ph)
	if ph.glass then
		local need = math.ceil(LINE.words + T.TextWidth(isl.state, state) + LINE.tag) + 1
		if step then need = need + math.ceil(T.TextWidth(isl.step, step)) end
		return math.max(ISLAND_W, math.min(need + (step and LINE.gap or 0), room)), need + (step and LINE.near or 0), room
	end
	local need = PILL_LEFT + T.TextWidth(isl.state, state) + PILL_RIGHT
	if step then need = need + PILL_GAP + T.TextWidth(isl.step, step) end
	need = math.ceil(need) + 1
	return math.max(ISLAND_W, math.min(math.max(need, 200), room)), need, room
end

-- (3.0.0) the little portal stands in the middle of the island at rest and goes to its left end as it grows
local function setPillWidth(isl, w)
	isl:SetWidth(w)
	local p = isl.live
	if not (p and isl.wide) then return end
	local k = isl.wide > ISLAND_W and math.max(0, math.min(1, (w - ISLAND_W) / (isl.wide - ISLAND_W))) or isl.grown and 1 or 0
	p:SetPoint("CENTER", isl, "CENTER", (LINE.spot - w / 2) * k, 0)
end

-- how far the little portal is open at each step of a ride, and at rest
local PILL_OPEN = { requesting = 0.35, accepted = 0.5, invited = 0.6, ingroup = 0.6, summoning = 0.8, portal = 1, arrived = 1, paying = 1 }
local PILL_REST = 0.25

-- whether the look shows the island now: always, only while a ride runs, or not at all
local function syncIsland(ph)
	if not ph.glass then return end
	local when = T.Look("island")
	setShown(ph.island, when == "always" or when == "ride" and ph.island.grown == true)
end

-- The pill takes a click only where the click shows something new: not while the ride's own screen is already up.
local function pillClickShows(rv)
	if not (rv and rideActive(rv)) then return false end
	return ui.tab ~= "Ride" or ui.settingsOpen == true or ui.peek == rv.id
end

local function updatePill(ph, rv)
	local isl = ph.island
	local state, step = Mod.pillWords(rv)
	if state then isl:EnableMouse(pillClickShows(rv)) end
	if ph.glass and isl.live then
		local open = state and (rv.portalUp and 1 or PILL_OPEN[rv.state]) or PILL_REST
		if isl.open ~= open then
			isl.open = open
			isl.live:Set({ open = open })
		end
	end
	local sig = state and (state .. "|" .. (step or "")) or ""
	if state then
		local w, need, room = pillWidth(ph, state, step)
		if need > room and step then -- never cut: the room is too small for both parts, so the step goes and the state stays
			step = nil
			w = pillWidth(ph, state, nil)
		end
		sig = state .. "|" .. (step or "") .. "|" .. w
		if isl.sig == sig then return end
		isl.sig = sig
		isl.step:SetText(step or "")
		if isl.lens then
			isl.lens:Hide()
			isl.glint:Hide()
		end
		local grown = isl.grown
		isl.grown = true
		if ph.glass then isl.wide = w end
		syncIsland(ph)
		local function arrive()
			isl.words:Show()
			if reduced() then A.FadeIn(isl.words, 0.12) elseif not grown then A.FadeIn(isl.words, 0.2) else isl.words:SetAlpha(1) end
		end
		if not grown then isl.words:Hide() isl.words:SetAlpha(0) end
		if reduced() then
			setPillWidth(isl, w)
			arrive()
		else
			T.Tween(isl, N(isl:GetWidth()) or ISLAND_W, w, function(f, v)
				setPillWidth(f, v)
				if v == w and f.sig == sig then arrive() end
			end)
		end
	else
		if isl.sig == "" then return end
		isl.sig = ""
		isl.grown = false
		isl:EnableMouse(false)
		if isl.lens then
			isl.lens:Show()
			isl.glint:Show()
		end
		isl.words:Hide()
		isl.words:SetAlpha(0)
		syncIsland(ph)
		if reduced() then setPillWidth(isl, ISLAND_W)
		else T.Tween(isl, N(isl:GetWidth()) or ISLAND_W, ISLAND_W, function(f, v) if not f.grown then setPillWidth(f, v) end end) end
	end
end

-- (#20) the bar changed width (a fold): a pill wider than the room is cut down to it at once, so it never rides over the clock
-- before the next refresh; then updatePill re-fits it the way the refresh would (a tween already running gets the new target, the
-- step goes when both parts no longer fit).
function Mod.fitPill(ph)
	local isl = ph.island
	if not (isl and isl.grown) then return end
	local state = isl.state:GetText()
	if not state or state == "" then return end
	local step = isl.step:GetText()
	if step == "" then step = nil end
	local _, _, room = pillWidth(ph, state, step)
	local cur = N(isl:GetWidth())
	if cur and room >= ISLAND_W and cur > room then setPillWidth(isl, room) end
	updatePill(ph, rideView())
end

-- the lit part of the signal bars
local function paintBars(ph)
	local lit, bars = ph.signal.lit, ph.signal.bars or 0
	lit:SetVertexColor(T.RGB(HELPER_COLOUR[ph.signal.helperStatus] or "white"))
	setShown(lit, bars > 0)
	if bars <= 0 then return end
	if ph.glass then
		Glass.Sign(lit, "signal", LINE.signal, bars / 4)
	else
		lit:SetWidth(20 * bars / 4)
		lit:SetTexCoord(0, bars / 4, 0, 1)
	end
end

-- (3.0.0) The status line as the look has it: every sign on whole pixels, counted from the glass's top left. Called when the
-- window got another size, scale, look or theme (Glass.Shape).
function Mod.layLine(ph)
	local g = ph and ph.glass
	if not (g and ph.grips) then return end -- (still being built: buildPhone calls it at its end)
	local on, box, snap = T.Look("clock") == true, g.box, Glass.Snap
	ph.status:SetHeight(math.max(1, g.top))
	setShown(ph.clock, on)
	setShown(ph.ear, on)
	setShown(ph.home, on) -- (without a status line the window is no handset: the x closes it)
	ph.clock:ClearAllPoints()
	ph.clock:SetPoint("LEFT", box, "TOPLEFT", snap(LINE.clock), -snap(LINE.y))
	local wide, tall = Glass.Sign(ph.battery, "battery", LINE.battery)
	Glass.Sign(ph.charge, "battfill", LINE.battery, 0.72)
	local x, y = g.w - snap(LINE.right) - wide, snap(LINE.y - tall / 2)
	for _, t in ipairs({ ph.battery, ph.charge }) do
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", box, "TOPLEFT", x, -y)
	end
	local sw, sh = Glass.Sign(ph.signal.dim, "signal", LINE.signal)
	ph.signal:SetSize(sw, sh)
	ph.signal:SetHitRectInsets(-4, -4, -6, -6)
	ph.signal:ClearAllPoints()
	ph.signal:SetPoint("TOPLEFT", box, "TOPLEFT", x - snap(LINE.apart) - sw, -(y + tall - sh))
	for _, t in ipairs({ ph.signal.dim, ph.signal.lit }) do
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", ph.signal, "TOPLEFT", 0, 0)
	end
	paintBars(ph)
	local isl, high = ph.island, Glass.Even(LINE.tall)
	isl:SetHeight(high)
	isl.fill:SetHeight(high)
	isl:ClearAllPoints()
	isl:SetPoint("TOP", box, "TOP", 0, -snap(LINE.y - high / 2))
	syncIsland(ph)
	Mod.fitPill(ph)
end

-- The status bar: the game time, the signal bars, the island's live light.
function UI.UpdateStatusBar()
	local ph = ui.phone
	if not ph then return end
	local t = gameClock()
	if ph.clock.last ~= t then
		ph.clock:SetText(t)
		ph.clock.last = t
	end
	local bars = UI.SignalBars()
	local hs = helperStatus()
	if ph.signal.bars ~= bars or ph.signal.helperStatus ~= hs then
		ph.signal.bars = bars
		ph.signal.helperStatus = hs
		paintBars(ph)
		T.RefreshTip(ph.signal)
	end
	local rv = rideView()
	if not ph.glass then setShown(ph.island.live, rideActive(rv) and true or false) end
	updatePill(ph, rv)
	if ph.sheetEnd then ph.sheetEnd:SetShown(ui.tab == "Ride" and ui.screen == "home" and not ui.settingsOpen) end
end

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildPhone, Mod.dragFrom = buildPhone, dragFrom
Mod.buildSplash = buildSplash
Mod.startSplash = startSplash
