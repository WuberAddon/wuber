-- Module: Drive.Button
-- Purpose: The secure WuberDriveButton: size, place, key binding, dock/float, paint, clicks, skin,
--   DR.BuildButton, Skip, start-up.
-- API: DR.AutoScale, DR.Scale, DR.SetScale, DR.ResetPosition, DR.ApplyBinding, DR.SetKey, B.Place,
--   B.Dock, B.Floating, B.Docked, B.Solo, B.MiniRows, B.SetShown, B.SetLocked, B.Locked, B.CanMove, B.StartDrag, B.StopDrag,
--   B.KeepClosed, B.PlacedBox, B.Refresh, B.Clicked,
--   DR.BuildButton, DR.SkipTarget, DR.SkipList (3.0.0), DR.CanSkip, DR.Skip
-- Internals: (none). the ticker's watch: a wanted floating button that is hidden, faded,
--   off the screen or under the window is re-placed; one that cannot clear the window goes above it,
--   alone (round 31: B.Solo, its console would cover the phone), at the screen's least covering corner.
--   at its default place (none saved) it keeps clear of the chat frame too (W.UI.ClearOfChat,
--   UI.Toasts, at run time) and is re-placed when the chat frame moves. and of the action bars
--   and party frames (W.UI.ClearOfHud), also where the open phone pushes it off a place the player chose. (round 19 review) never over
--   or under the open phone: with no room for its console beside it, a shorter console (round 31: fewer
--   rows, B.MiniRows), then the button alone (B.Solo; the console waits); re-placed at once when the window folds or unfolds (FOLD). (BRIEF22 L3-L5) no clear place
--   beside the open phone at the chosen size: a smaller button that fits beside it (fitBeside, not under
--   FIT_MIN), the chosen size again once the phone shuts; its top never leaves the screen (the console's room is
--   what the screen has, or the console as it is now on a short screen, with only the rows that fit: B.MiniRows); at its default place off the minimap
--   and its button (minimapBox, an avoid box that gives way to the chat), the watch re-placing when they move.
--   Over the open phone it lies above the window's own sheet layers too (OVER_LEVEL).
--   (You Drive, You Decide) a place the player gave it (W.Char().btnPos, per character; the account's old
--   btnDB().pos is taken once) is never moved for the window: it lies above the window there, and the window opens beside it: UI.Window.
-- Uses: Drive.Cast, Drive.Plan
-- Later: UI.Driver.Mini (D.MiniSize: how large the console under the button is), UI.Driver.Console (D.Slot, D.SheetOpen: whether the slot is still free)
-- Events: listens On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, login, Listen DRIVE, Listen
--   DRIVE_CREW, Listen PROVIDER, Listen FOLD, Listen FONT_READY, login, On DISPLAY_SIZE_CHANGED, On UI_SCALE_CHANGED, On GLOBAL_MOUSE_DOWN,
--   On GLOBAL_MOUSE_UP, Listen SETTINGS (miniScale, scale), Listen WINDOW_DRAG,
--   Listen PAGE (in a drag); fires -
-- Standalone: no
-- Test: tests/drive/button_test.lua
-- From: Drive_Button.lua 1019-1615 (Wuber 2.2.1)
--
local ADDON, W = ...
local Mod = W.Module("Drive.Button", { "Drive.Cast", "Drive.Plan" })
local CastMod = W.Mod("Drive.Cast")
local PlanMod = W.Mod("Drive.Plan")
local COLORS, HEIGHT, WIDTH, btnDB = CastMod.COLORS, CastMod.HEIGHT, CastMod.WIDTH, CastMod.btnDB
local call, calls, isLeader, mode = CastMod.call, CastMod.calls, CastMod.isLeader, CastMod.mode
local now, raidTold, sorted, state = CastMod.now, CastMod.raidTold, CastMod.sorted, CastMod.state
local units = CastMod.units
local hook = PlanMod.hook
local DR = W.Drive

local plain, num, str = W.Plain, W.Num, W.Str

local B = DR.Button

local skinButton, skin -- (the look, below)

