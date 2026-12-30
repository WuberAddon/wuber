-- Net/Vig.lua (2.9.6): the proof of a VIG mark on the wire, and what a rider makes of a claim. (3.0.1) A false claim
-- means no gold and nothing else: that driver is listed, by their price, like everybody. The honest ones have tests of their own ("honest: ..."). Real network code
-- on both sides (light clients), real proofs made with the test key.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/vig.lua")

local GOLD, SPY, OTHER = "Vig Lock", "Gold Rider", "Pop Lock"
local JONES = V.proof("Ana Smith-Jones-Realm5")

local function marks(c) return c.W.Mod("Net.Vig").marks() end
local function client(w, name, o)
	local c = Swarm.addClient(w, name, o)
	c.W.VERSION = o.ver or "2.9.6"
	V.use(c.W)
	return c
end
-- mark: "real" (holds a proof), "bare" (an edited copy that sets the flag alone), "wrong" (one that sends somebody else's proof)
local function claimant(c, mark)
	local W = c.W
	if mark == "real" then
		ok(V.unlock(W), "the proof is taken")
	elseif mark == "bare" or mark == "wrong" then
		W.VigFlag = function() return "1" end
		if mark == "wrong" then W.VigProof = function() return V.proof(OTHER) end end
	end
end
-- a driver (o.mark), open, and a rider with the window open, both on 2.9.6
local function scene(o)
	o = o or {}
	local w = T.newWorld()
	local d = client(w, GOLD, { light = true, driver = true, ver = o.ver })
	local r = client(w, SPY, { light = true, ver = o.riderVer })
	claimant(d, o.mark)
	if o.before then o.before(w, d, r) end
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	Swarm.setWindow(r, true)
	w:advance(5)
	return w, d, r, r.W.Key(GOLD)
end
local function listed(r, key)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == key then return true end end
	return false
end
local function sent(w, kind, from, to)
	local n = 0
	for _, m in ipairs(w:messages(kind, from)) do if to == nil or m.target == to then n = n + 1 end end
	return n
end
-- questions for a proof
local function asks(w, from)
	local n = 0
	for _, m in ipairs(w:messages("Q", from, "WHISPER")) do
		local f = {}
		for v in (m.text .. "~"):gmatch("(.-)~") do f[#f + 1] = v end
		if f[13] == "1" then n = n + 1 end
	end
	return n
end
-- messages of a kind from name (and to name, when given) never arrive, on the channel or by whisper
local function lose(w, kind, from, chatType)
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, chat, ...)
		if c.player.name == from and text:match("^([^~]*)") == kind and (not chatType or chat == chatType) then
			w.lostOnes = (w.lostOnes or 0) + 1
			return 0
		end
		return real(self, c, prefix, text, chat, ...)
	end
end
-- That player is online without a client: what is whispered to them is noted, and they never answer.
local function exists(w, r, name)
	local Key = r.W.Key
	if w.ghosts then w.ghosts[Key(name)] = true return end
	w.ghosts = { [Key(name)] = true }
	local real = w.sendAddon
	w.sendAddon = function(self, c, prefix, text, chat, target, ...)
		if chat == "WHISPER" and w.ghosts[Key(target) or ""] then
			self.addonLog[#self.addonLog + 1] = { prefix = prefix, text = text, chatType = chat, target = target, from = c.player.name, result = 0 }
			return 0
		end
		return real(self, c, prefix, text, chat, target, ...)
	end
end
-- a D of that driver, as an edited or an honest copy could send it
local function hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then exists(w, r, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", o.state or "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[25], f[34] = o.flag or "", o.held or ""
	f[29] = ({ ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D" })[r.W.Ruleset() or ""] or "" -- (known to be on my ruleset: no whisper to see whether they can be reached)
	w:inject(name, "D~1~" .. table.concat(f, "~"), o.chat or "CHANNEL", o.chat == "WHISPER" and r or nil)
	w:advance(0.5)
end
-- a VG of that name with this proof; o: stamp, format, text pieces' own names
local function prove(w, r, name, text, o)
	o = o or {}
	local key = r.W.Key(name)
	local wire = r.W.Encode("VG", o.format or "2", o.stamp or r.W.Mod("Net.Vig").stamp(text, key), text:sub(1, 60), text:sub(61, 120), text:sub(121))
	ok(#wire <= 250, "fits in one message: " .. #wire)
	w:inject(name, wire, "WHISPER", r)
	w:advance(1)
end

---------------------------------------------------------------------------
-- 1. The way of a proof
---------------------------------------------------------------------------

test("vig proof: a driver's proof reaches a rider, who then shows the gold and lists them by the price; every message is under 250 bytes", function()
	local w, d, r, key = scene({ mark = "real" })
	eq(d.W.VigFlag(), "1")
	hear(w, r, "Cheap Lock", { price = 5000 })
	r.W.drivers[key].price = 9000
	w:advance(100)
	eq(r.W.IsVig(key), true, "gold")
	eq(r.W.DriversSorted()[2].key, key, "the dearer one is second in the list, gold or not (3.0.0)")
	eq(d.W.IsVig(d.W.myKey), true)
	ok(sent(w, "VG", GOLD) >= 1, "a proof went out")
	for _, m in ipairs(w:messages()) do ok(#m.text <= 250, m.text:sub(1, 2) .. " " .. #m.text .. " bytes") end
	T.clean(w)
end)

test("vig proof: on the channel after a D, a few times in a quarter of an hour; by whisper only to who asks", function()
	local w, _, r = scene({ mark = "real" })
	w:advance(900)
	local n = #w:messages("VG", GOLD, "CHANNEL")
	ok(n >= 1 and n <= 4, "on the channel in 15 minutes: " .. n)
	ok(sent(w, "VG", GOLD, SPY) <= asks(w, SPY), "whispered only as an answer")
	ok(r.W.IsVig(GOLD))
	T.clean(w)
end)

test("vig proof: a rider who misses the one on the channel asks once and has the gold", function()
	local w, _, r, key = scene({ mark = "real", before = function(w) lose(w, "VG", GOLD, "CHANNEL") end })
	w:advance(200)
	eq(r.W.IsVig(key), true, "gold by whisper")
	eq(asks(w, SPY), 1, "one question")
	T.clean(w)
end)

-- (the channel carries the proof once in some minutes: whoever logs in between has to ask)
test("vig proof: a rider who logs in between two of them on the channel asks for it soon, and once", function()
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		local d = client(w, GOLD, { light = true, driver = true })
		claimant(d, "real")
		T.settle(w)
		ok(d.W.SetDriving(true) ~= false, "online")
		w:advance(60 + 40 * seed)
		local r = client(w, SPY, { light = true })
		w:advance(1)
		Swarm.setWindow(r, true)
		local key, row, gold = r.W.Key(GOLD), nil, nil
		for s = 1, 120 do
			w:advance(1)
			row = row or r.W.drivers[key] and s
			gold = gold or r.W.IsVig(key) and s
		end
		ok(row and gold, "seed " .. seed .. ": listed and proven")
		ok(gold - row <= 30, "seed " .. seed .. ": proven " .. gold - row .. " s after the row was there")
		eq(asks(w, SPY), 1, "seed " .. seed .. ": one question")
		T.clean(w)
	end
end)

test("vig proof: a moment in which my world is not known forgets nothing; another world does, also after such a moment", function()
	local w, _, r, key = scene({ mark = "real" })
	hear(w, r, "Thief Lock", { flag = "1", held = "1" })
	prove(w, r, "Thief Lock", (V.proof(OTHER)))
	w:advance(100)
	eq(r.W.IsVig(key), true, "proven")
	eq(r.W.IsVig("Thief Lock"), false, "and a wrong one is no gold")
	eq(r.W.IsHidden("Thief Lock"), false, "but listed")
	local W, known, asked = r.W, r.W.RulesetKnown, asks(w, SPY)
	W.RulesetKnown = function() end
	for _ = 1, 5 do
		w:advance(1)
		eq(W.IsVig(key), true, "not known: as it was")
	end
	W.RulesetKnown = known
	w:advance(5)
	eq(W.IsVig(key), true, "known again")
	eq(W.IsVig("Thief Lock"), false, "the wrong one still has no gold")
	eq(asks(w, SPY), asked, "nothing is asked again")
	-- not known, and then another one
	W.RulesetKnown = function() end
	w:advance(3)
	W.RulesetKnown = function() return "EU-RP" end
	w:advance(2)
	eq(W.IsVig(key), false, "another world: what was judged in the first one is gone")
	eq(W.IsHidden("Thief Lock"), false, "for the wrong one too")
	w:advance(60)
	eq(W.IsVig(key), false, "and the proof does not count there")
	W.RulesetKnown = known
	T.clean(w)
end)

test("vig proof: a VIG rider shows the proof to the driver they book, once", function()
	local w, d, r, key = scene()
	claimant(r, "real")
	eq(d.W.IsVig(SPY), false)
	ok(r.W.RequestRide(key), "asked")
	w:advance(10)
	eq(d.W.IsVig(SPY), true, "the driver sees a VIG")
	eq(sent(w, "VG", SPY, GOLD), 1)
	ok(sent(w, "R", SPY, GOLD) >= 1)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. My own mark
---------------------------------------------------------------------------

-- how often the friendly line was printed from here on
local function told(c)
	local n = 0
	c.W.Print = function(text) if tostring(text):find("needs a new code", 1, true) then n = n + 1 end end
	return function() return n end
end

test("vig own: the proof is this character's, kept per character; db.vig alone means nothing; one friendly line", function()
	local w = T.newWorld()
	local c = client(w, GOLD, { light = true, saved = { Wuber = { vig = true, vigNo = 12, vigSeen = true } } })
	local W, lines = c.W, told(c)
	T.settle(w)
	eq(W.VigFlag(), nil, "the old unlock claims nothing")
	eq(W.IsVig(W.myKey), false)
	w:advance(60)
	w:advance(600)
	eq(lines(), 1, "told once")
	eq(W.UnlockVig((V.proof(SPY))), false, "another character's proof")
	eq(W.VigFlag(), nil)
	ok(W.UnlockVig("  " .. V.proof(GOLD) .. " "), "with spaces around it")
	eq(select(2, W.VigProof()), select(2, V.proof(GOLD)))
	eq(W.VigFlag(), "1")
	-- a second character of the same account: nothing until it has its own
	local saved = w:logout(c)
	local c2 = client(w, SPY, { light = true, saved = saved })
	w:advance(60)
	eq(c2.W.VigFlag(), nil, "the other character claims nothing")
	ok(V.unlock(c2.W), "its own proof")
	saved = w:logout(c2)
	-- a relog, and the first character still has its mark
	local c3 = client(w, GOLD, { light = true, saved = saved })
	lines = told(c3)
	w:advance(60)
	eq(c3.W.VigFlag(), "1", "both are kept")
	eq(lines(), 0, "never told again")
	-- without the check, or with one that fails, there is no mark and no error
	local key, text = c3.W.myKey, V.proof(GOLD)
	for _, check in ipairs({ function() error("boom") end, false }) do
		c3.W.ProofCheck = check or nil
		c3.W.db.vigProofs[key] = text .. (check and " " or "  ") -- (another text: the last answer is not used again)
		eq(c3.W.VigFlag(), nil)
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. False marks
---------------------------------------------------------------------------

test("vig false: a wrong proof is no gold, and the driver stays listed like everybody, also when the claim is taken back", function()
	local w, d, r, key = scene({ mark = "wrong" })
	eq(listed(r, key), true, "listed until it is certain")
	w:advance(200)
	eq(r.W.IsVig(key), false, "no gold")
	eq(marks(r)[key].wrong, true, "the proof was checked and is wrong")
	eq(r.W.IsHidden(key), false)
	eq(listed(r, key), true, "still in the list")
	ok(r.W.drivers[key], "among the drivers")
	eq(r.W.hiddenDrivers[key], nil, "not kept aside")
	eq(r.W.HiddenByMe(key), false, "not the player's own doing")
	eq(next(r.W.db.hidden or {}), nil, "nothing is saved")
	local proofs = asks(w, SPY)
	w:advance(600)
	eq(listed(r, key), true, "ten minutes later too")
	eq(asks(w, SPY), proofs, "and nobody asks for the proof again")
	-- the claim is taken back
	d.W.VigFlag, d.W.VigProof = function() end, function() end
	d.W.SendBeacon()
	w:advance(12)
	eq(listed(r, key), true, "claim withdrawn: listed as before")
	eq(r.W.IsHidden(key), false)
	T.clean(w)
end)

test("vig false: a proof that comes after a wrong one gives the gold", function()
	local w, d, r, key = scene({ mark = "wrong" })
	w:advance(200)
	eq(listed(r, key), true)
	eq(r.W.IsVig(key), false)
	d.W.VigProof = function() return V.proof(GOLD) end
	w:advance(330) -- (the next one on the channel)
	eq(listed(r, key), true)
	eq(r.W.IsVig(key), true)
	T.clean(w)
end)

test("vig false: a claim without any proof is asked three times, minutes apart, and stays listed without the gold", function()
	local w, _, r, key = scene({ mark = "bare" })
	w:advance(150)
	eq(asks(w, SPY), 1)
	eq(listed(r, key), true, "one answer without a proof")
	w:advance(200)
	eq(asks(w, SPY), 2)
	eq(listed(r, key), true, "two")
	w:advance(300)
	eq(asks(w, SPY), 3)
	eq(listed(r, key), true, "three")
	eq(r.W.IsVig(key), false)
	w:advance(900)
	eq(asks(w, SPY), 3, "never a fourth")
	eq(listed(r, key), true, "and listed for as long as they are open")
	T.clean(w)
end)

test("vig false: somebody else's proof is worth nothing to who sends it, whatever name the message holds", function()
	local w, _, r = scene()
	local stolen = V.proof(OTHER)
	hear(w, r, "Thief Lock", { flag = "1", held = "1" })
	prove(w, r, "Thief Lock", stolen)
	w:advance(20)
	eq(r.W.IsVig("Thief Lock"), false, "no gold for the thief")
	eq(r.W.IsHidden("Thief Lock"), false, "listed like everybody")
	eq(r.W.IsVig(OTHER), false, "and none for a name that was never heard")
	eq(marks(r)[r.W.Key(OTHER)], nil)
	-- the owner is not hurt by the copy
	hear(w, r, OTHER, { flag = "1", held = "1" })
	prove(w, r, OTHER, stolen)
	w:advance(5)
	eq(r.W.IsVig(OTHER), true)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 4. Honest drivers
---------------------------------------------------------------------------

test("vig honest: an older Wuber's mark or one of an unknown version: no gold, by its price, never asked, never left out", function()
	local w, _, r = scene()
	hear(w, r, "Cheap Lock", { price = 5000 })
	for name, ver in pairs({ ["Old Lock"] = "2.9.5", ["Older Lock"] = "2.8.0", ["Dark Lock"] = "" }) do
		for _ = 1, 4 do
			hear(w, r, "Cheap Lock", { price = 5000 })
			hear(w, r, name, { ver = ver, flag = "1", price = 9000 })
			eq(listed(r, r.W.Key(name)), true, name .. ": listed")
			eq(r.W.IsVig(name), false, name .. ": no gold")
			ok(r.W.DriversSorted()[1].key ~= r.W.Key(name), name .. ": not at the top")
			w:advance(100)
		end
	end
	eq(asks(w, SPY), 0, "nobody is asked for a proof they cannot have")
	T.clean(w)
end)

local function honest(title, o, after)
	test("vig honest: " .. title, function()
		o.mark = o.mark or "real"
		local w, d, r, key = scene(o)
		local lost = false
		for _ = 1, 24 do
			w:advance(60)
			if r.W.IsHidden(key) then lost = true end
		end
		eq(lost, false, "never left out in 24 minutes")
		eq(listed(r, key), true, "listed")
		if after then after(w, d, r, key) end
		T.clean(w)
	end)
end

honest("every proof is lost, every D arrives", { before = function(w) lose(w, "VG", GOLD) end }, function(w, _, r, key)
	eq(r.W.IsVig(key), false, "no gold")
	-- (2.9.19: they answered each time that they hold one, so these questions were lost on the way and are not counted as their
	-- three; asked again at growing distances, NETK.VIG_ASKS_ALL times at most: tests/net/marks_reach_test.lua)
	local n = asks(w, SPY)
	ok(n >= 3 and n <= r.W.Mod("Net.Base").NETK.VIG_ASKS_ALL, "asked a few times: " .. n)
	ok((w.lostOnes or 0) >= 3, "proofs were lost: " .. tostring(w.lostOnes))
end)

honest("the driver's outbox gives every proof up (throttled)", { before = function(_, d)
	for _, f in ipairs({ "SendTo", "SendChannel" }) do
		local real = d.W[f]
		d.W[f] = function(a, b, ...) if a == "VG" or b == "VG" then return false end return real(a, b, ...) end
	end
end })

honest("the rider's questions are lost", { before = function(w)
	lose(w, "VG", GOLD)
	lose(w, "Q", SPY)
end })

honest("the rider's account cannot send (a trial account)", { before = function(w, _, r)
	lose(w, "VG", GOLD)
	r.addonFails = true
end })

honest("a proof made with a key this rider does not know yet (a newer Wuber)", { before = function(_, d)
	d.W.VERSION = "2.9.9"
	d.W.Mod("Core.Proof").PUBLIC = ("f"):rep(256)
	d.W.VigProof = function() return "5." .. ("B"):rep(170) .. "A" end
	d.W.VigFlag = function() return "1" end
end }, function(w, _, r, key)
	ok(sent(w, "VG", GOLD) >= 1, "it was sent")
	eq(r.W.IsVig(key), false)
	eq(marks(r)[key].doubt, true)
end)

honest("a number this rider knows as revoked and the driver does not", { before = function(_, _, r) r.W.VIG_REVOKED = { [9] = true } end },
	function(_, _, r, key) eq(r.W.IsVig(key), false, "but no gold") end)

-- The check's file is missing (a /reload with the old file list), throws, or answers false to everything: also a false mark stays listed.
for what, break_ in pairs({
	["is missing"] = function(W) W.ProofCheck = nil end,
	["throws"] = function(W) W.ProofCheck = function() error("boom") end end,
	["fails inside"] = function(W) W.Mod("Core.Proof").Sha256 = function() error("boom") end end,
	["counts wrongly"] = function(W) W.Mod("Core.Proof").Sha256 = function() return ("x"):rep(32) end end,
	["has a broken key"] = function(W) W.Mod("Core.Proof").PUBLIC = "nonsense" end,
}) do
	for _, mark in ipairs({ "real", "wrong", "bare" }) do
		honest("the rider's check " .. what .. " (" .. mark .. ")", { mark = mark, before = function(_, _, r) break_(r.W) end },
			function(_, _, r, key) eq(r.W.IsVig(key), false, "nobody has gold") end)
	end
end

test("vig honest: a missing check is named, so that login says to restart the game", function()
	local w = T.newWorld()
	local W = T.rider(w, SPY).W
	T.settle(w)
	local function missing() return "," .. table.concat(W.MissingParts(), ",") .. "," end
	eq(missing(), ",,", "nothing missing")
	W.ProofCheck = nil
	eq(missing(), ",Core_Proof,")
	T.clean(w)
end)

test("vig honest: a check that fails once is made again before it counts", function()
	local w, _, r, key = scene({ mark = "real", before = function(_, _, r)
		local real, n = r.W.ProofCheck, 0
		r.W.ProofCheck = function(...) n = n + 1 if n == 1 then return false end return real(...) end
	end })
	w:advance(200)
	eq(r.W.IsHidden(key), false)
	eq(r.W.IsVig(key), true)
	T.clean(w)
end)

test("vig honest: a proof cut short, garbled or in a newer format says nothing against its sender", function()
	local w, _, r = scene()
	local good = V.proof(OTHER)
	local key = r.W.Key(OTHER)
	local mine = r.W.Mod("Net.Vig").stamp(good, key)
	local function tryOne(what, text, o)
		hear(w, r, OTHER, { flag = "1", held = "1" })
		prove(w, r, OTHER, text, o)
		w:advance(20)
		hear(w, r, OTHER, { flag = "1", held = "1" })
		eq(listed(r, key), true, what)
		eq(r.W.IsVig(key), false, what)
		eq(marks(r)[key].wrong, nil, what)
	end
	tryOne("cut short", good:sub(1, 120), { stamp = mine })
	tryOne("cut short, with a stamp of its own", good:sub(1, 120))
	tryOne("a letter changed on the way", (good:sub(1, 40) .. (good:sub(41, 41) == "x" and "y" or "x") .. good:sub(42)), { stamp = mine })
	tryOne("a newer format", good, { format = "3" })
	for _, wire in ipairs({ "VG~1", "VG~1~2", "VG~1~2~~~~", "VG~1~~~~~~~~~~~" }) do
		w:inject(OTHER, wire, "WHISPER", r)
		w:advance(2)
	end
	eq(listed(r, key), true)
	prove(w, r, OTHER, good)
	w:advance(5)
	eq(r.W.IsVig(key), true, "the whole one counts")
	T.clean(w)
end)

-- Names which may be read in more than one way. { sender, proof, gold? }: gold only when nothing but a server's realm was cut off
-- and the proof was made for exactly the key of their row.
test("vig honest: a name that can be read in more than one way: never left out, and gold only from the proof of its own key", function()
	local w, _, r = scene()
	local W = r.W
	local ana, wrong = V.proof("Ana Smith"), V.proof("Bob Stone")
	for _, c in ipairs({
		-- a hyphen after the space, without and with a realm: perhaps another person's surname
		{ "Ana Smith-Jones", ana }, { "Ana Smith-Jones-Realm5", ana }, { "Ana Smith-Jones-CAMWOW EU4 Realm 7", ana },
		{ "Ana Smith-Jones", JONES }, { "Ana Smith-Jones-Realm5", JONES }, { "Ana-Smith-Jones", JONES }, { "Ana-Smith-Jones-Realm5", JONES },
		-- a realm nobody told us of
		{ "Ana Smith-Faerlina", ana }, { "Ana Smith-Azjol-Nerub", ana }, { "Ana-Smith-Faerlina", ana },
		{ "Dan-Faerlina", (V.proof("Dan-CAMWOWEU4Realm7PvE")) }, { "Jean-Luc-Picard-Faerlina", (V.proof("Jean-Luc Picard")) },
		-- the "-" for the space
		{ "Ana-Smith", ana, true }, { "Ana-Smith-Realm5", ana, true }, { "Jean-Luc Picard", (V.proof("Jean-Luc-Picard")), true },
		-- letters whose small form is not the same everywhere: exactly as typed
		{ "Élodie Müller", (V.proof("Élodie Müller")), true }, { "Élodie Müller", (V.proof("élodie müller")) },
		{ "Élodie Müller-Realm5", (V.proof("Élodie Müller")), true }, { "Åsa Öberg", (V.proof("Åsa-Öberg")), true },
		{ "Анна Лифт", (V.proof("Анна-Лифт")), true }, { "Zoë-Maël D’Arc", (V.proof("Zoë-Maël D’Arc")), true },
	}) do
		local name, proof = c[1], c[2]
		local key = W.Key(name)
		for _, text in ipairs({ proof, wrong }) do
			local what = name .. (text == wrong and " with a wrong proof" or " with a proof")
			W.Mod("Net.Vig").reset()
			for _ = 1, 2 do hear(w, r, name, { flag = "1", held = "1" }) end
			prove(w, r, name, text)
			w:advance(40)
			hear(w, r, name, { flag = "1", held = "1" })
			eq(W.IsHidden(key), false, what)
			ok(listed(r, key), what .. ": listed (" .. tostring(W.HeardDriver(key) and "aside or another ruleset" or "no row") .. ")")
			eq(W.IsVig(key), text ~= wrong and c[3] == true, what .. ": gold")
			eq(W.IsVig(name), text ~= wrong and c[3] == true, what .. ": gold by the name")
			local top = W.DriversSorted()[1]
			if text == wrong then ok(not W.IsVig(top.key), what .. ": not at the top") end
			-- nor is a claim without any proof
			local m = marks(r)[key]
			if m then m.wrong, m.held, m.doubt = nil, false, nil end
			hear(w, r, name, { flag = "1" })
			w:advance(3)
			eq(listed(r, key), true, what .. ": and without one")
		end
		W.drivers[key] = nil
	end
	-- the same wrong proof from a name with one spelling
	for _, name in ipairs({ "Cy Plain", "Cy Plainer-CAMWOWEU4Realm7PvE", "Cy Plainest-CAMWOW EU4 Realm 7" }) do
		hear(w, r, name, { flag = "1", held = "1" })
		prove(w, r, name, wrong)
		w:advance(20)
		eq(listed(r, W.Key(name)), true, name .. ": listed")
		eq(W.IsVig(name), false, name .. ": no gold")
	end
	T.clean(w)
end)

test("vig honest: a character with such a name takes the proof exactly when the others would believe it", function()
	for _, c in ipairs({
		{ "Ana Smith-Jones", JONES }, { "Ana Smith-Jones", (V.proof("Ana Smith")) }, { "Élodie Müller", (V.proof("élodie müller")) },
		{ "Élodie Müller", (V.proof("Élodie Müller")), true }, { "Jean-Luc Picard", (V.proof("Jean-Luc-Picard")), true },
	}) do
		local w = T.newWorld()
		local d = client(w, c[1], { light = true })
		T.settle(w)
		eq(d.W.UnlockVig((V.proof("Bob Stone"))), false, c[1] .. ": not somebody else's")
		eq(d.W.UnlockVig(c[2]), c[3] == true, c[1])
		eq(d.W.VigFlag(), c[3] and "1" or nil)
		T.clean(w)
	end
end)

test("vig honest: a table or a K from a third person neither gives nor takes a mark", function()
	local w, _, r = scene()
	local key = r.W.Key("Far Lock")
	exists(w, r, "Far Lock")
	exists(w, r, "Mean Lock")
	w:inject("Mean Lock", r.W.Encode("K", "Far Lock", "1"), "WHISPER", r)
	w:inject("Mean Lock", r.W.Encode("VG", "2", "1", "Far Lock"), "WHISPER", r)
	w:advance(5)
	eq(marks(r)[key], nil, "nothing is known of who was named")
	hear(w, r, "Far Lock")
	eq(r.W.IsVig(key), false)
	eq(r.W.IsHidden(key), false)
	eq(listed(r, key), true)
	T.clean(w)
end)

test("vig honest: somebody of the same name in another world, over the community channel, is not held against ours", function()
	local w, _, r = scene()
	local W, vig = r.W, r.W.Mod("Net.Vig")
	local key = W.Key("Twin Lock")
	hear(w, r, "Twin Lock", { flag = "1", held = "1" })
	for i, name in ipairs({ OTHER, "Bob Stone", "Dan Miller", "Rita Rider", "Nora Frost", "Mia Runner" }) do
		W.VigHeard("Twin Lock", "", { via = "CHANNEL", viaComm = true, ver = "2.9.6", addr = "Twin Lock" }, "")
		local text = V.proof(name)
		vig.heard("Twin Lock", "Twin Lock", key, { "2", vig.stamp(text, key), text:sub(1, 60), text:sub(61, 120), text:sub(121) }, "CHANNEL", true)
		w:advance(15)
		ok(marks(r)[key].texts["Twin Lock"] <= 2, "few are read: " .. i)
	end
	eq(marks(r)[key].d, true, "their own claim stands")
	eq(marks(r)[key].wrong, nil)
	eq(listed(r, key), true)
	T.clean(w)
end)

test("vig honest: nobody is asked with the window closed or in combat, and a reload starts from nothing", function()
	local w, _, r, key = scene({ mark = "bare" })
	Swarm.setWindow(r, false)
	w:advance(600)
	eq(asks(w, SPY), 0, "window closed")
	Swarm.setWindow(r, true)
	r.player.combat = true
	w:advance(300)
	eq(asks(w, SPY), 0, "in combat")
	r.player.combat = false
	w:advance(250)
	eq(asks(w, SPY), 2, "now they go")
	eq(listed(r, key), true)
	-- a reload in the middle of the three
	local r2 = w:reload(r)
	r2.W.VERSION = "2.9.6"
	V.use(r2.W)
	Swarm.setWindow(r2, true)
	w:advance(30)
	local m = marks(r2)[key]
	ok(m == nil or m.asks <= 1, "the count starts from nothing")
	eq(r2.W.IsHidden(key), false)
	T.clean(w)
end)

test("vig honest: a character renamed loses the mark and nothing else", function()
	local w, d, r = scene({ mark = "real" })
	w:advance(100)
	local saved = w:logout(d)
	local d2 = client(w, "Golden Lock", { light = true, driver = true, saved = saved })
	w:advance(20)
	eq(d2.W.VigFlag(), nil, "the proof is for the old name: no claim")
	ok(d2.W.SetDriving(true) ~= false)
	w:advance(300)
	eq(r.W.IsHidden("Golden Lock"), false)
	eq(listed(r, r.W.Key("Golden Lock")), true)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 5. What the checks may cost
---------------------------------------------------------------------------

test("vig checks: one a second and twenty a minute at most, few for one sender, none in combat or while a summon runs", function()
	local w, _, r = scene()
	local W = r.W
	local real, n, last, most = W.ProofCheck, 0, nil, 0
	W.ProofCheck = function(...)
		n = n + 1
		local t = w.env and w.env.GetTime and w.env.GetTime() or r.env.GetTime()
		if last then ok(t - last >= 0.9, "a second apart: " .. (t - last)) end
		last = t
		return real(...)
	end
	local function letters(i) return ("%d."):format(i) .. ("A"):rep(168) .. ("%03d"):format(i):gsub("%d", function(c) return string.char(65 + c) end) end
	local function flood(name, from, to)
		for i = from, to do
			local text = letters(i)
			w:inject(name, W.Encode("VG", "2", W.Mod("Net.Vig").stamp(text, W.Key(name)), text:sub(1, 60), text:sub(61, 120), text:sub(121)), "WHISPER", r)
		end
	end
	-- one sender, two hundred wrong proofs
	hear(w, r, "Loud Lock", { flag = "1", held = "1" })
	for i = 1, 40 do flood("Loud Lock", i * 5 - 4, i * 5) w:advance(5) end
	ok(n <= W.Mod("Net.Base").NETK.VIG_TEXTS * 2 + 1, "one sender: " .. n .. " checks")
	eq(listed(r, W.Key("Loud Lock")), false, "and it did not help them")
	-- forty senders at once, in combat: nothing is counted then
	r.player.combat = true
	n = 0
	for i = 1, 40 do flood("Mob" .. string.char(96 + i % 26 + 1) .. string.char(96 + math.floor(i / 26) + 1) .. " Lock", i, i) end
	w:advance(30)
	eq(n, 0, "in combat")
	r.player.combat = false
	-- while I wait for a summon, and while I drive one
	W.ride = { state = "summoning", driverKey = "x" }
	w:advance(10)
	eq(n, 0, "my summon is coming")
	W.ride = nil
	W.Drive = W.Drive or {}
	local busy = W.Drive.RitualBusy
	W.Drive.RitualBusy = function() return "Bob Stone", "me" end
	w:advance(10)
	eq(n, 0, "a ritual runs")
	W.Drive.RitualBusy = busy
	for _ = 1, 4 do
		local before = n
		w:advance(60)
		most = math.max(most, n - before)
	end
	ok(n > 0 and most <= 21, "at most twenty a minute: " .. most)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 6. Everything that offers a driver
---------------------------------------------------------------------------

test("vig false: list, map, suggestions, favourites, places, adverts and the big button's booking offer them as before", function()
	local w = T.newWorld()
	local r = T.rider(w, SPY)
	T.settle(w)
	local W = r.W
	W.VERSION = "2.9.6"
	V.use(W)
	W.UI.Toggle(true)
	local key = W.Key(GOLD)
	hear(w, r, GOLD, { flag = "1", held = "1", price = 5000 })
	hear(w, r, "Dear Lock", { price = 9000 })
	W.ToggleFav(key)
	W.UI.Show("home")
	w:advance(2.5)
	local function pins()
		w:openMap(r, 1413)
		w:advance(1)
		local n = 0
		for _, f in ipairs(r.frames) do
			if T.S[f].parent == r.mapCanvas and rawget(f, "key") == key and T.H.visible(f) then n = n + 1 end
		end
		r.env.WorldMapFrame:Hide()
		w:advance(0.5)
		return n
	end
	local function offers()
		local out = {}
		local function has(name, list)
			for _, d in ipairs(list or {}) do if d.key == key then out[#out + 1] = name end end
		end
		has("sorted", W.DriversSorted())
		for _, o in ipairs({ "price", "ready", "best" }) do has(o, W.DriverList.Sorted(o)) end
		has("OpenFor", W.DriverList.OpenFor("Ratchet"))
		has("UI.Drivers", W.UI.Drivers())
		has("booking", W.Booking.Plan("Ratchet").drivers)
		if W.UI.Driver(key) then out[#out + 1] = "card" end
		for _, e in ipairs(W.DriverList.PlaceSummary() or {}) do if e.place == "Ratchet" and e.open > 1 then out[#out + 1] = "place count" end end
		for _, d in ipairs(r.env.WuberAPI.Drivers() or {}) do if W.Key(d.name) == key then out[#out + 1] = "api" end end
		w:advance(1)
		local card = W.UI.state.cards[key]
		if card and card:IsVisible() then out[#out + 1] = "on the screen" end
		local _, line = W.BookChatFilter(nil, "CHAT_MSG_SAY", "[Wuber] summons to Ratchet", GOLD)
		if tostring(line):find("wuber:book", 1, true) then out[#out + 1] = "chat link" end
		return table.concat(out, ",")
	end
	local before = offers()
	for _, name in ipairs({ "sorted", "price", "ready", "best", "OpenFor", "UI.Drivers", "booking", "card", "place count", "on the screen", "chat link" }) do
		ok(before:find(name, 1, true), "offered before: " .. name .. " in " .. before)
	end
	eq(pins(), 1, "a pin before")
	prove(w, r, GOLD, (V.proof(OTHER)))
	w:advance(20)
	eq(marks(r)[key].wrong, true, "known as false")
	eq(W.IsHidden(key), false)
	eq(offers(), before, "offered wherever they were")
	eq(pins(), 1, "the pin stays")
	-- another of their own beacons changes nothing
	hear(w, r, GOLD, { flag = "1", held = "1", price = 5000 })
	w:advance(3)
	eq(offers(), before, "nor another")
	-- only the player's own choice leaves them out
	eq(W.ShowAllDrivers(), 0)
	W.HideDriver(key, true)
	w:advance(3)
	eq(offers(), "", "blocked by the player")
	eq(W.ShowAllDrivers(), 1)
	w:advance(3)
	eq(offers(), before, "and back")
	ok(W.HeardDriver(key), "known as a driver")
	eq(W.HiddenByMe(key), false)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 7. A ride goes on
---------------------------------------------------------------------------

-- One whole ride with a driver whose mark is false; the rider learns it at step "at" (nil: never). Returns what the rider
-- saw and sent, whether the driver was ever hidden during it, and whether they are listed after it.
local STEPS = { "requesting", "accepted", "invited", "ingroup", "summoning", "portal", "arrived", "paid", "rated" }
local function ride(at)
	local w, d, r, key = scene({ mark = "bare" })
	local W, log, hidden = r.W, {}, false
	-- (the check has shown that it works: somebody else's was found false already)
	hear(w, r, "Thief Lock", { flag = "1", held = "1" })
	prove(w, r, "Thief Lock", (V.proof(OTHER)))
	w:advance(15)
	eq(marks(r)[W.Key("Thief Lock")].wrong, true)
	local function step(name, fn)
		fn()
		w:advance(3)
		if name == at then
			marks(r)[key].wrong = true
			d.W.SendBeacon()
			hear(w, r, GOLD, { flag = "1", chat = "WHISPER" })
			eq(W.IsVig(key), false, name .. ": the mark is known as false")
		else
			d.W.SendBeacon()
			hear(w, r, GOLD, { flag = "1", chat = "WHISPER" })
		end
		w:advance(3)
		if W.IsHidden(key) then hidden = true end
		local rd = W.ride
		log[#log + 1] = name .. "=" .. tostring(rd and rd.state) .. "/" .. tostring(rd and rd.price) .. "/" .. tostring(rd and rd.paid == true)
			.. "/" .. tostring(rd and rd.stars) .. "/" .. tostring(W.drivers[key] ~= nil)
	end
	step("requesting", function() ok(W.RequestRide(key), "asked") end)
	local buyer = d.W.incoming[1]
	ok(buyer, "the driver has the request")
	step("accepted", function() ok(d.W.AcceptRequest(buyer.id, 5)) end)
	step("invited", function() d.W.SendStage(buyer.id, "invited") end)
	step("ingroup", function() d.env.C_PartyInfo.InviteUnit(SPY) end)
	for _, stage in ipairs({ "summoning", "portal", "arrived", "paid" }) do
		step(stage, function() d.W.SendStage(buyer.id, stage) end)
	end
	step("rated", function() W.Rate(5) end)
	for _, m in ipairs(w:messages(nil, SPY, "WHISPER")) do
		local kind = m.text:match("^([^~]*)")
		if m.target == GOLD and ("QKFD"):find(kind, 1, true) == nil then log[#log + 1] = kind end
	end
	W.ClearRide()
	w:advance(3)
	local after = listed(r, key)
	T.clean(w)
	return table.concat(log, " "), hidden, after
end

test("vig false: a ride under way goes on as if nothing were known, at every stage, and the driver is listed after it", function()
	local plain, _, still = ride(nil)
	eq(still, true, "a driver of whom nothing is known is listed after the ride")
	ok(plain:find("requesting=requesting", 1, true) and plain:find("ingroup=ingroup", 1, true) and plain:find("summoning=summoning", 1, true)
		and plain:find("rated=done", 1, true) and plain:find("/5/", 1, true), "the ride went through its stages: " .. plain)
	for _, at in ipairs(STEPS) do
		local log, hidden, after = ride(at)
		eq(log, plain, "the same ride with the mark found false at " .. at)
		eq(hidden, false, at .. ": never left out")
		eq(after, true, at .. ": listed after the ride as well")
	end
end)

---------------------------------------------------------------------------
-- 8. Old and new releases
---------------------------------------------------------------------------

test("vig releases: a new VIG driver with an old rider, an old VIG driver with a new rider: each lists and books the other", function()
	local RL = dofile(T.dir .. "/lib/real_load.lua")(T.H, Swarm)
	for _, tag in ipairs({ "v2.9.5", "v2.8.2" }) do
		local dir, why = RL.release(T.dir .. "/..", tag)
		if not dir then print("SKIP vig releases " .. tag .. ": " .. tostring(why)) return end
		-- the new driver, the old rider: the flag shows the gold there as it always did, the new kind is dropped
		local w = T.newWorld()
		local d = client(w, GOLD, { light = true, driver = true })
		claimant(d, "real")
		local r = Swarm.addClient(w, SPY, { light = true, addonDirs = { Wuber = dir } })
		T.settle(w)
		d.W.SetDriving(true)
		Swarm.setWindow(r, true)
		w:advance(400)
		local key = r.W.Key(GOLD)
		ok(sent(w, "VG", GOLD) >= 1, tag .. ": a proof was heard")
		eq(sent(w, "VG", GOLD, SPY), 0, tag .. ": never whispered to an old rider")
		eq(listed(r, key), true, tag .. ": the old rider lists the new driver")
		eq(r.W.IsVig(key), true, tag .. ": with the gold")
		eq(r.W.drivers[key].price, d.W.Char().price or d.W.MIN_PRICE)
		ok(r.W.RequestRide(key))
		w:advance(5)
		eq(#d.W.incoming, 1, tag .. ": and books them")
		T.clean(w)
		-- the old driver with the old mark, the new rider: listed, no gold, never asked
		w = T.newWorld()
		local od = Swarm.addClient(w, GOLD, { light = true, driver = true, addonDirs = { Wuber = dir }, saved = { Wuber = { vig = true, vigSeen = true } } })
		local nr = client(w, SPY, { light = true })
		T.settle(w)
		eq(od.W.VigFlag(), "1", tag .. ": claims it as it always did")
		od.W.SetDriving(true)
		Swarm.setWindow(nr, true)
		w:advance(900)
		key = nr.W.Key(GOLD)
		eq(listed(nr, key), true, tag .. ": the new rider lists the old driver")
		eq(nr.W.IsVig(key), false, tag .. ": without the gold")
		eq(asks(w, SPY), 0, tag .. ": and asks for no proof")
		ok(nr.W.RequestRide(key))
		w:advance(5)
		eq(#od.W.incoming, 1, tag .. ": and books them")
		T.clean(w)
	end
end)
