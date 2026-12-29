-- Module: Eats.Handover
-- Purpose: Wuber Eats (2.6.0): the hand-over of an accepted order, by hand. The Mage right-clicks the buyer's portrait and
--   opens the trade; the buyer types the fee (Wuber never touches the money box: SetTradeMoney is forbidden in this
--   client); both press Trade. While the window is open the rows the trade can read are ticked off (Eats.TradeTicks). The
--   delivery proof (design U7): a trade with the order's other party (the name the game gives for "NPC") that the game
--   itself says completed (TRADE_CLOSED and its own ERR_TRADE_COMPLETE line through UI_INFO_MESSAGE) with something
--   from the Mage in it (a window the client read as empty proves nothing), or that closed with a change of the conjured
--   count in the bags (GetItemCount before / after: up for the buyer, down for the Mage; the extra check, works with
--   unknown item ids only through the first proof); else the buyer taps "I got it" (Eats.GotIt, the g message). Only then Eats.MarkDelivered(id, "trade" | "buyer"), once per
--   order id; nothing readable means nothing counted, and the order still ends cleanly (its own timer). The game refusing
--   the trade (design U8) is noted for the Mage (Eats.Refused: "The game refused the trade", Try again / Cancel). (2.9.6) A
--   trade window open with somebody who is not the order's Mage: Eats.TradeWarning says whom to pay, and a toast once. The
--   stars after a delivery: the rating t goes only after this client saw the delivery (Eats.Rate). Open trade on proven
--   builds only (design U6, Eats.TradeOpenable: Eats.PROVEN_BUILDS or W.IsProven("trade-open"), never when blocked).
--   A small tally in WuberDB.eats (counts plus pairs, which saves for 7 days which buyers have rated; no positions, no ids).
--   Eats never calls W.AddTrip: an order is not a ride.
-- API: Eats.PROVEN_BUILDS, Eats.TradeOpenable, Eats.ByHandText, Eats.TradeTicks, Eats.TradeWarning, Eats.ActiveOrder,
--   Eats.GotIt, Eats.Traded, Eats.Refused, Eats.ClearRefused, Eats.Seen, Eats.Rate, Eats.Rated, Eats.Tally, Eats.TAGS
-- Internals: REFUSALS, watch, other, seen, rated, refused, verified, pending, clock, stamp, dayOf, tally, bump, mine, conjured,
--   partner, targetKey, orderWith, known, notMyMage, onShow, goods, onGoods, onAccept, prove, onInfo, check, onClosed, onBags, onError,
--   refusedOrder, proveBuyer, proveMage, heardG, countRating, heardT, slotItem
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Portals, Eats.Net, Eats.Order
-- Later: UI.Eats.Handover (the Mage's hand-over on the console, the buyer's strip and the stars), Eats.Titles (reads
--   Eats.Tally().verified), Net.Rides (W.RideTrader, W.RideActive), Drive.Core (DR.IsCrewKey, DR.customers), UI.Toasts (UI.Toast)
-- Events: listens TRADE_SHOW, TRADE_CLOSED, TRADE_REQUEST_CANCEL, TRADE_PLAYER_ITEM_CHANGED, TRADE_TARGET_ITEM_CHANGED,
--   TRADE_ACCEPT_UPDATE, BAG_UPDATE_DELAYED, UI_INFO_MESSAGE, UI_ERROR_MESSAGE, Listen
--   EATS; fires EATS ("trade": the trade window, its ticks or a refusal changed; "tally")
-- Standalone: no
-- Test: tests/eats/handover_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Handover", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Portals", "Eats.Net", "Eats.Order" })
if not Eats.ENABLED then return end

Eats.TUNE.proofWait = 5 -- seconds after the trade closed in which the game's "trade complete" line or a bag change counts

-- client builds where InitiateTrade from an addon is known to work (design U6): empty in 2.6.0. A build also counts
-- once W.Try saw the call return with no block (W.IsProven("trade-open")).
Eats.PROVEN_BUILDS = {}

