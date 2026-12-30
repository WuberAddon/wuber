-- Module: UI.Rider.HeardRows
-- Purpose: The "Heard in chat" block on Home (setting heardSellers, off by default): sellers heard in public chat, one row
--   each, under the drivers (or under the empty state's cards). They are not Wuber drivers: no card, no heart, no price
--   type, no map, no count, no ride. Each row has a Whisper button; the real click is on UI.Secure's WuberHeardButton.
-- API: UI.HeardBlock (Layout, Target, Key, Tick, Scrolled)
-- Internals: buildBlock, fillRow, ageText, signature, capWords, wakeAfterCap
-- Uses: UI.Kit
-- Later: Net.Heard (W.Heard.List, Whisper, CapLeft, Whispered, WasWhispered at run time)
-- Events: listens Listen HEARD, Listen SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/heard/c_ui_test.lua
-- From: new in Wuber 2.4.7
--
-- The block is one T.RowGroup (like the Group Finder's): a heading row ("Heard in chat" and the line that says they are not
-- Wuber drivers), then at most W.NETK.HEARD_MAX rows from a pool. A row says the place, the price (or "no price given") and
-- how long ago the line was heard. (2.6.0 look) The card is flat (T.FlatCard: the sheet's colour, a 1 px line edge). UI.HeardBlock.Layout(s) returns the card's height (0: nothing shows: switch off or no seller).
-- The Whisper pill under the pointer (else the first one) is the secure overlay's target (UI.HeardBlock.Target).
-- Over the limit (three whispers in a minute) every Whisper pill is inactive, its tooltip says about how long, and the block is
-- drawn again when the minute is over.
-- (3.0.0) A pill the list's edge cuts takes a click on the part that is seen; a click that comes too early says "One moment - click again".
-- After the click the row says "Whispered. Watch your chat for the answer."; that is all Wuber does: it never follows the ride.
local _, W = ...
local Mod = W.Module("UI.Rider.HeardRows", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local INNER = KitMod.INNER
local N = KitMod.N
local S = KitMod.S
local inCombat = KitMod.inCombat
local setShown = KitMod.setShown
local ui = KitMod.ui
local now = KitMod.now
local T = W.Theme
local UI = W.UI

local HB = {}
UI.HeardBlock = HB

local MAX_ROWS = 8
local DOT = " \194\183 "
local WORDS = W.LWords(function() return {
	heading = W.L["Heard in chat"],
	note = W.L["Not Wuber drivers. Wuber can't check what they wrote in public chat."],
	button = W.L["Whisper"],
	noPrice = W.L["no price given"],
	whispered = W.L["Whispered. Watch your chat for the answer."],
	combat = W.L["Not in combat."],
	later = W.L["Try again a little later."],
	again = W.L["One moment - click again"],
} end)
HB.WORDS = WORDS

local hoverKey = nil

local function ageText(secs)
	secs = math.max(0, secs)
	if secs < 60 then return W.L["just now"] end
	return W.Lf("%d min ago", math.floor(secs / 60))
end

-- What the block would show now: used to draw again only when it changed.
local function signature(list)
	local parts = {}
	local t = now()
	for _, r in ipairs(list) do
		parts[#parts + 1] = r.key .. ":" .. tostring(r.place) .. ":" .. tostring(r.price) .. ":" .. math.floor((t - r.at) / 60)
			.. ":" .. ((W.Heard.WasWhispered(r.key)) and "w" or "")
	end
	if W.Heard.CapLeft() then parts[#parts + 1] = "cap" end
	return table.concat(parts, "|")
end

-- The tooltip of a Whisper pill that is off because of the limit: later, and about how long ("": not over the limit).
local function capWords(row)
	local left = not W.Heard.WasWhispered(row.heardKey) and W.Heard.CapLeft()
	if not left then return "" end
	return WORDS.later .. " (" .. W.Lf("about %d sec", math.ceil(left)) .. ")"
end

-- Over the limit: the block is drawn again once the next whisper may go (one timer at a time).
local waking = false
local function wakeAfterCap()
	local left = W.Heard.CapLeft()
	if waking or not left or type(W.After) ~= "function" then return end
	waking = true
	W.After(left + 0.1, function()
		waking = false
		UI.Refresh(true)
		HB.Scrolled() -- (a pill the list's edge cuts was not looked at while it was off: settlePill)
	end)
end

-- (3.0.0) The secure button comes to the pill under the mouse, also to one that the list's edge cuts: for the part that is seen (HB.Target)
local function onEnterRow(row)
	if hoverKey ~= row.heardKey then
		hoverKey = row.heardKey
		if type(UI.SyncSecure) == "function" then UI.SyncSecure() end
	end
end

local function buildBlock(s)
	local content = s.content
	local g = T.FlatCard(T.RowGroup(content, INNER)) -- (2.6.0 look) flat on Home's sheet, a 1 px line edge
	g:SetFrameLevel(content:GetFrameLevel() + 3)
	g:Hide()
	s.heardRows = g
	s.heardHead = g:Row({ title = WORDS.heading, sub = WORDS.note, tip = false })
	s.heardPool = {}
	for i = 1, MAX_ROWS do
		local tip = { title = "", body = "" }
		local row = g:Row({ title = "", sub = "", right = "button", value = WORDS.button, tip = tip,
			onClick = function(r)
				-- the real click is the secure overlay's (UI.Secure); this one runs only when it is not over the pill
				if inCombat() then return UI.Toast(WORDS.combat, "warn") end
				if r.off or r.button.inactive then return end
				hoverKey = r.heardKey
				if type(UI.SyncSecure) == "function" then UI.SyncSecure() end
				HB.Scrolled()
				UI.Toast(WORDS.again, "info")
			end })
		row.heardTip = tip
		row.off = true
		row:Hide()
		if row.button then
			row.button:HookScript("OnEnter", function() onEnterRow(row) end)
			T.Tip(row.button, function() return tip.title end, function()
				local later = capWords(row)
				return later ~= "" and later or tip.body
			end)
		end
		s.heardPool[i] = row
	end
	return g
end

local function fillRow(row, r)
	row.heardKey = r.key
	local price = r.price and W.Money(r.price) or WORDS.noPrice
	row:SetTitle(W.ShowName(r.name, "seller", "as"))
	local whispered = W.Heard.WasWhispered(r.key)
	if whispered then
		row:SetSub(WORDS.whispered)
	else
		-- (the place on a line of its own: together they broke in the middle of "2 min ago")
		row:SetSub(W.Lf("Summon to %s", r.place) .. "\n" .. price .. DOT .. ageText(now() - r.at))
	end
	if row.button then row.button:SetActive(not whispered and not W.Heard.CapLeft()) end
	-- (text fit) the secure Heard overlay lies on this pill: its size is decided once, the first time its row is filled out
	-- of a fight (laid out by then; at build the block has no width yet), for its word, and kept (T.Reserve)
	if row.button and not row.heardReserved and not inCombat() and type(T.Reserve) == "function" then
		row.heardReserved = true
		T.Reserve(row.button, { WORDS.button })
	end
	local ask = "WTB summon to " .. r.place .. (r.price and (" for " .. W.Money(r.price)) or "")
	row.heardTip.title = W.Lf("Whisper %s", W.ShowName(r.name, "seller", "as"))
	-- (the whisper itself, ask, is what gets sent: English, never translated)
	if r.text ~= "" then
		row.heardTip.body = W.Lf("Sends one whisper from you: \"%s\". After that it is between you and them. Wuber does not follow this ride.\nThey wrote: \"%s\"", ask, r.text)
	else
		row.heardTip.body = W.Lf("Sends one whisper from you: \"%s\". After that it is between you and them. Wuber does not follow this ride.", ask)
	end
end

local function hasOpenDriver()
	if type(UI.Driver) ~= "function" or type(W.DriversSorted) ~= "function" then return false end
	for _, d in ipairs(W.DriversSorted()) do -- (a yes or a no, asked at every paint: no view of all forty is made for it)
		if W.Plain(d.state) == "open" and UI.Driver(d.key) then return true end
	end
	return false
end

-- The card's height under the drivers (0: nothing shows). Called by the block "heard" of Ride home.
function HB.Layout(s)
	local on = type(W.Heard) == "table" and W.Heard.On()
	local blocked = not on or hasOpenDriver()
	local list = not blocked and W.Heard.List() or {}
	if blocked or #list == 0 then
		if s.heardRows then
			setShown(s.heardRows, false)
			hoverKey = nil
		end
		s.heardSig = nil
		return 0
	end
	local g = s.heardRows or buildBlock(s)
	for i, row in ipairs(s.heardPool) do
		local r = list[i]
		row.off = r == nil
		if r then fillRow(row, r) end
		setShown(row, r ~= nil)
	end
	s.heardHead.off = false
	setShown(s.heardHead, true)
	s.heardSig = signature(list)
	wakeAfterCap()
	local h = g:Layout()
	setShown(g, h > 0)
	return h
end

-- Whether a Whisper pill overlaps the list's clip (not scrolled completely out of sight).
local function inClip(btn, clip)
	if not clip then return true end
	local top, bottom = N(clip:GetTop()), N(clip:GetBottom())
	local c, b = N(btn:GetTop()), N(btn:GetBottom())
	if top and bottom and c and b and (b > top - 1 or c < bottom + 1) then return false end
	return true
end

-- The row whose Whisper pill the secure overlay would sit on: the one under the pointer, else the first in view (nil: none). all: else the
-- first of the list, in view or not.
local function pickRow(all)
	local s = ui.screens and ui.screens.home
	local g = s and s.heardRows
	if not (g and g:IsShown()) then return nil end
	local first, pick
	for _, row in ipairs(s.heardPool) do
		if not row.off and row.button and row.button:IsVisible() and not row.button.inactive and (all or inClip(row.button, s.clip)) then
			first = first or row
			if row.heardKey == hoverKey then pick = row end
		end
	end
	return pick or first, s
end

-- The Whisper pill the secure overlay sits on, and its seller's key: the one under the pointer, else the first row's.
function HB.Target()
	local pick, s = pickRow()
	if not pick then return nil end
	-- inside the list's clip (a row scrolled out of sight gets no overlay). (3.0.0) One that the edge cuts gets it for the part that is
	-- seen (UI/Secure.lua seenEdges): it was a dead pill, by one pixel in Russian
	local clip = s.clip
	if clip then
		local top, bottom = N(clip:GetTop()), N(clip:GetBottom())
		local c = N(pick.button:GetTop())
		local b = N(pick.button:GetBottom())
		if top and bottom and c and b and (b > top - 1 or c < bottom + 1) then return nil end
	end
	return pick.button, pick.heardKey
end

function HB.Key()
	local _, key = HB.Target()
	return key
end

-- (text fit) Longer words make the block taller (its note on more lines), so a wheel notch (64) can
-- leave the Whisper pill cut by the list's edge: seen but with no overlay (HB.Target), a dead pill. Once the page has
-- settled, the list then scrolls the little more that brings that pill wholly in (only a pill the edge cuts, never one
-- out of sight). True: it scrolls.
local function settlePill()
	local pick, s = pickRow(true) -- (not the first in view: at the end of the list the upper edge cuts that one, and the page would jump back up for ever)
	local clip = s and s.clip
	if not (pick and clip) then return false end
	local top, bottom = N(clip:GetTop()), N(clip:GetBottom())
	local c, b = N(pick.button:GetTop()), N(pick.button:GetBottom())
	local scroll, target = N(ui.scroll), N(ui.scrollTarget)
	if not (top and bottom and c and b and scroll and target) then return false end
	-- where the pill stands once the scroll now under way has ended (the content moves up as the scroll grows)
	c, b = c + (target - scroll), b + (target - scroll)
	if c - b > top - bottom then return false end
	local want = target
	if b < bottom - 0.5 and c > bottom then
		want = target + math.ceil(bottom - b)
	elseif c > top + 0.5 and b < top then
		want = target - math.ceil(c - top)
	end
	want = math.max(0, math.min(want, N(ui.scrollMax) or 0))
	if want == target then return false end
	ui.scrollTarget = want
	return true
end

-- The list was scrolled: the secure overlay looks again once the page has settled (not for every wheel notch).
local nudged = false
function HB.Scrolled()
	if nudged or not (W.Heard and W.Heard.On()) or type(W.After) ~= "function" then return end
	nudged = true
	W.After(0.4, function()
		nudged = false
		local function sync() if type(UI.SyncSecure) == "function" then UI.SyncSecure() end end
		-- (text fit) a pill the edge cut: the list scrolls it in, and the overlay looks again once that has settled
		if settlePill() then W.After(0.4, sync) else sync() end
	end)
end

-- Every 10 s while Home shows: draw again when the rows, their ages or a whisper changed.
function HB.Tick(s)
	if not (s and W.Heard and W.Heard.On()) then return end
	local list = hasOpenDriver() and {} or W.Heard.List()
	local sig = #list > 0 and signature(list) or nil
	if sig ~= s.heardSig then UI.Refresh(true) end
end

W.Listen("HEARD", function()
	if W.Heard and W.Heard.On() or (ui.screens and ui.screens.home and ui.screens.home.heardSig) then UI.Refresh(true) end
end)
W.Listen("SETTINGS", function(key)
	if key == "heardSellers" then UI.Refresh(true) end
end)
