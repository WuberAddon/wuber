-- Module: Drive.Trade
-- Purpose: Reading payment in the trade window (was Drive_Trade.lua).
-- API: W.Drive, DR.trade, DR.TradeUpdate, DR.TradeDone, DR.PumpTrade, DR.Settle, DR.SettleShort
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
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

DR.trade = nil -- the open trade: { name, key, money, due, ready, giving, mine, theirs, start, at, ours (Wuber asked for it, DR.PumpTrade) }
local savedTrade
local asked -- { key, at }: the rider DR.PumpTrade opened a trade with a moment ago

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

-- Raid summons are free: no trade is read while a raid runs (DR.Mode "raid").
local function raidMode() return call("Mode") == "raid" end

-- Shared by TRADE_SHOW and late pick-up on the first trade event after a /reload mid-trade.
local function openTradeRecord(late)
	if not late then clearSavedTrade() end
	if raidMode() then
		if not late then DR.trade = nil end
		return false
	end
	local name = W.UnitName("NPC") -- the trade partner's unit token
	if late then
		if not name then return false end
		local isP = rawget(_G, "UnitIsPlayer")
		if type(isP) == "function" then
			local ok, isp = pcall(isP, "NPC")
			if not ok or isp ~= true then return false end
		end
	end
	local key = resolve(name)
	local prev = late and savedTrade
	savedTrade = nil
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
	return true
end

local function update()
	if not DR.trade then openTradeRecord(true) end
	local t = DR.trade
	if not t then return end
	t.money = theirMoney() or 0
	t.mine_money = myMoney()
	t.giving = giving()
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

