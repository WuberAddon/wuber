-- Module: UI.Clickers
-- Purpose: "Clickers wanted" (2.5.0) on screen: the Clickers tab (Warlocks asking for clickers, an "Offer to click"
--   button each) and, on the Warlock's Crew page while the crew is short, the "Ask for clickers" switch and the offers
--   heard. Its own tab and rows only: nothing on Ride, Trips, the driver list or the map. (2.6.0) A board row says the
--   Warlock's suggested split, and a trade with a crew member shows that member's suggested share so far (Drive.Cut,
--   read only) under the trade window.
-- API: UI.ClickersBoard (Build, Update, WORDS, SplitText, ShareLine), D.ClickersCrew
-- Internals: WORDS, ageText, needText, board, buildBoard, updateBoard, crewCard, offerRow, drawCrew, shareBand,
--   shareLine, showShare, wireShare
-- Uses: UI.Kit, UI.Driver.Screens, UI.Driver.Wizard
-- Later: Net.Clickers (W.Clickers at run time), UI.Driver.Crew (calls D.ClickersCrew)
-- Events: listens Listen CLICKERS, Listen SETTINGS, On TRADE_SHOW, Listen DRIVE_CUT, On TRADE_CLOSED (the crew share
--   line; all only when built); fires (none)
-- Standalone: no
-- Test: tests/clickers/e_tabs_test.lua
-- From: new in Wuber 2.5.0
--
-- With the build switch off (W.Clickers.Built() false) the tab is never added and the Crew page draws nothing here.
-- The tab shows while the board is on (Settings, "Show the Clickers board": on by default; UI.Window's tab rule).
local _, W = ...
local Mod = W.Module("UI.Clickers", { "UI.Kit", "UI.Driver.Screens", "UI.Driver.Wizard" })
local KitMod = W.Mod("UI.Kit")
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local setShown = KitMod.setShown
local INNER, PAD = ScreensMod.INNER, ScreensMod.PAD
local T = W.Theme
local UI = W.UI
local D = W.Driver
local L = W.L

local DOT = " \194\183 "
local WIDTH = 360
local MAX_ROWS = 20

-- Every new player-facing line (proposals waiting for the maintainer's yes)
local WORDS = W.LWords(function() return {
	title = L["Clickers wanted"],
	intro = L["Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew."],
	empty = L["No Warlock is asking for clickers right now."],
	note = L["These Warlocks can't summon yet. To book a ride, use the Ride tab."],
	offer = L["Offer to click"],
	offered = L["Offered"],
	sent = L["Offer sent. If they add you, accept the crew offer in your Wuber."],
	askTitle = L["Ask for clickers"],
	askDesc = L["Players with the Clickers board see that you need clickers. Riders don't see you until your crew is complete."],
	offersHead = L["Offers to click"],
	add = L["Add to crew"],
	wantsTo = L["wants to click"],
} end)

local UB = { WORDS = WORDS }
UI.ClickersBoard = UB

local function CL() return W.Clickers end

local function ageText(secs)
	secs = math.max(0, tonumber(secs) or 0)
	if secs < 60 then return L["just now"] end
	return W.Lf("%d min ago", math.floor(secs / 60))
end

local function needText(n)
	return W.Plural(n, "needs %d clicker", "needs %d clickers")
end

-- (2.6.0) The Warlock's suggested split as the board says it, or nil (none heard: a 2.5.x Warlock). Never a promise:
-- Wuber cannot make anyone pay.
function UB.SplitText(sp)
	if type(sp) ~= "table" then return nil end
	if sp.rule == "equal" then return L["suggested split: equal shares"] end
	local caster = tonumber(sp.caster)
	if not caster then return nil end
	return W.Lf("suggested split: clickers share %d%%", math.max(0, math.min(100, 100 - math.floor(caster))))
end

---------------------------------------------------------------------------
-- The Clickers tab
---------------------------------------------------------------------------

local board = nil

local function onOffer(row)
	local key = row.clickKey
	local cl = CL()
	if not (key and cl) then return end
	local ok = cl.Offer(key)
	if ok and UI.Toast then UI.Toast(WORDS.sent, "info") end
	UB.Update()
end

local function buildBoard(body)
	local b = { body = body }
	b.title = T.Text(body, "heading", "white", "LEFT", "bold")
	b.title:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -18)
	b.title:SetText(WORDS.title)
	b.scroll = T.Scroll(body)
	b.scroll:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -56)
	b.scroll:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
	local c = b.scroll.content
	b.intro = T.Text(c, "caption", "muted", "LEFT", "regular")
	b.intro:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -4)
	b.intro:SetWidth(WIDTH - 40)
	b.intro:SetWordWrap(true)
	b.intro:SetText(WORDS.intro)
	b.group = T.RowGroup(c, WIDTH - 32)
	b.rows = {} -- (made as they are needed: nothing is built at login)
	b.empty = T.Text(c, "body", "muted", "LEFT", "regular")
	b.empty:SetWidth(WIDTH - 40)
	b.empty:SetWordWrap(true)
	b.empty:SetText(WORDS.empty)
	b.note = T.Text(c, "caption", "muted", "LEFT", "regular")
	b.note:SetWidth(WIDTH - 40)
	b.note:SetWordWrap(true)
	b.note:SetText(WORDS.note)
	return b
