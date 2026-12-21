local T = ...

-- 20261220-111405-H-Wuber-Net-Transport-lua
do
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle transmit does not call done when a whispered message fails to send", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:addBot("Pingbot", { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(30) -- full burst so priority-4 F transmits immediately
	r.env.C_ChatInfo.SendAddonMessage = function() return 1 end -- send failure
	local called = false
	local TM = r.W.Mod("Net.Transport")
	local queued = TM.enqueue("WHISPER", "Pingbot", "F", "F~1~x~y", nil, function(lost)
		called = lost and "lost" or "sent"
	end)
	ok(queued, "setup: message should be queued")
	w:advance(1)
	eq(called, false, "done must not be called as 'sent' when SendAddonMessage failed")
	T.clean(w)
end)
end

-- 20261219-083612-H-Wuber-Net-Transport-lua
do
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle ORDER.next keeps saved orderLast across /reload before DAY0", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	c.env.GetServerTime = function() return 1775000000 end -- 1 Apr 2026, before ORDER.DAY0 (1 Nov 2026)
	local ORDER = c.W.Mod("Net.Transport").ORDER
	ORDER.loaded, ORDER.last = false, 0
	c.W.Char().orderLast = nil

	local last
	for _ = 1, 5 do last = ORDER.next() end
	eq(last, 5, "setup: five calls produce 1..5")
	eq(c.W.Char().orderLast, 5, "setup: orderLast persisted on character")

	-- simulate /reload: module state resets while W.Char().orderLast remains
	ORDER.loaded, ORDER.last = false, 0
	local after = ORDER.next()
	ok(after > last, "ORDER.next() after /reload must exceed " .. tostring(last) .. ", got " .. tostring(after))
	T.clean(w)
end)
end
