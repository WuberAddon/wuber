-- Wuber Eats E2, the wire protocol (Wuber/Eats/Net.lua): two kinds through W.NetKind, "E" the courier beacon (a channel
-- kind that may also come by whisper from its own sender) and "O" the order traffic (whisper only). Field 1 of every O is
-- the sub-letter (o a d x w m t g), field 2 the protocol letter e1; an unknown sub-letter, a wrong protocol or a malformed
-- field is dropped silently. A handler (Eats.On) gets the sender the game reported, never a name from the payload. Every
-- message at its longest is under 80 bytes. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats net"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, CAL = T.ANA, T.BEA, T.CAL

-- a Mage and a buyer (a Warrior) at Orgrimmar, both logged in and on the network
local function two()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	return w, m, b
end

-- every sub-letter at its longest
local LONGEST = {
	o = { id = "AbCdEf", map = 99999, rows = { { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 },
		{ item = 22895, stacks = 1 }, { item = 22895, stacks = 1 }, { item = 22895, stacks = 1 } } },
	a = { id = "AbCdEf", scroll = 1 },
	d = { id = "AbCdEf", why = "b" },
	x = { id = "AbCdEf", why = "o" },
	w = { id = "AbCdEf", map = 99999, x = 1000, y = 1000, cap = 1 },
	m = { id = "AbCdEf", stage = "h", map = 99999, x = 1000, y = 1000, cap = 1 },
	t = { id = "AbCdEf", stars = 5, tag = 99 },
	g = { id = "AbCdEf" },
}

test("eats net: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Net", "tests/eats/net_test.lua", {
		["W.Eats.On"] = "function", ["W.Eats.Send"] = "function", ["W.Eats.Encode"] = "function", ["W.Eats.Decode"] = "function",
		["W.Eats.EncodeBeacon"] = "function", ["W.Eats.DecodeBeacon"] = "function", ["W.Eats.EATS"] = "table", ["Mod.EATS"] = "table",
	})
	local L = W.Eats.EATS
	eq(L.ANSWER_WAIT, 45, "ANSWER_WAIT")
	eq(L.CANCEL_WAIT, 30, "CANCEL_WAIT")
	eq(L.ORDERS_PER_10MIN, 4, "ORDERS_PER_10MIN")
	eq(L.WAITING_PER_MAGE, 3, "WAITING_PER_MAGE")
	eq(L.LIVE_ORDERS_PER_BUYER, 1, "LIVE_ORDERS_PER_BUYER")
	eq(L.POSITION_EVERY, 15, "POSITION_EVERY")
	eq(L.POSITIONS_PER_ORDER, 40, "POSITIONS_PER_ORDER")
	eq(L.PIN_FADE, 45, "PIN_FADE")
	eq(L.PIN_HIDE, 180, "PIN_HIDE")
	eq(L.SILENT_MAGES, 3, "SILENT_MAGES")
	eq(L.BEACON_EVERY, W.Mod("Net.Base").NETK.BEACON_EVERY, "BEACON_EVERY as the driver beacon's")
	T.clean(w)
end)

