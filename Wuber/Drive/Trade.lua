-- Module: Drive.Trade
-- Purpose: Reading payment in the trade window (was Drive_Trade.lua).
-- API: W.Drive, DR.trade, DR.TradeUpdate, DR.TradeDone, DR.JustTraded, DR.TradeWith, DR.TradePaying, DR.GiftTrade (3.0.0), DR.FareTold (3.0.0), DR.PumpTrade, DR.Settle, DR.SettleShort
-- Internals: (none)
-- Uses: (none)
-- Later: Drive.Queue (DR.PaidRow, DR.LeftOwing), Drive.Net (DR.NetGiftAgain)
-- Events: listens On PLAYER_LOGIN, On PLAYER_LOGOUT, On TRADE_SHOW, On TRADE_MONEY_CHANGED,
--   On PLAYER_TRADE_MONEY, On TRADE_TARGET_ITEM_CHANGED, On TRADE_PLAYER_ITEM_CHANGED, On TRADE_UPDATE,
--   On TRADE_ACCEPT_UPDATE, On TRADE_CLOSED, On TRADE_REQUEST_CANCEL, On UI_INFO_MESSAGE,
--   On UI_ERROR_MESSAGE, Listen DRIVE_STATE; fires -
-- Standalone: no
-- Test: tests/drive/trade_test.lua
-- From: Drive_Trade.lua 1-261 (Wuber 2.2.1)
--
-- Wuber Drive: the payment (agent B). Ported from Ritual Rides 1.4.1's Trade.lua.
--
-- A rider pays through the trade window, typing the gold by hand (WoW Forever lets no addon
-- put money in a trade). This file reads what they put in, tells the big button when the
-- amount is right (the button then presses the game's own Trade button on your click:
-- accepting a trade needs a hardware event), and records the payment when the game says
-- "Trade complete". Nothing here accepts a trade or puts gold in one.

