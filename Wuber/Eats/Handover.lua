-- Module: Eats.Handover
-- Purpose: Wuber Eats (2.6.0): the hand-over of an accepted order, by hand. The Mage right-clicks the buyer's portrait and
--   opens the trade; (3.0.0) Wuber puts the ordered conjured stacks into the Mage's side, once for each window, and what it
--   could not put in goes in at a click (Eats.FillTrade); the buyer types the fee (Wuber never touches the money box:
--   SetTradeMoney is forbidden in this client); both press Trade. While the window is open the rows the trade can read are ticked off (Eats.TradeTicks). The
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
--   Eats.GotIt, Eats.Refused, Eats.ClearRefused, Eats.Seen, Eats.Rate, Eats.Rated, Eats.Tally, Eats.TAGS,
--   Eats.CanFill, Eats.FillTrade
-- Internals: REFUSALS, watch, other, seen, rated, refused, verified, pending, clock, stamp, dayOf, tally, bump, mine, conjured,
--   partner, targetKey, orderWith, known, notMyMage, onShow, goods, onGoods, onAccept, prove, onInfo, check, onClosed, onBags, onError,
--   refusedOrder, proveBuyer, proveMage, heardG, countRating, heardT, slotItem,
--   BY_ITSELF, BY_CLICK, CALLS, NO_BAGS, fill, game, handsThere, held, stacks, lacking, buyerLevel, nextStack, fillOrder, arrived, dropLate,
--   endFill, place, pick, unpick, putIn, go, later, fillStep, newFill, fillSoon
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Order
-- Later: UI.Eats.Handover (the Mage's hand-over on the console, the buyer's strip and the stars), Eats.Titles (reads
--   Eats.Tally().verified), Net.Rides (W.RideTrader, W.RideActive), Drive.Core (DR.IsCrewKey, DR.customers), UI.Toasts (UI.Toast)
-- Events: listens TRADE_SHOW, TRADE_CLOSED, TRADE_REQUEST_CANCEL, TRADE_PLAYER_ITEM_CHANGED, TRADE_TARGET_ITEM_CHANGED,
--   TRADE_ACCEPT_UPDATE, BAG_UPDATE_DELAYED, UI_INFO_MESSAGE, UI_ERROR_MESSAGE, Listen
--   EATS; fires EATS ("trade": the trade window, its ticks or a refusal changed; "tally")
-- Standalone: no
-- Test: tests/eats/handover_test.lua
-- Also tested in: tests/v3_slots_eats/fill_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Handover", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Order" })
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
local seen = {}      -- id -> "trade" | "buyer": this client saw the delivery (session only)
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
	return W.Lf("Type %s", W.MoneyShown(o.fee)) -- drawn by a T.Para line (wraps; the card grows)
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
local function partner() return W.Key(W.UnitName("NPC")) end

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

local fillSoon -- (below: the goods go in)
local function onShow()
	local key = partner()
	local o = orderWith(key)
	local was = watch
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
	watch = { id = o.id, role = o.role, before = conjured(), filled = was and was.id == o.id and not was.closedAt and was.filled or nil }
	fillSoon(watch)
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
	if wt.goods == false then return end
	wt.complete = true
	if wt.closedAt then prove(wt) end
end

-- after the window closed: the conjured count moved the right way = the delivery (the extra check),
-- only after an Accept was seen (TRADE_ACCEPT_UPDATE; the first accepter on the real client only ever sees (1, 0),
-- never (1, 1)) and no cancel arrived (TRADE_REQUEST_CANCEL / ERR_TRADE_CANCELLED)
local function check()
	local wt = watch
	if not (wt and wt.closedAt) then return end
	if clock() - wt.closedAt > Eats.TUNE.proofWait then
		W.Log("eats.trade-not-proven", wt.cancelled and "cancelled" or not wt.accepted and "nobody-accepted" or "my-bags-did-not-change")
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
	if not o then return nil end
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

---------------------------------------------------------------------------
-- (3.0.0) The ordered goods go into the open trade by themselves: only the Mage's own conjured stacks, only for the buyer of the accepted
-- order, once for each trade window. One stack at a time, and the next when the window shows it. What is missing after that has a button
-- (Eats.CanFill, Eats.FillTrade), which puts all of it in inside the player's own click. No gold, no Trade button, no window opened.
---------------------------------------------------------------------------
Eats.TUNE.fillStart = 0.3 -- s after the trade opened
Eats.TUNE.fillStep = 0.2  -- s between two stacks: the bag needs a moment to lock the one that went
Eats.TUNE.fillWait = 2    -- s in which a stack must show in the window
Eats.TUNE.fillTries = 3   -- so many tries that brought nothing, and it is over for this window

