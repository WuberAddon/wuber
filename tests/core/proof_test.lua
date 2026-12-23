-- Core.Proof: W.ProofCheck says yes to a proof made for this very name and serial number, and no to everything else.
-- The proofs come from Python (tests/lib/vig_proofs.lua says how); tools/test_vig_issue.py holds Python to the same rows.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/vig_proofs.lua")

local function player()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	P.use(r.W)
	return r.W, w, r
end

local function hex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

test("proof: the module keeps its contract and works nothing out at login", function()
	local W, w, _, Mod = T.contract("Core.Proof", "tests/core/proof_test.lua", { ["W.ProofCheck"] = "function", ["Mod.Sha256"] = "function", ["Mod.PUBLIC"] = "string" })
	T.settle(w)
	local seen = {}
	for i = 1, 60 do
		local name, v = debug.getupvalue(Mod.Sha256, i)
		if not name then break end
		seen[name] = v == nil and "empty" or "made"
	end
	eq(seen.K, "empty", "the tables are made at the first check, not before")
	eq(W.ProofCheck("1.x", "Ana Smith"), false, "no proof")
	T.clean(w)
end)

test("proof: SHA-256 gives the published answers and Python's at every block edge", function()
	local W, w = player()
	local sha = W.Mod("Core.Proof").Sha256
	local all = {}
	for i = 0, 255 do all[i + 1] = string.char(i) end
	for _, v in ipairs({
		{ "", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" },
		{ "abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" },
		{ "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1" },
		{ "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
			"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1" },
		{ ("a"):rep(55), "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318" },
		{ ("a"):rep(56), "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a" },
		{ ("a"):rep(63), "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34" },
		{ ("a"):rep(64), "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb" },
		{ ("a"):rep(65), "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0" },
		{ ("a"):rep(1000), "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3" },
		{ table.concat(all), "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880" },
	}) do
		eq(hex(sha(v[1])), v[2], #v[1] .. " bytes")
	end
	T.clean(w)
end)

test("proof: every proof made by Python is good for its name, and both work out the same key of a name", function()
	local W, w = player()
	ok(#P.good >= 200, "at least 200 good proofs: " .. #P.good)
	local there
	W.RulesetKnown = function() return there end
	for _, g in ipairs(P.good) do
		there = g.world
		eq(W.Key(g.name), g.key, "the key of '" .. g.name .. "'")
		eq(W.ProofCheck(g.proof, g.name), g.serial, "the proof of '" .. g.name .. "' in " .. g.world)
		ok(#g.proof <= 178, "short enough for one message")
	end
	there = P.WORLD
	eq(W.ProofCheck(P.proof("Ana Smith"), "ANA-SMITH"), 6, "another spelling of the same name")
	T.clean(w)
end)

for part = 1, 3 do -- (three tests, so that a split run shares the work)
	test("proof: every other text is refused, part " .. part .. " of 3", function()
		local W, w = player()
		ok(#P.bad >= 2000, "at least 2,000 bad texts: " .. #P.bad)
		local there
		W.RulesetKnown = function() return there end
		for i = part, #P.bad, 3 do
			local b = P.bad[i]
			there = b.world
			eq(W.ProofCheck(b.text, b.name), false, b.line)
		end
		T.clean(w)
	end)
end

test("proof: one name in the ten worlds: each proof is good in its own, and none while the world is not known", function()
	local W, w = player()
	local there, seen = nil, 0
	W.RulesetKnown = function() return there end
	for _, g in ipairs(P.good) do
		if g.name == "Ana Smith" and g.serial >= 800 and g.serial < 810 then
			seen = seen + 1
			for _, other in ipairs(P.good) do
				there = other.world
				eq(W.ProofCheck(g.proof, g.name), there == g.world and g.serial, g.world .. " in " .. there)
				if other.serial == 809 then break end
			end
			there = nil
			eq(W.ProofCheck(g.proof, g.name), false, "not known")
		end
	end
	eq(seen, 10, "ten worlds")
	T.clean(w)
end)

test("proof: a changed letter is noticed at every place", function()
	local W, w = player()
	local proof = P.proof(T.ANITA)
	for i = 1, #proof do
		local c = proof:sub(i, i)
		eq(W.ProofCheck(proof:sub(1, i - 1) .. (c == "A" and "B" or "A") .. proof:sub(i + 1), T.ANITA), false, "letter " .. i)
	end
	eq(W.ProofCheck(proof, T.ANITA), 1, "unchanged it is good")
	T.clean(w)
end)

test("proof: the whole block is compared, from the lowest part to the highest", function()
	local W, w = player()
	local Mod = W.Mod("Core.Proof")
	eq(#P.near, 8, "eight places")
	for _, v in ipairs(P.near) do
		-- the block the check makes is swapped for one that is off in a single part of the comparison
		local sha = Mod.Sha256
		eq(W.ProofCheck(v.good.proof, v.good.name), v.good.serial, "with its own block it is good")
		Mod.Sha256 = function(text) local i = text:byte(-1) return v.block:sub(i * 32 + 1, i * 32 + 32) end
		eq(W.ProofCheck(v.good.proof, v.good.name), false, "off in part " .. v.limb .. " of 64")
		Mod.Sha256 = sha
	end
	T.clean(w)
end)

test("proof: anything at all may be handed in, and the answer is false without an error", function()
	local W, w, r = player()
	local proof = P.proof(T.ANITA)
	local odd = { true, false, 0, 1, -1, 0 / 0, 1 / 0, {}, function() end, T.H.SECRET, coroutine.create(function() end), "", " ", ".", "1.", "1", "%", "\0", ("9"):rep(400),
		"1." .. ("A"):rep(170), "1." .. ("A"):rep(5000), "1." .. ("\0"):rep(171), "1." .. ("\255"):rep(171), proof .. "\0", proof .. "\n", "\n" .. proof, proof .. proof }
	for i, v in ipairs(odd) do
		eq(W.ProofCheck(v, T.ANITA), false, "text " .. i)
		if type(v) ~= "string" or v:len() < 5 then eq(W.ProofCheck(proof, v), false, "name " .. i) end
	end
	eq(W.ProofCheck(), false, "nothing")
	eq(W.ProofCheck(nil, T.ANITA), false, "no text")
	eq(W.ProofCheck(proof), false, "no name")
	-- a text or a name the game keeps secret is never read
	local hidden
	r.env.issecretvalue = function(v) return v == hidden end
	hidden = proof
	eq(W.ProofCheck(proof, T.ANITA), false, "a secret text")
	hidden = T.ANITA
	eq(W.ProofCheck(proof, T.ANITA), false, "a secret name")
	hidden = nil
	eq(W.ProofCheck(proof, T.ANITA), 1, "neither is secret")
	eq(W.lastError, nil, "no error was noted")
	T.clean(w)
end)

test("proof: a revoked serial number is refused, the person's other number is not", function()
	local W, w = player()
	local one, two = P.proof(T.ANITA, 1), P.proof(T.ANITA, 500)
	eq(W.ProofCheck(one, T.ANITA), 1)
	eq(W.ProofCheck(two, T.ANITA), 500)
	for _, gone in ipairs({ { [500] = true }, { 7, 500 } }) do
		W.VIG_REVOKED = gone
		eq(W.ProofCheck(two, T.ANITA), false, "500 is revoked")
		eq(W.ProofCheck(one, T.ANITA), 1, "1 is not")
	end
	W.VIG_REVOKED = "?"
	eq(W.ProofCheck(two, T.ANITA), 500, "a list that is no list revokes nobody")
	W.VIG_REVOKED = {}
	T.clean(w)
end)

test("proof: without a usable public number nothing is good, and the right one works again", function()
	local W, w = player()
	local Mod = W.Mod("Core.Proof")
	local proof = P.proof(T.ANITA)
	local bads = { "", "@", P.public:sub(2), P.public .. "0", P.public:upper(), "0" .. P.public:sub(2), P.public:sub(1, -2) .. "2", 5, {}, P.public:sub(1, -4) .. "fff" }
	for i = 1, #bads + 1 do -- (the last one: nil)
		Mod.PUBLIC = bads[i]
		eq(W.ProofCheck(proof, T.ANITA), false, "public number " .. i)
	end
	P.use(W)
	eq(W.ProofCheck(proof, T.ANITA), 1)
	T.clean(w)
end)

test("proof: one check stays cheap (about 540,000 Lua instructions; a count, not a clock)", function()
	local W, w = player()
	local proof = P.proof(T.ANITA)
	local function cost(...)
		local n = 0
		debug.sethook(function() n = n + 1 end, "", 1000)
		W.ProofCheck(...)
		debug.sethook()
		return n
	end
	local first, again = cost(proof, T.ANITA), cost(proof, T.ANITA)
	print("      proof check: " .. first .. "k instructions the first time, " .. again .. "k after that")
	ok(first <= 700, "the first check: " .. first .. "k instructions")
	ok(again <= 700, "a check: " .. again .. "k instructions")
	ok(cost("1." .. ("A"):rep(5000), T.ANITA) <= 1, "a text of the wrong length costs nothing")
	T.clean(w)
end)

-- The release gate: a release from 2.9.6 on never carries the test key (tools/release.sh asks tools/vig-issue.py too).
local function testKeyReleased(W, version, public)
	return version:find("^%d+%.%d+%.%d+$") ~= nil and W.VerAtLeast(version, "2.9.6") and public == P.public
end

test("proof: a release does not carry the test key", function()
	local w = T.newWorld()
	local W = T.rider(w).W
	local real = "f" .. P.public:sub(2, -2) .. (P.public:sub(-1) == "1" and "3" or "1")
	eq(testKeyReleased(W, "2.9.6", P.public), true, "2.9.6 with the test key")
	eq(testKeyReleased(W, "3.0.0", P.public), true, "a later one too")
	eq(testKeyReleased(W, "2.9.6", real), false, "with another key it may go out")
	eq(testKeyReleased(W, "2.9.5", P.public), false, "before 2.9.6 there was no key")
	eq(testKeyReleased(W, "2.9.6-dev", P.public), false, "a build that is no release may")
	eq(testKeyReleased(W, W.VERSION, W.Mod("Core.Proof").PUBLIC), false,
		"Wuber " .. W.VERSION .. " still has the TEST key in Core/Proof.lua: put the maintainer's public number in Mod.PUBLIC")
	T.clean(w)
end)
