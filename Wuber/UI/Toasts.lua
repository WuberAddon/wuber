-- Module: UI.Toasts
-- Purpose: UI.Toast and the toast queue (one at a time, slides from the top). UI.ChatBox and
--   UI.ClearOfChat: where the game's chat frame is now, and a spot for a Wuber frame clear of it.
--   UI.HudBoxes and UI.ClearOfHud: the shown action bars, micro menu, bags, status bars and party frames
--   (the game's and Daylight UI's), and a spot clear of them and the chat, with room to breathe.
-- API: UI.ToastPlace, UI.Toast, UI.ToastIsNews, UI.ToastMatters, UI.ToastShowing, UI.ToastGone, UI.ButtonBoxes, UI.UndoToast, UI.UndoPending, UI.ChatBox, UI.ClearOfChat, UI.HudBoxes, UI.ClearOfHud
--   (2.6.0) UI.Toast's fifth argument, button = { label, tip, fn }: a button of its own at the toast's right (the
--   favourite online toast's "Ride"). (3.0.0) button.quiet: not gold, for what is no invitation to press.
--   (decisions N) UI.UndoToast(text, undo): a toast with an Undo button that stays 10 s; what was reset is kept only
--   in the undo function, which is dropped when the toast goes.
--   (3.0.0) A toast never lies over a button that asks, pays or casts (toastPlace); with no other place left it says so (UI.Cover).
-- Internals: (none)
-- Uses: UI.Kit
-- Later: UI.Secure (UI.SlotButtons, UI.Cover), UI.Driver.Mini (UI.DriveSlot), UI.Minimap (ui.minimap), FX (W.FX.Portal), run time
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/toasts_test.lua
-- From: UI.lua 422-612 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Toasts", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local now = KitMod.now
local safeScript = KitMod.safeScript
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- The chat frame: no Wuber frame is placed over it
---------------------------------------------------------------------------
-- the author (20 Nov): on a squarer game window the chat ended up under Wuber's frames. A UI pack may
-- have moved the chat, so its place is read live, never guessed. Boxes are { left, right,
-- bottom, top } in UIParent units.

local CHAT = { side = 4, top = 26, bottom = 4, gap = 8 } -- room for its tabs above it

local function boxOf(f, ue)
	if type(f) ~= "table" then return nil end
	local l, r = N(Try(f, "GetLeft")), N(Try(f, "GetRight"))
	local b, t = N(Try(f, "GetBottom")), N(Try(f, "GetTop"))
	local e = N(Try(f, "GetEffectiveScale"))
	if not (l and r and b and t and e) or r - l < 1 or t - b < 1 then return nil end
	local k = e / ue
	return { l * k, r * k, b * k, t * k }
end

-- (IsVisible may answer 1 on some clients: any true value counts)
local function seen(f) return type(f) == "table" and W.Plain(Try(f, "IsVisible")) and true or false end

-- The chat dock shows: the default chat frame itself, or (another of its docked tabs selected,
-- which hides it) the selected docked frame. The dock stands where the default frame stands.
local function dockShown(f)
	if seen(f) then return true end
	if not f.isDocked then return false end
	-- SELECTED_DOCK_FRAME is the tab on screen. FCF_GetCurrentChatFrame is only the tab whose menu was last
	-- opened, so it is one more place to look, never the only one.
	local cur = rawget(_G, "FCF_GetCurrentChatFrame")
	local function up(sel) return type(sel) == "table" and sel ~= f and sel.isDocked and seen(sel) end
	return up(rawget(_G, "SELECTED_DOCK_FRAME")) or up(rawget(_G, "SELECTED_CHAT_FRAME"))
		or up(type(cur) == "function" and select(2, pcall(cur)) or nil) or false
end

-- ChatBox(edit): the default chat frame's box with its tab row, whichever docked tab is selected
-- (so a tab switch changes nothing), or nil when the chat is hidden or missing: then there is
-- nothing to keep clear of. edit: with its edit box while it shows (one-off places only, such
-- as a toast: it comes and goes with every line typed).
function UI.ChatBox(edit)
	local f = DEFAULT_CHAT_FRAME
	-- (Chattynator puts the game's chat away and draws its own: the frame that takes the clicks on its links lies over all of it)
	if type(f) == "table" and not dockShown(f) then f = rawget(_G, "ChattynatorHyperlinkHandler") end
	if type(f) ~= "table" or not dockShown(f) then return nil end
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	if not ue or ue <= 0 then return nil end
	local c = boxOf(f, ue)
	if not c then return nil end
	c = { c[1] - CHAT.side, c[2] + CHAT.side, c[3] - CHAT.bottom, c[4] + CHAT.top }
	local eb = edit and type(f.editBox) == "table" and f.editBox or nil
	local e = eb and seen(eb) and boxOf(eb, ue)
	if e then c = { math.min(c[1], e[1]), math.max(c[2], e[2]), math.min(c[3], e[3]), math.max(c[4], e[4]) } end
	return c
end

local function overlaps(a, l, b, w, h)
	return a ~= nil and l < a[2] and l + w > a[1] and b < a[4] and b + h > a[3]
end

-- ClearOfChat(l, b, w, h, avoid, edit): a w x h box whose bottom left is at l, b (UIParent units).
-- Returns where it goes: where it is when that is clear of the chat frame (or there is none),
-- else the nearest place beside, under or over the chat that is on the screen and clear of the
-- chat and of every box in avoid (say the open phone); none of those: where it is. A third
-- value is true when it moved. edit: the chat's edit box counts too, while it shows (UI.ChatBox).
function UI.ClearOfChat(l, b, w, h, avoid, edit)
	local c = UI.ChatBox(edit)
	if not (c and l and b and w and h) or not overlaps(c, l, b, w, h) then return l, b, false end
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	if not (sw and sh) then return l, b, false end
	local g = CHAT.gap
	local best, bx, by
	for _, p in ipairs({ { c[2] + g, b }, { c[1] - g - w, b }, { l, c[3] - g - h }, { l, c[4] + g } }) do
		local x = math.max(0, math.min(sw - w, p[1]))
		local y = math.max(0, math.min(sh - h, p[2]))
		local fine = x + w <= sw + 0.5 and y + h <= sh + 0.5 and not overlaps(c, x, y, w, h)
		for _, a in ipairs(fine and avoid or {}) do
			if overlaps(a, x, y, w, h) then fine = false end
		end
		local d = math.abs(x - l) + math.abs(y - b)
		if fine and (not best or d < best) then best, bx, by = d, x, y end
	end
	if not best then return l, b, false end
	return bx, by, true
end

---------------------------------------------------------------------------
-- The action bars, micro menu, bags bar, status bars and party frames: no Wuber
-- frame at its default place is put over them either
---------------------------------------------------------------------------
-- the author (20 Nov): on the square window the phone's default place covered the action bars,
-- and the big button pushed off the phone landed on the chat. The game's frames and Daylight UI's
-- (its bars are DaylightUIBar1..8 and friends, its party frames DaylightUIPartyHeader) are read
-- live: only the shown ones, where they are now, at their own scale. Daylight UI's chat box (its
-- panel) counts as the chat.
local HUD = { gap = 10, chat = 14, big = 0.4, names = {
	"MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight",
	"MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "StanceBarFrame", "PetActionBar", "PetActionBarFrame",
	"PossessActionBar", "PossessBarFrame", "MicroMenuContainer", "MicroButtonAndBagsBar", "BagsBar",
	"MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "PartyFrame", "CompactPartyFrame",
	"PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4",
	"DaylightUIBar1", "DaylightUIBar2", "DaylightUIBar3", "DaylightUIBar4", "DaylightUIBar5", "DaylightUIBar6",
	"DaylightUIBar7", "DaylightUIBar8", "DaylightUIStanceBar", "DaylightUIPetBar", "DaylightUIPossessBar",
	"DaylightUITotemBar", "DaylightUIPartyHeader", "DaylightUIReputationBar", "DaylightUIChatPanel",
	"DaylightUIChatSidePanel", "DaylightUIDataBar", "DaylightUIInfoPanel",
	-- (EllesmereUI's bars and party frames)
	"EABBar_MainBar", "EABBar_Bar2", "EABBar_Bar3", "EABBar_Bar4", "EABBar_Bar5", "EABBar_Bar6", "EABBar_Bar7", "EABBar_Bar8", "ERFPartyHeader",
} }

-- HudBoxes(): the boxes of those that show now ({ left, right, bottom, top }, UIParent units).
-- A frame faded out still counts (Daylight UI fades its bars by alpha, on mouseover or out of
-- combat, and they come back in a fight when nothing secure can move), and its alpha never
-- changes the boxes. One that would cover most of the screen (a holder, not a bar) does not count.
function UI.HudBoxes()
	local out = {}
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	if not (ue and ue > 0 and sw and sh) then return out end
	for _, name in ipairs(HUD.names) do
		local f = rawget(_G, name) -- (most of them are not there: other addons' bars)
		local c = f and seen(f) and boxOf(f, ue)
		if c and (c[2] - c[1]) * (c[4] - c[3]) <= HUD.big * sw * sh then out[#out + 1] = c end
	end
	return out
end

-- the chat (its gap) and the HUD (theirs) as boxes to keep out of; avoid boxes keep a gap of 8
local function blocks(avoid, edit)
	local list = {}
	local c = UI.ChatBox(edit)
	if c then list[1] = { c[1] - HUD.chat, c[2] + HUD.chat, c[3] - HUD.chat, c[4] + HUD.chat, 2 } end
	for _, h in ipairs(UI.HudBoxes()) do
		list[#list + 1] = { h[1] - HUD.gap, h[2] + HUD.gap, h[3] - HUD.gap, h[4] + HUD.gap, 1 }
	end
	local soft = #list
	for _, a in ipairs(avoid or {}) do
		if type(a) == "table" and a[4] then list[#list + 1] = { a[1] - 8, a[2] + 8, a[3] - 8, a[4] + 8, 0 } end
	end
	return list, soft
end

-- how much of the chat and the HUD a w x h box at x, y covers (the chat counts double); nil when
-- it touches an avoid box (the open phone). list: the boxes that count ({ l, r, b, t, weight, hard }).
-- (script time) over: stop counting once more than this is covered (the place has lost already); the answer is then
-- just some number above over.
local function covered(list, x, y, w, h, over)
	local sum = 0
	for i = 1, #list do
		local k = list[i]
		local cw = math.min(x + w, k[2]) - math.max(x, k[1])
		local ch = math.min(y + h, k[4]) - math.max(y, k[3])
		if cw > 0.01 and ch > 0.01 then
			if k[6] then return nil end
			sum = sum + cw * ch * k[5]
			if over and sum > over then return sum end
		end
	end
	return sum
end

-- the places to try along one axis, kept on the screen (0..max), each once, in the order given
local function places(list, max)
	local out, seen = {}, {}
	for i = 1, #list do
		local v = math.max(0, math.min(max, list[i]))
		if not seen[v] then
			seen[v] = true
			out[#out + 1] = v
		end
	end
	return out
end

-- ClearOfHud(l, b, w, h, avoid, edit): like UI.ClearOfChat, but clear of the action bars, micro
-- menu, bags bar, status bars and party frames as well (UI.HudBoxes), with room to breathe round
-- each. Where it is when that is clear, else the nearest place on the screen clear of all of them
-- and of every box in avoid; none: the place that covers the least of them (never one over an
-- avoid box). Returns l, b, moved, clear (false: it still covers some of them).
-- (script time) With a UI pack's many bars the search was the product of every left/right edge, every top/bottom edge
-- and every box (29 bars: about 4 million steps in one go). The same places are tried in the same order, but each
-- only once, a column only looks at the boxes it can touch, and a place stops counting once it has lost.
function UI.ClearOfHud(l, b, w, h, avoid, edit)
	if not (l and b and w and h) then return l, b, false, true end
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	local list, soft = blocks(avoid, edit)
	for i = soft + 1, #list do list[i][6] = true end
	local here = covered(list, l, b, w, h)
	if not (sw and sh) or here == 0 then return l, b, false, here == 0 end
	local xs, ys = { l, 0, sw - w }, { b, 0, sh - h }
	for _, k in ipairs(list) do
		xs[#xs + 1], xs[#xs + 2] = k[2], k[1] - w
		ys[#ys + 1], ys[#ys + 2] = k[4], k[3] - h
	end
	xs, ys = places(xs, sw - w), places(ys, sh - h)
	local best, bc, bx, by
	for _, x in ipairs(xs) do
		-- the boxes this column can touch at any height
		local col = {}
		for i = 1, #list do
			local k = list[i]
			if math.min(x + w, k[2]) - math.max(x, k[1]) > 0.01 then col[#col + 1] = k end
		end
		local dx = math.abs(x - l)
		for _, y in ipairs(ys) do
			local d = dx + math.abs(y - b)
			-- a place wins with clearly less covered, or about as little and nearer: past that it has lost
			local over = bc and (d < best and bc + 0.5 or bc - 0.5) or nil
			local c = covered(col, x, y, w, h, over)
			if c and (not bc or c < bc - 0.5 or (c <= bc + 0.5 and d < best)) then best, bc, bx, by = d, c, x, y end
		end
	end
	if not bc or (here and bc >= here - 0.5) then return l, b, false, false end
	return bx, by, true, bc == 0
end

---------------------------------------------------------------------------
-- Toasts: one note at a time in the look's floating glass, sliding in at the top centre (a new one replaces it), gone after 4 s
-- (favourite and watch toasts stay 6 s). 3.0.0: drawn anew; it stands clear of every button that asks, pays or casts.
---------------------------------------------------------------------------

do -- the toasts (a block: its locals stay out of the file's top level)
local toasts, toastPool = {}, {}
local toastHost
-- top: from the screen's upper edge; least: a narrow one, in a gap beside the open window that is too small for w; lines: the most the
-- words take beside a button, before the button goes under them; tall: words higher than this take the next smaller letters; medal: the picture at the left, at from the edge, gap to the words
local TOAST = { w = 320, least = 248, h = 56, gap = 8, top = -18, air = 12, right = 14, medal = 32, at = 12, lines = 3, off = 12, tall = 140 }
TOAST.words = TOAST.at + TOAST.medal + 11
-- colour: a name of the theme; glyph: the picture on the medal, or text; portal: a portal turns there instead; sound; stay: seconds
-- (4); sticky: a lesser toast does not push it off
local TOAST_KIND = {
	found = { colour = "glow", glyph = "check", sound = "found" },
	-- (the same look: the driver said yes, whose sound UI.Moments plays, and the Mage did)
	yes = { colour = "glow", glyph = "check" },
	meal = { colour = "glow", glyph = "check", sound = "meal" },
	summon = { colour = "magenta", glyph = "summon", portal = true, sound = "ready", stay = 4 },
	request = { colour = "glow", glyph = "summon", sound = "request" },
	ask = { colour = "glow", glyph = "summon" },
	info = { colour = "accent", glyph = "ride" },
	fav = { colour = "magenta", glyph = "heart", sound = "found", stay = 6 },
	-- (2.6.0) a favourite driver started driving (UI.Moments): quiet (no sound), 10 s, so there is time to click its Ride button
	favonline = { colour = "magenta", glyph = "heart", stay = 10 },
	watch = { colour = "glow", glyph = "bell", sound = "found", stay = 6 },
	warn = { colour = "red", text = "!", sound = "wrong" },
	error = { colour = "red", text = "!", sound = "wrong" },
	trouble = { colour = "red", text = "!" }, -- (a driver's alert that looks like "warn")
	-- the driver's alerts (DRIVE_ALERT kinds; UI_Drive.lua plays the sound)
	portal = { colour = "red", glyph = "summon", portal = true, stay = 8, sticky = true },
	shards = { colour = "red", text = "!" },
	advert = { colour = "glow", glyph = "bell", stay = 6 },
	nonpayer = { colour = "red", glyph = "lock", stay = 10 },
	blocked = { colour = "red", glyph = "lock", stay = 10 },
	paid = { colour = "gold", glyph = "coin" },
	-- (2.9.5) another addon accepts summons by itself (UI.Moments): quiet (no sound), 12 s to read where to switch it off
	autosummon = { colour = "amber", glyph = "summon", stay = 12 },
	away = { colour = "muted", glyph = "clock", stay = 8 },
	offer = { colour = "glow", glyph = "summon", stay = 6 },
	-- looks like "info", but it can wait (BACKGROUND below)
	news = { colour = "accent", glyph = "ride" },
	-- (round 11) "Wuber 2.3.1 is out" (Net.Update): once per session, quiet, 8 s to read it
	update = { colour = "accent", glyph = "star", stay = 8 },
	-- (decisions N) "3 settings reset." with its Undo button (UI.UndoToast): 10 s to change your mind
	undo = { colour = "accent", glyph = "check", stay = 10 },
	-- (3.0.0) "Dan's ride is a gift", with Undo as long as the driver may (DR.GIFT_UNDO)
	gift = { colour = "gold", glyph = "gift", sound = "tip", stay = 5 },
	-- (2.6.4 05b) "Stay a minute for the next portal?" with [Stay] and [Leave] buttons
	stay = { colour = "accent", glyph = "summon", portal = true, stay = 15, sticky = true },
}

-- (3.0.0) a click on a toast with no click of its own opens the phone; while a ride is on, its page, also from another tab (as the pill's click)
local function openPhone()
	UI.Toggle(true)
	if W.RideActive() then W.Mod("UI.Phone").openRide() end
end

-- [draw]
local toastX, toastTop = 0, TOAST.top -- where they go: from the screen's centre, and the first one's top from the screen's

---------------------------------------------------------------------------
-- How large a toast is: it holds all of its words, whatever the language, and its buttons
---------------------------------------------------------------------------

-- The game never breaks a word across lines: a word wider than the text's room is cut with "...". So the toast gets wider, by what
-- the longest word needs (with the usual spare), up to the screen less a margin. room: words that fit in it on one line hold no word
-- that is wider, so a short toast is measured once and not word by word. Chinese is written without spaces and T.Para lets the game
-- break it after any character: there a word is what stands between two Chinese characters (a player's name), else three of them.
local function longestWord(t, room)
	if t.longest then return t.longest end
	if #t.message <= 40 then
		local whole = T.FitWidth(t.text, t.message)
		if whole <= room then return whole end
	end
	local chinese = t.text:Breaks()
	local widest = chinese and 3 * T.DrawnSize(t.text.wuberBase) or 0
	local words = chinese and t.message:gsub("[\227-\233\239][\128-\191]*", " ") or t.message
	for word in words:gmatch("%S+") do widest = math.max(widest, T.FitWidth(t.text, word)) end
	t.longest = math.ceil(widest)
	return t.longest
end
-- the words at this width -> the height of the letters. A paragraph's own height is generous: a line more than there is when the words
-- only just fit (many more in Russian), and always some air under the last one (LOOSE), so the words would stand too high in the card.
-- So the lines are the ones the game draws, and never fewer than the words need end to end, with some to spare.
local LOOSE = 7
local function wordsAt(t, width)
	local text = t.text
	text.paraW = width
	text:SetWidth(width)
	local h = text:SetPara(t.message)
	local wide = W.Num(Try(text, "GetUnboundedStringWidth")) or 0
	if wide <= 0 then wide = T.GameWidth(text, t.message) end
	local lines = math.max(math.ceil(wide * (wide <= width - 2 and 1 or 1.08) / width), tonumber((Try(text, "GetNumLines"))) or 1, 1)
	if wide > 0 and lines < text.paraLines then h = T.TextHeight(text, lines) end
	return math.max(h - LOOSE, W.Num(Try(text, "GetStringHeight")) or 0) -- (Chinese and Korean letters stand taller)
end
local function pillWidth(b) return math.max(b.leastW, N(b:GetWidth()) or 0) end

-- the toast's words in this size. The smaller ones are made when a toast needs them first.
local function letters(t, size)
	local key = size == "body" and "large" or "small"
	if not t[key] then t[key] = T.Para(t.card, size, "white", TOAST.w - TOAST.words - TOAST.right, "medium") end
	if t.text == t[key] then return end
	if t.text then t.text:Hide() end
	t.text, t.longest = t[key], nil
	t.text:Show()
end

-- t.most: no wider than this (a gap beside the window), unless a word is longer. small: in the smaller letters
local function fitToast(t, small)
	letters(t, small and "sub" or "body")
	local wide, pills = t.most or TOAST.w, t.pills
	local sw = N(Try(UIParent, "GetWidth")) or 0
	local room, beside, textH = wide - TOAST.words - TOAST.right, nil, nil
	local left = #pills == 1 and room - pillWidth(pills[1]) - 10 or room
	local word = longestWord(t, left)
	if #pills == 1 then -- at the right, as long as the words have room beside it
		if left >= word then
			textH = wordsAt(t, left)
			if textH <= T.TextHeight(t.text, TOAST.lines) then beside = left end
		end
	end
	if not beside then
		local extra = math.max(0, word - room)
		if sw > 0 then extra = math.min(extra, math.max(0, sw - 24 - wide)) end
		wide, room = wide + extra, room + extra
		textH = wordsAt(t, room)
	end
	if textH > TOAST.tall and not small then return fitToast(t, true) end
	local under = not beside and #pills > 0
	local air = textH > 125 and TOAST.air - 3 or TOAST.air -- (a very long one takes no more of the screen than it must)
	local h = math.max(TOAST.h, math.ceil(textH + 2 * air), math.ceil(N(t.text:GetHeight()) or 0)) -- (never less than the whole paragraph)
	local top = (h - textH) / 2
	if beside then
		pills[1]:ClearAllPoints()
		pills[1]:SetPoint("RIGHT", t.card, "RIGHT", -TOAST.right, 0)
	elseif under then -- under the words, on as many lines as they need
		local x, y, tall = TOAST.words, air + textH + 8, 0
		for _, b in ipairs(pills) do
			local w = pillWidth(b)
			if x > TOAST.words and x + w > wide - TOAST.right then x, y = TOAST.words, y + tall + 8 end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", t.card, "TOPLEFT", x, -y)
			x, tall = x + w + 8, N(b:GetHeight()) or 30
			wide = math.max(wide, x - 8 + TOAST.right)
		end
		h, top = math.ceil(y + tall + TOAST.air + 2), air
	end
	t.text:ClearAllPoints()
	t.text:SetPoint("TOPLEFT", t.card, "TOPLEFT", TOAST.words, -top)
	t.medal:ClearAllPoints()
	t.medal:SetPoint("LEFT", t.card, "LEFT", TOAST.at, 0) -- (in the middle of every toast, also of one with its buttons under the words)
	t.w, t.h = wide, h
	t:SetSize(wide, h)
end

---------------------------------------------------------------------------
-- Where toasts go: at the top of the screen, but never over a button that asks, pays or casts, nor over the open window, Wuber's cards,
-- the chat, the bars and the party frames (the author, 18 Nov: toasts landed on Ride / Trips / Drive).
---------------------------------------------------------------------------

-- the game's own windows whose buttons take a summon or pay: Accept, Trade, Send
local GAME_BUTTONS = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "TradeFrame", "SendMailFrame" }
local OVERPAY_CARDS = { "WuberOverpayCard", "WuberOverpayNote" }
local WUBER_BUTTONS = { "WuberDriveButton", "WuberDriveMini" }

local function addBox(list, f, ue)
	local box = seen(f) and boxOf(f, ue)
	if box then list[#list + 1] = box end
	return box
end
local function addNamed(list, names, ue)
	for _, name in ipairs(names) do
		local f = rawget(_G, name)
		if f then addBox(list, f, ue) end
	end
end
-- every button on the screen that asks, pays or casts, as boxes: first in the list, never given up
local function buttonBoxes(ue)
	local list = {}
	addNamed(list, GAME_BUTTONS, ue)
	addNamed(list, WUBER_BUTTONS, ue)
	addBox(list, type(UI.DriveSlot) == "function" and UI.DriveSlot(), ue)
	for _, b in pairs(type(UI.SlotButtons) == "function" and UI.SlotButtons() or {}) do addBox(list, b, ue) end
	return list
end
UI.ButtonBoxes = buttonBoxes -- (UI.Overpay's cards keep clear of the same)
local function touches(list, l, b, w, h)
	for _, a in ipairs(list) do
		if l < a[2] - 0.5 and l + w > a[1] + 0.5 and b < a[4] - 0.5 and b + h > a[3] + 0.5 then return true end
	end
	return false
end

-- how wide the widest toast is, and how tall they are stacked
local function stackSize()
	local w, h = 0, 0
	for i, t in ipairs(toasts) do w, h = math.max(w, t.w), h + t.h + (i > 1 and TOAST.gap or 0) end
	return w > 0 and w or TOAST.w, math.max(h, TOAST.h)
end
local function narrow(most)
	for _, t in ipairs(toasts) do
		if t.most ~= most then
			t.most = most
			fitToast(t)
		end
	end
end

-- beside the open phone: above it, right, left or under it; in a gap that is a little too small, a narrower toast. Fills the place,
-- answers the phone's box.
local function besidePhone(ue, sw, sh)
	toastX, toastTop = 0, TOAST.top
	local ph = ui.phone or ui.win
	-- (IsVisible, not IsShown: the phone stays shown inside a window that is closed)
	local box = seen(ph) and boxOf(ph, ue)
	if not box then
		narrow(nil)
		return nil
	end
	local l, r, b, t = box[1], box[2], box[3], box[4]
	local function place()
		local tw, th = stackSize()
		-- the screen-top toast clears the window: nothing to move
		if sh + TOAST.top - th > t + 4 or r < sw / 2 - tw / 2 or l > sw / 2 + tw / 2 then return true end
		-- above or under: centred on the primary pane (the left one when the window unfolds)
		local k = (N(Try(ph, "GetEffectiveScale")) or ue) / ue
		local cx = l + ((ph == ui.phone and KitMod.BEZEL or 0) + KitMod.WIN_W / 2) * k - sw / 2
		if sh - t >= th + 16 then toastX, toastTop = cx, (t + 10 + th) - sh
		elseif sw - r >= tw + 16 then toastX, toastTop = r + 12 + tw / 2 - sw / 2, t - 40 - sh
		elseif l >= tw + 16 then toastX, toastTop = l - 12 - tw / 2 - sw / 2, t - 40 - sh
		elseif b >= th + 16 then toastX, toastTop = cx, (b - 10) - sh
		else return false end
		return true
	end
	-- (asked with its usual width only when something changed: a narrow one stays narrow while the window stands still)
	local tight = toasts[1] and toasts[1].most
	if tight and math.abs(tight - (math.max(sw - r, l) - 2 * TOAST.off)) < 0.5 then
		if place() then return box end
	end
	narrow(nil)
	if place() then return box end
	local gap = math.max(sw - r, l) - 2 * TOAST.off
	if gap >= TOAST.least and gap < TOAST.w then
		narrow(gap)
		place()
	end
	return box
end

-- Tried in this order, each time giving up a little more: clear of everything; not of Wuber's own cards (they are drawn above a toast)
-- and the minimap button; not of the window's upper part, where nothing asks (its main buttons stand at its foot); not of the window.
-- Never given up: the buttons.
local function toastPlace()
	local sw, sh = N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
	local ue = N(Try(UIParent, "GetEffectiveScale"))
	if not (sw and sh and ue and ue > 0) then return end
	local phone = besidePhone(ue, sw, sh)
	local buttons, cards = buttonBoxes(ue), {}
	addNamed(cards, UI.SELF_CARDS or {}, ue)
	addNamed(cards, OVERPAY_CARDS, ue)
	addBox(cards, ui.minimap, ue)
	local low = phone and { phone[1], phone[2], phone[3], phone[3] + (phone[4] - phone[3]) * 0.6 }
	local tw, th = stackSize()
	local l0, b0 = sw / 2 + toastX - tw / 2, sh + toastTop - th
	for try = 1, 4 do
		local avoid = {}
		for i, a in ipairs(buttons) do avoid[i] = a end
		if try <= 2 and phone then avoid[#avoid + 1] = phone elseif try == 3 and low then avoid[#avoid + 1] = low end
		if try == 1 then for _, a in ipairs(cards) do avoid[#avoid + 1] = a end end
		local l, b = UI.ClearOfHud(l0, b0, tw, th, avoid, true)
		if not touches(avoid, l, b, tw, th) then
			if l ~= l0 or b ~= b0 then toastX, toastTop = l + tw / 2 - sw / 2, b + th - sh end
			break
		end
	end
	-- a wide toast centred on a phone near the screen's edge would hang off it: keep it inside, with a margin
	if tw <= sw - 2 * TOAST.off then
		local x = math.max(TOAST.off + tw / 2 - sw / 2, math.min(sw / 2 - TOAST.off - tw / 2, toastX))
		if x ~= toastX and not touches(buttons, sw / 2 + x - tw / 2, sh + toastTop - th, tw, th) then toastX = x end
	end
	return buttons, sw, sh
end
UI.ToastPlace = function() toastPlace() return toastX, toastTop end

-- UI.Cover is told of every toast from its first frame until it is hidden. So an invisible button is never laid over a toast, not even
-- one that comes up under it, and a click on the toast's words never goes to it. Told again when a button comes under it or is free
-- again: the button is looked at then.
local function tellCover(buttons, sw, sh)
	if type(UI.Cover) ~= "function" then return end
	for _, t in ipairs(toasts) do
		local over = touches(buttons, sw / 2 + t.curX - t.w / 2, sh + t.curY - t.h, t.w, t.h)
		if over ~= t.covers then
			t.covers = over
			W.Safe("toasts", UI.Cover, t, true)
		end
	end
end

local function toastY(i)
	local y = toastTop
	for j = 1, i - 1 do y = y - toasts[j].h - TOAST.gap end
	return y
end
local function layoutToasts()
	for i, t in ipairs(toasts) do t.targetY = toastY(i) end
	if toastHost then toastHost:Show() end
end
local function putAt(t, x, y)
	t.curX, t.curY = x, y
	t:ClearAllPoints()
	t:SetPoint("TOP", UIParent, "TOP", x, y)
end
-- a slide from this height to its place, unless it would pass over one of the buttons on the way (or nothing may move): then it is there
local function slideFrom(t, y, buttons, sw, sh)
	local low, high = math.min(y, t.targetY) - t.h, math.max(y, t.targetY)
	if T.ReduceMotion() or not sw or touches(buttons, sw / 2 + toastX - t.w / 2, sh + low, t.w, high - low) then y = t.targetY end
	putAt(t, toastX, y)
end

-- how long the place of a toast that was clicked over a button still takes clicks: the second half of a double-click asks nobody
local TWICE = 0.6
-- clicked: it goes because the player clicked it
local function removeToast(t, quick, clicked)
	for i, x in ipairs(toasts) do
		if x == t then
			table.remove(toasts, i)
			break
		end
	end
	t.token = (t.token or 0) + 1
	local stays = clicked and t.covers
	local function gone()
		t:Hide()
		t:SetAlpha(1)
		t.covers = nil
		if type(UI.Cover) == "function" then W.Safe("toasts", UI.Cover, t, false) end
		if t.undoFn then t.undoFn, t.onClick = nil, nil end -- (decisions N) the reset is final: what it removed is forgotten
		toastPool[#toastPool + 1] = t
	end
	if (not clicked and t.at == now()) or not seen(t) then gone() -- (another came in the same moment, or hidden parent: nobody sees it fade)
	else
		A.FadeOut(t, quick and 0.1 or 0.22, function()
			if stays then W.After(TWICE, gone) else gone() end
		end, stays)
	end
	layoutToasts()
end
local function isUp(t)
	for _, x in ipairs(toasts) do if x == t then return true end end
	return false
end

-- the mouse is on a toast that has come to its place: none moves away from under it (a click on its way would hit what lies there)
local function mouseOnToast()
	for _, t in ipairs(toasts) do
		if t.landed and W.Plain(Try(t, "IsMouseOver")) == true then return true end
	end
	return false
end

-- the window opened, closed or moved while a toast is up, or a button came: each finds its place again
local function lookRound(held)
	if held then
		local ue, sw, sh = N(Try(UIParent, "GetEffectiveScale")), N(Try(UIParent, "GetWidth")), N(Try(UIParent, "GetHeight"))
		if ue and ue > 0 and sw and sh then tellCover(buttonBoxes(ue), sw, sh) end
		return
	end
	local buttons, sw, sh = toastPlace()
	if not sw then return end
	for i, t in ipairs(toasts) do
		local y, there = toastY(i), t.curX == toastX -- (each asks where it stands itself: a second toast may have moved the place already)
		if y ~= t.targetY or not there then
			t.targetY = y
			slideFrom(t, there and t.curY or y, buttons, sw, sh)
		end
	end
	tellCover(buttons, sw, sh)
end

local function buildToastHost()
	toastHost = CreateFrame("Frame", nil, UIParent)
	toastHost:SetSize(1, 1)
	toastHost:SetPoint("TOP", UIParent, "TOP", 0, 0)
	toastHost:Hide()
	safeScript(toastHost, "OnUpdate", function(self, elapsed)
		elapsed = elapsed or 0
		local held = mouseOnToast()
		self.acc = (self.acc or 0) + elapsed
		if #toasts > 0 and (held or self.acc >= 0.25) then -- (4 times a second; in every frame while the mouse is on one)
			self.acc = held and 0.25 or 0
			lookRound(held)
		end
		local k, moving = math.min(1, elapsed * 12), false
		for _, t in ipairs(toasts) do
			if t.curY == t.targetY then t.landed = true
			elseif not (held and t.landed) then
				if math.abs(t.curY - t.targetY) > 0.5 then
					moving = true
					putAt(t, t.curX, t.curY + (t.targetY - t.curY) * k)
				else putAt(t, t.curX, t.targetY) end
			end
			if t.life:IsShown() then
				t.left = math.max(0, t.left - elapsed)
				t.life:SetWidth(math.max(1, (t.w - 2 * TOAST.right - 12) * t.left / t.stay))
			end
		end
		if not moving and #toasts == 0 then self:Hide() end
	end)
end

---------------------------------------------------------------------------
-- What a toast is made of: the glass card, a medal with a glow in its kind's colour (or a portal that turns), the words, its buttons,
-- and with buttons a thin line at the foot that runs out with its time
---------------------------------------------------------------------------

-- what reads best on the medal: the theme's ink or plain white
local function onMedal(colour)
	local c, ink = { T.RGB(colour) }, { T.RGB("ink") }
	return T.Contrast(ink, c) >= T.Contrast({ 1, 1, 1 }, c) and ink or { 1, 1, 1 }
end
local function paintToast(t)
	local spec = t.spec
	if not spec then return end
	local mine = onMedal(spec.colour)
	t.icon:SetVertexColor(T.RGB(spec.colour))
	local r, g, b = T.RGB(spec.colour)
	t.halo:SetVertexColor(r, g, b, T.IsLight() and 0.25 or 0.6)
	if t.life:IsShown() then t.life:SetColorTexture(r, g, b, 0.85) end
	t.glyph:SetVertexColor(mine[1], mine[2], mine[3])
	t.mark:SetTextColor(mine[1], mine[2], mine[3])
end
-- the picture at the left for its kind
local function drawMedal(t)
	local spec, FX = t.spec, W.FX
	if spec.portal and not t.portal and type(FX) == "table" and type(FX.Portal) == "function" then
		t.portal = FX.Portal(t.card, TOAST.medal + 8, { ring = true })
		if t.portal then t.portal:SetPoint("CENTER", t.medal, "CENTER") end
	end
	local portal = spec.portal and t.portal or nil
	if t.portal then t.portal:SetShown(portal ~= nil) end
	if portal then portal:Set({ open = 1, colour = spec.colour, hot = spec.sticky and spec.colour == "red" and 0.6 or false }) end
	t.icon:SetShown(not portal)
	t.glyph:SetShown(not portal and spec.glyph ~= nil)
	t.mark:SetShown(not portal and spec.glyph == nil)
	if spec.glyph then T.SetIcon(t.glyph, spec.glyph) else t.mark:SetText(spec.text or "") end
	paintToast(t)
end

local function buildToast()
	local t = CreateFrame("Button", nil, UIParent)
	t:SetSize(TOAST.w, TOAST.h)
	t:SetFrameStrata("FULLSCREEN_DIALOG")
	t.card = T.Card(t, TOAST.w, TOAST.h, { kind = "float" })
	t.card:SetAllPoints(t)
	t.medal = CreateFrame("Frame", nil, t.card)
	t.medal:SetSize(TOAST.medal, TOAST.medal)
	t.halo = T.Tex(t.medal, T.HasArt() and "v3\\glow" or "glow", "BORDER")
	t.halo:SetSize(TOAST.medal * 2, TOAST.medal * 2)
	t.halo:SetPoint("CENTER", t.medal, "CENTER")
	t.icon = T.Circle(t.medal, TOAST.medal, "accent", "ARTWORK")
	t.icon:SetPoint("CENTER", t.medal, "CENTER")
	t.glyph = T.Icon(t.medal, "check", 18, "ink", "OVERLAY")
	t.glyph:SetPoint("CENTER", t.icon, "CENTER")
	t.mark = T.Text(t.medal, "heading", "ink", "CENTER", "bold")
	t.mark:SetPoint("CENTER", t.icon, "CENTER", 0, 0)
	letters(t, "body")
	t.actions, t.pills = {}, {}
	t:RegisterForClicks("LeftButtonUp")
	safeScript(t, "OnClick", function(self)
		if not isUp(self) then return end -- (it is on its way out: the second half of a double-click)
		local fn = self.onClick
		removeToast(self, true, true)
		if fn then return fn() end
		openPhone()
	end)
	T.Tip(t, "Wuber", function(self)
		if self.tip then return self.tip end
		if self.onClick then return W.L["Click to see this driver and book a ride."] end
		return W.L["Click to open Wuber."]
	end)
	t.life = t.card:CreateTexture(nil, "ARTWORK")
	t.life:SetHeight(2)
	t.life:SetPoint("BOTTOMLEFT", t.card, "BOTTOMLEFT", TOAST.right + 6, 4)
	t.life:Hide()
	T.OnTheme(t, paintToast)
	local animMod = W.Mod("Theme.Anim")
	if animMod and animMod.prepareFadeOut then animMod.prepareFadeOut(t) end
	return t
end

-- (2.6.0) a button of the toast's own ("Ride", "Stay", Undo). A click on it takes the toast away and runs its fn; a click on the rest of
-- the toast still runs the toast's onClick.
local ACTION = { w = 66, h = 30 }
local function makePill(t, style)
	-- (before Wuber's window was first opened nobody has said yet that the new pictures are on: a light theme's gold would be brown)
	if style == "primary" and T.HasArt() then T.GlassWindow(true) end
	local b = T.Pill(t.card, "", style, ACTION.w, ACTION.h)
	b.leastW = ACTION.w
	safeScript(b, "OnClick", function(self)
		if not isUp(t) then return end -- (as the toast itself: it is on its way out)
		local fn = self.fn
		self.fn = nil
		removeToast(t, true, true)
		if fn then fn() end
	end)
	return b
end
local function showPill(t, b, label, tip, fn)
	b:SetWidth(ACTION.w) -- (it may have grown for another word)
	b:SetLabel(label)
	T.Tip(b, label, tip)
	b.fn = fn
	b:Show()
	T.GrowPill(b)
	t.pills[#t.pills + 1] = b
end
local function noPills(t)
	for i = #t.pills, 1, -1 do
		t.pills[i]:Hide()
		t.pills[i].fn = nil
		t.pills[i] = nil
	end
end
-- the line at the foot: only when there is something to press in that time
local function startLife(t)
	t.stay, t.left = t.spec.stay or 4, t.spec.stay or 4
	local on = #t.pills > 0 and not T.ReduceMotion()
	t.life:SetShown(on)
	if on then paintToast(t) end
end

-- fill(t): its buttons
local function drawToast(text, kind, spec, fill)
	if not toastHost then buildToastHost() end
	local t = table.remove(toastPool) or buildToast()
	t.message, t.kind, t.spec, t.tip = text, kind, spec, nil
	t.undoFn, t.most, t.longest, t.covers, t.landed, t.at = nil, nil, nil, nil, nil, nil
	noPills(t)
	fill(t)
	drawMedal(t)
	fitToast(t)
	startLife(t)
	toasts[#toasts + 1] = t
	local buttons, sw, sh = toastPlace()
	t.targetY = toastY(#toasts)
	slideFrom(t, t.targetY + (toastX == 0 and toastTop == TOAST.top and 70 or 24), buttons or {}, sw, sh) -- starts a little above
	A.FadeIn(t, 0.22)
	layoutToasts()
	toastHost.acc = 0.25 -- (what lies under it is looked at in the next frame, never in the middle of the click that made it)
	return t
end
-- its words have a button more now
local function redrawToast(t)
	fitToast(t)
	startLife(t)
	toastPlace()
	layoutToasts()
end
-- [end]

-- (round 11) whether a toast is on screen (Net.Update waits for it to go before its own)
function UI.ToastShowing() return #toasts > 0 end
-- (3.0.0) UI.ToastGone(text): the toast that says this goes now: it is not true any more ("Trade Mia 3g", and Mia gave the ride away)
function UI.ToastGone(text)
	for i = #toasts, 1, -1 do
		if text and toasts[i].message == text then removeToast(toasts[i], true) end
	end
end
-- (cards clear) the toasts on screen, top first (a copy): UI.Bird draws its cards above one that lies over them
function UI.ToastFrames()
	local out = {}
	for i, t in ipairs(toasts) do out[i] = t end
	return out
end

-- Toast(text, kind, onClick, direct): kind "found", "yes", "meal", "summon", "request", "info", "fav", "watch", "warn",
-- "error", or a driver alert kind (portal, shards, advert, nonpayer, blocked, paid, away, offer), or "update" (a newer Wuber is out); an unknown kind looks like "info". onClick (optional) runs when the toast is
-- clicked (default: open the window). direct (optional, true): the answer to the player's own click (the bell): it asks like a ride toast,
-- so no card of ours holds it.
-- (may it open now?) A toast asks UI.MayOpen first. News (BACKGROUND: a favourite or a watched place online, an advert that is due, a
-- newer Wuber) waits for the quiet rules (W.QuietWhy: a fight, a loading screen, a dungeon, away), a cinematic, the world map, a toast
-- already up and any other card of ours; a ride or driver alert toast, which the player must act on at once, waits for a cinematic only.
-- Held news comes back by itself, never as a pile: see holdNews. "update" returns nil, which Net.Update reads as "try again later". A
-- held one returns nil.
-- still (optional): for news, a function asked when a held note's turn comes; false drops it (the driver has gone offline since).
-- button (optional): { label, tip, fn }, a button at the toast's right, or a list of them, under its words. The first is the main one.
local BACKGROUND = { fav = true, favonline = true, watch = true, update = true, ask = true, advert = true, shards = true, offer = true, news = true }
-- (2.9.5) with "No pop-ups" on, a note that offers something is not shown: a favourite online, riders looking for a driver, a
-- group that needs a clicker. Kept: a place the player asked to be told about ("watch"), a newer Wuber ("update"), and everything while
-- the player is open as a driver (their shift needs it).
local UNASKED = { favonline = true, fav = true, ask = true, offer = true, news = true }
local function unasked(kind)
	if not (UNASKED[kind or ""] and UI.OnlyWhenOpened()) then return false end
	local DR = W.Drive
	return not (type(DR) == "table" and type(DR.IsOpen) == "function" and W.Plain(Try(DR, "IsOpen")) == true)
end
function UI.ToastIsNews(kind) return BACKGROUND[kind or ""] == true end
-- whether a toast that is not news is up (the ride, a rider asking, the answer to a click): news waits for it to go
function UI.ToastMatters()
	for _, x in ipairs(toasts) do
		if not x.news then return true end
	end
	return false
end
local showToast

-- Held news. When it may come again at most HOLD.most notes show, the newest ones, one after the other, and only the first makes a
-- sound; the rest is on the Ride screen anyway. keep: seconds after which a note is old news (no entry: kept while still() says so).
-- room: how many may wait (a long raid on a busy evening), the oldest go first.
local HOLD = { most = 2, room = 20, keep = { ask = 600, offer = 600, news = 600, advert = 120, shards = 120 } }
local held = {}
local waitForNews -- (below)

local function freshNews()
	local fresh, t = {}, now()
	for _, h in ipairs(held) do
		local keep = HOLD.keep[h.kind]
		-- (written before "hide names" was switched on for a stream: it has a real name in it)
		local named = not h.stream and W.StreamOn()
		if not named and not unasked(h.kind) and (not keep or t - h.at < keep) and (type(h.still) ~= "function" or h.still() ~= false) then fresh[#fresh + 1] = h end
	end
	while #fresh > HOLD.most do table.remove(fresh, 1) end
	held = fresh
end

local function showHeld()
	if UI.ToastShowing() then W.After(1, waitForNews) return end -- (the one before it has its full time)
	freshNews()
	local h = table.remove(held, 1)
	if not h then return end
	showToast(h.text, h.kind, h.onClick, h.button, true, h.silent)
	for _, later in ipairs(held) do later.silent = true end
	if #held > 0 then waitForNews() end
end

function waitForNews()
	if #held == 0 then return end
	local max = 0
	for _, h in ipairs(held) do
		local keep = HOLD.keep[h.kind]
		max = keep and max and math.max(max, keep) or nil
	end
	UI.WhenMayOpen("toast", showHeld, { key = "toast:news", every = 1, max = max })
end

-- one note per text, and only the newest "asked for a summon"
local function holdNews(h)
	for i = #held, 1, -1 do
		if held[i].text == h.text or (h.kind == "ask" and held[i].kind == "ask") then table.remove(held, i) end
	end
	h.stream = W.StreamOn()
	held[#held + 1] = h
	if #held > HOLD.room then table.remove(held, 1) end
	waitForNews()
end

local function normalizeButtons(button)
	local out = {}
	if type(button) ~= "table" then return out end
	if S(button.label) or S(button[1]) then
		out[1] = button
		return out
	end
	for _, b in ipairs(button) do
		if type(b) == "table" and (S(b.label) or S(b[1])) then out[#out + 1] = b end
	end
	return out
end

function UI.Toast(text, kind, onClick, direct, button, still)
	text = S(text)
	if not text then return nil end
	local what = (BACKGROUND[kind or ""] and not direct) and "toast" or "toastnow"
	if what == "toast" and unasked(kind) then return nil end
	if UI.MayOpen(what) then return showToast(text, kind, onClick, button, what == "toast") end
	if what == "toast" then
		if kind ~= "update" then holdNews({ text = text, kind = kind, onClick = onClick, button = button, still = still, at = now() }) end
	else
		UI.WhenMayOpen(what, function() showToast(text, kind, onClick, button) end, { key = "toast:" .. text, every = 1, max = 600 })
	end
	return nil
end

-- a button's words and what it does, by name or by place
local function buttonFn(b)
	for _, key in ipairs({ "fn", "run", 2 }) do
		if type(b[key]) == "function" then return b[key] end
	end
	return nil
end
-- the first is the one main button of the toast, the others are quiet
local function fillButtons(t, buttons)
	for i, b in ipairs(buttons) do
		local a
		if b.quiet then
			t.quiet = t.quiet or makePill(t, "dark")
			a = t.quiet
		else
			t.actions[i] = t.actions[i] or makePill(t, i == 1 and "primary" or "dark")
			a = t.actions[i]
		end
		showPill(t, a, S(b.label) or S(b[1]), S(b.tip), buttonFn(b))
	end
	t.action = t.pills[1] or t.actions[1]
end

function showToast(text, kind, onClick, button, news, silent)
	local spec = TOAST_KIND[kind or "info"] or TOAST_KIND.info
	local t0 = now()
	for _, x in ipairs(toasts) do
		if x.message == text and t0 - (x.at or 0) < 2 then return x end -- no repeats
	end
	-- "CLICK THE PORTAL" jumps the queue and is not pushed off by a lesser toast while it stays
	-- (prep-242 AU24-24) a toast with Undo is never lost: it stacks under the portal toast instead of being dropped
	local cur = toasts[1]
	if cur and cur.spec.sticky and not spec.sticky and t0 - (cur.at or 0) < (cur.spec.stay or 4) then
		if kind ~= "undo" and kind ~= "gift" then return nil end
		if toasts[2] then removeToast(toasts[2], true) end
	else
		while #toasts >= 1 do removeToast(toasts[1], true) end
	end
	local t = drawToast(text, kind or "info", spec, function(x) fillButtons(x, normalizeButtons(button)) end)
	t.at, t.onClick, t.news = t0, onClick, news
	if spec.sound and not silent then W.Sound(spec.sound) end
	local token = (t.token or 0) + 1
	t.token = token
	W.After(spec.stay or 4, function()
		if t.token == token then removeToast(t) end
	end)
	return t
end

-- (decisions N) Undo after a reset. UndoToast(text, undo, tip): the toast with an "Undo" button at its right, for 10 s. A
-- click on the button (or on the toast) runs undo() once and takes the toast away; when the toast goes by itself, or
-- another toast replaces it, undo is dropped and the reset is final. Returns the toast (nil when none could show).
local undoTip = W.LWords(function() return { tip = W.L["Puts back what was just reset."] } end)
local function runUndo(t)
	local fn = t.undoFn
	if not fn then return end
	t.undoFn, t.onClick = nil, nil
	if isUp(t) then removeToast(t, true, true) end
	fn()
end

function UI.UndoToast(text, undo, tip)
	local t = UI.Toast(text, "undo")
	if type(t) ~= "table" or type(undo) ~= "function" or not t.card then return t end
	t.undo = t.undo or makePill(t, "dark") -- the quiet kind: gold is only for a price and the one main button
	noPills(t)
	showPill(t, t.undo, W.L["Undo"], tip or undoTip.tip, function() runUndo(t) end)
	t.undoFn, t.tip = undo, tip or undoTip.tip
	t.onClick = function() runUndo(t) end
	redrawToast(t)
	return t
end

-- whether a toast with a live Undo is up (a second, empty reset then says nothing, so the Undo stays)
function UI.UndoPending()
	for _, x in ipairs(toasts) do
		if x.undoFn then return true end
	end
	return false
end
end -- the toasts
