-- Module: UI.Window
-- Purpose: The app window: screens table, scale, raise, position, tabs (UI.AddTab/GetTab/SelectTab), screen
--   routing (wantedScreen, goTo), buildWindow, UI.Refresh/RefreshNow, UI.Toggle/Show/IsShown/SetSearch,
--   start-up listeners and the login build. the default place keeps the handset off the chat frame
--   and the action bars (UI.ClearOfHud, UI.Toasts, at run time); a saved place (W.db.pos) is never moved.
-- API: UI.WantedScale, UI.ApplyScale, UI.MigrateScale, UI.SIZES, UI.SizeChoice, UI.SetSize, UI.WantedHeight, UI.ApplyHeight, UI.Raise, UI.AddTab, UI.GetTab, UI.SelectTab,
--   UI.HideOtherScreens, UI.Dismiss, UI.Refresh, UI.RefreshNow, UI.Toggle, UI.Show, UI.IsShown, UI.Opens, UI.Closing,
--   UI.SetSearch, UI.PlaceWindow, UI.PaintGear, UI.AddPage, UI.SyncClose, UI.HEAD_H, UI.TABBAR_H, UI.HEAD_ROW, UI.HeadRoom, UI.HeadPush,
--   UI.HeadControl, UI.HeadHit, UI.HeadLayout, UI.TabsHidden, UI.HeadAbove, UI.AddPage, UI.Page
-- Internals: savePosition, endDrag, notePage, screens, tabShown, syncTabs, syncDriveTabMark, hold, letGo
-- (design 2, C) The screen from the top: a 56-high header ZONE (UI.HEAD_H) that draws nothing: an invisible strip
--   (ui.top) the window is dragged by, UNDER the pages, and at its right end the round buttons (fold, cog, x: 32
--   high, 8 apart, 16 from the edge), over the pages. The tab bodies start at the top of the screen and are 360 x 544;
--   under them the tab bar (ui.tabbar, UI.TABBAR_H = 56: Ride, Trips, Drive, Eats, a glyph over the word, the chosen one
--   violet; in the wide window they stand in its middle). A page keeps its top row clear of the buttons:
--     UI.HeadRoom()        the width the buttons take over the primary pane now, from the window's right edge to the
--                          left edge of the leftmost button (0 while the window is wide: they are over the side pane)
--     UI.HeadRoom("side")  the same over the side pane (0 while folded)
--     UI.HeadRoom("most")  the most the primary pane ever has to leave (all three buttons): for a row laid out once
--     UI.HeadRoom("plain") the same for a page that never unfolds (the cog and the x; no fold button there)
--     UI.HeadRoom("x")     the same for a page that never unfolds and hides the cog (a ride under way: the x alone)
--     UI.HEAD_ROW (44)     where the buttons end, down from the top of the screen: a first row that cannot end
--                          before the buttons starts here or lower
--     UI.HeadPush(frame)   frame is a pushed page (a back chevron and a title in the header zone): while it is
--                          visible the cog is hidden (chevron, title, x). UI.HeadPush() looks again -> is any up
--     UI.HeadControl(frame) frame is a page control in the header zone (the Drive Sell / Raid switch): the drag strip leaves it free
--                          (frame, "right"): a control at the right end (a pushed page's own x): the strip ends left of it
--     UI.HeadHit()         sets where the drag strip's hit rect starts (right of the visible registered controls, and the back
--                          chevrons, drawn inside the window and not cut off; always HEAD.dragMin short of the round buttons)
--                          -> the inset; called by HeadPush, a control's show and hide, and when a page slide ends
--     UI.HeadLayout()      places the buttons that show, right to left (called when one shows or hides)
--     UI.HeadAbove(on[, who])     (r49, E1-07) true: the header's buttons (fold, cog, x, back) are lifted over a modal sheet's full-height
--                          dim (strata FULLSCREEN_DIALOG, level HEAD.above), so they are drawn whole and take the click;
--                          false: each goes back to its place over the window as it is now. T.Sheet (opts.head) calls it at run time.
-- (design 4, C) The tab bar hides while the rider's live ride is the page on screen (the Ride tab on the "found"
--   screen, Settings not over it): it drops by its height inside its own cut-off strip (ui.barClip) and fades in
--   0.28 s, and comes back the same way; with Reduce motion it only fades (0.12 s). While it is away the Ride tab's
--   body is the whole screen high (600), so the ride page's main button stands where the bar's foot was; on every
--   other page the body ends at the bar (544). UI.TabsHidden() -> is it away now. The bar is not secure and may hide
--   or show in a fight; the secure overlays belong to UIParent and are laid again when the bar has arrived.
-- (3.0.0) UI.Page(parent, opts) -> page: a page pushed over a tab (see its own part below).
-- (3.0.0) With the pictures of version 3 (T.HasArt) the window is glass: UI.Phone draws it, in the look and the theme of the
--   moment, behind every page. Until the game was restarted after the update it is the 2.9 handset.
-- Uses: UI.Kit, UI.Secure
-- Later: UI.Rider.Cards, UI.Rider.Home, UI.Rider.Confirm, UI.Rider.Ride, UI.Rider.Done, UI.Moments,
--   UI.Coach, UI.Phone, UI.Minimap, UI.Fold (Page, Apply), UI.Share (Sync), UI.Rider.Wrapped (Shown), UI.Driver.Demand (ridersLooking, run time)
-- (design 2, N) Pages slide: goTo pushes the new Ride screen in from the right when it goes deeper (A.Push) and pops
--   on the way back (A.PopPage), inside the Ride tab's body; a tab change swaps at once. A move ends at once
--   (A.StopPage) when a fight starts, the window hides or folds, a tab is chosen or UI.HideOtherScreens runs; the
--   secure overlays are laid when the move ends. UI.Show on a shut window opens it on the settled page.
-- Events: listens Listen DRIVERS, Listen FLIGHTS, Listen RIDE, Listen SETTINGS, Listen FOLD, Listen DRIVE_OFFER,
--   Listen DRIVE_CREW, Listen DRIVE_MODE, Listen WUBER_HOUR_CHANGED, On PLAYER_REGEN_DISABLED,
--   On PLAYER_REGEN_ENABLED, Listen NETWORK, Listen PROVIDER, On GLOBAL_MOUSE_DOWN, On GLOBAL_MOUSE_UP, On GROUP_ROSTER_UPDATE,
--   On ZONE_CHANGED_NEW_AREA, login; fires PAGE (the page key changed)
-- Standalone: no
-- Test: tests/ui/window_test.lua
-- From: UI.lua 908-1079, 4040-4121, 4808-4961, 5096-5294 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Window", { "UI.Kit", "UI.Secure" })
local KitMod = W.Mod("UI.Kit")
local SecureMod = W.Mod("UI.Secure")
local CardsMod = W.Mod("UI.Rider.Cards")
local HomeMod = W.Mod("UI.Rider.Home")
local ConfirmMod = W.Mod("UI.Rider.Confirm")
local RideMod = W.Mod("UI.Rider.Ride")
local DoneMod = W.Mod("UI.Rider.Done")
local MomentsMod = W.Mod("UI.Moments")
local CoachMod = W.Mod("UI.Coach")
local PhoneMod = W.Mod("UI.Phone")
local MinimapMod = W.Mod("UI.Minimap")
local ENDED = KitMod.ENDED
local N = KitMod.N
local PHONE_W = KitMod.PHONE_W
local REFRESH_GAP = KitMod.REFRESH_GAP
local CALM_GAP = 1 -- (3.0.3) seconds between two redraws for what the page only follows (ui.calm: a driver was heard)
local S = KitMod.S
local TOP_H = KitMod.TOP_H
local HOME_H = KitMod.HOME_H
local WIN_W = KitMod.WIN_W
local call = KitMod.call
local clamp = KitMod.clamp
local now = KitMod.now
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local ui = KitMod.ui
local buildSecure = SecureMod.buildSecure
local hideOverlays = SecureMod.hideOverlays
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

-- (3.0.0) No invisible button lies still while something slides: hold(owner, seconds) says so, letGo(owner) that it has arrived
-- (they are laid again at once). UI.Secure's UI.HoldSlots does it; until it is there, ui.animUntil as before. longest: never
-- shorten what somebody else asked for.
local held = setmetatable({}, { __mode = "k" })
local function hold(owner, seconds, longest)
	local ask = UI.HoldSlots
	if ask then return ask(owner, seconds) end
	local till = now() + seconds
	if not longest or till > (N(ui.animUntil) or 0) then ui.animUntil = till end
	held[owner] = ui.animUntil
end
local function letGo(owner)
	local ask = UI.ReleaseSlots
	if ask then
		if not ask(owner) then UI.SyncSecure() end
		return
	end
	if held[owner] and ui.animUntil == held[owner] then ui.animUntil = now() end -- (not what somebody else asked for since)
	held[owner] = nil
	UI.SyncSecure()
end
Mod.hold, Mod.letGo = hold, letGo

-- (3.0.0) on glass nothing black stands behind a page that slides (A.Push, opts.single: a fill of the frame that cuts the page
-- off): the glass is what lies behind it, also while it moves
local function noWall(clip)
	if not (ui.phone and ui.phone.glass) or clip.wuberPageBacking then return end
	local wall = clip:CreateTexture(nil, "BACKGROUND")
	wall:Hide()
	wall.Show = function() end
	clip.wuberPageBacking = wall
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local screens = {}
ui.screens = screens
local SCREEN_RANK = { home = 1, confirm = 2, finding = 3, found = 4, done = 5, sorry = 5, thanks = 5 }
local pages = {} -- (2.7.0) Ride pages a module made itself (UI.AddPage)

local screenBuilders = {
	home = function(ride) return HomeMod.buildHome(ride) end,
	confirm = function(ride) return ConfirmMod.buildConfirm(ride) end,
	finding = function(ride) return RideMod.buildFinding(ride) end,
	found = function(ride) return RideMod.buildFound(ride) end,
	done = function(ride) return DoneMod.buildDone(ride) end,
	sorry = function(ride) return DoneMod.buildSorry(ride) end,
	thanks = function(ride) return DoneMod.buildThanks and DoneMod.buildThanks(ride) or nil end,
	flightmap = function(ride)
		if UI.FlightMap and UI.FlightMap.Build then UI.FlightMap.Build(ride) end
		return rawget(screens, "flightmap")
	end,
}

local function ensureScreen(name)
	local s = rawget(screens, name)
	if s then return s end
	if not ui.winBuilt then return nil end
	local fn = screenBuilders[name]
	if not fn then return nil end
	local ride = UI.GetTab("Ride")
	if not ride then return nil end
	local built = fn(ride)
	if built then
		screens[name] = built
		if name == "home" and ui.pendingSearch then
			local ps = ui.pendingSearch
			ui.pendingSearch = nil
			local e = built.search and built.search.edit
			if e then
				e:SetText(ps.text)
				e:ClearFocus()
				if built.search.Hint then built.search.Hint() end
			end
		end
		if built.frame and ui.screen ~= name then built.frame:Hide() end
	end
	return rawget(screens, name)
end

local function isKnownScreen(name)
	return rawget(screens, name) ~= nil or screenBuilders[name] ~= nil or pages[name] == true
end

setmetatable(screens, { __index = function(_, k) return ensureScreen(k) end })

-- (2.6.5) height, width: read once for all the big pieces (T.ScreenSize)
local function screenSize()
	local T = W.Theme
	if not (T and T.ScreenSize) then return 0, 0 end
	local w, h = T.ScreenSize()
	return N(h) or 0, N(w) or 0
end

-- The scale the whole phone fits the screen at (a little room to spare).
local function fitScale()
	local h, w = screenSize()
	local s = 2
	if h > 0 then s = math.min(s, (h - 8) / KitMod.PhoneH()) end
	if w > 0 then s = math.min(s, (w - 8) / PHONE_W) end
	return s
end

-- (2.6.5) Small game windows: with no size chosen, the whole phone (at its Normal height) takes at most 36% of the
-- screen's width and 78% of its height on a short screen (1280x720 or 1366x768 at UI scale 1), a share that grows to
-- the whole screen on a tall one (T.ScreenShare), so big screens keep the default (UI.DEFAULT_SCALE, 1.0). Never under PHONE_MIN (its smallest
-- texts stay readable), unless the screen itself is smaller still (fitScale). The Window size slider wins over this.
local PHONE_SHARE_SHORT, PHONE_SHARE_TALL, PHONE_MIN = { 0.36, 0.78 }, { 1, 1 }, 0.8
local function shareScale()
	local T = W.Theme
	local s = T and T.ScreenShare and T.ScreenShare(PHONE_W, KitMod.WIN_H + KitMod.PhoneH() - KitMod.WinH(), PHONE_SHARE_SHORT, PHONE_SHARE_TALL)
	if not s then return 2 end
	return math.max(PHONE_MIN, s)
end

local TALL_H = 820
local TALL_MIN = KitMod.WIN_H + 40 -- at least +40px taller than Normal, else treat as no room

local function phoneChrome() return KitMod.PhoneH() - KitMod.WinH() end