-- the two ways, by their names for W.Try: what the game refuses is kept for its build, each way for itself
local BY_ITSELF, BY_CLICK = "trade-item", "trade-item-click"
local fill = nil -- the filling under way: { watch, left = { units by row }, taken = { bag slots used }, pending = { [trade slot] = stack }, fails, late }

-- the calls it takes, of the bags and of the hand; without one of them nothing goes in by itself and there is no button
local CALLS = {
	slots = function(bags) return bags.GetContainerNumSlots end,
	info = function(bags) return bags.GetContainerItemInfo end,
	take = function(bags) return bags.PickupContainerItem end,
	full = function() return rawget(_G, "CursorHasItem") end,
	holds = function() return rawget(_G, "GetCursorInfo") end,
	clear = function() return rawget(_G, "ClearCursor") end,
	put = function() return rawget(_G, "ClickTradeButton") end,
	shown = function() return rawget(_G, "GetTradePlayerItemInfo") end,
}
local NO_BAGS = {}
local function game(name)
	local bags = W.Plain(rawget(_G, "C_Container"))
	local f = W.Plain(CALLS[name](type(bags) == "table" and bags or NO_BAGS))
	return type(f) == "function" and f or nil
end
local function handsThere()
	for name in pairs(CALLS) do if not game(name) then return false end end
	return true
end

-- something is on the cursor: an item, a spell, money (an answer that cannot be read counts as yes: hands off). And the id of an item
local function held()
	local ok, raw = pcall(game("full") or error)
	local yes = ok and W.Plain(raw) or nil
	if not ok or raw ~= nil and W.Plain(raw) == nil then return true end
	local fine, kind, id = pcall(game("holds") or error)
	if not fine then return true end
	return yes == true or yes == 1 or kind ~= nil, W.Plain(kind) == "item" and W.Num(id) or nil
end

