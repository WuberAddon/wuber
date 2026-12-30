-- Module: UI.Overpay
-- Purpose: (3.0.0) far too much gold in a trade, 85g for a fare of 85s, is hard to miss. Before: a big red card beside the game's trade window
--   while the rider's typed gold is that much. After: a big note for the rider who paid it and for the driver whose window got it, gone by
--   itself, and the same facts as one line in their own chat window. Only words: the gold and the trade are never touched.
-- API: UI.OVERPAY, UI.OverpaidBy, UI.OverpayCard, UI.OverpayNote
-- Internals: Mod.Typed (what the card says), Mod.Rider and Mod.Driver (what the notes say), Mod.Tell, Mod.Look, place, beside, drawCard, drawNote
-- Uses: UI.Kit
-- Later: UI.Rider.Pay (Mod.Total, UI.TradePartnerOK, wordsOf), UI.Toasts (UI.ButtonBoxes, UI.ToastFrames, UI.ClearOfHud), UI.Secure (UI.Cover), Net.Rides
--   (W.PayOnItsWay), Drive.Queue (DR.Due, DR.Rank), Drive.Trade (DR.FareTold), all at run time
-- Events: listens On TRADE_SHOW, On PLAYER_TRADE_MONEY, On TRADE_CLOSED, Listen RIDE, Listen RIDE_GOLD (the rider's gold has gone), Listen DRIVE_PAID;
--   fires (none)
-- Standalone: no
-- Test: tests/overpay/before_test.lua, tests/overpay/after_test.lua
-- From: new in Wuber 3.0.0
--
local _, W = ...
local Mod = W.Module("UI.Overpay", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N, S, call, rideView = KitMod.N, KitMod.S, KitMod.call, KitMod.rideView
local safeScript, now = KitMod.safeScript, KitMod.now
local T = W.Theme
local A = T.Animate
local UI = W.UI

-- overTimes and overBy: both must hold (the quiet red line under the trade, UI.OVERPAY_TIMES, comes much sooner). noteSecs: how long a note stays
UI.OVERPAY = { overTimes = 10, overBy = 50000, noteSecs = 20 }

-- How much more than due it is, when it is so much that it looks like a slip of the hand; else nil.
function UI.OverpaidBy(due, gold)
	due, gold = N(due) or 0, N(gold) or 0
	if due <= 0 or gold < due * UI.OVERPAY.overTimes or gold - due < UI.OVERPAY.overBy then return nil end
	return gold - due
end

-- [data]
local function tradeOpen()
	local tf = rawget(_G, "TradeFrame")
	return type(tf) == "table" and type(tf.IsShown) == "function" and W.Plain(call(tf.IsShown, tf)) == true
end

-- The ride whose fare the open trade may take: the player is in the driver's group or has landed, or it ended unpaid; and not paid yet.
local function owing()
	local rv = rideView()
	local raw = rv and rv.raw
	if not raw or raw.paid or W.PayOnItsWay(raw) then return nil end
	if KitMod.rideActive(rv) then return rv.rank >= KitMod.RIDE_RANK.ingroup and rv or nil end
	return rv.state == "done" and raw.unpaid and not raw.removed and rv or nil
end

-- What stands in the open trade with the driver's side while it is far too much: typed, due. Else nil.
function Mod.Typed()
	if not tradeOpen() then return nil end
	local rv = owing()
	if not rv or UI.TradePartnerOK(rv) ~= true then return nil end
	local typed, due = N(call(rawget(_G, "GetPlayerTradeMoney"))) or 0, W.Mod("UI.Rider.Pay").Total(rv)
	if UI.OverpaidBy(due, typed) then return typed, due end
	return nil
end

-- What went with the trade: the rider's note, or nil. Both sides are told the same difference: over what was due of the fare. (A tip chosen in
-- Wuber is known here alone: it only decides whether this is far too much.)
function Mod.Rider(r, gold, to)
	if type(r) ~= "table" or r.paid then return nil end
	local rv = { price = N(r.price) or 0, raw = r }
	local total = W.Mod("UI.Rider.Pay").Total(rv)
	if not UI.OverpaidBy(total, gold) then return nil end
	local paid = N(r.paidSoFar) or 0
	local due = rv.price > paid and rv.price - paid or total
	local who = W.ShowName(S(to) or S(r.payee) or S(r.driver) or "?", "driver", "as")
	return { gold = gold, line = W.Lf("You paid %s %s, not %s.", who, W.Money(gold), W.Money(due)),
		ask = W.Lf("Not a tip? Ask for %s back.", W.Money(gold - due)) }
end

-- What the riders of the group who still owe would pay (c is not counted): one may pay for all of them.
local function othersOwe(c)
	local DR, sum = W.Drive, 0
	for _, o in pairs(DR.customers) do
		if o ~= c and DR.Rank(o.state) >= DR.Rank("joined") and DR.Rank(o.state) < DR.Rank("paid") then sum = sum + (N(DR.Due(o)) or 0) end
	end
	return sum
end
-- BALLER MODE, with or without a tip of so many percent: a rider's Wuber asked for exactly this much on top.
local function wuberTip(c, over)
	if not (S(c.wuberVer) or S(c.wuberRide) or S(c.rideId)) then return false end
	for _, pct in ipairs(UI.TIP_STOPS) do
		if over == UI.TipFor(c.price, pct) + W.BallerTipFor(c) then return true end
	end
	return false
end
-- The same for the driver whose window got the gold. tip: what of it was more than what they still owed (DRIVE_PAID)
function Mod.Driver(c, gold, tip)
	if type(c) ~= "table" or c.gifted and not c.giftHeld then return nil end
	local due = gold - tip
	if not UI.OverpaidBy(due, gold) or not UI.OverpaidBy(due + othersOwe(c), gold) or wuberTip(c, tip) then return nil end
	local who = W.ShowName(c.name, "rider", "as")
	return { gold = gold, line = W.Lf("%s paid you %s, not %s.", who, W.Money(gold), W.Money(due)),
		ask = W.Lf("Not a tip? Hand back %s.", W.Money(tip)) }
end

-- [draw]
local GAP, EVERY = 10, 0.5
local CARD = { w = 300, name = "WuberOverpayCard" }
local NOTE = { w = 420, name = "WuberOverpayNote", top = 120, unread = 0.45, life = 3 }
local card, note

local function boxOf(f, ue)
	if type(f) ~= "table" or W.Plain(call(f.IsVisible, f)) ~= true then return nil end
	local l, r, b, t, e = N(call(f.GetLeft, f)), N(call(f.GetRight, f)), N(call(f.GetBottom, f)), N(call(f.GetTop, f)), N(call(f.GetEffectiveScale, f))
	if not (l and r and b and t and e) then return nil end
	local k = e / ue
	return { l * k, r * k, b * k, t * k }
end

-- Puts f at l, b or the nearest place that is clear: of every button that asks, pays or casts (the game's trade window is one of them), of
-- the toasts, the other one of the two and, if there is room, of Wuber's window. No such place: where it was wanted.
local function place(f, l, b)
	local ue, w, h = N(UIParent:GetEffectiveScale()) or 1, N(f:GetWidth()) or 0, N(f:GetHeight()) or 0
	local avoid = UI.ButtonBoxes(ue)
	local function add(o) avoid[#avoid + 1] = boxOf(o, ue) end
	for _, t in ipairs(UI.ToastFrames()) do add(t) end
	add(f == card and note or card)
	add(W.Mod("UI.Rider.Pay").StripFrame())
	local n = #avoid
	add(KitMod.ui.phone or KitMod.ui.win)
	for try = #avoid > n and 1 or 2, 2 do
		if try == 2 then avoid[n + 1] = nil end
		local x, y, _, clear = UI.ClearOfHud(l, b, w, h, avoid, true)
		if clear or try == 2 and #avoid == 0 then
			l, b = x, y
			break
		end
	end
	if f.atL == l and f.atB == b then return end
	f.atL, f.atB = l, b
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
end

-- The place beside the trade window: right of it, else left, else over or under it.
local function beside(w, h)
	local tf = boxOf(rawget(_G, "TradeFrame"), N(UIParent:GetEffectiveScale()) or 1)
	local sw, sh = N(UIParent:GetWidth()) or 0, N(UIParent:GetHeight()) or 0
	if not tf then return (sw - w) / 2, (sh - h) / 2 end
	local b = math.max(0, math.min(tf[4], sh) - h)
	if sw - tf[2] >= w + GAP then return tf[2] + GAP, b end
	if tf[1] >= w + GAP then return tf[1] - GAP - w, b end
	local l = math.max(0, math.min(sw - w, (tf[1] + tf[2] - w) / 2))
	if sh - tf[4] >= h + GAP then return l, tf[4] + GAP end
	return l, math.max(0, tf[3] - GAP - h)
end

-- A card with a solid ground (the world is behind it, no window) and one column of centred words
local function build(what, name, wide, kind)
	local f = CreateFrame(what, name, UIParent)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetClampedToScreen(true)
	f:Hide()
	T.Surface(f, kind)
	local ground = T.Wash(f, "card", kind .. ".radius", "BACKGROUND", -6)
	local function paint()
		local r, g, b = T.RGB(T.Look("track.solid"))
		ground:SetColor({ r, g, b, 1 })
	end
	paint()
	T.OnTheme(ground, paint)
	f.column = T.Column(f, { gap = "gap.usual" })
	f.wide = wide
	function f.Words(self, ...) return self.column:Add(W.Mod("UI.Rider.Pay").wordsOf(self.column.body, ...)) end
	UI.Cover(f, true)
	return f
end

local function drawCard(typed, due)
	if not card then
		card = build("Frame", CARD.name, CARD.w, "alert")
		T.Edge(card, "red", nil, "BACKGROUND", 4, 2.5)
		card.title = card:Words("title", "red", "CENTER", "bold")
		card.typedWord = card:Words("body", "quiet", "CENTER", "medium")
		card.typed = card:Words("hero", "red", "CENTER", "bold")
		card.dueWord = card:Words("body", "quiet", "CENTER", "medium")
		card.due = card:Words("hero", "fare", "CENTER", "bold")
		card.title:Say(W.L["Check the gold!"])
		card.typedWord:Say(W.L["You typed"])
		card.dueWord:Say(W.L["You only owe"])
	end
	local new = not card:IsShown()
	if new or card.says ~= typed or card.saysDue ~= due then
		card.says, card.saysDue = typed, due
		card.typed:Say(W.Money(typed))
		card.due:Say(W.Money(due))
		card:Show()
		card:Fit(card.wide)
	end
	local l, b = beside(N(card:GetWidth()) or 0, N(card:GetHeight()) or 0)
	place(card, l, b)
	if new then A.Pop(card, 0.3) end
end

local waiting = {} -- the notes that come after the one on the screen
local function closeNote()
	if not note or not note.data then return end
	note.data = nil
	note:Hide()
	local d = table.remove(waiting, 1)
	if d then Mod.Show(d) end
end
local function placeNote()
	local w, h = N(note:GetWidth()) or 0, N(note:GetHeight()) or 0
	place(note, ((N(UIParent:GetWidth()) or 0) - w) / 2, math.max(0, (N(UIParent:GetHeight()) or 0) - NOTE.top - h))
end
local function drawNote(d)
	if not note then
		note = build("Button", NOTE.name, NOTE.w, "gold")
		note:RegisterForClicks("LeftButtonUp")
		note.title = note:Words("title", "white", "CENTER", "bold")
		note.gold = note:Words("hero", "fare", "CENTER", "bold")
		note.line = note:Words("body", "white", "CENTER", "medium")
		note.ask = note:Words("body", "white", "CENTER", "bold")
		note.title:Say(W.L["That was a lot of gold"])
		local room = CreateFrame("Frame", nil, note.column.body)
		function room.Fit(self, w) self:SetSize(w, NOTE.life) return NOTE.life end
		note.column:Add(room)
		note.life = room:CreateTexture(nil, "ARTWORK")
		note.life:SetHeight(NOTE.life)
		note.life:SetPoint("CENTER")
		local function paint() note.life:SetColorTexture(T.RGB("gold")) end
		paint()
		T.OnTheme(note, paint)
		-- (what came under the mouse this moment was not read: that click was for something else)
		safeScript(note, "OnClick", function(self) if now() - self.since >= NOTE.unread then closeNote() end end)
		safeScript(note, "OnUpdate", function(self, elapsed)
			local left = self.till - now()
			if left <= 0 then return closeNote() end
			self.life:SetWidth(math.max(1, (self.wide - 40) * left / UI.OVERPAY.noteSecs))
			self.acc = (self.acc or 0) + (elapsed or 0)
			if self.acc < EVERY then return end
			self.acc = 0
			if W.Plain(self:IsMouseOver()) ~= true then placeNote() end
		end)
	end
	note.data, note.since, note.till = d, now(), now() + UI.OVERPAY.noteSecs
	note.gold:Say(W.Money(d.gold))
	note.line:Say(d.line)
	note.ask:Say(d.ask)
	note:Show()
	note:Fit(note.wide)
	placeNote()
	A.Pop(note, 0.3)
end
-- [end]

function UI.OverpayCard() return card end
function UI.OverpayNote() return note end

---------------------------------------------------------------------------
-- Before: the gold as it is typed. Looked at with every change the game tells of, and twice a second while the trade is open (the tip can
-- change, and the game may name the partner late). One sound a trade.
---------------------------------------------------------------------------
local rang, looking = false, nil
function Mod.Look()
	local typed, due = Mod.Typed()
	if not typed then
		if card then card:Hide() end
		return
	end
	drawCard(typed, due)
	if not rang then
		rang = true
		W.Sound("wrong")
	end
end
local function look() W.Safe("overpay", Mod.Look) end
W.On("TRADE_SHOW", function()
	rang = false
	local mine = {}
	looking = mine
	local function again()
		if looking ~= mine or not tradeOpen() or not owing() then return end
		look()
		W.After(EVERY, again)
	end
	W.After(EVERY, again)
end)
W.On("PLAYER_TRADE_MONEY", look)
W.Listen("RIDE", function() if card and card:IsShown() then look() end end)
W.On("TRADE_CLOSED", function()
	looking = nil
	if card then card:Hide() end
end)

---------------------------------------------------------------------------
-- After: one note and one chat line for a trade that went through
---------------------------------------------------------------------------
function Mod.Show(d)
	UI.WhenMayOpen("toastnow", function()
		if note and note.data then waiting[#waiting + 1] = d else drawNote(d) end
	end, { key = d, every = 1, max = 600 })
end
function Mod.Tell(d)
	W.Print(d.line .. " " .. d.ask)
	Mod.Show(d)
end
W.Listen("RIDE_GOLD", function(r, gold, to)
	local d = Mod.Rider(r, gold, to)
	if d then Mod.Tell(d) end
end)
-- (mine: this window's own trade; "t": the gold was seen in it)
W.Listen("DRIVE_PAID", function(_, copper, tip, _, mine, how, _, c)
	if not mine or how ~= "t" then return end
	local d = Mod.Driver(c, N(copper) or 0, N(tip) or 0)
	if not d then return end
	Mod.Tell(d)
	call(W.Drive.FareTold) -- (the line in the chat has the payment in it)
end)
