-- 3.0.0: this client asks a driver of whom it only heard from others. An answer is that driver's own message: another driver's word for the
-- same row, however new, is none. So a check stays open until the driver speaks or the whisper bounces, and nobody who said "gone" of a
-- driver who stays silent is blamed for it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local WHO, TELLER, THIRD = "Quiet Driver", "Teller Test", "Third Teller"

local function say(w, r, name, chat)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = "Ratchet", "1413", "500", "500", "15000", "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "2", "4", r.W.VERSION, "0", "1", "1"
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), chat or "WHISPER", r)
end

-- a rider who has heard both tellers themselves; outcomes: what Net.RingTrust counts for a checked row
local function world()
	local w = T.newWorld({ seed = 5 })
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(5)
	say(w, r, TELLER)
	say(w, r, THIRD)
	w:advance(1)
	local TR, outcomes = r.W.Mod("Net.RingTrust"), {}
	local checked = TR.checked
	TR.checked = function(from, key, alive) outcomes[#outcomes + 1] = { from = from, key = key, alive = alive } return checked(from, key, alive) end
	return w, r, TR, outcomes
end
-- a row the rider holds on a teller's word alone
local function hold(r, from)
	local W, RR = r.W, r.W.Mod("Net.RingRider")
	local key, t = W.Key(WHO), W.Now()
	W.drivers[key] = RR.inner.buildRow({ key = key, name = WHO, state = "o", price = 15000, age = 5 }, "Ratchet", W.Key(from), t)
	RR.L.told[key] = { vouchers = { [W.Key(from)] = t }, firsts = { [W.Key(from)] = true }, tellers = { [W.Key(from)] = true }, since = t }
end
-- a teller passes the driver on as heard a second ago
local function pass(r, from)
	local W = r.W
	W.Mod("Net.RingTurn").passed(W.Key(from), { { key = W.Key(WHO), name = WHO, state = "o", price = 15000, age = 1, mark = 1, place = "Ratchet" } })
end
local function asked(w, r)
	local n = 0
	for _, e in ipairs(w:messages("Q", r.player.name, "WHISPER")) do if e.target == WHO then n = n + 1 end end
	return n
end
local function untilAsked(w, r)
	for _ = 1, 60 do if asked(w, r) > 0 then return end w:advance(1) end
	error("the driver was never asked", 2)
end

for _, there in ipairs({ true, false }) do
	test("v300 told row: a check of a passed-on row waits for the driver, " .. (there and "who then answers" or "whose name does not exist"), function()
		local w, r, TR, outcomes = world()
		if there then w:addBot(WHO, { spot = "Ratchet" }) end
		hold(r, TELLER)
		w:advance(1)
		local key = r.W.Key(WHO)
		ok(r.W.drivers[key] and r.W.drivers[key].told, "control: a passed-on row")
		TR.selfAudit(r.W.Key(TELLER), { [key] = true })
		eq(TR.stats().suspicions, 1, "control: the check is open")
		untilAsked(w, r)
		if there then
			w:advance(3)
			pass(r, THIRD)
			eq(r.W.drivers[key].heard, r.W.Now() - 1, "control: the row is as new as that word")
			w:advance(2)
			eq(#outcomes, 0, "the word of another driver is no answer")
			say(w, r, WHO)
		end
		w:advance(2)
		eq(#outcomes, 1, "one outcome")
		eq(outcomes[1].alive, there, "their own answer, or the bounce")
		T.clean(w)
	end)
end

test("v300 told row: a driver who stays silent after 'gone' was said is no strike for the one who said it", function()
	local w, r, TR = world()
	local W, key = r.W, r.W.Key(WHO)
	say(w, r, WHO)
	w:advance(1)
	ok(W.drivers[key] and not W.drivers[key].told, "control: heard first-hand")
	TR.goneSaid(W.Key(TELLER), key, true)
	untilAsked(w, r)
	w:advance(1)
	-- (what Net.RingTurn does when the question stays unanswered: the row counts as passed on from now)
	local t, d = W.Now(), W.drivers[key]
	d.told, d.toldBy, d.toldAt, d.toldAge = true, W.Key(TELLER), t, 0
	W.Mod("Net.RingRider").L.told[key] = { vouchers = { [W.Key(TELLER)] = t }, firsts = {}, tellers = {}, since = t }
	w:advance(3)
	pass(r, THIRD)
	eq(d.heard, W.Now() - 1, "control: the row is as new as that word")
	w:advance(3)
	eq(TR.stats().falseGone[W.Key(TELLER)], nil, "no strike: the driver has not spoken")
	say(w, r, WHO)
	w:advance(2)
	eq(TR.stats().falseGone[W.Key(TELLER)], 1, "their own message proves the report wrong")
	T.clean(w)
end)