test("eats net: every sub-letter round-trips; the longest of each is under 80 bytes", function()
	local w, m = two()
	local Eats = m.W.Eats
	ok(type(Eats) == "table" and type(Eats.Encode) == "function", "Eats.Encode is there")
	if not (type(Eats) == "table" and type(Eats.Encode) == "function") then return end
	for _, sub in ipairs({ "o", "a", "d", "x", "w", "m", "t", "g" }) do
		local text = Eats.Encode(sub, LONGEST[sub])
		ok(type(text) == "string", sub .. " encodes")
		if type(text) == "string" then
			ok(#text < 80, sub .. " at its longest is under 80 bytes: " .. #text .. " " .. text)
			local kind, _, f = m.W.Decode(text)
			eq(kind, "O", sub .. " is kind O")
			eq(f and f[1], sub, sub .. ": field 1 is the sub-letter")
			eq(f and f[2], "e1", sub .. ": the protocol letter")
			local back = Eats.Decode(f or {})
			ok(type(back) == "table", sub .. " decodes")
			back = back or {}
			eq(back.sub, sub, sub .. " sub")
			for k, v in pairs(LONGEST[sub]) do
				if k == "rows" then
					eq(#(back.rows or {}), #v, sub .. " rows")
					for i, r in ipairs(v) do
						eq(back.rows and back.rows[i] and back.rows[i].item, r.item, "row " .. i .. " item")
						eq(back.rows and back.rows[i] and back.rows[i].stacks, r.stacks, "row " .. i .. " stacks")
					end
				else
					eq(back[k], v, sub .. " " .. k)
				end
			end
		end
	end
	-- the beacon at its longest
	local bt = Eats.EncodeBeacon({ on = true, faction = "H", water = 999, food = "r", fee = 99999999, map = 99999, rank = 6 })
	ok(type(bt) == "string" and #bt < 80, "the beacon at its longest is under 80 bytes")
	local kind, _, f = m.W.Decode(bt or "")
	eq(kind, "E", "kind E")
	local b = Eats.DecodeBeacon(f or {}) or {}
	eq(b.on, true, "on")
	eq(b.faction, "H", "faction")
	eq(b.water, 999, "water count")
	eq(b.food, "r", "food ready by hand")
	eq(b.fee, 99999999, "fee")
	eq(b.map, 99999, "zone map id")
	eq(b.rank, 6, "title rank")
	T.clean(w)
end)

test("eats net: an unknown sub-letter, a wrong protocol or a malformed field is dropped, no error", function()
	local w, m, b = two()
	local Eats = b.W.Eats
	ok(type(Eats) == "table" and type(Eats.On) == "function", "Eats.On is there")
	if not (type(Eats) == "table" and type(Eats.On) == "function") then return end
	local heard = {}
	for _, sub in ipairs({ "o", "a", "d", "x", "w", "m", "t", "g" }) do
		Eats.On(sub, function(msg) heard[#heard + 1] = sub end)
	end
	local bad = {
		"O~1~z~e1~AbCdEf",                -- unknown sub-letter
		"O~1~a~e2~AbCdEf",                -- wrong protocol
		"O~1~a~~AbCdEf",                  -- no protocol
		"O~1~a~e1~",                      -- no id
		"O~1~a~e1~Ab~Cd",                 -- id too short
		"O~1~a~e1~AbCdEfGhIjKl",          -- id too long
		"O~1~d~e1~AbCdEf~q",              -- unknown reason
		"O~1~x~e1~AbCdEf~",               -- no reason
		"O~1~o~e1~AbCdEf~1454~",          -- no rows
		"O~1~o~e1~AbCdEf~1454~5350x9",    -- more than 6 stacks
		"O~1~o~e1~AbCdEf~1454~5350x2,1113x2,8079x3", -- 7 stacks in all
		"O~1~o~e1~AbCdEf~1454~abc",       -- rows that are not rows
		"O~1~o~e1~AbCdEf~1454~12345x1",   -- an item that is not conjured food or water
		"O~1~w~e1~AbCdEf~1454~5000~10",   -- x out of range
		"O~1~w~e1~AbCdEf~-3~500~500",     -- a negative map
		"O~1~m~e1~AbCdEf~?~1454~500~500", -- unknown stage
		"O~1~t~e1~AbCdEf~9",              -- 9 stars
		"O~1~t~e1~AbCdEf~0",              -- 0 stars
		"O~1~",                           -- nothing
	}
	for _, text in ipairs(bad) do w:inject(MAGE, text, "WHISPER", b) end
	w:advance(1)
	eq(#heard, 0, "every bad message dropped (" .. table.concat(heard, " ") .. ")")
	w:inject(MAGE, "O~1~a~e1~AbCdEf", "WHISPER", b)
	w:advance(1)
	eq(#heard, 1, "a good one is heard")
	eq(b.W.Eats.errors, 0, "no Eats error counted")
	T.clean(w)
end)

test("eats net: a handler sees the game's sender; a name in the payload is ignored", function()
	local w, m, b = two()
	local Eats = b.W.Eats
	if not (type(Eats) == "table" and type(Eats.On) == "function") then ok(false, "Eats.On is there") return end
	local got = {}
	Eats.On("a", function(msg, sender) got[#got + 1] = { msg = msg, sender = sender } end)
	w:addBot(CAL, { spot = "Orgrimmar" })
	w:inject(CAL, "O~1~a~e1~AbCdEf~1~" .. MAGE .. "~" .. MAGE, "WHISPER", b)
	w:advance(1)
	eq(#got, 1, "heard once")
	local g1 = got[1] or { msg = {}, sender = {} }
	eq(type(g1.sender), "table", "a sender table")
	eq(g1.sender and g1.sender.key, b.W.Key(CAL), "the sender the game reported")
	ok(g1.sender and g1.sender.name ~= MAGE, "never the name in the payload")
	for k, v in pairs(g1.msg or {}) do
		ok(v ~= MAGE, "no payload field carries a name (" .. tostring(k) .. ")")
	end
	T.clean(w)
end)

test("eats net: O by channel is refused (whisper only); Eats.Send whispers and never uses the channel", function()
	local w, m, b = two()
	local Eats = b.W.Eats
	if not (type(Eats) == "table" and type(Eats.On) == "function") then ok(false, "Eats.On is there") return end
	local n = 0
	Eats.On("a", function() n = n + 1 end)
	w:inject(MAGE, "O~1~a~e1~AbCdEf", "CHANNEL")
	w:advance(1)
	eq(n, 0, "an O over the channel is dropped")
	local okSend = m.W.Eats.Send(BUYER, "a", { id = "AbCdEf" })
	eq(okSend, true, "sent")
	w:advance(2)
	eq(#T.msgs(w, "O", MAGE, "WHISPER"), 1, "one O by whisper")
	eq(#T.msgs(w, "O", MAGE, "CHANNEL"), 0, "no O on the channel")
	eq(n, 1, "the buyer heard it")
	eq(m.W.Eats.Send(BUYER, "z", { id = "AbCdEf" }), false, "an unknown sub-letter is not sent")
	eq(m.W.Eats.Send(BUYER, "a", { id = "x" }), false, "a malformed message is not sent")
	T.clean(w)
end)

test("eats net: E by whisper counts only for its own sender; Eats off: nothing is heard or sent", function()
	local w, m, b = two()
	local Eats = b.W.Eats
	if not (type(Eats) == "table" and type(Eats.Couriers) == "function") then ok(false, "Eats.Couriers is there") return end
	w:addBot(CAL, { spot = "Orgrimmar" })
	w:inject(CAL, "E~1~e1~1~H~40~0~5000~1454~2~" .. MAGE, "WHISPER", b)
	w:advance(1)
	local list = Eats.Couriers()
	eq(#list, 1, "one courier")
	eq(list[1] and list[1].key, b.W.Key(CAL), "the whisper's sender")
	eq(list[1] and list[1].name, CAL, "named as the game named the sender")
	-- Eats switched off on the buyer: the beacon is not heard, the list is empty
	b:slash("/wuber eats off")
	eq(#Eats.Couriers(), 0, "off: no couriers")
	w:inject(T.ANITA, "E~1~e1~1~H~40~0~5000~1454~2", "CHANNEL")
	w:advance(1)
	b:slash("/wuber eats on")
	eq(#Eats.Couriers(), 0, "nothing was kept while off")
	-- and a Mage with Eats off sends nothing
	m:slash("/wuber eats off")
	eq(m.W.Eats.Send(BUYER, "a", { id = "AbCdEf" }), false, "off: Send refuses")
	T.clean(w)
end)
