-- Module: UI.Eats.Console
-- Purpose: what a Mage sees of Wuber Eats: Delivering on and off, the orders to answer (who, where from, what, the fee, Accept and Decline), an
--   order on its way with "Can't reach them" (Try again, Hand over to another Mage, Cancel), the bags, the fee, "Advertise deliveries", and
--   behind More what the Mage can make, the title and "Invite my buyers". The handover and the map stand in it (UI.Eats.Handover,
--   UI.Eats.Tracker). It is drawn on the page of Wuber Eats, or in a frame of its own (Eats.Console).
-- API: Mod.Data, Mod.Acts, Mod.Hands, Mod.Send, Mod.Say, Mod.Goods, Mod.ItemPic, Eats.Console, Eats.RefreshConsole, Eats.CONSOLE_WORDS, Eats.AdvertTarget
-- Internals: WORDS, consoles, said, reaching, answered, notice, commitFee, block, build, places, paintOrder, paint, redraw, syncSecure,
--   scrollChanged, HOLD, KEEP
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage
-- Later: UI.Eats.Card (the page it stands on), UI.Eats.Handover (Mage, PaintMage), Eats.DrawTrack, Eats.Order, Eats.Advert, Eats.Titles, Eats.Track
-- Events: listens Listen EATS, Listen SETTINGS, On GROUP_ROSTER_UPDATE, On BAG_UPDATE_DELAYED, On BAG_UPDATE_COOLDOWN, On PLAYER_CONTROL_LOST,
--   On PLAYER_CONTROL_GAINED (once needed), On PLAYER_REGEN_ENABLED; fires (none)
-- Standalone: no
-- Test: tests/v3_slots_eats/mage_test.lua
-- Also tested in: tests/v3_slots_eats/data_test.lua, tests/eats/mage_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- Its two slots (UI.Slot): "eats" on "Advertise deliveries" and "eatsTarget" on "Target <buyer>", both pinned at the page's foot. Their clicks
-- are UI/Secure.lua's; no other code clicks for them.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Console", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Mage" })
if not Eats.ENABLED then return end
local T, UI = W.Theme, W.UI

