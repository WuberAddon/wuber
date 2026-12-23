-- 20261219-071759-H-Wuber-Net-Requests-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle Net.Requests: declining a new request as full keeps the rider's accepted ride", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot(T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = 10000 })
	w:advance(3)

	w:inject(T.TESTCHAR, "R~1~oldrid~Ratchet~10000", "WHISPER", d)
	w:advance(0.5)
	ok(d.W.AcceptRequest("oldrid", 5, T.TESTCHAR), "existing request accepted")

	local maxIn = d.W.Mod("Net.Base").NETK.MAX_INCOMING
	for i = 1, maxIn do
		d.W.incoming[#d.W.incoming + 1] = {
			id = "oth" .. i,
			buyer = "Other" .. i,
			buyerKey = "other" .. i,
			name = "Other" .. i,
			dest = "Ratchet",
			price = 10000,
			state = "new",
			at = 0,
		}
	end

	w:inject(T.TESTCHAR, "R~1~newrid~Ratchet~10000", "WHISPER", d)
	w:advance(0.5)

	local keptOld, addedNew = false, false
	for _, r in ipairs(d.W.incoming) do
		if r.id == "oldrid" then keptOld = true end
		if r.id == "newrid" then addedNew = true end
	end
	eq(addedNew, false, "new request is declined when incoming is full")
	eq(keptOld, true, "existing accepted ride stays in W.incoming")
	T.clean(w)
end)
