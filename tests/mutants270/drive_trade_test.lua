-- Mutant-killing tests for Wuber/Drive/Trade.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("m270 drive.trade: clearSavedTrade, target money, player item giving(), NPC trade guard", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- L35: TRADE_REQUEST_CANCEL clears saved trade in W.db.drive.trade
	d.W.db.drive = d.W.db.drive or {}
	d.W.db.drive.trade = { name = T.BOB, money = 10000 }
	d:fire("TRADE_REQUEST_CANCEL")
	eq(d.W.db.drive.trade, nil, "TRADE_REQUEST_CANCEL clears W.db.drive.trade")

	-- L126: late NPC trade (UnitIsPlayer returns false on TRADE_MONEY_CHANGED) is ignored
	d.env.UnitName = function(u) if u == "NPC" then return "Innkeeper", nil end return nil end
	d.env.UnitIsPlayer = function() return false end
	d:fire("TRADE_MONEY_CHANGED")
	eq(DR.trade, nil, "non-player NPC trade does not open DR.trade on late update")

	-- L66, L70, L81: Player trade reads target money and detects player item in trade (giving)
	d.env.UnitName = function(u) if u == "NPC" then return T.BOB, nil end return nil end
	d.env.UnitIsPlayer = function(u) return u == "NPC" end
	d.env.GetTargetTradeMoney = function() return 10000 end
	d.env.GetPlayerTradeMoney = function() return 0 end
	d.env.GetTradePlayerItemInfo = function(i) return nil end
	d:fire("TRADE_SHOW")
	ok(DR.trade ~= nil, "player trade opens DR.trade")
	eq(DR.trade.money, 10000, "reads GetTargetTradeMoney")
	eq(DR.trade.giving, false, "giving is false when driver puts no money or item")

	-- Put a player item in slot 1 -> giving becomes true (kills L66 & L81)
	d.env.GetTradePlayerItemInfo = function(i) if i == 1 then return "Conjured Water" end return nil end
	d:fire("TRADE_PLAYER_ITEM_CHANGED", 1)
	eq(DR.trade.giving, true, "giving is true when driver puts an item in trade")

	-- Missing GetTargetTradeMoney returns 0 safely (kills L70)
	local oldGTM = d.env.GetTargetTradeMoney
	d.env.GetTargetTradeMoney = nil
	d:fire("TRADE_MONEY_CHANGED")
	eq(DR.trade.money, 0, "missing GetTargetTradeMoney falls back to 0")
	d.env.GetTargetTradeMoney = oldGTM
	d:fire("TRADE_CLOSED")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
