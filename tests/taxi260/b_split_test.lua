-- Taxi ideas B (2.6.0): the "I need clickers" ask carries the Warlock's suggested split as one extra last field; the
-- board cleans it and the Clickers tab row says "suggested split". A 2.5.x receiver ignores the field; the ask stays
-- within its 60 bytes. Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a 2.5.x copy of the board: the ask's last field is not read (heardAsk as it was before 2.6.0)
local function oldBoard(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Clickers.lua" then
		local out, n = text:gsub(", split = readSplit%(f%[7%]%) }", " }")
		assert(n == 1, "the split read is in heardAsk")
		return out
	end
	return text
end

-- A Warlock driver ANA whose crew is short and a Wuber player DAN (a Mage) elsewhere (as tests/clickers/a_core_test.lua).
local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", rewrite = opts.oldDan and oldBoard or nil })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

local function hs(w, from)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" then out[#out + 1] = T.fields(e) end
	end
	return out
end

test("taxi B split: the longest ask with the longest split still fits in 60 bytes", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local text = r.W.Encode("H", "A", string.rep("x", 32), 999999, 2, "H", 30, "c100")
	ok(#text <= 60, "H with the split <= 60 bytes: " .. #text)
	T.clean(w)
end)

test("taxi B split: the ask carries the Warlock's split as its last field (by clicks with the casters' percent, or equal)", function()
	local w, a = setup()
	eq(a.W.Clickers.Ask(true), true, "asking")
	w:advance(1)
	local sent = hs(w, ANA)
	eq(#sent, 1, "one ask")
	eq(#sent[1], 9, "nine items: kind, protocol, A and six fields")
	eq(sent[1][8], "30", "control: minutes left, where they always were")
	eq(sent[1][9], "c40", "the default split: casters 40%")
	a.W.Clickers.Ask(false)
	w:advance(70)
	a.W.Drive.SetOpt("cutCaster", 65)
	a.W.Clickers.Ask(true)
	w:advance(2)
	sent = hs(w, ANA)
	eq(sent[#sent][9], "c65", "the Warlock's own percent")
	a.W.Clickers.Ask(false)
	w:advance(70)
	a.W.Drive.SetOpt("cutRule", "equal")
	a.W.Clickers.Ask(true)
	w:advance(2)
	sent = hs(w, ANA)
	eq(sent[#sent][9], "e", "equal shares")
	T.clean(w)
end)

test("taxi B split: the board keeps the heard split and the Clickers tab row says it is suggested", function()
	local w, a, d = setup()
	a.W.Clickers.Ask(true)
	w:advance(2)
	local list = d.W.Clickers.List()
	eq(#list, 1, "one row")
	local sp = list[1] and list[1].split
	ok(sp and sp.rule == "clicks" and sp.caster == 40, "the split heard: casters 40%")
	local UB = d.W.UI.ClickersBoard
	eq(UB.SplitText(sp), "suggested split: clickers share 60%", "the words")
	eq(UB.SplitText({ rule = "equal" }), "suggested split: equal shares", "equal")
	eq(UB.SplitText(nil), nil, "none heard: no words")
	d.W.UI.Toggle(true)
	w:advance(1)
	ok(d.W.UI.SelectTab("Clickers"), "the Clickers tab opens")
	w:advance(1)
	ok(#d:findText("suggested split: clickers share 60%", nil, true) > 0, "the row says it: " .. T.list(d:visibleTexts()):sub(1, 400))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("taxi B split: a junk split is no split, and an ask without one (a 2.5.x Warlock) is listed as before", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	T.settle(w)
	local CLM = d.W.Mod("Net.Clickers")
	local cases = { c250 = false, x = false, ["c-1"] = false, c = false, ["c40x"] = false, e = true, c0 = true, c100 = true }
	for v, good in pairs(cases) do
		eq(CLM.readSplit(v) ~= nil, good, "readSplit " .. v)
	end
	eq(CLM.readSplit(nil), nil, "absent")
	local n = 0
	for _, v in ipairs({ "c250", "|cff00ff00x", "" }) do
		n = n + 1
		local who = "Lock" .. string.char(64 + n) .. " Test"
		w:inject(who, "H~1~A~Undercity~1458~1~H~30~" .. v, "CHANNEL")
		w:advance(1)
	end
	w:inject("Old Lock", "H~1~A~Orgrimmar~1454~2~H~20", "CHANNEL")
	w:advance(1)
	local list = d.W.Clickers.List()
	eq(#list, 4, "every ask listed")
	for _, r in ipairs(list) do eq(r.split, nil, r.name .. ": no split") end
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("taxi B split: a 2.5.x board reads the new ask as before (the extra last field is ignored)", function()
	local w, a, d = setup({ oldDan = true })
	a.W.Clickers.Ask(true)
	w:advance(2)
	eq(hs(w, ANA)[1][9], "c40", "control: the ask carries the split")
	local list = d.W.Clickers.List()
	eq(#list, 1, "the old board lists the Warlock")
	eq(list[1] and list[1].need, 1, "need read as before")
	ok(list[1] and list[1].place ~= "", "place read as before")
	eq(list[1] and list[1].split, nil, "no split read")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)
