-- Module: Eats.Order
-- Purpose: Wuber Eats (2.6.0): one order on both sides, as a state machine over the o a d x messages of Eats.Net. The
--   buyer orders from a Mage it heard (Eats.PlaceOrder: the o message carries the zone's map id only, never a position),
--   the Mage sees the offer (Eats.Offers) and accepts or declines; no answer in EATS.ANSWER_WAIT is "No answer from this
--   Mage"; either side cancels (x); Eats switched off on either side cancels politely; the limits of EATS (one live order
--   per buyer, CANCEL_WAIT after the buyer's own cancel (Eats.WaitLeft), ORDERS_PER_10MIN, WAITING_PER_MAGE) and the "Orders aren't
--   getting through" line after SILENT_MAGES silent Mages (design U2: nothing is ever resent). The stock of an accepted
--   order is set aside (Eats.Reserved). The can't-reach choices are the Mage's only (Eats.CantReachChoices): Try again,
--   Hand over to another Mage, Cancel. Nothing ever asks the buyer to move.
-- API: Eats.PlaceOrder, Eats.AcceptOrder, Eats.DeclineOrder, Eats.CancelOrder, Eats.Order, Eats.MyOrder, Eats.Offers,
--   Eats.WaitLeft, Eats.MarkDelivered, Eats.Silent, Eats.SilentText, Eats.StatusText, Eats.OfferText, Eats.RowsText, Eats.Reserved,
--   Eats.CantReachChoices, Eats.IsResting, Eats.SetBuyerResting, Eats.BuyerInGroup, Eats.SCROLL_ITEM_ID, Eats.HasScrollReady,
--   Eats.HasScrollAfterLanding, Eats.ScrollState, Eats.SetMageScroll, Eats.BUYER_WORDS, Eats.ORDER_WORDS
-- Internals: WORDS, BUYER_KEYS, LIVE, orders, sent, silent, silentN, lastCancelAt, unanswered, answered, newId, clock, copy, live,
--   isLive, prune, finish, toast, asks, askOf, tookBack, refusals, refusalsOf, myZone, myResting, restBool, onTaxi, scrollCooldownLeft, scrollValOf, zoneName, polite, answerUnknown, noteHeard, needStacks, bagCount, otherReserved, haveStock,
--   heardO, heardA, heardD, heardX, heardOther, ENDED, tellEnded, passOn, buyerBounced, timeoutAnswer, timeoutOrder, eatsOff, offerRowsText
-- Uses: Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage
-- Later: UI.Eats.Card (Eats.OpenMage), UI.Eats.Shop (the buyer's list, sheet and status; the Mage's offers), Eats.Handover (MarkDelivered),
--   Eats.Track (positions after "accepted", stop on "ended"), Eats.Titles (listens for "delivered")
-- Events: listens Listen EATS; fires EATS ("order": any order changed; "offer", id: a new offer for the Mage;
--   "accepted", id; "ended", id, why; "delivered", id, how; "silent")
-- Standalone: no
-- Test: tests/eats/order_flow_test.lua
-- From: new in Wuber 2.6.0
--
-- THE CONTRACT for later Eats work (E4 hand-over, E5 positions and titles):
--   Eats.Order(id) -> a copy of the order, or nil: { id, role ("buyer" | "mage"), buyer (key), mage (key), buyerName,
--     mageName, rows ({ { item = id | "w" | "f", stacks } }), fee (copper), map (the buyer's zone map id), state,
--     at, acceptedAt (GetTime() of the accept, nil before), buyerResting (true/false/nil on the Mage's side),
--     mageScroll (true/"landing"/false when accepted, nil before) }.
--     state: "waiting" or "accepted" (live), else ended: "declined", "busy", "stock", "noanswer", "cancelled" (the
--     buyer's own cancel), "mcancel" (the Mage cancelled), "bcancel" (the buyer cancelled, seen by the Mage), "off",
--     "reach", "handover", "timeout", "delivered", "gone" (2.8.2, the buyer's side: the game said the Mage is offline).
--   W.Fire("EATS", "accepted", id) on both sides when the order is accepted.
--   W.Fire("EATS", "ended", id, why) on both sides once, when a live order ends (why = its end state, "delivered" too).
--   Eats.MarkDelivered(id, how) -> true once per accepted order id: state "delivered", W.Fire("EATS", "delivered", id,
--     how), then "ended". false for an unknown id, an order not accepted, or a second call.
-- Orders live in memory only: nothing about an order is saved. After a /reload an open order is not restored; the next
-- message the other side sends about it is answered with a cancel (x c), so that side ends it with its usual line.
-- (2.8.2) The Mage logged out: the game answers the buyer's next whisper to her (the order's positions go every
-- Eats.TUNE.trackRepeat s at least) with "No player named"; the order ends there ("gone"), her row goes, and the buyer
-- can order from another Mage at once. A Mage who lets Eats.TUNE.missedOff orders in a row run out (EATS.ANSWER_WAIT, no
-- answer) has Delivering switched off, with a chat line and a toast saying so.
-- (2.9.9) An order the buyer takes back sooner than Eats.TUNE.missedAfter s was not missed, whatever word it is taken back with.
-- Nor is one that runs out while she is in a fight.
-- The Mage's own Wuber keeps the buyer's limit as well (ORDERS_PER_10MIN, over Eats.TUNE.asksIn s of her clock: a whisper may
-- wait a little on its way): the order over it is answered "busy", and she hears nothing of it. The last of her
-- WAITING_PER_MAGE places is for a buyer who did not take an order back here, or let one run out, in that time.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Order", { "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Mage" })
if not Eats.ENABLED then return end
local EATS = Eats.EATS

Eats.TUNE.orderMax = 1800  -- an accepted order ends by itself after this many seconds ("The order ran out of time")
Eats.TUNE.stackSize = 20   -- conjured food and water stack to 20 (design section 1)
Eats.TUNE.answeredMax = 20 -- unknown order ids answered with a cancel, at most this many remembered
Eats.TUNE.answeredEach = 3 -- (3.0.0) ... and at most this many from one player
Eats.TUNE.endHeard = 5     -- (3.0.0) s after an order ended in which the other side's positions may still be on their way
Eats.TUNE.buyerGone = 20   -- (3.0.0) the Mage: the buyer's name bounced twice this many seconds apart, and not a word of theirs since the first: gone
Eats.TUNE.forget = 600     -- an ended order is forgotten this many seconds after it ended
Eats.TUNE.missedOff = 2    -- (2.8.2) orders in a row a Mage lets run out before Delivering goes off
Eats.TUNE.missedAfter = EATS.ANSWER_WAIT - 10 -- (2.9.9) an offer that stood this long and got no answer is one she missed
Eats.TUNE.asksIn = 570     -- (2.9.9) s: the 10 minutes of ORDERS_PER_10MIN on the Mage's clock, less what a whisper may be late
Eats.TUNE.refusalsMax = 6  -- (3.0.0) "busy" answers to one buyer in that time: more than their own Wuber can ask for (ORDERS_PER_10MIN)
Eats.TUNE.refusalsAll = 10 -- (3.0.0) ... and to all buyers together in 10 s: her own messages wait behind them
Eats.SCROLL_ITEM_ID = 213548 -- Scroll of Liminal Passage
Eats.TUNE.scrollLandingWindow = 120 -- max seconds remaining on scroll cooldown while flying to count as ready after landing

-- every line the buyer can see about an order (the never-move rule: tests/eats/never_move_test.lua reads BUYER_KEYS)
local WORDS = W.LWords(function() return {
	noanswer = W.L["No answer from this Mage"], -- drawn by the card's T.Para status line (wraps; the card grows)
	silent = W.L["Orders aren't getting through on this client"], -- drawn by a T.Para line (wraps; the card grows)
	off = W.L["Your Mage switched Eats off"], -- drawn by the card's T.Para status line (wraps; the card grows)
	cancelled = W.L["Order cancelled"], -- drawn by the card's T.Para status line (wraps; the card grows)
	mcancel = W.L["Your Mage cancelled the order"], -- drawn by the card's T.Para status line (wraps; the card grows)
	reach = W.L["Your Mage couldn't reach you. The order ended."], -- drawn by the card's T.Para status line (wraps; the card grows)
	handover = W.L["Your Mage handed the order back. Choose another Mage."], -- drawn by the card's T.Para status line (wraps; the card grows)
	timeout = W.L["The order ran out of time"], -- drawn by a T.Para status line (wraps; the card or console grows)
	delivered = W.L["Delivered"], -- drawn by a T.Para status line (wraps; the card or console grows)
	gone = W.L["Your Mage went offline. The order ended."], -- (2.8.2) drawn by the card's T.Para status line (wraps; the card grows)
	bcancel = W.L["The buyer cancelled the order"], -- drawn by the console's T.Para offer line (wraps; the console grows)
	mageAccepted = W.L["Accepted. The buyer is waiting for you."], -- drawn by the console's T.Para offer line (wraps)
	tryAgain = W.L["Try again"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	handOver = W.L["Hand over to another Mage"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
	cancel = W.L["Cancel"], -- drawn on a full-width T.Pill (T.Box: grows, then wraps)
} end)
Eats.ORDER_WORDS = WORDS

-- the English keys of every buyer line (the order lines above, the card's and the shop's), for the never-move test
local BUYER_KEYS = { "No answer from this Mage", "Your orders aren't getting through. Try again soon.",
	"Your Mage switched Eats off", "Order cancelled", "Your Mage cancelled the order",
	"Your Mage couldn't reach you. The order ended.", "Your Mage handed the order back. Choose another Mage.",
	"The order ran out of time", "Delivered", "Waiting for %s to answer", "%s accepted. Your Mage is on the way.",
	"%s declined the order", "%s is busy right now", "%s is out of stock", "Thirsty? A Mage can bring it.",
	"%d Mage delivering", "%d Mages delivering", "No Mages are delivering right now", "In your zone", "Rank %d",
	"Your Mage comes to you. Your spot is shared with them until the order ends.", "Up to 6 stacks (one trade)",
	"Add a stack", "Take a stack off", "Order", "Change Mage", "Try the next Mage", "Back", "Cancel", "After combat", "You already have an order",
	"Wait %d s before ordering again", "Paused: in an instance", "Too many orders. Try again in a few minutes.",
	"The game didn't say which zone you're in", "That Mage isn't delivering any more", "Details",
	"Deliver as a Mage", "Wuber Eats is on.", "Mages deliver conjured water and food to you.",
	"Water", "Food", "%s \194\183 level %d+", "Best for your level", "Ready now", "Made to order",
	"This Mage hasn't said what they can make.", "This Mage's best", "Stronger", "Weaker",
	"Check the trade: %s needs level %d.", "You ordered %s.", "Don't pay this trade: pay %s.", "Your Mage went offline. The order ended.",
	"Faster delivery: wait at an Inn or in a city.", "You're at an Inn: your Mage can reach you fast.",
	"Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready." }
Eats.BUYER_WORDS = BUYER_KEYS

local LIVE = { waiting = true, accepted = true }
local orders = {}           -- id -> order (both roles; memory only)
local sent = {}             -- GetTime() of each order this buyer sent (the 10-minute limit)
local silent, silentN = {}, 0 -- Mage keys that never answered this session, and how many
local lastCancelAt = nil    -- GetTime() of the buyer's own last cancel of an order that had its yes
local unanswered = {}       -- Mage key -> GetTime() of the buyer's own cancel of an order she had not answered yet
local answered, answeredN = {}, 0 -- unknown ids already answered with a cancel: { at, by = who asked }
local missed = 0            -- (2.8.2) the Mage's offers in a row that ran out with no answer
local asks = {}             -- (2.9.9) the Mage: buyer key -> { times of the offers put in front of her; back = when the last was taken back }
local refusals = {}         -- (3.0.0) the Mage: buyer key -> { times she told them no by herself }
local refusedNow = { at = -100, n = 0 } -- (3.0.0) ... and how many to all of them since `at` (Eats.TUNE.refusalsAll)

local function clock() return W.Num(GetTime and GetTime()) or 0 end
local function isLive(o) return o ~= nil and LIVE[o.state] == true end
-- a message of any kind (beacon, accept, track) from the Mage of this buyer's live order: the time is kept on that order (o.heardAt), so it goes with the order
local function noteHeard(sender)
	if not (sender and sender.key) then return end
	for _, o in pairs(orders) do
		if o.role == "buyer" and o.mage == sender.key and isLive(o) then o.heardAt = clock() end
	end
end

-- (2.9.9) the Mage: what this buyer asked of her lately (the old times go), nil: nothing
local function askOf(key)
	local a, t = asks[key], clock()
	if not a then return nil end
	while a[1] and t - a[1] >= Eats.TUNE.asksIn do table.remove(a, 1) end
	if a.back and t - a.back >= Eats.TUNE.asksIn then a.back = nil end
	if not a[1] and not a.back then asks[key] = nil return nil end
	return a
end
local function tookBack(key)
	asks[key] = askOf(key) or {}
	asks[key].back = clock()
end

-- (3.0.0) the Mage: when she told this buyer "busy" (or full, out of stock) lately, nil: never
local function refusalsOf(key)
	local list, t = refusals[key], clock()
	while list and list[1] and t - list[1] >= Eats.TUNE.asksIn do table.remove(list, 1) end
	if list and not list[1] then refusals[key] = nil return nil end
	return list
end

-- ended orders are forgotten after Eats.TUNE.forget seconds (memory only; the buyer's latest one stays for the status)
local function prune()
	local t, latest = W.Num(GetTime and GetTime()) or 0, nil
	for _, o in pairs(orders) do if o.role == "buyer" and (not latest or o.at > latest.at) then latest = o end end
	for id, o in pairs(orders) do
		if not LIVE[o.state] and o ~= latest and t - (o.endedAt or o.at) > Eats.TUNE.forget then orders[id] = nil end
	end
	for key in pairs(asks) do askOf(key) end
	for key in pairs(refusals) do refusalsOf(key) end
end

-- six random letters and digits (the wire's order id)
local function newId()
	local chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	for _ = 1, 10 do
		local out = {}
		for i = 1, 6 do
			local k = math.random(1, #chars)
			out[i] = chars:sub(k, k)
		end
		local id = table.concat(out)
		if not orders[id] then return id end
	end
	return nil
end

local function copy(o)
	if not o then return nil end
	local rows = {}
	for i, r in ipairs(o.rows or {}) do rows[i] = { item = r.item, stacks = r.stacks } end
	return { id = o.id, role = o.role, buyer = o.buyer, mage = o.mage, buyerName = o.buyerName, mageName = o.mageName,
		rows = rows, fee = o.fee, map = o.map, level = o.level, buyerResting = o.buyerResting, mageScroll = o.mageScroll,
		state = o.state, at = o.at, acceptedAt = o.acceptedAt }
end

function Eats.Order(id)
	return copy(orders[W.Plain(id) or ""])
end

-- true when this client is resting (at an Inn or in a city); false if unavailable, errored, or secret
local function myResting()
	local fn = rawget(_G, "IsResting")
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and W.Plain(yes) == true
end
Eats.IsResting = myResting

local function restBool(v)
	if v == 1 then return true end
	if v == 0 then return false end
	return nil
end

-- updates o.buyerResting on a Mage's live order when "w" carries msg.rest; fires EATS "order" on change
function Eats.SetBuyerResting(id, val)
	local o = orders[W.Plain(id) or ""]
	if not (o and o.role == "mage" and isLive(o)) then return false end
	local b
	if val == true or val == 1 then b = true
	elseif val == false or val == 0 then b = false
	else return false end
	if o.buyerResting == b then return false end
	o.buyerResting = b
	W.Fire("EATS", "order")
	return true
end

-- true when o.buyer matches any party1..party4 or raid1..raid40 member
function Eats.BuyerInGroup(o)
	if type(o) ~= "table" or not o.buyer then return false end
	return W.InGroupWith(o.buyer) == true
end

-- tri-state taxi check: true (confirmed plain true), false (not present or confirmed plain false/nil), nil (errored, secret, or non-boolean)
local function onTaxi()
	local fn = W.Plain(rawget(_G, "UnitOnTaxi"))
	if type(fn) ~= "function" then return false end
	local ok, v = pcall(fn, "player")
	if not ok then return nil end
	local p = W.Plain(v)
	if p == nil then
		if v ~= nil then return nil end
		return false
	end
	if type(p) ~= "boolean" then return nil end
	return p
end

-- strictly fail-closed: seconds left on Scroll of Liminal Passage cooldown (0 when ready), or nil if no scroll / unreadable
local function scrollCooldownLeft()
	local ci = W.Plain(rawget(_G, "C_Item"))
	local getCount = type(ci) == "table" and W.Plain(ci.GetItemCount) or nil
	if type(getCount) ~= "function" then getCount = W.Plain(rawget(_G, "GetItemCount")) end
	if type(getCount) ~= "function" then return nil end
	local okC, count = pcall(getCount, Eats.SCROLL_ITEM_ID)
	count = okC and W.Num(count) or nil
	if not count or count < 1 then return nil end
	local cc = W.Plain(rawget(_G, "C_Container"))
	local getCd = type(cc) == "table" and W.Plain(cc.GetItemCooldown) or nil
	if type(getCd) ~= "function" and type(ci) == "table" then getCd = W.Plain(ci.GetItemCooldown) end
	if type(getCd) ~= "function" then getCd = W.Plain(rawget(_G, "GetItemCooldown")) end
	if type(getCd) ~= "function" then return nil end
	local okCd, start, dur, enable = pcall(getCd, Eats.SCROLL_ITEM_ID)
	if not okCd then return nil end
	start, dur = W.Num(start), W.Num(dur)
	if start == nil or dur == nil then return nil end
	if enable ~= nil then
		local en = W.Plain(enable)
		if en == nil or en == 0 or en == false then return nil end
	end
	local gt = W.Plain(rawget(_G, "GetTime"))
	if type(gt) ~= "function" then return nil end
	local okT, t = pcall(gt)
	t = okT and W.Num(t) or nil
	if t == nil then return nil end
	if start <= 0 or dur <= 1.5 or (start + dur) <= t then return 0 end
	return (start + dur) - t
end

-- strictly fail-closed: true only when not flying (and UnitOnTaxi is readable), the Mage has >= 1 Scroll of Liminal Passage, and cooldown API confirms it is ready
function Eats.HasScrollReady()
	if onTaxi() ~= false then return false end
	return scrollCooldownLeft() == 0
end

-- strictly fail-closed: true only when confirmed flying, scroll count >= 1, cooldown API and GetTime readable, and off cooldown or <= scrollLandingWindow remaining
function Eats.HasScrollAfterLanding()
	if onTaxi() ~= true then return false end
	local left = scrollCooldownLeft()
	return left ~= nil and left <= (Eats.TUNE.scrollLandingWindow or 120)
end

local function scrollValOf(val)
	if val == true or val == 1 then return true end
	if val == "landing" or val == 2 then return "landing" end
	if val == false or val == 0 then return false end
	return nil
end

-- returns (wire, state): 1, true when ready; 2, "landing" when flying and ready within scrollLandingWindow; 0, false otherwise
function Eats.ScrollState()
	if Eats.HasScrollReady() then return 1, true end
	if Eats.HasScrollAfterLanding() then return 2, "landing" end
	return 0, false
end

-- updates o.mageScroll on a live order (buyer or mage) when scroll state changes; fires EATS "order" on change
function Eats.SetMageScroll(id, val)
	local o = orders[W.Plain(id) or ""]
	if not (o and isLive(o)) then return false end
	local s = scrollValOf(val)
	if s == nil then return false end
	if o.mageScroll == s then return false end
	o.mageScroll = s
	W.Fire("EATS", "order")
	return true
end

-- a live order ends: its state, then EATS "ended" once (and "order" for the screens)
local function finish(o, why)
	if not isLive(o) then return end
	W.Log("eats.order-" .. why, "was-" .. tostring(o.state), o.role == "buyer" and o.mage or o.buyer, o.role == "buyer" and "i-buy" or "i-deliver")
	o.state = why
	o.endedAt = clock()
	-- (3.0.0) the buyer: whoever does not answer is not offered again for a while; the beacons of a Mage who is not at the keyboard go on
	if o.role == "buyer" and why == "noanswer" then Eats.ForgetCourier(o.mage, EATS.UNANSWERED_KEEP) end
	W.Fire("EATS", "ended", o.id, why)
	W.Fire("EATS", "order")
end

local function toast(text, kind, now, onClick)
	local ui = W.UI
	if type(ui) == "table" and type(ui.Toast) == "function" then ui.Toast(text, kind, onClick, now) end
end

-- the cancel that goes even while Eats is switching off (Eats.Send refuses then): the same x message, the same outbox
local function polite(target, id, why)
	if not target then return false end -- (3.0.0: said after the error budget too, or the other side waits for nobody)
	return W.SendTo(target, "O", "x", Eats.PROTO, id, why) == true
end

-- this client's zone map id (nil when the game does not say)
local function myZone()
	local ok, m = pcall(W.MyPosition)
	m = ok and W.Plain(m) or nil
	return type(m) == "number" and m >= 1 and m <= 99999 and math.floor(m) or nil
end

-- the game's name of a zone (C_Map.GetMapInfo needs no keys), else nil
function Mod.zoneName(map)
	local cm = W.Plain(rawget(_G, "C_Map"))
	local f = type(cm) == "table" and W.Plain(cm.GetMapInfo) or nil
	if type(f) ~= "function" or not map then return nil end
	local ok, info = pcall(f, map)
	info = ok and W.Plain(info) or nil
	local name = type(info) == "table" and W.Plain(info.name) or nil
	return type(name) == "string" and name ~= "" and name or nil
end

-- how many stacks of each kind the rows ask for
local function needStacks(rows)
	local need = { water = 0, food = 0 }
	for _, r in ipairs(rows or {}) do
		local kind = (r.item == "w" and "water") or (r.item == "f" and "food") or Eats.IsConjured(r.item)
		if kind then need[kind] = need[kind] + r.stacks end
	end
	return need
end

-- Eats.Reserved(kind[, id]) -> the items set aside for accepted orders (the Mage's side)
function Eats.Reserved(kind, id)
	local n = 0
	for _, o in pairs(orders) do
		if o.role == "mage" and o.state == "accepted" then
			if id then
				for _, r in ipairs(o.rows or {}) do
					if r.item == id then n = n + r.stacks * Eats.TUNE.stackSize end
				end
			else
				n = n + (needStacks(o.rows)[kind] or 0) * Eats.TUNE.stackSize
			end
		end
	end
	return n
end

local function bagCount(s, id)
	for _, r in ipairs(s.rows or {}) do if r.id == id then return r.count or 0 end end
	return 0
end

-- items of one id set aside for accepted orders other than skipId
local function otherReserved(id, skipId)
	local n, stack = 0, Eats.TUNE.stackSize or 20
	for _, o in pairs(orders) do
		if o.role == "mage" and o.state == "accepted" and o.id ~= skipId then
			for _, r in ipairs(o.rows or {}) do
				if r.item == id then n = n + r.stacks * stack end
			end
		end
	end
	return n
end

-- the Mage has the rows in the bags (less what is set aside), or ready by hand (design U1); with RANKS on, a row with
-- an id also passes when the Mage can make that rank
local function haveStock(rows)
	local s = Eats.Stock()
	if not Eats.RANKS then
		local need = needStacks(rows)
		for kind, stacks in pairs(need) do
			if stacks > 0 then
				if s.byHand then
					if not Eats.Ready(kind) then return false end
				elseif (s[kind] or 0) - Eats.Reserved(kind) < stacks * Eats.TUNE.stackSize then
					return false
				end
			end
		end
		return true
	end
	local unranked, byId = { water = 0, food = 0 }, {}
	for _, r in ipairs(rows or {}) do
		if r.item == "w" then unranked.water = unranked.water + r.stacks
		elseif r.item == "f" then unranked.food = unranked.food + r.stacks
		else byId[r.item] = (byId[r.item] or 0) + r.stacks end
	end
	for kind, stacks in pairs(unranked) do
		if stacks > 0 then
			if s.byHand then
				if not Eats.Ready(kind) then return false end
			elseif (s[kind] or 0) - Eats.Reserved(kind) < stacks * Eats.TUNE.stackSize then
				return false
			end
		end
	end
	for id, stacks in pairs(byId) do
		local rank, kind = Eats.RankOf(id)
		if not (rank and kind) then return false end
		-- (an order for any water or any food may take stacks of this one too)
		local left = bagCount(s, id) - Eats.Reserved(kind, id)
		if not s.byHand then left = math.min(left, (s[kind] or 0) - Eats.Reserved(kind)) end
		if left < stacks * Eats.TUNE.stackSize then
			local can = Eats.CanMake(kind, true)
			if not (type(can) == "number" and rank <= can) then
				return false
			end
		end
	end
	return true
end

-- a message about an order this client does not know (a /reload lost it): answered once with a cancel
local function answerUnknown(id, sender)
	local t, theirs = clock(), 0
	for k, a in pairs(answered) do -- (what was answered long ago makes room: a Mage plays a whole evening)
		if t - a.at >= Eats.TUNE.forget then answered[k], answeredN = nil, answeredN - 1
		elseif a.by == sender.key then theirs = theirs + 1 end
	end
	if answered[id] or answeredN >= Eats.TUNE.answeredMax or theirs >= Eats.TUNE.answeredEach then return end
	answered[id], answeredN = { at = t, by = sender.key }, answeredN + 1
	Eats.Send(sender.name, "x", { id = id, why = "c" })
end

---------------------------------------------------------------------------
-- The buyer
---------------------------------------------------------------------------

local function courier(key)
	for _, c in ipairs(Eats.Couriers()) do if c.key == key then return c end end
	return nil
end

-- the buyer's live order, else nil
local function live()
	for _, o in pairs(orders) do if o.role == "buyer" and isLive(o) then return o end end
	return nil
end

-- (2.8.2) the Mage let an offer run out (her own timer, or the buyer's "timed out" first): after Eats.TUNE.missedOff
-- in a row Delivering goes off, and she is told why (a chat line and a toast)
local function mageMissed()
	if not Eats.Delivering() then return end -- (2.9.9) she had stopped: nothing is carried over to the next time
	if W.InCombat() then return end -- (2.9.9) in a fight she can neither accept nor decline: not one she missed
	missed = missed + 1
	if missed < Eats.TUNE.missedOff then return end
	local n = missed
	missed = 0
	Eats.SetDelivering(false)
	local line = W.Lf("You missed %d orders in a row, so Delivering is off. Turn it on again when you're back.", n) -- (2.8.2) a chat line and a toast (T.Para: wraps)
	W.Print(line)
	toast(line, "warn", true)
end

local function timeoutAnswer(id)
	local o = orders[id]
	if not (o and o.state == "waiting") then return end
	if o.role == "buyer" then
		Eats.Send(o.mageName, "x", { id = id, why = "t" })
		if not silent[o.mage] then
			silent[o.mage], silentN = true, silentN + 1
			if silentN == EATS.SILENT_MAGES then W.Fire("EATS", "silent") end
		end
		finish(o, "noanswer")
		toast(Eats.StatusText(o), "warn")
	else
		finish(o, "noanswer") -- (the buyer's own timer says so on the buyer's side)
		tookBack(o.buyer)
		mageMissed()
	end
end

local function timeoutOrder(id)
	local o = orders[id]
	if not (o and o.state == "accepted") then return end
	local who = o.role == "buyer" and o.mageName or o.buyerName
	Eats.Send(who, "x", { id = id, why = "t" })
	finish(o, "timeout")
	if o.role == "buyer" then toast(Eats.StatusText(o), "warn") end
end

-- Eats.WaitLeft(mageKey) -> how many seconds this buyer still waits before an order to this Mage goes out, after taking one back; nil: none.
-- An order that had its yes holds up every Mage's, one that nobody had answered only hers: the next Mage can be asked at once.
function Eats.WaitLeft(mageKey)
	local at = math.max(lastCancelAt or -math.huge, unanswered[mageKey] or -math.huge)
	local left = EATS.CANCEL_WAIT - (clock() - at)
	return left > 0 and math.ceil(left) or nil
end

-- Eats.PlaceOrder(mageKey, rows[, limit]) -> id, or nil and why: "off", "combat", "instance" (no Mage gets in there), "mage" (not a courier heard now), "rows"
-- (none, a bad row, over EATS.MAX_STACKS), "live" (one live order already), "wait" (and the seconds left after a
-- cancel), "limit" (EATS.ORDERS_PER_10MIN), "zone" (the game does not say the zone), "fee" (and her
-- fee of now: it is over limit, the copper the buyer has read; no limit: whatever it is), "purse" (and the fee: the buyer
-- has less gold than that), "send"
local function placeOrder(mageKey, rows, limit)
	if not Eats.IsOn() then return nil, "off" end
	if W.InCombat() then return nil, "combat" end
	if W.InInstance() then return nil, "instance" end
	local c = courier(mageKey)
	if not c then return nil, "mage" end
	local clean, total = {}, 0
	for _, r in ipairs(type(rows) == "table" and rows or {}) do
		local n = tonumber(r.stacks)
		if n and n >= 1 then
			clean[#clean + 1] = { item = r.item, stacks = math.floor(n) }
			total = total + math.floor(n)
		end
	end
	if #clean == 0 or total > EATS.MAX_STACKS then return nil, "rows" end
	if live() then return nil, "live" end
	local t, wait = clock(), Eats.WaitLeft(mageKey)
	if wait then return nil, "wait", wait end
	local recent = {}
	for _, at in ipairs(sent) do if t - at < 600 then recent[#recent + 1] = at end end
	sent = recent
	if #sent >= EATS.ORDERS_PER_10MIN then return nil, "limit" end
	local map = myZone()
	if not map then return nil, "zone" end
	if limit and (tonumber(c.fee) or 0) > limit then return nil, "fee", tonumber(c.fee) end
	local need = W.DriverList and W.DriverList.Needs(c.fee) -- (3.0.0)
	if need then return nil, "purse", need end
	prune()
	local id = newId()
	local level = Eats.MyLevel()
	if level and level > 99 then level = 99 end
	local rest = myResting() and 1 or 0
	if not id or not Eats.Send(c.name, "o", { id = id, map = map, rows = clean, level = level, rest = rest }) then return nil, "send" end
	sent[#sent + 1] = t
	orders[id] = { id = id, role = "buyer", buyer = W.Key(W.Me()), mage = c.key, buyerName = W.Me(), mageName = c.name,
		rows = clean, fee = c.fee, limit = limit or tonumber(c.fee) or 0, map = map, level = level, state = "waiting", at = t }
	W.After(EATS.ANSWER_WAIT, function() Eats.Safe("order-answer", timeoutAnswer, id) end)
	W.Fire("EATS", "order")
	return id
end
function Eats.PlaceOrder(mageKey, rows, limit)
	local id, why, more = placeOrder(mageKey, rows, limit)
	W.Log(id and "eats.order-sent" or "eats.order-not-sent", id and "to-the-mage" or why, mageKey)
	return id, why, more
end

-- the buyer's latest order (live, else the last that ended), for the status
function Eats.MyOrder()
	local best = nil
	for _, o in pairs(orders) do
		if o.role == "buyer" and (not best or o.at > best.at) then best = o end
	end
	return copy(best)
end

function Eats.Silent() return silentN >= EATS.SILENT_MAGES end
function Eats.SilentText() return Eats.Silent() and WORDS.silent or nil end

---------------------------------------------------------------------------
-- The Mage
---------------------------------------------------------------------------

-- Eats.Offers() -> the Mage's live orders (waiting and accepted), oldest first (copies)
function Eats.Offers()
	local out = {}
	for _, o in pairs(orders) do if o.role == "mage" and isLive(o) then out[#out + 1] = copy(o) end end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.id < b.id
	end)
	return out
end

-- Eats.AcceptOrder(id) -> true; false for an order that is not a waiting offer, in combat, or when Eats is off
function Eats.AcceptOrder(id)
	local o = orders[id]
	if not (o and o.role == "mage" and o.state == "waiting") or W.InCombat() or not Eats.IsOn() then
		W.Log("eats.not-accepted", W.InCombat() and "in-a-fight" or not o and "no-such-order" or "order-is-" .. tostring(o.state), o and o.buyer)
		return false
	end
	if not haveStock(o.rows) then
		Eats.Send(o.buyerName, "d", { id = id, why = "s" })
		finish(o, "stock")
		return false
	end
	local scrollWire, scrollState = Eats.ScrollState()
	if not Eats.Send(o.buyerName, "a", { id = id, scroll = scrollWire }) then
		W.Log("eats.not-accepted", "the-answer-could-not-be-sent", o.buyer)
		return false
	end
	W.Log("eats.order-accepted", "by-me", o.buyer)
	missed = 0
	o.state, o.acceptedAt, o.mageScroll = "accepted", clock(), scrollState
	W.After(Eats.TUNE.orderMax, function() Eats.Safe("order-max", timeoutOrder, id) end)
	W.Fire("EATS", "accepted", id)
	W.Fire("EATS", "order")
	return true
end

function Eats.DeclineOrder(id)
	local o = orders[id]
	if not (o and o.role == "mage" and o.state == "waiting") or W.InCombat() then return false end
	Eats.Send(o.buyerName, "d", { id = id, why = "d" })
	missed = 0
	finish(o, "declined")
	return true
end

-- the Mage's can't-reach choices (rule 1: the Mage decides; nothing tells the buyer to move); nil for a buyer
function Eats.CantReachChoices()
	if not Eats.IsMage() then return nil end
	return { WORDS.tryAgain, WORDS.handOver, WORDS.cancel }
end

-- True when an accepted order's Mage stopped answering (no message of any kind has arrived for the whole window).
local function mageWentSilent(o)
	if type(o) ~= "table" or o.role ~= "buyer" or o.state ~= "accepted" then return false end
	if courier(o.mage) then return false end
	local silentAfter = math.max(EATS.COURIER_TTL or 150, EATS.PIN_HIDE or 180)
	local last = o.heardAt or o.acceptedAt
	if type(last) == "number" and (clock() - last) <= silentAfter then return false end
	return true
end
Mod.mageWentSilent = mageWentSilent

-- Eats.CancelOrder(id[, why]) -> true when a live order ended. The buyer cancels ("c"; the wait of Eats.WaitLeft starts unless
-- the Mage went silent mid-delivery); the Mage cancels with "c", "r" (cannot reach) or "h" (handed over).
function Eats.CancelOrder(id, why)
	local o = orders[W.Plain(id) or ""]
	if not isLive(o) or W.InCombat() then return false end
	if o.role == "buyer" then
		local silentMage = mageWentSilent(o)
		Eats.Send(o.mageName, "x", { id = o.id, why = "c" })
		if o.state == "waiting" then unanswered[o.mage] = clock() elseif silentMage then lastCancelAt = nil else lastCancelAt = clock() end
		finish(o, "cancelled")
		return true
	end
	why = (why == "r" or why == "h") and why or "c"
	Eats.Send(o.buyerName, "x", { id = o.id, why = why })
	finish(o, why == "r" and "reach" or (why == "h" and "handover" or "mcancel"))
	return true
end

function Eats.MarkDelivered(id, how)
	local o = orders[W.Plain(id) or ""]
	if not (o and o.state == "accepted") then return false end
	W.Log("eats.order-delivered", tostring(how or "said-so"), o.role == "buyer" and o.mage or o.buyer)
	o.state, o.endedAt = "delivered", clock()
	W.Fire("EATS", "delivered", o.id, how)
	W.Fire("EATS", "ended", o.id, "delivered")
	W.Fire("EATS", "order")
	return true
end

---------------------------------------------------------------------------
-- What was heard (Eats.Net checked the message; sender as the game reported it)
---------------------------------------------------------------------------

-- the Mage: an order
local function heardO(msg, sender)
	if not (Eats.SignedUp() and sender.key) then return end -- (not a courier: silence, never an answer)
	if orders[msg.id] then return end
	prune()
	-- (2.8.2) Away (Eats.PauseReason) answers like Delivering off: busy, at once
	local function no(code, why)
		local told = refusalsOf(sender.key) or {}
		if #told >= Eats.TUNE.refusalsMax then return end
		local t = clock()
		if t - refusedNow.at >= 10 then refusedNow.at, refusedNow.n = t, 0 end
		if refusedNow.n >= Eats.TUNE.refusalsAll then return end
		refusedNow.n = refusedNow.n + 1
		refusals[sender.key] = told
		told[#told + 1] = t
		W.Log("eats.order-refused", why, sender.key)
		Eats.Send(sender.name, "d", { id = msg.id, why = code })
	end
	if not Eats.Delivering() or Eats.PauseReason() then return no("b", Eats.Delivering() and "i-am-paused" or "i-am-not-delivering") end
	local waiting = 0
	for _, o in pairs(orders) do
		if o.role == "mage" and isLive(o) then
			if o.buyer == sender.key then return no("b", "they-have-one-already") end
			if o.state == "waiting" then waiting = waiting + 1 end
		end
	end
	local asked = askOf(sender.key)
	if asked and #asked >= EATS.ORDERS_PER_10MIN then return no("b", "asked-too-often") end
	if waiting >= EATS.WAITING_PER_MAGE - (asked and asked.back and 1 or 0) then return no("f", "too-many-orders-waiting") end
	if not haveStock(msg.rows) then return no("s", "not-enough-stock") end
	W.Log("eats.order-got", "waits-for-my-answer", sender.key)
	asks[sender.key] = asked or {}
	table.insert(asks[sender.key], clock())
	orders[msg.id] = { id = msg.id, role = "mage", buyer = sender.key, mage = W.Key(W.Me()), buyerName = sender.name,
		mageName = W.Me(), rows = msg.rows, fee = Eats.BeaconFee and Eats.BeaconFee() or Eats.Fee(), map = msg.map, level = msg.level,
		buyerResting = restBool(msg.rest), state = "waiting", at = clock() }
	W.After(EATS.ANSWER_WAIT, function() Eats.Safe("offer-answer", timeoutAnswer, msg.id) end)
	W.Print(W.Lf("%s ordered food or water. Open Wuber to answer.", W.ShowName(tostring(sender.name), "rider", "as")))
	toast(W.Lf("%s ordered. Open Wuber to answer.", W.ShowName(tostring(sender.name), "rider", "as")), "advert", true, function() -- (a buyer is waiting: never held back. A click opens the page with Accept)
		if not Eats.OpenMage() then W.UI.Toggle(true) end
	end)
	if W.Sound then W.Sound("found") end
	W.Fire("EATS", "offer", msg.id)
	W.Fire("EATS", "order")
end

-- (3.0.0) a Mage answered, so orders do get through: "Your orders aren't getting through" goes
local function gotThrough() silent, silentN = {}, 0 end

-- the other side goes on with an order that ended here: they hear so once more (3.0.0: in the words it ended with)
local ENDED = { noanswer = "t", timeout = "t", off = "o", reach = "r", handover = "h" } -- (every other end: c)
local function tellEnded(o, sender)
	if o.toldLate then return end
	o.toldLate = true
	Eats.Send(sender.name, "x", { id = o.id, why = ENDED[o.state] or "c" })
	if o.role == "buyer" and o.state == "noanswer" then Eats.ForgetCourier(o.mage, 0) end -- (she is there: her next beacon lists her)
end

-- the buyer: accepted
-- (3.0.0) or where the Mage is, which only follows her yes: the yes itself got lost
local function heardA(msg, sender)
	local o = orders[msg.id]
	if not o then answerUnknown(msg.id, sender) return end
	if o.role ~= "buyer" or o.mage ~= sender.key then return end
	noteHeard(sender)
	gotThrough()
	if o.state == "accepted" or o.state == "delivered" then return end -- (3.0.0) her yes once more: it ends nothing
	W.Log("eats.order-accepted", o.state == "waiting" and "by-the-mage" or "too-late-it-was-" .. tostring(o.state), o.mage)
	if o.state ~= "waiting" then
		tellEnded(o, sender) -- (accepted too late: the order already ended here; the Mage hears so once)
		return
	end
	local scrollState = false
	if msg.scroll == 1 then scrollState = true
	elseif msg.scroll == 2 then scrollState = "landing" end
	o.state, o.acceptedAt, o.mageScroll = "accepted", clock(), scrollState
	W.After(Eats.TUNE.orderMax, function() Eats.Safe("order-max", timeoutOrder, o.id) end)
	W.Fire("EATS", "accepted", o.id)
	W.Fire("EATS", "order")
	toast(Eats.StatusText(o), "meal")
end

-- the buyer: declined
local DECLINED = { b = "busy", f = "busy", n = "noanswer", s = "stock", d = "declined" }
local function heardD(msg, sender)
	local o = orders[msg.id]
	if not (o and o.role == "buyer" and o.mage == sender.key and o.state == "waiting") then return end
	gotThrough()
	if msg.why == "b" then Eats.ForgetCourier(o.mage) end -- (3.0.0: she does not deliver just now: a /reload, Away. Her next beacon lists her)
	finish(o, DECLINED[msg.why] or "declined")
	toast(Eats.StatusText(o), "warn")
end

-- either side: cancelled by the other one
local BY_MAGE = { c = "mcancel", o = "off", r = "reach", h = "handover", t = "timeout" }
local function heardX(msg, sender)
	local o = orders[msg.id]
	if not isLive(o) then return end
	if o.role == "buyer" and o.mage == sender.key then
		finish(o, BY_MAGE[msg.why] or "mcancel")
		toast(Eats.StatusText(o), "warn")
	elseif o.role == "mage" and o.buyer == sender.key then
		local waited = o.state == "waiting"
		local ranOut = msg.why == "t" and waited and clock() - o.at >= Eats.TUNE.missedAfter
		if waited then tookBack(o.buyer) end
		finish(o, ranOut and "noanswer" or (msg.why == "t" and not waited and "timeout" or "bcancel"))
		if o.state == "bcancel" and not waited then toast(WORDS.bcancel, "warn") end -- (she may be on her way, with the window shut)
		if ranOut then mageMissed() end
	end
end

-- the later messages (positions) about an order this client does not know: a cancel, once. (A rating and "I got it" are about an order
-- that is over for whoever sent them: no answer.)
local function heardOther(msg, sender)
	noteHeard(sender)
	local o = orders[msg.id]
	if not o then answerUnknown(msg.id, sender) return end
	if o.buyer == sender.key then o.goneAt = nil end -- (they are there: buyerBounced)
	if msg.sub == "m" and o.state == "waiting" then heardA(msg, sender) return end
	-- (3.0.0) the end of it got lost. A position that was on its way when it ended says nothing of the kind (Eats.TUNE.endHeard)
	if isLive(o) or o.state == "delivered" or clock() - (o.endedAt or 0) < Eats.TUNE.endHeard then return end
	if sender.key == (msg.sub == "m" and o.role == "buyer" and o.mage or msg.sub == "w" and o.role == "mage" and o.buyer) then tellEnded(o, sender) end
end

Eats.On("E", function(b, sender)
	local fac = W.Faction()
	if fac == "" or (type(b) == "table" and b.faction == fac) then noteHeard(sender) end
end)

Eats.On("o", heardO)
Eats.On("a", heardA)
Eats.On("d", heardD)
Eats.On("x", heardX)
for _, sub in ipairs({ "w", "m" }) do Eats.On(sub, heardOther) end
Mod.heardO, Mod.heardA, Mod.heardD, Mod.heardX = heardO, heardA, heardD, heardX

-- Eats switched off (here): every live order ends; the other side hears "o" (the Mage's buyers: "Your Mage switched
-- Eats off"). Runs under W.Safe: after the error budget Eats.Safe runs nothing.
local function eatsOff()
	for _, o in pairs(orders) do
		if isLive(o) then
			polite(o.role == "buyer" and o.mageName or o.buyerName, o.id, "o")
			finish(o, "off")
		end
	end
end
W.Listen("EATS", function(what)
	if what == "off" then W.Safe("eats-orders-off", eatsOff) end
	if what == "delivering" and not Eats.Delivering() then missed = 0 end
end)

-- (3.0.0) The order the buyer pressed for, to the next Mage who has all of it for no more than the fee the buyer has read
-- (Mod.nextFor(o), set by UI.Eats.Shop: its order of the Mages); EATS.PASS_ON times for one press. Everything PlaceOrder asks holds here
-- too (a fight, the purse). false: there is nobody, and the order ends as ever.
local function passOn(o)
	local n = (o.passed or 0) + 1
	local c = n <= EATS.PASS_ON and Mod.nextFor and Mod.nextFor(o) or nil
	if not c then return false end
	orders[o.id] = nil
	local id = Eats.PlaceOrder(c.key, o.rows, o.limit)
	if not id then
		orders[o.id] = o
		return false
	end
	orders[id].passed = n
	return true
end

-- (3.0.0) The Mage: the buyer of an accepted order is not playing any more. Their Wuber forgot the order with that, so it ends as when they are
-- back and answer that they know nothing of it (bcancel). Not at the first word that finds nobody: they may be on a loading
-- screen; a second one long after it starts the count again.
local function buyerBounced(key)
	for _, o in pairs(orders) do
		if o.role == "mage" and o.buyer == key and o.state == "accepted" then
			local t = clock()
			if not o.goneAt or t - o.goneAt > 3 * Eats.TUNE.buyerGone then o.goneAt = t end
			if t - o.goneAt >= Eats.TUNE.buyerGone then
				finish(o, "bcancel")
				toast(WORDS.bcancel, "warn")
			end
			return
		end
	end
end

-- (2.8.2) the buyer: the game says the Mage of a live order is not playing ("No player named", after one of our
-- whispers to her: an order or a position). The order ends at once ("Your Mage went offline. The order ended."),
-- her row goes (3.0.0: also without an order: "are you there?" bounced), and nothing holds the next order back.
-- (3.0.0) An order still waiting for its answer has reached nobody: it is none of ORDERS_PER_10MIN, and it goes on to the next Mage by
-- itself (passOn). (The line itself is hidden by Net.Base's W.SystemFilter: we
-- whispered her a moment ago.)
local function bounced(text)
	local key = type(W.NotFoundKey) == "function" and W.NotFoundKey(text) or nil
	if not key then return end
	W.Mod("Eats.Mage").bounced(key)
	buyerBounced(key)
	local o = live()
	if not (o and o.mage == key) then return end
	if o.state == "waiting" then
		for i = #sent, 1, -1 do if sent[i] == o.at then table.remove(sent, i) break end end
		if passOn(o) then return end
	end
	finish(o, "gone")
	toast(Eats.StatusText(o), "warn")
end
Mod.bounced = bounced
W.On("CHAT_MSG_SYSTEM", function(text) Eats.Safe("order-bounce", bounced, text) end)

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------

-- "Conjured water × 2, Conjured food × 1" (the game's item names where an id is known)
function Eats.RowsText(rows)
	local parts = {}
	for _, r in ipairs(rows or {}) do
		local id = r.item
		if id == "w" then id = Eats.ITEMS.water[1] elseif id == "f" then id = Eats.ITEMS.food[1] end
		local name = (r.item == "w" and W.L["Conjured water"]) or (r.item == "f" and W.L["Conjured food"]) or Eats.ItemName(id) or "?" -- drawn in the status's and the offer's T.Para what line (wraps)
		parts[#parts + 1] = name .. " \195\151 " .. tostring(r.stacks)
	end
	return table.concat(parts, ", ")
end

-- the buyer's status line for an order (Eats.Order's copy)
function Eats.StatusText(o)
	if type(o) ~= "table" then return nil end
	local name = W.ShowName(tostring(o.mageName or "?"), "mage", "as")
	local s = o.state
	if s == "waiting" then return W.Lf("Waiting for %s to answer", name) end
	if s == "accepted" then return W.Lf("%s accepted. Your Mage is on the way.", name) end
	if s == "declined" then return W.Lf("%s declined the order", name) end
	if s == "busy" then return W.Lf("%s is busy right now", name) end
	if s == "stock" then return W.Lf("%s is out of stock", name) end
	return WORDS[s] or WORDS.mcancel
end

-- the Mage's rows text for an offer: ranked orders get one line per item with ready/conjure hints; unranked/2.6.0 keep RowsText
local function offerRowsText(o)
	local ranked = false
	if Eats.RANKS then
		for _, r in ipairs(o.rows or {}) do
			if type(r.item) == "number" then ranked = true break end
		end
	end
	if not ranked then return Eats.RowsText(o.rows) end
	local s = Eats.Stock()
	local stack = Eats.TUNE.stackSize or 20
	local parts = {}
	for _, r in ipairs(o.rows or {}) do
		if type(r.item) == "number" then
			local name = Eats.ItemName(r.item) or "?"
			local line = name .. " \195\151 " .. tostring(r.stacks)
			local avail = math.max(0, bagCount(s, r.item) - otherReserved(r.item, o.id))
			local readyStacks = math.min(r.stacks, math.floor(avail / stack))
			local more = r.stacks - readyStacks
			if more > 0 then
				if readyStacks > 0 then
					line = line .. " \194\183 " .. W.Plural(readyStacks, "%d stack ready, conjure %d more", "%d stacks ready, conjure %d more", more) -- drawn by the offer's T.Para what line (wraps; the console grows)
				else
					line = line .. " \194\183 " .. W.Lf("conjure %d", more) -- drawn by the offer's T.Para what line (wraps; the console grows)
				end
			end
			parts[#parts + 1] = line
		else
			local name = (r.item == "w" and W.L["Conjured water"]) or (r.item == "f" and W.L["Conjured food"]) or "?" -- drawn by the offer's T.Para what line (wraps; the console grows)
			parts[#parts + 1] = name .. " \195\151 " .. tostring(r.stacks)
		end
	end
	return table.concat(parts, "\n")
end

-- the Mage's line for an offer (Eats.Offers' copy): who (with buyer's level when known), what (with conjure hints for ranked
-- orders), fee; and its state when it is not waiting
function Eats.OfferText(o)
	if type(o) ~= "table" then return nil end
	local zone = Mod.zoneName(o.map) or "?"
	local who
	if Eats.RANKS and type(o.level) == "number" and o.level >= 1 then
		who = W.Lf("%s in %s \194\183 level %d", W.ShowName(tostring(o.buyerName or "?"), "rider", "as"), zone, math.floor(o.level)) -- drawn by the offer's T.Para who line (wraps; the console grows)
	else
		who = W.Lf("%s in %s", W.ShowName(tostring(o.buyerName or "?"), "rider", "as"), zone)
	end
	return who, offerRowsText(o), W.Lf("Fee: %s", W.MoneyShown(o.fee)),
		o.state == "accepted" and WORDS.mageAccepted or (o.state ~= "waiting" and (WORDS[o.state] or WORDS.bcancel)) or nil
end
