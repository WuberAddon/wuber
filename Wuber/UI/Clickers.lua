-- Module: UI.Clickers
-- Purpose: "Clickers wanted" (2.5.0) on screen: the Clickers tab (Warlocks asking for clickers, an "Offer to click"
--   button each) and, on the Warlock's Crew page while the crew is short, the "Ask for clickers" switch and the offers
--   heard. (2.5.3) On the tab: a Warlock's "Need clickers yourself?" card (one click opens, paused for the crew, and
--   asks; then the same switch and offers), the "Clickers available" list for a Warlock whose crew is short ("Add to
--   crew": the usual crew offer) and anyone's "I can click" card. Its own tab and rows only: nothing on Ride, Trips,
--   the driver list or the map. (2.6.0) A board row says the Warlock's suggested split, and a trade with a crew member
--   shows that member's suggested share so far (Drive.Cut, read only) under the trade window.
-- API: UI.ClickersBoard (Build, Update, Board, WORDS, SplitText, ShareLine, ShowStayPrompt), D.ClickersCrew
-- Internals: WORDS, ageText, needText, board, buildBoard, Acts, askData, crewCard, offerRow, needState, onNeed, needCard, DrawNeed,
--   onAdd, drawAvail, canCard, drawCan, shareBand, shareLine, showShare, wireShare
-- Uses: UI.Kit, UI.Driver.Screens, UI.Driver.Wizard
-- Later: Net.Clickers (W.Clickers at run time), UI.Driver.Crew (calls D.ClickersCrew), UI.Driver.State (D.SetOnline,
--   D.OPEN_WHY at run time), Drive.Service (DR.IsOpen, DR.Mode, DR.SetMode at run time)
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
local CARD_W = WIDTH - 32 -- (2.5.3) the tab's cards, as wide as its row group

-- Every new player-facing line (proposals waiting for the maintainer's yes)
local WORDS = W.LWords(function() return {
	title = L["Clickers wanted"],
	intro = L["Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew."],
	empty = L["No Warlock is asking for clickers right now."],
	emptyAsk = L["No Warlock is asking for clickers right now. Warlocks: press \"I need clickers\" above."],
	note = L["These Warlocks can't summon yet. To book a ride, use the Ride tab."],
	offer = L["Offer to click"],
	offered = L["Offered"],
	sent = L["Offer sent. If they add you, accept the crew offer in your Wuber."],
	askTitle = L["Ask for clickers"],
	askDesc = L["Players with the Clickers board see that you need clickers. Riders don't see you until your crew is complete."],
	offersHead = L["Offers to click"],
	add = L["Add to crew"],
	addTip = L["Sends them a crew offer. They tap Yes in their Wuber."],
	wantsTo = L["wants to click"],
	-- (2.5.3) the tab's cards
	needTitle = L["Need clickers yourself?"],
	needBtn = L["I need clickers"],
	needLine = L["You show on other players' Clickers tab. Riders see you once 2 clickers are in your group."],
	needCrew = L["You're in a crew: your captain asks for clickers."],
	availHead = L["Clickers available"],
	canTitle = L["Happy to click for Warlocks?"],
	canBtn = L["I can click"],
	canOff = L["Press \"I can click\" and Warlocks who need clickers see you and your zone for 30 minutes."],
	canOn = L["Warlocks who need clickers see you and your zone. If one adds you, accept the crew offer in your Wuber."],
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

local function clickCountLine()
	local n = type(W.ClickTotal) == "function" and W.ClickTotal() or 0
	if n < 1 then return nil end
	return W.Plural(n, "You have clicked %d portal.", "You have clicked %d portals.")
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
-- What the tab and the Crew page's card say and offer, as plain data
---------------------------------------------------------------------------
--   Mod.Data({ page = Mod.page }, out) -> out   the Clickers tab
--   Mod.CrewData(captain, out) -> out or nil    the "Ask for clickers" card on the Crew page
--   Mod.page   what the tab remembers, changed only by an act: added = { [key] = GetTime() }, our crew offers to the clickers available

-- [data]

local ItemAt, CutAfter, Button, Carry = UI.ItemAt, UI.CutAfter, WizardMod.Button, WizardMod.Carry

local function DRV()
	local DR = W.Drive
	return type(DR) == "table" and DR or nil
end

local function drCall(DR, name, ...)
	local fn = DR and DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok then return v end
	return nil
end

-- What a Warlock is told: "asking" (the switch and offers), "button" (I need clickers), "why" and the plain reason (in someone's
-- crew, an old summoning addon drives), or nil (not a Warlock, or no need: the crew is complete, a ride is going on).
local function needState(cl)
	local DR = DRV()
	if not (DR and drCall(DR, "IsWarlock") == true) then return nil end
	if cl.Asking() then return "asking" end
	local lock = drCall(DR, "Lock")
	if lock then return "why", D.OPEN_WHY and D.OPEN_WHY[lock] or nil end
	if drCall(DR, "IsCaptain") == false then return "why", WORDS.needCrew end
	local ok, why = cl.CanAsk()
	if ok or why == "off" then return "button" end
	return nil
end

-- The rows of "Ask for clickers", from the top down: the switch's own and one for each offer heard.
local function askData(cl, out, line)
	local asking = cl.Asking()
	local top = ItemAt(out, 1, "ask")
	top.title, top.sub, top.icon = WORDS.askTitle, line, "click"
	top.switch = Button(top.switch, WORDS.askTitle, "ask", not asking, WORDS.askDesc)
	top.switch.on = asking
	local n = 1
	for _, o in ipairs(asking and cl.Offers() or {}) do
		n = n + 1
		local it = ItemAt(out, n, o.key)
		it.name, it.title, it.sub, it.icon = o.name, W.ShowName(o.name, "clicker", "as"), WORDS.wantsTo, "click"
		it.offer = Button(it.offer, WORDS.add, "add", Carry(it.offer, o.key, o.name), WORDS.addTip)
	end
	return CutAfter(out, n)
end

function Mod.CrewData(captain, out)
	local cl = CL()
	if not (cl and cl.Built() and captain and (cl.Asking() or cl.CanAsk())) then return nil end
	return askData(cl, out or {}, WORDS.askDesc)
end

-- The portal. A Warlock with a crew of their own: a dot for each clicker who is there, open as far as they are. Anyone else is a clicker:
-- no dots, and it opens while Warlocks see them. sweep: something is being looked for.
local function portalData(o, need, on)
	o = o or {}
	if need == "asking" or need == "button" then
		o = WizardMod.Portal(o, need == "asking" and 2 or 1)
	else
		o.of, o.dots, o.open = 0, 0, on and 0.9 or 0.45
	end
	o.sweep = need == "asking" or on == true
	return o
end

-- The Warlocks asking.
local function boardData(list, asks)
	for i, r in ipairs(asks) do
		local it = ItemAt(list, i, r.key)
		it.name, it.title, it.icon = r.name, W.ShowName(r.name, "clicker", "as"), "summon"
		it.sub = needText(r.need)
		it.where = W.PlaceLabel(r.place) .. DOT .. ageText(r.age)
		it.split = UB.SplitText(r.split)
		it.offer = Button(it.offer, r.offered and WORDS.offered or WORDS.offer, "click", Carry(it.offer, r.key, r.name),
			WORDS.intro, r.offered and WORDS.sent or nil)
	end
	return CutAfter(list, #asks)
end

-- The clickers a Warlock whose crew is short can add. "Offered" for a minute after our crew offer.
local function availData(list, clickers, added)
	local t = GetTime()
	for i, r in ipairs(clickers) do
		local it = ItemAt(list, i, r.key)
		local sent = added[r.key] ~= nil and t - added[r.key] < 60
		it.name, it.title, it.icon = r.name, W.ShowName(r.name, "clicker", "as"), "click"
		it.sub = W.PlaceLabel(r.place) .. DOT .. ageText(r.age)
		it.offer = Button(it.offer, sent and WORDS.offered or WORDS.add, "offer", Carry(it.offer, r.key, r.name), WORDS.addTip,
			sent and W.Lf("Waiting for %s to tap Yes", W.ShowName(r.name, "driver", "full")) or nil)
	end
	return CutAfter(list, #clickers)
end

-- arg: { page = Mod.page }. title, portal, count (the clicks so far) and, when they are there:
--   need    "asking" (head: how many are missing; ask: the switch and the offers), "button" (head, text), "why" (why: a row with the reason)
--   avail, availHead   the clickers available
--   can     "I can click": on (switch: a row to turn it off) or not (head, text)
--   rows    the Warlocks asking, with intro over them and note under them; empty: the line when there are none. Not while this player asks
--   first   the Warlocks come before "I can click": somebody asks, and this player needs nobody
--   main    the one big button at the foot: "I need clickers" or "I can click"
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or nil
	local cl = CL()
	local need, why = needState(cl)
	local on = cl.IsAvailable()
	local needs = need == "asking" or need == "button"
	local clicks = clickCountLine()
	out.title, out.count, out.need = WORDS.title, clicks, need
	out.portal = portalData(out.portal, need, on)
	local main = nil
	out.head, out.text, out.why, out.whyHead = nil, nil, nil, nil
	if need == "asking" then
		out.ask = askData(cl, out.ask or {}, WORDS.needLine)
		local short = math.max(1, out.portal.of - out.portal.dots) -- (an ask ends by itself once the crew is complete)
		out.head = W.Plural(short, "%d clicker to go", "%d clickers to go")
	else
		out.ask = nil
	end
	if need == "button" then
		out.head, out.text = WORDS.needTitle, WORDS.askDesc
		main = Button(out.main, WORDS.needBtn, "need", nil, WORDS.askDesc)
	elseif need == "why" then
		out.why = why or ""
		out.whyHead = WORDS.needTitle
	end
	out.avail = availData(out.avail or {}, cl.AvailList(), page and page.added or {})
	out.availHead = #out.avail > 0 and WORDS.availHead or nil
	if on or (not needs and cl.CanAvail()) then
		local can = out.can or {}
		out.can = can
		can.on, can.head, can.text = on, not on and WORDS.canTitle or nil, not on and WORDS.canOff or nil
		local tip = on and WORDS.canOn or WORDS.canOff
		if clicks then tip = tip .. "\n" .. clicks end
		if on then
			can.row = can.row or {}
			local r = can.row
			r.title, r.sub, r.icon = WORDS.canBtn, WORDS.canOn, "click"
			r.switch = Button(r.switch, WORDS.canBtn, "can", false, tip)
			r.switch.on = true
		else
			can.row = nil
			main = Button(out.main, WORDS.canBtn, "can", true, tip)
		end
	else
		out.can = nil
	end
	out.main = main
	-- a Warlock asking sees their own ask, its offers and the clickers available: the board of the others asking is not for them then
	out.rows = boardData(out.rows or {}, need ~= "asking" and cl.List() or {})
	local some = #out.rows > 0
	out.first = some and not needs
	out.intro, out.note = some and WORDS.intro or nil, some and WORDS.note or nil
	out.empty = not some and need ~= "asking" and (need == "button" and WORDS.emptyAsk or WORDS.empty) or nil
	return out
end

-- [acts]

Mod.page = { added = {} }
Mod.Acts = {}
local Acts = Mod.Acts

local function redraw(ok, why)
	if D.Refresh then D.Refresh(true) end
	UB.Update()
	if ok then return true end
	return false, why
end

-- The switch "Ask for clickers". (false: the switch goes back)
function Acts.ask(on)
	local cl = CL()
	if cl then cl.Ask(on) end
	return redraw(cl ~= nil and cl.Asking() == on, "refused")
end

-- "I need clickers": sell mode, open by the Drive tab's own path (paused while the crew is short) and ask. Only while that is still what
-- this player may do: one who joined a crew since the button was drawn must not open for riders.
function Acts.need()
	local cl, DR = CL(), DRV()
	if not (cl and DR) or needState(cl) ~= "button" then return redraw(false, "changed") end
	if drCall(DR, "Mode") ~= "sell" then drCall(DR, "SetMode", "sell") end
	if drCall(DR, "IsOpen") ~= true and D.SetOnline then D.SetOnline(true, true) end
	cl.Ask(true)
	return redraw(cl.Asking() == true, "refused")
end

-- In our crew with a Wuber of their own by now: there is nothing left to ask them.
local function joined(key)
	local m = drCall(DRV(), "CrewEntry", key)
	return type(m) == "table" and m.app ~= false
end

-- "Add to crew" on an offer heard: the usual crew offer (they tap Yes in their Wuber), and what they offered is dealt with.
function Acts.add(o)
	local cl = CL()
	local here = joined(o.key)
	local sent = not here and WizardMod.offer(o.name)
	if (sent or here) and cl then cl.DropOffer(o.key) end
	return redraw(sent, here and "changed" or "failed")
end

-- The same for one of the clickers available, who stays in that list ("Offered").
function Acts.offer(r)
	if joined(r.key) then return redraw(false, "changed") end
	local sent = WizardMod.offer(r.name)
	if sent then Mod.page.added[r.key] = GetTime() end
	return redraw(sent, "failed")
end

-- "Offer to click": one whisper to the Warlock the row showed.
function Acts.click(o)
	local cl = CL()
	local ok, why = false, "off"
	if cl then ok, why = cl.Offer(o.key) end
	if ok and UI.Toast then UI.Toast(WORDS.sent, "info") end
	return redraw(ok, why)
end

-- "I can click", on or off.
function Acts.can(on)
	local cl = CL()
	local ok, why = false, "off"
	if cl then ok, why = cl.Available(on) end
	return redraw(ok, why)
end

-- [end]

-- (2.5.3) a wrapped line; Chinese is written without spaces, so there it may also break between characters (as T.Para)
local function wrapText(fs)
	fs:SetWordWrap(true)
	local code = W.Locale and W.Locale.Code and W.Locale.Code()
	if (code == "zhCN" or code == "zhTW") and type(fs.SetNonSpaceWrap) == "function" then fs:SetNonSpaceWrap(true) end
end

---------------------------------------------------------------------------
-- The Clickers tab
---------------------------------------------------------------------------

local board = nil

local function offerKey(key)
	return key ~= nil and Acts.click({ key = key })
end

local function shiftCopy(rec, anchor)
	if type(IsShiftKeyDown) ~= "function" then return false end
	local okS, down = pcall(IsShiftKeyDown)
	if not (okS and W.Plain(down) == true) then return false end
	D.CopyName(rec, anchor)
	return true
end

local function onOffer(row)
	if row.asking and shiftCopy(row.asking, row) then return end
	offerKey(row.clickKey)
end

local function buildBoard(body)
	local b = { body = body, still = UI.Still(Mod) } -- (still: for the offers and the clickers available under them, which move up with them)
	b.title = T.Text(body, "heading", "white", "LEFT", "bold")
	b.title:SetPoint("TOPLEFT", body, "TOPLEFT", 16, -18)
	b.title:SetText(WORDS.title)
	b.scroll = T.Scroll(body)
	b.scroll:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -56)
	b.scroll:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
	local c = b.scroll.content
	-- (2.5.3) paragraphs (T.Para: Chinese may break between characters), placed by UB.Update
	b.intro = T.Para(c, "caption", "muted", WIDTH - 40)
	b.intro:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -4)
	b.intro:SetPara(WORDS.intro)
	b.clickCount = T.Para(c, "caption", "muted", WIDTH - 40)
	b.group = T.RowGroup(c, WIDTH - 32)
	b.rows = {} -- (made as they are needed: nothing is built at login)
	b.empty = T.Para(c, "body", "muted", WIDTH - 40)
	b.empty:SetPara(WORDS.empty)
	b.note = T.Para(c, "caption", "muted", WIDTH - 40)
	b.note:SetPara(WORDS.note)
	return b
end

local function wireShiftRow(row, field)
	row:SetScript("OnMouseUp", function(self, btn)
		if (btn == nil or btn == "LeftButton") and self[field] then shiftCopy(self[field], self) end
	end)
	if row.button then
		row.button:HookScript("OnClick", function(btn)
			if btn.inactive and row[field] then shiftCopy(row[field], row) end
		end)
	end
end

local function newRow(b)
	local row = b.group:Row({ title = "", sub = "", right = "button", value = WORDS.offer, tip = false, onClick = onOffer })
	wireShiftRow(row, "asking")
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
	local y = 4
	if cl then
		y = UB.DrawNeed(b, cl, y)
		y = UB.DrawAvail(b, cl, y)
		b.still:Drawn(b.needState == "asking" and b.need.items or nil, b.avail and b.avail.list)
		y = UB.DrawCan(b, cl, y)
	end
	local countText = clickCountLine()
	if countText then
		b.clickCount:SetPara(countText)
		b.clickCount:ClearAllPoints()
		b.clickCount:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
		setShown(b.clickCount, true)
		y = y + math.max(14, tonumber(b.clickCount.paraH) or 14) + 12
	else
		setShown(b.clickCount, false)
	end
	-- (2.5.3) a Warlock asking sees their own ask, its offers and the clickers available: the board of other Warlocks
	-- asking is not for them then (the tab stays within its word budget)
	local own = b.needState == "asking"
	-- (the intro and the note speak of the rows: only with rows; an empty board says so in one line)
	setShown(b.intro, not own and #list > 0)
	if own then
		for _, row in ipairs(b.rows) do setShown(row, false) end
		setShown(b.group, false)
		setShown(b.empty, false)
		setShown(b.note, false)
		b.scroll:SetContentHeight(y + 4)
		return
	end
	if #list > 0 then
		b.intro:ClearAllPoints()
		b.intro:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
		y = y + math.max(14, tonumber(b.intro.paraH) or 14) + 12
	end
	for i = 1, math.min(MAX_ROWS, math.max(#list, #b.rows)) do
		local r = list[i]
		local row = b.rows[i] or newRow(b)
		row.off = r == nil
		row.asking = r
		if r then
			row.clickKey = r.key
			row:SetTitle(W.ShowName(r.name, "clicker", "as"))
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
		-- (2.5.3) the note speaks of the rows: only under them
		b.note:ClearAllPoints()
		b.note:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
		setShown(b.note, true)
		y = y + math.max(14, tonumber(b.note.paraH) or 14) + 16
	else
		setShown(b.group, false)
		b.empty:SetPara(b.needState == "button" and WORDS.emptyAsk or WORDS.empty)
		b.empty:ClearAllPoints()
		b.empty:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
		setShown(b.empty, true)
		setShown(b.note, false)
		y = y + math.max(14, tonumber(b.empty.paraH) or 14) + 16
	end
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

-- (3.0.0) Drawn like the rest of the page: a row with the switch, then a row for each offer, every one a card of the look's own. What it
-- says is askData, its clicks are Mod.Acts, and no row takes a click just after another one went (UI.Still).

local OFFER = { "title", "sub", "icon", "offer", "name" }

local function offerRow(host, still)
	local row = T.ItemRow(host, { left = "icon", right = { "button" }, mod = still, air = WizardMod.AIR })
	-- Shift and a click copy the name, on the row and on its button
	local function copied() return shiftCopy(row.wuberShown, row) end
	row.mod = { Acts = { add = function(o)
		if copied() then return false, "copied" end
		return UI.Act(still, "add", o)
	end } }
	row:HookScript("OnMouseUp", function(_, btn) if btn == nil or btn == "LeftButton" then copied() end end)
	return row
end

-- The "Ask for clickers" part of the Crew page, and of the Clickers tab: card:Paint(cl, line). of: the page's own UI.Still, which
-- hears from the page what is drawn.
-- card.items is what it shows; card.rows the offers' rows. card:Fit(width): how tall it is (T.Column)
local function crewCard(parent, of)
	local card = CreateFrame("Frame", nil, parent)
	local c = T.Column(card, { pad = 0 })
	local still = UI.Still(Mod, of)
	card.column, card.items = c, {}
	card.top = c:Add(T.ItemRow(c.body, { left = "icon", right = { "switch" }, mod = still, air = WizardMod.AIR }))
	card.title, card.desc = card.top.title, card.top.sub
	card.head = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "bold"), { gap = "gap.big" })
	card.offers = c:Add(T.List(c.body, { scroll = false, gap = "gap.usual", fields = OFFER,
		build = function(host) return offerRow(host, still) end,
		paint = function(row, it)
			row:Set(it)
			for _, control in ipairs(row.controls) do row.btn = control.frame end
			row.name = row.title
		end }))
	card.rows = card.offers.order
	local heard = {}
	function card.Paint(self, cl, line)
		local items = askData(cl, self.items, line)
		self.top:Set(items[1])
		self.toggle = self.top.controls[1].frame
		for i = 2, math.max(#items, #heard + 1) do heard[i - 1] = items[i] end
		self.head:SetText(#heard > 0 and WORDS.offersHead or "")
		self.head:SetShown(#heard > 0)
		self.offers:SetShown(#heard > 0)
		self.offers:Set(heard)
	end
	return card
end

-- Draws it at y on the Crew page's content c; returns the y under it (y itself when nothing shows). A page with a column puts
-- s.clickersCard in it: then the column gives it its place and its width.
function D.ClickersCrew(s, c, y, captain)
	local cl = CL()
	local show = cl and cl.Built() and captain and (cl.Asking() or cl.CanAsk())
	local card = s.clickersCard
	if not show then
		if card then card:Hide() end
		return y
	end
	if not card then
		card = crewCard(c, s.still)
		s.clickersCard = card
	end
	card:Paint(cl, WORDS.askDesc)
	card:Show()
	if card.wuberIn then return y + 1 end
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	return y + card:Fit(INNER) + 12
end

---------------------------------------------------------------------------
-- (2.5.3) The Clickers tab's cards: "Need clickers yourself?" (Warlocks), "Clickers available" (a Warlock whose crew is
-- short) and "I can click" (anyone). Built the first time they show; plain addon clicks (no protected action).
---------------------------------------------------------------------------

-- Asking: as on the Crew page, with a line of its own. Before that one card: the question, and the button or why there is none.
local function needCard(parent, still)
	local card = crewCard(parent, still)
	local call = CreateFrame("Frame", nil, card.column.body)
	T.Surface(call, "plain")
	local c = T.Column(call, { pad = "pad.card", gap = "gap.big" })
	call.title = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"))
	card.why = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	card.ask = c:Add(T.Pill(c.body, WORDS.needBtn, "primary"))
	card.ask:SetScript("OnClick", function() UI.Act(Mod, "need") end)
	card.call = card.column:Add(call)
	return card
end

function UB.DrawNeed(b, cl, y)
	local state, why = needState(cl)
	b.needState = state
	if not state then
		if b.need then b.need:Hide() end
		return y
	end
	local card = b.need or needCard(b.scroll.content, b.still)
	b.need = card
	local asking = state == "asking"
	card.top:SetShown(asking)
	card.call:SetShown(not asking)
	if asking then
		card:Paint(cl, WORDS.needLine)
	else
		card.head:Hide()
		card.offers:Hide()
		card.call.title:SetText(WORDS.needTitle)
		card.ask:SetShown(state == "button")
		card.why:SetShown(state == "why")
		card.why:SetText(state == "why" and why or "")
	end
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", b.scroll.content, "TOPLEFT", 16, -y)
	card:Show()
	return y + card:Fit(CARD_W) + 12
end

-- "Add to crew" on a clicker available (a click): the usual crew offer (they tap Yes in their Wuber).
local function onAdd(row)
	local r = row.avail
	if not r then return end
	if shiftCopy(r, row) then return end
	UI.Act(board.still, "offer", r)
end

function UB.DrawAvail(b, cl, y)
	local list = cl.AvailList()
	local a = b.avail
	if a then a.list = list end
	if #list == 0 then
		if a then
			a.head:Hide()
			a.group:Hide()
		end
		return y
	end
	if not a then
		local c = b.scroll.content
		a = { rows = {} }
		a.head = T.Text(c, "caption", "glow", "LEFT", "bold")
		a.head:SetWidth(CARD_W - 8)
		a.head:SetText(WORDS.availHead)
		a.group = T.RowGroup(c, CARD_W)
		b.avail, a.list = a, list
	end
	local c = b.scroll.content
	a.head:ClearAllPoints()
	a.head:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
	a.head:Show()
	y = y + 20
	local t = GetTime()
	for i = 1, math.min(MAX_ROWS, math.max(#list, #a.rows)) do
		local r = list[i]
		if r then r.id = r.key end
		local row = a.rows[i]
		if not row then
			row = a.group:Row({ title = "", sub = "", right = "button", value = WORDS.add, tip = false, onClick = onAdd })
			wireShiftRow(row, "avail")
			a.rows[i] = row
		end
		row.off = r == nil
		row.avail = r
		if r then
			local sent = Mod.page.added[r.key] ~= nil and t - Mod.page.added[r.key] < 60
			row:SetTitle(W.ShowName(r.name, "clicker", "as"))
			row:SetSub(r.place .. DOT .. ageText(r.age))
			if row.button then
				row.button:SetLabel(sent and WORDS.offered or WORDS.add)
				row.button:SetActive(not sent)
			end
		end
		setShown(row, r ~= nil)
	end
	a.group:ClearAllPoints()
	a.group:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -y)
	local h = a.group:LayoutNow()
	a.group:Show()
	return y + h + 12
end

-- "I can click" (anyone not in a crew, not grouped with a Warlock and not asking for clickers)
local function canCard(c)
	local card = T.Card(c, CARD_W, 80, { colour = "card", radius = 14, shadow = false })
	card.title = T.Text(card, "body", "white", "LEFT", "bold")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
	card.title:SetWidth(CARD_W - 28 - 56)
	wrapText(card.title)
	card.desc = T.Para(card, "caption", "muted", CARD_W - 28)
	card.btn = T.Pill(card, WORDS.canBtn, "dark", CARD_W - 28, 32)
	card.btn:SetScript("OnClick", function()
		local cl = CL()
		if cl then cl.Available(true) end
		UB.Update()
	end)
	T.Tip(card.btn, WORDS.canBtn, function()
		local line = clickCountLine()
		return line and (WORDS.canOff .. "\n" .. line) or WORDS.canOff
	end)
	card.toggle = T.Toggle(card, true, function(on)
		local cl = CL()
		if cl then cl.Available(on) end
		UB.Update()
	end)
	card.toggle:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -12)
	T.Tip(card.toggle, WORDS.canBtn, function()
		local line = clickCountLine()
		return line and (WORDS.canOn .. "\n" .. line) or WORDS.canOn
	end)
	return card
end

function UB.DrawCan(b, cl, y)
	local on = cl.IsAvailable()
	-- (a Warlock who needs clickers sees the Need card instead)
	local needs = b.needState == "button" or b.needState == "asking"
	if (not on and not cl.CanAvail()) or (needs and not on) then
		if b.can then b.can:Hide() end
		return y
	end
	local card = b.can or canCard(b.scroll.content)
	b.can = card
	card.title:SetWidth(on and (CARD_W - 28 - 56) or (CARD_W - 28)) -- (the switch beside it only when on)
	card.title:SetText(on and WORDS.canBtn or WORDS.canTitle)
	local dw = on and (CARD_W - 28 - 56) or (CARD_W - 28)
	card.desc.paraW = dw
	card.desc:SetWidth(dw)
	local dh = card.desc:SetPara(on and WORDS.canOn or WORDS.canOff)
	local h = 12 + math.max(16, tonumber(card.title:GetStringHeight()) or 16) + 6
	card.desc:ClearAllPoints()
	card.desc:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -h)
	h = h + math.max(14, tonumber(dh) or 14) + 10
	setShown(card.toggle, on)
	if card.toggle.on ~= on then card.toggle:SetOn(on) end
	setShown(card.btn, not on)
	if not on then
		card.btn:ClearAllPoints()
		card.btn:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -h)
		h = h + 32 + 10
	end
	h = h + 2
	card:SetHeight(h)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", b.scroll.content, "TOPLEFT", 16, -y)
	card:Show()
	return y + h + 12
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
			return W.Lf("Wuber: suggested share for %s so far: %s", W.ShowName(name, "driver", "full"), W.Money(r.share))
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
-- (2.6.4 05b) Clicker's "Stay a minute for the next portal?" prompt
---------------------------------------------------------------------------

local STAY_SECONDS = 120
local myClickRides = {}
local stayTimerToken = 0
local stayCaptain = nil
local lastStayPromptAt = -100

local function leavePartySafe()
	W.AfterCombat(function()
		if W.InGroup and not W.InGroup() then return end
		local fn = type(C_PartyInfo) == "table" and C_PartyInfo.LeaveParty or nil
		if type(fn) ~= "function" then fn = LeaveParty end
		if type(fn) == "function" then W.Try("leave", fn) end
	end)
end

local function onStayClick()
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Send) == "function" then
		DR.Send("STAY", STAY_SECONDS)
	end
	local cap = type(DR) == "table" and DR.CaptainKey and DR.CaptainKey() or nil
	stayCaptain = cap
	stayTimerToken = stayTimerToken + 1
	local tok = stayTimerToken
	if W.After and cap then
		W.After(STAY_SECONDS, function()
			if tok ~= stayTimerToken then return end
			local dr = W.Drive
			if type(dr) ~= "table" then return end
			if dr.IsCaptain and dr.IsCaptain() then return end
			if not (dr.CaptainKey and dr.CaptainKey() == cap) then return end
			if dr.opts and dr.opts().kickAfter == false then return end
			leavePartySafe()
			if dr.LeaveCrew then dr.LeaveCrew() end
		end)
	end
end

local function onLeaveClick()
	stayTimerToken = stayTimerToken + 1
	stayCaptain = nil
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Send) == "function" then
		DR.Send("STAY", 0)
	end
	leavePartySafe()
	if type(DR) == "table" and DR.LeaveCrew then DR.LeaveCrew() end
end

local function nowTime()
	return (type(GetTime) == "function" and GetTime()) or 0
end

function UB.ShowStayPrompt()
	if W.InCombat and W.InCombat() then return nil end
	if type(UI.Toast) ~= "function" then return nil end
	lastStayPromptAt = nowTime()
	return UI.Toast(L["Stay a minute for the next portal?"], "stay", nil, true, {
		{ label = L["Stay"], fn = onStayClick },
		{ label = L["Leave"], fn = onLeaveClick },
	})
end

local function hasNextRider(DR, doneKey)
	local nw = DR.NextWaiting and DR.NextWaiting()
	if nw and nw.key ~= doneKey then return true end
	for k, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and k ~= doneKey and (c.state == "invited" or c.state == "joined" or c.state == "summoning") then
			return true
		end
	end
	return false
end

local function maybePromptStay(phase, data)
	if phase == "h" then
		if type(data) == "table" and data.helper == W.myKey and data.caster ~= W.myKey and data.key then
			myClickRides[data.key] = nowTime()
		end
		return
	end
	if phase ~= "s" or type(data) ~= "table" or data.caster == W.myKey then return end
	if W.InCombat and W.InCombat() then return end
	local DR = W.Drive
	if type(DR) ~= "table" then return end
	if DR.IsCaptain and DR.IsCaptain() then return end
	if not (DR.CaptainKey and DR.CaptainKey()) then return end
	if DR.LastRide and DR.LastRide() then return end
	if not hasNextRider(DR, data.key) then return end
	local now = nowTime()
	if now - lastStayPromptAt < 5 then return end
	local clicked = data.key and myClickRides[data.key] and (now - myClickRides[data.key]) <= 120
	if not clicked and data.key and DR.customers and DR.customers[data.key] then
		local helps = DR.customers[data.key].helps
		clicked = type(helps) == "table" and helps[W.myKey] == true
	end
	if not clicked then return end
	UB.ShowStayPrompt()
end

---------------------------------------------------------------------------
-- (2.6.4) Quiet toast for "I can click" players when a Warlock asks for clickers
---------------------------------------------------------------------------

local TOAST_GAP = 600
local TOAST_HOUR = 3600
local TOAST_MAX_HOUR = 3

local function toastStamp()
	if type(time) ~= "function" then return nil end
	local ok, v = pcall(time)
	return ok and type(v) == "number" and v or nil
end

local function maybeAskToast(key, name)
	local cl = CL()
	if not (cl and cl.Built() and cl.BoardOn() and cl.IsAvailable()) then return false end
	name = W.Str(name)
	if not (key and name) or cl.Offered(key) then return false end
	if type(W.InCombat) == "function" and W.InCombat() == true then return false end
	if type(W.InInstance) == "function" and W.InInstance() == true then return false end
	if type(W.RideActive) == "function" and W.RideActive() == true then return false end
	if type(UI.Toast) ~= "function" then return false end
	if type(UI.MayOpen) == "function" and UI.MayOpen("toast") ~= true then return false end
	local t = toastStamp()
	local db = W.db
	if not t or type(db) ~= "table" then return false end
	if type(db.clicker) ~= "table" then db.clicker = { n = 0, via = {} } end
	local raw = type(db.clicker.toastAt) == "table" and db.clicker.toastAt or {}
	local kept = {}
	for _, at in ipairs(raw) do
		if type(at) == "number" and t - at < TOAST_HOUR and at <= t + 60 then
			if t - at < TOAST_GAP then
				db.clicker.toastAt = raw
				return false
			end
			kept[#kept + 1] = at
		end
	end
	if #kept >= TOAST_MAX_HOUR then
		db.clicker.toastAt = kept
		return false
	end
	local short = W.ShowName(name, "clicker")
	local function openTab()
		if type(UI.Toggle) == "function" then UI.Toggle(true) end
		if type(UI.SelectTab) == "function" then UI.SelectTab("Clickers") end
	end
	local function clickFor()
		offerKey(key)
	end
	local shown = UI.Toast(W.Lf("%s needs a clicker.", short), "ask", openTab, nil, { label = W.L["Click to help"], fn = clickFor })
	if not shown then
		db.clicker.toastAt = kept
		return false
	end
	kept[#kept + 1] = t
	db.clicker.toastAt = kept
	return true
end

---------------------------------------------------------------------------
-- Wiring (only when built)
---------------------------------------------------------------------------

local function wireStay()
	W.Listen("DRIVE_RITUAL", function(_, phase, data) maybePromptStay(phase, data) end)
	W.Listen("DRIVE_CREW", function()
		local dr = W.Drive
		local cap = type(dr) == "table" and dr.CaptainKey and dr.CaptainKey() or nil
		if cap ~= stayCaptain then
			stayTimerToken = stayTimerToken + 1
			stayCaptain = cap
		end
	end)
end

local function wire()
	local cl = CL()
	if not (cl and cl.Built()) then return end
	if UI.AddTab then UI.AddTab("Clickers", UB.Build) end
	wireShare()
	W.Listen("CLICKERS", function(what, key, name)
		if what == "ask_heard" then
			maybeAskToast(key, name)
			return
		end
		if board and board.body:IsVisible() then UB.Update() end
		if what ~= "board" and what ~= "avail" and D.Refresh then D.Refresh(true) end
	end)
	W.Listen("DRIVE_RITUAL", function(_, phase)
		if phase == "h" and board and board.body:IsVisible() then UB.Update() end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "clickersBoard" and board then UB.Update() end
	end)
	W.Listen("RESIZE", function()
		if not board then return end
		if board.scroll and board.scroll.Refit then board.scroll:Refit() end
		if board.body and board.body:IsVisible() then UB.Update() end
	end)
	-- the ages on the board: drawn again every 10 s while the tab shows
	W.Every(10, function() if board and board.body:IsVisible() then UB.Update() end end)
end
-- (at login: the tab is added once the window is built; nothing reaches another file while this one loads)
W.OnLogin(function()
	wire()
	wireStay()
end)