-- Scale fitted to the screen at Normal height (so Tall never shrinks the player's scale).
local function baseScale()
	local h, w = screenSize()
	local s = 2
	if h > 0 then s = math.min(s, (h - 8) / (KitMod.WIN_H + phoneChrome())) end
	if w > 0 then s = math.min(s, (w - 8) / PHONE_W) end
	local db = W.db or {}
	local saved = N(db.scale)
	if saved then return clamp(math.min(clamp(saved, 0.4, 2), s), 0.4, 2) end
	return clamp(math.min(UI.DEFAULT_SCALE, s, shareScale()), 0.5, UI.DEFAULT_SCALE) -- (#838) the size a small screen really draws
end

-- Pure height computation: Normal (600) or Tall (up to 820, capped by screen height / scale - chrome).
-- Returns height, fellBack (true when Tall was requested but there is not enough room).
local function wantedHeight(choice, screenH, scale)
	local mode = choice
	if mode == nil then mode = W.db and W.db.winHeight end
	if mode ~= "tall" then return KitMod.WIN_H, false end
	local sh = N(screenH)
	if not sh then sh = screenSize() end
	local sc = N(scale)
	if not sc or sc <= 0 then sc = baseScale() end
	if sh <= 0 or sc <= 0 then return KitMod.WIN_H, true end
	local avail = math.floor((sh - 8) / sc - phoneChrome())
	if avail < TALL_MIN then return KitMod.WIN_H, true end
	return math.min(TALL_H, avail), false
end
UI.WantedHeight = wantedHeight

-- Applies saved window height out of combat; defers until combat ends if in combat.
local function applyHeight(fromUser)
	local win = ui.win
	if not win then return false end
	if KitMod.inCombat() then
		ui.heightPending = fromUser and "user" or (ui.heightPending or true)
		if fromUser and UI.Toast then UI.Toast(W.L["Window height changes after combat"], "info") end
		return false
	end
	ui.heightPending = nil
	local h, fellBack = wantedHeight()
	if fromUser and fellBack and UI.Toast then UI.Toast(W.L["Not enough room for Tall."], "info") end
	return KitMod.SetWinH(h)
end
UI.ApplyHeight = applyHeight

-- The window's scale: the saved one (the size picked, UI.SetSize, or the slider), else the default (UI.DEFAULT_SCALE),
-- either way no bigger than the screen holds.
local function wantedScale()
	local db = W.db or {}
	local s = N(db.scale)
	if s then return clamp(math.min(clamp(s, 0.4, 2), fitScale()), 0.4, 2) end
	return clamp(math.min(UI.DEFAULT_SCALE, fitScale(), shareScale()), 0.5, UI.DEFAULT_SCALE)
end
UI.WantedScale = wantedScale

-- (3.0.0) The player's own place is kept in the window's own units, so at another size the same numbers are another place on the
-- screen. While the window stands at that place: the same top left corner in the units of the size `s`, else nil (Wuber's default
-- place, or a place just put back by an Undo that the window has not gone to yet).
local function cornerAt(win, s)
	local p, was = W.db and W.db.pos, N(win:GetScale())
	if type(p) ~= "table" or p[1] ~= "TOPLEFT" or p[2] ~= "TOPLEFT" or not (was and was > 0) or KitMod.inCombat() or not win:IsVisible() then return nil end
	local l, t, uh = N(win:GetLeft()), N(win:GetTop()), N(UIParent:GetHeight())
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	local x, y = tonumber(p[3]), tonumber(p[4])
	if not (l and t and uh and ue and we and we > 0 and x and y) then return nil end
	t = t - uh * ue / we
	if math.abs(l - x) > 1 or math.abs(t - y) > 1 then return nil end
	return { "TOPLEFT", "TOPLEFT", math.floor(l * was / s + 0.5), math.floor(t * was / s + 0.5) }
end

local function applyScale()
	local win = ui.win
	if not win then return end
	-- (round 12, item 8) only a real change: opening, Settings and the Fold never call SetScale
	local s = wantedScale()
	local resized = math.abs((N(win:GetScale()) or 0) - s) > 0.0001
	if resized then
		local at = cornerAt(win, s)
		win:SetScale(s)
		if at then
			W.db.pos = at
			win:ClearAllPoints()
			win:SetPoint(at[1], UIParent, at[2], at[3], at[4])
		end
		PhoneMod.Glass.Settle()
	end
	-- the Fold: does an unfolded window still fit at this size?
	if UI.Fold and win:IsShown() then W.Safe("fold", UI.Fold.Apply) end
	-- (2.9.0, any size) another size: the game draws the same words a little wider or narrower at it, so every label of the
	-- window is fitted again and the pages lay their rows out again (T.Resized), at the size the player now sees
	if resized then
		if T and T.Resized then W.Safe("resized", T.Resized, win) end
		UI.Refresh(true)
	end
	local upScale = N(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 0
	local winScale = N(win.GetEffectiveScale and win:GetEffectiveScale()) or 0
	local scaleChanged = (ui._lastUpScale ~= upScale or ui._lastWinScale ~= winScale)
	ui._lastUpScale, ui._lastWinScale = upScale, winScale
	-- (2.9.1 / 2.9.3) keep overlays synced after scale or fold changes even if resized was false
	if (resized or scaleChanged) and win:IsShown() and not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
end
UI.ApplyScale = applyScale

-- Round two saved 1.0 as "the usual size" and this once turned it into the new default of that time (1.15). (2.9.0) The
-- default is 1.0 again and a saved 1.0 is the Medium size a player picked: no saved size is ever changed here (1.0, 1.15
-- or any other), the version mark is all that is set.
function UI.MigrateScale()
	local db = W.db
	if type(db) ~= "table" then return end
	if (N(db.scaleV) or 1) >= 2 then return end
	db.scaleV = 2
end

-- (2.9.0) The sizes a player picks by name (the size card, UI.Coach, and Settings, This window): fixed scales, so the
-- game's own UI scale shrinks or grows them with the rest of the interface. "fit" saves nothing: the size made for the
-- screen (the default above). A size the slider set that is none of them is "custom".
-- Medium is the default size (100%); Small and Large are a fifth below and a quarter above it (the driving window's steps).
UI.SIZES = { small = 0.8, medium = 1.0, large = 1.25 }
-- UI.SizeChoice() -> "small" | "medium" | "large" | "fit" | "custom"
function UI.SizeChoice()
	local s = N((W.db or {}).scale)
	if not s then return "fit" end
	for _, k in ipairs({ "small", "medium", "large" }) do
		if math.abs(UI.SIZES[k] - s) < 0.001 then return k end
	end
	return "custom"
end
-- UI.SetSize(key): saves that size (fit: none) and the window takes it at once (SETTINGS "scale"); false for a key it does not know
function UI.SetSize(key)
	local db = W.db
	if type(db) ~= "table" then return false end
	if key == "fit" then
		db.scale = nil
	elseif UI.SIZES[key] then
		db.scale = UI.SIZES[key]
	else
		return false
	end
	W.Fire("SETTINGS", "scale")
	return true
end

-- Above the world map while it is open (a map pin opens Confirm), or above the game's Options window while it
-- was opened from there (Options > AddOns > Wuber, ui.overOptions: until the window shuts), else the usual layer.
-- (3.0.0) The same over a flight map that another addon put above the usual layer (Leatrix Plus: FULLSCREEN_DIALOG): a price on it opens Confirm.
local function raise()
	local win = ui.win
	if not win then return end
	local map = type(WorldMapFrame) == "table" and WorldMapFrame or nil
	local over = map and type(map.IsShown) == "function" and W.Plain(call(map.IsShown, map)) == true
	local taxi = not over and rawget(_G, "TaxiFrame")
	if type(taxi) == "table" and type(taxi.GetFrameStrata) == "function" and W.Plain(call(taxi.IsShown, taxi)) == true then
		over = KitMod.StrataRank(W.Plain((call(taxi.GetFrameStrata, taxi)))) > KitMod.StrataRank("HIGH")
	end
	local want = (over or ui.overOptions or ui.overPaused) and "FULLSCREEN_DIALOG" or "HIGH" -- (T243-2: ui.overPaused, see the end of this file)
	if ui.overPaused and ui.overTop then want = "TOOLTIP" end -- (3.0.0: the button is at the very top of the usual one)
	local changed = false
	if ui.strata ~= want then
		win:SetFrameStrata(want)
		ui.strata = want
		changed = true
	end
	local liveStrata = win.GetFrameStrata and win:GetFrameStrata() or nil
	local liveLevel = win.GetFrameLevel and win:GetFrameLevel() or nil
	if liveStrata ~= ui.winStrataLive or liveLevel ~= ui.winLevel then
		ui.winStrataLive, ui.winLevel = liveStrata, liveLevel
		changed = true
	end
	if changed then
		-- (2.9.1 / 2.9.3) the window changed strata or level (e.g. SetToplevel raise): keep overlays strictly above it
		if win:IsShown() and not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end
	Mod.headLevels(liveLevel)
end
UI.Raise = raise

-- The default place: the middle of the screen, unless the handset would cover the
-- chat frame there (a narrow or square game window, or a UI pack moved the chat): then the
-- nearest place beside, under or over the chat. and clear of the action bars, micro
-- menu and party frames too (UI.ClearOfHud), with room to breathe; none clear: the place that
-- covers the least. In window units from the screen's centre. The player's own place (W.db.pos)
-- is never moved.
local function defaultOffset(win)
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	local sw, sh = N(UIParent:GetWidth()), N(UIParent:GetHeight())
	local w, h = N(win:GetWidth()), N(win:GetHeight())
	local away = UI.ClearOfHud or UI.ClearOfChat
	if not (ue and we and sw and sh and w and h and type(away) == "function") or ue <= 0 or we <= 0 then return 0, 0 end
	local k = we / ue
	local ph = UI.PHONE or {}
	local bz = N(ph.bezel) or 0
	local pw = (w + 2 * bz) * k
	local up, down = (h / 2 + bz + (N(ph.status) or 0)) * k, (h / 2 + bz + (N(ph.home) or 0)) * k
	local l, b = sw / 2 - pw / 2, sh / 2 - down
	local nl, nb, moved = away(l, b, pw, up + down)
	if not moved then return 0, 0 end
	return (nl - l) / k, (nb - b) / k
end

local function placeWindow()
	local win = ui.win
	win:ClearAllPoints()
	local p = W.db and W.db.pos
	if type(p) == "table" and type(p[1]) == "string" and type(p[2]) == "string" and tonumber(p[3]) and tonumber(p[4]) then
		local ok = pcall(win.SetPoint, win, p[1], UIParent, p[2], tonumber(p[3]), tonumber(p[4]))
		if ok then return end
		win:ClearAllPoints()
	end
	local x, y = defaultOffset(win)
	win:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

-- Puts the window at its place now: the saved one, else the default (the middle,
-- clear of the chat frame). Out of combat only; false when it did nothing.
function UI.PlaceWindow()
	if not ui.win or W.InCombat() then return false end
	placeWindow()
	PhoneMod.Glass.Settle()
	return true
end

-- (HUNT-01) saved by the window's top left, where it stands: the game re-anchors a dragged frame
-- by whichever point it likes (its centre, a side), and that point moves when the window is
-- narrower at the next open (it opens one pane wide and unfolds to the right), so a place saved
-- two panes wide by the centre came back half a pane to the right. The left edge and the top
-- are the same in every fold state. Places saved before are read as they were (placeWindow).
local function savePosition()
	local win = ui.win
	local l, t, uh = N(win:GetLeft()), N(win:GetTop()), N(UIParent:GetHeight())
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	if l and t and uh and ue and we and ue > 0 and we > 0 and W.db then
		W.db.pos = { "TOPLEFT", "TOPLEFT", math.floor(l + 0.5), math.floor(t - uh * ue / we + 0.5) }
		return
	end
	local point, _, relPoint, x, y = win:GetPoint(1)
	point, relPoint, x, y = S(point), S(relPoint), N(x), N(y)
	if point and relPoint and x and y and W.db then
		W.db.pos = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
	end
end

-- The end of a window drag, for each of its grips. (3.0.0) The game can lose it (the mouse button let go outside the game), and then
-- every invisible button stayed off: so the next click, or another tab, ends it too. The click is let through first: a button
-- laid under the pointer between the press and the release would swallow it.
local function endDrag()
	ui.win:StopMovingOrSizing()
	ui.moving = false
	W.Fire("WINDOW_DRAG", false)
	savePosition()
	-- (AUD-186) a place the player chose may now be clear of the chat: the fold answers it at once
	if UI.Fold then W.Safe("fold", UI.Fold.Apply) end
	UI.SyncSecure()
end
W.On("GLOBAL_MOUSE_UP", function(button)
	if not (ui.moving and ui.win) or button ~= "LeftButton" then return end
	W.After(0, function() if ui.moving then endDrag() end end)
end)

-- PAGE: the page key (UI.Fold.Page) changed: the tab, the screen, the window shown.
-- UI.Fold unfolds or folds on it.
local function notePage()
	local F = UI.Fold
	local key = F and call(F.Page) or nil
	if key == ui.pageKey then return end
	ui.pageKey = key
	W.Fire("PAGE", key)
end

-- (the tab ids are written as string keys: each is also the key of the label drawn with W.L[name], see addTab)
-- the drawn label of a tab id: each word is written out so the key is a literal; any other tab a file adds takes W.L[name]
local function tabWord(name)
	return name == "Ride" and W.L["Ride"] or name == "Trips" and W.L["Trips"] or name == "Drive" and W.L["Drive"]
		or name == "Eats" and "Eats" or W.L[name] -- (of "Wuber Eats", a name: never translated)
end

local TAB_TIPS = W.LWords(function() return {
	["Ride"] = W.L["Find a Warlock and book a summon."],
	["Trips"] = W.L["Your rides, your rider level and the milestones you've earned."],
	["Drive"] = W.L["Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews)."],
	-- (3.0.0) Wuber Eats (UI.Eats.Card adds the tab at login)
	-- (3.0.2) the Clickers tab stood here until 2.9: players look for it on this spot
	["Eats"] = W.L["A Mage can bring you food and water."] .. "\n\n"
		.. W.Lf("Looking for Clickers? They're on the Drive tab now: press \"%s\" to click for a Warlock. Warlocks who need clickers: \"%s\" is under Crew.",
			W.L["I can click"], W.L["Find clickers"]),
} end)

-- (design 2, C) The header zone and the tab bar: sizes in one table.
local HEAD = { h = 56, bar = 56, btn = 32, gap = 8, edge = 16, foldW = 48, hitGap = 8, dragMin = 8, glyph = 22, level = 64, above = 700, over = 300, splash = 70, row = 44, barTime = 0.28 }
UI.HEAD_H = HEAD.h
UI.TABBAR_H = HEAD.bar
UI.HEAD_ROW = HEAD.row
local TAB_GLYPH = { ["Ride"] = "ride", ["Trips"] = "clock", ["Drive"] = "wheel", ["Eats"] = "eats_sign" }
local TAB_PICTURE = { ["Eats"] = { 80, 40 } } -- (3.0.0) the painted sign, in its own colours: it says "Wuber Eats" itself, so no word is under it
local pushed = {}

-- the header buttons right to left: the x, the cog, the fold button (no table made per look)
local function headButton(i)
	if i == 1 then return ui.close end
	if i == 2 then return ui.gear end
	return ui.phone and ui.phone.fold
end

-- The header buttons that show, right to left from 16 inside the window's right edge, 8 apart.
function UI.HeadLayout()
	local top = ui.top
	if not top then return end
	local x = -HEAD.edge
	for i = 1, 3 do
		local b = headButton(i)
		-- (the x keeps its place while it is hidden: Wrapped's own x stands there)
		if b and (i == 1 or b:IsShown()) then
			b:ClearAllPoints()
			b:SetPoint("RIGHT", top, "RIGHT", x, 0)
			x = x - (N(b:GetWidth()) or HEAD.btn) - HEAD.gap
		end
	end
end

-- (r49, E1-07) lifts the header's buttons (fold, cog, x, and the back chevron of a pushed page) over a modal sheet's dim, or
-- puts them back (see the top of this file). Only while a sheet is up: a button left in that strata would also draw over the
-- game's own dialogs that lie over Wuber.
-- the round "back" chevrons of the pushed pages (UI.HeadPush's frames): Button children flagged wuberBackArrow (T.RoundButton with the "back" glyph), looked
-- for down to four levels (each page makes its own; none has a name to look up)
-- (2.8.2) the children are read off the call's own values, one after the other: no table is made for each frame of a page.
-- (seen) the answers of one look at the pages, from the same pass (a visibility asked a moment ago is not asked again)
local walkChildren
local function walk(list, f, depth)
	if type(f) ~= "table" or type(f.GetChildren) ~= "function" then return end
	walkChildren(list, depth, f:GetChildren())
end
function walkChildren(list, depth, ...)
	for i = 1, select("#", ...) do
		local c = select(i, ...)
		if type(c) == "table" and rawget(c, "wuberBackArrow") and type(c.SetFrameStrata) == "function" then
			list[#list + 1] = c
		elseif depth < 4 then
			walk(list, c, depth + 1)
		end
	end
end
local function backButtons(list, seenOnly, seen)
	-- (seenOnly) a page that is not visible has no visible arrow: it is not walked
	for i = 1, #pushed do
		local up = true
		if seenOnly then
			up = seen and seen[i]
			if up == nil then up = pushed[i]:IsVisible() end
		end
		if up then walk(list, pushed[i], 1) end
	end
	return list
end

local headSeen = {} -- UI.HeadPush's answers, handed to headHit
local headHolders = {} -- sheets that hold the lift now (UI.HeadAbove with a second argument)
-- (3.0.0) The x, the cog and the fold button lie HEAD.level over the window, whatever its level is now (level): looked at on every redraw,
-- so buttons that came to lie under the page, by any way, are back with the next one. A sheet that holds them up is left alone.
function Mod.headLevels(level)
	local x = ui.close
	if not (x and level) or x.wuberHeadWas then return end
	level = math.min(10000, level + HEAD.level)
	if x:GetFrameLevel() == level then return end
	for i = 1, 3 do
		local b = headButton(i)
		if b and not b.wuberHeadWas then b:SetFrameLevel(level) end
	end
end
function UI.HeadAbove(on, who)
	if who ~= nil then
		headHolders[who] = on and true or nil
		on = next(headHolders) ~= nil -- the buttons stay up while any holder is
	end
	local list = { ui.close or false, ui.gear or false, (ui.phone and ui.phone.fold) or false }
	backButtons(list)
	local win = ui.win
	local level = win and win.GetFrameLevel and N(win:GetFrameLevel()) or 0
	for i, b in ipairs(list) do
		if b and b.SetFrameStrata then
			if on and not b.wuberHeadWas then
				-- (a back chevron's place is over its own page)
				b.wuberHeadWas = { b:GetFrameStrata(), b:GetFrameLevel() - (i > 3 and N(b:GetParent():GetFrameLevel()) or 0) }
				-- (3.0.0) over the window and its sheet too where the window itself is that high: raised by a click, or over the world map
				b:SetFrameStrata(win and win:GetFrameStrata() == "TOOLTIP" and "TOOLTIP" or "FULLSCREEN_DIALOG")
				b:SetFrameLevel(math.min(10000, math.max(HEAD.above, level + HEAD.over)))
			elseif not on and b.wuberHeadWas then
				local was = b.wuberHeadWas
				b.wuberHeadWas = nil
				-- the window's strata now (UI.Raise may have moved it while the sheet was up), not the one saved
				local now = ui.win and ui.win.GetFrameStrata and ui.win:GetFrameStrata() or was[1]
				b:SetFrameStrata(now or was[1])
				-- (3.0.0) and the level over the window or the page as it is now: a click on Wuber may have raised the window meanwhile, and at
				-- the level saved the buttons lay under it, all three gone until the next /reload
				b:SetFrameLevel(math.max(0, math.min(10000, i > 3 and (N(b:GetParent():GetFrameLevel()) or 0) + was[2] or level + HEAD.level)))
			end
		end
	end
end

-- The width the header buttons take at the right (see the top of this file).
function UI.HeadRoom(where)
	if not ui.win then return 0 end
	-- the window's width is read only where the answer depends on it
	if where ~= "most" and where ~= "plain" and where ~= "x" then
		local wide = (N(ui.win:GetWidth()) or WIN_W) > WIN_W + 1
		if where == "side" then
			if not wide then return 0 end
		elseif wide then
			return 0
		end
	end
	local w, n = HEAD.edge, 0
	for i = 1, (where == "x" and 1 or where == "plain" and 2 or 3) do
		local b = headButton(i)
		if b and (i == 1 or where == "most" or where == "plain" or b:IsShown()) then
			local bw = N(b:GetWidth()) or HEAD.btn
			if where == "most" and i == 3 then bw = math.max(bw, HEAD.foldW) end
			w = w + bw + (n > 0 and HEAD.gap or 0)
			n = n + 1
		end
	end
	return w
end

-- (#36) The drag strip (ui.top) lies in the same rank as the tab body that holds the pages: a page control in the header
-- zone (a back arrow, the Drive Sell / Raid switch) would lose the mouse to it (the strip wins at an equal level). So
-- the strip's hit rect starts to the right of the right-most VISIBLE registered header control (UI.HeadControl; the back
-- chevrons of the pushed pages count by themselves) plus HEAD.hitGap, and from the window's left edge when none shows.
-- One place: called by HeadPush (a page came or went) and by a registered control's show, hide and move.
local headControls = {}
local headRight = {} -- (#288) registered controls the strip ends before (its hit rect is cut from the right)
-- true when a clipping ancestor of frame cuts the point (x, y) off (the game does not draw or hit it there)
local function cutOff(frame, x, y)
	local p = frame.GetParent and frame:GetParent()
	while p do
		if p.DoesClipChildren and p:DoesClipChildren() then
			local l, r, t, b = N(p:GetLeft()), N(p:GetRight()), N(p:GetTop()), N(p:GetBottom())
			if not (l and r and t and b) or x < l or x > r or y > t or y < b then return true end
		end
		p = p.GetParent and p:GetParent()
	end
	return false
end
function UI.HeadControl(frame, side)
	if type(frame) ~= "table" or type(frame.IsVisible) ~= "function" then return end
	if side == "right" then headRight[frame] = true end
	for i = 1, #headControls do if headControls[i] == frame then return end end
	headControls[#headControls + 1] = frame
end
-- (seen) which pushed pages are up, when the caller has just asked (UI.HeadPush): by the page's number
local function headHit(seen)
	local top, win = ui.top, ui.win
	if not (top and win and top.SetHitRectInsets) then return 0 end
	local list = {}
	for i = 1, #headControls do list[#list + 1] = headControls[i] end
	backButtons(list, true, seen)
	-- the window's rect is read once, and only when a control is visible
	local wl, wt, wr, wb, read
	local inset, rinset = 0, 0
	for _, c in ipairs(list) do
		if c.IsVisible and c:IsVisible() then
			if not read then
				read = true
				wl, wt, wr, wb = N(win:GetLeft()), N(win:GetTop()), N(win:GetRight()), N(win:GetBottom())
			end
			if not (wl and wt and wr and wb) then break end
			local l, r, t, b = N(c:GetLeft()), N(c:GetRight()), N(c:GetTop()), N(c:GetBottom())
			if l and r and t and b then
				local cx, cy = (l + r) / 2, (t + b) / 2
				-- counts when it is drawn where it is: its middle is in the window's own rect (a page still sliding in
				-- stands far right), not cut off by a clipping ancestor, and in the header zone (a switch that fell to a
				-- row of its own is not)
				if cx >= wl and cx <= wr and cy <= wt and cy >= wb and cy > wt - HEAD.h and not cutOff(c, cx, cy) then
					if headRight[c] then rinset = math.max(rinset, wr - l + HEAD.hitGap)
					else inset = math.max(inset, r - wl + HEAD.hitGap) end
				end
			end
		end
	end
	-- the strip keeps at least HEAD.dragMin to the left of the round buttons: it can always start a drag
	-- (nothing cut off the strip: the buttons' room and the strip's width are not needed)
	local stripW = (inset > 0 or rinset > 0) and (N(top:GetWidth()) or (wr - wl)) or nil -- (2.8.2) asked once
	if inset > 0 then
		local room = math.max(UI.HeadRoom(), UI.HeadRoom("side"))
		inset = math.max(0, math.min(inset, stripW - room - HEAD.dragMin))
	end
	if rinset > 0 then
		rinset = math.max(0, math.min(rinset, stripW - inset - HEAD.dragMin))
	end
	if top.wuberHitLeft ~= inset or top.wuberHitRight ~= rinset then
		top.wuberHitLeft, top.wuberHitRight = inset, rinset
		top:SetHitRectInsets(inset, rinset, 0, 0)
	end
	return inset
end
function UI.HeadHit() return headHit() end

-- HeadPush(frame): frame is a pushed page (a back chevron and a title in the header zone): the cog hides while
-- it is visible (Settings and Help count by themselves: ui.settingsOpen). No argument: looks again (a pushed
-- page came or went) and says whether any is up. (frame.wuberFirst: that page is what its tab shows now, with no way back:
-- the driver's setup. The cog stays, or a player could not reach Settings from that tab)
function UI.HeadPush(frame)
	if type(frame) == "table" and type(frame.IsVisible) == "function" then pushed[#pushed + 1] = frame end
	local any = ui.settingsOpen == true
	local seen = nil
	if not any then
		-- (2.8.2) every page is asked once, and HeadHit is handed the answers (it asked each page again)
		seen = headSeen
		for i = 1, #pushed do
			local up = pushed[i]:IsVisible() and not pushed[i].wuberFirst
			seen[i] = up
			if up then any = true end
		end
		for i = #pushed + 1, #seen do seen[i] = nil end
	end
	local g = ui.gear
	if g and g:IsShown() == any then
		g:SetShown(not any)
		UI.HeadLayout()
	end
	headHit(seen)
	return any
end

-- (design 2, C; 2.9.0 polish, the clean bar) the chosen tab has a violet glyph and a violet bold word, the others are
-- grey; no pill and no per-tab boxes. Only colours and the word's weight change, never an alpha or a texture shown
-- or hidden (in the game a texture keeps the alpha it had when the tab changed while the window was shut), on
-- every change, theme switch and at open. (3.0.0) On glass the chosen tab lies on a soft fill of its own (tabbar.pick) and its
-- glyph and word are at full strength; the others are the quiet words of the glass.
local function paintTab(b)
	local active = b.tabName == ui.tab
	local c = active and "accent" or ((b.hover or b.wuberPressed) and "white" or "offText")
	if b.pick then
		if active then b.pick:SetColor(T.Look("tabbar.pick")) end
		local bend = math.min(T.Look("picked.radius"), HEAD.bar / 2 - 5) -- (the corner of what is chosen, in this look)
		if b.pickBend ~= bend then
			b.pickBend = bend
			for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do b.pick.parts[k]:SetSize(bend, bend) end
		end
		if b.picked ~= active then
			b.picked = active
			b.pick:SetShown(active)
		end
		c = (active or c == "white") and "white" or "quiet"
	end
	if b.picture then
		b.glyph:SetAlpha(b.wuberPressed and 0.75 or 1)
		return
	end
	if b.tabName ~= "Eats" then b.glyph:SetVertexColor(T.RGB(c)) end -- (the courier's head has colours of its own)
	b.label:SetTextColor(T.RGB(c))
	local weight = active and "bold" or "medium"
	if b.wuberTabWeight ~= weight and type(T.SetFont) == "function" then
		b.wuberTabWeight = weight
		T.SetFont(b.label, "caption", weight)
	end
end

local function paintTabs()
	for _, tab in ipairs(ui.tabs) do paintTab(tab.button) end
end

-- every tab is there for everybody, Drive too (3.0.0: for every class, in Simple as well); Eats while Wuber Eats is on
local function tabShown(name)
	return name ~= "Eats" or (type(W.Eats) == "table" and call(W.Eats.IsOn) == true)
end

local function tabButton(name)
	local b = CreateFrame("Button", nil, ui.tabbar)
	b:SetSize(WIN_W / 3, HEAD.bar)
	b:SetPoint("BOTTOMLEFT", ui.tabbar, "BOTTOM", -WIN_W / 2, 0) -- (layoutTabs gives each one that shows its place)
	b:RegisterForClicks("LeftButtonUp")
	b.tabName = name
	if ui.phone and ui.phone.glass then
		b.pick = T.NineSlice(b, "rounded", 14, 0.25, "BACKGROUND", 0, -5, nil, true) -- (its corner: paintTab)
	end
	local picture = T.HasArt() and TAB_PICTURE[name] or nil -- (until the restart after the update the sign is not there: the head and the word)
	b.picture = picture ~= nil
	b.glyph = T.Icon(b, name == "Eats" and not picture and "eats_head_flat" or TAB_GLYPH[name] or "circle", HEAD.glyph, "offText", "ARTWORK")
	if name == "Eats" then b.glyph:SetVertexColor(1, 1, 1) end
	if picture then
		b.glyph:SetSize(picture[1], picture[2])
		b.glyph:SetPoint("CENTER", b, "CENTER")
	else
		b.glyph:SetPoint("TOP", b, "TOP", 0, -8)
	end
	b.label = T.Text(b, "caption", "offText", "CENTER", "medium")
	b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 8)
	setShown(b.label, not picture)
	b.label:SetText(tabWord(name)) -- (the name stays the tab's English id; only the drawn label is in the client's language)
	safeScript(b, "OnEnter", function(self) self.hover = true end)
	safeScript(b, "OnLeave", function(self) self.hover = nil end)
	-- the press look: the words and the glyph answer at once (T.Press plays the click)
	T.Press(b, { paint = function(self) paintTab(self) end })
	for _, ev in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
		b:HookScript(ev, function(self) pcall(paintTab, self) end)
	end
	safeScript(b, "OnClick", function(self)
		if ui.settingsOpen and UI.CloseSettings then W.Safe("settings", UI.CloseSettings, true) end
		W.Safe("tab", UI.SelectTab, self.tabName)
	end)
	T.Tip(b, tabWord(name), TAB_TIPS[name] or W.Lf("Open the %s tab.", tabWord(name)), "ANCHOR_TOP")
	setShown(b, tabShown(name))
	return b
end

-- each shown tab shares the folded width evenly. (3.0.0) They stand in the middle of the bar, over the home strip and under the
-- island: in the wide window half a phone's width from either side
local function layoutTabs()
	local shown = {}
	for _, tab in ipairs(ui.tabs) do
		local show = tabShown(tab.name)
		setShown(tab.button, show)
		if show then shown[#shown + 1] = tab end
	end
	ui.eatsTab = tabShown("Eats")
	local w = WIN_W / math.max(1, #shown)
	for i, tab in ipairs(shown) do
		tab.button:ClearAllPoints()
		tab.button:SetPoint("BOTTOMLEFT", ui.tabbar, "BOTTOM", (i - 1) * w - WIN_W / 2, 0)
		tab.button:SetWidth(w)
	end
	paintTabs()
end

local function syncTabs()
	if not (ui.win and ui.winBuilt) then return end
	if ui.tab and not tabShown(ui.tab) then
		UI.SelectTab("Ride")
		return
	end
	layoutTabs()
end

---------------------------------------------------------------------------
-- (design 4, C) The tab bar hides during a ride
---------------------------------------------------------------------------

-- the bar at p of its way out: 0 in its place and solid, 1 a whole height down and gone (Reduce motion: it stays
-- in its place and only fades). The strip of its colour under the home indicator fades with it.
local function barAt(p)
	local bar = ui.tabbar
	ui.barP = p
	local y = T.ReduceMotion() and 0 or -HEAD.bar * p
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", ui.barClip, "BOTTOMLEFT", 0, y)
	bar:SetPoint("BOTTOMRIGHT", ui.barClip, "BOTTOMRIGHT", 0, y)
	bar:SetAlpha(1 - p)
	if bar.under then bar.under:SetAlpha(1 - p) elseif ui.phone.glass then ui.phone.glass.foot.fill:Dim(1 - p) end
end

-- (3.0.0) A tab is two frames. tab.room cuts off whatever belongs to the tab; in it lie tab.body, what the tab itself draws, and
-- the pages pushed over it (UI.Page). A page stands on glass, with no wall behind it, so the whole body is hidden while one is
-- open (tab.paged): the tab goes on working underneath, and nothing it shows or writes meanwhile is seen through the page.
-- showTab is the only place that shows or hides the two (the empty room of another tab may stay: only pages have to go with it),
-- sizeTab the only one that gives them a height.
local function tabUp(tab) return tab.name == ui.tab and not ui.tabCovered end
local function showTab(tab)
	local up = tabUp(tab)
	tab.body:SetShown(up and not tab.paged)
	if tab.paged or tab.away then
		tab.away = tab.paged and not up or nil
		tab.room:SetShown(not tab.away)
	end
end
local function sizeTab(tab)
	local h = KitMod.WinH() - (tab.name == "Ride" and ui.barHidden and 0 or HEAD.bar)
	tab.room:SetHeight(h)
	tab.body:SetHeight(h)
end

-- The bar is away while the live ride is the page on screen, and the Ride tab's body has its room then. still: no
-- travel (the window opens, or is shut).
local function syncBar(still)
	local bar = ui.tabbar
	if not (bar and ui.barClip) then return end
	local hide = ui.tab == "Ride" and ui.screen == "found" and not ui.settingsOpen
	if ui.barHidden == hide and not still then return end
	local changed = ui.barHidden ~= hide
	ui.barHidden = hide
	for _, tab in ipairs(ui.tabs) do if tab.name == "Ride" then sizeTab(tab) end end
	if changed then UI.NotifyBarSync(hide) end
	local from, to = ui.barP or 0, hide and 1 or 0
	if still or from == to or not (ui.win and ui.win:IsVisible()) then
		T.GlideStop(bar)
		barAt(to)
		setShown(bar, not hide)
		return
	end
	-- the page's lower controls move with the room: their secure overlays step aside until the bar has arrived
	hideOverlays()
	local secs = T.ReduceMotion() and T.MOTION.reduced or HEAD.barTime
	hold(bar, secs, true)
	bar:Show()
	T.Glide(bar, secs, function(_, k) barAt(from + (to - from) * k) end, function()
		if ui.barHidden then bar:Hide() end
		letGo(bar)
	end, "OUT")
end

-- TabsHidden(): the tab bar is away (the live ride is the page on screen).
function UI.TabsHidden() return ui.barHidden == true end

-- TabBottom(): how far above the window's foot sheets and cards sit (0 when the tab bar is away).
function UI.TabBottom() return UI.TabsHidden() and 0 or (UI.TABBAR_H or 56) end

local barListeners = {}
function UI.OnBarSync(fn)
	if type(fn) == "function" then barListeners[#barListeners + 1] = fn end
end
function UI.NotifyBarSync(hide)
	for _, fn in ipairs(barListeners) do W.Safe("bar sync", fn, hide) end
end

-- (run 1, a) CoverTab(true): a page pushed over the tab (Settings, Help) is in place: the open tab's own page is
-- hidden, so none of it can draw over the pushed page (its frames may sit above the pushed page's level);
-- CoverTab(false): it shows again, before the pushed page leaves. Tab pages hold no secure button: safe in combat.
function UI.CoverTab(on)
	ui.tabCovered = on and true or nil
	for _, tab in ipairs(ui.tabs) do
		if tab.name == ui.tab then
			if not on then tab.body:SetAlpha(1) end
			showTab(tab)
		end
	end
end

local function ensureTabBuilt(tab)
	if not (tab and tab.build) then return end
	local fn = tab.build
	tab.build = nil
	W.Safe("tab " .. tab.name, fn, tab.body)
end

local function addTabNow(name, buildFn, lazy)
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name then return tab.body end
	end
	local function pane(parent)
		local f = CreateFrame("Frame", nil, parent)
		-- (2.9.1) strictly above glassFrame (win + 1) and the living inner edge (win + 2) so living art shows behind cards
		f:SetFrameLevel((tonumber(ui.win:GetFrameLevel()) or 1) + 3)
		-- the primary pane, from the top of the screen down to the tab bar: WIN_W wide even when the window unfolds
		f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		f:SetWidth(WIN_W)
		noWall(f)
		return f
	end
	-- (3.0.0) what holds every tab's room cuts too: after Settings the room itself comes back from the left, and nothing held it in the window
	if not ui.rooms then
		ui.rooms = pane(ui.win)
		ui.rooms:SetPoint("BOTTOM", ui.win, "BOTTOM", 0, 0)
		Try(ui.rooms, "SetClipsChildren", true)
	end
	local room = pane(ui.rooms)
	Try(room, "SetClipsChildren", true)
	local body = pane(room)
	body:Hide()
	local tab = { name = name, room = room, body = body, button = tabButton(name), build = lazy and buildFn or nil }
	sizeTab(tab)
	ui.tabs[#ui.tabs + 1] = tab
	if buildFn and not lazy then W.Safe("tab " .. name, buildFn, body) end
	layoutTabs()
	return body
end

-- (2.7.0) AddPage(name, page, rank): a Ride page a module made itself: page = { frame (a child of the Ride tab's body),
-- enter, update, leaveScreen }. UI.Show(name, arg) opens it and it stays until another page, a ride or a booking takes over.
function UI.AddPage(name, page, rank)
	name = S(name)
	if not (name and type(page) == "table" and page.frame) or (rawget(screens, name) and not pages[name]) then return false end
	screens[name] = page
	pages[name], SCREEN_RANK[name] = true, rank or 2
	return true
end

-- AddTab(name, buildFn): a tab in the window's tab bar (at the bottom). buildFn(body) runs once, the first time
-- the tab is shown, under W.Safe; body is 360 x 544 from the top of the screen (the primary
-- pane: it stays 360 wide when the window unfolds) and is shown while its tab is selected.
-- Returns the body (nil until the window interior exists).
function UI.AddTab(name, buildFn)
	name = S(name)
	if not name then return nil end
	if ui.winBuilt then return addTabNow(name, buildFn, true) end
	ui.pendingTabs[#ui.pendingTabs + 1] = { name = name, build = buildFn }
	return nil
end

function UI.GetTab(name)
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name then return tab.body end
	end
	return nil
end

local buildWindow

function UI.EnsureTab(name)
	name = S(name)
	if not name then return nil end
	if not ui.winBuilt then buildWindow() end
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name then
			ensureTabBuilt(tab)
			return tab.body
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- (3.0.0) UI.Page: a page pushed over a tab
---------------------------------------------------------------------------
-- UI.Page(parent, opts) -> page. parent: the tab's body, or any frame in it: it says which tab. All of opts may be left out:
--   title, small   its heading beside the way back, and quiet words under it. big: the heading is large and stands under the
--                  way back. Both wrap, and what lies below starts under their real end
--   foot           true: the column has a foot that stays where it is while the rest scrolls (a button with a slot lives there)
--   over           { min =, max = }: the column is a sheet over page.behind (the map strip). Its top follows its content and
--                  stands between these two distances from the page's top. No part of it may fill the rest (fill = true)
--   onBack(page)   the way back was clicked: true keeps the page open (a step back inside it); else it closes
--   tip            the way back's own words, { title, text }
--   pad            the room round the column ("pad.page")
--   plain          no column: the page places its own parts (UI.Driver.Screens)
--   root           true: the page is what the tab itself shows. It opens once and stays: nothing puts it away, it does not slide in, and
--                  it leaves the window's cog where it is. page:Way(on) shows the way back while there is a step back inside it. The
--                  window calls page.chosen() when the player comes to the tab, page.home() when they choose the lit tab again
-- page.frame, page.column (a scrolling T.Column), page.behind and page.sheet (with over), page.back, page.title, page.small
--   page:SetTitle(text, small)
--   page:Open([arg]), page:Close([instant])   the slide, over the whole tab, and back to it. In a fight at once. None of the tab
--         is drawn while a page is open: leave its parts as they are, and give a sheet or a card of the page the page's own frame
--         With page.enter(arg), page.update(), page.leaveScreen(), page.frameTick(elapsed) and page.tick() the window calls them
--         as it does a Ride page's. A page the window's own ways open (UI.AddPage, a driver page) is not opened with these
--   page:IsOpen()
--   page:Back()                 what the way back does
--   page:Top()                  where the sheet starts, down from the page's top (0 without over). page.onTop(top) hears of it
--   page:Steps(count, now)      step dots in the header, clear of its buttons; 0: none
--   page:Turn(forward, change)  change() fills the column for another step; it slides in from the right, or from the left (false)
-- While anything here moves no slot lies still (hold). A chosen tab or another Ride screen puts an open page away at once.
local leavePages, eachPage
do
	local PAGE = { x = 14, y = 12, text = 58, row = 44, big = 46, air = 6, level = 20, dot = 8, dots = 8, pitch = 14 }
	local Page = {}
	local open = {} -- the pages that page:Open() put up, the uppermost last

	-- the tab a frame is in, and the uppermost open page of a tab
	local function tabOf(frame)
		while frame do
			for _, tab in ipairs(ui.tabs) do if frame == tab.body or frame == tab.room then return tab end end
			frame = frame:GetParent()
		end
	end
	local function topOf(tab)
		for i = #open, 1, -1 do if open[i].tab == tab then return open[i] end end
	end

	local function glassy() return ui.phone ~= nil and ui.phone.glass ~= nil end

	-- until the window is glass a page has its own night sky (2.9), and with a wide window its middle goes on to the right
	local function ground(p)
		local f, CAP = p.frame, 126 -- (UI.Kit's caps, in window units)
		local k, v1 = (504 / 512) / WIN_W, (1 - TOP_H / KitMod.WIN_H) * (840 / 1024)
		f.bg = T.Tex(f, "winbg", "BACKGROUND")
		f.bg:SetAllPoints(f)
		f.bg:SetTexCoord(0, 504 / 512, 0, v1)
		f.bgMid = T.Tex(f, "winbg", "BACKGROUND")
		f.bgMid:Hide()
		T.RegisterBackdrop(f, {
			showArt = function(on)
				f.bg:SetShown(on)
				f.bgMid:SetShown(on and p.wide == true)
			end,
			layer = "BACKGROUND", sub = 0,
		})
		function p.Wide(_, on)
			on = on == true
			if (p.wide or false) == on then return end
			p.wide = on
			f.bg:ClearAllPoints()
			if on then
				f.bg:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
				f.bg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
				f.bg:SetWidth(CAP)
				f.bg:SetTexCoord(0, CAP * k, 0, v1)
				f.bgMid:ClearAllPoints()
				f.bgMid:SetPoint("TOPLEFT", f.bg, "TOPRIGHT", 0, 0)
				f.bgMid:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
				f.bgMid:SetTexCoord(CAP * k, (WIN_W - CAP) * k, 0, v1)
				f.bgMid:SetShown(T.activeTheme == T.DEFAULT_THEME)
			else
				f.bg:SetAllPoints(f)
				f.bg:SetTexCoord(0, 504 / 512, 0, v1)
				f.bgMid:Hide()
			end
		end
	end
	function Page.Wide(self, on) self.wide = on == true end

	-- how tall a heading is with the lines it has now (T.TextHeight counts the most it may have as soon as it wraps). The game
	-- has no answer while its font is loading: then the most
	local function tall(fs)
		if (fs:GetText() or "") == "" then return 0 end
		local lines = (N(fs:GetStringHeight()) or 0) > 0 and N(fs:GetNumLines()) or nil
		local high = T.TextHeight(fs, lines)
		-- (the client's own font, Russian, Korean and Chinese, is drawn taller)
		return T.poppins == false and math.max(high, math.ceil(N(fs:GetStringHeight()) or 0)) or high
	end

	-- the header: the heading and what stands under it, in the room the window's buttons leave, and the content below them. A
	-- large heading stands over the content, so it begins at the content's own edge
	local function layHead(p)
		local f, dots = p.frame, p.dotRow
		local up = dots and dots:IsShown()
		local quiet = (p.small:GetText() or "") ~= ""
		local wide = N(f:GetWidth()) or 0
		if wide < 1 then wide = WIN_W end
		local room = UI.HeadRoom()
		local left = (p.root and not p.back:IsShown()) and p.pad or PAGE.text
		local span = wide - left - math.max(room + HEAD.gap, HEAD.edge)
		if p.big then span = wide - 2 * p.pad end
		local key = span .. "|" .. (p.title:GetText() or "") .. "|" .. (p.small:GetText() or "") .. "|" .. tostring(up)
		if p.headKey ~= key then
			p.headKey = key
			p.title:SetWidth(span)
			p.small:SetWidth(span)
		end
		local titleH = tall(p.title)
		local below = quiet and tall(p.small) + 2 or 0
		if up and not p.big then below = below + PAGE.dot + PAGE.dots end -- (clear of the title's own tails)
		local mid, x, y = PAGE.y + HEAD.btn / 2, left, PAGE.big
		if p.big then x = p.pad else y = math.max(PAGE.air, mid - (titleH + below) / 2) end
		p.title:ClearAllPoints()
		p.title:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
		p.small:ClearAllPoints()
		p.small:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(y + titleH + 2))
		if up then
			dots:ClearAllPoints()
			if p.big then dots:SetPoint("LEFT", f, "TOPLEFT", PAGE.text, -mid)
			else dots:SetPoint("TOPLEFT", f, "TOPLEFT", x + 1, -(y + titleH + below - PAGE.dot)) end
		end
		local top = math.ceil(math.max(PAGE.row, y + titleH + below + PAGE.air))
		if p.stageTop ~= top then
			p.stageTop = top
			if not p.over then p.stage:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top) end
		end
	end

	-- the sheet stands as high as what is in it asks for
	local function laySheet(p)
		local tall = N(p.frame:GetHeight()) or 0
		if tall < 1 then return end
		local low, high = N(p.over.min) or 0, N(p.over.max) or 0
		local top = math.floor(math.max(low, math.min(high, tall - (p.full or 0))) + 0.5)
		if p.top == top then return end
		p.top = top
		p.sheet:SetPoint("TOPLEFT", p.frame, "TOPLEFT", 0, -top)
		if type(p.onTop) == "function" then W.Safe("page", p.onTop, top) end
	end

	function Page.SetTitle(self, text, small)
		self.title:SetText(S(text) or "")
		self.small:SetText(S(small) or "")
		layHead(self)
	end

	function Page.Steps(self, count, at)
		count, at = math.max(0, math.floor(N(count) or 0)), N(at) or 1
		local row = self.dotRow
		if not row then
			if count == 0 then return end
			row = CreateFrame("Frame", nil, self.frame)
			row:SetFrameLevel(self.back:GetFrameLevel())
			row.list = {}
			self.dotRow = row
			T.OnTheme(row, function() self:Steps(row.count, row.at) end)
		end
		row.count, row.at = count, at
		for i = 1, math.max(count, #row.list) do
			local d = row.list[i]
			if not d and i <= count then
				d = T.Circle(row, PAGE.dot, "line", "ARTWORK")
				d:SetPoint("LEFT", row, "LEFT", (i - 1) * PAGE.pitch, 0)
				row.list[i] = d
			end
			d:SetShown(i <= count)
			-- (one to come: the colour of quiet words, faint. The theme's line colour cannot be seen on dark glass)
			if i <= count then d:SetVertexColor(T.RGB(i == at and "glow" or "quiet", i > at and 0.4 or nil)) end
		end
		row:SetSize(math.max(1, count * PAGE.pitch - (PAGE.pitch - PAGE.dot)), PAGE.dot)
		row:SetShown(count > 0)
		layHead(self)
	end

	function Page.Top(self) return self.over and (self.top or N(self.over.max)) or 0 end
	function Page.IsOpen(self) return self.up == true end

	-- a root page: is there a step back?
	function Page.Way(self, on)
		on = on == true
		if self.back:IsShown() == on then return end
		self.back:SetShown(on)
		layHead(self)
		UI.HeadHit() -- (the strip the window is dragged by leaves the button free)
	end

	function Page.Back(self)
		if type(self.onBack) == "function" then
			local ok, stay = pcall(self.onBack, self)
			if not ok then W.Error("page back", stay) elseif stay then return end
		end
		self:Close()
	end

	local function slide(p, tab, move, a, b)
		hideOverlays()
		hold(p, T.MOTION.page + 0.02, true)
		move(a, b, { clip = tab.room, width = WIN_W, secure = true, single = true, onDone = function() letGo(p) end })
	end

	function Page.Open(self, arg)
		if self.up then return false end
		local f, tab = self.frame, tabOf(self.parent)
		if not tab then
			W.Error("page", "UI.Page: the frame it was made for is in no tab")
			return false
		end
		local room, below = tab.room, topOf(tab)
		A.StopPage(tab.body) -- (a screen of the tab still on its way is put in its place first, and so is another page)
		A.StopPage(room)
		if f:GetParent() ~= room then
			f:SetParent(room)
			f:ClearAllPoints()
			f:SetAllPoints(room)
		end
		f:SetFrameLevel(room:GetFrameLevel() + PAGE.level)
		self.up, self.tab, tab.paged = true, tab, true
		open[#open + 1] = self
		if self.update then W.Safe("page", self.update) end
		local under = below and below.frame or tab.body
		if tabUp(tab) and room:IsVisible() and not self.root then
			slide(self, tab, A.Push, f, under)
		else
			under:Hide()
			f:Show()
			showTab(tab)
		end
		if self.enter then W.Safe("page", self.enter, arg) end
		return true
	end

	function Page.Close(self, instant)
		if not self.up or self.root then return false end
		local f, tab = self.frame, self.tab
		local above = topOf(tab) ~= self
		for i = #open, 1, -1 do if open[i] == self then table.remove(open, i) end end
		self.up, self.tab = nil, nil
		local below = topOf(tab)
		tab.paged = below ~= nil
		if self.leaveScreen then W.Safe("page", self.leaveScreen) end
		if above then return true end -- (hidden already: another page lies over it, and goes back to what is left)
		if not instant and tabUp(tab) and tab.room:IsVisible() then
			slide(self, tab, A.PopPage, f, below and below.frame or tab.body)
		else
			A.StopPage(tab.room)
			f:Hide()
			if below then below.frame:Show() else showTab(tab) end
		end
		UI.Refresh(true)
		return true
	end

	function Page.Turn(self, forward, change)
		local stage = self.stage
		if type(change) == "function" then W.Safe("page", change) end
		if not (stage and stage:IsVisible()) then return end
		hideOverlays()
		noWall(stage)
		hold(self, T.MOTION.page + 0.02, true)
		local opts = { clip = stage, width = N(stage:GetWidth()), secure = true, single = true, onDone = function() letGo(self) end }
		if forward == false then A.PopPage(self.gone, self.room, opts) else A.Push(self.room, self.gone, opts) end
	end

	function UI.Page(parent, opts)
		opts = opts or {}
		local p = { parent = parent, onBack = opts.onBack, big = opts.big and true or nil, over = type(opts.over) == "table" and opts.over or nil }
		for k, v in pairs(Page) do p[k] = v end
		local f = CreateFrame("Frame", nil, parent)
		f:SetAllPoints(parent)
		f:EnableMouse(true) -- (nothing under the page takes a click; its parts have tips)
		f.wuberNoTip = true
		p.frame = f
		if not glassy() then ground(p) end
		local level = f:GetFrameLevel()

		-- the way back and the heading, in the header zone on the line of the window's own buttons
		p.back = T.RoundButton(f, "back", HEAD.btn, "card")
		p.back:SetPoint("TOPLEFT", f, "TOPLEFT", PAGE.x, -PAGE.y)
		safeScript(p.back, "OnClick", function() p:Back() end)
		local tip = opts.tip or {}
		T.Tip(p.back, tip[1] or W.L["Back"], tip[2])
		p.title = T.Text(f, p.big and "display" or "heading", "white", "LEFT", "bold")
		p.small = T.Text(f, "caption", "muted", "LEFT", "regular")
		p.root = opts.root and true or nil
		if p.root then
			p.back:Hide()
			UI.HeadControl(p.back)
		else UI.HeadPush(f) end

		if p.over then
			p.behind = CreateFrame("Frame", nil, f)
			p.behind:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			p.behind:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
			p.behind:SetHeight((N(p.over.max) or 0) + 40) -- (on under the sheet's round corners)
			p.behind:SetFrameLevel(level + 1)
			p.sheet = CreateFrame("Frame", nil, f)
			p.sheet:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(N(p.over.max) or 0))
			p.sheet:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
			p.sheet:SetFrameLevel(level + 5)
			-- its lower corners lie under the page's end, where the tab's body cuts them off
			p.sheet.body = CreateFrame("Frame", nil, p.sheet)
			p.sheet.body:SetPoint("TOPLEFT", p.sheet, "TOPLEFT", 0, 0)
			p.sheet.body:SetPoint("BOTTOMRIGHT", p.sheet, "BOTTOMRIGHT", 0, -40)
			p.sheet.body:SetFrameLevel(level + 5)
			T.Surface(p.sheet.body, "sheet")
			Try(f, "SetClipsChildren", true)
			p.stage = p.sheet
			p.back:SetFrameLevel(level + 12)
		end
		p.plain = opts.plain and true or nil
		p.pad = N(opts.pad) or T.Look(opts.pad or "pad.page")
		if not (p.plain or p.over) then
			p.stage = CreateFrame("Frame", nil, f)
			p.stage:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		end
		if not p.plain then
			T.Lines(p.title, p.big and 3 or 2)
			T.Lines(p.small, 2)
			-- the column's own frame is what slides between two steps; the empty one is the step that has gone
			p.room = CreateFrame("Frame", nil, p.stage)
			p.room:SetAllPoints(p.stage)
			p.gone = CreateFrame("Frame", nil, p.stage)
			p.gone:SetAllPoints(p.stage)
			p.gone:Hide()
			p.column = T.Column(p.room, { scroll = true, foot = opts.foot, pad = opts.pad or "pad.page" })
			if p.over then
				p.column.onHeight = function(_, full)
					p.full = full
					laySheet(p)
				end
				f:HookScript("OnSizeChanged", function() laySheet(p) end)
			end
		end
		f:HookScript("OnShow", function()
			UI.HeadPush() -- (the cog steps aside while a pushed page shows)
			if not p.plain then W.Safe("page", layHead, p) end
		end)
		f:HookScript("OnHide", function() UI.HeadPush() end)
		if not p.plain then p:SetTitle(opts.title, opts.small) end
		f:Hide()
		return p
	end

	-- the window goes elsewhere in this tab: its open pages are put away (the lowest first, so none of them shows once more) and
	-- the tab itself is back
	leavePages = function(name)
		local list
		for i = 1, #open do
			if open[i].tab.name == name then
				list = list or {}
				list[#list + 1] = open[i]
			end
		end
		for i = 1, list and #list or 0 do
			local p = list[i]
			if p.root then if p.home then W.Safe("page", p.home) end else p:Close(true) end
		end
	end
	-- the open pages a player sees now: fn(page)
	eachPage = function(key, ...)
		for i = 1, #open do
			local p = open[i]
			if p and p[key] and p.frame:IsVisible() then W.Safe("page", p[key], ...) end
		end
	end
end

-- The window is shut, by its button or by Escape. (r53 A) a driver's confirm page with no request sent is not kept: it reopens on Home.
local function onShut()
	if ui.manual == "confirm" then
		local rv = rideView()
		if not (rv and not ui.dismissed[rv.id]) then
			ui.manual = "home"
			ui.confirmKey = nil
		end
	end
	if W.FindLog then W.FindLog.Window(false) end
end

-- The rider asked for another page: the card is put away (it must never stand in the way of one).
local function dropThanks()
	if type(W.Heard) == "table" and W.Heard.DropCard then call(W.Heard.DropCard) end
end

function UI.SelectTab(name)
	if not ui.winBuilt then buildWindow() end
	if not ui.win then return false end
	local found = false
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name and tabShown(tab.name) then found = true end
	end
	if not found then return false end
	if ui.moving then endDrag() end
	local old = ui.tab
	-- (r53 A) a click on the Ride tab while Ride is up leaves the driver's confirm page for Home (a ride in progress keeps its page)
	if old == name and name == "Ride" and ui.screen == "thanks" and not ui.settingsOpen then dropThanks() end
	if old == name and name == "Ride" and (ui.manual == "confirm" or pages[ui.manual]) and not ui.settingsOpen then
		local rv = rideView()
		if not (rv and not ui.dismissed[rv.id]) then
			ui.manual = "home"
			ui.confirmKey = nil
		end
	end
	ui.tab = name
	if old ~= name then A.StopPage() -- a page still on its way is put in its place first
	else leavePages(name) end -- (3.0.0) the lit tab: back to what the tab itself shows
	syncBar()
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name then
			ensureTabBuilt(tab)
			-- (design 2, N) a tab change swaps at once: nothing slides, nothing fades
			if old ~= name then
				A.Stop(tab.body)
				tab.body:SetAlpha(1)
			end
		end
		showTab(tab) -- (run 1, a) not while a pushed page (Settings, Help) covers the tab: UI.CoverTab shows it again
	end
	layoutTabs()
	hold("tab", 0.2)
	if UI.UpdateStatusBar then W.Safe("status bar", UI.UpdateStatusBar) end
	hideOverlays()
	notePage()
	if old ~= name then eachPage("chosen") end
	UI.Refresh(true)
	return true
end

---------------------------------------------------------------------------
-- Which screen, and moving between screens
---------------------------------------------------------------------------

local function wantedScreen()
	local rv = rideView()
	local bs = type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function" and call(W.Booking.State) or nil
	local bookActive = bs and bs.active == true
	-- a look at Home during a ride (UI.Show("home")), until the ride's next step
	if rv and ui.peek == rv.id and rideActive(rv) then return "home" end
	if rv and not ui.dismissed[rv.id] then
		local st = rv.state
		if st == "requesting" then return "finding" end
		if st == "done" then return "done" end
		if st == "declined" or st == "timeout" or st == "failed" or st == "cancelled" then
			return bookActive and "finding" or "sorry"
		end
		return "found"
	end
	if bookActive then return "finding" end
	if bs and not bs.active and bs.status == "nobody" and type(bs.place) == "string" and bs.place ~= "" and ui.dismissedBooking ~= bs.list then return "sorry" end
	if ui.manual == "confirm" and (ui.confirmKey or ui.placeName) then return "confirm" end
	if pages[ui.manual] then return ui.manual end
	-- (say thanks) a seller heard in chat summoned the rider: in Home's place only, so every ride, booking and page the rider opens comes first
	if (rawget(screens, "thanks") or DoneMod.buildThanks) and type(W.Heard) == "table" and W.Heard.Card and call(W.Heard.Card) then return "thanks" end
	return "home"
end

local function goTo(name, arg, instant, unseen)
	local new = screens[name]
	if not new then return end
	leavePages("Ride") -- (3.0.0) a page pushed over the Ride tab (UI.Page) never lies over another screen of it
	local oldName = ui.screen
	local old = oldName and rawget(screens, oldName)
	if oldName == name then
		if new.enter and arg ~= nil then W.Safe("screen", new.enter, arg) end
		return
	end
	ui.screen = name
	hideOverlays()
	syncBar(instant)
	if old then
		if old.leaveScreen then W.Safe("screen", old.leaveScreen) end
		if instant then old.frame:Hide() end
	end
	local dir = (SCREEN_RANK[name] or 0) >= (SCREEN_RANK[oldName or ""] or 0) and 1 or -1
	if new.update then W.Safe("screen " .. name, new.update) end
	-- (design 2, N) going deeper the new page comes in from the right (A.Push); going back the page that returns
	-- comes in from the left (A.PopPage). The screens are siblings whose frames interleave, so only one is on
	-- screen during the move (opts.single): the other is hidden when it starts and no frame level is touched. The Ride tab's body is the frame that cuts both off (360 wide in the wide window too). A
	-- move still running jumps to its end first. Nothing travels at login, while the Ride tab is not on screen, or
	-- in combat (opts.secure: these pages hold the Request, Cancel and Share overlays): then the pages swap at once.
	local body = Try(new.frame, "GetParent")
	if instant or not old or not (body and body:IsVisible()) then
		A.StopPage(body)
		if old then old.frame:Hide() end
		new.frame:Show()
		new.frame:SetAlpha(1)
	else
		-- the overlays stay away for the travel (ui.animUntil, below) and are laid over their pills when it ends
		local opts = { clip = body, width = WIN_W, secure = true, single = true, onDone = function() letGo("screen") end }
		if dir > 0 then A.Push(new.frame, old.frame, opts) else A.PopPage(old.frame, new.frame, opts) end
	end
	if new.enter then W.Safe("screen " .. name, new.enter, arg) end
	-- (unseen: the window is only being made, and its opening paints the page as soon as it can be seen)
	if new.update and not unseen then W.Safe("screen " .. name, new.update) end
	hold("screen", 0.34)
	if UI.UpdateStatusBar then W.Safe("status bar", UI.UpdateStatusBar) end
	notePage()
	W.After(0.36, function() UI.SyncSecure() end)
	-- a slide-out that never finished (the window was hidden or zooming) must not leave the old
	-- screen showing under the new one
	local serial = (ui.goSerial or 0) + 1
	ui.goSerial = serial
	W.After(0.45, function()
		-- (design 2, N) not for an older change: a newer page may be on its way
		if ui.goSerial == serial and UI.HideOtherScreens then W.Safe("screens", UI.HideOtherScreens) end
	end)
end

-- Hides every screen but the current one (and puts the current one fully in place).
function UI.HideOtherScreens()
	-- (design 2, N) a page still travelling is put in its place first
	local cur = ui.screen and rawget(screens, ui.screen)
	if cur and cur.frame then A.StopPage(Try(cur.frame, "GetParent")) end
	for n, sc in pairs(screens) do
		if sc and sc.frame then
			if n ~= ui.screen then
				if sc.frame:IsShown() then
					if A.Stop then pcall(A.Stop, sc.frame) end
					sc.frame:Hide()
				end
			else
				if not sc.frame:IsShown() then sc.frame:Show() end
				sc.frame:SetAlpha(1)
			end
		end
	end
end

-- Forgets a finished ride (Done, Try another driver) and goes back to Home.
function UI.Dismiss(quiet)
	local rv = rideView()
	if rv then
		ui.dismissed[rv.id] = true
		if ENDED[rv.state] then call(W.ClearRide) end
	end
	local bs = (type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function") and call(W.Booking.State) or nil
	if bs and not bs.active and bs.list then ui.dismissedBooking = bs.list end
	ui.manual = "home"
	ui.confirmKey = nil
	if not quiet then UI.Refresh(true) end
end

-- Where the window grows from: the minimap button when it opened the window, else its centre.
local function zoomOffset(from)
	local win = ui.win
	if not (from and win) then return 0, 0 end
	local fx, fy = from:GetCenter()
	local wx, wy = win:GetCenter()
	local fe, we = N(from:GetEffectiveScale()), N(win:GetEffectiveScale())
	fx, fy, wx, wy = N(fx), N(fy), N(wx), N(wy)
	if not (fx and fy and wx and wy and fe and we) or we <= 0 then return 0, 0 end
	return (fx * fe - wx * we) / we, (fy * fe - wy * we) / we
end

-- (design 1, K) the cog is never gold: white, and while Settings is open it wears the chosen look
-- (the raised fill the open tab has), kept when the pointer leaves
function UI.PaintGear(on)
	local g = ui.gear
	if not g then return end
	g.glyph:SetVertexColor(T.RGB("white"))
	g.chosen = on and true or false
	if g.chosen then g.bg:SetVertexColor(T.RGB("raised")) else g:Rest() end -- (3.0.0) as the x beside it: after Settings it stayed a dark disc
	UI.HeadPush() -- (design 2, C) Settings is a pushed page: the cog steps aside while it shows
	syncBar() -- (design 4, C) Settings over the ride page: the tab bar is back under it
end

-- (design 1, K) Wrapped has its own x: the window's x steps aside while it shows
function UI.SyncClose()
	local c = ui.close
	if not c then return end
	local WrappedMod = W.Mod("UI.Rider.Wrapped")
	local up = type(WrappedMod) == "table" and type(WrappedMod.Shown) == "function" and WrappedMod.Shown() == true
	if c:IsShown() == up then
		c:SetShown(not up)
		UI.HeadLayout()
	end
end

local syncDriveTabMark

local function createWindowShell()
	if ui.win then return ui.win end
	local win = CreateFrame("Frame", "WuberFrame", UIParent)
	ui.win = win
	T.scaleHost = win -- (2.9.0, any size) words measured for no label yet are measured at the window's size (T.FitWidth)
	-- labels built while hidden (before the addon font was loaded) are redrawn the first times the
	-- window shows, then once more a moment later
	local refreshes = 0
	local opening = false
	-- one of Wuber's animations is playing on this frame (Theme/Anim.lua keeps a frame's groups in frame.wuberAnims)
	local function animating(frame)
		local list = frame and frame.wuberAnims
		if type(list) ~= "table" then return false end
		for _, ag in pairs(list) do
			local okP, playing = pcall(ag.IsPlaying, ag)
			if okP and playing then return true end
		end
		return false
	end
	local function onShowRefresh()
		-- first open builds Settings (see the note by the splash below). (script time) After the open, not inside it:
		-- the first open already builds Home's cards in the same go, and Settings was about half of that one long script.
		-- It waits for the window's opening animation to end (looked at every tenth of a second, two seconds at most):
		-- while a fade plays the game drops a change of a texture's alpha, and a build in the middle of the animation
		-- would make it stutter. With no animation (effects off) that is the next frame.
		-- UI.OpenSettings builds it itself when asked before then; BuildSettings does nothing once the panel exists.
		if type(UI.BuildSettings) == "function" and not ui.settingsAsked then
			ui.settingsAsked = true
			local tries = 0
			local function build()
				tries = tries + 1
				if tries <= 20 and animating(win) then return W.After(0.1, build) end
				ui.settingsAsked = nil
				W.Safe("settings", UI.BuildSettings, win, true) -- (3.0.0) a part a frame
			end
			W.After(0, build)
		end
		if not ui.tabsWarmAsked then
			ui.tabsWarmAsked = true
			local tries = 0
			local function warmDrive()
				tries = tries + 1
				if tries <= 20 and animating(win) then return W.After(0.1, warmDrive) end
				for _, tab in ipairs(ui.tabs) do
					if tab.name == "Drive" and tab.build then
						ensureTabBuilt(tab)
						break
					end
				end
				W.After(0.05, function() ensureScreen("confirm") end)
			end
			W.After(0.05, warmDrive)
		end
		-- opening the app during a ride shows the ride, not a peek at Home
		local rv = rideView and rideView()
		if rv and ui.peek == rv.id then ui.peek = nil end
		W.After(0.5, function() if UI.HideOtherScreens then W.Safe("screens", UI.HideOtherScreens) end end)
		if refreshes >= 3 then return end
		refreshes = refreshes + 1
		-- (script time) the strings on screen at once, the hidden ones a few each frame (T.RefreshTextSoon)
		local again = T.RefreshTextSoon or T.RefreshText
		pcall(again)
		W.After(0.5, function() pcall(again) end)
	end
	win:SetSize(WIN_W, KitMod.WinH())
	win:SetFrameStrata("HIGH")
	Try(win, "SetToplevel", true)
	if type(hooksecurefunc) == "function" and type(win.Raise) == "function" then
		hooksecurefunc(win, "Raise", function()
			if win:IsShown() and not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
		end)
	end
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win.wuberNoTip = true -- the app's own background: its parts have tips
	win:Hide()
	if type(UISpecialFrames) == "table" and not W.GamepadUI() then -- (PST-01 B) the controller's menus would close it inside our code
		local there = false
		for _, n in ipairs(UISpecialFrames) do if n == "WuberFrame" then there = true end end
		if not there then table.insert(UISpecialFrames, "WuberFrame") end
	end
	safeScript(win, "OnShow", function()
		if not ui.winBuilt then buildWindow() end
		-- (2.3.2 C1) the first-show text refresh used to be a HookScript, which this SetScript dropped
		opening = true
		pcall(onShowRefresh)
		pcall(syncTabs)
		pcall(paintTabs) -- the lit tab at open, whatever changed while shut
		if syncDriveTabMark then pcall(syncDriveTabMark) end
		ui.dirty = true
		UI.FlashMinimap(false)
		-- the Fold: this page's width at once (no tween while the window zooms in)
		if UI.Fold then W.Safe("fold", UI.Fold.Apply, true) end
		if UI.PlaceMinimap then W.Safe("minimap", UI.PlaceMinimap) end -- (the icon keeps off the window's own buttons)
		pcall(syncBar, true) -- (design 4, C) the tab bar in its settled place at open: nothing travels
		notePage()
		if not KitMod.inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
		if W.db then W.db.simpleNote = nil end -- (once a note at the first open after Simple mode came: 3.0 opens nothing by itself)
	end)
	safeScript(win, "OnHide", function()
		if not ui.winBuilt then return end
		A.StopPage() -- (design 2, N) no page is left half-way when the window goes
		if ui.splashing then UI.EndSplash() end
		if not win:IsShown() then -- (shut, not only hidden with the rest of the game's interface)
			if not ui.shutSaid then onShut() end -- (by Escape: the game hides it without UI.Toggle)
			ui.shutSaid = nil
		end
		if ui.coaching then CoachMod.stopCoachForNow() end
		if ui.settingsOpen and UI.CloseSettings then W.Safe("settings", UI.CloseSettings, true) end
		ui.overOptions = nil -- (run 1, a) the next open is on the usual layer
		local home = rawget(screens, "home")
		local e = home and home.search and home.search.edit
		if e then e:ClearFocus() end
		hideOverlays()
		if ui.moving then
			win:StopMovingOrSizing()
			ui.moving = false
			W.Fire("WINDOW_DRAG", false)
			savePosition() -- (3.0.0) shut in the middle of a drag: it opens again where it was let go
		end
		if UI.Fold then W.Safe("fold", UI.Fold.Apply, true) end
		if UI.RefreshMinimap then UI.RefreshMinimap() end -- (HUNT-46) the summon pulse comes back
	end)
	local tickAt, noteAt, lastNote, wasSplashing, wasGfPend = 0, 0, nil, false, false
	safeScript(win, "OnUpdate", function(_, elapsed)
		if not ui.winBuilt then return end
		-- (3.0.0) while the window fades in the game drops a change of a picture's strength: the tab strip's shade and the portal's
		-- light, which follow the ride and the page, are drawn once more when it stands (and all of the glass after another look)
		if opening and not animating(win) then
			opening = false
			barAt(ui.barP or 0)
			PhoneMod.Glass.Stand()
		end
		local t = now()
		if ui.tab == "Ride" then
			local scr = rawget(screens, ui.screen)
			if ui.screen == "home" and scr then HomeMod.homeFrame(scr, elapsed) end
			if scr and scr.frameTick then scr.frameTick(elapsed) end
		end
		eachPage("frameTick", elapsed)
		-- place the secure overlay the moment an animation ends (not at the next 1 s refresh),
		-- so a quick click on Request never meets "One moment"
		if ui.animUntil > 0 and t >= ui.animUntil and ui.syncedFor ~= ui.animUntil then
			ui.syncedFor = ui.animUntil
			UI.SyncSecure()
		end
		-- poll cheap state once per second and only redraw when something actually changes
		if t - noteAt >= 1 then
			noteAt = t
			if ui.splashing then
				wasSplashing = true
			elseif wasSplashing then
				wasSplashing = false
				ui.dirty = true
			end
			local prevStrata = ui.strata
			raise()
			if ui.strata ~= prevStrata then ui.dirty = true end
			local note, why = nil, nil
			if W.ChannelNote then note, why = W.ChannelNote() end
			note = note or why -- (4.2.1: "refused" has no words any more, and still changes what the pages say: they are drawn anew for it)
			if note ~= lastNote then
				lastNote = note
				ui.dirty = true
			end
			if ui.pingAt then
				if t - ui.pingAt >= 20 then ui.pingAt = nil end
				ui.dirty = true
			end
			local gf = W.GroupFinder
			local gfPend = type(gf) == "table" and type(gf.Pending) == "function" and gf.Pending() == true or false
			if gfPend ~= wasGfPend then
				wasGfPend = gfPend
				ui.dirty = true
			end
			local home = rawget(screens, "home")
			if ui.tab == "Ride" and ui.screen == "home" and home and home.map and home.map.artFor == nil then
				if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" and W.Num(call(C_Map.GetBestMapForUnit, "player")) then
					ui.dirty = true
				end
			end
		end
		if ui.dirty and t - ui.lastRefresh >= REFRESH_GAP or ui.calm and t - ui.lastRefresh >= CALM_GAP then
			UI.RefreshNow()
		elseif t - ui.lastRefresh >= (rideActive() and 1 or 30) then
			UI.RefreshNow() -- countdowns, combat and group changes (30 s when idle)
		end
		if t - tickAt >= 10 then
			tickAt = t
			local home = rawget(screens, "home")
			if home and ui.screen == "home" then home.tick() end
			eachPage("tick")
		end
	end)
	return win
end

buildWindow = function() -- (nil: the files its pages stand on are not loaded, and the player has been told so)
	local win = createWindowShell()
	if ui.winBuilt then return win end
	if UI.NeedsRestart(true) then return nil end
	ui.winBuilt = true
	if not T.HasArt() then
		-- the night-sky background (gradient, rounded, edged) is one texture, plus a shadow
		win.bg = T.Tex(win, "winbg", "BACKGROUND", -4)
		win.bg:SetAllPoints(win)
		win.bg:SetTexCoord(0, 504 / 512, 0, 840 / 1024)
	end
	-- the handset round it (shadow, bezel, status bar, home indicator). (3.0.0) With the new pictures the window is glass: the
	-- pages have no wall behind them, and the older ones are told so (their quiet words and see-through parts follow)
	PhoneMod.buildPhone(win)
	local glass = ui.phone.glass
	T.GlassWindow(glass ~= nil)

	-- (design 2, C) the top: no bar, no fill, no logo. An invisible strip is the handle the window is dragged by; it
	-- lies UNDER the pages (a page's own controls in the header zone take the mouse first), and the round buttons
	-- at its right end lie over them.
	local top = CreateFrame("Frame", nil, win)
	top:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	top:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, 0)
	top:SetHeight(HEAD.h)
	-- (2.9.1) same rank as tab.body and st.pages (win + 3, above glassFrame win + 1 and living edge win + 2) so the
	-- unclipped drag strip wins over clipped pages in its active hit rect while HeadHit leaves header controls free
	top:SetFrameLevel((tonumber(win:GetFrameLevel()) or 1) + 3)
	top:EnableMouse(true)
	top:RegisterForDrag("LeftButton")
	ui.top = top
	local close = T.RoundButton(top, "close", HEAD.btn, "card")
	close:SetFrameLevel(win:GetFrameLevel() + HEAD.level)
	close:SetPoint("RIGHT", top, "RIGHT", -HEAD.edge, 0)
	ui.close = close
	safeScript(close, "OnClick", function()
		-- (E1-01) Settings was opened over the game's Options ("Open Wuber settings") and is on screen: the X puts
		-- Settings away, back to the page it came from, like the back arrow. Wuber stays up and the game's Options is
		-- left as it is; the next press of the X (no Settings) hides Wuber as everywhere else.
		if ui.overOptions and ui.settingsOpen and UI.SettingsShown and UI.SettingsShown() and UI.CloseSettings then
			W.Safe("settings", UI.CloseSettings)
			return
		end
		UI.Toggle(false)
	end)
	T.Tip(close, W.L["Close"], W.L["Hide Wuber. Your ride carries on; type /wuber to open it again."], "ANCHOR_BOTTOM")
	-- the tab bar: 56 high at the bottom of the screen, above the home strip; the sheet's flat colour, a line on top
	-- (design 4, C) it lives in a strip of its own size that cuts it off: on its way out (a ride) it drops out of
	-- sight there and never over the handset's foot
	local barClip = CreateFrame("Frame", nil, win)
	barClip:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 0, 0)
	barClip:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
	barClip:SetHeight(HEAD.bar)
	barClip:SetFrameLevel(win:GetFrameLevel() + 30)
	Try(barClip, "SetClipsChildren", true)
	ui.barClip = barClip
	local bar = CreateFrame("Frame", nil, barClip)
	bar:SetPoint("BOTTOMLEFT", barClip, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", barClip, "BOTTOMRIGHT", 0, 0)
	bar:SetHeight(HEAD.bar)
	bar:SetFrameLevel(win:GetFrameLevel() + 30)
	bar:EnableMouse(true)
	bar.wuberNoTip = true
	if not glass then
		bar.fill = T.Line(bar, "panel", 1, "BACKGROUND")
		bar.fill:SetAllPoints(bar)
	end
	bar.line = T.Line(bar, "line", 1, "BORDER")
	bar.line:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.line:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
	bar.line:SetHeight(1)
	-- (2.9.0 polish) ONE solid themed strip with a clean top hairline and even tabs (no per-tab boxes or busy art)
	if type(T.OnTheme) == "function" then
		T.OnTheme(bar, function()
			paintTabs()
			if glass then bar.line:SetVertexColor(T.RGB(T.Look("tabbar.line"))) end
		end)
	end
	if not glass then -- (on glass the strip's fill, down to the glass's own corners, is a part of the glass: UI.Phone)
		-- the same colour carries on under the home indicator, round at the handset's bottom corners (its own top
		-- corners are behind the bar)
		local under = CreateFrame("Frame", nil, win)
		under:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, HEAD.bar - 4)
		under:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, -HOME_H)
		bar.under = T.NineSlice(win, "rounded", 43, 0.25, "BACKGROUND", -2, 0, under)
		bar.under:SetColor("panel")
	end
	ui.tabbar = bar
	-- Settings: everything that isn't riding or driving
	local gear = T.RoundButton(top, "gear", HEAD.btn, "card")
	gear:SetFrameLevel(win:GetFrameLevel() + HEAD.level)
	gear:SetPoint("RIGHT", close, "LEFT", -HEAD.gap, 0)
	safeScript(gear, "OnClick", function()
		-- (run 1, a) only a Settings page that is on screen is closed: a stale flag opens it
		if ui.settingsOpen and UI.SettingsShown and UI.SettingsShown() then
			if UI.CloseSettings then UI.CloseSettings() end
		elseif UI.OpenSettings then
			-- (round 13, I20) the driver footer's Settings is gone: from the Drive tab this opens Driving
			UI.OpenSettings(UI.state and UI.state.tab == "Drive" and "drive" or nil)
		end
	end)
	T.Tip(gear, W.L["Settings"], function()
		if UI.state and UI.state.tab == "Drive" then return W.L["Every driving option, in plain words, and the rest of Wuber's settings."] end
		return W.L["Sounds, effects, the map, and a check of your game."]
	end, "ANCHOR_BOTTOM")
	ui.gear = gear
	gear:HookScript("OnLeave", function(self)
		if self.chosen then self.bg:SetVertexColor(T.RGB("raised")) end
	end)
	-- (round 9, S16) the fold button sits in this header, left of Settings (UI.Phone builds it)
	local fb = ui.phone and ui.phone.fold
	if fb and fb.Dock then fb:Dock(top, gear) end
	UI.HeadLayout()
	safeScript(top, "OnDragStart", function()
		ui.moving = true
		hideOverlays()
		win:StartMoving()
		W.Fire("WINDOW_DRAG", true)
	end)
	safeScript(top, "OnDragStop", endDrag)

	-- the tabs: Ride, Trips (UI_Trips.lua), then the ones other files add (Drive, Clickers).
	-- Unshown Ride screens and unshown tabs build lazily on first visit.
	addTabNow("Ride")
	ui.tab = "Ride"
	showTab(ui.tabs[1])
	if type(UI.BuildTrips) == "function" then
		addTabNow("Trips", UI.BuildTrips, true)
	end
	for _, t in ipairs(ui.pendingTabs) do addTabNow(t.name, t.build, true) end
	ui.pendingTabs = {}
	layoutTabs()

	ui.splash = PhoneMod.buildSplash(win)
	ui.splash:SetFrameLevel(win:GetFrameLevel() + HEAD.splash) -- over the header's buttons too
	-- Settings is built the first time the window opens (onShowRefresh above), not at login; BuildSettings does nothing once the panel exists

	goTo(wantedScreen(), nil, true, true)
	return win
end

---------------------------------------------------------------------------
-- Refreshing
---------------------------------------------------------------------------

-- known: the answer to "are riders looking" when the minimap has just worked it out in this same redraw (else asked here)
syncDriveTabMark = function(known)
	if not ui.tabs then return end
	local dm = W.Mod("UI.Driver.Demand")
	local show = known
	if show == nil then show = type(dm) == "table" and type(dm.ridersLooking) == "function" and call(dm.ridersLooking) ~= nil end
	for _, tab in ipairs(ui.tabs) do
		if tab.name == "Drive" and tab.button then
			local b = tab.button
			if not b.mark and show then
				local mark = CreateFrame("Frame", nil, b)
				mark:SetSize(7, 7)
				mark:SetPoint("TOPLEFT", b.glyph, "TOPRIGHT", 1, 1)
				mark.dot = T.Circle(mark, 7, "gold", "OVERLAY")
				mark.dot:SetAllPoints(mark)
				b.mark = mark
			end
			if b.mark then setShown(b.mark, show) end
		end
	end
end

-- Refresh(): something changed; the window redraws within a quarter of a second.
function UI.Refresh(soon)
	ui.dirty = true
	if soon then ui.lastRefresh = 0 end
end

function UI.RefreshNow()
	local t = now()
	ui.dirty, ui.calm = false, nil
	ui.lastRefresh = t
	MinimapMod.Soon()
	local win = ui.win
	if not (win and win:IsShown()) then return end
	raise()
	W.Safe("status bar", UI.UpdateStatusBar)
	W.Safe("close", UI.SyncClose)
	W.Safe("head", UI.HeadPush)
	local want = wantedScreen()

	if want ~= ui.screen then goTo(want) end
	syncBar()
	local scr = screens[ui.screen]
	if scr and scr.update and ui.tab == "Ride" and not ui.settingsOpen then W.Safe("screen " .. tostring(ui.screen), scr.update) end
	if ui.tab == "Trips" and not ui.settingsOpen and type(UI.UpdateTrips) == "function" then W.Safe("trips", UI.UpdateTrips) end
	if not ui.settingsOpen then eachPage("update") end
	if ui.settingsOpen and type(UI.UpdateSettings) == "function" then W.Safe("settings", UI.UpdateSettings) end
	if ui.coaching and (rideActive() or ui.tab ~= "Ride" or ui.screen ~= "home" or ui.settingsOpen) then CoachMod.stopCoachForNow() end
	if not ui.coaching then CoachMod.maybeCoach() end
	-- a page change no one announced (the splash or the coach ending, a sheet): PAGE now
	notePage()
	-- the share pills (flex, wrapped, cut): shown in a group, "Share after combat" in combat
	if UI.Share and UI.Share.Sync then W.Safe("share", UI.Share.Sync) end
	UI.SyncSecure()
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------

-- The button the window zooms out of and back into (the minimap button, if it is showing).
local function zoomButton(from)
	if from == nil then from = ui.minimap end
	if from and type(from.IsVisible) == "function" and from:IsVisible() then return from end
	return nil
end

-- (You Drive, You Decide) the driver window the player placed is never moved for the main window. When this window
-- opens where it would cover that place (the button and its console), it opens once beside it instead: the nearest
-- of right, left, below, above that has room on the screen (the phone's bezel, status bar and home strip included),
-- by this opening only (the saved place W.db.pos is left alone, the next opening starts from it again). No room:
-- it stays where it is and the driver window lies above it. Out of combat only (the window holds secure
-- overlays). Never run while the window is in use: the player's own drag or fold is not touched.
-- d: that place, asked before the window shows (driverPlace). (3.0.0) A window that opens on the Drive page takes the
-- button into its slot while it opens: asked after that there was no place, and the next page lay under the button.
local function driverPlace()
	local DB = W.Drive and W.Drive.Button
	return DB and type(DB.PlacedBox) == "function" and DB.PlacedBox() or nil
end
local function openBesideDriver(d)
	local win = ui.win
	if not (win and d) or W.InCombat() then return end
	local ue, we = N(UIParent:GetEffectiveScale()), N(win:GetEffectiveScale())
	-- (UIParent's top is its height: its bottom is the screen's)
	local sw, sh = N(UIParent:GetWidth()), N(UIParent:GetTop())
	local l, t, w, bt = N(win:GetLeft()), N(win:GetTop()), N(win:GetWidth()), N(win:GetBottom())
	if not (d and ue and we and sw and sh and l and t and w and bt) or ue <= 0 or we <= 0 then return end
	local h = t - bt
	local k = we / ue
	local ph = UI.PHONE or {}
	local bz = N(ph.bezel) or 8
	local top, bot = bz + (N(ph.status) or 26), bz + (N(ph.home) or 15)
	-- the phone's box in UIParent units
	local pl, pr, pb, pt = (l - bz) * k, (l + w + bz) * k, (t - h - bot) * k, (t + top) * k
	if not (pl < d[2] and pr > d[1] and pb < d[4] and pt > d[3]) then return end
	local best, bd
	for _, c in ipairs({ { d[2] + 8 - pl, 0 }, { d[1] - 8 - pr, 0 }, { 0, d[3] - 8 - pt }, { 0, d[4] + 8 - pb } }) do
		local dx, dy = c[1], c[2]
		if pl + dx >= 0 and pr + dx <= sw and pb + dy >= 0 and pt + dy <= sh then
			local dist = math.abs(dx) + math.abs(dy)
			if not bd or dist < bd - 0.5 then best, bd = c, dist end
		end
	end
	if not best then return end
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", l + best[1] / k, t + best[2] / k - sh / k)
end

-- (2.8.3) UI.Opens() -> how many times the window has opened this session (a shut window opening counts; one already open
-- does not). UI.Eats.Card's "any Mages?" goes once per opening, however often Ride home is drawn while it stays open.
function UI.Opens() return ui.opens or 0 end
-- (2.8.3) UI.Closing() -> true while the window zooms out (UI.IsShown is still true until the zoom ends)
function UI.Closing() return ui.closing == true end

-- Toggle(show, from): true opens, false closes, nil flips. from: the frame the app zooms
-- out of (the minimap button when it was clicked); else it grows from its own centre.
function UI.Toggle(show, from)
	if show == false and not ui.winBuilt then
		if ui.win and ui.win:IsShown() then ui.win:Hide() end
		return
	end
	local win = buildWindow()
	if not win then return end
	-- (a window on its way out counts as closed: the click brings it back)
	if show == nil then show = not win:IsShown() or ui.closing == true end
	if show then
		raise()
		if win:IsShown() and not ui.closing then return end

		local _, place = W.Safe("the driver window's place", driverPlace)
		ui.closing = false
		ui.opens = (ui.opens or 0) + 1 -- (2.8.3) UI.Opens
		if ui.opens == 1 then W.Log("window.open", "first-time") end
		if (ui.heightPending or (W.db and W.db.winHeight == "tall")) and not KitMod.inCombat() then W.Safe("height", applyHeight) end
		applyScale()
		placeWindow()
		raise()
		W.Sound("open")
		hold("open", 0.45)
		local btn = from and zoomButton(from) or nil
		local x, y = zoomOffset(btn)
		A.ZoomIn(win, x, y, btn and 0.36 or 0.3, btn and 0.12 or 0.86)
		W.Safe("beside the driver window", openBesideDriver, place)
		if not ui.splashed then PhoneMod.startSplash() end
		UI.RefreshNow()
		ui.shutSaid = nil
		if W.FindLog then W.FindLog.Window(true) end
		W.After(0.5, function() UI.SyncSecure() end)
	else
		if not win:IsShown() then return end
		onShut()
		ui.shutSaid = true
		hideOverlays()
		W.Sound("close")
		ui.closing = true
		local btn = zoomButton(from)
		local x, y = zoomOffset(btn)
		A.ZoomOut(win, x, y, btn and 0.24 or 0.18, btn and 0.12 or 0.9, function() ui.closing = false end)
	end
end

local function dismissEnded()
	local rv0 = rideView()
	if rv0 and ENDED[rv0.state] and not ui.dismissed[rv0.id] then
		UI.Dismiss(true)
		return
	end
	local bs = type(W.Booking) == "table" and W.Booking.ON and type(W.Booking.State) == "function" and call(W.Booking.State) or nil
	if bs and not bs.active and bs.status == "nobody" and type(bs.place) == "string" and bs.place ~= "" and ui.dismissedBooking ~= bs.list then
		UI.Dismiss(true)
	end
end

-- Show(screen, arg, passive): opens the window on a screen: "home", "confirm" (arg = driver key),
-- or the ride's own screens ("finding", "found", "done", "sorry"), which follow W.ride.
-- passive: opened by Wuber itself (login tip, Stowaways off), never puts a finished result away.
function UI.Show(screen, arg, passive)
	if UI.NeedsRestart(true) then return false end
	screen = S(screen) or "home"
	local shut = not UI.IsShown() -- (design 2, N) a window that was shut opens on the settled page: nothing slides
	-- Settings ("/wuber help", "/wuber settings")
	local low = screen:lower()
	if low == "settings" or low == "options" or low == "help" then
		UI.Toggle(true)
		if ui.splashing then UI.EndSplash() end
		if not ui.settingsOpen and UI.OpenSettings then return UI.OpenSettings() end
		return ui.settingsOpen == true
	end
	-- a tab's name ("drive", "Drive") opens the window on that tab
	if low ~= "book" and low ~= "place" and not isKnownScreen(screen) and screen ~= "confirm" then
		if not ui.winBuilt then
			local foundPending
			for _, pt in ipairs(ui.pendingTabs) do
				if pt.name:lower() == low then foundPending = pt.name break end
			end
			if foundPending and not tabShown(foundPending) then return false end
			buildWindow()
		end
		local target, hidden
		for _, tab in ipairs(ui.tabs) do
			if tab.name:lower() == screen:lower() then
				if tabShown(tab.name) then target = tab.name else hidden = true end
				break
			end
		end
		-- a tab that is not there (Eats switched off): nothing opens, nothing changes
		if hidden then return false end
		if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end
		UI.Toggle(true)
		if not target then return false end -- (as before) a name Wuber does not know still opens the window
		return UI.SelectTab(target)
	end
	if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end
	-- "book": drivers to a place (the map's "Ride here" and Ctrl-click), cheapest open first
	if low == "book" then
		UI.Toggle(true)
		if ui.tab ~= "Ride" then UI.SelectTab("Ride") end
		ui.manual = "home"
		ui.confirmKey = nil
		ui.placeName = nil
		dropThanks()
		-- a finished ride's Done or Sorry screen still up: put it away, the place's drivers come first
		if not passive then dismissEnded() end
		local place = S(arg)
		if type(arg) == "table" then place = S(arg.name) end
		UI.SetSearch(place or "")
		if wantedScreen() == "home" then goTo("home", nil, shut) end
		UI.Refresh(true)
		return true
	end
	if low == "place" then
		-- (2.7.0) never the other faction's own town, whoever asks (W.PlaceUsable: the one side rule)
		local want = type(arg) == "table" and S(arg.name) or S(arg)
		if want and call(W.PlaceUsable, want) == false then return false end
		UI.Toggle(true)
		if ui.tab ~= "Ride" then UI.SelectTab("Ride") end
		dropThanks()
		if not passive then dismissEnded() end
		local place = S(arg)
		if type(arg) == "table" then place = S(arg.name) end
		ui.confirmKey = nil
		ui.placeName = place
		ui.manual = "confirm"
		screens.confirm.last = nil
		if wantedScreen() == "confirm" then goTo("confirm", place, shut) end
		UI.Refresh(true)
		return true
	end
	UI.Toggle(true)
	if ui.tab ~= "Ride" then UI.SelectTab("Ride") end
	if screen ~= "thanks" then dropThanks() end
	if screen == "confirm" then
		local key = S(arg)
		if key and W.Key then key = W.drivers and W.drivers[key] and key or W.Key(key) end
		-- a finished ride's Done or Sorry screen still up: put it away, the driver's card comes first
		if not passive then dismissEnded() end
		ui.confirmKey = key
		ui.placeName = nil
		ui.manual = "confirm"
		screens.confirm.last = nil
		if wantedScreen() == "confirm" then goTo("confirm", key, shut) end
	elseif screen == "home" then
		if not passive then dismissEnded() end
		ui.manual = "home"
		ui.confirmKey = nil
		ui.placeName = nil
		local rv = rideView()
		if rv and rideActive(rv) then ui.peek = rv.id end
		if wantedScreen() == "home" then goTo("home", nil, shut) end
	elseif screens[screen] then
		if pages[screen] then
			if not passive then dismissEnded() end
			ui.manual, ui.confirmKey, ui.placeName = screen, nil, nil
			if wantedScreen() == screen then goTo(screen, arg, shut) end
		else
			goTo(screen, arg, shut)
		end
	end
	UI.Refresh(true)
	return true
end

function UI.IsShown() return ui.win ~= nil and ui.win:IsShown() end

-- SetSearch(text, plain): fills Home's "Where to?" box and filters the drivers ("" clears it). plain: don't read a
-- place into the text.
function UI.SetSearch(text, plain)
	text = S(text) or ""
	local home = ui.winBuilt and screens.home or rawget(screens, "home")
	if home and home.empty then home.empty.moreOpen = false end
	local e = home and home.search and home.search.edit
	if e then
		ui.pendingSearch = nil
		e:SetText(text)
		e:ClearFocus()
		home.search.Hint()
	else
		ui.pendingSearch = { text = text, plain = plain }
	end
	CardsMod.applySearch(text, true, plain)
	return ui.filter
end

---------------------------------------------------------------------------
-- Start-up and events
---------------------------------------------------------------------------

-- (2.6.5) The first driver of an empty list is drawn at the next frame: Net.Beacons tells the screens of her at once
-- (its hook slot firstSoon) and the window does not wait out the quarter second that gathers changes. ui.listedNone: the
-- list on screen was empty when "DRIVERS" last came. Read through UI.Drivers, the list the screens draw.
local function listedAny()
	local list = UI.Drivers and UI.Drivers(1)
	return type(list) == "table" and list[1] ~= nil
end
W.Mod("Net.Beacons").firstSoon = function()
	return (ui.listedNone ~= false and UI.IsShown() and listedAny()) and true or false
end
-- (3.0.3) On a busy evening a driver is heard several times a second: the page follows them once a second, not at each one. On a
-- driver's own page, where the fare is about to be agreed, within the quarter second as ever.
W.Listen("DRIVERS", function()
	-- (shut: nothing is on the screen, and opening it draws the page anew. Whether anybody is listed is asked again then)
	if not UI.IsShown() then ui.dirty, ui.listedNone = true, nil return end
	local any = listedAny()
	if ui.listedNone ~= false and any then UI.Refresh(true)
	elseif not any or ui.screen == "confirm" then UI.Refresh()
	else ui.calm = true end
	ui.listedNone = not any
end)
W.Listen("HEARD_THANKS", function() UI.Refresh(true) end) -- (say thanks) the card came, or went
W.Listen("FLIGHTS", function() UI.Refresh() end) -- a flight price came (own, shared or measured)
W.Listen("RIDE", function()
	W.Safe("ride toast", MomentsMod.onRide)
	UI.Refresh(true)
end)
-- (Wuber Eats went on or off: its switch, or an error)
W.Listen("EATS", function() if ui.eatsTab ~= tabShown("Eats") then syncTabs() end end)
W.Listen("SETTINGS", function(key)
	if key == "advanced" then
		syncTabs()
	elseif key == "theme" then
		pcall(paintTabs)
		if UI.PaintGear and ui.gear then pcall(UI.PaintGear, ui.gear.chosen) end
	end
	UI.Refresh(true)
	if ui.minimap and W.db then
		setShown(ui.minimap, not W.db.minimapHidden)
		MinimapMod.placeMinimap(ui.minimap)
	end
	if ui.win and (key == "winHeight" or key == "scale") then W.Safe("height", applyHeight, key == "winHeight") end
	if ui.win and ui.win:IsShown() then applyScale() end
	if (key == "theme" or key == "glass" or key == "scale" or key == "winHeight") and ui.win and ui.win:IsShown() and not KitMod.inCombat() and UI.SyncSecure then
		W.Safe("secure", UI.SyncSecure)
	end
end)
-- the game window or the UI scale changed while Wuber is up: the size it fits the screen at is worked out again
local function onParentScaleChanged()
	if ui.win and ui.win:IsShown() and not KitMod.inCombat() then
		if ui.heightPending or (W.db and W.db.winHeight == "tall") then W.Safe("height", applyHeight) end
		W.Safe("scale", applyScale)
		if UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end
end
W.On("DISPLAY_SIZE_CHANGED", onParentScaleChanged)
W.On("UI_SCALE_CHANGED", onParentScaleChanged)
-- (2.9.3) UI addons (e.g. EllesmereUI) call UIParent:SetScale(...) without firing UI_SCALE_CHANGED: keep window scale and overlays aligned
do
	local hooked, busy = false, false
	local function hookUIParentScale()
		if hooked or type(hooksecurefunc) ~= "function" or type(UIParent) ~= "table" or type(UIParent.SetScale) ~= "function" then return end
		hooked = true
		hooksecurefunc(UIParent, "SetScale", function()
			if busy then return end
			busy = true
			onParentScaleChanged()
			busy = false
		end)
	end
	W.OnLogin(hookUIParentScale)
	hookUIParentScale()
end
-- (2.9.3) When WorldMapFrame opens/closes/resizes (e.g. EllesmereUI skins, raises to DIALOG, fades, and rescales it),
-- re-raise WuberFrame and re-sync overlays now, next frame, and after the open animation.
do
	local mapHooked = false
	local function syncForMap()
		if KitMod.inCombat() or not ((ui.win and ui.win:IsShown()) or ui.armedPlace) then return end
		raise()
		if UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
	end
	local function onMapChanged()
		syncForMap()
		if type(W.After) == "function" then
			W.After(0, syncForMap)
			W.After(0.35, syncForMap)
		end
	end
	local function hookWorldMap()
		if mapHooked then return end
		local map = type(WorldMapFrame) == "table" and WorldMapFrame or nil
		if not (map and type(map.HookScript) == "function") then return end
		mapHooked = true
		map:HookScript("OnShow", onMapChanged)
		map:HookScript("OnHide", onMapChanged)
		map:HookScript("OnSizeChanged", onMapChanged)
	end
	W.OnLogin(hookWorldMap)
	W.On("ADDON_LOADED", function(addon)
		if addon == "Blizzard_WorldMap" then hookWorldMap() end
	end)
	hookWorldMap()
end
-- the same, for a change that came in a fight (nothing is resized then): once the fight is over
W.On("PLAYER_REGEN_ENABLED", function()
	if ui.win and ui.heightPending and not KitMod.inCombat() then W.Safe("height", applyHeight, ui.heightPending == "user") end
	W.After(0.3, function()
		if ui.win and ui.win:IsShown() and not KitMod.inCombat() then
			if ui.heightPending or (W.db and W.db.winHeight == "tall") then W.Safe("height", applyHeight) end
			W.Safe("scale", applyScale)
		end
	end)
end)

W.On("PLAYER_REGEN_DISABLED", function()
	-- (design 2, N) a page on its way is put in its place at once, before anything secure would have to change
	A.StopPage()
	-- the last moment secure buttons may still be changed: put them away
	hideOverlays()
	if W.AfterCombat then W.AfterCombat(function() UI.Refresh(true) end) end
	UI.Refresh(true)
end)
W.On("PLAYER_REGEN_ENABLED", function()
	UI.Refresh(true)
	W.After(1, UI.ShowNextPop)
end)
-- (design 2, N) the window folds or unfolds: a page on its way is put in its place first (FOLD also comes when
-- only the page changed in the unfolded window: that is the push itself and is left alone)
W.Listen("FOLD", function(unfolded)
	unfolded = unfolded and true or false
	if ui.foldWas == unfolded then return end
	ui.foldWas = unfolded
	A.StopPage()
end)
W.Listen("RESIZE", function()
	local win = ui.win
	if not win then return end
	win:SetHeight(KitMod.WinH())
	for _, tab in ipairs(ui.tabs) do sizeTab(tab) end
	if not KitMod.inCombat() then W.Safe("scale", applyScale) end
	UI.Refresh(true)
	UI.SyncSecure()
end)
W.Listen("NETWORK", function() UI.Refresh() end)
W.Listen("PROVIDER", function() UI.Refresh() end)
W.Listen("WUBER_HOUR_CHANGED", function()
	UI.Refresh(true)
	if ui.win and ui.win:IsShown() then W.Safe("wuber hour", UI.RefreshNow) end
end)
-- the splash ends at any click; also re-sync overlays when a click raised the window, an armed place card, or left a shown overlay under win
local function syncIfLayerChanged()
	if KitMod.inCombat() or not UI.SyncSecure then return end
	local win = ui.win
	local need = ui.armedPlace ~= nil
	if not need and win and win:IsShown() then
		local ls = win.GetFrameStrata and win:GetFrameStrata() or nil
		local ll = win.GetFrameLevel and win:GetFrameLevel() or nil
		if ls ~= ui.winStrataLive or ll ~= ui.winLevel then
			ui.winStrataLive, ui.winLevel = ls, ll
			need = true
		elseif UI.secure then
			local wr = KitMod.StrataRank(ls)
			for _, ov in pairs(UI.secure) do
				if ov and ov.IsShown and ov:IsShown() then
					local os = ov.GetFrameStrata and ov:GetFrameStrata() or nil
					local orank = KitMod.StrataRank(os)
					local ol = ov.GetFrameLevel and ov:GetFrameLevel() or 0
					if orank < wr or (orank == wr and ol <= (ll or 0)) then
						need = true
						break
					end
				end
			end
		end
	end
	if need then
		W.Safe("secure", UI.SyncSecure)
	end
end
W.On("GLOBAL_MOUSE_DOWN", function()
	if ui.splashing then UI.EndSplash() end
	if ((ui.win and ui.win:IsShown()) or ui.armedPlace) and not KitMod.inCombat() and UI.SyncSecure then
		syncIfLayerChanged()
		W.After(0, syncIfLayerChanged)
	end
end)
W.On("GLOBAL_MOUSE_UP", function()
	if ((ui.win and ui.win:IsShown()) or ui.armedPlace) and not KitMod.inCombat() and UI.SyncSecure then
		syncIfLayerChanged()
	end
end)

W.On("GROUP_ROSTER_UPDATE", function() UI.Refresh() end)
W.On("ZONE_CHANGED_NEW_AREA", function()
	local home = rawget(screens, "home")
	if home and home.map then home.map.artFor = nil end
	UI.Refresh()
end)

W.OnLogin(function()
	W.Safe("scale", UI.MigrateScale)
	buildSecure()
	createWindowShell()
	-- the one hook Settings makes (its search lets go of the keyboard when a tab is chosen) hooks W.UI.SelectTab once at login
	local findMod = W.Mod and W.Mod("UI.Settings.Find")
	if findMod and findMod.hookTabs then W.Safe("settings hook", findMod.hookTabs) end
	-- (round 12, item 8) the window has its size from login, not from its first open (the author's 4K
	-- test read 1.00 before the first open, then saw 1.15)
	if not KitMod.inCombat() then
		W.Safe("height", applyHeight)
		W.Safe("scale", applyScale)
	end
	MinimapMod.buildMinimap()
	if W.Every then
		W.Every(10, function() W.Safe("minimap", MinimapMod.refreshMinimap) end)
	end
end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildWindow = buildWindow
Mod.savePosition, Mod.endDrag, Mod.notePage = savePosition, endDrag, notePage
Mod.screens = screens
Mod.tabShown = tabShown
Mod.syncTabs = syncTabs
Mod.syncDriveTabMark = syncDriveTabMark

-- (T243-2) The Drive button was left where it was in a fight (its slot moved or went; it cannot be moved, hidden or made mouse-free
-- then, and it takes the clicks over its place), or is back: the window lifts itself above it and goes down again after. A window the
-- game counts as protected in a fight is left alone, so no call here can be blocked.
-- (3.0.0) With the world map open the button and the window share a layer, or the button is a layer higher: then the window goes to
-- the button's own, and its level is put back with it, or it stayed in front of the button that came back.
local TOP_LEVELS = 9000 -- (levels stop at 10000: from here on a window lifted over the button has no room for its own pages)
W.Listen("DRIVE_BUTTON_STALE", function(on)
	local win = ui.win
	local free = true
	if win and W.InCombat() then
		local okp, prot = pcall(win.IsProtected, win)
		free = okp and not prot
	end
	if on and not free then return end
	on = on == true
	local lift = on
	if on and win then
		local b = W.Drive and W.Drive.button
		local strata, level = b and call(b.GetFrameStrata, b), b and N(call(b.GetFrameLevel, b)) or 0
		ui.overTop = strata == "TOOLTIP" or level > TOP_LEVELS
		lift = strata == "TOOLTIP" or not ui.overTop -- (else its new layer alone is above the button)
		if not ui.overPaused then ui.levelWas = N(win:GetFrameLevel()) end
	elseif win and free and ui.levelWas and (N(win:GetFrameLevel()) or 0) > ui.levelWas then
		win:SetFrameLevel(ui.levelWas)
	end
	ui.overPaused = on or nil
	if not on then ui.overTop, ui.levelWas = nil, nil end
	raise()
	if lift and win and type(win.Raise) == "function" then win:Raise() end
	-- (2.9.1) the lifted window went over the Request overlay (same layer, a higher level): every first click on Request fell on
	-- its pill ("One moment - click again") until something laid the overlays again
	if not W.InCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
end)