local ADDON, W = ...
local Mod = W.Module("Drive.Trade", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, num, str = W.Plain, W.Num, W.Str

DR.TRADE_REST = 2 -- (3.0.0) s after a rider's trade window has closed: a click meant for the trade opens or resumes nothing (Drive.Plan)
DR.trade = nil -- the open trade: { name, key, money, due, ready, giving, mine, theirs, start, at, ours (Wuber asked for it, DR.PumpTrade) }
local savedTrade
local asked -- { key, at, came }: the rider DR.PumpTrade opened a trade with a moment ago; came: its window did open

local function clearSavedTrade()
	savedTrade = nil
	if W.db and W.db.drive then W.db.drive.trade = nil end
end

local function now() return W.Now() end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
end

local function opts()
	local o = call("opts")
	return type(o) == "table" and o or {}
end

local function customer(key)
	local list = DR.customers
	return key and type(list) == "table" and list[key] or nil
end

local function exists(v)
	if type(issecretvalue) == "function" then
		local ok, hidden = pcall(issecretvalue, v)
		if not ok or hidden == true then return true end -- a hidden answer is still there
	end
	return v ~= nil
end

local function theirMoney()
	if type(GetTargetTradeMoney) ~= "function" then return 0 end
	local ok, m = pcall(GetTargetTradeMoney)
	return ok and (num(m) or tonumber(plain(m))) or 0
end

-- Do we put anything into this trade ourselves? Then it is not a plain payment.
local function giving()
	if type(GetPlayerTradeMoney) == "function" then
		local ok, m = pcall(GetPlayerTradeMoney)
		if ok and ((num(m) or tonumber(plain(m)) or 0) > 0) then return true end
	end
	if type(GetTradePlayerItemInfo) == "function" then
		for i = 1, (tonumber(MAX_TRADABLE_ITEMS) or 6) do
			local ok, name = pcall(GetTradePlayerItemInfo, i)
			if ok and exists(name) then return true end
		end
	end
	return false
end

-- What the driver puts into the trade (change given back); read only, never set.
local function myMoney()
	if type(GetPlayerTradeMoney) ~= "function" then return 0 end
	local ok, m = pcall(GetPlayerTradeMoney)
	return ok and (num(m) or tonumber(plain(m))) or 0
end

local function purse()
	if type(GetMoney) ~= "function" then return nil end
	local ok, m = pcall(GetMoney)
	return ok and num(m) or nil
end

local function resolve(name)
	if not name then return nil end
	local k = call("ResolveKey", name)
	if type(k) == "string" then return k end
	return W.Key(name)
end

-- Raid summons are free: no trade is read while a raid runs (DR.Mode "raid"), but for (3.0.0) a rider from before it whose ride
-- is not over, or who left a moment ago and still owes: their gold is the fare.
local function raidMode() return call("Mode") == "raid" end
local function noFare(key)
	if not raidMode() then return false end
	local c = call("PaidRow", customer(key), key) or call("LeftOwing", key)
	return not c or c.state == "lead" or c.walked or DR.Rank(c.state) < DR.Rank("joined") or DR.Rank(c.state) >= DR.Rank("paid")
end

local opening = false -- the trade window is just opening: nothing closes it before everybody has heard so
local unread = false -- (3.0.0) the trade opened last is one that is not read (noFare): the game's lines about it are for no other trade

-- "NPC" is the trade partner, and not somebody else's window ("NPC" is whoever the player deals with).
local function withPlayer()
	local isP = rawget(_G, "UnitIsPlayer")
	if type(isP) ~= "function" then return true end
	local ok, isp = pcall(isP, "NPC")
	return ok and isp == true
end

-- Shared by TRADE_SHOW and late pick-up on the first trade event after a /reload mid-trade.
local function openTradeRecord(late)
	if not late then clearSavedTrade() end
	-- (the game may say "closed" twice, the second a frame later, and an event of the trade that closed may still follow)
	if late and not savedTrade and DR.lastTrade and now() - (DR.lastTrade.closedAt or -10) < 0.5 then return false end
	local name = W.UnitName("NPC") -- the trade partner's unit token
	if noFare(resolve(name)) then
		if not late then DR.trade, unread = nil, true end
		return false
	end
	if late and not (name and withPlayer()) then return false end
	local key = resolve(name)
	if asked and not late and (not key or key == asked.key) then asked.came = true end
	local prev = late and savedTrade
	savedTrade, unread = nil, false
	if prev and (not prev.key or not key or prev.key == key) then
		DR.trade = {
			name = name,
			key = key or prev.key,
			money = prev.money or 0,
			mine_money = prev.mine_money,
			giving = prev.giving,
			due = 0,
			mine = prev.mine or 0,
			theirs = prev.theirs or 0,
			start = prev.start or purse(),
			at = now(),
			late = true,
		}
	else
		DR.trade = { name = name, key = key, money = 0, due = 0, mine = 0, theirs = 0, start = purse(), at = now(), late = late or nil,
			ours = (not late and asked and key and asked.key == key and now() - asked.at <= 3) or nil }
	end
	opening = true
	-- (3.0.0) given a moment ago: their Wuber hears it before they put gold in, and this trade is closed. Given before: once more, they may
	-- not have heard it
	local c = customer(DR.trade.key)
	if call("GiftSettle", c) ~= true then call("NetGiftAgain", c) end
	opening = false
	W.Log("trade.open", late and "seen-late" or DR.trade.ours and "wuber-asked" or "somebody-asked", DR.trade.key, tonumber(call("Due", customer(DR.trade.key))) or nil)
	return true
end

-- (3.0.0) The window opened before the game named the partner: asked again while it is open. A name that is there is never changed.
local function nameLate(t)
	local name = W.UnitName("NPC")
	local key = resolve(name)
	if not key or not withPlayer() then return end
	if noFare(key) then DR.trade, unread = nil, true return end
	t.name, t.key = name, key
	W.Log("trade.open", "named-late", key, tonumber(call("Due", customer(key))) or nil)
	if call("GiftSettle", customer(key)) ~= true then call("NetGiftAgain", customer(key)) end -- (as when it opens named)
end

local function update()
	if not DR.trade then openTradeRecord(true) end
	if DR.trade and not DR.trade.key then nameLate(DR.trade) end
	local t = DR.trade
	if not t then return end
	t.money = theirMoney() or 0
	t.mine_money = myMoney()
	t.giving = giving()
	local Eats = W.Eats
	if type(Eats) == "table" and type(Eats.IsOrderMage) == "function" and Eats.IsOrderMage(t.key) then t.food = true end
	local c = customer(t.key)
	if c then
		t.due = tonumber(call("Due", c)) or 0
		t.ready = t.money > 0 and not t.giving and (t.money >= t.due or opts().acceptUnder == true)
	else
		t.due, t.ready = 0, false
	end
	call("Changed")
end
DR.TradeUpdate = update

W.On("TRADE_SHOW", function()
	if openTradeRecord(false) then update() end
end)

W.On("TRADE_MONEY_CHANGED", update)
W.On("PLAYER_TRADE_MONEY", update)
W.On("TRADE_TARGET_ITEM_CHANGED", update)
W.On("TRADE_PLAYER_ITEM_CHANGED", update)
W.On("TRADE_UPDATE", update)

-- (3.0.0) The gold went to the Warlock whose summon this is, or to somebody at that Warlock's place: a trade is made side by side, so the
-- rider has landed, though this window did not see it (a captain round the corner, or at another place of the crew).
local function paidWhereTheyLand(c)
	local by, lock = c.cashier, c.caster
	if not (by and lock) or c.state ~= "summoning" and c.state ~= "waiting" then return false end
	return by == lock or W.SamePlace(DR.PlaceOf(by), DR.PlaceOf(lock))
end

-- The fare counts as paid: nothing is short any more and the ride goes on to "paid".
function DR.Settle(c, byHand)
	c.short = nil
	local rank = DR.Rank(c.state)
	if rank >= DR.Rank("paid") then return end
	-- 2.3.0: a 2.3.0 app rider in the group who paid by trade before arriving is
	-- still summoned; "paid" once here (QueueTick)
	-- 2.9.13: so is a rider without Wuber who pays the crew before they land (a captain in the riders' town), also (3.0.0) while the summon runs
	if not byHand and rank >= DR.Rank("joined") and rank < DR.Rank("arrived") and not paidWhereTheyLand(c)
		and not ((c.tries or 0) > 0 and DR.units[c.key] ~= nil and DR.ArrivedAt(c, DR.units[c.key])) -- (3.0.0: summoned, and here already)
		and (W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.3.0")
			or DR.units[c.key] ~= nil and not DR.ArrivedAt(c, DR.units[c.key])) then
		c.prepaid, c.greeted = true, true -- (the greeting asks for the fare: they are not asked again)
	else
		if not c.guildCounted then DR.session.rides = DR.session.rides + 1 end -- (2.8.2) a guild ride counted when it landed
		DR.SetState(c, "paid")
		if c.thanked then c.doneAt = now() DR.SetState(c, "done") end -- (3.0.0) another window of the crew has thanked them already
	end
end

-- "Count a smaller payment as paid" holds for a ride that was short before it was switched on too (switched on
-- after the trade, or saved that way): that rider is not asked for the rest any more. Read from what was paid,
-- not from c.short, which a /reload does not keep.
function DR.SettleShort()
	if not opts().acceptUnder then return end
	local short = {}
	for _, c in pairs(DR.customers) do
		if (c.paid or 0) > 0 and not c.prepaid and DR.Rank(c.state) < DR.Rank("paid") then short[#short + 1] = c end
	end
	for _, c in ipairs(short) do DR.Settle(c) end
	if #short > 0 then DR.Changed() end
end

-- The trade went through: who paid what. Only a COMPLETED trade counts (2.2, review #3): the
-- game said "Trade complete", or both sides had accepted when the window closed and no
-- failure line came. What the purse gained stands in for an amount never read, and only right
-- after such a trade (a vendor sale or a mail a moment later is not a payment).
local FALLBACK_WINDOW = 3 -- seconds after the close the purse may still speak for the trade

local function completed(t)
	if t.failed then return false end
	return t.complete == true or t.closedBoth == true
end

-- (3.0.0) DR.FareTold(): a toast with this payment in it stands on the screen (UI.Driver.Mini's, or GLOW UP's in FX.Moments), so the chat
-- needs no line of its own. A toast that could not come (a cinematic, "Click the summoning portal" in its place) says nothing here: the
-- line is printed then.
local fareTold = false
function DR.FareTold() fareTold = true end
local function countPaid(name, amount)
	fareTold = false
	call("Do", "PAID", name, amount)
	return fareTold
end

local tradeDone
function tradeDone(t)
	if t.counted or not completed(t) or t == DR.trade then return end -- (one that is still open is not paid yet)
	local amount = (t.money or 0) - (t.mine_money or 0) -- change the driver gave back is not a payment
	if amount <= 0 and (t.money or 0) <= 0 and t.start and t.closedAt and now() - t.closedAt <= FALLBACK_WINDOW and t == DR.lastTrade then
		-- the window closed before its last amount was read: what the purse gained (once the next trade has closed too, that is its gold)
		local m = purse()
		if m and m > t.start then amount = m - t.start end
	end
	-- (3.0.0) gold went the other way: what they paid early may be handed back. The purse shows it a moment after the window has shut
	-- (not the price of the food a Mage brought for my order)
	if amount < 0 and t.key and not t.food and not call("IsCrewKey", t.key) then
		local m = purse()
		if m and t.start and m < t.start then
			t.counted = true
			call("GaveBack", t.key, -amount, true)
		elseif not t.lookAgain then
			t.lookAgain = true
			W.After(1, function() tradeDone(t) end)
		end
		return
	end
	if amount <= 0 then -- (AUD-68) not counted yet: the 1 s timer or a later call may still read the purse
		W.Log("pay.ignored", "no-gold-seen-in-the-trade", t.key)
		if amount == 0 and not t.closedBoth and not t.lookAgain then -- (3.0.0) no such timer runs, and the purse is late now and then
			t.lookAgain = true
			W.After(0.7, function() tradeDone(t) end)
		end
		return
	end
	t.counted = true
	if t.key and call("IsCrewKey", t.key) then W.Log("pay.ignored", "gold-inside-the-crew", t.key, amount) return end -- gold moved inside the crew
	if t.key and call("IsBellKey", t.key) then return end -- or from the alert character
	local c = customer(t.key)
	-- (AUD-67) paid and left a moment ago: the fare still counts; with something of ours in the trade only for a ride that landed
	if c or not t.giving then c = call("PaidRow", c, t.key) end
	c = c or call("LeftOwing", t.key) or not t.giving and call("StopBack", t.key, true) or nil -- (3.0.3: the last, a trade as I pressed Stop)
	if c then
		local gift = c.gifted and customer(c.key) == c and not c.guildHouse and not c.guildGift and not c.crewRide -- (then DR.GiftPaid has said it)
		local told = countPaid(c.name, amount)
		gift = gift and c.gifted
		local payee = DR.PayeeKey and DR.PayeeKey(c)
		if payee and payee ~= W.myKey and DR.ShortOf then
			-- any crew member may take it; the rider was told to pay the payee
			W.Print(W.Lf("%s paid you instead of %s: it counts.", W.ShowName(c.name, "rider", "as"), tostring(DR.ShortShown(payee))))
		end
		local left = tonumber(call("Due", c)) or 0
		if gift then return end
		if left > 0 and not opts().acceptUnder then
			W.Print(W.Lf("%s paid %s: %s still due.", W.ShowName(c.name, "rider", "as"), W.Money(amount), W.Money(left)))
		elseif not told then
			W.Print(W.Lf("%s paid %s.", W.ShowName(c.name, "rider", "as"), W.Money(amount)))
		end
	elseif call("IsOpen") and not t.giving then -- a sale (we put something in) is no summon takings
		if countPaid(t.name or "?", amount) then return end
		W.Print(W.Lf("%s gave you %s.", t.name and W.ShowName(t.name, "rider", "as") or W.L["Somebody"], W.Money(amount)))
	else W.Log("pay.ignored", t.giving and "i-gave-something-too" or "i-am-closed", t.key, amount) end
end
DR.TradeDone = tradeDone

-- Whether a trade with this player closed a moment ago and is not counted yet (tradeDone comes up to a second later).
function DR.JustTraded(key)
	local l = DR.lastTrade
	return type(l) == "table" and l.key == key and not l.counted and not l.failed and now() - (l.closedAt or 0) < 3
end

---------------------------------------------------------------------------
-- (3.0.0) A gift and the trade window: nobody pays for a ride that was just given to them
---------------------------------------------------------------------------

-- Whether the trade that is open now is with this player.
function DR.TradeWith(key)
	if not DR.trade then
		local f = rawget(_G, "TradeFrame") -- (one that was open before a /reload is noted at its first event)
		if type(f) == "table" and type(f.IsShown) == "function" and plain(f:IsShown()) == true then update() end
	end
	return key ~= nil and DR.trade ~= nil and DR.trade.key == key
end

-- Whether their gold is on its way: both sides have accepted, in the open window or in one that closed a moment ago.
function DR.TradePaying(key)
	local t = DR.trade
	if t and t.key == key then return t.mine == 1 and t.theirs == 1 and (t.money or 0) > (t.mine_money or 0) end
	t = DR.JustTraded(key) and DR.lastTrade
	if not t or not completed(t) then return false end
	return (t.money or 0) > (t.mine_money or 0) or (purse() or 0) > (t.start or math.huge)
end

-- The ride became a gift while a trade with its rider is open: this window closes that trade, also for a rider without Wuber. Tried again
-- for a few seconds (a fight), and only this one: a trade they open later, to tip, is theirs. If it stays open and gold comes, DR.GiftPaid says so.
local CLOSE_TRIES = 5
function DR.GiftTrade(c)
	if type(c) ~= "table" or not c.gifted or not DR.TradeWith(c.key) then return false end
	local first, tries = DR.trade, 0
	-- (the game's first money event comes before TRADE_SHOW, which notes the same trade anew)
	local function same(t) return t ~= nil and (t == first or t.key == first.key and t.at - first.at < 0.5) end
	local function close()
		local t = DR.trade
		if not same(t) or not c.gifted or t.mine == 1 and t.theirs == 1 then return end
		tries = tries + 1
		local done = not W.InCombat() and type(CloseTrade) == "function" and W.Try("trade-close", CloseTrade)
		if tries == 1 then W.Log("trade.gift", done and "closing-it" or "could-not-close-it-yet", c.key) end
		if same(DR.trade) and tries < CLOSE_TRIES then W.After(1, close) end
	end
	if opening then W.After(0, close) else close() end
	return true
end

W.On("TRADE_ACCEPT_UPDATE", function(mine, theirs)
	if not DR.trade then update() end
	local t = DR.trade
	if not t then return end
	t.mine, t.theirs = num(mine) or 0, num(theirs) or 0
	update()
end)

W.On("TRADE_CLOSED", function()
	local t = DR.trade
	if not t then
		if savedTrade then
			t = savedTrade
			savedTrade = nil
		elseif openTradeRecord(true) then
			update()
			t = DR.trade
		end
	end
	if not t then return end
	DR.trade = nil
	t.closedAt = now()
	W.Log("trade.closed", t.failed and "failed" or t.mine == 1 and t.theirs == 1 and "both-accepted" or t.theirs == 1 and "only-they-accepted" or t.mine == 1 and "only-i-accepted" or "nobody-accepted",
		t.key, t.money or 0)
	t.rider = customer(t.key) ~= nil
	DR.lastTrade = t
	if t.rider then W.After(DR.TRADE_REST + 0.05, function() call("Changed") end) end -- (the card may open or resume again)
	if t.mine == 1 and t.theirs == 1 then
		-- both sides had accepted: the trade happened unless the game says it failed (its
		-- "Trade complete" line may not reach us)
		t.closedBoth = true
		W.After(1, function() tradeDone(t) end)
	elseif t.complete then
		W.After(0.3, function() tradeDone(t) end) -- (3.0.0) the game said so before the window closed
	end
	call("Changed")
end)

W.On("TRADE_REQUEST_CANCEL", function()
	clearSavedTrade()
end)

W.On("PLAYER_LOGOUT", function()
	local t = DR.trade or savedTrade
	local closedPending = false
	if not t and DR.lastTrade and not DR.lastTrade.counted and completed(DR.lastTrade) then
		if not DR.lastTrade.closedAt or now() - DR.lastTrade.closedAt <= 10 then
			t = DR.lastTrade
			closedPending = true
		end
	end
	if not (W.db and W.db.drive) then return end
	if not t then
		W.db.drive.trade = nil
		return
	end
	W.db.drive.trade = {
		owner = W.myKey,
		savedAt = type(time) == "function" and time() or 0,
		name = t.name,
		key = t.key,
		money = t.money or 0,
		mine_money = t.mine_money or 0,
		giving = t.giving or false,
		start = t.start,
		mine = t.mine or 0,
		theirs = t.theirs or 0,
		closedPending = closedPending or nil,
		complete = t.complete or nil,
		closedBoth = t.closedBoth or nil,
		closedAge = t.closedAt and math.max(0, now() - t.closedAt) or nil,
	}
end)

-- (3.0.0) A trade that is still open after a /reload may send no event any more: when its rider had accepted before, nothing changes in it
-- until this driver accepts. So a rider's gold that lies in it is looked for, a few times, after the saved riders are back. Only read here.
local LOOK_EVERY, LOOKS = 2, 5
local function lookAtSaved(left)
	if DR.trade or not savedTrade then return end
	if theirMoney() > 0 and customer(resolve(W.UnitName("NPC"))) then update() end
	if not DR.trade and left > 1 then W.After(LOOK_EVERY, function() lookAtSaved(left - 1) end) end
end

W.On("PLAYER_LOGIN", function()
	local d = W.db and W.db.drive
	local s = d and d.trade
	if d then d.trade = nil end
	if type(s) ~= "table" then return end
	if s.owner ~= nil and s.owner ~= W.myKey then return end
	local age = (type(time) == "function" and time() or 0) - (num(s.savedAt) or 0)
	if age >= 0 and age < 120 then
		if s.closedPending and (s.complete == true or s.closedBoth == true) then
			local t = {
				name = s.name,
				key = s.key,
				money = s.money or 0,
				mine_money = s.mine_money or 0,
				giving = s.giving or false,
				start = s.start,
				mine = s.mine or 0,
				theirs = s.theirs or 0,
				complete = s.complete or nil,
				closedBoth = s.closedBoth or nil,
				closedAt = now() - (num(s.closedAge) or 0) - age,
				at = now(),
				late = true,
			}
			DR.lastTrade = t
			W.After(0.2, function() tradeDone(t) end)
			return
		end
		savedTrade = {
			name = s.name,
			key = s.key,
			money = s.money or 0,
			mine_money = s.mine_money or 0,
			giving = s.giving or false,
			start = s.start,
			mine = s.mine or 0,
			theirs = s.theirs or 0,
			at = now(),
			late = true,
		}
		W.After(LOOK_EVERY, function() lookAtSaved(LOOKS) end)
	end
end)

-- The game's lines about a trade: "Trade complete", or why it did not go through.
local FAILS = { "ERR_TRADE_CANCELLED", "ERR_TRADE_BAG_FULL", "ERR_TRADE_TARGET_BAG_FULL", "ERR_TRADE_TOO_FAR",
	"ERR_TRADE_TARGET_DEAD", "ERR_TRADE_MAX_COUNT_EXCEEDED", "ERR_TRADE_TARGET_MAX_COUNT_EXCEEDED",
	"ERR_TRADE_NOT_ON_TAPLIST", "ERR_TRADE_QUEST_ITEM", "ERR_TRADE_SELF", "ERR_TRADE_WRONG_REALM",
	"ERR_TRADE_EQUIPPED_BAG", "ERR_TRADE_GROUND_ITEM", "ERR_TRADE_BOUND_ITEM", "ERR_TRADE_TEMP_ENCHANT_BOUND" }

local function isFail(message)
	for _, k in ipairs(FAILS) do
		local v = rawget(_G, k)
		if type(v) == "string" and v ~= "" and message == v then return k end
	end
	return false
end

-- (messageType, message) on this client; an older client sends the message alone
local function tradeLine(a, b)
	local message = str(b)
	if not message and type(a) == "string" then message = str(a) end
	if not message then return end
	local t, last = DR.trade or DR.lastTrade, DR.lastTrade
	if unread or t ~= last and t.mine ~= 1 and t.theirs ~= 1 then
		-- (3.0.0) another trade has opened since, and nobody has accepted that one: "complete" a moment after the close is for the one before
		if message == ERR_TRADE_COMPLETE and last and not last.failed and (last.mine == 1 or last.theirs == 1) and now() - (last.closedAt or -10) <= 1 then t = last
		elseif unread then return end
	end
	if not t or t.counted then return end
	if t.closedAt and now() - t.closedAt > 5 then return end
	if message == ERR_TRADE_COMPLETE then
		t.complete, t.failed = true, nil
		W.After(0.3, function() tradeDone(t) end)
	elseif isFail(message) then
		W.Log("trade.failed", isFail(message), t.key)
		t.failed = true
	end
end

W.On("UI_INFO_MESSAGE", tradeLine)
W.On("UI_ERROR_MESSAGE", tradeLine)

---------------------------------------------------------------------------
-- Opening the trade for a rider who has landed
---------------------------------------------------------------------------

local function inTradeRange(unit)
	if type(CheckInteractDistance) ~= "function" then return false end
	local ok, near = pcall(CheckInteractDistance, unit, 2) -- 2 = trade distance
	return ok and plain(near) == true
end

-- (3.0.0, for the log) Why no trade opens by itself for a rider who landed and still has something to pay; said once a rider and reason.
local function noTrade(o, t)
	for _, c in pairs(DR.customers) do
		if c.state == "arrived" and DR.units and DR.units[c.key] and not c.walked and not c.gifted and (tonumber(call("Due", c)) or 0) > 0 and t - (c.arrivedAt or t) >= 3 then
			local why = o.autoTrade == false and "opening-by-itself-is-off" or W.IsBlocked("trade-open") and "switched-off-after-a-refusal"
				or W.InCombat() and "i-am-in-a-fight" or not call("IsOpen") and "i-am-closed"
				or DR.PayeeBlind and DR.PayeeBlind(c) and "the-one-they-pay-has-no-wuber" or (c.tries or 0) == 0 and "not-my-summon"
				or not (DR.Speaks and DR.Speaks((DR.PayeeKey and DR.PayeeKey(c)) or c.caster)) and "another-window-of-the-crew-asks"
				or (c.tradeTries or 0) >= 2 and "asked-twice-already" or not inTradeRange(DR.units[c.key]) and "too-far-away" or nil
			if why then W.LogState("trade.wait", why, c.key, tonumber(call("Due", c)), c) end
		end
	end
end

-- Once a second. The one who cast the summon opens the trade (the leader when that one is
-- gone): twice at most per rider, 20 s apart, 1 s after landing, never in combat, never
-- over another trade. Asked, and no trade window came (the rider's screen was still loading): that one does not
-- count and is made again after 2 s, twice at most.
-- The payee opens it (2.1: the summoner who cast the rider); nobody does when the payee has
-- no Wuber: the rider trades them by hand and the runner marks it paid.
local TRADE_LANDED, TRADE_AGAIN, TRADE_MISSED, TRADE_MISSES = 1, 20, 2, 2
function DR.PumpTrade()
	local o, t = opts(), now()
	if not DR.trade and not raidMode() then noTrade(o, t) end
	if not call("IsOpen") or o.autoTrade == false or DR.trade or W.InCombat() or raidMode() then return end
	if W.IsBlocked("trade-open") or type(InitiateTrade) ~= "function" then return end
	local last = DR.lastTrade
	if last and last.closedAt and t - last.closedAt < 3 then return end
	if asked and not asked.came and t - asked.at < TRADE_MISSED then return end -- (that window is still on its way: nobody else is asked meanwhile)
	local list = call("Sorted")
	if type(list) ~= "table" then return end
	for _, c in ipairs(list) do
		local unit = DR.units and DR.units[c.key]
		local missed = asked ~= nil and asked.key == c.key and asked.at == c.tradeAt and not asked.came and (c.tradeMiss or 0) < TRADE_MISSES
		if c.state == "arrived" and unit and not c.walked and not c.gifted and (c.tries or 0) > 0 and (tonumber(call("Due", c)) or 0) > 0
			and not (DR.PayeeBlind and DR.PayeeBlind(c))
			and DR.Speaks and DR.Speaks((DR.PayeeKey and DR.PayeeKey(c)) or c.caster)
			and (missed or (c.tradeTries or 0) < 2) and t - (c.arrivedAt or t) >= TRADE_LANDED and t - (c.tradeAt or -100) >= (missed and TRADE_MISSED or TRADE_AGAIN)
			and inTradeRange(unit) then
			if missed then c.tradeMiss = (c.tradeMiss or 0) + 1 else c.tradeTries = (c.tradeTries or 0) + 1 end
			c.tradeAt = t
			asked = { key = c.key, at = t }
			W.Try("trade-open", InitiateTrade, unit)
			return
		end
	end
end

-- The second after landing is looked at when it is over, not at the next look of the clock that runs once a second.
W.Listen("DRIVE_STATE", function(c)
	if type(c) ~= "table" or c.state ~= "arrived" or opts().autoTrade == false then return end
	W.After(TRADE_LANDED + 0.05, function() if c.state == "arrived" and call("Selling") then DR.PumpTrade() end end)
end)

-- A rider whose payee has no Wuber: nobody can watch them pay, so nobody may auto-block them
-- (A's DR.NonPayer reads c.payeeBlind; the console row says "paid? ask Bea").
W.Listen("DRIVE_STATE", function(c)
	if type(c) ~= "table" or not DR.PayeeBlind then return end
	local blind = DR.PayeeBlind(c) or nil
	if c.payeeBlind ~= blind then c.payeeBlind = blind end
end)