-- the optional tags of a rating (the t message's tag id); their words are in UI.Eats.Handover
Eats.TAGS = { 1, 2 }

-- the game's own lines for a trade it refused (design U8); looked up by name, compared only when plain
local REFUSALS = { "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL", "ERR_TRADE_MAX_COUNT_EXCEEDED",
	"ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED", "ERR_TRADE_BOUND_ITEM", "ERR_TRADE_QUEST_ITEM", "ERR_TRADE_TEMP_ENCHANT_BOUND",
	"ERR_TRADE_NOT_ON_TAPLIST", "ERR_TRADE_WRONG_REALM", "ERR_TRADE_TARGET_DEAD" }

local watch = nil    -- the trade window with an order's other party: { id, role, before, goods, mine, theirs, accepted, cancelled, complete, closedAt }
                     -- (goods: the Mage's side of the window last read as holding something (true), empty (false) or
                     -- not readable (nil); session only)
local other = nil    -- the buyer's order id while a trade window is open with somebody who is not its Mage (session only)
local traded = {}    -- id -> true: a portal order whose trade the game said completed (never the delivery; session only)
local seen = {}      -- id -> "trade" | "buyer" | "portal": this client saw the delivery (session only)
local rated = {}     -- id -> stars given (the buyer) or heard (the Mage), once per order (session only)
local refused = {}   -- id -> true: the game refused the trade (the Mage's side, session only)
local verified = {}  -- id -> true: counted in the Mage's verified tally (session only)
local pending = {}   -- id -> true: the Mage heard I got it; a rating makes it verified (design section 9)

local function clock() return W.Num(GetTime and GetTime()) or 0 end

local function stamp()
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then return v end
	end
	return 0
end

local function dayOf(at)
	if type(W.DayInfo) == "function" then
		local ok, d = pcall(W.DayInfo, at)
		if ok and type(d) == "number" then return d end
	end
	return math.floor(at / 86400)
end

-- WuberDB.eats: { got (the buyer's orders received), delivered, verified, stars (sum), rated, pairs = { [mage|buyer] = time() } (7 days: which buyers have rated) }
local function tally()
	local db = W.db
	if type(db) ~= "table" then return nil end
	if type(db.eats) ~= "table" then db.eats = {} end
	return db.eats
end

local function bump(key, n)
	local t = tally()
	if not t then return end
	t[key] = (tonumber(t[key]) or 0) + (n or 1)
	W.Fire("EATS", "tally")
end

function Eats.Tally()
	local t, out = tally() or {}, {}
	for _, k in ipairs({ "got", "delivered", "verified", "stars", "rated" }) do out[k] = tonumber(t[k]) or 0 end
	return out
end

-- Open trade may be offered on this build: not refused here, and proven (shipped list or seen to work)
function Eats.TradeOpenable()
	if W.IsBlocked("trade-open") then return false end
	return Eats.PROVEN_BUILDS[W.Build()] == true or W.IsProven("trade-open") == true
end

-- the by-hand line of this side for an order (Eats.Order's copy): the Mage's "Right-click %s's portrait, then Trade."
-- or the buyer's "Type %s" with the fee; nil when the order is not accepted
function Eats.ByHandText(o)
	if type(o) ~= "table" or o.state ~= "accepted" then return nil end
	if o.role == "mage" then return W.Lf("Right-click %s's portrait, then Trade.", W.ShowName(tostring(o.buyerName or "?"), "rider", "as")) end -- drawn by a T.Para line (wraps; the console grows)
	return W.Lf("Type %s", W.Money(o.fee or 0)) -- drawn by a T.Para line (wraps; the card grows)
end

-- the conjured water and food in the bags now: { water, food }, or nil when a count is not plain
local function conjured()
	local f = W.Plain(rawget(_G, "C_Item"))
	f = type(f) == "table" and W.Plain(f.GetItemCount) or nil
	if type(f) ~= "function" then f = W.Plain(rawget(_G, "GetItemCount")) end
	if type(f) ~= "function" then return nil end
	local out = { water = 0, food = 0 }
	for kind, ids in pairs(Eats.ITEMS) do
		for _, id in ipairs(ids) do
			local ok, n = pcall(f, id)
			n = ok and W.Plain(n) or nil
			if type(n) ~= "number" then return nil end
			out[kind] = out[kind] + n
		end
	end
	return out
end

-- the trade partner's key (the game's name for "NPC" while the window is open), else nil
local function partner()
	local f = W.Plain(rawget(_G, "UnitName"))
	if type(f) ~= "function" then return nil end
	local ok, name, realm = pcall(f, "NPC")
	name, realm = ok and W.Plain(name) or nil, ok and W.Plain(realm) or nil
	if type(name) ~= "string" or name == "" then return nil end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	return W.Key(name)
end

-- this client's accepted order with that player (the buyer: its Mage; the Mage: one of its buyers)
local function orderWith(key)
	if not key then return nil end
	local mine = Eats.MyOrder()
	if mine and mine.state == "accepted" and mine.mage == key then return mine end
	for _, o in ipairs(Eats.Offers()) do
		if o.state == "accepted" and o.buyer == key then return o end
	end
	return nil
end

-- a trade partner this player has other business with: their ride's driver or crew, their own crew, a rider they drive
local function known(key)
	if type(W.RideTrader) == "function" and type(W.ride) == "table" and W.RideTrader(W.ride, key) then return true end
	local DR = W.Drive
	if type(DR) ~= "table" then return false end
	if type(DR.customers) == "table" and DR.customers[key] then return true end
	return type(DR.IsCrewKey) == "function" and DR.IsCrewKey(key) == true
end

local function notMyMage(o) return W.Lf("Don't pay this trade: pay %s.", W.ShowName(tostring(o.mageName or "?"), "mage", "as")) end -- drawn by a toast and a T.Para line (both wrap)

local function onShow()
	local key = partner()
	local o = orderWith(key)
	other = nil
	if not o then
		watch = nil
		-- the buyer's Mage is on the way and this is somebody else (a partner the game does not name: nothing is said)
		local mine = key and Eats.MyOrder()
		if mine and mine.state == "accepted" and not known(key) then
			other = mine.id
			W.Fire("EATS", "trade")
			-- (a ride under way has its own warning about the trade: never two that name two payees)
			local ui = W.UI
			if not W.RideActive() and type(ui) == "table" and type(ui.Toast) == "function" then ui.Toast(notMyMage(mine), "warn") end
		end
		return
	end
	watch = { id = o.id, role = o.role, portal = Eats.PortalRow(o.rows) ~= nil, before = conjured() }
	W.Fire("EATS", "trade")
end

-- the Mage's side of the open trade window (the Mage reads its own slots, the buyer the other party's): true when an
-- item is in it, false when every slot reads plainly empty, nil when it cannot be read
local function goods(role)
	local f = W.Plain(rawget(_G, role == "mage" and "GetTradePlayerItemInfo" or "GetTradeTargetItemInfo"))
	if type(f) ~= "function" then return nil end
	for slot = 1, 6 do
		local ok, name = pcall(f, slot)
		if not ok then return nil end
		if name ~= nil then
			name = W.Plain(name)
			if name == nil then return nil end
			return true
		end
	end
	return false
end

local function onGoods()
	local wt = watch
	if wt and not wt.closedAt then wt.goods = goods(wt.role) end
end

local function onAccept(mine, theirs)
	local wt = watch
	if wt and not wt.closedAt then
		wt.mine = W.Num(mine) or 0
		wt.theirs = W.Num(theirs) or 0
		wt.accepted = (wt.mine == 1 or wt.theirs == 1)
		wt.goods = goods(wt.role)
	end
end

local function onCancel()
	if watch then watch.cancelled = true end
end

-- the buyer saw it arrive: delivered on this side, and the Mage is told (g)
local function proveBuyer(id, how)
	local o = Eats.Order(id)
	if not (o and o.role == "buyer" and o.state == "accepted") then return false end
	if not Eats.MarkDelivered(id, how) then return false end
	seen[id] = how
	bump("got")
	Eats.Send(o.mageName, "g", { id = id })
	return true
end

Mod.proveBuyer = proveBuyer

-- the Mage's own client saw it go: delivered (unless the buyer's word came first) and verified, once per order
local function proveMage(id)
	local o = Eats.Order(id)
	if not (o and o.role == "mage" and (o.state == "accepted" or o.state == "delivered")) then return end
	Eats.MarkDelivered(id, "trade")
	seen[id] = seen[id] or "trade"
	if not verified[id] then
		verified[id], pending[id] = true, nil
		bump("verified")
	end
end

-- the trade is proven on this side (once: the watch ends here)
local function prove(wt)
	if watch ~= wt then return end
	watch = nil
	if wt.portal then -- (a trade is only the fee: the portal itself is the delivery, Eats.PortalRun)
		traded[wt.id] = true
		return
	end
	if wt.role == "buyer" then proveBuyer(wt.id, "trade") else proveMage(wt.id) end
end

-- the game's own "trade complete" line (UI_INFO_MESSAGE): with the order's other party and something from the Mage in
-- the window, that is the delivery on both sides (it comes just after TRADE_CLOSED; an older order sends it first)
local function onInfo(a, b)
	local wt = watch
	if not wt then return end
	local msg = W.Plain(b)
	if msg == nil and type(a) == "string" then msg = W.Plain(a) end
	local cancelled = W.Plain(rawget(_G, "ERR_TRADE_CANCELLED"))
	if type(msg) == "string" and type(cancelled) == "string" and cancelled ~= "" and msg == cancelled then
		wt.cancelled = true
		return
	end
	local done = W.Plain(rawget(_G, "ERR_TRADE_COMPLETE"))
	if type(msg) ~= "string" or type(done) ~= "string" or done == "" or msg ~= done then return end
	if wt.closedAt and clock() - wt.closedAt > Eats.TUNE.proofWait then return end
	if wt.goods == false and not wt.portal then return end
	wt.complete = true
	if wt.closedAt then prove(wt) end
end

-- after the window closed: the conjured count moved the right way = the delivery (the extra check),
-- only after an Accept was seen (TRADE_ACCEPT_UPDATE; the first accepter on the real client only ever sees (1, 0),
-- never (1, 1)) and no cancel arrived (TRADE_REQUEST_CANCEL / ERR_TRADE_CANCELLED)
local function check()
	local wt = watch
	if not (wt and wt.closedAt) or wt.portal then return end
	if clock() - wt.closedAt > Eats.TUNE.proofWait then
		watch = nil
		return
	end
	if not wt.accepted or wt.cancelled then return end
	local now = conjured()
	if not (now and wt.before) then return end
	local was, is = wt.before.water + wt.before.food, now.water + now.food
	if (wt.role == "buyer" and is > was) or (wt.role == "mage" and is < was) then prove(wt) end
end

local function onClosed()
	if other then
		other = nil
		W.Fire("EATS", "trade")
	end
	local wt = watch
	if not wt then return end
	if not wt.closedAt then
		wt.closedAt = clock()
		if wt.complete then
			prove(wt)
			W.Fire("EATS", "trade")
			return
		end
		W.After(0.5, function() Eats.Safe("trade-proof", check) end)
		W.After(Eats.TUNE.proofWait, function() Eats.Safe("trade-proof", check) end)
		W.After(Eats.TUNE.proofWait + 0.5, function() Eats.Safe("trade-proof", check) end)
		W.Fire("EATS", "trade")
	end
end

-- one trade slot's conjured kind ("water" | "food"), item id and count from the link's item id, else the name;
-- nil when empty or not conjured; raises when the read itself fails or returns a secret value
local function slotItem(slot, infoFn, linkFn)
	local rawName, _, count = infoFn(slot)
	if rawName == nil then return nil end
	local name = W.Plain(rawName)
	if name == nil then error("secret") end
	count = W.Num(count) or 0
	if type(linkFn) == "function" then
		local ok, link = pcall(linkFn, slot)
		link = ok and W.Plain(link) or nil
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		local kind = id and Eats.IsConjured(id)
		if kind then return kind, id, count end
	end
	if type(name) ~= "string" then return nil end
	for kind, ids in pairs(Eats.ITEMS) do
		for _, id in ipairs(ids) do
			if Eats.ItemName(id) == name then return kind, id, count end
		end
	end
	return nil
end

-- Eats.TradeTicks(id) -> one true / false per ordered row while the Mage's trade window with that order's buyer is open
-- (true: the stacks of 20 in the window cover the row, matching exact id for ranked rows), or nil (unreadable/closed)
function Eats.TradeTicks(id)
	local wt = watch
	if not (wt and wt.id == id and wt.role == "mage" and not wt.closedAt) then return nil end
	local o = Eats.Order(id)
	if not o or wt.portal then return nil end
	local stackSize = tonumber(Eats.TUNE.stackSize) or 20
	local haveKind, haveId = { water = 0, food = 0 }, {}
	local ok = pcall(function()
		local infoFn = W.Plain(rawget(_G, "GetTradePlayerItemInfo"))
		if type(infoFn) ~= "function" then error("no read") end
		local linkFn = W.Plain(rawget(_G, "GetTradePlayerItemLink"))
		for slot = 1, Eats.EATS.MAX_STACKS do
			local kind, itemId, count = slotItem(slot, infoFn, linkFn)
			if kind and count > 0 then
				haveKind[kind] = haveKind[kind] + count
				if itemId then haveId[itemId] = (haveId[itemId] or 0) + count end
			end
		end
	end)
	if not ok then return nil end
	local out = {}
	-- pass 1: ranked rows claim exact item ids first (and reduce haveKind) so mixed unranked+ranked orders never double-count
	for i, r in ipairs(o.rows or {}) do
		if type(r.item) == "number" then
			local need = (tonumber(r.stacks) or 0) * stackSize
			local kind = Eats.IsConjured(r.item)
			if kind and (haveId[r.item] or 0) >= need then
				out[i] = true
				haveId[r.item] = haveId[r.item] - need
				haveKind[kind] = haveKind[kind] - need
			else
				out[i] = false
			end
		end
	end
	-- pass 2: unranked rows ("w" / "f") claim from remaining haveKind
	for i, r in ipairs(o.rows or {}) do
		if type(r.item) ~= "number" then
			local need = (tonumber(r.stacks) or 0) * stackSize
			local kind = (r.item == "w" and "water") or (r.item == "f" and "food")
			if kind and haveKind[kind] >= need then
				out[i] = true
				haveKind[kind] = haveKind[kind] - need
			else
				out[i] = false
			end
		end
	end
	return out
end

-- Eats.TradeWarning(id) -> one warning line for the buyer while the trade with their Mage is open and holds conjured
-- water or food they did not order or cannot use at their level, and true after it while a trade with somebody else is
-- open (the line names the Mage to pay); nil when fine, closed, or unreadable
function Eats.TradeWarning(id)
	if other and other == id then
		local o = Eats.Order(id)
		if o and o.role == "buyer" and o.state == "accepted" then return notMyMage(o), true end
		return nil
	end
	local wt = watch
	if not (wt and wt.id == id and wt.role == "buyer" and not wt.closedAt) or wt.portal then return nil end
	local o = Eats.Order(id)
	if not (o and o.role == "buyer" and o.state == "accepted") then return nil end
	local items = {}
	local ok = pcall(function()
		local infoFn = W.Plain(rawget(_G, "GetTradeTargetItemInfo"))
		if type(infoFn) ~= "function" then error("no read") end
		local linkFn = W.Plain(rawget(_G, "GetTradeTargetItemLink"))
		for slot = 1, Eats.EATS.MAX_STACKS do
			local kind, itemId = slotItem(slot, infoFn, linkFn)
			if kind and itemId then items[#items + 1] = { id = itemId, kind = kind } end
		end
	end)
	if not ok or #items == 0 then return nil end
	local myLv = Eats.MyLevel()
	for _, it in ipairs(items) do
		local reqLv = Eats.MinLevel(it.id)
		local tooHigh = myLv and reqLv and reqLv > myLv
		local matched, sameKindOrderedId = false, nil
		for _, r in ipairs(o.rows or {}) do
			if r.item == it.id or (r.item == "w" and it.kind == "water") or (r.item == "f" and it.kind == "food") then
				matched = true
			end
			if type(r.item) == "number" and Eats.IsConjured(r.item) == it.kind and not sameKindOrderedId then
				sameKindOrderedId = r.item
			end
		end
		if tooHigh or not matched then
			local parts = {}
			if tooHigh then
				parts[#parts + 1] = W.Lf("Check the trade: %s needs level %d.", Eats.ItemName(it.id), reqLv) -- drawn by a T.Para line (wraps; the card grows)
			end
			if not matched then
				local ordered = sameKindOrderedId and Eats.ItemName(sameKindOrderedId) or Eats.RowsText(o.rows)
				if ordered and ordered ~= "" then
					parts[#parts + 1] = W.Lf("You ordered %s.", ordered) -- drawn by a T.Para line (wraps; the card grows)
				end
			end
			if #parts > 0 then return table.concat(parts, " ") end
		end
	end
	return nil
end

local function targetKey()
	local f = W.Plain(rawget(_G, "UnitName"))
	if type(f) ~= "function" then return nil end
	local ok, name, realm = pcall(f, "target")
	name, realm = ok and W.Plain(name) or nil, ok and W.Plain(realm) or nil
	if type(name) ~= "string" or name == "" then return nil end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	return W.Key(name)
end

-- Eats.ActiveOrder(kind) -> (kind "food" | "portal": only of that kind) the Mage's accepted order to focus on: open trade's order, else targeted buyer's, else oldest
function Eats.ActiveOrder(kind)
	local wt = watch
	if wt and wt.role == "mage" and not wt.closedAt then
		local o = Eats.Order(wt.id)
		if o and o.state == "accepted" and (kind == nil or Eats.KindOf(o) == kind) then return o end
	end
	local tk = targetKey()
	local oldest = nil
	for _, o in ipairs(Eats.Offers(kind)) do
		if o.state == "accepted" then
			if tk and o.buyer == tk then return o end
			if not oldest then oldest = o end
		end
	end
	return oldest
end

-- Eats.GotIt(id) -> true: the buyer says the order arrived (when the trade could not be read). Once per order.
function Eats.GotIt(id)
	if W.InCombat() then return false end
	return proveBuyer(W.Plain(id) or "", "buyer")
end

-- Eats.Traded(id) -> true once the game said that the trade for a portal order went through (what was in it is not claimed)
function Eats.Traded(id) return traded[W.Plain(id) or ""] == true end

function Eats.Refused(id) return refused[W.Plain(id) or ""] == true end
function Eats.ClearRefused(id)
	refused[W.Plain(id) or ""] = nil
	W.Fire("EATS", "trade")
end

-- Eats.Seen(id) -> "trade" | "buyer" when this client saw the delivery, else nil
function Eats.Seen(id) return seen[W.Plain(id) or ""] end

-- Eats.Rate(id, stars, tag) -> true once per order: the buyer rates 1-5 (tag: one of Eats.TAGS or nil) and the t goes
-- to the Mage, only after this client saw the delivery (the trade, or I got it)
function Eats.Rate(id, stars, tag)
	id = W.Plain(id) or ""
	stars = tonumber(stars)
	local o = Eats.Order(id)
	if not (o and o.role == "buyer" and o.state == "delivered" and seen[id]) or rated[id] then return false end
	if not stars or stars < 1 or stars > 5 then return false end
	stars = math.floor(stars)
	tag = tonumber(tag)
	if tag and not (tag >= 0 and tag <= 99) then tag = nil end
	if not Eats.Send(o.mageName, "t", { id = id, stars = stars, tag = tag }) then return false end
	rated[id] = stars
	W.Fire("EATS", "order")
	return true
end

function Eats.Rated(id) return rated[W.Plain(id) or ""] end

-- the Mage hears I got it from the order's buyer (the sender the game reported)
local function heardG(msg, sender)
	for _, o in ipairs(Eats.Offers()) do
		if o.id == msg.id and o.state == "accepted" and o.buyer == sender.key then
			if Eats.MarkDelivered(o.id, "buyer") and not verified[o.id] then pending[o.id] = true end
			return
		end
	end
end

-- the Mage hears the rating of a delivered order from its buyer: counted once per order, and at most once per
-- (buyer, Mage) pair per day (saved for 7 days); I got it plus a rating is still verified
local function countRating(o)
	local t = tally()
	if not t then return true end
	if type(t.pairs) ~= "table" then t.pairs = {} end
	local now = stamp()
	local cutoff = now - 7 * 86400
	for k, v in pairs(t.pairs) do
		if type(v) ~= "number" or v < cutoff then t.pairs[k] = nil end
	end
	local mageKey = W.Key(W.Me())
	if type(mageKey) ~= "string" or mageKey == "" or type(o.buyer) ~= "string" or o.buyer == "" then return true end
	local pair = mageKey .. "|" .. o.buyer
	local prev = t.pairs[pair]
	if type(prev) == "number" and dayOf(prev) == dayOf(now) then return false end
	t.pairs[pair] = now
	return true
end

local function heardT(msg, sender)
	local o = Eats.Order(msg.id)
	if not (o and o.role == "mage" and o.state == "delivered" and o.buyer == sender.key) or rated[o.id] then return end
	rated[o.id] = msg.stars
	if countRating(o) then
		bump("rated")
		bump("stars", msg.stars)
	end
	if pending[o.id] and not verified[o.id] then
		verified[o.id], pending[o.id] = true, nil
		bump("verified")
	end
end

-- the Mage's accepted order a refused trade was about: the open (or just closed) window with that order's buyer, else
-- the order whose buyer is the target (a trade the game refused before a window opened); never another order
local function refusedOrder()
	local wt = watch
	if wt then return wt.role == "mage" and wt.id or nil end
	local f = W.Plain(rawget(_G, "UnitName"))
	if type(f) ~= "function" then return nil end
	local ok, name, realm = pcall(f, "target")
	name, realm = ok and W.Plain(name) or nil, ok and W.Plain(realm) or nil
	if type(name) ~= "string" or name == "" then return nil end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	local key = W.Key(name)
	for _, o in ipairs(Eats.Offers()) do
		if o.state == "accepted" and o.buyer == key then return o.id end
	end
	return nil
end

-- the game refused a trade while the Mage has an accepted order (design U8): noted for the order of that trade
local function onError(_, msg)
	msg = W.Plain(msg)
	if type(msg) ~= "string" or msg == "" then return end
	local hit = false
	for _, name in ipairs(REFUSALS) do
		local s = W.Plain(rawget(_G, name))
		if type(s) == "string" and s == msg then hit = true break end
	end
	if not hit then return end
	local id = refusedOrder()
	if not id then return end
	refused[id] = true
	W.Fire("EATS", "trade")
end

local function on(event, fn)
	W.On(event, function(...)
		if Eats.IsOn() then Eats.Safe("handover " .. event, fn, ...) end
	end)
end
on("TRADE_SHOW", onShow)
on("TRADE_CLOSED", onClosed)
on("TRADE_REQUEST_CANCEL", onCancel)
on("TRADE_PLAYER_ITEM_CHANGED", function()
	onGoods()
	if watch and watch.role == "mage" then W.Fire("EATS", "trade") end
end)
on("TRADE_TARGET_ITEM_CHANGED", function()
	onGoods()
	if watch and watch.role == "buyer" then
		Eats.TradeWarning(watch.id)
		W.Fire("EATS", "trade")
	end
end)
on("TRADE_ACCEPT_UPDATE", onAccept)
on("UI_INFO_MESSAGE", onInfo)
on("BAG_UPDATE_DELAYED", check)
on("UI_ERROR_MESSAGE", onError)
Eats.On("g", heardG)
Eats.On("t", heardT)
Mod.heardG, Mod.heardT, Mod.check = heardG, heardT, check

-- the Mage's own delivered count (any proof), once per order
W.Listen("EATS", function(what, id)
	if what ~= "delivered" then return end
	Eats.Safe("handover-tally", function()
		local o = Eats.Order(id)
		if o and o.role == "mage" then bump("delivered") end
	end)
end)
