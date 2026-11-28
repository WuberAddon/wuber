-- fga f (events fired): the driver's trade handler re-reads the window when the player's own items change (TRADE_PLAYER_ITEM_CHANGED)
-- and when the window is updated (TRADE_UPDATE). Both were listened to and known to the fake, and no test ever sent them; the gate in
-- f_fired_events_test.lua found it. Here each one is sent and the handler is shown to have run (it reads the partner's money again).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openTrade()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, "Wuber Rocks")
	w:advance(2)
	ok(w:openTrade(r, d), "the trade opens")
	w:advance(1)
	return w, d, r
end

for _, event in ipairs({ "TRADE_PLAYER_ITEM_CHANGED", "TRADE_UPDATE" }) do
	test("fga f trade: " .. event .. " makes the driver's trade handler read the window again", function()
		local w, d, r = openTrade()
		ok(d.W.Drive.trade, "control: the driver sees a trade")
		local reads, real = 0, d.env.GetTargetTradeMoney
		d.env.GetTargetTradeMoney = function(...) reads = reads + 1 return real(...) end
		d:fire(event, 1)
		ok(reads > 0, event .. ": the handler ran (it asked for the partner's money " .. reads .. " times)")
		d.env.GetTargetTradeMoney = real
		T.clean(w)
	end)
end
