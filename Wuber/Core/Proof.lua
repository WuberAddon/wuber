-- Module: Core.Proof
-- Purpose: checks a VIG proof: the maintainer's signature over a serial number, a world (its ruleset) and one character's name.
-- API: W.ProofCheck
-- Internals: Mod.PUBLIC (a hook slot: tests put the test key here), Mod.Sha256
-- Uses: Core.Base, Core.Runtime
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/core/proof_test.lua
-- From: new (2.9.6)
--
-- A proof is "<serial>.<171 letters>": the letters are one 1,024-bit number (base64url, no padding). Its cube, modulo
-- the public number, must be the whole 1,024-bit block made from the serial, the world and the name (MGF1 with SHA-256).
-- tools/vig-issue.py makes proofs and must stay in step with this file. Plain arithmetic only: the same code runs in
-- the game and in the tests. Nothing is worked out before the first check.

local _, W = ...
local Mod = W.Module("Core.Proof", { "Core.Base", "Core.Runtime" })

-- The public number, 256 hex digits. tools/release.sh refuses the test key (tests/fixtures/vig-proofs.txt).
Mod.PUBLIC = "a1f6c95ed00f89280818d2dadd6031d26bcf775e6d72eba02d42206b81ff7615433e1b0f57d34f66a71e55041fb80198063534f0d67aafe548415c8c2efbe980cc0b0afa174e1017a9cccc124199389e4ea7c3441eb9e9e07c416e9ea7bfc979df48e6924646392ded061711ca984738df263ad663c0190fbdc490a0e3188f6f"

local floor, char = math.floor, string.char
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

---------------------------------------------------------------------------
-- SHA-256
---------------------------------------------------------------------------
local WORD = 4294967296
local START = "6a09e667 bb67ae85 3c6ef372 a54ff53a 510e527f 9b05688c 1f83d9ab 5be0cd19"
local ROUND = [[
428a2f98 71374491 b5c0fbcf e9b5dba5 3956c25b 59f111f1 923f82a4 ab1c5ed5 d807aa98 12835b01 243185be 550c7dc3 72be5d74 80deb1fe 9bdc06a7 c19bf174
e49b69c1 efbe4786 0fc19dc6 240ca1cc 2de92c6f 4a7484aa 5cb0a9dc 76f988da 983e5152 a831c66d b00327c8 bf597fc7 c6e00bf3 d5a79147 06ca6351 14292967
27b70a85 2e1b2138 4d2c6dfc 53380d13 650a7354 766a0abb 81c2c92e 92722c85 a2bfe8a1 a81a664b c24b8b70 c76c51a3 d192e819 d6990624 f40e3585 106aa070
19a4c116 1e376c08 2748774c 34b0bcb5 391c0cb3 4ed8aa4a 5b9cca4f 682e6ff3 748f82ee 78a5636f 84c87814 8cc70208 90befffa a4506ceb bef9a3f7 c67178f2]]

