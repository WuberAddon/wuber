-- Module: UI.Eats.Handover
-- Purpose: the handover of an order, on both sides. The Mage reads whose portrait to right-click, invites and targets the buyer, sees a tick for
--   each row that is in the open trade, and what to do when the game refused the trade. The buyer reads what to type, presses "I got it" when no
--   trade was seen, and may order the same again (3.0.0: no stars are asked for). Wuber puts the ordered goods into the Mage's side of the trade
--   (Eats.Handover), never gold, and opens a trade only inside the Mage's own click, where the game allows it at all (Eats.TradeOpenable).
--   Also the one line that says how a live order stands: on Ride home, and on the pages of a ride (the block "eatslive").
-- API: Mod.Data, Mod.Acts, Mod.Live, Mod.Mage, Mod.PaintMage, Mod.Buyer, Mod.PaintBuyer, Eats.HANDOVER_WORDS, Eats.TargetPill,
--   Eats.TargetMacro, Eats.TargetClicked; the block "eatslive" of the pages "ride" and "finding"
-- Internals: WORDS, READY, WAIT, mages, mageOrder, plainCall, keyOf, targetIsBuyer, inRange, near, sayMage, sayBuyer, DEAL, dealPicture, paintDeal, LATER, placed
-- Uses: Eats.Core, Eats.Switch, Eats.Net, Eats.Order, Eats.Handover, UI.Eats.Console
-- Later: UI.Eats.Shop (the act of "Order again", the note of its page), UI.Eats.Card (the page), UI.Secure (WuberEatsTargetButton)
-- Events: listens PLAYER_TARGET_CHANGED, Listen EATS; fires (none)
-- Standalone: no
-- Test: tests/v3_slots_eats/trade_test.lua
-- Also tested in: tests/v3_slots_eats/target_test.lua, tests/v3_slots_eats/live_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Handover", { "Eats.Core", "Eats.Switch", "Eats.Net", "Eats.Order", "Eats.Handover", "UI.Eats.Console" })
if not Eats.ENABLED then return end
local T, UI = W.Theme, W.UI
local Con = W.Mod("UI.Eats.Console")
local Hands = Con.Hands

local WORDS = W.LWords(function() return {
	open = W.L["Open trade"],
	fill = W.L["Fill the trade"],
	close = W.L["Get close first"],
	refused = W.L["The game refused the trade"],
	got = W.L["I got it"],
	again = W.L["Order again"],
	combat = W.L["After combat"],
	once = W.L["One moment - click again"],
	gone = W.L["That Mage isn't delivering any more"],
	you = W.L["You"],
} end)
Eats.HANDOVER_WORDS = WORDS
local mages = {} -- every Mage's side that was made: its Target button is the slot "eatsTarget"
local MOST = tonumber(Eats.EATS.MAX_STACKS) or 6
local LATER = 120 -- s after the yes from which "I got it" is there although nobody knows where the Mage is

-- the Mage's accepted order the handover is about (the open trade's, else the targeted buyer's, else the oldest), else nil
local function mageOrder()
	return type(Eats.ActiveOrder) == "function" and Eats.ActiveOrder() or nil
end

local function plainCall(name, ...)
	local f = W.Plain(rawget(_G, name))
	if type(f) ~= "function" then return nil end
	local ok, a, b = pcall(f, ...)
	if not ok then return nil end
	return W.Plain(a), W.Plain(b)
end
-- the player the game calls unit, as a key ("NPC": the other side of an open trade)
local function keyOf(unit)
	local name = W.UnitName(unit)
	return name and W.Key(name) or nil
end
local function targetIsBuyer(o) return keyOf("target") == o.buyer end
-- in trade range, plainly (an error, nil or a secret value is "not known")
local function inRange() return plainCall("CheckInteractDistance", "target", 2) == true end
-- the Mage stands before the buyer: near enough for the game's own places, or the trade with them is open
local function near(o)
	local yards = Eats.Distance(o.id)
	return yards ~= nil and yards <= Eats.TUNE.nearYards or keyOf("NPC") == o.mage