-- The fare counts as paid: nothing is short any more and the ride goes on to "paid".
function DR.Settle(c, byHand)
	c.short = nil
	local rank = DR.Rank(c.state)
	if rank >= DR.Rank("paid") then return end
	-- 2.3.0: a 2.3.0 app rider in the group who paid by trade before arriving is
	-- still summoned; "paid" once here (QueueTick), so a ride that fails first can earn a raincheck
	-- 2.9.13: so is a rider without Wuber who pays the crew before their summon (a captain in the riders' town), also after one that failed
	if not byHand and rank >= DR.Rank("joined") and rank < DR.Rank("arrived")
		and (W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.3.0")
			or ((c.tries or 0) == 0 or c.state == "joined") and DR.units[c.key] ~= nil and not DR.ArrivedAt(c, DR.units[c.key])) then
		c.prepaid, c.greeted = true, true -- (the greeting asks for the fare: they are not asked again)
	else
		if not c.guildCounted then DR.session.rides = DR.session.rides + 1 end -- (2.8.2) a guild ride counted when it landed
		DR.SetState(c, "paid")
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

local function tradeDone(t)
	if t.counted or not completed(t) then return end
	local amount = (t.money or 0) - (t.mine_money or 0) -- change the driver gave back is not a payment
	if amount <= 0 and (t.money or 0) <= 0 and t.start and t.closedAt and now() - t.closedAt <= FALLBACK_WINDOW then
		-- the window closed before its last amount was read: what the purse gained
		local m = purse()
		if m and m > t.start then amount = m - t.start end
	end
	if amount <= 0 then return end -- (AUD-68) not counted yet: the 1 s timer or a later call may still read the purse
	t.counted = true
	if t.key and call("IsCrewKey", t.key) then return end -- gold moved inside the crew
	if t.key and call("IsBellKey", t.key) then return end -- or from the alert character
	local c = customer(t.key)
	if not c and t.key and type(DR.owing) == "table" and DR.owing[t.key] then
		c = DR.owing[t.key].c -- (AUD-67) paid and left a moment ago: the fare still counts
	end
	if c then
		call("Do", "PAID", c.name, amount)
		local payee = DR.PayeeKey and DR.PayeeKey(c)
		if payee and payee ~= W.myKey and DR.ShortOf then
			-- any crew member may take it; the rider was told to pay the payee
			W.Print(W.Lf("%s paid you instead of %s: it counts.", W.ShowName(c.name, "rider", "as"), tostring(DR.ShortShown(payee))))
		end
		local left = tonumber(call("Due", c)) or 0
		if left > 0 and not opts().acceptUnder then
			W.Print(W.Lf("%s paid %s: %s still due.", W.ShowName(c.name, "rider", "as"), W.Money(amount), W.Money(left)))
		else
			W.Print(W.Lf("%s paid %s.", W.ShowName(c.name, "rider", "as"), W.Money(amount)))
		end
	elseif call("IsOpen") and not t.giving then -- a sale (we put something in) is no summon takings
		call("Do", "PAID", t.name or "?", amount)
		W.Print(W.Lf("%s gave you %s.", t.name and W.ShowName(t.name, "rider", "as") or W.L["Somebody"], W.Money(amount)))
	end
end
DR.TradeDone = tradeDone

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
		elseif not (DR.lastTrade and DR.lastTrade.closedAt == now()) and openTradeRecord(true) then
			update()
			t = DR.trade
		end
	end
	if not t then return end
	DR.trade = nil
	t.closedAt = now()
	DR.lastTrade = t
	if t.mine == 1 and t.theirs == 1 then
		-- both sides had accepted: the trade happened unless the game says it failed (its
		-- "Trade complete" line may not reach us)
		t.closedBoth = true
		W.After(1, function() tradeDone(t) end)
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
		if type(v) == "string" and v ~= "" and message == v then return true end
	end
	return false
end

-- (messageType, message) on this client; an older client sends the message alone
local function tradeLine(a, b)
	local message = str(b)
	if not message and type(a) == "string" then message = str(a) end
	if not message then return end
	local t = DR.trade or DR.lastTrade
	if not t or t.counted then return end
	if t.closedAt and now() - t.closedAt > 5 then return end
	if message == ERR_TRADE_COMPLETE then
		t.complete, t.failed = true, nil
		W.After(0.3, function() tradeDone(t) end)
	elseif isFail(message) then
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

-- Once a second. The one who cast the summon opens the trade (the leader when that one is
-- gone): twice at most per rider, 20 s apart, 3 s after landing, never in combat, never
-- over another trade.
-- The payee opens it (2.1: the summoner who cast the rider); nobody does when the payee has
-- no Wuber: the rider trades them by hand and the runner marks it paid.
function DR.PumpTrade()
	local o, t = opts(), now()
	if not call("IsOpen") or o.autoTrade == false or DR.trade or W.InCombat() or raidMode() then return end
	if W.IsBlocked("trade-open") or type(InitiateTrade) ~= "function" then return end
	local last = DR.lastTrade
	if last and last.closedAt and t - last.closedAt < 3 then return end
	local list = call("Sorted")
	if type(list) ~= "table" then return end
	for _, c in ipairs(list) do
		local unit = DR.units and DR.units[c.key]
		if c.state == "arrived" and unit and not c.walked and not c.gifted and (c.tries or 0) > 0 and (tonumber(call("Due", c)) or 0) > 0
			and not (DR.PayeeBlind and DR.PayeeBlind(c))
			and DR.Speaks and DR.Speaks((DR.PayeeKey and DR.PayeeKey(c)) or c.caster)
			and (c.tradeTries or 0) < 2 and t - (c.arrivedAt or t) >= 3 and t - (c.tradeAt or -100) >= 20
			and inTradeRange(unit) then
			c.tradeTries = (c.tradeTries or 0) + 1
			c.tradeAt = t
			asked = { key = c.key, at = t }
			W.Try("trade-open", InitiateTrade, unit)
			return
		end
	end
end

-- A rider whose payee has no Wuber: nobody can watch them pay, so nobody may auto-block them
-- (A's DR.NonPayer reads c.payeeBlind; the console row says "paid? ask Bea").
W.Listen("DRIVE_STATE", function(c)
	if type(c) ~= "table" or not DR.PayeeBlind then return end
	local blind = DR.PayeeBlind(c) or nil
	if c.payeeBlind ~= blind then c.payeeBlind = blind end
end)