local function words(hex)
	local t = {}
	for w in hex:gmatch("%x+") do t[#t + 1] = tonumber(w, 16) end
	return t
end

local XOR, K, ONE -- made at the first check: XOR[x * 16 + y] for x, y below 16; the round constants; the number 1
local function prepare()
	local t = {}
	for i = 0, 255 do
		local x, y, r = floor(i / 16), i % 16, 0
		for bit = 0, 3 do
			local p = 2 ^ bit
			if floor(x / p) % 2 ~= floor(y / p) % 2 then r = r + p end
		end
		t[i] = r
	end
	XOR, K, ONE = t, words(ROUND), { 1 }
	for i = 2, 64 do ONE[i] = 0 end
end

local function xor(a, b, c)
	local X, r, p = XOR, 0, 1
	for _ = 1, 8 do
		local x, y, z = a % 16, b % 16, c % 16
		r = r + X[X[x * 16 + y] * 16 + z] * p
		a, b, c, p = (a - x) / 16, (b - y) / 16, (c - z) / 16, p * 16
	end
	return r
end

-- x turned right by n bits (p = 2^n)
local function turn(x, p)
	local low = x % p
	return (x - low) / p + low * (WORD / p)
end

function Mod.Sha256(text)
	if not K then prepare() end
	local bits = #text * 8
	text = text .. "\128" .. ("\0"):rep((55 - #text) % 64 + 4)
		.. char(floor(bits / 16777216) % 256, floor(bits / 65536) % 256, floor(bits / 256) % 256, bits % 256)
	local H, w = words(START), {}
	for at = 1, #text, 64 do
		for i = 1, 16 do
			local b1, b2, b3, b4 = text:byte(at + i * 4 - 4, at + i * 4 - 1)
			w[i] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
		end
		for i = 17, 64 do
			local x, y = w[i - 15], w[i - 2]
			w[i] = (w[i - 16] + w[i - 7] + xor(turn(x, 2 ^ 7), turn(x, 2 ^ 18), (x - x % 2 ^ 3) / 2 ^ 3)
				+ xor(turn(y, 2 ^ 17), turn(y, 2 ^ 19), (y - y % 2 ^ 10) / 2 ^ 10)) % WORD
		end
		local a, b, c, d, e, f, g, h = unpack(H)
		for i = 1, 64 do
			-- "f where e, else g" and "at least two of a, b, c" follow from sums and xor
			local t = h + K[i] + w[i] + xor(turn(e, 2 ^ 6), turn(e, 2 ^ 11), turn(e, 2 ^ 25)) + (f + g + xor(e, g, 0) - xor(e, f, 0)) / 2
			local u = xor(turn(a, 2 ^ 2), turn(a, 2 ^ 13), turn(a, 2 ^ 22)) + (a + b + c - xor(a, b, c)) / 2
			a, b, c, d, e, f, g, h = (t + u) % WORD, a, b, c, (d + t) % WORD, e, f, g
		end
		for i, v in ipairs({ a, b, c, d, e, f, g, h }) do H[i] = (H[i] + v) % WORD end
	end
	for i, v in ipairs(H) do H[i] = char(floor(v / 16777216), floor(v / 65536) % 256, floor(v / 256) % 256, v % 256) end
	return table.concat(H)
end

---------------------------------------------------------------------------
-- Numbers of 1,024 bits: 64 limbs of 16 bits, the lowest first. A limb never gathers more than 128 products and a
-- carry (below 2^40), so every step is exact in a double.
---------------------------------------------------------------------------
local LIMBS, BASE = 64, 65536

-- from 128 bytes, the highest first
local function number(bytes)
	local t = {}
	for i = 1, LIMBS do
		local hi, lo = bytes:byte(129 - i * 2, 130 - i * 2)
		t[i] = hi * 256 + lo
	end
	return t
end

local function less(a, b)
	for i = LIMBS, 1, -1 do
		if a[i] ~= b[i] then return a[i] < b[i] end
	end
	return false
end

-- Montgomery's product: a * b / 2^1024 modulo n, below n (a and b below n; inv * n[1] is -1 modulo BASE)
local function times(a, b, n, inv)
	local t = {}
	for j = 1, LIMBS do t[j] = 0 end
	for i = 1, LIMBS do
		local x = a[i]
		local low = t[1] + x * b[1]
		local m = low % BASE * inv % BASE
		local carry = (low + m * n[1]) / BASE
		for j = 2, LIMBS do t[j - 1] = t[j] + x * b[j] + m * n[j] end
		t[LIMBS] = 0
		t[1] = t[1] + carry
	end
	local carry = 0
	for j = 1, LIMBS do
		local v = t[j] + carry
		t[j] = v % BASE
		carry = (v - t[j]) / BASE
	end
	if carry > 0 or not less(t, n) then
		local borrow = 0
		for j = 1, LIMBS do
			local v = t[j] - n[j] - borrow
			t[j] = v % BASE
			borrow = v < 0 and 1 or 0
		end
	end
	return t
end

---------------------------------------------------------------------------
-- The check
---------------------------------------------------------------------------
local readFrom, modulus, inverse
local function public()
	local hex = Mod.PUBLIC
	if hex ~= readFrom then
		readFrom, modulus = hex, nil
		if type(hex) == "string" and #hex == 256 and hex:find("^[89a-f]%x+[13579bdf]$") then
			modulus = number((hex:gsub("%x%x", function(h) return char(tonumber(h, 16)) end)))
			local x = 1
			for _ = 1, 4 do x = x * (2 - modulus[1] * x % BASE) % BASE end
			inverse = BASE - x
		end
	end
	return modulus, inverse
end

-- the 128 bytes of 171 letters; nil for any letter outside the 64 and for a spelling with its last two spare bits set
local function bytesOf(letters)
	local out, have, bits = {}, 0, 0
	for i = 1, #letters do
		local v = LETTERS:find(letters:sub(i, i), 1, true)
		if not v then return nil end
		have, bits = have * 64 + v - 1, bits + 6
		if bits >= 8 then
			bits = bits - 8
			local p = 2 ^ bits
			local rest = have % p
			out[#out + 1] = char((have - rest) / p)
			have = rest
		end
	end
	return have == 0 and table.concat(out) or nil
end

local function revoked(serial)
	local gone = W.VIG_REVOKED
	if type(gone) ~= "table" then return false end
	if gone[serial] == true then return true end
	for _, v in ipairs(gone) do
		if v == serial then return true end
	end
	return false
end

local function check(text, name)
	text, name = W.Str(text), W.Key(name)
	if not text or not name or #text > 178 then return false end
	local serial, letters = text:match("^([1-9]%d*)%.(.+)$")
	if not serial or #serial > 6 or #letters ~= 171 or revoked(tonumber(serial)) then return false end
	local world = W.RulesetKnown() -- (another world may have somebody else of this name; not known: no proof counts)
	if not world then return false end
	local n, inv = public()
	local bytes = bytesOf(letters)
	local s = n and bytes and number(bytes)
	if not s or not less(s, n) then return false end
	local block = {}
	for i = 0, 3 do block[i + 1] = Mod.Sha256("wuber-vig:3:" .. serial .. ":" .. world .. ":" .. name .. "\0\0\0" .. char(i)) end
	block = table.concat(block)
	block = number(char(block:byte() % 128) .. block:sub(2)) -- (the top bit off: always below n)
	-- both sides divided by 2^2048: the cube by its two products, the block by two products with 1
	local cube = times(times(s, s, n, inv), s, n, inv)
	block = times(times(block, ONE, n, inv), ONE, n, inv)
	for i = 1, LIMBS do
		if cube[i] ~= block[i] then return false end
	end
	return tonumber(serial)
end

-- The proof's serial number when it was made for this character of the world I play in and is not revoked, else false.
-- Takes anything, never throws.
function W.ProofCheck(text, name)
	local ok, serial = pcall(check, text, name)
	return ok and serial or false
end