-- the conjured stacks in the bags that are not locked: { bag, slot, id, kind, count }
local function stacks(taken)
	local out = {}
	local slots, info = game("slots"), game("info")
	for bag = 0, W.Num(rawget(_G, "NUM_BAG_SLOTS")) or 4 do
		local ok, n = pcall(slots, bag)
		for slot = 1, ok and W.Num(n) or 0 do
			local fine, it = pcall(info, bag, slot)
			it = fine and W.Plain(it) or nil
			if type(it) == "table" and not taken[bag .. "-" .. slot] then
				local id, count = W.Num(it.itemID), W.Num(it.stackCount)
				local kind = id and Eats.IsConjured(id)
				if kind and count and count > 0 and W.Plain(it.isLocked) == false then
					out[#out + 1] = { bag = bag, slot = slot, id = id, kind = kind, count = count }
				end
			end
		end
	end
	return out
end

-- what the Mage's side of the window lacks of the order: { [row] = units }, and its empty slots; nil when it cannot be read
local function lacking(o)
	local infoFn, linkFn = game("shown"), W.Plain(rawget(_G, "GetTradePlayerItemLink"))
	local units, free, haveKind, haveId = {}, {}, { water = 0, food = 0 }, {}
	local ok = pcall(function()
		for slot = 1, Eats.EATS.MAX_STACKS do
			if infoFn(slot) == nil then free[#free + 1] = slot end
			local kind, id, count = slotItem(slot, infoFn, linkFn)
			if kind then
				haveKind[kind] = haveKind[kind] + count
				haveId[id] = (haveId[id] or 0) + count
			end
		end
	end)
	if not ok then return nil end
	-- the rows with an item of their own first, then "any water" and "any food" from the rest (as Eats.TradeTicks)
	for _, ranked in ipairs({ true, false }) do
		for i, r in ipairs(o.rows or {}) do
			if (type(r.item) == "number") == ranked then
				local kind = r.item == "w" and "water" or r.item == "f" and "food" or Eats.IsConjured(r.item)
				local need = (tonumber(r.stacks) or 0) * (tonumber(Eats.TUNE.stackSize) or 20)
				local have = kind and math.max(0, math.min(need, ranked and haveId[r.item] or not ranked and haveKind[kind] or 0)) or 0
				if kind then
					haveKind[kind] = haveKind[kind] - have
					if ranked and have > 0 then haveId[r.item] = haveId[r.item] - have end
				end
				units[i] = kind and need - have or 0
			end
		end
	end
	return units, free
end

-- the buyer's level: the order says it, else the game does while the trade is open; nil: nobody knows
local function buyerLevel(o)
	if type(o.level) == "number" then return o.level end
	local f = W.Plain(rawget(_G, "UnitLevel"))
	local ok, lv = pcall(f or error, "NPC")
	lv = ok and W.Num(lv) or nil
	return lv and lv > 0 and lv or nil
end

-- The next stack to put in, the empty slot for it and the row it is for; nil: nothing is missing, or the bags have nothing that fits. Full
-- stacks first, then the order's rows as they stand, then the best rank the buyer can use (level unknown: the plainest, which anybody
-- can). Never more than was ordered: no stack is split, so a rest smaller than any stack is left to the Mage.
local function nextStack(o, f)
	local units, free = lacking(o)
	if not units then return nil end
	local slot
	for _, n in ipairs(free) do if not f.pending[n] then slot = slot or n end end
	if not slot then return nil end
	local level, size = buyerLevel(o), tonumber(Eats.TUNE.stackSize) or 20
	local best, top, row = nil, 0, nil
	for _, s in ipairs(stacks(f.taken)) do
		local rank, needs = Eats.RankOf(s.id), Eats.MinLevel(s.id)
		for i, r in ipairs(o.rows) do
			local want = units[i]
			for _, p in pairs(f.pending) do if p.row == i then want = want - p.count end end
			if f.left then want = math.min(want, f.left[i]) end
			local mine = r.item == s.id
			local any = (r.item == "w" and s.kind == "water" or r.item == "f" and s.kind == "food") and (not level or needs and needs <= level)
			if (mine or any) and s.count <= want then
				local score = (s.count >= size and 1e6 or 0) + (100 - i) * 1e4 + (level and rank or 8 - rank) * 1000 + math.min(s.count, 999)
				if score > top then best, top, row = s, score, i end
			end
		end
	end
	return best, slot, row
end

-- the order this window is for, while it is still open with its buyer and wants its goods, else nil
local function fillOrder(wt)
	if not (wt and watch == wt and wt.role == "mage" and not wt.closedAt and Eats.IsOn()) then return nil end
	local o = Eats.Order(wt.id)
	if not (o and o.state == "accepted" and partner() == o.buyer) then return nil end
	return o
end

-- the stacks on their way that the window shows by now; false when it cannot be read
local function arrived(f)
	local infoFn = game("shown")
	for slot in pairs(f.pending) do
		local ok, name = pcall(infoFn or error, slot)
		if not ok then return false end
		if name ~= nil then f.pending[slot], f.came = nil, f.came + 1 end
	end
	return true
end

-- (an item that came to the cursor after we had looked: back into its bag)
local function dropLate(f)
	local _, id = held()
	if f.late and id == f.late then pcall(game("clear")) end
	f.late = nil
end

local function endFill(f, why)
	if fill ~= f then return end
	fill = nil
	if f.late then W.After(Eats.TUNE.fillStep, function() Eats.Safe("trade-fill", dropLate, f) end) end
	W.Log("eats.goods-in", "ended-" .. why, nil, f.came)
	W.Fire("EATS", "trade")
end

-- The placing itself: each { bag, slot, to } of the list goes from its bag slot into the trade slot "to", one after the other, and nothing of
-- it stays on the cursor. The cursor must be empty before. It stops at the first that does not go.
-- -> how many left the cursor for the window; false when the game said no; and whether the next came to no hand at all (it may come late)
local function place(cap, list)
	local put, empty = 0, false
	local ran = W.Try(cap, function()
		for _, s in ipairs(list) do
			game("take")(s.bag, s.slot)
			empty = not held()
			if empty then return end
			game("put")(s.to)
			if held() then return end
			put = put + 1
		end
	end)
	if held() then
		pcall(game("clear"))
		empty = false
	end
	return put, ran, empty or not ran and put == 0
end

-- the next stack of the order, counted as on its way; nil: nothing more to put in
local function pick(o, f)
	local s, slot, row = nextStack(o, f)
	if not s then return nil end
	s.to = slot
	f.pending[slot] = { row = row, count = s.count, at = clock(), key = s.bag .. "-" .. s.slot }
	f.taken[s.bag .. "-" .. s.slot] = true
	f.left[row] = f.left[row] - s.count
	return s
end
-- a stack that did not get there: to be put in again
local function unpick(f, slot)
	local p = f.pending[slot]
	if not p then return end
	f.pending[slot], f.taken[p.key] = nil, nil
	f.left[p.row] = f.left[p.row] + p.count
end

-- place these picked stacks. false: the game said no
local function putIn(f, cap, list)
	local put, ran, empty = place(cap, list)
	for i = put + 1, #list do unpick(f, list[i].to) end
	if put < #list then
		f.fails = f.fails + 1
		if empty then f.late = list[put + 1].id end
	end
	return ran and true or false
end

local fillStep -- (below)
local function go(f) if not Eats.Safe("trade-fill", fillStep, f) and fill == f then fill = nil end end
local function later(f, wait) W.After(wait, function() go(f) end) end
fillStep = function(f)
	if fill ~= f then return end
	local o = fillOrder(f.watch)
	if not o or f.watch.mine == 1 or not arrived(f) then return endFill(f, "over") end -- (mine: the Mage has pressed Trade, so it is right as it is)
	dropLate(f)
	local waits = false
	for slot, p in pairs(f.pending) do
		if clock() - p.at >= Eats.TUNE.fillWait then
			unpick(f, slot)
			f.fails = f.fails + 1
		else waits = true end
	end
	if f.fails >= Eats.TUNE.fillTries then return endFill(f, "did-not-go") end
	if waits then return later(f, Eats.TUNE.fillStep) end
	if W.IsBlocked(BY_ITSELF) then return endFill(f, "refused") end
	if W.InCombat() then
		if not f.held then
			f.held = true
			W.AfterCombat(function()
				f.held = nil
				go(f)
			end)
		end
		return
	end
	if held() then -- (the player's own hand is full: theirs to put down)
		f.fails = f.fails + 1
	else
		local s = pick(o, f)
		if not s then return endFill(f, "done") end
		if not putIn(f, BY_ITSELF, { s }) then return endFill(f, "refused") end
	end
	later(f, Eats.TUNE.fillStep)
end

-- (what is still to come is counted once, when it starts: a stack the player takes out again is not put back)
local function newFill(wt)
	local o = fillOrder(wt)
	local units = o and handsThere() and lacking(o) or nil
	if not units then return nil end
	fill = { watch = wt, left = units, taken = {}, pending = {}, fails = 0, came = 0 }
	return fill, o
end

-- Eats.CanFill(id) -> true while the trade with that order's buyer lacks something the bags hold and nothing is being put in just now
function Eats.CanFill(id)
	local wt = watch
	if fill or not wt or wt.id ~= id or W.IsBlocked(BY_CLICK) or not handsThere() then return false end
	local o = fillOrder(wt)
	return o ~= nil and nextStack(o, { taken = {}, pending = {} }) ~= nil
end

-- Eats.FillTrade(id) -> true: the Mage's own click puts in what is missing, all of it inside that click (the game may want one for each call)
function Eats.FillTrade(id)
	if W.InCombat() then return false, "combat" end
	if not Eats.CanFill(id) or held() then return false, "nothing" end
	local f, o = newFill(watch)
	if not f then return false, "nothing" end
	local list = {}
	for i = 1, Eats.EATS.MAX_STACKS do list[i] = pick(o, f) end
	putIn(f, BY_CLICK, list)
	if next(f.pending) == nil and W.IsBlocked(BY_CLICK) then
		endFill(f, "refused")
		return false, "refused"
	end
	later(f, Eats.TUNE.fillStep)
	return true
end

-- the trade opened: once for each window
fillSoon = function(wt)
	if wt.role ~= "mage" or wt.filled then return end
	wt.filled = true
	if W.IsBlocked(BY_ITSELF) then return end
	local f = newFill(wt)
	if f then later(f, Eats.TUNE.fillStart) end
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
	if not (wt and wt.id == id and wt.role == "buyer" and not wt.closedAt) then return nil end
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

-- Eats.ActiveOrder() -> the Mage's accepted order to focus on: open trade's order, else targeted buyer's, else oldest
function Eats.ActiveOrder()
	local wt = watch
	if wt and wt.role == "mage" and not wt.closedAt then
		local o = Eats.Order(wt.id)
		if o and o.state == "accepted" then return o end
	end
	local tk = targetKey()
	local oldest = nil
	for _, o in ipairs(Eats.Offers()) do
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
	local own = wt and wt.role == "mage" and wt.id or nil
	if wt and not wt.closedAt then return own end
	-- (a window that has just closed: its order, but for a buyer who is the target now)
	local f = W.Plain(rawget(_G, "UnitName"))
	if type(f) ~= "function" then return own end
	local ok, name, realm = pcall(f, "target")
	name, realm = ok and W.Plain(name) or nil, ok and W.Plain(realm) or nil
	if type(name) ~= "string" or name == "" then return own end
	if type(realm) == "string" and realm ~= "" then name = name .. "-" .. realm end
	local key = W.Key(name)
	for _, o in ipairs(Eats.Offers()) do
		if o.state == "accepted" and o.buyer == key then return o.id end
	end
	return own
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
	if watch then watch.accepted = false end -- (3.0.0) refused: what leaves the bags now was not handed over (pressed Trade again: onAccept)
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
	if fill then arrived(fill) end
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