end

local function newRow(b)
	local row = b.group:Row({ title = "", sub = "", right = "button", value = WORDS.offer, tip = false, onClick = onOffer })
	row.off = true
	row:Hide()
	b.rows[#b.rows + 1] = row
	return row
end

function UB.Update()
	local b = board
	if not b then return end
	local cl = CL()
	local list = cl and cl.List() or {}
	local c = b.scroll.content
	local y = 4 + math.max(14, tonumber(b.intro:GetStringHeight()) or 14) + 12
	for i = 1, math.min(MAX_ROWS, math.max(#list, #b.rows)) do
		local r = list[i]
		local row = b.rows[i] or newRow(b)
		row.off = r == nil
		if r then
			row.clickKey = r.key
			row:SetTitle(r.name)
			local split = UB.SplitText(r.split)
			row:SetSub(r.place .. DOT .. needText(r.need) .. DOT .. ageText(r.age) .. (split and (DOT .. split) or ""))
			if row.button then
				row.button:SetLabel(r.offered and WORDS.offered or WORDS.offer)
				row.button:SetActive(not r.offered)
			end
		end
		setShown(row, r ~= nil)
	end
	if #list > 0 then
		b.group:ClearAllPoints()
		b.group:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -y)
		local h = b.group:LayoutNow()
		setShown(b.group, true)
		setShown(b.empty, false)
		y = y + h + 12
	else
		setShown(b.group, false)
		b.empty:ClearAllPoints()
		b.empty:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
		setShown(b.empty, true)
		y = y + 30
	end
	b.note:ClearAllPoints()
	b.note:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
	y = y + math.max(14, tonumber(b.note:GetStringHeight()) or 14) + 16
	b.scroll:SetContentHeight(y)
end

-- The tab's body (UI.AddTab's build function): the board is built the first time the tab shows (nothing at login).
function UB.Build(body)
	body:HookScript("OnShow", function()
		if not board then board = buildBoard(body) end
		UB.Update()
	end)
	return body
end
UB.Board = function() return board end

---------------------------------------------------------------------------
-- The Crew page: "Ask for clickers" and the offers (D.ClickersCrew, called by UI.Driver.Crew)
---------------------------------------------------------------------------

local function offerRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(INNER - 28, 34)
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	r.name:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.name:SetWidth(INNER - 28 - 130)
	r.btn = T.Pill(r, WORDS.add, "dark", 120, 28)
	r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.btn:SetScript("OnClick", function()
		local o = r.offer
		if not o then return end
		if WizardMod.offer(o.name) then
			local cl = CL()
			if cl then cl.DropOffer(o.key) end
		end
		if D.Refresh then D.Refresh(true) end
	end)
	T.Tip(r.btn, WORDS.add, L["Sends them a crew offer. They tap Yes in their Wuber."])
	return r
end

local function crewCard(c)
	local card = T.Card(c, INNER, 80, { colour = "card", radius = 14, shadow = false })
	card.title = T.Text(card, "body", "white", "LEFT", "bold")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
	card.title:SetWidth(INNER - 28 - 56)
	card.title:SetText(WORDS.askTitle)
	card.desc = T.Text(card, "caption", "muted", "LEFT", "regular")
	card.desc:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -32)
	card.desc:SetWidth(INNER - 28 - 56)
	card.desc:SetWordWrap(true)
	card.desc:SetText(WORDS.askDesc)
	card.toggle = T.Toggle(card, false, function(on)
		local cl = CL()
		if cl then cl.Ask(on) end
		if D.Refresh then D.Refresh(true) end
	end)
	card.toggle:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -12)
	T.Tip(card.toggle, WORDS.askTitle, WORDS.askDesc)
	card.head = T.Text(card, "caption", "glow", "LEFT", "bold")
	card.head:SetText(WORDS.offersHead)
	card.rows = {}
	return card
end

-- Draws the card at y on the Crew page's content c; returns the y under it (y itself when nothing shows).
function D.ClickersCrew(s, c, y, captain)
	local cl = CL()
	local show = cl and cl.Built() and captain and (cl.Asking() or cl.CanAsk())
	if not show then
		if s.clickersCard then s.clickersCard:Hide() end
		return y
	end
	local card = s.clickersCard or crewCard(c)
	s.clickersCard = card
	local asking = cl.Asking()
	if card.toggle.on ~= asking then card.toggle:SetOn(asking) end
	local h = 32 + math.max(14, tonumber(card.desc:GetStringHeight()) or 28) + 12
	local offers = asking and cl.Offers() or {}
	if #offers > 0 then
		card.head:ClearAllPoints()
		card.head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -h)
		card.head:Show()
		h = h + 20
	else
		card.head:Hide()
	end
	for i, o in ipairs(offers) do
		local r = card.rows[i] or offerRow(card)
		card.rows[i] = r
		r.offer = o
		r.name:SetText(o.name .. "  " .. WORDS.wantsTo)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -h)
		r:Show()
		h = h + 38
	end
	for i = #offers + 1, #card.rows do card.rows[i]:Hide() end
	card:SetHeight(h + 4)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	card:Show()
	return y + h + 4 + 12
