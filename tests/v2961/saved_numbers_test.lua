-- 2.9.9, numbers in crew messages that reach the saved file are whole numbers written in digits; anything else is no number.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 saved numbers"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local WORDS = { "", "-5", "12a", "nan", "-nan", "NaN", "inf", "-inf", "1e999", "-1e999" } -- (no digits, or not only digits)
local ID, RIDE = "abcd1234", "ridean"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- tonumber as a newer C library answers it (the Lua that runs the tests gives nil for more words)
local READS = { nan = 0 / 0, inf = math.huge }
local function gameNumber(v, base)
	if base ~= nil then return tonumber(v, base) end
	local sign, word = tostring(v):lower():match("^%s*([%+%-]?)(%a+)%s*$")
	local n = type(v) == "string" and word and READS[word] or nil
	if n then return sign == "-" and -n or n end
	return tonumber(v)
end

-- the paths of the saved numbers that are none
local function notNumbers(t, path, out, seen)
	out, seen = out or {}, seen or {}
	if seen[t] then return out end
	seen[t] = true
	for k, v in pairs(t) do
		local p = path .. "." .. tostring(k)
		if type(v) == "table" then notNumbers(v, p, out, seen)
		elseif type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then out[#out + 1] = p .. " = " .. tostring(v) end
	end
	return out
end

-- Ana drives and is the captain, Bea is a Warlock of her crew, on a window marked as Ana's own; Dan rides with them
local function crew()
	local w = H.NewWorld({})
	local function window(me, other, captain)
		return w:addClient(me, { spot = "Undercity", class = "WARLOCK", shards = 10, prepare = function(env) env.tonumber = gameNumber end,
			saved = { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = captain, wizard = true,
				bookOwn = { [key(other)] = true } } } } } })
	end
	local a, b = window(ANA, BEA, ""), window(BEA, ANA, ANA)
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false })
	w:group({ ANA, BEA, DAN })
	w:advance(15)
	ok(a.W.Drive.SetOpen(true), "setup: Ana opens")
	w:advance(5)
	a.W.Drive.Do("ADD", DAN)
	w:advance(1)
	ok(a.env.tonumber("nan") ~= a.env.tonumber("nan"), "setup: tonumber as above")
	return w, a, b
end

test("297 saved numbers: a raincheck's end and cover are digits, or it is not in the book", function()
	local w, a, b = crew()
	local A, B = a.W.Drive, b.W.Drive
	for _, word in ipairs(WORDS) do
		B.Send("IOU", "i", ID, key(DAN), 5000, word, RIDE)
		B.Send("IOU", "a", ID, key(DAN), 5000, word, RIDE)
		w:advance(3)
		eq((A.db.iou or {})[ID], nil, "ends " .. word)
	end
	local till = string.format("%d", a.env.time() + 6 * 86400)
	B.Send("IOU", "i", ID, key(DAN), "nan", till, RIDE)
	w:advance(3)
	eq(A.db.iou[ID] and A.db.iou[ID].cover, 0, "a cover that is no number covers nothing")
	A.db.iou[ID] = nil
	B.Send("IOU", "i", ID, key(DAN), 5000, till, RIDE)
	B.Send("IOU", "a", ID, key(DAN), 5000, till, RIDE)
	w:advance(4)
	local v = A.db.iou[ID]
	eq(v and v.state, "active", "an honest one is kept")
	eq(v.expires, tonumber(till), "with its end")
	eq(v.cover, 5000, "and its cover")
	T.clean(w)
end)

test("297 saved numbers: a raincheck this window gives is in both books as before", function()
	local w, a, b = crew()
	local A, B = a.W.Drive, b.W.Drive
	local till = a.env.time() + 7 * 86400
	A.char().price = 5000
	A.Do("IOU", "i", ID, key(DAN), 5000, till, RIDE)
	B.RaincheckFact(key(ANA), false, "i", ID, key(DAN), "5000", string.format("%d", till), RIDE)
	w:advance(1)
	for _, DR in ipairs({ A, B }) do
		eq(DR.db.iou[ID] and DR.db.iou[ID].expires, till, "its end")
		eq(DR.db.iou[ID].cover, 5000, "its cover")
	end
	T.clean(w)
end)

test("297 saved numbers: the shared notes keep a count of digits", function()
	local w, a = crew()
	local DR, k = a.W.Drive, key(BEA)
	local function says(kind, ...) DR.BookHeard(kind, k, BEA, { kind, "1", ... }) end
	local function seen() return a.W.db.drive.book and a.W.db.drive.book.seen[k] or 0 end
	DR.SetNote(DAN, "a note of mine")
	for _, word in ipairs(WORDS) do
		says("BKH", "2", "0")
		says("BKE", "0", word, "0", "0")
		says("BKE", "0", word, "0", word)
		says("BKQ", word)
		eq(seen(), 0, "seen up to " .. word)
	end
	says("BKH", "2", "0")
	says("BKE", "0", "2", "0", "2")
	eq(seen(), 2, "an honest answer counts")
	T.clean(w)
end)

test("297 saved numbers: no field of any crew message brings one into the saved file", function()
	local w, a = crew()
	local DR = a.W.Drive
	local till = string.format("%d", a.env.time() + 6 * 86400)
	local dan = key(DAN)
	local KINDS = {
		{ "HI", "2.9.6", "5", "0", "0", "0", "L", "WARLOCK", "Undercity", "1458", "sell", "5:60:Undercity", "1" },
		{ "CFG", "1", "6000", "9", "0", "auto", "Undercity", "", "sell", "0", "0", "0", "1", "1", "1", "1", "1", "1" },
		{ "SVC", "Taxi", "taxi", "-", "" }, { "PAU", "0" }, { "STAY", "60" }, { "TPL", "thanks", "Thank you" },
		{ "ASK", "Eve Moss", "", "Undercity", "6000", "Undercity" }, { "ADD", DAN, "Undercity" },
		{ "ST", DAN, "arrived", "", "100", "", "s", "Undercity", "6000", RIDE },
		{ "CAST", DAN }, { "HELP", DAN }, { "END", DAN, "1" }, { "CU", DAN }, { "PAID", DAN, "100", "t" },
		{ "IOU", "i", ID, dan, "5000", till, RIDE }, { "BLK", "eve moss", "rude", "1795000000" }, { "RPL", "eve moss" },
		{ "HRD", "Eve Moss", "public", "Undercity" }, { "CRW", "Bea Jones:L" },
	}
	local n = 0
	for _, m in ipairs(KINDS) do
		for i = 2, #m do
			for _, word in ipairs({ "nan", "-nan", "inf" }) do
				local f = { unpack(m) }
				n = n + 1
				if f[1] == "IOU" then f[3] = ("abcd%04d"):format(n) end -- (a raincheck of its own each time)
				f[i] = word
				a:fire("CHAT_MSG_ADDON", "WUBERT", f[1] .. "~1~" .. table.concat(f, "~", 2), "PARTY", BEA)
			end
		end
		w:advance(1)
	end
	w:advance(5)
	DR.Snapshot()
	eq(table.concat(notNumbers(a.env.WuberDB, "WuberDB"), ", "), "", "saved")
	T.clean(w)
end)