end
-- Wuber knows where the Mage is, and where the player is: not without a position of hers, nor with an old one
local function placed(o)
	local t = Eats.TrackOf(o.id)
	local p = t and t.peer
	return p ~= nil and p.map ~= nil and p.age <= Eats.EATS.PIN_HIDE and Eats.TrackLine(o.id) == nil
end
-- (these only look, whatever tools/marks.lua makes of their names)
local function inviteMay(id)
	local why = Eats.InviteBlock(id)
	return why == nil or why == "combat"
end
local function openable() return Eats.TradeOpenable() end
local function refusedBy(id) return Eats.Refused(id) end
local function canFill(id) return Eats.CanFill(id) end

-- [data]
-- arg: { role = "mage" or "buyer", card (which page a click belongs to), near (the order whose Mage was seen near), ride (a ride is on) }
-- The Mage: id nil: nothing on its way.
--   how                 whose portrait to right-click
--   invite              an offer, while the buyer is not in the group
--   target              { label, key, name }: the slot "eatsTarget", while the target is somebody else
--   rows                { text, ready } for each row, while the trade is open
--   fill                an offer, while the open trade lacks something the bags hold (Wuber puts it in by itself first)
--   open, close         an offer where the game lets Wuber open the trade, and what is missing for it
--   refused             { line, again, stop }
--   others              the same line for each other buyer on the way
-- The buyer: id nil: no order.
--   pay, warning        what to type, and what is wrong in the open trade
--   deal                the picture of the trade: { me, price } at the left, where the gold is typed, { mage, goods } at the right
--   near                the Mage is here
--   wait, got           "I got it" is not there yet (its room is), or is
--   again               a delivery this client saw: an offer, the same goods from the same Mage, at the fee it says (arg.of, arg.paid: the order it repeats and its fee)
local MAGE = { "id", "how", "invite", "target", "rows", "fill", "open", "close", "refused", "others" }
local BUYER = { "id", "pay", "deal", "warning", "near", "wait", "got", "again" }
local NOBODY = {}