local WORDS = W.LWords(function() return {
	signup = W.L["Start delivering"],
	on = W.L["Delivering: on"],
	off = W.L["Delivering: off"],
	water = W.L["Water ready"],
	food = W.L["Food ready"],
	fee = W.L["Fee per order"],
	feeCap = W.L["Up to 6 stacks (one trade)"],
	combat = W.L["After combat"],
	changed = W.L["That has just changed. Look again."],
	unavailable = W.L["Wuber Eats is unavailable on this client"],
	off2 = W.L["Wuber Eats is off (Settings)"],
	advert = W.L["Advertise deliveries"],
	fight = W.L["In combat"],
	noChannel = W.L["No channel"],
	canMake = W.L["You can make"],
	inBags = W.L["In your bags"],
	more = W.L["More"],
	paused = W.L["Delivering is paused while you are Away."],
	inside = W.L["Paused: in an instance"],
	noSpell = W.L["Learn Conjure Water or Conjure Food to deliver."],
	invite = W.L["Invite my buyers so we can find each other"],
	mage = W.L["Deliver as a Mage"], -- (the tip of the Delivering button)
	accept = W.L["Accept"],
	decline = W.L["Decline"],
	cantReach = W.L["Can't reach them"],
	innMageAt = W.L["Buyer is at an Inn."],
	innMageNot = W.L["Buyer is not at an Inn."],
	innMageScroll = W.L["Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast."],
	askInn = W.L["Ask to meet at an Inn"],
	askInnWhisper = W.L["To get your order faster, wait at an Inn or in a city and I'll come to you."], -- (put into the Mage's chat box, never sent)
	taken = W.L["The buyer cancelled the order"],
} end)
Eats.CONSOLE_WORDS = WORDS

local consoles = {} -- every one that was made, redrawn on EATS and SETTINGS
local said = nil -- { words, why }: the line beside the buttons after a click that did nothing
local reaching = {} -- [order] = true: "Can't reach them" was pressed, its three choices are open
local answered = {} -- [order] = true: the Mage's own click ended or answered it
local notice, noticeN = nil, 0 -- "The buyer cancelled the order", for a while

local function clock() return W.Num(GetTime and GetTime()) or 0 end

---------------------------------------------------------------------------
-- One answer at a time, on all three screens of an order. A click that sent something is followed by half a second in which no other
-- click sends: the second half of a double click never presses what the redraw put under the finger. And a button that says another price or
-- other goods than a moment ago, or that has only just come by itself, takes no click before it can be read.
---------------------------------------------------------------------------
local HOLD = 0.5 -- s
local Hands = { at = -HOLD, seen = {} }
Mod.Hands = Hands
function Hands.Free() return clock() - Hands.at >= HOLD - 0.001 end
function Hands.Used() Hands.at = clock() end
-- at each redraw: what the button called name says (one text; nil: it is not there). mine: the player's own click changed it
function Hands.Shown(name, says, mine)
	local s = Hands.seen[name]
	if says == nil then Hands.seen[name] = nil return end
	if not s then
		s = {}
		Hands.seen[name] = s
	elseif s.says == says then return end
	s.says, s.at = says, mine and -HOLD or clock()
end
function Hands.Read(name)
	local s = name and Hands.seen[name]
	return not s or clock() - s.at >= HOLD - 0.001
end

local function refresh()
	Eats.RefreshConsole()
	if type(Eats.RefreshCard) == "function" then Eats.RefreshCard() end
end

-- (E5) the plan of the advert, and what the Mage carries: they only look, whatever tools/marks.lua makes of their names
local function advertPlan() return Eats.AdvertPlan() end
local function invitesOn()
	if type(Eats.InviteOn) ~= "function" then return nil end
	return Eats.InviteOn()
end
-- (parts of other files, for the drawing: they are loaded after this one, or run under Eats.Safe)
local function brandRow(parent) return type(Eats.Brand) == "function" and Eats.Brand(parent, 18) or CreateFrame("Frame", nil, parent) end
local function feeText() return W.MoneyShown(Eats.Fee()) end
local function titleTip() return Eats.TitleTip() end
local function again() Eats.Safe("orders-places", Eats.RefreshConsole) end
local function drawTrack(holder, inner) if type(Eats.DrawTrack) == "function" then Eats.DrawTrack(holder, inner) end end

-- [data]
-- All that the Mage's side shows. arg: { con (which console a click belongs to), more (More is open), reach ({ [order] = true }: its three
-- choices are open), notice (the line about an order that was taken back) }.
--   on                    false: Wuber Eats is off here, status says why and nothing else is there
--   status                a quiet line on top: paused, nobody hears the Mage on the channel, no spell
--   start, deliver, moreBtn, invite     buttons, as offers (start: the main one while Delivering is off, in the place of the advert)
--   orders                { id, waiting, who, what, fee, state, inn, scroll, and the offers accept, decline, askInn, reach, again, handOver, stop }:
--                         those that wait for an answer first, the older over the newer
--   going                 an order waits or is on its way: the rest folds behind More
--   bags                  { label, line }; hand: { { kind, line, ready }, ... } when the game names no conjured item; fee: its label
--   advert                { label, on, why, minutes, off (the words for it, where the label does not say it) }: the slot "eats"
--   make                  { label, water, food }; cap, title: lines behind More
local FIELDS = { "on", "status", "start", "deliver", "moreBtn", "invite", "orders", "going", "bags", "hand", "fee", "advert", "make", "cap", "title", "notice" }
local NOBODY = {}

-- the words of one kind in the bags: the item's name (the game's, or "Conjured water") and how many, or "Ready now"
local function stockLine(s, kind)
	local id = Eats.ITEMS[kind][1]
	for _, r in ipairs(s.rows) do if r.kind == kind then id = r.id end end
	local amount, name = Eats.StockText(kind), Eats.ItemName(id) or ""
	return amount == "" and name or name .. "  " .. amount
end

