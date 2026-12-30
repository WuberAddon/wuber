-- With several riders owing, the button that waits for the gold names the first and counts the others, as it does while a summon runs
-- (Wuber/Drive/Plan.lua, idlePlan).
local T = ...
local test, eq = T.test, T.eq
local S = dofile(T.dir .. "/v3_mend_queue/setup.lua")(T)
local DAN, EVE = S.DAN, S.EVE

test("riders who owe: the waiting button counts the others behind the first", function()
	local w, d, DR = S.start()
	S.join(w, d, DAN)
	S.join(w, d, EVE)
	S.bring(w, d, DAN)
	S.bring(w, d, EVE)
	w:advance(1)
	local price = d.W.Plain and S.row(d, DAN).price
	local fare = ("%dg"):format(price / 10000)
	eq(S.says(d), ("Waiting for Dan's %s (+1)"):format(fare), "two owe")
	DR.Do("PAID", DAN, price)
	w:advance(1)
	for _ = 1, 3 do if S.state(d, DAN) ~= "done" then S.click(d) w:advance(1) end end
	eq(S.says(d), ("Waiting for Eve's %s"):format(fare), "one owes: no count")
	T.clean(w)
end)
