-- 3.0.0: a request with a fare below the driver's is answered with the price, so the rider's chat line for it leaves no row that still
-- waits for the driver to tell it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function told(w, from, kind, what)
	local n = 0
	for _, e in ipairs(w:messages(kind, from)) do if e.text:find("~" .. what, 1, true) then n = n + 1 end end
	return n
end

test("v300 low request: a fare below the driver's is answered with the price, and no row stays behind", function()
	local w = T.newWorld()
	local d = P.driver(w)
	local r = P.rider(w, P.RIDER)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetOpt("skipLowOffers", false)
	local DR = d.W.Drive
	DR.SetPrice(20000)
	w:advance(200)
	d:fire("CHAT_MSG_WHISPER", "WTB summon to " .. d.W.Char().dest .. " for 1g", P.RIDER, "", "", "", "", 0, 0, "", 0, 1, "Player-1-1")
	w:advance(1)
	local k = d.W.Key(P.RIDER)
	eq(DR.customers[k] and DR.customers[k].state, "lead", "control: their chat line made a row")
	w:inject(P.RIDER, r.W.Encode("R", "AbCdEf", d.W.Char().dest, 10000, nil, nil, "3.0.0"), "WHISPER", d)
	w:advance(2)
	ok(told(w, P.DRIVER, "N", "AbCdEf~price") > 0, "answered with the price")
	eq(DR.customers[k], nil, "no row")
	T.clean(w)
end)