end

---------------------------------------------------------------------------
-- (2.6.0) A trade with a crew member during a shift: in the captain's window, a band under the game's trade window with
-- that member's suggested share so far (Drive.Cut, read only; redrawn when the tallies change). Only the captain: the
-- split rule is the captain's setting (a member's own window may hold another one). Only words: Wuber never puts gold in
-- a trade. Nothing shows for anyone outside the crew, with no share, in a raid, or while this player has a ride to pay
-- (the rider's pay strip hangs in the same place). Wired with the rest of the feature (the build switch turns it off).
---------------------------------------------------------------------------

local shareBand

local PAY_STATES = { arrived = true, paying = true }

local function shareLine()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.Cut) ~= "function" or type(DR.IsCrewKey) ~= "function" then return nil end
	if type(DR.IsCaptain) ~= "function" or DR.IsCaptain() ~= true then return nil end
	if type(DR.Mode) == "function" and DR.Mode() == "raid" then return nil end
	local ride = W.ride
	if type(ride) == "table" and PAY_STATES[ride.state] and not ride.paid then return nil end
	local name = W.Str(W.UnitName and W.UnitName("NPC"))
	local partner = name and W.Key(name)
	if not partner or partner == W.myKey or not DR.IsCrewKey(partner) then return nil end
	local rows = DR.Cut()
	if type(rows) ~= "table" then return nil end
	for _, r in ipairs(rows) do
		if r.key == partner and (tonumber(r.share) or 0) > 0 then
			return W.Lf("Wuber: suggested share for %s so far: %s", W.Short(name), W.Money(r.share))
		end
	end
	return nil
end

-- The band's words for the open trade, or nil (any error inside: nil).
function UB.ShareLine()
	local okLine, line = pcall(shareLine)
	if okLine and type(line) == "string" then return line end
	return nil
end

local function showShare()
	local tf = TradeFrame
	if type(tf) ~= "table" or type(tf.IsShown) ~= "function" or W.Plain(tf:IsShown()) ~= true then return end
	local line = UB.ShareLine()
	if not line then
		if shareBand then shareBand:Hide() end
		return
	end
	if not shareBand then
		-- a dark band (it sits over the game world), gold words: the look of the rider's flight line
		local b = CreateFrame("Frame", nil, tf)
		b:SetSize(330, 24)
		b:SetPoint("TOP", tf, "BOTTOM", 0, -8)
		b:SetFrameStrata("DIALOG")
		b.bg = T.Rounded(b, { 0.07, 0.07, 0.13, 0.92 }, 12, "BACKGROUND", 0)
		b.text = T.Text(b, "caption", "gold", "CENTER", "medium")
		b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.text:SetWidth(318)
		T.Try(b.text, "SetWordWrap", true)
		shareBand = b
	end
	shareBand.text:SetText(line)
	local h = math.ceil(tonumber(T.Try(shareBand.text, "GetStringHeight")) or 0)
	shareBand:SetHeight(math.max(24, h + 10))
	shareBand:Show()
end
UB.ShareBand = function() return shareBand end

local function wireShare()
	W.On("TRADE_SHOW", function()
		W.After(0.15, function() W.Safe("crew share", showShare) end)
	end)
	-- the tallies changed (a payment came in) while the trade is open: the "so far" follows
	W.Listen("DRIVE_CUT", function()
		if shareBand and shareBand:IsShown() then W.Safe("crew share", showShare) end
	end)
	W.On("TRADE_CLOSED", function()
		if shareBand then shareBand:Hide() end
	end)
end

---------------------------------------------------------------------------
-- Wiring (only when built)
---------------------------------------------------------------------------

local function wire()
	local cl = CL()
	if not (cl and cl.Built()) then return end
	if UI.AddTab then UI.AddTab("Clickers", UB.Build) end
	wireShare()
	W.Listen("CLICKERS", function(what)
		if board and board.body:IsVisible() then UB.Update() end
		if what ~= "board" and D.Refresh then D.Refresh(true) end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "clickersBoard" and board then UB.Update() end
	end)
	-- the ages on the board: drawn again every 10 s while the tab shows
	W.Every(10, function() if board and board.body:IsVisible() then UB.Update() end end)
end
-- (at login: the tab is added once the window is built; nothing reaches another file while this one loads)
W.OnLogin(wire)