local function bagsLine(s)
	local parts = {}
	for _, kind in ipairs({ "water", "food" }) do -- (the strongest first)
		for i = #s.rows, 1, -1 do
			local r = s.rows[i]
			if r.kind == kind then parts[#parts + 1] = (Eats.ItemName(r.id) or "") .. "  " .. tostring(r.count) end
		end
	end
	if #parts == 0 then parts = { stockLine(s, "water"), stockLine(s, "food") } end
	return table.concat(parts, "\n") -- (one under the other: no name breaks in its middle)
end

local function orderItem(o, open)
	local it = { id = o.id, waiting = o.state == "waiting" }
	it.who, it.what, it.fee, it.state = Eats.OfferText(o)
	if it.waiting then
		it.accept = { label = WORDS.accept, act = "accept", arg = o.id }
		it.decline = { label = WORDS.decline, act = "decline", arg = o.id }
	elseif o.state == "accepted" then
		local ready = Eats.HasScrollReady() == true
		if o.buyerResting == true then
			it.inn = WORDS.innMageAt
			if ready and Eats.BuyerInGroup(o) then it.scroll = WORDS.innMageScroll end
		elseif o.buyerResting == false then
			it.inn = WORDS.innMageNot
		end
		if open then
			local words = Eats.ORDER_WORDS
			it.again = { label = words.tryAgain, act = "again", arg = o.id }
			it.handOver = { label = words.handOver, act = "handOver", arg = o.id }
			it.stop = { label = words.cancel, act = "stop", arg = o.id }
		else
			if ready and o.buyerResting ~= true then it.askInn = { label = WORDS.askInn, act = "askInn", arg = o.id } end
			it.reach = { label = WORDS.cantReach, act = "reach", arg = o.id }
		end
	end
	return it
end

local function advertData()
	local plan, why, wait = advertPlan()
	local minutes = why == "wait" and math.max(1, math.ceil((tonumber(wait) or 60) / 60)) or nil
	local label = minutes and W.Lf("Advert %dm", minutes) or why == "combat" and WORDS.fight or why == "channel" and WORDS.noChannel or WORDS.advert
	local off = why == "paused" and (Eats.PauseReason() == "instance" and WORDS.inside or WORDS.paused) or why == "spell" and WORDS.noSpell
		or minutes and label or nil
	return { label = label, on = plan ~= nil, why = plan == nil and why or nil, minutes = minutes, off = off, left = minutes and tonumber(wait) or nil }
end

local function makeData()
	if not Eats.RANKS then return nil end
	local water, food = tonumber((Eats.CanMake("water"))) or 0, tonumber((Eats.CanMake("food"))) or 0
	if water < 1 and food < 1 then return nil end
	return { label = WORDS.canMake,
		water = water >= 1 and W.Lf("Water: up to %s", Eats.ItemName(Eats.ITEMS.water[water]) or "") or nil,
		food = food >= 1 and W.Lf("Food: up to %s", Eats.ItemName(Eats.ITEMS.food[food]) or "") or nil }
end

-- the goods of an order, one by one: { { text = "Conjured Crystal Water x 2", icon }, ... }
function Mod.Goods(rows)
	local out = {}
	for i, r in ipairs(rows or NOBODY) do out[i] = { id = i, text = Eats.RowsText({ r }), icon = Eats.ItemIcon(r.item) } end
	return out
end

function Mod.Data(arg, out)
	arg, out = arg or NOBODY, out or {}
	for _, k in ipairs(FIELDS) do out[k] = nil end
	out.on, out.orders = Eats.IsOn() == true, {}
	if not out.on then
		local state, why = Eats.State()
		out.status = state == "off" and WORDS.off2 or why == "error" and Eats.CARD_WORDS and Eats.CARD_WORDS.broken or WORDS.unavailable
		return out
	end
	local signed, delivering, can = Eats.SignedUp(), Eats.Delivering(), Eats.CanDeliver()
	local pause = delivering and Eats.PauseReason() or nil
	out.status = pause == "instance" and WORDS.inside or pause and WORDS.paused
		or delivering and Eats.Unheard() or not delivering and not can and WORDS.noSpell or nil
	if not signed then
		out.start = { label = WORDS.signup, act = "start", off = not can and WORDS.noSpell or nil }
		return out
	end
	out.deliver = { label = delivering and WORDS.on or WORDS.off, act = "deliver", arg = not delivering, tipTitle = WORDS.mage,
		style = delivering and "violet" or "dark", off = not delivering and not can and WORDS.noSpell or nil }
	if not delivering then out.start = { label = WORDS.signup, act = "deliver", arg = true, off = not can and WORDS.noSpell or nil } end
	-- a buyer who waits for an answer always stands over the ones who have it
	local offers, reach = Eats.Offers(), arg.reach or NOBODY
	for _, first in ipairs({ true, false }) do
		for _, o in ipairs(offers) do
			if (o.state == "waiting") == first then out.orders[#out.orders + 1] = orderItem(o, reach[o.id] == true) end
			out.going = out.going or o.state == "waiting" or o.state == "accepted" or nil
		end
	end
	out.notice = #offers == 0 and arg.notice or nil
	out.moreBtn = { label = WORDS.more, act = "more", arg = arg.con or 1 }
	if arg.more or not out.going then
		local s = Eats.Stock()
		if s.byHand then
			out.hand = {}
			for i, kind in ipairs({ "water", "food" }) do
				local ready = Eats.Ready(kind) == true
				out.hand[i] = { kind = kind, line = stockLine(s, kind),
					ready = { label = WORDS[kind], act = "ready", arg = { kind = kind, on = not ready }, style = ready and "violet" or "dark" } }
			end
		else
			out.bags = { label = WORDS.inBags, line = bagsLine(s) }
		end
		out.fee = WORDS.fee
		out.advert = delivering and advertData() or nil
	end
	if arg.more then
		out.make, out.cap = makeData(), WORDS.feeCap
		local invites = invitesOn()
		if invites ~= nil then out.invite = { label = WORDS.invite, act = "invites", arg = not invites, style = invites and "violet" or "dark" } end
		out.title = type(Eats.TitleName) == "function" and Eats.TitleName(Eats.TitleRank()) or nil
	end
	return out
end
-- [acts]
-- What stands beside the buttons after a click that did nothing. why "combat": until the fight is over; else until the next click.
function Mod.Say(words, why)
	said = words and { words = words, why = why } or nil
end

-- Mod.Send(tag, say, fn[, quiet]) -> an act: refused in a fight, and right after another one; fn(arg) -> false, why when nothing was done. say(why):
-- the words for a refusal, put where that screen has its line. quiet: it sends nothing and is always done.
function Mod.Send(tag, say, fn, quiet)
	return function(arg)
		if W.InCombat() then
			say("combat", arg)
			refresh()
			return false, "combat"
		end
		if not quiet and not Hands.Free() then return false, "twice" end
		say(nil, arg)
		local ran, done, why, more = Eats.Safe(tag, fn, arg)
		if not ran then done, why = false, "error" end
		if done == false then say(why, arg, more) elseif not quiet then Hands.Used() end
		refresh()
		return done ~= false, why
	end
end

local function say(why)
	Mod.Say(why == "combat" and WORDS.combat or why == "changed" and WORDS.changed or nil, why)
end
-- an answer to one order, by its name: gone means that this one is no more, and nobody else is answered for it
local function answer(tag, state, fn)
	return Mod.Send(tag, say, function(id)
		local o = Eats.Order(id)
		if not (o and o.role == "mage" and o.state == state) then return false, "gone" end
		answered[id] = true
		Hands.Used() -- (also when the answer became a no: out of stock)
		if fn(o) == false then return false, "refused" end
	end)
end

-- the words are put into the Mage's own chat box; the Mage sends them, or not
local function openChat(name)
	local text = "/w " .. W.Tell(name) .. " " .. WORDS.askInnWhisper
	local cfu = W.Plain(rawget(_G, "ChatFrameUtil"))
	local open = (type(cfu) == "table" and W.Plain(cfu.OpenChat)) or W.Plain(rawget(_G, "ChatFrame_OpenChat"))
	if type(open) == "function" and pcall(open, text, rawget(_G, "DEFAULT_CHAT_FRAME")) then return end
	W.Print(text)
end

Mod.Acts = {
	-- a Mage opens for orders for the first time
	start = Mod.Send("console signup", say, function()
		if not Eats.CanDeliver() then return false, "spell" end
		if not Eats.SignUp() then return false, "signup" end
		return Eats.SetDelivering(true)
	end),
	deliver = Mod.Send("console deliver", say, function(on)
		if on and not Eats.CanDeliver() then return false, "spell" end
		return Eats.SetDelivering(on == true)
	end),
	ready = Mod.Send("console ready", say, function(arg) Eats.SetReady(arg.kind, arg.on == true) end, true),
	invites = Mod.Send("console invite", say, function(on) Eats.SetInviteOn(on == true) end, true),
	more = Mod.Send("console more", say, function(n)
		local con = consoles[n]
		if con then con.moreOpen = not con.moreOpen end
	end, true),
	accept = answer("offer-accept", "waiting", function(o) return Eats.AcceptOrder(o.id) end),
	decline = answer("offer-decline", "waiting", function(o) return Eats.DeclineOrder(o.id) end),
	askInn = Mod.Send("offer-inn", say, function(id)
		local o = Eats.Order(id)
		if not (o and o.state == "accepted") then return false, "gone" end
		if type(o.buyerName) == "string" and o.buyerName ~= "" then openChat(o.buyerName) end
	end, true),
	-- "Can't reach them": its three choices, and back again
	reach = Mod.Send("offer-reach", say, function(id) reaching[id] = true end),
	again = Mod.Send("offer-again", say, function(id) reaching[id] = nil end),
	handOver = answer("offer-hand", "accepted", function(o) return Eats.CancelOrder(o.id, "h") end),
	stop = answer("offer-stop", "accepted", function(o) return Eats.CancelOrder(o.id, "c") end),
}

local function setFee(text)
	if W.InCombat() then
		say("combat")
	else
		say(nil)
		local copper = W.ParseMoney(text)
		if copper then Eats.SetFee(copper) end
	end
	refresh()
end
local function commitFee(text) Eats.Safe("fee", setFee, text) end
-- [draw]
local KEEP = 2 -- s: an order that went by itself keeps its place this long, so nobody else's Accept comes under the finger
local ROW = 36 -- how high a button in the page is

-- a group of lines: a card of its own on the page, plain in a console that is a card itself
local function group(con, parent)
	local f
	if con.page then f = T.Card(parent, con.inner, 60, { kind = "raised" }) else f = CreateFrame("Frame", nil, parent) f:SetSize(con.inner, 1) end
	f.lines = T.Column(f, { pad = con.page and "pad.card" or 0, gap = "gap.usual" })
	return f, f.lines
end
Mod.Group = group

local function words(c, size, colour, weight, opts) return c:Add(T.Text(c.body, size, colour, "LEFT", weight or "regular"), opts) end
-- (the words of a page's main button are bold, as they are on every other page: T.MainButton)
local function button(c, style, h, add)
	local b = T.Pill(c.body, " ", style or "dark", 100, h or ROW)
	if style == "primary" and h == T.Look("main.h") then T.SetFont(b.label, "body", "bold") end
	b:Hide()
	return add == false and b or c:Add(b)
end
Mod.Words, Mod.Button = words, button

-- an item's own picture from the game, for the left end of a row (its Set(icon); nil: it takes no room)
function Mod.ItemPic(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints(f)
	f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- (without the grey rim of the game's own pictures)
	function f.Set(self, icon)
		if icon then self.tex:SetTexture(icon) end
		self:SetShown(icon ~= nil)
	end
	return f
end

-- the place of one order in the list, and the empty place it leaves for a moment
local function block(con, list)
	local f = {}
	local c
	f.frame, c = group(con, list.body)
	list:Add(f.frame)
	f.who = words(c, "body", "white", "bold")
	f.what = words(c, "sub", "white", nil, { gap = "gap.small" })
	f.fee = words(c, "sub", "fare", "medium", { gap = "gap.small" })
	f.state = words(c, "sub", "quiet", nil, { gap = "gap.small" })
	f.innState = words(c, "sub", "quiet", nil, { gap = "gap.small" })
	f.innScroll = words(c, "sub", "white", nil, { gap = "gap.small" })
	f.accept, f.decline = button(c, "primary", ROW, false), button(c, "dark", ROW, false)
	c:Grid({ f.accept, f.decline }, { cols = 2 })
	f.askInn, f.reach = button(c), button(c)
	f.again, f.hand, f.stop = button(c), button(c), button(c)
	f.hole = list:Add(CreateFrame("Frame", nil, list.body))
	f.hole.who = T.Text(f.hole, "body", "quiet", "LEFT", "bold")
	f.hole.who:SetPoint("TOPLEFT", f.hole, "TOPLEFT", T.Look("pad.card"), -T.Look("pad.card"))
	f.hole.who:SetPoint("TOPRIGHT", f.hole, "TOPRIGHT", -T.Look("pad.card"), -T.Look("pad.card"))
	f.hole:Hide()
	return f
end

local function build(holder, width, page)
	local con = page and CreateFrame("Frame", nil, holder) or T.Card(holder, width, 60, { colour = "card" })
	con.page, con.width, con.data, con.asks = page, width, {}, { reach = reaching }
	con.inner = width - (page and 0 or 2 * T.Look("pad.card"))
	local c = T.Column(con, { pad = page and 0 or "pad.card", gap = "gap.usual" })
	con.column = c
	if page then -- (its holder is a part of the page's column, as tall as the console)
		con:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		con:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
		function holder.Fit(_, w)
			local tall = math.max(1, con:Fit(w))
			holder:SetHeight(tall)
			return tall
		end
	end
	con.status = words(c, "sub", "quiet")
	con.brand = brandRow(c.body)
	con.deliver = T.Pill(c.body, WORDS.off, "dark", 120, 28)
	c:Row({ con.brand, con.deliver }, { fill = con.brand })
	con.signup = button(c, "primary")
	-- the orders, the handover and the map
	con.offer = c:Add(CreateFrame("Frame", nil, c.body))
	con.offer:SetSize(con.inner, 1)
	con.offer.list = T.Column(con.offer, { pad = 0, gap = "gap.big" })
	con.offer.wuberOffers = {}
	con.offer.wuberNoteLine = words(con.offer.list, "sub", "quiet")
	con.handover = W.Mod("UI.Eats.Handover").Mage(con, c)
	con.track = c:Add(CreateFrame("Frame", nil, c.body))
	con.track:SetSize(con.inner, 1)
	con.track:Hide()
	-- the bags and the fee
	local g
	con.stock, g = group(con, c.body)
	c:Add(con.stock)
	con.bagsLabel = words(g, "caption", "quiet", "medium")
	con.stockLine = words(g, "body", "white", nil, { gap = "gap.small" })
	con.waterLine, con.waterReady = words(g, "body", "white"), button(g)
	con.foodLine, con.foodReady = words(g, "body", "white"), button(g)
	con.feeLabel = T.Text(g.body, "sub", "quiet", "LEFT", "medium")
	con.fee = T.Field(g.body, 150, 32, { max = 16, get = feeText,
		onCommit = commitFee })
	con.feeRow = g:Row({ con.feeLabel, con.fee }, { fill = con.feeLabel })
	-- behind More
	con.more = T.Pill(c.body, WORDS.more, "dark", 72, 24)
	c:Row({ con.more })
	con.canMakeLabel = words(c, "caption", "quiet", "medium")
	con.canWater = words(c, "sub", "white", nil, { gap = "gap.small" })
	con.canFood = words(c, "sub", "white", nil, { gap = "gap.small" })
	con.feeCap = words(c, "caption", "quiet")
	con.invite = button(c)
	con.title = c:Add(CreateFrame("Frame", nil, c.body))
	con.title:SetSize(con.inner, 1)
	con.title.line = words(T.Column(con.title, { pad = 0 }), "sub", "glow", "medium")
	T.Tip(con.title, function() return con.data.title end, titleTip, "ANCHOR_RIGHT")
	-- the foot: why a click did nothing, and the two buttons whose click is the game's own (UI.Slot). Never in a list
	con.note = T.Text(c.body, "sub", "warn", "LEFT", "medium")
	con.advert = button(c, "primary", T.Look("main.h"), false)
	con.advert:SetLabel(WORDS.advert)
	con.advert.pill = con.advert -- (its older name)
	con.low = { con.note, con.advert, con.handover.wuberHandover.target }
	for _, part in ipairs(con.low) do
		part:Hide()
		if not page then c:Add(part) end
	end
	con:Hide()
	return con
end

-- The orders on screen, by name, in their places. The data's order is the right one, and it is taken as soon as nobody can be about to click:
-- while the pointer is on the list, and for KEEP seconds after an order went by itself, each keeps its place and the one that went leaves an
-- empty one.
local function places(con, orders)
	local here, old, out, known = {}, con.places or {}, {}, {}
	for _, it in ipairs(orders) do here[it.id] = it end
	con.wentAt = con.wentAt or {}
	local still = con.offer:IsVisible() and con.offer:IsMouseOver()
	for _, id in ipairs(old) do
		if here[id] then con.wentAt[id] = nil
		elseif answered[id] then con.wentAt[id] = nil
		else
			con.wentAt[id] = con.wentAt[id] or clock()
			still = still or clock() - con.wentAt[id] < KEEP
		end
	end
	if still and con.offer:IsVisible() then
		for _, id in ipairs(old) do
			if here[id] or not answered[id] then out[#out + 1], known[id] = id, true end
		end
	else
		con.wentAt = {}
	end
	for _, it in ipairs(orders) do if not known[it.id] then out[#out + 1] = it.id end end
	con.places = out
	local holes = false
	for _, id in ipairs(out) do holes = holes or not here[id] end
	if holes and not con.waiting then -- (asked again until the place can go)
		con.waiting = true
		W.After(HOLD, function()
			con.waiting = nil
			again()
		end)
	end
	return out, here
end

local LINES = { who = "who", what = "what", fee = "fee", state = "state", innState = "inn", innScroll = "scroll" }
local OFFERS = { accept = "accept", decline = "decline", askInn = "askInn", reach = "reach", again = "again", hand = "handOver", stop = "stop" }
local function setWords(fs, text)
	fs:SetText(text or "")
	fs:SetShown(text ~= nil and text ~= "")
end
Mod.SetWords = setWords
local function paintOrder(f, it)
	f.order = it
	if it then
		for part, field in pairs(LINES) do setWords(f[part], it[field]) end
		for part, field in pairs(OFFERS) do f[part]:Offer(it[field], Mod) end
		f.hole.who:SetText(it.who)
	end
	f.frame:SetShown(it ~= nil)
	f.hole:SetShown(false)
end

local function paint(con, d)
	local aimed = con.handover.wuberHandover.target:IsVisible() == true
	setWords(con.status, d.status)
	con.brand:SetShown(d.on and not con.page)
	con.deliver:Offer(d.deliver, Mod)
	con.signup:Offer(d.start, Mod)
	-- the orders
	local list = con.offer.wuberOffers
	local order, here = places(con, d.orders)
	for i, id in ipairs(order) do
		local f = list[i] or block(con, con.offer.list)
		list[i] = f
		if here[id] then paintOrder(f, here[id])
		else -- (as tall as it was, with the name alone)
			local tall = f.frame:IsShown() and f.frame:GetHeight() or f.hole:GetHeight()
			paintOrder(f, nil)
			f.hole:SetHeight(tall)
			f.hole:Show()
		end
	end
	for i = #order + 1, #list do paintOrder(list[i], nil) end
	setWords(con.offer.wuberNoteLine, d.notice)
	con.offer:SetShown(#order > 0 or d.notice ~= nil)
	W.Mod("UI.Eats.Handover").PaintMage(con)
	drawTrack(con.track, con.inner)
	-- the bags and the fee
	local bags, hand = d.bags, d.hand or {}
	con.stock:SetShown(d.fee ~= nil)
	setWords(con.bagsLabel, bags and bags.label)
	setWords(con.stockLine, bags and bags.line)
	for i, kind in ipairs({ "water", "food" }) do
		setWords(con[kind .. "Line"], hand[i] and hand[i].line)
		con[kind .. "Ready"]:Offer(hand[i] and hand[i].ready, Mod)
	end
	setWords(con.feeLabel, d.fee)
	con.fee:SetShown(d.fee ~= nil)
	if d.fee and type(con.fee.Sync) == "function" then con.fee:Sync() end
	-- More
	con.more:Offer(d.moreBtn, Mod)
	local make = d.make or {}
	setWords(con.canMakeLabel, make.label)
	setWords(con.canWater, make.water)
	setWords(con.canFood, make.food)
	setWords(con.feeCap, d.cap)
	con.invite:Offer(d.invite, Mod)
	setWords(con.title.line, d.title)
	con.title:SetShown(d.title ~= nil)
	-- the foot
	setWords(con.note, con.said)
	local ad = d.advert
	con.advert:Offer(ad and { label = ad.label, style = ad.on and "primary" or "dark", off = ad.off }, Mod)
	-- (it comes where "Target <buyer>" stood when that order goes by itself: a click that was on its way there posts nothing)
	local name = "advert" .. con.nth
	Hands.Shown(name, ad and "advert" or nil, not aimed)
	local read = Hands.Read(name)
	if not read then W.After(HOLD, again) end
	UI.Slot("eats", con.advert, ad and ad.on and read and {} or nil, ad and read and ad.label or "off")
	con:Show()
	if con.page then return con.page:Layout() end
	con:Fit(con.width)
end
-- [end]

local wireLanding -- (below)
local function draw(con)
	if #Eats.Offers() > 0 then
		local onTaxi = W.Plain(rawget(_G, "UnitOnTaxi"))
		local ok, flying = pcall(onTaxi or type, "player")
		if ok and W.Plain(flying) == true then wireLanding() end
	end
	con.asks.con, con.asks.more, con.asks.notice = con.nth, con.moreOpen, notice
	con.said, con.combat = said and said.words or nil, said and said.why == "combat" or nil
	con.data = Mod.Data(con.asks, con.data)
	paint(con, con.data)
	-- (the wait of the advert: its minutes, and that it is over, show by themselves)
	local left = con.data.advert and con.data.advert.left
	if left and not con.waits then
		con.waits = true
		W.After(math.min(left, 60) + 0.1, function() con.waits = nil again() end)
	end
end
local function redraw(con)
	if con.page and not con:IsVisible() and not con.wanted then return end -- (its page is shut: it is drawn when it opens)
	if Eats.broken then W.Safe("eats console", draw, con) else Eats.Safe("console", draw, con) end
end

-- the invisible buttons follow the drawn ones (UI.SyncSecure does nothing in a fight)
local function syncSecure()
	if type(UI) == "table" and type(UI.SyncSecure) == "function" then pcall(UI.SyncSecure) end
end

-- Eats.Console(holder, width[, page]) -> the console in that holder (made once), drawn for the state now; the caller places it. page: the column
-- of the page it stands on; its foot then holds con.low.
function Eats.Console(holder, width, page)
	if type(holder) ~= "table" then return nil end
	local con = holder.wuberEatsConsole
	if not con then
		con = build(holder, tonumber(width) or 340, page)
		con.nth = #consoles + 1
		consoles[con.nth], holder.wuberEatsConsole = con, con
	end
	con.wanted = true
	redraw(con)
	con.wanted = nil
	syncSecure()
	return con
end

function Eats.RefreshConsole()
	for _, con in ipairs(consoles) do redraw(con) end
	syncSecure()
end

-- Eats.AdvertTarget() -> the "Advertise deliveries" button a click may post from now (on screen, a plan ready), else nil
function Eats.AdvertTarget()
	if W.InCombat() or not Eats.AdvertPlan() then return nil end
	for _, con in ipairs(consoles) do if con.advert:IsVisible() then return con.advert end end
	return nil
end

-- a buyer who takes the order back: said for a while, until the next order
W.Listen("EATS", function(ev, id, why)
	if ev == "ended" then
		reaching[id] = nil
		notice = nil
		local o = why == "bcancel" and Eats.Order(id) or nil
		if o and o.role == "mage" then
			notice, noticeN = WORDS.taken, noticeN + 1
			local n = noticeN
			W.After(15, function()
				if noticeN ~= n then return end
				notice = nil
				if Eats.IsOn() then Eats.Safe("cancel-fade", Eats.RefreshConsole) end
			end)
		end
	elseif ev == "offer" or ev == "accepted" or ev == "off" or ev == "clear" or ev == "delivering" and not Eats.Delivering() then
		notice = nil
	end
	Eats.RefreshConsole()
end)
W.Listen("SETTINGS", function() Eats.RefreshConsole() end)

local function orders() return Eats.IsOn() and consoles[1] ~= nil and #Eats.Offers() > 0 end
W.On("GROUP_ROSTER_UPDATE", function()
	if orders() then Eats.Safe("offers-roster", Eats.RefreshConsole) end
end)
-- BAG_UPDATE_COOLDOWN comes with every global cooldown: drawn again only when the scroll's being ready really changed
local lastReady
local function scrollChanged()
	if not orders() then return end
	local ready = Eats.HasScrollReady() == true
	if ready == lastReady then return end
	lastReady = ready
	Eats.Safe("offers-scroll", Eats.RefreshConsole)
end
W.On("BAG_UPDATE_DELAYED", scrollChanged)
W.On("BAG_UPDATE_COOLDOWN", scrollChanged)
local landing = false -- (the end of a flight is listened for from the first flight on)
wireLanding = function()
	if landing then return end
	landing = true
	W.On("PLAYER_CONTROL_GAINED", scrollChanged)
end
W.On("PLAYER_CONTROL_LOST", function()
	wireLanding()
	scrollChanged()
end)
W.On("PLAYER_REGEN_ENABLED", function()
	if not (said and said.why == "combat") then return end
	said = nil
	Eats.RefreshConsole()
end)
