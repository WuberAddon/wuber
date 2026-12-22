-- Module: UI.Clickers
-- Purpose: "Clickers wanted" (2.5.0) on screen: the Clickers tab and, on the Crew page of a Warlock whose crew is short, "Ask for
--   clickers" with the offers heard. The tab: the Warlocks asking, each with "Offer to click"; for a Warlock "I need clickers" (one
--   click opens, paused for the crew, and asks; then the switch, the offers and the clickers available); for anyone else "I can
--   click". Its own tab and rows only: nothing on Ride, Trips, the driver list or the map. What it says is plain data, every click
--   a named act. And what runs with the window closed: the crew share under a trade, "Stay a minute", "needs a clicker".
-- API: UI.ClickersBoard (Build, Update, Board, WORDS, SplitText, ShareLine, ShareBand, ShowStayPrompt), D.ClickersCrew
-- Internals: Data, CrewData, Acts, page (see "What the tab"), needState, askData, players (a list of rows), crewCard, arrange, paint,
--   board (the tab as drawn), shareLine, showShare, wireShare
-- Uses: UI.Kit, UI.Driver.Screens, UI.Driver.Wizard, Theme.Flow
-- Later: Net.Clickers (W.Clickers at run time), UI.Driver.Crew (calls D.ClickersCrew), UI.Driver.State (D.SetOnline,
--   D.OPEN_WHY at run time), Drive.Service (DR.IsOpen, DR.Mode, DR.SetMode at run time)
-- Events: listens Listen CLICKERS, Listen DRIVE, Listen SETTINGS, On TRADE_SHOW, Listen DRIVE_CUT, On TRADE_CLOSED (the crew share
--   line; all only when built); fires (none)
-- Standalone: no
-- Test: tests/clickers/e_tabs_test.lua
-- From: new in Wuber 2.5.0
--
-- With the build switch off (W.Clickers.Built() false) the tab is never added and the Crew page draws nothing here.
-- The tab shows while the board is on (Settings, "Show the Clickers board": on by default; UI.Window's tab rule).
local _, W = ...
local Mod = W.Module("UI.Clickers", { "UI.Kit", "UI.Driver.Screens", "UI.Driver.Wizard", "Theme.Flow" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local FlowMod = W.Mod("Theme.Flow")
local INNER, PAD = ScreensMod.INNER, ScreensMod.PAD
local T = W.Theme
local UI = W.UI
local D = W.Driver
local L = W.L

local DOT = " \194\183 "
local MAX_ROWS = 20 -- (the board keeps no more: Net.Clickers)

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
	addTip = L["Sends them a crew offer. They tap Yes in their Wuber."],
	wantsTo = L["wants to click"],
	-- (2.5.3) the tab's cards
	needTitle = L["Need clickers yourself?"],
	needBtn = L["I need clickers"],
	needLine = L["You show on other players' Clickers tab. Riders see you once 2 clickers are in your group."],
	needCrew = L["You're in a crew: your captain asks for clickers."],
	availHead = L["Clickers available"],
	ready = L["Crew ready"],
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
-- crew, an old summoning addon drives), "ready" (their crew is complete), or nil (not a Warlock, or a ride is going on).
local function needState(cl)
	local DR = DRV()
	if not (DR and drCall(DR, "IsWarlock") == true) then return nil end
	if cl.Asking() then return "asking" end
	local lock = drCall(DR, "Lock")
	if lock then return "why", D.OPEN_WHY and D.OPEN_WHY[lock] or nil end
	if drCall(DR, "IsCaptain") == false then return "why", WORDS.needCrew end
	if (tonumber(drCall(DR, "CrewHere")) or 0) >= DR.CREW_NEED then return "ready" end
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
	if need == "asking" or need == "button" or need == "ready" then
		o = WizardMod.Portal(o, need == "ready" and 3 or need == "asking" and 2 or 1)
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
		it.sub, it.where = W.PlaceLabel(r.place), ageText(r.age)
		it.offer = Button(it.offer, sent and WORDS.offered or WORDS.add, "offer", Carry(it.offer, r.key, r.name), WORDS.addTip,
			sent and W.Lf("Waiting for %s to tap Yes", W.ShowName(r.name, "driver", "full")) or nil)
	end
	return CutAfter(list, #clickers)
end

-- arg: { page = Mod.page }. title, portal, count (the clicks so far) and, when they are there:
--   need    "asking" (head: how many are missing; ask: the switch and the offers), "button" (head, text), "why" (why: a row with the reason)
--           "ready" (head)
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
	local needs = need == "asking" or need == "button" -- (who has a crew of their own is no free clicker either)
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
	elseif need == "ready" then
		out.head = WORDS.ready
	elseif need == "why" then
		out.why = why or ""
		out.whyHead = WORDS.needTitle
	end
	out.avail = availData(out.avail or {}, cl.AvailList(), page and page.added or {})
	out.availHead = #out.avail > 0 and WORDS.availHead or nil
	if on or (not needs and need ~= "ready" and cl.CanAvail()) then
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
	out.empty = not some and need ~= "asking" and WORDS.empty or nil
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

-- Shift and a click: the box with a player's name to copy. c.by: the row it opens beside.
function Acts.copy(c)
	D.CopyName(c.rec, c.by)
	return true
end

-- "I can click", on or off.
function Acts.can(on)
	local cl = CL()
	local ok, why = false, "off"
	if cl then ok, why = cl.Available(on) end
	return redraw(ok, why)
end

-- [draw]
local Hero, Words, Say, ROOM, AIR = WizardMod.Hero, WizardMod.Words, WizardMod.Say, WizardMod.ROOM, WizardMod.AIR
local PORTAL = 88
local board = nil

-- Shift and a click copy the name and do nothing else.
local function shiftCopy(rec, anchor)
	if type(rec) ~= "table" or type(IsShiftKeyDown) ~= "function" then return false end
	local okS, down = pcall(IsShiftKeyDown)
	if not (okS and W.Plain(down) == true) then return false end
	UI.Act(Mod, "copy", { rec = rec, by = anchor })
	return true
end

-- What does not fit beside a row's button stands under its words, over the row's whole width: place and age, and the suggested split.
-- In a language whose button is too wide to stand beside the words, they are all together and the button is under them.
local FACTS = { gap = 2, clear = 1 }
-- from the row's own foot (where the row puts this part) up to the end of its words, and past its button
local function slack(row)
	local words, b = (row.sub.wuberText or "") ~= "" and row.sub or row.title, row.controls[1]
	local _, _, _, _, y = words:GetPoint(1)
	local _, _, _, _, mid = b.frame:GetPoint(1)
	local foot = math.max(-y + words:GetHeight() + FACTS.gap, b.on and -mid + b.frame:GetHeight() / 2 + FACTS.clear or 0)
	return math.max(0, row.fitted.height - foot)
end
local function factsPart(row)
	local f = CreateFrame("Frame", nil, row)
	f:Hide()
	f.lines = { T.Text(f, T.ROW.sub, "quiet", "LEFT", "regular"), T.Text(f, T.ROW.sub, "quiet", "LEFT", "regular") }
	function f.Fit(self, width)
		local y = -slack(row)
		for i, line in ipairs(self.lines) do
			if line:IsShown() then
				if i > 1 then y = y + FACTS.gap end
				local high = T.FitPart(line, width)
				T.PlaceOnce(line, "TOPLEFT", self, "TOPLEFT", 0, -y)
				y = y + high
			end
		end
		self:SetSize(width, y + AIR)
		return y + AIR
	end
	local where, split, done, at, laid -- (done: what was laid out, at which width, as which layout of the row)
	function f.Paint(_, a, b)
		where, split = a, b
		Say(f.lines[1], a)
		Say(f.lines[2], b)
	end
	local fit, button, own, says = row.Fit, row.controls[1], nil, nil
	local function apart(yes)
		f:SetShown(yes and where ~= nil)
		row.sub:SetText(yes and own or own .. (where and "\n" .. where or "") .. (split and "\n" .. split or ""))
		row.layout = row.layout + 1
	end
	local function under() return where ~= nil and button.on and button.drops end
	function row.Fit(self, width)
		own = self.wuberDrawn.sub or ""
		local mark = own .. "\n" .. (where or "") .. "\n" .. (split or "")
		if done == mark and at == width and laid == self.layout and says == self.sub.wuberText then
			local high = fit(self, width)
			if not (under() and f:IsShown()) then return high end
		end
		apart(true)
		local high = fit(self, width)
		if under() then
			apart(false)
			high = fit(self, width)
		end
		done, at, laid, says = mark, width, self.layout, self.sub.wuberText
		return high
	end
	return f
end

-- A list of players with a button each: list:Set(items). still: the page's own UI.Still, as whose acts the buttons run.
local PLAYER = { "title", "sub", "icon", "offer", "name", "where", "split" }
local function playerRow(host, still)
	local row = T.ItemRow(host, { left = "icon", right = { "button" }, air = AIR })
	local function copied() return shiftCopy(row.wuberShown, row) end
	row.mod = { Acts = setmetatable({}, { __index = function(_, name)
		return function(arg)
			if copied() then return false, "copied" end
			return UI.Act(still, name, arg)
		end
	end }) }
	row:HookScript("OnMouseUp", function(_, btn) if btn == nil or btn == "LeftButton" then copied() end end)
	return row
end
local function players(parent, still)
	return T.List(parent, { scroll = false, gap = "gap.usual", max = MAX_ROWS, fields = PLAYER,
		build = function(host) return playerRow(host, still) end,
		paint = function(row, it)
			row:Set(it)
			if it.where and not row.below then row.below = factsPart(row) end
			if row.below then row.below:Paint(it.where, it.split) end
			if not row.btn then
				row.btn = row.controls[1].frame
				row.button, row.name = row.btn, row.title
				-- (a button that is off runs no act: the name can be copied all the same)
				row.btn:HookScript("OnClick", function(b) if b.inactive then shiftCopy(row.wuberShown, row) end end)
			end
		end })
end

-- "Ask for clickers" and the offers heard, on the Crew page and on the tab: card:Paint(items), nil: only what the page adds to it.
-- still: the page's own UI.Still, which hears from the page what is drawn (card.items). over(column): what stands over the switch.
-- card:Fit(width): how tall it is (T.Column).
local function crewCard(parent, of, over)
	local card = CreateFrame("Frame", nil, parent)
	local c = T.Column(card, { pad = 0 })
	local still = UI.Still(Mod, of)
	card.column = c
	if over then over(card, c) end
	card.top = c:Add(T.ItemRow(c.body, { left = "icon", right = { "switch" }, mod = still, air = AIR }), { gap = ROOM.part })
	card.title, card.desc = card.top.title, card.top.sub
	card.head = c:Add(Words(c, "sub", "quiet", "LEFT", "bold"), { gap = "gap.big" })
	card.offers = c:Add(players(c.body, still), { gap = "gap.usual" })
	card.rows = card.offers.order
	local heard = {}
	function card.Paint(self, items)
		self.items = items
		self.top:SetShown(items ~= nil)
		for i = 1, math.max(items and #items - 1 or 0, #heard) do heard[i] = items and items[i + 1] or nil end
		if items then
			self.top:Set(items[1])
			self.toggle = self.top.controls[1].frame
		end
		Say(self.head, #heard > 0 and WORDS.offersHead or nil)
		self.offers:SetShown(#heard > 0)
		self.offers:Set(heard)
	end
	return card
end

-- Draws it at y on the Crew page's content c; returns the y under it (y itself when nothing shows). A page with a column puts
-- s.clickersCard in it: then the column gives it its place and its width.
local function onCrewPage(s, c, y, captain)
	local card = s.clickersCard
	local items = Mod.CrewData(captain, card and card.items)
	if not items then
		if card then card:Hide() end
		return y
	end
	if not card then
		card = crewCard(c, s.still)
		s.clickersCard = card
	end
	card:Paint(items)
	card:Show()
	if card.wuberIn then return y + 1 end
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	return y + card:Fit(INNER) + 12
end

---------------------------------------------------------------------------
-- The Clickers tab
---------------------------------------------------------------------------

-- What stands where. The portal is the page's one picture, the words under it belong to it, and the big button is pinned at the foot. With
-- nothing to list, the height nobody needs goes half over the portal and half under the words.
local function arrange(b, d)
	local list = d.rows[1] or d.avail[1] or d.ask and d.ask[2]
	local kind = (d.need or "") .. (d.first and " first" or " own") .. (list and " list" or "") .. (d.can and d.can.on and " on" or "")
	if b.kind == kind then return end
	b.kind = kind
	local c, on = b.column, d.can and d.can.on
	local under = d.portal.of > 0 and "gap.big" or 0 -- (without dots their line is the room under the portal)
	c:Clear()
	if not list then c:Add(b.over, { gap = 0, fill = true }) end
	c:Add(b.hero, { gap = 0 })
	c:Add(b.need, { gap = under })
	if on or not d.first then c:Add(b.can, { gap = d.need and ROOM.part or under }) end
	c:Add(b.availHead, { gap = ROOM.section })
	c:Add(b.availList, { gap = "gap.usual" })
	c:Add(b.intro, { gap = d.first and (d.need or on) and "gap.big" or d.first and 0 or ROOM.section })
	c:Add(b.group, { gap = d.first and ROOM.part or "gap.usual" })
	c:Add(b.note, { gap = "gap.big" })
	if d.first and not on then c:Add(b.can, { gap = ROOM.section }) end
	c:Add(b.clickCount, { gap = "gap.usual" })
	c:Add(b.empty, { gap = ROOM.section })
	if not list then c:Add(b.under, { gap = 0, fill = true }) end
	c:Foot(b.main)
	b.intro:SetJustifyH(d.first and "CENTER" or "LEFT")
end

-- The portal sleeps while it is scrolled out of sight.
local function rouse(b)
	local portal = b.hero.portal
	local seen = b.column:InView(b.hero) and true or false
	if not portal or b.awake == seen then return end
	b.awake = seen
	if seen then portal:Play() else portal:Stop() end
end

-- The title ends before the window's round buttons: a size smaller where a language needs it, and on two lines before it is cut.
local function fitTitle(b, title)
	local fs, pad = b.title, T.Look("pad.page")
	local room = b.body:GetWidth() - pad - math.max(UI.HeadRoom(), UI.HeadRoom("plain")) - T.Look("gap.usual")
	fs:SetText(title)
	T.SetFont(fs, "title", "bold")
	if FlowMod.Need(fs) > room then T.SetFont(fs, "heading", "bold") end
	T.FitPart(fs, room)
end

local function paint(b, d)
	b.data = d
	fitTitle(b, d.title)
	arrange(b, d)
	b.hero:Paint(d.portal)
	local need, can = b.need, b.can
	need:SetShown(d.need ~= nil)
	Say(need.head1, d.head)
	Say(need.text, d.text)
	need.why:SetShown(d.why ~= nil)
	if d.why then need.why:Set({ icon = "click", title = d.whyHead, sub = d.why }) end
	need:Paint(d.ask)
	can:SetShown(d.can ~= nil)
	Say(can.title, d.can and d.can.head)
	Say(can.desc, d.can and d.can.text)
	can.row:SetShown(d.can ~= nil and d.can.on)
	if d.can and d.can.on then
		can.row:Set(d.can.row)
		can.toggle = can.row.controls[1].frame
	end
	Say(b.availHead, d.availHead)
	b.availList:SetShown(#d.avail > 0)
	b.availList:Set(d.avail)
	Say(b.intro, d.intro)
	b.group:SetShown(#d.rows > 0)
	b.group:Set(d.rows)
	Say(b.note, d.note)
	Say(b.clickCount, d.count)
	Say(b.empty, d.empty)
	-- (no row and no button takes a click just after another one stood there. The big button too: what it says may change)
	b.foot[1].offer = d.main
	b.still:Drawn(d.ask, d.avail, d.rows, d.main and b.foot or nil)
	b.main:Offer(d.main, b.still)
	b.column:Layout()
	rouse(b)
end

local function buildBoard(body)
	local b = { body = body, still = UI.Still(Mod), foot = { { id = "main" } } }
	-- all of it in one frame, the title too, in the window's header row
	local clip = CreateFrame("Frame", nil, body)
	clip:SetAllPoints(body)
	local pad = T.Look("pad.page")
	b.title = T.Text(clip, "title", "white", "LEFT", "bold")
	b.title:SetPoint("LEFT", clip, "TOPLEFT", pad, -28)
	local view = CreateFrame("Frame", nil, clip)
	view:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, -UI.HEAD_ROW - 2)
	view:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 0, 0)
	local c = T.Column(view, { scroll = true, foot = true, pad = "pad.page" })
	b.column, b.scroll = c, c.scroll
	b.over, b.under = CreateFrame("Frame", nil, c.body), CreateFrame("Frame", nil, c.body)
	b.hero = Hero(c.body, PORTAL)
	b.main = T.MainButton(c.foot, "")
	b.need = crewCard(c.body, b.still, function(card, col)
		card.head1 = col:Add(Words(col, "title", "white", "CENTER", "bold"))
		card.text = col:Add(Words(col, "sub", "quiet", "CENTER"), { gap = "gap.usual" })
		card.why = col:Add(T.ItemRow(col.body, { left = "icon", air = AIR }))
		card.ask = b.main
	end)
	b.can = CreateFrame("Frame", nil, c.body)
	local can = T.Column(b.can, { pad = 0 })
	b.can.title = can:Add(Words(can, "title", "white", "CENTER", "bold"))
	b.can.desc = can:Add(Words(can, "sub", "quiet", "CENTER"), { gap = "gap.usual" })
	b.can.row = can:Add(T.ItemRow(can.body, { left = "icon", right = { "switch" }, mod = b.still, air = AIR }))
	b.can.btn = b.main
	b.availHead = Words(c, "sub", "quiet", "LEFT", "bold")
	b.availList = players(c.body, b.still)
	b.avail = { head = b.availHead, group = b.availList, rows = b.availList.order }
	b.intro = Words(c, "sub", "quiet", "CENTER")
	b.group = players(c.body, b.still)
	b.rows = b.group.order
	b.note, b.clickCount = Words(c, "caption", "quiet", "CENTER"), Words(c, "caption", "quiet", "CENTER")
	b.empty = Words(c, "sub", "quiet", "CENTER")
	c.onScroll = function() rouse(b) end
	return b
end

function UB.Update()
	if board and CL() then paint(board, Mod.Data({ page = Mod.page }, board.data)) end
end

-- The tab's body (UI.AddTab's build function): the board is built the first time the tab shows (nothing at login).
function UB.Build(body)
	body:HookScript("OnShow", function()
		if not board then board = buildBoard(body) end
		board.still:Moved()
		UB.Update()
	end)
	return body
end
UB.Board = function() return board end

-- The band under the game's trade window (see "A trade with a crew member" below): UB.ShareLine() are its words.
local BAND = { w = 330, x = 12, y = 7, gap = 8 }
local shareBand
local function showShare()
	local tf = TradeFrame
	if type(tf) ~= "table" or type(tf.IsShown) ~= "function" or W.Plain(tf:IsShown()) ~= true then return end
	local line = UB.ShareLine()
	if not line then
		if shareBand then shareBand:Hide() end
		return
	end
	if not shareBand then
		local b = CreateFrame("Frame", nil, tf)
		b:SetPoint("TOP", tf, "BOTTOM", 0, -BAND.gap)
		b:SetFrameStrata("DIALOG")
		T.Surface(b, "float")
		b.text = T.Text(b, "sub", "fare", "CENTER", "medium")
		b.text:SetPoint("TOP", b, "TOP", 0, -BAND.y)
		shareBand = b
	end
	shareBand.text:SetText(line)
	shareBand:SetSize(BAND.w, T.FitPart(shareBand.text, BAND.w - 2 * BAND.x) + 2 * BAND.y)
	shareBand:Show()
end
UB.ShareBand = function() return shareBand end

-- [end]

D.ClickersCrew = onCrewPage

---------------------------------------------------------------------------
-- (2.6.0) A trade with a crew member during a shift: in the captain's window, a band under the game's trade window with
-- that member's suggested share so far (Drive.Cut, read only; redrawn when the tallies change). Only the captain: the
-- split rule is the captain's setting (a member's own window may hold another one). Only words: Wuber never puts gold in
-- a trade. Nothing shows for anyone outside the crew, with no share, in a raid, or while this player has a ride to pay
-- (the rider's pay strip hangs in the same place). Wired with the rest of the feature (the build switch turns it off).
---------------------------------------------------------------------------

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
		UI.Act(Mod, "click", { key = key, name = name })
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
	local function again() if board and board.body:IsVisible() then UB.Update() end end
	W.Listen("RESIZE", again)
	-- a clicker came or went, driving began or ended: the portal's dots and the words follow
	W.Listen("DRIVE", again)
	-- the ages on the board: drawn again every 10 s while the tab shows
	W.Every(10, again)
end
-- (at login: the tab is added once the window is built; nothing reaches another file while this one loads)
W.OnLogin(function()
	wire()
	wireStay()
end)
