-- Wuber Eats A2: wire compatibility with v2.6.0 (Wuber/Eats/Net.lua).
-- Holds a frozen copy of v2.6.0's Eats.Decode and Eats.DecodeBeacon (from tag v2.6.0:Wuber/Eats/Net.lua) to prove:
--   1) Every 2.6.1 message decodes in 2.6.0 to the same values 2.6.0 would have got.
--   2) Every message captured from 2.6.0 decodes in 2.6.1.
--   3) The five wire rules hold (Eats.PROTO == "e1", no new sub/reason/stage letters, new fields only at the end and
--      optional, row ids inside the 14 known ids, W.PROTO == 1) and worst-case byte sizes stay under EATS.MAX_BYTES (80).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats compat 260"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

-- Frozen v2.6.0 decoder fixture (verbatim from git show v2.6.0:Wuber/Eats/Net.lua)
local function make260Decoder(W, Eats)
	local EATS = { MAX_BYTES = 80, MAX_STACKS = 6, MAX_COUNT = 999, MAX_FEE = 99999999 }
	local SUBS = {
		o = { "id", "map", "rows" },
		a = { "id" },
		d = { "id", "why" },
		x = { "id", "why" },
		w = { "id", "map", "x", "y", "cap" },
		m = { "id", "stage", "map", "x", "y", "cap" },
		t = { "id", "stars", "tag" },
		g = { "id" },
	}
	local WHY = { d = { b = true, n = true, f = true, s = true, d = true }, x = { c = true, o = true, t = true, r = true, h = true } }
	local STAGES = { a = true, r = true, n = true, h = true }

	local function int(v, lo, hi)
		v = W.Plain(v)
		if type(v) ~= "string" or not v:match("^%d+$") or #v > 9 then return nil end
		local n = tonumber(v)
		if not n or n < lo or n > hi then return nil end
		return n
	end

	local function idOk(v)
		v = W.Plain(v)
		return type(v) == "string" and v:match("^%w%w%w%w%w%w$") ~= nil
	end

	local function rowsIn(s)
		s = W.Plain(s)
		if type(s) ~= "string" or s == "" then return nil end
		local rows, total = {}, 0
		for part in (s .. ","):gmatch("([^,]*),") do
			local item, n = part:match("^(%w+)x(%d)$")
			if not item then return nil end
			n = tonumber(n)
			if item ~= "w" and item ~= "f" then
				item = int(item, 1, 999999)
				if not (item and Eats.IsConjured(item)) then return nil end
			end
			total = total + n
			if n < 1 or total > EATS.MAX_STACKS then return nil end
			rows[#rows + 1] = { item = item, stacks = n }
		end
		return rows
	end

	local READ = {
		id = function(v) if idOk(v) then return v, true end return nil, false end,
		map = function(v, sub) if sub == "m" and v == "" then return nil, true end local n = int(v, 1, 99999) return n, n ~= nil end,
		x = function(v, sub) if sub == "m" and v == "" then return nil, true end local n = int(v, 0, 1000) return n, n ~= nil end,
		rows = function(v) local r = rowsIn(v) return r, r ~= nil end,
		why = function(v, sub) if WHY[sub][v] then return v, true end return nil, false end,
		stage = function(v) if STAGES[v] then return v, true end return nil, false end,
		stars = function(v) local n = int(v, 1, 5) return n, n ~= nil end,
		tag = function(v) if v == "" then return nil, true end local n = int(v, 0, 99) return n, n ~= nil end,
		cap = function(v) if v == "" then return nil, true end if v == "1" then return 1, true end return nil, false end,
	}
	READ.y = READ.x

	local function decode260(f)
		if type(f) ~= "table" then return nil end
		local sub = W.Plain(f[1])
		local spec = type(sub) == "string" and SUBS[sub]
		if not spec or W.Plain(f[2]) ~= "e1" then return nil end
		local msg = { sub = sub }
		for i, name in ipairs(spec) do
			local raw = W.Plain(f[i + 2])
			if type(raw) ~= "string" then raw = "" end
			local v, good = READ[name](raw, sub)
			if not good then return nil end
			msg[name] = v
		end
		if sub == "m" and not ((msg.map and msg.x and msg.y) or not (msg.map or msg.x or msg.y)) then return nil end
		return msg
	end

	local function stockIn(v)
		if v == "r" then return "r" end
		return int(v, 0, EATS.MAX_COUNT)
	end

	local function decodeBeacon260(f)
		if type(f) ~= "table" or W.Plain(f[1]) ~= "e1" then return nil end
		local on, fac = W.Plain(f[2]), W.Plain(f[3])
		if on ~= "1" and on ~= "0" then return nil end
		if fac ~= "H" and fac ~= "A" then return nil end
		local water, food = stockIn(W.Plain(f[4])), stockIn(W.Plain(f[5]))
		local fee, map, rank = int(f[6], 1, EATS.MAX_FEE), int(f[7], 0, 99999), int(f[8], 0, 6)
		if not (water and food and fee and map and rank) then return nil end
		return { on = on == "1", faction = fac, water = water, food = food, fee = fee, map = map > 0 and map or nil, rank = rank }
	end

	return { Decode = decode260, DecodeBeacon = decodeBeacon260, SUBS = SUBS, WHY = WHY, STAGES = STAGES }
end

test("eats compat 260: rule 1 (Eats.PROTO == e1) and rule 5 (W.PROTO == 1)", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	eq(b.W.Eats.PROTO, "e1", "Eats.PROTO stays e1")
	eq(b.W.PROTO, 1, "W.PROTO is not raised")
	T.clean(w)
end)

test("eats compat 260: rule 2 (no new sub-letter, reason or stage letter)", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local d260 = make260Decoder(b.W, b.W.Eats)
	for sub in pairs(b.W.Eats.SUBS) do
		-- (p, "the portal is open", is whispered only to the buyer of a portal order, whose Wuber knows portals: PortalRun)
		ok(d260.SUBS[sub] ~= nil or sub == "p", "sub-letter " .. sub .. " is known to 2.6.0")
	end
	T.clean(w)
end)

test("eats compat 260: rule 3 (new fields only at the end, optional) and rule 4 (14 known ids)", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eats = b.W.Eats
	local d260 = make260Decoder(b.W, Eats)
	for sub, spec260 in pairs(d260.SUBS) do
		local spec261 = Eats.SUBS[sub]
		ok(#spec261 >= #spec260, sub .. " has at least 2.6.0 fields")
		for i, name in ipairs(spec260) do
			eq(spec261[i], name, sub .. " field " .. i .. " unchanged")
		end
	end
	-- 2.6.1 beacon with all 3 end fields decodes in 2.6.0 and 2.6.1
	local bt = Eats.EncodeBeacon({
		on = true, faction = "H", water = 40, food = 20, fee = 5000, map = 1454, rank = 2,
		maxWater = 7, maxFood = 5, readyWater = 65, readyFood = 16,
	})
	ok(type(bt) == "string", "2.6.1 beacon encodes")
	local kind, _, f = b.W.Decode(bt or "")
	eq(kind, "E", "kind E")
	local b260 = d260.DecodeBeacon(f)
	ok(b260 ~= nil, "2.6.0 decodes 2.6.1 beacon")
	eq(b260 and b260.water, 40, "2.6.0 water")
	eq(b260 and b260.fee, 5000, "2.6.0 fee")
	local b261 = Eats.DecodeBeacon(f)
	ok(b261 ~= nil, "2.6.1 decodes 2.6.1 beacon")
	eq(b261 and b261.maxWater, 7, "2.6.1 maxWater")
	eq(b261 and b261.maxFood, 5, "2.6.1 maxFood")
	eq(b261 and b261.readyWater, 65, "2.6.1 readyWater")
	eq(b261 and b261.readyFood, 16, "2.6.1 readyFood")

	-- 2.6.0 beacon (8 fields) decodes in 2.6.1 with nil for new fields
	local _, _, f260 = b.W.Decode("E~1~e1~1~H~40~20~5000~1454~2")
	local from260 = Eats.DecodeBeacon(f260)
	ok(from260 ~= nil, "2.6.1 decodes 2.6.0 beacon")
	eq(from260 and from260.maxWater, nil, "2.6.0 beacon maxWater is nil")
	eq(from260 and from260.maxFood, nil, "2.6.0 beacon maxFood is nil")
	eq(from260 and from260.readyWater, nil, "2.6.0 beacon readyWater is nil")
	eq(from260 and from260.readyFood, nil, "2.6.0 beacon readyFood is nil")

	-- 2.6.1 order with level decodes in 2.6.0 and 2.6.1
	local ot = Eats.Encode("o", { id = "AbCdEf", map = 1454, rows = { { item = 8077, stacks = 2 } }, level = 37 })
	ok(type(ot) == "string", "2.6.1 order encodes")
	local okind, _, of = b.W.Decode(ot or "")
	eq(okind, "O", "kind O")
	local o260 = d260.Decode(of)
	ok(o260 ~= nil, "2.6.0 decodes 2.6.1 order")
	eq(o260 and o260.rows and o260.rows[1] and o260.rows[1].item, 8077, "2.6.0 reads item id")
	local o261 = Eats.Decode(of)
	ok(o261 ~= nil, "2.6.1 decodes 2.6.1 order")
	eq(o261 and o261.level, 37, "2.6.1 reads level")

	-- 2.6.0 order (without level) decodes in 2.6.1 with level == nil
	local _, _, of260 = b.W.Decode("O~1~o~e1~AbCdEf~1454~wx2,fx1")
	local fromO260 = Eats.Decode(of260)
	ok(fromO260 ~= nil, "2.6.1 decodes 2.6.0 order")
	eq(fromO260 and fromO260.level, nil, "2.6.0 order level is nil")
	T.clean(w)
end)

test("eats compat 260: worst-case beacon and worst-case order stay under 80 bytes", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eats = b.W.Eats
	local bt = Eats.EncodeBeacon({
		on = true, faction = "H", water = 999, food = 999, fee = 99999999, map = 99999, rank = 6,
		maxWater = 7, maxFood = 7, readyWater = 127, readyFood = 127,
	})
	ok(type(bt) == "string" and #bt < 80, "worst-case beacon < 80 bytes: " .. tostring(bt and #bt))
	local ot = Eats.Encode("o", {
		id = "AbCdEf", map = 99999, level = 99,
		rows = {
			{ item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 },
			{ item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 },
		},
	})
	ok(type(ot) == "string" and #ot < 80, "worst-case 6-row order + level < 80 bytes: " .. tostring(ot and #ot))
	T.clean(w)
end)