local function mageData(out)
	local o = Eats.IsOn() and mageOrder() or nil
	if not o then return out end
	out.id, out.how = o.id, Eats.ByHandText(o)
	local name = type(o.buyerName) == "string" and o.buyerName ~= "" and o.buyerName or nil
	local who, there = W.ShowName(tostring(name or "?"), "rider", "as"), targetIsBuyer(o)
	if inviteMay(o.id) then out.invite = { label = W.Lf("Invite %s", who), act = "invite", arg = o.id } end
	if name and not there then out.target = { label = W.Lf("Target %s", who), key = o.buyer, name = name } end
	local ticks = Eats.TradeTicks(o.id)
	if ticks then
		out.rows = {}
		for i, r in ipairs(o.rows) do out.rows[i] = { id = i, text = Eats.RowsText({ r }), ready = ticks[i] == true } end
		if canFill(o.id) then out.fill = { label = WORDS.fill, act = "fill", arg = o.id, style = "primary" } end
	end
	if openable() then
		out.open = { label = WORDS.open, act = "open", arg = o.id, style = there and not out.fill and "primary" or "dark" }
		if there and not inRange() then out.close = WORDS.close end
	end
	if refusedBy(o.id) then
		local words = Eats.ORDER_WORDS
		out.refused = { line = WORDS.refused, again = { label = words.tryAgain, act = "retry", arg = o.id }, stop = { label = words.cancel, act = "stop", arg = o.id } }
	end
	out.others = {}
	for _, x in ipairs(Eats.Offers()) do
		if x.state == "accepted" and x.id ~= o.id then out.others[#out.others + 1] = Eats.ByHandText(x) end
	end
	return out
end

-- "Order again": what was ordered, from the same Mage, at the fee of now
local function againOffer(o, arg)
	local shop = W.Mod("UI.Eats.Shop")
	local c = shop.courier(o.mage)
	local out = { label = WORDS.again, act = "again", arg = { key = o.mage, rows = o.rows, card = arg.card, from = "again", of = o.id, paid = tonumber(o.fee) or 0 } }
	if not c then
		out.off = WORDS.gone
		return out
	end
	local fee = tonumber(c.fee) or 0
	out.arg.fee = fee
	if fee > 0 then out.label = WORDS.again .. " \194\183 " .. W.Money(fee) end
	local need = W.DriverList.Needs(fee) -- (3.0.0: the buyer has less gold than that)
	if not shop.stillOffered(c, o.rows) then out.off = W.Lf("%s is out of stock", W.ShowName(tostring(o.mageName or "?"), "mage", "as"))
	elseif need then
		out.label = W.Lf("You need %s", W.Money(need))
		out.off = out.label
	end
	return out
end

local function buyerData(arg, out)
	local o = Eats.IsOn() and Eats.MyOrder() or nil
	if not o then return out end
	out.id = o.id
	if o.state == "accepted" then
		local warn, notMage = Eats.TradeWarning(o.id)
		-- (2.9.6) under somebody else's trade the page never says how much to type
		out.pay, out.warning, out.near = not notMage and Eats.ByHandText(o) or nil, warn or nil, near(o)
		out.deal = not notMage and { me = WORDS.you, price = W.MoneyShown(o.fee), mage = W.ShowName(tostring(o.mageName or "?"), "mage", "as"), goods = Con.Goods(o.rows) } or nil
		local waited = (W.Num(GetTime()) or 0) - (tonumber(o.acceptedAt) or 0)
		-- (a Mage who is known to be far away: never. The button would end an order that is on its way)
		if out.near or arg.near == o.id or waited >= LATER and not placed(o) then out.got = { label = WORDS.got, act = "got", arg = o.id }
		else out.wait = math.max(0, LATER - waited) end
	elseif o.state == "delivered" and Eats.Seen(o.id) then
		if not arg.ride then out.again = againOffer(o, arg) end
	end
	return out
end

function Mod.Data(arg, out)
	arg, out = arg or NOBODY, out or {}
	local buyer = arg.role == "buyer"
	for _, k in ipairs(buyer and BUYER or MAGE) do out[k] = nil end
	if buyer then return buyerData(arg, out) end
	return mageData(out)
end

-- How a live order stands, in one line: { id, side, text, sub, act, arg }, or nil (asks: the same for a ride's page, while the Mage has not answered). ended: also one that is over and still on its page
function Mod.Live(ended, out)
	if not Eats.IsOn() then return nil end
	out = out or {}
	out.act, out.asks = "openLive", nil
	local o = Eats.MyOrder()
	if o and (ended or o.state == "waiting" or o.state == "accepted") then
		local goods = {}
		for i, r in ipairs(o.rows or {}) do goods[i] = Eats.RowsText({ r }) end
		out.id, out.arg, out.side, out.text, out.sub = o.id, o.id, "buyer", Eats.StatusText(o), table.concat(goods, "\n") -- (each on a line of its own)
		return out
	end
	local best
	for _, x in ipairs(Eats.Offers()) do
		if x.state == "waiting" or x.state == "accepted" then
			if not best or x.state == "waiting" and best.state ~= "waiting" then best = x end
		end
	end
	if not best then return nil end
	local who, what, _, state = Eats.OfferText(best)
	out.id, out.arg, out.side, out.text, out.sub = best.id, best.id, "mage", who, state or what
	out.asks = best.state == "waiting" and W.Lf("%s wants food or water", W.ShowName(tostring(best.buyerName or "?"), "rider", "as")) or nil
	return out
end
-- [acts]
local function sayMage(why) Con.Say(why == "combat" and WORDS.combat or nil, why) end
local function sayBuyer(why) W.Mod("UI.Eats.Shop").Say(why == "combat" and WORDS.combat or why == "new" and WORDS.once or nil, why) end
-- an act on one order, by its name; a button that came by itself a moment ago is left alone (Hands)
local function on(tag, role, state, fn)
	return Con.Send(tag, role == "mage" and sayMage or sayBuyer, function(arg)
		local id = type(arg) == "table" and arg.id or arg
		local o = Eats.Order(id)
		if not (o and o.role == role and o.state == state) then return false, "gone" end
		if role == "buyer" and not Hands.Read("handover") then return false, "new" end
		return fn(o, arg)
	end)
end

Mod.Acts = {
	invite = on("eats-invite", "mage", "accepted", function(o) Eats.InviteBuyer(o.id) end),
	-- the only place where Wuber Eats opens a trade: inside the Mage's own click, with the order's buyer as target
	open = on("open-trade", "mage", "accepted", function(o)
		if not (openable() and targetIsBuyer(o)) then return false, "target" end
		W.Try("trade-open", InitiateTrade, "target")
	end),
	-- the ordered goods from the Mage's bags into the open trade, inside the click: what Wuber could not put in by itself
	fill = on("eats-fill", "mage", "accepted", function(o) return Eats.FillTrade(o.id) end),
	retry = on("refused-again", "mage", "accepted", function(o) Eats.ClearRefused(o.id) end),
	stop = on("refused-cancel", "mage", "accepted", function(o)
		Eats.ClearRefused(o.id)
		return Eats.CancelOrder(o.id, "c")
	end),
	got = on("eats-got", "buyer", "accepted", function(o) return Eats.GotIt(o.id) end),
	-- (the act of "Order": the same questions, the same refusals)
	again = function(arg) return W.Mod("UI.Eats.Shop").Acts.order(arg) end,
	-- the live line: the page of Wuber Eats, over whatever page this is
	openLive = function() return W.Mod("UI.Eats.Card").Open() end,
}
-- [draw]
local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " -- (the game's own tick, and its question mark: a row not in the trade yet)
local WAIT = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:0|t "
local words, button, setWords = Con.Words, Con.Button, Con.SetWords

-- Mod.Mage(con, c) -> the Mage's side in the column c of the console con; its Target button (.wuberHandover.target) is the caller's to place
function Mod.Mage(con, c)
	local holder, g = Con.Group(con, c.body)
	c:Add(holder)
	local h = { holder = holder, ticks = {}, others = {}, data = {}, asks = { role = "mage" } }
	h.byHand = words(g, "body", "white", "medium")
	for i = 1, MOST do h.ticks[i] = words(g, "sub", "quiet", nil, { gap = "gap.small" }) end
	h.fill = button(g, "primary")
	h.open = button(g, "primary")
	h.close = words(g, "sub", "quiet")
	h.refused = words(g, "sub", "white", "medium")
	h.again, h.cancel = button(g, nil, nil, false), button(g, nil, nil, false)
	g:Grid({ h.again, h.cancel }, { cols = 2 })
	h.invite = button(g)
	for i = 1, 4 do h.others[i] = words(g, "sub", "quiet") end
	h.target = button(c, "dark", T.Look("main.h"), false)
	holder.wuberHandover = h
	mages[#mages + 1] = h
	return holder
end

function Mod.PaintMage(con)
	local h = con.handover.wuberHandover
	h.noteLine = con.note
	local d = Mod.Data(h.asks, h.data)
	h.id, h.lit = d.id, d.open ~= nil and d.target == nil
	h.holder:SetShown(d.id ~= nil)
	setWords(h.byHand, d.how)
	for i, fs in ipairs(h.ticks) do
		local r = d.rows and d.rows[i]
		setWords(fs, r and (r.ready and READY or WAIT) .. r.text)
	end
	h.fill:Offer(d.fill, Mod)
	h.open:Offer(d.open, Mod)
	setWords(h.close, d.close)
	local no = d.refused or NOBODY
	setWords(h.refused, no.line)
	h.again:Offer(no.again, Mod)
	h.cancel:Offer(no.stop, Mod)
	h.invite:Offer(d.invite, Mod)
	for i, fs in ipairs(h.others) do setWords(fs, d.others and d.others[i]) end
	local t = d.target
	h.target:Offer(t and { label = t.label }, Mod)
	UI.Slot("eatsTarget", h.target, t and { key = t.key, name = t.name } or nil, "off")
end

-- The picture of the trade, as the game's own window has it: the player's side at the left with its box for gold, and in it what to type;
-- the Mage's side at the right with the goods.
-- The gold takes the room its words ask for, and the goods get the rest: their names are the long words here.
local DEAL = { pad = 10, box = 34, item = 22, least = 96, most = 0.6, gap = 10 }
local function dealPicture(c)
	local f = c:Add(T.Card(c.body, 100, 60, { kind = "raised" }))
	local g = T.Column(f, { pad = DEAL.pad, gap = 0 })
	local both = g:Add(CreateFrame("Frame", nil, g.body))
	local mine, theirs = CreateFrame("Frame", nil, both), CreateFrame("Frame", nil, both)
	local left, right = T.Column(mine, { pad = 0, gap = "gap.small" }), T.Column(theirs, { pad = 0, gap = "gap.small" })
	function both.Fit(self, width)
		local asks = math.max(DEAL.least, T.FitWidth(f.price, f.price.wuberText or "") + 16, T.FitWidth(f.me, f.me.wuberText or ""))
		local wide = math.ceil(math.min(asks, width * DEAL.most))
		local high = math.max(T.FitPart(mine, wide), T.FitPart(theirs, width - wide - DEAL.gap))
		T.PlaceOnce(mine, "TOPLEFT", self, "TOPLEFT", 0, 0)
		T.PlaceOnce(theirs, "TOPLEFT", self, "TOPLEFT", wide + DEAL.gap, 0)
		self:SetSize(width, high)
		return high
	end
	f.me = words(left, "caption", "quiet", "medium")
	f.box = CreateFrame("Frame", nil, left.body)
	f.box:SetSize(100, DEAL.box)
	f.fill = T.Rounded(f.box, "fare", 8, "BACKGROUND", 1)
	f.fill:SetAlpha(0.08)
	f.line = T.Edge(f.box, "fare", 8, "BORDER", 1, 2)
	f.price = T.Text(f.box, "body", "white", "CENTER", "bold")
	f.price:SetPoint("LEFT", f.box, "LEFT", 6, 0)
	f.price:SetPoint("RIGHT", f.box, "RIGHT", -6, 0)
	left:Add(f.box)
	f.mage = words(right, "caption", "quiet", "medium")
	f.goods = {}
	for i = 1, MOST do
		local r = { pic = Con.ItemPic(right.body, DEAL.item), text = T.Text(right.body, "caption", "white", "LEFT", "medium") }
		f.goods[i] = r
		right:Row({ r.pic, r.text }, { fill = r.text })
	end
	return f
end
local function paintDeal(f, d)
	f:SetShown(d ~= nil)
	if not d then return end
	f.me:SetText(d.me)
	f.price:SetText(d.price)
	f.mage:SetText(d.mage)
	for i, r in ipairs(f.goods) do
		local it = d.goods[i]
		r.pic:Set(it and it.icon)
		setWords(r.text, it and it.text)
	end
end

-- Mod.Buyer(sh) -> the buyer's side in the column of the order screen sh; sh.low takes what belongs to the page's foot
function Mod.Buyer(sh)
	local c = sh.column
	local s = { data = {}, asks = { role = "buyer" } }
	s.typeLine = words(c, "title", "fare", "bold")
	s.warnLine = words(c, "sub", "warn", "medium") -- (over the picture of the trade: seen before the gold is typed, however long the page is)
	s.deal = dealPicture(c)
	s.room = CreateFrame("Frame", nil, c.body) -- (where "I got it" will be: nothing moves when it comes)
	s.room:SetSize(1, T.Look("main.h"))
	s.got = button(c, "primary", T.Look("main.h"), false)
	s.again = button(c, "primary", T.Look("main.h"), false)
	for _, part in ipairs({ s.room, s.got, s.again }) do sh.low[#sh.low + 1] = part end
	return s
end

-- o: the order this page shows (its id), nil: none. The rest of the page is UI.Eats.Shop's.
function Mod.PaintBuyer(sh, id, ride)
	local s, a = sh.strip, sh.strip.asks
	if s.id ~= id then s.id, s.near = id, nil end
	a.card, a.near, a.ride = sh.nth, s.near, ride
	local d = id and Mod.Data(a, s.data) or NOBODY
	if d.near then s.near = id end
	setWords(s.typeLine, d.pay)
	paintDeal(s.deal, d.deal)
	setWords(s.warnLine, d.warning)
	s.room:SetShown(d.wait ~= nil)
	if d.wait and s.waits ~= id then -- (the page is drawn once more when it may come)
		s.waits = id
		W.After(d.wait + 0.05, sh.redraw)
	end
	s.got:Offer(d.got, Mod)
	s.again:Offer(sh.steady("again", d.again), Mod)
	-- (they come by themselves, when the Mage arrives or the trade closes)
	Hands.Shown("handover", d.got and "got" or d.again and "again" or nil)
end

-- the live line on the pages of a ride: a small row, last in the part that scrolls
local function liveLine(parent)
	local row = T.ItemRow(parent, { left = "avatar", right = { "chevron" } })
	row.item = { who = "Wuber Eats", kind = "raised" }
	row.face = row.lead:CreateTexture(nil, "OVERLAY")
	row.face:SetTexture(T.MEDIA .. "eats_head")
	row.face:SetAllPoints(row.lead)
	return row
end
Mod.LiveRow = liveLine
function Mod.PaintLive(row, d)
	row.item.title, row.item.sub = d.asks or d.text, d.sub
	row:Set(row.item)
	function row.onClick() UI.Act(Mod, d.act, d.arg) end
end
-- [end]

if UI and UI.Block then
	for _, page_ in ipairs({ "ride", "finding" }) do
		UI.Block(page_, "eatslive", { Data = function(_, out) return Mod.Live(false, out) end, Build = liveLine, Paint = Mod.PaintLive })
	end
	UI.rideExtras = { "eatslive" } -- (UI.Rider.Ride asks for these; without this file for none)
end

-- Eats.TargetPill() -> the shown "Target <buyer>" button the invisible one may lie over now (out of combat), else nil
function Eats.TargetPill()
	if W.InCombat() or not Eats.IsOn() then return nil end
	local o = mageOrder()
	if not o or targetIsBuyer(o) then return nil end
	for _, h in ipairs(mages) do
		if h.id == o.id and h.target:IsVisible() then return h.target end
	end
	return nil
end

-- Eats.TargetMacro() -> "/target <buyer>" for the Mage's order, set only in the invisible button's own click; nil when the
-- name could break the line
function Eats.TargetMacro()
	if W.InCombat() then return nil end
	local o = mageOrder()
	local name = o and W.Plain(o.buyerName)
	if type(name) ~= "string" or name == "" or #name > 60 or name:find("^%s") or name:find("[%c|;/\\%[%]]") then return nil end
	return "/target " .. name
end

-- Eats.TargetClicked(armed): from the invisible button's click; in a fight it targets nobody, and the console says "After combat"
function Eats.TargetClicked(armed)
	if not armed and W.InCombat() then sayMage("combat") end
	Eats.RefreshConsole()
end

W.On("PLAYER_TARGET_CHANGED", function()
	if Eats.IsOn() and mageOrder() then Eats.RefreshConsole() end
end)