-- The words are fitted when they are set, to the room they have then. The button gets
-- its size (the slot's docked, WIDTH floating) and its anchors only when it is placed, which is
-- after the first paint at login and after the words change on docking, so a new place fits them
-- again (cheap: two labels, only when the place really changed).
local SLIM_H = 84
local function isSlim(b)
	if state.dockedNow then return true end
	local h = b and num(b:GetHeight())
	return h ~= nil and h <= SLIM_H
end

local fitTitle, layoutWords
local function refit(b)
	local T = W.Theme
	if not (T and T.Fit) then return end
	if b.sub then pcall(T.Fit, b.sub) end
	if b.title then pcall(fitTitle, b) end
	pcall(layoutWords, b)
end

-- (text fit, 2.6.0) the sub may take three lines at its own size (a longer sentence in German, French, Spanish,
-- Portuguese): then the title and the sub are lifted together, centred in the button above its accent, instead of the
-- sub shrinking or running into the accent. Two lines or fewer: the title just above the middle, the sub under it, as
-- always. Only the button's own words move (font strings), never the secure button, and only out of a fight.
local function subLines(b, px)
	local T, s = W.Theme, b.sub
	local text = (s.wuberText or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	if text == "" then return 0 end
	local l, r = num(s:GetLeft()), num(s:GetRight())
	local room = (l and r and r > l) and (r - l) or ((num(b:GetWidth()) or WIDTH) - 36)
	local margin = (T.FIT and tonumber(T.FIT.margin)) or 1.08
	local n, cur = 1, ""
	for word in text:gmatch("%S+") do
		local try = cur == "" and word or (cur .. " " .. word)
		local w = T.MeasureText(try, px, s.wuberWeight) * margin
		if cur ~= "" and w > room then
			n, cur = n + 1, word
			local ww = T.MeasureText(word, px, s.wuberWeight) * margin
			if room > 0 and ww > room then n = n + math.ceil(ww / room) - 1 end
		elseif cur == "" and room > 0 and w > room then
			n = n + math.ceil(w / room) - 1
			cur = word
		else
			cur = try
		end
	end
	return n
end

-- Step a title down the theme scale (never below body) without overwriting its wuberBase.
local function stepTitleTo(t, T, px)
	if not (T and T.SetFont and T.SIZE and t) then return end
	local wasBase = t.wuberBase
	pcall(T.SetFont, t, px, t.wuberWeight)
	t.wuberBase = wasBase
end

-- (3.0.0) How much taller than its letters' size the game draws a line of this label: nothing in Wuber's own font, about a tenth in the
-- Chinese and Korean clients' fonts, where the title stood above the card.
local function lineTaller(fs, px)
	local T, own = W.Theme, type(W.Locale) == "table" and W.Locale.font or nil
	if not own or not T.Try then return 1 end
	local h, n = num(T.Try(fs, "GetStringHeight")), math.max(1, tonumber(T.Try(fs, "GetNumLines")) or 1)
	local size = n * T.DrawnSize(px) + (n - 1) * T.Spacing(px)
	return h and size > 0 and math.min(1.15, math.max(1, h / size)) or 1 -- (the client fonts measured: 1.11 to 1.14)
end
layoutWords = function(b)
	local T, t, s = W.Theme, b.title, b.sub
	if not (T and T.DrawnSize and T.Spacing and T.MeasureText and T.Lines and t and s) then return end
	local slim = isSlim(b)
	-- in a fight the words stay where they are; a sub laid in the two-line place gets two lines (the "in combat" in
	-- front can make a third, which would run into the accent): it shrinks a little instead
	local fight = type(InCombatLockdown) == "function" and InCombatLockdown()
	local lines = (fight and (b.wordsAt or 2) == 2) and 2 or 3
	if s.wuberLines ~= lines then
		pcall(s.SetMaxLines, s, lines)
		pcall(T.Lines, s, lines)
	end
	if fight then return end
	local tpx, spx = t.wuberPx or t.wuberBase, s.wuberPx or s.wuberBase
	local ty, sy = 2, -6
	-- (3.0.0) floating, three lines in a font of taller lines stood on the bar, two close to it: placed as on the slim button
	local tall = not slim and lineTaller(s, spx) > 1 and math.max(subLines(b, spx), tonumber(T.Try(s, "GetNumLines")) or 1) >= 2
	if slim or tall then
		local h = num(b:GetHeight()) or HEIGHT
		local usable = h - 3 -- above the 3px bottom accent bar
		local numLines = tonumber(T.Try and T.Try(s, "GetNumLines")) or 1
		local hasSub = (s.wuberText or "") ~= ""
		local sl = hasSub and math.min(3, math.max(1, math.max(subLines(b, spx), numLines))) or 0
		local tl = (t.wuberWrapped or (t.wuberLines or 1) >= 2) and 2 or 1
		-- On a slim button, a 2-line title + 3-line sub exceeds 69px: collapse title to 1 line when sub needs 3 lines.
		if tl >= 2 and sl >= 3 then
			t.wuberLines = nil
			t.wuberWrapped = false
			pcall(t.SetWordWrap, t, false)
			tl = 1
		end
		local tTall, sTall = lineTaller(t, tpx), lineTaller(s, spx)
		local th = math.ceil(tTall * (tl * T.DrawnSize(tpx) + (tl - 1) * T.Spacing(tpx)))
		-- Under a 2-line title on a slim button, reserve room for 2 sub lines so a borderline real wrap stays above the bar,
		-- where there is room for them.
		if tl >= 2 and hasSub and sl < 2 and th + 2 + sTall * (2 * T.DrawnSize(spx) + T.Spacing(spx)) <= usable then sl = 2 end
		local sh = hasSub and math.ceil(sTall * (sl * T.DrawnSize(spx) + (sl - 1) * T.Spacing(spx))) or 0
		local gap = hasSub and 4 or 0
		local total = th + gap + sh
		if hasSub and total > usable - 2 then gap, total = 2, th + 2 + sh end
		-- Never shrink below body (14): if a display/title/heading line + sub exceeds the slim height, step the title down.
		-- (3.0.0) Over two lines a big title touched the card's edge: there it gives way for a little air (3 above, 3 over the bar).
		local goal = (total > usable or sl ~= 2) and usable or usable - 6
		if hasSub and total > goal and tl == 1 and T.SCALE and T.SIZE then
			local bodyPx = T.SIZE.body or 14
			for i = #T.SCALE, 1, -1 do
				local cand = T.SCALE[i]
				if cand < tpx and cand >= bodyPx then
					local cth = math.ceil(tTall * T.DrawnSize(cand))
					local ctot = cth + gap + sh
					if ctot <= goal or cand == bodyPx then
						stepTitleTo(t, T, cand)
						tpx, th, total = cand, cth, ctot
						if ctot <= goal then break end
					end
				end
			end
		end
		if hasSub and total > usable then gap, total = 0, th + sh end
		-- Centre inside the slim button above the 3px bottom accent bar (center is +1.5 from LEFT).
		local top = math.min(h / 2, math.max(-h / 2 + 3 + total, total / 2 + 1.5))
		-- (room kept for a second line the game does not draw: the words as low as that line would allow)
		if tl == 1 and sl == 2 and numLines == 1 then top = math.min(top, -h / 2 + 5 + total) end
		ty = math.floor(top - th + 0.5)
		sy = ty - gap
	else
		local sl = math.max(subLines(b, spx), tonumber(T.Try and T.Try(s, "GetNumLines")) or 1)
		if sl >= 3 then
			local h = num(b:GetHeight()) or HEIGHT
			-- (a title allowed two lines keeps word wrap on: the game may wrap it where the estimate saw one line)
			local tl = (t.wuberWrapped or (t.wuberLines or 1) >= 2) and 2 or 1
			local th = tl * T.DrawnSize(tpx) + (tl - 1) * T.Spacing(tpx)
			local total = th + 8 + sl * T.DrawnSize(spx) + (sl - 1) * T.Spacing(spx)
			local top = math.min(h / 2 - 4, total / 2 + 1.5) -- (1.5 up: the accent takes the bottom 3)
			ty = math.floor(top - th + 0.5)
			sy = ty - 8
		end
	end
	if b.wordsAt == ty and b.wordsSubAt == sy then return end
	b.wordsAt, b.wordsSubAt = ty, sy
	t:ClearAllPoints()
	t:SetPoint("BOTTOMLEFT", b, "LEFT", 20, ty)
	t:SetPoint("BOTTOMRIGHT", b, "RIGHT", -16, ty)
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", b, "LEFT", 20, sy)
	s:SetPoint("TOPRIGHT", b, "RIGHT", -16, sy)
end

-- (round 33, HUNT-117) A title that is still too wide at the smallest size (three jobs owed: "Thank Elm,
-- Wuber tip for Birch, Remove Elm") wraps onto a second line at that size, growing upward from its
-- bottom anchor (the subtitle sits under it), instead of losing its last job to "...". A title that
-- fits keeps its single big line. On a slim docked button (height <= 84), heading titles and titles
-- over a 3-line subtitle stay on one line so nothing overflows the button.
fitTitle = function(b)
	local T, t = W.Theme, b.title
	if not (T and T.Fit and T.MeasureText and T.SetFont and t and t.wuberBase) then return end
	local min = t.wuberMin or T.SIZE.body
	local text = t.wuberText or ""
	-- (ING-01) the game gives NO value for a label it has not placed yet: take one value of each, then a number
	local l, r = t:GetLeft(), t:GetRight()
	l, r = W.Num(l), W.Num(r)
	local room = l and r and r > l and r - l or nil
	local base = t.wuberBig or t.wuberBase
	t.wuberBig = base
	local function wrapFor(on)
		if on then
			t.wuberLines = 2
			pcall(T.SetFont, t, min, t.wuberWeight)
		else
			t.wuberLines = nil
			t.wuberWrapped = false
			-- (2.6.0) one line: no word wrap left on from a two-line title before, or the game wraps a title our
			-- estimate fits (and IsTruncated never says it is too wide), above the lifted words (layoutWords)
			pcall(t.SetWordWrap, t, false)
			pcall(T.SetFont, t, base, t.wuberWeight)
		end
		pcall(T.Fit, t)
	end
	wrapFor(false)
	if isSlim(b) then
		-- Heading titles (e.g. "Paused: crew not complete") must stay on one line (pause_title_screens contract).
		if b.plan and b.plan.titleSize == "heading" then return end
		-- A 2-line title only fits cleanly inside 72px when the subtitle takes 2 lines or fewer.
		local s = b.sub
		if s and (s.wuberText or "") ~= "" then
			local spx = s.wuberPx or s.wuberBase or T.SIZE.body
			local sl = math.max(subLines(b, spx), tonumber(T.Try and T.Try(s, "GetNumLines")) or 1)
			if sl >= 3 then return end
		end
	end
	local tooWide = t.wuberPx and t.wuberPx <= min and pcall(t.IsTruncated, t) and t:IsTruncated() == true
	if not tooWide and room then
		tooWide = T.MeasureText(text, min, t.wuberWeight) > room
	end
	if tooWide then wrapFor(true) end
end

---------------------------------------------------------------------------
-- Size, place, key
---------------------------------------------------------------------------

-- Until a size is chosen, a small game window gets a bigger button: the game shrinks
-- everything with the window, so a window half as tall as a 4K screen draws it at ~1.7.
-- Not on game windows 1280 px wide or less (several windows on one screen): there it stays 1.0.
-- (2.6.5) Nor on ones 800 px tall or less (a 1366x768 laptop drew it at 2.2, half the screen with its console).
function DR.AutoScale()
	if type(GetPhysicalScreenSize) ~= "function" then return 1 end
	local ok, w, h = pcall(GetPhysicalScreenSize)
	w = ok and num(w) or nil
	h = ok and num(h) or nil
	if not h or h <= 0 then return 1 end
	if w and w > 0 and w <= 1280 then return 1 end
	if h <= 800 then return 1 end
	return math.max(1, math.min(2.2, math.floor(1800 / h * 10 + 0.5) / 10))
end

-- (E3) The console under the floating button (UI.Driver.Mini) says how large it is: its least width, its height with that many
-- riders (nil: as a rule) and the most riders it lists, in its own units. No console: no room is kept for one.
local function miniSize(rows)
	local D = W.Driver
	if type(D) ~= "table" or type(D.MiniSize) ~= "function" then return 0, 0, 0 end
	return D.MiniSize(rows)
end

-- (2.6.5) Small game windows: until a size is chosen, the button and its console under it (miniSize)
-- take at most 30% of the screen's width and 45% of its height on a short screen (1280x720 or 1366x768 at UI scale 1),
-- a share that grows to 40% and 75% on a tall one (T.ScreenShare), so big screens keep the size they had. Never under
-- SHARE_MIN (the console's smallest texts stay readable). A size the player chose (Big button size) is kept as chosen.
local SHARE_SHORT, SHARE_TALL, SHARE_MIN = { 0.30, 0.45 }, { 0.40, 0.75 }, 0.8
local function shareCap()
	local T = W.Theme
	local _, tall = miniSize()
	local s = T and T.ScreenShare and T.ScreenShare(WIDTH, HEIGHT + tall, SHARE_SHORT, SHARE_TALL)
	return s and math.max(SHARE_MIN, s) or nil
end

function DR.Scale()
	local b = btnDB()
	if b.sizeSet then return math.max(0.5, math.min(3, tonumber(b.scale) or 1)) end
	local s, cap = DR.AutoScale(), shareCap()
	-- on the Big button size slider's 10% steps (never above the cap), so the slider shows the size in use
	if cap and cap < s then s = math.max(SHARE_MIN, math.floor(cap * 10 + 1e-6) / 10) end
	return s
end

-- A size chosen (0.5 to 3), or nil: back to fitting the window.
function DR.SetScale(n)
	local b = btnDB()
	n = tonumber(n)
	if n then
		b.scale, b.sizeSet = math.max(0.5, math.min(3, n)), true
	else
		b.sizeSet = false
	end
	B.Place()
	call("Changed")
	return DR.Scale()
end

-- (You Drive, You Decide) the place the player gave the big button is kept per character (W.Char().btnPos), and
-- the main window never moves it. A character with none of its own takes the account's old place (btnDB().pos)
-- once, so nobody's button jumps after the update; false: this character reset it (it is automatic again).
local function validPos(p) return type(p) == "table" and type(p[1]) == "string" end
local function charStore()
	if not W.myKey or W.myKey == "?" or type(W.Char) ~= "function" then return nil end
	local ok, c = pcall(W.Char)
	return ok and type(c) == "table" and c or nil
end
local function placedPos()
	local c = charStore()
	if not c then
		local p = btnDB().pos
		return validPos(p) and p or nil
	end
	if c.btnPos == nil then
		local a = btnDB().pos
		if not validPos(a) then return nil end
		c.btnPos = { a[1], a[2], a[3], a[4] }
	end
	return validPos(c.btnPos) and c.btnPos or nil
end

-- the place the player gave the big button (this character's), or nil: automatic
function DR.PlacedPosition() return placedPos() end

-- puts a place back (Settings' Undo of Reset place); nil or not a place: automatic
function DR.SetPlacedPosition(p)
	if not validPos(p) then p = nil end
	local c = charStore()
	if c then c.btnPos = p or false end
	btnDB().pos = p
	state.sig = nil
	B.Place()
end

function DR.ResetPosition()
	local c = charStore()
	if c then c.btnPos = false end
	btnDB().pos = nil
	state.sig = nil
	B.Place()
end

local function savePosition()
	local b = DR.button
	if not b then return end
	local point, _, relative, x, y = b:GetPoint(1)
	if point then
		-- (AUD-103) the offsets are in the button's own scale (shrunk beside the open phone); placeFloating
		-- reads them at the chosen size, so convert
		local k = (tonumber(plain(b:GetScale())) or 1) / DR.Scale()
		local p = { point, relative or point, (tonumber(x) or 0) * k, (tonumber(y) or 0) * k }
		local c = charStore()
		if c then c.btnPos = p end
		-- the account's last placed place: the seed for a character that has none yet
		btnDB().pos = { p[1], p[2], p[3], p[4] }
	end
end

-- The key that presses the button. The key is account-wide, so it is bound only on a
-- character where Wuber's engine runs (no Ritual Rides or other provider driving, a Warlock or
-- a crew member): on any other character the key keeps its own action.
function DR.ApplyBinding()
	W.AfterCombat(function()
		local b = DR.button
		if not b or type(ClearOverrideBindings) ~= "function" then return end
		ClearOverrideBindings(b)
		local active = call("Lock") == nil and call("Active") == true
		state.bindActive = active
		if not active then return end
		local key = btnDB().key
		if type(key) == "string" and key ~= "" and type(SetOverrideBindingClick) == "function" then
			SetOverrideBindingClick(b, true, key, "WuberDriveButton", "LeftButton")
		end
	end)
end

-- A key for the button ("F5", "SHIFT-1"), or nil to clear it.
function DR.SetKey(key)
	key = str(key)
	if key then
		key = key:upper():gsub("%s+", "")
		if key == "" or key == "NONE" or key == "ESCAPE" then key = nil end
	end
	btnDB().key = key
	DR.ApplyBinding()
	call("Changed")
	return key
end

---------------------------------------------------------------------------
-- Showing, docking, floating
---------------------------------------------------------------------------

local function N(v)
	v = plain(v)
	return type(v) == "number" and v or nil
end

-- Whether the button belongs on screen at all, docked or floating.
local function wanted()
	if call("Lock") ~= nil then return false end
	if call("Active") ~= true then return false end
	local b = btnDB()
	if state.dockedNow then return true end -- (AUD-104) the slot is really in use, not just handed over
	if b.shown == false then return false end
	if not call("IsOpen") and not b.keepClosed then
		local n = 0
		for _ in pairs(DR.customers or {}) do n = n + 1 end
		if n == 0 then return false end
	end
	return true
end

-- The layer of the docked button: always one that no click in the window can lift the window into (WuberFrame is a toplevel
-- frame: the game raises it above every frame of its own strata whenever it is shown or clicked).
--   the window in its usual layer: FULLSCREEN_DIALOG, a hundred levels above it, as its other secure overlays (the author 18 Nov);
--   (3.0.0) the window in that layer itself (the world map is open, or it was opened from the game's Options), or the map at the
--   top of it: TOOLTIP, at a LOW level. In a fight the button can't be moved, and once its slot is gone the window goes above it
--   there: at the last level (10000) nothing could, and its old place was a dead spot.
local TOP_LEVEL = 0 -- (tips stand on TOOLTIP too, at level 1: they stay over the button)
local function dockLayer()
	local win, kit = WuberFrame, W.Mod("UI.Kit")
	local wl = win and N(win:GetFrameLevel()) or 0
	local strata, level = "FULLSCREEN_DIALOG", math.min(10000, wl + 100)
	if not (kit and kit.OverMap and kit.StrataRank) then return strata, level end
	local usual, mapKey = kit.StrataRank(strata), nil
	strata, level, mapKey = kit.OverMap(strata, level)
	local wr = win and win.GetFrameStrata and kit.StrataRank(win:GetFrameStrata()) or 0
	-- (the map shows: the window follows it into that layer within a second, so the button does not wait for it)
	if wr < usual and (mapKey or "") == "" then return strata, level end
	level = wr > usual and math.min(10000, wl + 100) or TOP_LEVEL
	strata, level = kit.OverMap("TOOLTIP", level, false)
	return strata, level
end

local function placeDocked(b, slot)
	-- (issue 11) while the window is dragged out of combat the card is anchored to its slot, so it moves with
	-- the window every frame; nothing here moves it until the drag ends
	if state.following then return true end
	local l, bt = N(slot:GetLeft()), N(slot:GetBottom())
	local w, h = N(slot:GetWidth()), N(slot:GetHeight())
	local se = N(slot:GetEffectiveScale())
	local ue = N(UIParent:GetEffectiveScale())
	if not (l and bt and w and h and se and ue) or w <= 0 or h <= 0 or ue <= 0 then return false end
	local s = se / ue
	local kit = W.Mod("UI.Kit")
	local strata, level = dockLayer()
	local sx, sy = 0, 0
	if kit and kit.ScreenOrigin then sx, sy = kit.ScreenOrigin() end
	local sig = ("D%.1f:%.1f:%.1f:%.1f:%.4f:%s:%d:%.1f:%.1f"):format(l, bt, w, h, s, tostring(strata), level, sx, sy)
	-- (the live layer too: the game moves levels by itself when it raises a window, so what was set last proves nothing)
	if state.sig ~= sig or b:GetFrameStrata() ~= strata or N(b:GetFrameLevel()) ~= level then
		b:SetFrameStrata(strata)
		b:SetFrameLevel(level)
		b:SetScale(s)
		b:ClearAllPoints()
		-- (2.9.1) from UIParent's corner, wherever a UI addon put it (UI.Kit ScreenOrigin), as UI.Secure's overlays
		local ox, oy = 0, 0
		if kit and kit.ScreenOrigin then ox, oy = kit.ScreenOrigin() end
		b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - ox / se, bt - oy / se)
		b:SetSize(w, h)
		state.sig = sig
		refit(b)
	end
	return true
end

-- The floating button and the mini console under it (miniSize, at the
-- button's scale) must stay on screen and clear of the open phone. The handset hangs outside
-- WuberFrame (bezel at the sides, status bar on top, home strip below), so its box is the
-- window padded by UI.PHONE. In UIParent units; nil when the window is not shown.
local winBoxBuf = {}
local settledWinBox = {}
local function copyWinBox(live)
	if not live then return nil end
	settledWinBox[1], settledWinBox[2], settledWinBox[3], settledWinBox[4] = live[1], live[2], live[3], live[4]
	return settledWinBox
end
local function windowBox()
	local win = WuberFrame
	if type(win) ~= "table" or type(win.IsShown) ~= "function" or not win:IsShown() then return nil end
	local l, r, bt, tp = N(win:GetLeft()), N(win:GetRight()), N(win:GetBottom()), N(win:GetTop())
	local we, ue = N(win:GetEffectiveScale()), N(UIParent:GetEffectiveScale())
	if not (l and r and bt and tp and we and ue) or ue <= 0 then return nil end
	local ph = (W.UI and W.UI.PHONE) or {}
	local bz = N(ph.bezel) or 8
	local top = bz + (N(ph.status) or 26)
	local bot = bz + (N(ph.home) or 15)
	winBoxBuf[1] = (l - bz) * we / ue
	winBoxBuf[2] = (r + bz) * we / ue
	winBoxBuf[3] = (bt - bot) * we / ue
	winBoxBuf[4] = (tp + top) * we / ue
	return winBoxBuf
end

-- (round 244, HUNT-07) the phone's clickable controls now (every shown, mouse-taking Button or CheckButton under the
-- window: its tabs, back arrows, the Me | Crew switch), in UIParent units { l, r, b, t }. Only asked for when no place is clear.
local function phoneControls()
	local out, win = {}, WuberFrame
	local ue = N(UIParent:GetEffectiveScale())
	if type(win) ~= "table" or not ue or ue <= 0 or type(win.GetChildren) ~= "function" then return out end
	local function walk(f, depth)
		if depth > 40 or type(f) ~= "table" then return end -- (the rows of a list lie some twenty frames deep)
		local ot = type(f.GetObjectType) == "function" and f:GetObjectType() or nil
		if (ot == "Button" or ot == "CheckButton") and f:IsVisible() and f:IsMouseEnabled() then
			local l, r, bt, tp, e = N(f:GetLeft()), N(f:GetRight()), N(f:GetBottom()), N(f:GetTop()), N(f:GetEffectiveScale())
			if l and r and bt and tp and e and r - l > 1 and tp - bt > 1 and (N(f:GetEffectiveAlpha()) or 1) > 0.05 then
				local k = e / ue
				out[#out + 1] = { l * k, r * k, bt * k, tp * k }
			end
		end
		if type(f.GetChildren) == "function" then
			for _, c in ipairs({ f:GetChildren() }) do walk(c, depth + 1) end
		end
	end
	walk(win, 0)
	return out
end

local function boxKey(bx)
	return bx and ("%.0f:%.0f:%.0f:%.0f"):format(bx[1], bx[2], bx[3], bx[4]) or "-"
end

-- After the normal anchor is set: when the button or its console would sit under the phone or
-- run off the screen, move the anchor (never the saved position) to the nearest clear place:
-- right of it, left of it, below it, above it. At its default place (free: none
-- saved) it keeps clear of the chat frame too; a place the player chose is theirs.
-- and the shown action bars and party frames (UI.HudBoxes): one moving re-places it
-- the minimap and Wuber's button on its rim, in UIParent units: { l, r, b, t } or nil. At its default
-- place the big button and its console keep off it (they sat on it at size 2.2).
local mmBox = { 0, 0, 0, 0 }
local function addFrameBox(f, ue, has)
	if type(f) == "table" and type(f.IsVisible) == "function" and f:IsVisible() then
		local l, r, bt, tp, e = N(f:GetLeft()), N(f:GetRight()), N(f:GetBottom()), N(f:GetTop()), N(f:GetEffectiveScale())
		if l and r and bt and tp and e then
			local k = e / ue
			l, r, bt, tp = l * k, r * k, bt * k, tp * k
			if has then
				if l < mmBox[1] then mmBox[1] = l end
				if r > mmBox[2] then mmBox[2] = r end
				if bt < mmBox[3] then mmBox[3] = bt end
				if tp > mmBox[4] then mmBox[4] = tp end
			else
				mmBox[1], mmBox[2], mmBox[3], mmBox[4] = l, r, bt, tp
				has = true
			end
		end
	end
	return has
end

local function minimapBox()
	local ue = N(UIParent:GetEffectiveScale())
	if not ue or ue <= 0 then return nil end
	local has = addFrameBox(rawget(_G, "Minimap"), ue, false)
	has = addFrameBox(rawget(_G, "WuberMinimapButton"), ue, has)
	return has and mmBox or nil
end

-- the console's height now (its own units), or nil while it is hidden
local function miniHeight()
	local m = rawget(_G, "WuberDriveMini")
	return type(m) == "table" and type(m.IsShown) == "function" and m:IsShown() and N(m:GetHeight()) or nil
end

local function chatKey()
	local f, hud = W.UI and W.UI.ChatBox, W.UI and W.UI.HudBoxes
	local k = boxKey(type(f) == "function" and f() or nil) .. "|" .. boxKey(minimapBox()) -- the minimap too
	if type(hud) == "function" then
		for _, x in ipairs(hud()) do k = k .. "|" .. boxKey(x) end
	end
	return k
end

local function keepClear(b, s, free, placed)
	local ue = N(UIParent:GetEffectiveScale())
	local sw, sh = N(UIParent:GetWidth()), N(UIParent:GetHeight())
	local l, bt = N(b:GetLeft()), N(b:GetBottom())
	local be = N(b:GetEffectiveScale())
	state.solo, state.miniRows = false, nil -- (no row cap left over when there is no geometry yet)
	if not (ue and ue > 0 and sw and sh and l and bt and be) then return end
	local k = be / ue
	l, bt = l * k, bt * k
	-- (2.9.0, any size) a Large console is wider than the button it hangs from (3.0.0: under its middle): the room kept is as
	-- wide as the wider of the two, so it keeps off the window and on the screen at every size. out: how far it reaches past the
	-- button on each side; l and x below are that room's left edge, not the button's
	local dsz = W.UI and type(W.UI.DriveScale) == "function" and N(W.UI.DriveScale()) or 1
	local mw, tall, most = miniSize()
	local gw = math.max(mw, WIDTH) * s * math.max(1, dsz)
	local out = (gw - WIDTH * s) / 2
	l = l - out
	local bh = HEIGHT * s
	-- (You Drive, You Decide) a place the player chose ignores the main window: only the screen's edge clamps it
	local bx = (not placed) and state.winBox or nil
	-- clear of the action bars and party frames too (UI.ClearOfHud), and not only at
	-- the default place: a place the player chose that the open phone pushes it off is no longer
	-- theirs, so where it goes instead keeps off the chat and the bars as well
	local away = W.UI and (W.UI.ClearOfHud or W.UI.ClearOfChat)
	if type(away) ~= "function" then away = nil end
	local pushed = false
	-- at its default place: off the minimap too (an avoid box, as the phone)
	local mm = free and minimapBox() or nil
	local avoid = bx and { bx } or nil
	if mm then
		avoid = avoid or {}
		avoid[#avoid + 1] = mm
	end
	-- boxes gh tall whose top is the button's top (the console hangs under it)
	local function hits(px, py, gh)
		return bx and px < bx[2] and px + gw > bx[1] and py < bx[4] and py + gh > bx[3]
	end
	-- (where the player put it the button may stand at the screen's very edge: its console steps back onto the screen by itself)
	local edge = placed and out or 0
	local function clamp(px, py, gh)
		return math.max(-edge, math.min(math.max(-edge, sw - gw + edge), px)), math.max(0, math.min(math.max(0, sh - gh), py))
	end
	-- the nearest place clear of the phone (right of it, left, below, above), then off the chat
	-- where that keeps it clear of the phone; nil: none clear of the phone
	-- (third value: false when it still covers the chat or the bars)
	local function find(gh)
		local x, y = clamp(l, bt + bh - gh, gh)
		if hits(x, y, gh) then
			pushed = true
			for _, c in ipairs({ { bx[2] + 8, y }, { bx[1] - 8 - gw, y }, { x, bx[3] - 8 - gh }, { x, bx[4] + 8 } }) do
				local cx, cy = clamp(c[1], c[2], gh)
				if not hits(cx, cy, gh) then
					x, y = cx, cy
					break
				end
			end
			if hits(x, y, gh) then return nil end
		end
		local clear, onMap = true, false
		if away and (free or pushed) then
			local nx, ny, _, ok = away(x, y, gw, gh, avoid)
			-- the minimap gives way to the chat and the bars: only where a place clear of all of them exists
			-- (fourth value: true when it sits on the minimap for that)
			if ok == false and mm then
				local ax, ay, _, ok2 = away(x, y, gw, gh, bx and { bx } or nil)
				if ok2 ~= false then nx, ny, ok, onMap = ax, ay, ok2, true end
			end
			x, y = nx, ny
			clear = ok ~= false
		end
		return x, y, clear, onMap
	end
	-- the room kept for the console is what the screen has under the button: a big button on a
	-- short screen (2.2 on 768 units: 880 with the whole console) went off the top; now its top stays on it
	-- and when the whole console can't fit under it anyway, room for the console as it is now (so a short box
	-- can still keep off the chat and the minimap)
	-- (2.9.0) the console has its own size on top of the button's (W.UI.DriveScale: Small, Medium = 1, Large)
	local ms = s * dsz
	local room = tall * ms
	local mh = miniHeight()
	local function asNow() state.miniKey = tostring(mh and math.floor(mh + 0.5) or "-") end -- the watch re-places when it changes
	local function rowsRoom(n) return select(2, miniSize(n)) * ms + 8 end
	state.miniKey, state.miniRows = nil, nil
	-- (2.6.5) a console taller than it is as a rule (four rows with the "+N more" line and its foot) gets room for its whole
	-- height, so its foot keeps off the chat on a short screen (1024x768: 17 more reached into the chat); re-placed when it changes
	if mh and mh * ms + 8 > room then
		room = mh * ms + 8
		asNow()
	end
	if bh + room > sh then
		-- (round 31, HUNT-94) and the console has only the rows that room holds (B.MiniRows; "+N more in Wuber's
		-- Drive tab" says where the rest are): a raid-sized list at 2.2 on 768 units hung 20 off the bottom
		local n = most
		while n > 0 and rowsRoom(n) > sh - bh do n = n - 1 end
		if n < most then state.miniRows = n end
		room = math.min(mh and (mh * ms + 8) or rowsRoom(n), rowsRoom(n))
		asNow()
	end
	local gh = bh + math.max(0, math.min(room, sh - bh))
	local x, y, clear, onMap = find(gh)
	-- and where room for the whole console leaves no place clear of the chat, the bars and the
	-- minimap (a big button on the square screen): room for the console as it is now, if that has one
	if onMap or (x and not clear) then asNow() end -- (the console showing or growing may change this)
	if (onMap or (x and not clear)) and mh and bh + mh * s + 8 < gh - 0.5 then
		local g2 = bh + mh * s + 8
		local x2, y2, c2, m2 = find(g2)
		if x2 and c2 and not m2 then
			x, y, clear, onMap, gh = x2, y2, c2, m2, g2
			asNow()
		end
	end
	-- (round 19 review) no room for the console beside the open phone (the unfolded phone on a
	-- square window): the button alone, above or below it, and its console waits (B.Solo).
	-- also when the console's only place would cover the chat or the bars and the
	-- button alone has a clear one
	if bx and (not x or not clear) then
		-- (round 31) a shorter console first: fewer rows where that has a clear place
		for n = (state.miniRows or most) - 1, 1, -1 do
			local g = bh + rowsRoom(n)
			local x2, y2, c2, m2 = find(g)
			if x2 and c2 and g < gh - 0.5 then
				x, y, clear, onMap, gh, state.miniRows = x2, y2, c2, m2, g, n
				break
			end
		end
	end
	if bx and (not x or not clear) then
		state.miniRows = nil
		local sx, sy, sclear = find(bh)
		if sx and (not x or sclear) then x, y, gh, state.solo = sx, sy, bh, true end
	end
	state.chatKey = (free or pushed) and chatKey() or nil
	-- no clear place on this screen (a small game window, a big button, the phone
	-- unfolded): the least covered of the four, and the caller lifts the button above the
	-- window. It stayed under it, where nobody could see it until the window moved.
	-- (round 31, HUNT-92) and the button alone (B.Solo): its console there lay over the middle of the phone.
	-- (HUNT-07) the corners of the screen are tried too: the least covered is then a corner, over the edge of
	-- the phone (its tab bar or its bottom tabs), never over the middle of a page (it sat on Earnings'
	-- Me | Crew switch, so a tap on Crew pressed the button)
	local over = false
	if not x then
		gh, state.solo = bh, true
		local function area(px, py)
			local w = math.min(px + gw, bx[2]) - math.max(px, bx[1])
			local h = math.min(py + gh, bx[4]) - math.max(py, bx[3])
			return (w > 0 and h > 0) and w * h or 0
		end
		-- (round 244, HUNT-07) what counts first is the phone's clickable controls covered (a tap on one must never
		-- reach the big button), then the phone's area: a place over the phone's art only beats one over its tabs
		local ctl = phoneControls()
		local function hitArea(px, py)
			local sum = 0
			for _, c in ipairs(ctl) do
				local w = math.min(px + gw, c[2]) - math.max(px, c[1])
				local h = math.min(py + gh, c[4]) - math.max(py, c[3])
				if w > 0 and h > 0 then sum = sum + w * h end
			end
			return sum
		end
		local function worse(a1, a2, b1, b2) return a1 < b1 - 0.5 or (a1 < b1 + 0.5 and a2 < b2 - 0.5) end
		x, y = clamp(l, bt + bh - gh, gh)
		local bestC = hitArea(x, y)
		local best = area(x, y)
		for _, c in ipairs({ { bx[2] + 8, y }, { bx[1] - 8 - gw, y }, { x, bx[3] - 8 - gh }, { x, bx[4] + 8 },
			{ 0, 0 }, { sw, 0 }, { 0, sh }, { sw, sh } }) do
			local cx, cy = clamp(c[1], c[2], gh)
			local a, ca = area(cx, cy), hitArea(cx, cy)
			if worse(ca, a, bestC, best) then x, y, best, bestC = cx, cy, a, ca end
		end
		-- (every place covers a control: a grid over the screen, the least control area, then the least phone area)
		if bestC > 0.5 and #ctl > 0 then
			local nx, ny = 48, 36
			for i = 0, nx do
				for j = 0, ny do
					local cx, cy = clamp((sw - gw) * i / nx, (sh - gh) * j / ny, gh)
					local ca = hitArea(cx, cy)
					if ca < bestC + 0.5 then
						local a = area(cx, cy)
						if worse(ca, a, bestC, best) then x, y, best, bestC = cx, cy, a, ca end
					end
				end
			end
		end
		over = best > 0
	end
	local nb = y + gh - bh -- the button's bottom
	if math.abs(x - l) < 0.5 and math.abs(nb - bt) < 0.5 then return over end
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (x + out) / s, nb / s)
	return over
end

-- The window box the button has made room for. It follows the window only once the box has
-- changed and then held still for one tick, so a drag or a fold tween never churns the secure
-- button. True when it changed.
local function sameBox(a, b)
	if a == nil and b == nil then return true end
	if not a or not b then return false end
	return math.floor(a[1] + 0.5) == math.floor(b[1] + 0.5)
		and math.floor(a[2] + 0.5) == math.floor(b[2] + 0.5)
		and math.floor(a[3] + 0.5) == math.floor(b[3] + 0.5)
		and math.floor(a[4] + 0.5) == math.floor(b[4] + 0.5)
end

local function settleWindow(first)
	local live = windowBox()
	if not first and state.winKey ~= nil and sameBox(live, state.winBox) then
		state.winSeen = nil
		return false
	end
	local k = boxKey(live)
	if state.winKey == nil and first then
		state.winBox, state.winKey = copyWinBox(live), k
		return true
	end
	if k == state.winKey then
		state.winSeen = nil
		return false
	end
	if state.winSeen ~= k then
		state.winSeen = k
		return false
	end
	state.winBox, state.winKey, state.winSeen = copyWinBox(live), k, nil
	return true
end

-- the largest size, below s and not under FIT_MIN, at which the button (with its console, or alone)
-- fits right or left of the open phone's box bx; nil: none
local FIT_MIN = 0.8
-- (prep-242 r3 H) the floating button that must lie over the open phone: above every layer the window raises
-- (sheet holders at 400 plus the sheet's 50, header buttons lifted to 700)
local OVER_LEVEL = 800
local function fitBeside(bx, s)
	local sw = N(UIParent:GetWidth())
	if not (bx and sw) then return nil end
	local room = math.max(bx[1] - 8, sw - bx[2] - 8) - 2
	local fit = math.floor(room / math.max((miniSize()), WIDTH) * 100) / 100
	if fit >= FIT_MIN and fit < s - 0.005 then return fit end
	return nil
end

-- the button and its console in UIParent units, or nil
local function shownBox(f)
	local ue = N(UIParent:GetEffectiveScale())
	if type(f) ~= "table" or type(f.IsShown) ~= "function" or not f:IsShown() or not ue or ue <= 0 then return nil end
	local l, r, bt, tp, e = N(f:GetLeft()), N(f:GetRight()), N(f:GetBottom()), N(f:GetTop()), N(f:GetEffectiveScale())
	if not (l and r and bt and tp and e) then return nil end
	local k = e / ue
	return { l * k, r * k, bt * k, tp * k }
end
local function unionBox(b)
	local a, m = shownBox(b), shownBox(rawget(_G, "WuberDriveMini"))
	if a and m then return { math.min(a[1], m[1]), math.max(a[2], m[2]), math.min(a[3], m[3]), math.max(a[4], m[4]) } end
	return a
end

-- (You Drive, You Decide) where a placed floating button and its console stand, for the main window to open
-- beside (UI.Toggle); nil: not placed, docked or never shown on this character.
-- (3.0.0) A driver who is still closed has neither on the screen: where they come up once they open, with the
-- console as tall as it is as a rule. The window opened over that place, and the button then lay on the customers.
function B.PlacedBox()
	local b = DR.button
	if not (b and placedPos()) or state.dockedNow then return nil end
	if b:IsShown() then return unionBox(b) end
	if btnDB().shown == false or call("Active") ~= true then return nil end
	local l, bt, tp, ue, e = N(b:GetLeft()), N(b:GetBottom()), N(b:GetTop()), N(UIParent:GetEffectiveScale()), N(b:GetEffectiveScale())
	if not (l and bt and tp and ue and e) or ue <= 0 then return nil end
	local k = e / ue
	local mw, tall = miniSize()
	local size = W.UI and type(W.UI.DriveScale) == "function" and N(W.UI.DriveScale()) or 1
	local wide = math.max(mw, WIDTH) * math.max(1, size) * k -- (as in keepClear)
	local left = l * k - (wide - WIDTH * k) / 2 -- (the console hangs under the button's middle, and steps back onto the screen)
	left = math.max(0, math.min(left, (N(UIParent:GetWidth()) or math.huge) - wide))
	return { left, left + wide, math.max(0, (bt - tall * size) * k), tp * k }
end

local function placeFloating(b)
	local pos = placedPos()
	local placed = pos ~= nil
	local s = DR.Scale()
	local free = not (type(pos) == "table" and type(pos[1]) == "string")
	local key = type(pos) == "table" and table.concat({ tostring(pos[1]), tostring(pos[2]), tostring(pos[3]), tostring(pos[4]) }, ":") or "centre"
	settleWindow(true)
	local kit = W.Mod("UI.Kit")
	local mapKey -- (the third return: 'a and f()' would keep only the first, and the open map would never re-place the button)
	if kit and kit.OverMap then mapKey = select(3, kit.OverMap("MEDIUM", 0)) end
	local sig = ("F%s:%.3f:%s:%s"):format(key, s, tostring(state.winKey), tostring(mapKey or ""))
	if state.sig == sig then return end
	b:SetFrameStrata("MEDIUM")
	-- (S1) only when the scale really changes: this re-places while the window folds
	local cur = N(b:GetScale())
	if not cur or math.abs(cur - s) > 0.0001 then b:SetScale(s) end
	b:SetSize(WIDTH, HEIGHT)
	b:ClearAllPoints()
	if not free then
		b:SetPoint(pos[1], UIParent, type(pos[2]) == "string" and pos[2] or pos[1], tonumber(pos[3]) or 0, tonumber(pos[4]) or 0)
	else
		b:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
	end
	-- no clear place at the chosen size beside the open phone (1.5 or 2.2 on a 1365 or 1331 unit wide
	-- screen): a smaller button where it fits beside it, never under FIT_MIN; the chosen size again once the
	-- phone shuts or moves (a new window box re-places it). Out of combat, as every place.
	local over = keepClear(b, s, free, placed)
	if placed then
		-- the window never moves it: where they meet, the button lies above the window (below) and stays clickable
		local ub, wb = unionBox(b), state.winBox
		over = ub ~= nil and wb ~= nil and ub[1] < wb[2] and ub[2] > wb[1] and ub[3] < wb[4] and ub[4] > wb[3]
	end
	local fit = over and not placed and fitBeside(state.winBox, s)
	if fit then
		b:SetScale(fit)
		b:ClearAllPoints()
		if not free then
			b:SetPoint(pos[1], UIParent, type(pos[2]) == "string" and pos[2] or pos[1], (tonumber(pos[3]) or 0) * s / fit, (tonumber(pos[4]) or 0) * s / fit)
		else
			b:SetPoint("CENTER", UIParent, "CENTER", 0, 200 * s / fit)
		end
		over = keepClear(b, fit, free)
	end
	-- the window is HIGH: a floating button that has to overlap it goes above it,
	-- as the docked one does, never under it
	-- (prep-242 r3 H) and above the window's own FULLSCREEN_DIALOG layers too: the report sheet (UI.Bug, WuberBug at
	-- level 400) lay over the button's foot (/wuber bug on the square screen,
	-- window at the bottom right), and the header buttons lifted over a sheet's dim (UI.Window, 700) would too
	if over then
		local win = WuberFrame
		local strata, level = "FULLSCREEN_DIALOG", math.min(10000, math.max(OVER_LEVEL, ((win and N(win:GetFrameLevel())) or 0) + 100))
		local kit = W.Mod("UI.Kit")
		if kit and kit.OverMap then strata, level = kit.OverMap(strata, level) end
		b:SetFrameStrata(strata)
		b:SetFrameLevel(level)
	end
	state.sig, state.over = sig, over and not placed
	refit(b)
end

-- The words under the title: docked in the Drive tab, plan.here; floating with its
-- console right under it, plan.below ("click Open below"); alone (B.Solo), plan.sub.
local function subWords(plan)
	local words = plan.sub
	if state.dockedNow then words = plan.here or words elseif not state.solo then words = plan.below or words end
	if words ~= DR.CREW_LINE then return words end
	words = DR.CrewLine() -- (3.0.0: or who stands here without being in the crew)
	-- (the small window has no "Crew" to press: its own button brings them)
	if words == DR.CREW_LINE and not state.dockedNow and not state.solo then
		words = W.L["You need two others in your group to click the portal before you can open."]
	end
	return words
end

local function windowMoves()
	local U = W.UI
	return type(U) == "table" and type(U.state) == "table" and U.state.moving and true or false
end

-- The slot handed over, while it is still free: a sheet, a card or another page may have come over it in a fight, when nothing
-- could be handed back, and the button is loaded again the moment the fight ends. A drag keeps its slot until the drop, unless
-- something opens over it: a drag the game never ended goes on for minutes, with the mouse free to click.
local function dockedSlot()
	local slot = state.docked
	if not slot or not (slot.IsVisible and slot:IsVisible()) then return nil end
	local D, U = W.Driver, W.UI
	local ui = type(D) == "table" and type(D.ui) == "table" and D.ui or nil
	if not (ui and ui.console and ui.console.slot == slot) or type(D.Slot) ~= "function" then return slot end
	if windowMoves() then -- (D.Slot says no for the drag alone: what else it asks is asked here)
		local st = U.state
		if st.tab ~= "Drive" or st.settingsOpen or st.closing or D.sub or D.pageMoving or D.SheetOpen() then return nil end
		if type(U.Covered) == "function" and U.Covered(slot) then return nil end
		return slot
	end
	if state.following then return slot end
	return D.Slot() == slot and slot or nil
end

-- (issue 11) for a drag the docked card is anchored to its slot, so it follows every frame. Out of combat only.
local function follow(b, slot)
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 0, 0)
	state.following = true
end

-- Places and shows (or hides) the button as things stand. Out of combat only.
function B.Place(fromTick)
	local b = DR.button
	if not b or W.InCombat() or b.moving then return end -- (3.0.0: in the player's hand it is where they hold it)
	local prevSig, prevShown = state.sig, b:IsShown() == true
	local slot = dockedSlot()
	if not slot and state.following then state.following, state.sig = false, nil end
	if slot and not placeDocked(b, slot) then slot = nil end
	local was = state.dockedNow
	state.dockedNow = slot ~= nil
	-- leaving the slot: make room for the window as it is now (the box the ticker
	-- settled may be from before the window opened)
	if was and not slot then
		local live = windowBox()
		state.winBox, state.winKey, state.winSeen = copyWinBox(live), boxKey(live), nil
	end
	if not slot then placeFloating(b) end
	-- (round 9) docked or floating changes the words under the title (plan.here / plan.sub);
	-- so does its console coming or going beside the open phone (plan.below)
	if type(b.plan) == "table" and b.sub then
		local words = subWords(b.plan) or ""
		if words ~= b.words then
			b.words = words
			b.sub:SetText(words)
			pcall(fitTitle, b)
			pcall(layoutWords, b)
		end
	end
	skin(b, state.dockedNow)
	if wanted() then
		if not b:IsShown() then b:Show() end
	elseif b:IsShown() then
		b:Hide()
	end
	if b:IsShown() then
		local plan = b.plan
		local t = plan and plan.acceptTrade
		if t and t == DR.trade and not t.acceptSoundPlayed and t.money >= plan.acceptMin then
			t.acceptSoundPlayed = true
			if not (W.db and W.db.driverSounds == "off") then
				W.Sound("trade")
			end
		end
	end
	if B.onPlace and (not fromTick or state.dockedNow ~= was or state.sig ~= prevSig or (b:IsShown() == true) ~= prevShown) then
		pcall(B.onPlace, state.dockedNow)
	end
end

-- (issue 11) the window is being dragged (on = true) or was let go. Out of combat the docked card is
-- anchored to its slot for the drag, so it follows every frame; in combat nothing is moved or anchored (the
-- 0.25 s ticker stays the fallback and re-places it once the fight is over).
local function windowDrag(on)
	local b = DR.button
	-- (T243-2) in a fight the window moves away from the button, which cannot follow: its look is taken off at once (alpha and its
	-- own words only), and the 1 s dock check brings it back should the window be put back where it was
	if on and b and W.InCombat() then B.CombatView(false, true) return end
	if on then
		if not b or W.InCombat() or not state.dockedNow or not state.docked then return end
		local slot = state.docked
		if not (slot.IsVisible and slot:IsVisible()) then return end
		follow(b, slot)
		return
	end
	if not state.following then return end
	state.following = false
	state.sig = nil
	if W.InCombat() then
		W.AfterCombat(function() B.Place() end)
	else
		B.Place()
	end
end
W.Listen("WINDOW_DRAG", windowDrag)
-- (3.0.0) the dock stands still while the window moves (UI.Driver.SyncDock): a page or a sheet that opens then is heard of here.
-- Back in its slot the button follows the window again; never from the moment a fight begins (it would lock the window with it).
local function placeInDrag(fromTick)
	B.Place(fromTick)
	if windowMoves() and state.dockedNow and not state.following and not state.fight and not W.InCombat() then follow(DR.button, state.docked) end
end
W.Listen("PAGE", function()
	if DR.button and state.docked and windowMoves() and not W.InCombat() then placeInDrag() end
	-- (3.0.0) with no clear place it lies over the window, where the page that was open had no control: this page has others, so it
	-- finds its place anew when the page has come to rest (the watch below)
	if state.over then state.placeAt = GetTime() + 0.5 end
end)

-- C's console hands the slot while it shows (nil otherwise). Out of combat only: a fight
-- freezes the button where it is until it is over.
function B.Dock(slot)
	if slot ~= nil and type(slot) ~= "table" then slot = nil end
	state.docked = slot
	state.sig = nil
	if W.InCombat() then
		W.AfterCombat(function() B.Place() end)
		return
	end
	B.Place()
end

-- Whether the button floats on screen now (not docked in the Drive tab).
function B.Floating()
	local b = DR.button
	return b ~= nil and b:IsShown() and not state.dockedNow
end

function B.Docked() return state.dockedNow == true end

-- (round 19 review) floating without its console: no room for it beside the open phone
function B.Solo() return state.solo == true and not state.dockedNow end

-- (round 31) the rows its console has room for where it floats now (fewer than four), or nil: four
function B.MiniRows()
	if state.dockedNow or state.solo then return nil end
	return state.miniRows
end

-- (3.0.0) the window got another size in a fight (its scale, folded or unfolded): the slot is somewhere else now, and the button
-- can't follow: looked at in the next frame, not at the next tick of the dock (1 s), when it had taken clicks meant for the page
local function slotMoved()
	if not state.dockedNow or not W.InCombat() then return end
	W.After(0, function()
		local D = W.Driver
		if type(D) == "table" and type(D.SyncDock) == "function" then W.Safe("drive dock", D.SyncDock) end
	end)
end
-- (2.9.0) the console's own size changed (UI.SetDriveSize): the room under the button is worked out again
W.Listen("SETTINGS", function(key)
	if key == "scale" then slotMoved() end
	if key ~= "miniScale" then return end
	state.sig = nil
	W.AfterCombat(function() B.Place() end)
end)

function B.SetShown(on)
	btnDB().shown = on and true or false
	state.sig = nil
	W.AfterCombat(function() B.Place() end)
	call("Changed")
end

function B.SetLocked(on)
	btnDB().locked = on and true or false
end

function B.Locked() return btnDB().locked == true end

-- (2.8.0) whether the floating button may be moved now: not locked, not docked in the Drive tab, not in a fight
function B.CanMove()
	return DR.button ~= nil and not btnDB().locked and not W.InCombat() and not state.dockedNow
end

-- (2.8.0) a drag of the button: Shift on the button itself, or the console's grip (UI.Driver.Mini) with no key held.
-- The console follows it every frame (b.moving); let go, the place is saved (btnDB().pos) and kept after a reload.
function B.StartDrag()
	local b = DR.button
	if not B.CanMove() then return false end
	state.press = nil -- (a drag is no click)
	b:StartMoving()
	b.moving = true
	return true
end

function B.StopDrag()
	local b = DR.button
	if not (b and b.moving) then return false end
	b.moving = nil
	-- a fight that began mid-drag: the button is let go when it is over
	W.AfterCombat(function()
		b:StopMovingOrSizing()
		savePosition()
		state.sig = nil
	end)
	return true
end

function B.KeepClosed(on)
	btnDB().keepClosed = on and true or false
	W.AfterCombat(function() B.Place() end)
end

---------------------------------------------------------------------------
-- Painting and applying the plan
---------------------------------------------------------------------------

-- (3.0.0) the words' soft shadow is for light words over the game world: under the dark words of a light theme it looks smeared
local function shade(b)
	local T = W.Theme
	if not (T and T.WorldText and T.RGB) then return end
	local r, g, bl = T.RGB("white")
	local light = r + g + bl > 1.5
	if b.wordsLight == light then return end
	b.wordsLight = light
	for _, fs in ipairs({ b.title, b.sub }) do
		if light then
			T.WorldText(fs)
		else
			fs.wuberWorld = nil
			pcall(fs.SetShadowOffset, fs, 0, 0)
			pcall(fs.SetShadowColor, fs, 0, 0, 0, 0)
		end
	end
end

local function paint(b, plan, combat)
	shade(b)
	local col = COLORS[plan.color] or COLORS.idle
	-- the accent along the bottom (round 7: the hero card's gold line); S3 (round 9): none while
	-- idle or off (closed, raid stopped), a clean full-width line while something is on
	local lit = plan.color ~= nil and plan.color ~= "idle" and plan.color ~= "off" and COLORS[plan.color] ~= nil
	for _, t in ipairs(b.accent or {}) do
		if t.isRing then t:SetVertexColor(col[1], col[2], col[3], 1) else t:SetColorTexture(col[1], col[2], col[3], 1) end
		t:SetShown(lit)
	end
	-- the face lights up for a click, dims while idle (only while it floats: docked, the
	-- console's hero card is the face)
	local look = b.fill and W.Driver and W.Driver.HERO_LOOK
	if look then
		local l = look[plan.color] or look.off
		pcall(b.fill.Paint, b.fill, l[5])
	end
	b.title:SetText(plan.title or "")
	local T = W.Theme
	if T and T.SIZE and T.SetFont then
		local sizeName = (plan.titleSize and T.SIZE[plan.titleSize]) and plan.titleSize or "display"
		local px = T.SIZE[sizeName]
		if b.title.wuberBase ~= px then
			b.title.wuberBig = nil
			b.title.wuberLines = nil
			pcall(T.SetFont, b.title, sizeName, "bold")
		end
	end
	-- (round 9) docked in the Drive tab: the words for there (never "in Wuber's Drive tab")
	local sub = subWords(plan) or ""
	b.words = sub
	-- (a line with a reason after it, DR.PortalWhy: three lines at caption size where the words are too long at body size)
	if T and T.SIZE then b.sub.wuberMin = T.SIZE[plan.subMin] or T.SIZE.body end
	b.sub:SetText(((combat and not plan.paused) and ("|cffff8080" .. W.L["in combat"] .. "|r  ") or "") .. sub)
	fitTitle(b)
	layoutWords(b)
	local pulse = (plan.type ~= nil) or plan.color == "alert" or plan.lead ~= nil
	if T and T.ReduceMotion and T.ReduceMotion() then pulse = false end -- (#305) Reduce motion: the accent stays lit, it does not breathe
	if b.pulse then
		if pulse and not b.pulse:IsPlaying() then
			for _, g in ipairs(b.pulses) do pcall(g.Play, g) end
		elseif not pulse and b.pulse:IsPlaying() then
			for _, g in ipairs(b.pulses) do pcall(g.Stop, g) end
			for _, t in ipairs(b.accent or {}) do t:SetAlpha(1) end
		end
	end
	-- the minimap icon flashes gold while a click is due here and the window is closed
	local win = WuberFrame
	local flash = pulse and not (win and win:IsShown())
	if flash ~= state.flashing and W.UI and W.UI.FlashMinimap then
		state.flashing = flash
		pcall(W.UI.FlashMinimap, flash, "gold")
	end
end

-- (for the log) What the button does at a click, or why it does nothing.
local function planWord(plan)
	local m = plan.marks and plan.marks[1]
	if m then return "click-" .. tostring(m.kind), type(m.c) == "table" and (m.c.key or W.Key(m.c.name)) or nil end
	return plan.turnOn and "click-to-" .. plan.turnOn or plan.lead and "click-gives-the-lead" or plan.type == "click" and "click-takes-the-trade" or plan.paused and "a-fight"
		or plan.why or plan.color == "off" and "closed" or "nothing-to-do", plan.whom
end

local function apply(b, plan)
	local was = b.applied or {}
	local word, whom = planWord(plan)
	W.LogState("button.shows", word, whom, nil, "button")
	if was.type ~= plan.type or was.macrotext ~= plan.macrotext or was.clickbutton ~= plan.clickbutton then W.Crumb("secure attribute") end
	if was.type ~= plan.type then b:SetAttribute("type", plan.type) end
	if was.macrotext ~= plan.macrotext then b:SetAttribute("macrotext", plan.macrotext) end
	if was.clickbutton ~= plan.clickbutton then b:SetAttribute("clickbutton", plan.clickbutton) end
	b.applied = { type = plan.type, macrotext = plan.macrotext, clickbutton = plan.clickbutton }
	b.plan = plan
end

local READ, REST = 0.45, 0.6 -- s: the words stood that long before a click counts; a second click so soon after does nothing

-- (3.0.0) What a plan's click does and to whom, as its title says it: the summon before all else, then what is named first.
-- first: that step; all: every step the words name; nil: a click does nothing. turn: "Closed" opens, "Paused" resumes (plan.turnOn).
-- gold: "Accept 1g from Dan", the gold in that trade.
local function stepsOf(plan)
	local first, all, gold = nil, {}, nil
	local function names(kind, who, more)
		if type(who) ~= "string" then return end
		local id = kind .. " " .. (W.Key(who) or who) .. (more and (" " .. tostring(more)) or "")
		all[id] = true
		if kind == "cast" or not first then first = id end
	end
	if plan.lead then
		names("lead", plan.lead.name or "")
	elseif plan.type == "click" then
		names("trade", DR.trade and DR.trade.key or "")
		gold = DR.trade and DR.trade.money or 0
	else
		for _, m in ipairs(plan.marks or {}) do
			if m.c then names(m.kind, m.c.name, m.summoner) end
		end
		if plan.box and plan.box.c then names(plan.box.kind, plan.box.c.name) end
		-- ("Summon Dan · a moment": the words name the summon before it can go)
		local held = plan.turnHold or plan.raidHold
		if held and not first then names("cast", held.name) end
	end
	return { first = first, all = all, turn = plan.turnOn, gold = gold }
end

-- Is what the click would do now what the words on show said? A summon on show is that summon or nothing; of several whispers or
-- removals on show, those that are left. A click that does nothing is always right.
local function asShown(shown, plan)
	if not (plan.type or plan.lead or plan.box) then return true end
	local was, step = shown and shown.first, stepsOf(plan).first
	if step == was then return true end
	return step ~= nil and was ~= nil and was:sub(1, 5) ~= "cast " and shown.all[step] == true
end

function B.Refresh()
	local b = DR.button
	if not b then return end
	local plan = DR.Plan()
	if W.InCombat() then
		-- the button cannot be changed now: it says what it holds, not the new plan
		if state.combatHidden then return end -- (#204) its look is off while its slot is gone
		paint(b, b.plan or plan, true)
		return
	end
	apply(b, plan)
	local was = b.shown or {}
	b.shown = stepsOf(plan)
	if b.shown.turn ~= was.turn then state.turnAt = now() end
	-- less gold in the same trade than the words said, also when they took it all out in between, or (the first time) less than is due
	-- ("Count a smaller payment as paid" is on): nobody accepts that with a click meant for the old words
	local gold, t = b.shown.gold, DR.trade
	if gold and t then
		if gold < (t.saidGold or t.due or 0) then state.restTill = math.max(state.restTill or 0, now() + READ) end
		t.saidGold = gold
	end
	paint(b, plan, false)
	B.Place()
end

-- A fight begins. The game locks the button a moment after this event, and whatever it held
-- would then be repeated by every click: the same whispers again, a target that may have
-- become somebody else. So it is emptied while that is still allowed.
W.On("PLAYER_REGEN_DISABLED", function()
	local b = DR.button
	state.fight = true
	if not b or W.InCombat() then return end
	if b.moving then B.StopDrag() end -- (3.0.0) let go now: in the fight the game refuses that, and it followed the mouse till the end
	-- (T243-2) a fight begins in the middle of a window drag: the button is anchored to its slot for the drag, which would make the slot
	-- (and the window) protected: it goes back to its place on the screen now, while that is still allowed
	if state.following then
		state.following = false
		state.sig = nil
		B.Place()
	end
	local paused = { marks = {}, paused = true, color = "off", title = W.L["Paused during combat"], sub = W.L["the button works again after the fight"] }
	apply(b, paused)
	b.shown = nil
	paint(b, paused, true)
end)

-- (3.0.0) A click in the window, or its opening, may have raised it over the docked button (the map was opened since the button was
-- placed). Out of a fight the button is placed again at once. In a fight it can't be lifted, so the window (a plain frame there, else
-- it is left alone) goes back under it, unless the open map would then lie over the window.
local function keepInFront()
	local b, win, kit = DR.button, WuberFrame, W.Mod("UI.Kit")
	if not (b and win and kit and kit.StrataRank) or not state.dockedNow or state.combatHidden or state.following then return end
	if not W.InCombat() then B.Place(true) return end
	local bs, ws = kit.StrataRank(b:GetFrameStrata()), kit.StrataRank(win:GetFrameStrata())
	local bl, wl = N(b:GetFrameLevel()) or 0, N(win:GetFrameLevel()) or 0
	if ws ~= bs or wl + 100 <= bl or bl < 100 then return end
	local okp, prot = pcall(win.IsProtected, win)
	if not okp or prot then return end
	local strata, level = kit.OverMap(str(win:GetFrameStrata()) or "", bl - 100, false)
	if kit.StrataRank(strata) ~= ws or level ~= bl - 100 then return end
	win:SetFrameLevel(level)
end

-- (#204) In a fight the button cannot be moved, hidden or docked, and it is docked over the Drive tab's slot. When
-- that slot goes away (another tab, Settings, a pushed page, the window closed or moved) the paused look would stay
-- drawn over whatever is there now. Allowed in combat: alpha and the button's own font strings. on == false hides the
-- look; true brings it back. Only a button that is docked at the moment (state.dockedNow) is touched: a floating one
-- keeps its look, it has its place on the screen. The mouse is not changeable here: a click on it does nothing (the
-- plan is the empty paused one) and the next PLAYER_REGEN_ENABLED restores everything.
-- (3.0.0) A window that was shut and opened again in the fight stands a fraction of a unit off its old place, and the dock took
-- the slot for gone until the fight was over: near enough (NEAR, on the screen) is back. away: it really goes (a drag begins).
local NEAR = 2
local function atSlot(b)
	local D = W.Driver
	local slot = type(D) == "table" and type(D.Slot) == "function" and D.Slot() or nil
	if not slot then return false end
	local bs, ss = N(b:GetEffectiveScale()), N(slot:GetEffectiveScale())
	for _, get in ipairs({ "GetLeft", "GetBottom", "GetRight", "GetTop" }) do
		local x, y = N(b[get](b)), N(slot[get](slot))
		if not (bs and ss and x and y) or math.abs(x * bs - y * ss) > NEAR then return false end
	end
	return true
end
function B.CombatView(on, away)
	local b = DR.button
	if not b or not W.InCombat() then return end
	if on == false and not away and state.dockedNow and atSlot(b) then on = true end
	if on == false then
		if not state.dockedNow or state.combatHidden then return end
		state.combatHidden = true
		b:SetAlpha(0)
		if b.title then b.title:SetText("") end
		if b.sub then b.sub:SetText("") end
		-- (T243-2) the button itself cannot be moved, hidden or made mouse-free now, and it still takes the clicks over the
		-- place it was left: the window (a plain frame) lifts itself above it, so its controls are on top there
		W.Fire("DRIVE_BUTTON_STALE", true)
	elseif state.combatHidden then
		state.combatHidden = nil
		W.Fire("DRIVE_BUTTON_STALE", false)
		b:SetAlpha(1)
		local plan = b.plan
		if type(plan) ~= "table" then plan = { marks = {}, paused = true, color = "off", title = W.L["Paused during combat"], sub = W.L["the button works again after the fight"] } end
		paint(b, plan, true)
	end
	if on ~= false then keepInFront() end
end

local function clicked() if state.dockedNow then W.After(0, keepInFront) end end
W.On("GLOBAL_MOUSE_DOWN", clicked)
W.On("GLOBAL_MOUSE_UP", clicked)

-- (3.0.0) The card turns driving on (plan.turnOn), but for the mouse alone: nobody goes online by a key hit in a fight. A key and a
-- "/click" reach the button as the same left click, so what tells them apart is the mouse itself: it went down on the card.
local PRESS = 5 -- s: the longest a press is remembered, should its end never be heard
W.On("GLOBAL_MOUSE_DOWN", function(button)
	local b = DR.button
	state.press = button == "LeftButton" and b and b:IsVisible() and W.Plain(b:IsMouseOver()) == true and now() or nil
end)
W.On("GLOBAL_MOUSE_UP", function()
	local was = state.press
	-- (the click may come right after this event)
	if was then W.After(0.05, function() if state.press == was then state.press = nil end end) end
end)

W.On("PLAYER_REGEN_ENABLED", function()
	state.fight = nil
	if state.combatHidden then
		state.combatHidden = nil
		W.Fire("DRIVE_BUTTON_STALE", false)
		local b = DR.button
		if b then b:SetAlpha(1) end
	end
	state.sig = nil
	B.Refresh()
end)

-- After a click: what the macro just did is noted.
function B.Clicked()
	local b = DR.button
	local plan = b and b.plan
	if not plan then return end
	local t = now()
	if plan.type or plan.box then W.Log("button.clicked", planWord(plan)) end
	if plan.type == "click" and plan.acceptTrade then plan.acceptTrade.castClick = DR.cast and t or nil end -- (Drive.Plan: did the game take it?)
	if plan.type == "macro" then
		for _, m in ipairs(plan.marks or {}) do
			if m.kind == "cast" then
				-- noted before the click (PreClick); the game's own events tell the rest (in
				-- the test addon's test mode its hook stands in for the cast the macro left out)
				if m.sim then hook("cast", m.c.name, m.c) end
			elseif m.kind == "kick" then
				m.c.kickedAt = t
				m.c.kicks = (m.c.kicks or 0) + 1
				if m.c.entry then
					m.c.entry.kickedAt = t
					m.c.entry.kicks = (m.c.entry.kicks or 0) + 1
				end
				if m.crew and DR.RemoveCrew then DR.RemoveCrew(m.c.name) end
			elseif m.kind == "oops" then
				call("Remove", m.c, "oops")
			elseif m.kind == "callsum" then
				-- the summoner was asked; in a raid the ask is their claim on the raider
				m.c.calledAt = t
				calls[m.summoner] = { name = m.c.name, at = t }
				if mode() == "raid" then call("Do", "CAST", m.c.name, m.summoner) end
			elseif m.kind == "raidsum" then
				raidTold[m.c.key or W.Key(m.c.name) or "?"] = t
			elseif m.kind == "callout" then
				call("MarkSummonCallout", m.c and m.c.name, t)
			elseif DR.MarkSent then
				DR.MarkSent(m.c, m.kind)
			end
		end
	end
	if plan.box and DR.OpenBox then DR.OpenBox(plan.box.c, plan.box.kind) end
	-- what was noted is not noted twice, should a second click come before the next plan
	b.plan = { marks = {}, color = plan.color, title = plan.title, sub = plan.sub, type = plan.type, paused = plan.paused }
	call("Changed")
end

-- (3.0.0) A second click on the trade button right after the first closes the wait of the game's own "are you sure" window (its Accept
-- button can be pressed at once). The click that accepted a trade is remembered this long: a second one by hand goes to the same button
-- of the same trade, with the same gold in it; whatever else the plan has become by then, that second click does nothing.
local TRADE_TWICE = 0.4
local tradePress
local function secondTradeClick(b)
	local first, t, p = tradePress, DR.trade, b.plan
	local tb = rawget(_G, "TradeFrameTradeButton")
	tradePress = nil
	if first and now() - first.at <= TRADE_TWICE then
		local same = t and t == first.trade and t.key == first.key and t.ready and not t.giving and t.theirs ~= 1
			and t.money == first.money and t.due == first.due and DR.customers[t.key] == first.c
			and tb and tb:IsVisible() and tb:IsEnabled() and not W.IsBlocked("trade")
		apply(b, { type = same and "click" or nil, clickbutton = same and tb or nil, marks = {}, color = p.color, title = p.title, sub = p.sub,
			here = p.here, below = p.below })
		if not same then state.emptyClick = true end
		return true
	end
	return false
end
-- (only a click that really goes through is remembered: one swallowed because the words had just changed has no second half)
local function noteTradeClick(p)
	local t = DR.trade
	if t and t.key and p.type == "click" and p.acceptTrade == t then
		tradePress = { at = now(), trade = t, key = t.key, c = DR.customers[t.key], money = t.money, due = t.due }
	end
end

local function preClick(self)
	call("ClosedClick")
	-- (2.4) out of combat the plan is made afresh for this click, after one more look at what the game says about
	-- each waiting rider's summon (DR.SummonLook): a rider who got a summon this second is not cast on. In combat
	-- the button was emptied when the fight began and nothing is changed here.
	if not W.InCombat() then
		local shown, t = self.shown, now()
		local meant = state.press and t - state.press < PRESS and t - (state.turnAt or -100) >= READ
		state.press = nil
		call("SummonLook")
		B.Refresh()
		if secondTradeClick(self) then return end
		-- (3.0.0) "Summon Dan" was on show, Dan left in this moment and the plan is Eve now: nobody clicked for that. The new words
		-- are on the button already; this click finds it empty, and it is loaded again right after it (PostClick) for the next one.
		if not asShown(shown, self.plan) or t < (state.restTill or 0) then
			local p = self.plan
			apply(self, { marks = {}, color = p.color, title = p.title, sub = p.sub, here = p.here, below = p.below })
			state.emptyClick = true
			W.Log("button.clicked", "it-had-just-changed-so-nothing")
			return
		end
		noteTradeClick(self.plan)
		if self.plan.turnOn then
			state.turning = meant and shown and shown.turn == self.plan.turnOn and self.plan.turnOn or nil
			return
		end
	end
	-- What this click is about to do is noted before the game answers: the summon it casts,
	-- and the whispers whose echo ("To Dan: ...") is watched for.
	local plan = self.plan
	if plan and plan.lead and type(plan.lead.run) == "function" then
		-- the lead handover: this click is the hardware event PromoteToLeader needs
		local fix = plan.lead
		self.plan = { marks = {}, color = plan.color, title = plan.title, sub = plan.sub }
		local ok, err = pcall(fix.run)
		if not ok then W.Error("drive lead", err) end
		return
	end
	if not plan or plan.type ~= "macro" then return end
	local told = {}
	for _, m in ipairs(plan.marks or {}) do
		if m.kind == "cast" then
			DR.castIntent = { name = m.c.name, at = now() }
		elseif m.kind ~= "kick" and m.kind ~= "callsum" and m.kind ~= "callout" then
			told[#told + 1] = m.c -- a whisper: its echo is watched (a party/raid line has none)
		end
	end
	if #told > 0 and DR.WatchEcho then DR.WatchEcho(told) end
end

-- The click on "Closed" or "Paused": what the Open or Resume button does, with its checks and its words when it is refused. The
-- advert in public chat goes with that button alone.
local function turnOn(what)
	state.restTill = now() + REST
	if W.Driver and W.Driver.CardClicked then W.Driver.CardClicked(what) end
	B.Refresh()
end

local function tooltip(self)
	-- (design 4) Wuber's own tip card (T.TipShow: not a secure frame, so it may show in combat); the words are
	-- as they were, a line's colour is a theme token
	local Th = W.Theme
	if not (type(Th) == "table" and type(Th.TipShow) == "function") then return end
	local plan = self.plan or {}
	local lines = {}
	local fullSub = subWords(plan) or plan.sub
	if type(fullSub) == "string" and fullSub ~= "" then
		lines[#lines + 1] = { fullSub, "white" }
	end
	if plan.say then
		lines[#lines + 1] = { W.Lf("A click %s.", plan.say), "white" }
	elseif plan.type == "click" then
		lines[#lines + 1] = { W.L["A click presses Trade in the trade window."], "white" }
	elseif not plan.turnOn then
		lines[#lines + 1] = { W.L["Nothing to click right now: the button says what comes next."], "white" }
	end
	local key = not plan.turnOn and btnDB().key or nil -- (the key never opens or resumes)
	lines[#lines + 1] = (key and (W.Lf("Your key %s clicks it too.", key) .. " ") or "") .. W.L["Shift-drag moves it when it floats."]
	if plan.macrotext then
		-- (round 13, I8) the macro as it runs, with what each /cast casts said plainly (whatever
		-- name the macro was built with)
		local shown = ("\n" .. tostring(plan.macrotext)):gsub("\n/cast[^\n]*", function() return "\n" .. W.L["/cast the summoning spell"] end):sub(2)
		lines[#lines + 1] = " "
		lines[#lines + 1] = shown
	end
	Th.TipShow(self, (type(plan.title) == "string" and plan.title ~= "") and plan.title or W.L["Wuber driving"], lines, "ANCHOR_TOPLEFT")
end

-- (design round 3) sizes are T.SIZE names; without the theme the file font needs a number
local FALLBACK_PX = { display = 32, body = 14 }
local function text(parent, size, weight)
	local T = W.Theme
	if T and T.Text then
		local ok, fs = pcall(T.Text, parent, size, "white", "LEFT", weight)
		if ok and fs then
			-- (design round 1) the big button's words sit over the game world: they keep the soft shadow
			if T.WorldText then pcall(T.WorldText, fs) end
			return fs
		end
	end
	-- no theme: still Wuber's own font file (Arial Narrow under it, as T.SetFont does), never the game's serif
	local fs = parent:CreateFontString(nil, "OVERLAY")
	pcall(fs.SetFont, fs, "Fonts\\ARIALN.TTF", FALLBACK_PX[size] or size, "")
	pcall(fs.SetFont, fs, "Interface\\AddOns\\Wuber\\Media\\fonts\\Inter-" .. (weight == "bold" and "Bold" or "Regular") .. ".ttf", FALLBACK_PX[size] or size, "")
	pcall(fs.SetShadowOffset, fs, 1, -1)
	pcall(fs.SetShadowColor, fs, 0, 0, 0, 0.45)
	fs:SetJustifyH("LEFT")
	return fs
end

-- The look (round 7, the author's pick "06 v2"): a portal-violet card with a gold accent line along
-- the bottom (round 9, S3: the whole bottom between the corners, and only while something is
-- on; the old line up the right edge drew a half border), a big title and a two-line subtitle. Docked in the Drive
-- tab, the console's hero card draws the card itself (Skip sits in its top band), so the
-- button's own face hides and only its words and the accent show (B.Place, out of combat).
local function accentPiece(b, layer)
	local t = b:CreateTexture(nil, layer or "ARTWORK")
	t:SetColorTexture(COLORS.idle[1], COLORS.idle[2], COLORS.idle[3], 1)
	b.accent[#b.accent + 1] = t
	return t
end

skinButton = function(b)
	local T = W.Theme
	b.face = {}
	if T and T.Rounded and T.Tex then
		local ok, rim = pcall(T.Rounded, b, "glow", 17, "BACKGROUND", -2, 1.5)
		if ok and rim then rim:SetColor("glow", 0.85) b.face[#b.face + 1] = rim end
		local ok2, bg = pcall(T.Rounded, b, "hover", 16, "BACKGROUND", 0)
		if ok2 and bg then b.face[#b.face + 1] = bg end
		-- the filled portal-violet card, the same as the console's hero card (Driver.lua)
		local D = W.Driver
		if D and D.HeroFill then
			local ok3, fill = pcall(D.HeroFill, b, WIDTH, HEIGHT, 16, 1)
			if ok3 and fill then b.fill = fill b.face[#b.face + 1] = fill end
		end
	else
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(b)
		bg:SetColorTexture(0.15, 0.14, 0.25, 0.95)
		b.face[1] = bg
	end
	-- the accent: the bottom edge between the rounded corners (S3); hidden until painted lit
	b.accent = {}
	b.bar = accentPiece(b)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 16, 0)
	b.bar:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -16, 0)
	b.bar:SetHeight(3)
	b.bar:Hide()
	-- the accent breathes while a click is due (alpha only)
	b.pulses = {}
	for _, t in ipairs(b.accent) do
		local okA, group = pcall(t.CreateAnimationGroup, t)
		if okA and group then
			local okL = pcall(group.SetLooping, group, "BOUNCE")
			local okF, fade = pcall(group.CreateAnimation, group, "Alpha")
			if okL and okF and fade then
				pcall(fade.SetFromAlpha, fade, 1)
				pcall(fade.SetToAlpha, fade, 0.35)
				pcall(fade.SetDuration, fade, 0.9)
				b.pulses[#b.pulses + 1] = group
			end
		end
	end
	b.pulse = b.pulses[1]
	local glow = b:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints(b)
	glow:SetColorTexture(1, 1, 1, 0.06)

	-- the words: the title just above the middle, the subtitle under it (three lines at most: layoutWords)
	b.title = text(b, "display", "bold")
	b.title:SetPoint("BOTTOMLEFT", b, "LEFT", 20, 2)
	b.title:SetPoint("BOTTOMRIGHT", b, "RIGHT", -16, 2)
	-- (BRIEF18 3a) 14, not 16: two 12-letter names ("Bartholomewz summons Bartholomewz", crew turns)
	-- need it; every other state fits well above it
	b.title.wuberMin = T and T.SIZE and T.SIZE.body or nil
	b.sub = text(b, "body", "regular")
	b.sub:SetPoint("TOPLEFT", b, "LEFT", 20, -6)
	b.sub:SetPoint("TOPRIGHT", b, "RIGHT", -16, -6)
	if W.Theme and W.Theme.OnTheme then W.Theme.OnTheme(b, shade) end
	-- three lines at most (2.6.0; layoutWords lifts the words for a third): a longer text is cut by the game, so
	-- T.Fit's check of the game's answer (IsTruncated) shrinks it, instead of a fourth line running into the accent
	pcall(b.sub.SetMaxLines, b.sub, 3)
	if T and T.Lines then pcall(T.Lines, b.sub, 3) end
	-- (text fit group 6) the words are never drawn under body size: the button cannot grow in a fight, so more lines are the only room
	b.sub.wuberMin = T and T.SIZE and T.SIZE.body or nil
end

-- docked: the console's hero card is the face; floating: the button's own
skin = function(b, docked)
	if b.skinDocked == docked then return end
	b.skinDocked = docked
	for _, f in ipairs(b.face or {}) do
		if f.parts then
			f:SetShown(not docked)
		elseif docked then
			f:Hide()
		else
			f:Show()
		end
	end
end

function DR.BuildButton()
	if DR.button then return DR.button end
	if W.InCombat() then
		W.AfterCombat(DR.BuildButton)
		return nil
	end
	local b = CreateFrame("Button", "WuberDriveButton", UIParent, "SecureActionButtonTemplate")
	DR.button = b
	b:SetSize(WIDTH, HEIGHT)
	b:SetFrameStrata("MEDIUM")
	b:SetClampedToScreen(true)
	b:SetMovable(true)
	b:EnableMouse(true)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	-- acts when the key or the mouse button comes up, whatever the action bars are set to
	b:SetAttribute("useOnKeyDown", false)

	skinButton(b)

	b:SetScript("OnDragStart", function(self)
		if not (type(IsShiftKeyDown) == "function" and IsShiftKeyDown()) then return end
		B.StartDrag()
	end)
	b:SetScript("OnDragStop", function() B.StopDrag() end)
	b:SetScript("PreClick", function(self, _, down)
		if down then return end -- the action is on the way up (useOnKeyDown false)
		-- (Design 1) the big button answers with the same soft click as every control. It is a secure button: no
		-- mouse-down script is put on it, so the sound is here, in the script it always had (nothing on it is read)
		W.Sound("click")
		local ok, err = pcall(preClick, self)
		if not ok then W.Error("drive click", err) end
	end)
	b:SetScript("PostClick", function(_, _, down)
		if down then return end
		local empty, turn = state.emptyClick, state.turning
		state.emptyClick, state.turning = nil, nil
		local ok, err = pcall(turn and turnOn or empty and B.Refresh or B.Clicked, turn)
		if not ok then W.Error("drive click", err) end
	end)
	-- its own tooltip (what the click does, then the macro); marked like a T.Tip for the
	-- "every control has a tip" walk
	b.wuberTip = { title = W.L["The big button"], text = W.L["Does what it says: one click, one step."], own = true }
	b:SetScript("OnEnter", function(self) W.Safe("drive tooltip", tooltip, self) end)
	b:SetScript("OnLeave", function(self)
		local Th = W.Theme
		if type(Th) == "table" and type(Th.TipHide) == "function" then Th.TipHide(self) end
	end)
	b:Hide()
	B.Refresh()
	DR.ApplyBinding()
	return b
end

---------------------------------------------------------------------------
-- Skip: the rider the big button is about to whisper or summon is dropped
---------------------------------------------------------------------------
-- For a name picked up by mistake. Click: off the list (nothing is said to them).
-- Shift-click: blocked as well. Not a secure button: it works in combat too.
-- (3.0.0) With several riders there the driver names the one they mean (DR.SkipList, UI.Driver.Console's list of names).

-- (3.0.0) With nobody left to summon: the ride that is under way, the one summoned last. "Gift ride" is promised at any point
-- of a ride, and went away with the summon.
local UNDER_WAY = { summoning = true, waiting = true, arrived = true }
local function underWay()
	local best
	for _, c in ipairs(sorted()) do
		if UNDER_WAY[c.state] and not (best and (N(c.castAt) or 0) <= (N(best.castAt) or 0)) then best = c end
	end
	return best
end

-- who waits for their summon (or for an answer), and can be skipped
local function waits(c)
	local s = c.state
	return s == "queued" or s == "invited" or s == "joined" or (s == "lead" and (c.wantsPrice or c.busy)) or false
end

-- The customer the next click is about, and what it would do to them. The third answer is true for a ride under way that the
-- next click is not about: Gift ride takes it, Skip only where nothing is lost (DR.CanSkip).
function DR.SkipTarget()
	local b = DR.button
	local plan = (b and b.plan) or DR.Plan()
	for _, m in ipairs(plan and plan.marks or {}) do
		if m.c and m.kind ~= "kick" then return m.c, m.kind end
	end
	if plan and plan.box and plan.box.c then return plan.box.c, plan.box.kind end
	-- otherwise the next one waiting who has not been summoned yet (AUD-93: sell mode only; a raid
	-- console has its own queue, and a leftover sell customer is not on it)
	if mode() == "raid" then return nil end
	for _, c in ipairs(sorted()) do
		if waits(c) then return c, c.state end
	end
	local c = underWay()
	if c then return c, c.state, true end
	return nil
end

-- (3.0.0) Everybody Skip can be about, for the driver to name one: the rides under way, the one summoned last on top, then the one the next
-- click is about, then the others who wait, as they stand on the list. Raid summons have a list of their own: there only the next
-- one. The same table every time, filled again.
local skipList = {}
function DR.SkipList()
	local list = skipList
	for i = #list, 1, -1 do list[i] = nil end
	local first = DR.SkipTarget()
	if not first then return list end
	if mode() == "raid" then
		list[1] = first
		return list
	end
	local all, there = sorted(), false
	for _, c in ipairs(all) do
		if UNDER_WAY[c.state] then
			local at = #list + 1
			while at > 1 and (N(list[at - 1].castAt) or 0) < (N(c.castAt) or 0) do
				list[at] = list[at - 1]
				at = at - 1
			end
			list[at], there = c, there or c == first
		end
	end
	if not there then list[#list + 1] = first end
	for _, c in ipairs(all) do
		if c ~= first and waits(c) then list[#list + 1] = c end
	end
	return list
end

-- Whether Skip would take the target off the list now. A ride under way is never dropped while its portal is up or its fare is
-- owed, nor by the second click of a double one that skipped the rider before.
local skippedAt
function DR.CanSkip()
	local c, _, under = DR.SkipTarget()
	if not c then return false end
	local free = c.crewRide == true or (N(call("Due", c)) or 1) <= 0
	-- (3.0.0) the next whisper is for a ride under way ("please pay"): its fare stays owed. Who is off the list is only not answered
	local listed = DR.customers[c.key] == c
	if c.state == "summoning" and (listed or mode() == "raid") then return false end
	if not under and not (listed and UNDER_WAY[c.state]) then return true end
	if skippedAt and now() - skippedAt < 2 then return false end
	return free
end

-- who (3.0.0): the rider the driver picked by name from DR.SkipList: they go as they do by a right click on their row, also while their
-- ride is under way. Without it: the one the next click is about, where DR.CanSkip lets them go.
function DR.Skip(block, who)
	local c, kind = DR.SkipTarget()
	if who and who ~= c then
		local there = false
		for _, x in ipairs(DR.SkipList()) do there = there or x == who end
		c, kind = there and who or nil, who.state
	end
	if not c or not who and not DR.CanSkip() then return nil end
	W.Log("ride.skipped", block and "by-me-and-blocked" or "by-me", c.key)
	skippedAt = now()
	if kind == "refuse" or kind == "moved" or kind == "mailpay" or (type(DR.refusals) == "table" and DR.refusals[c.key] == c)
		or (type(DR.moved) == "table" and DR.moved[c.key] == c) then
		c.told = true -- a blocked player (or one dropped for a place we left; or a rider who left owing, Drive.Mail): just not answered
		call("Changed")
		return c
	end
	if mode() == "raid" then
		-- a raider: off the raid queue (raids have no blocklist)
		call("RaidDrop", c.name, "skip")
		W.Print(W.Lf("%s is off the raid's summon list.", W.ShowName(c.name, "rider", "as")))
		call("Changed")
		return c
	end
	if block then
		call("Blacklist", c.name, "skipped and blocked by hand")
		W.Print(W.Lf("%s is skipped and blocked.", W.ShowName(c.name, "rider", "as")))
	else
		call("Do", "DROP", c.name)
		if units()[c.key] and isLeader() then W.Print(W.Lf("%s is skipped. They are still in the group: right-click their portrait to remove them.", W.ShowName(c.name, "rider", "as")))
		else W.Print(W.Lf("%s is skipped.", W.ShowName(c.name, "rider", "as"))) end
	end
	call("Changed")
	return c
end

---------------------------------------------------------------------------
-- The watch: a floating button that is wanted is always seen
---------------------------------------------------------------------------
-- the author (20 Nov): "it randomly disappears; I can only see it if I wiggle the main menu". Only
-- a new window box re-placed the floating button, so whatever left it hidden, faded, off the
-- screen or under the window stayed so. The ticker now checks it; what holds for a tick is
-- put right (out of combat; the same fault at most every 2 s).

local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

-- Why the floating button cannot be seen now, or nil.
local function unseen(b)
	if not b:IsShown() then return "hidden" end
	-- its own alpha: another addon fading UIParent is not ours to fix
	local a = type(b.GetAlpha) == "function" and N(b:GetAlpha()) or nil
	if a and a < 0.05 then return "faded" end
	local ue, be = N(UIParent:GetEffectiveScale()), N(b:GetEffectiveScale())
	local sw, sh = N(UIParent:GetWidth()), N(UIParent:GetHeight())
	local l, r, bt, tp = N(b:GetLeft()), N(b:GetRight()), N(b:GetBottom()), N(b:GetTop())
	if not (ue and ue > 0 and be and sw and sh and l and r and bt and tp) then return "lost" end
	local k = be / ue
	l, r, bt, tp = l * k, r * k, bt * k, tp * k
	-- a button with its console that is bigger than the screen cannot fit: not a fault to re-place
	local s = N(b:GetScale()) or 1
	local mw, tall = miniSize()
	local fits = math.max(mw, WIDTH) * s <= sw + 1 and (HEIGHT + tall) * s <= sh + 1
	if r - l < 1 or tp - bt < 1 or (fits and (l < -1 or bt < -1 or r > sw + 1 or tp > sh + 1)) then return "off screen" end
	local bx, win = windowBox(), WuberFrame
	if bx and l < bx[2] and r > bx[1] and bt < bx[4] and tp > bx[3] then
		local ws, bs = RANK[str(win:GetFrameStrata()) or ""] or 4, RANK[str(b:GetFrameStrata()) or ""] or 3
		if bs < ws or (bs == ws and (N(b:GetFrameLevel()) or 0) <= (N(win:GetFrameLevel()) or 0)) then return "under the window" end
	end
	return nil
end

local function watch(b)
	local want = wanted() -- (asked once: nothing here changes it)
	local why = want and unseen(b) or nil
	-- at its default place: the chat frame moved (a UI pack, a drag)
	if not why and want and state.chatKey and chatKey() ~= state.chatKey then why = "chat moved" end
	-- on a screen too short for the whole console: the console came, went or grew
	if not why and want and state.miniKey then
		local mh = miniHeight()
		if tostring(mh and math.floor(mh + 0.5) or "-") ~= state.miniKey then why = "console" end
	end
	-- under a window that is still moving: the settled box re-places it
	if why == "under the window" and boxKey(windowBox()) ~= state.winKey then why = nil end
	if not why then
		state.watchSeen = nil
		return
	end
	if state.watchSeen ~= why then
		state.watchSeen = why
		return
	end
	local t = now()
	if why == state.watchWhy and state.watchAt and t - state.watchAt < 2 then return end
	local bl, bb = N(b:GetLeft()), N(b:GetBottom())
	state.watchSeen = nil
	if why == "faded" then b:SetAlpha(1) end
	state.sig = nil
	B.Place()
	if why ~= "console" or N(b:GetLeft()) ~= bl or N(b:GetBottom()) ~= bb then
		state.watchAt, state.watchWhy = t, why
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

W.OnLogin(function()
	DR.BuildButton()
end)

W.Listen("DRIVE", function() B.Refresh() end)
-- (3.0.0) Wuber's own font came after the button was drawn: its words are measured and laid again, now and once the theme has set the
-- shown ones a second time (T.WatchFont). Words only: the button and what a click does stay as they are.
W.Listen("FONT_READY", function()
	local function again()
		if DR.button and not W.InCombat() then refit(DR.button) end
	end
	again()
	W.After((((W.Theme or {}).FONT_WAIT or {}).again or 1) + 0.1, again)
end)
-- (2.6.5) the game window or the UI scale changed: the size that fits the screen is worked out again (B.Place waits out a fight)
W.On("DISPLAY_SIZE_CHANGED", function() B.Place() end)
W.On("UI_SCALE_CHANGED", function() B.Place() end)
W.Listen("DRIVE_CREW", function()
	state.sig = nil
	B.Refresh()
	-- joining or leaving a crew can turn the engine on or off here: the key follows
	if DR.button and state.bindActive ~= (call("Lock") == nil and call("Active") == true) then DR.ApplyBinding() end
end)
-- (round 19 review) the window folded or unfolded: room is made for its new box at once (the
-- ticker's settled box would leave the button under the wide phone for half a second)
W.Listen("FOLD", function()
	slotMoved()
	local b = DR.button
	if not b or W.InCombat() or state.dockedNow then return end
	local live = windowBox()
	state.winBox, state.winKey, state.winSeen = copyWinBox(live), boxKey(live), nil
	state.sig = nil
	B.Place()
end)
W.Listen("PROVIDER", function()
	-- (AUD-92) another driver took over (or gave back): the button is re-placed, so it leaves the screen
	state.sig = nil
	B.Refresh()
	if DR.button and state.bindActive ~= (call("Lock") == nil and call("Active") == true) then DR.ApplyBinding() end
end)

-- the docked button follows its slot while the window moves or scrolls (cheap: a signature)
W.OnLogin(function()
	local watchTicks = 0
	W.Every(0.25, function()
		local b = DR.button
		if not b or W.InCombat() or b.moving then return end
		watchTicks = watchTicks + 1
		if state.docked and state.dockedNow and not state.following and watchTicks % 4 ~= 0 then return end
		-- docked: follow the slot; floating: follow the window (S1) so the two never overlap.
		-- the box settles while docked too, so undocking never uses an old one
		local moved = settleWindow(false)
		if state.placeAt and GetTime() >= state.placeAt then
			state.placeAt = nil
			if state.over and not state.dockedNow then moved, state.sig = true, nil end
		end
		if state.docked or (not state.dockedNow and moved) then
			placeInDrag(true)
		elseif not state.dockedNow then
			if b.pulse and b.pulse:IsPlaying() and b.plan and not ((b.plan.type ~= nil) or b.plan.color == "alert" or b.plan.lead ~= nil) then
				B.Refresh()
			end
			W.Safe("drive button watch", watch, b)
		end
	end)
end)
