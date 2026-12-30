-- 3.0.0: a Mage who cannot take an order says so at once, to every buyer. One buyer gets as many of those answers as their own Wuber can ask
-- for, and no more: the other messages of the Mage's window do not wait behind them.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE = T.ANA

local function order(w, m, from, i)
	if not w:player(from) then w:addBot(from, { spot = "Orgrimmar" }) end
	w:inject(from, "O~1~o~e1~" .. ("A%05d"):format(i) .. "~1454~wx1", "WHISPER", m)
end
local function answers(w, to)
	local n = 0
	for _, e in ipairs(w:messages("O", MAGE, "WHISPER")) do if (not to or e.target == to) and e.text:find("~d~", 1, true) then n = n + 1 end end
	return n
end
local function mage(delivering)
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(delivering)
	w:advance(20)
	return w, m
end

for _, delivering in ipairs({ false, true }) do
	test("v300 eats refusals: every buyer hears it, one who asks on and on only a few times, Delivering " .. (delivering and "on without stock" or "off"), function()
		local w, m = mage(delivering)
		for i = 1, 50 do order(w, m, T.CAL, i) end
		w:advance(1)
		ok(m.W.QueueLength() <= 6, "messages waiting: " .. m.W.QueueLength())
		order(w, m, T.BEA, 60)
		w:advance(8)
		eq(answers(w, T.BEA), 1, "another buyer is answered")
		w:advance(60)
		eq(answers(w, T.CAL), 6, "the same buyer a few times")
		w:advance(580)
		order(w, m, T.CAL, 61)
		w:advance(5)
		eq(answers(w, T.CAL), 7, "and again ten minutes later")
		T.clean(w)
	end)
end

test("v300 eats refusals: a rush of ten buyers at once, all are answered in time", function()
	local w, m = mage(false)
	for i = 1, 10 do order(w, m, "Buyer " .. string.char(64 + i) .. "x", i) end
	w:advance(15)
	eq(answers(w), 10)
	T.clean(w)
end)
