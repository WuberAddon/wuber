-- The simple "Where to?" screen with both rings switches on (the default rider screen): she asks her home for every place
-- (""), never only the tile the screen picked by itself; and when her home has told her of open drivers she holds no
-- first-hand word from, she whispers one or two of them a plain Q so they answer with their own D and become bookable there.
-- A told driver who does not answer stays hearsay: never counted, never offered, never booked.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on); the scene helpers are the same as in rings_fix_protocol_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local SPOT = "Ratchet"
local LH = "Lig Housea"

local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil }
	end
	return out
end

local function dFrom(w, r, name, price, state, dest)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end

local function mFrom(w, r, from, what, rows, place)
	for _, x in ipairs(rows or {}) do
		if not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local fields = r.W.Mod("Net.RingList").buildM(what, place == nil and "" or place, rows or {}, nil)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function row(name, price) return { name = name, state = "o", price = price or 6000, age = 5, mark = 1 } end

-- a rider on the simple "Where to?" screen who knows one ring-capable driver (her home to be)
local function whereRider(seed)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists })
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	-- (these tests count the "Where to?" questions alone: the home's self-check, a separate question with no second opinion
	-- to be had, is off here; rings_c_review_test checks that the two never ask the same told driver twice)
	r.W.Mod("Net.RingRider").K.SELF_AUDIT = false
	w:addBot(LH, { spot = SPOT })
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 11, place = SPOT }
	T.settle(w)
	local W = r.W
	W.db.coach, W.db.advanced = true, false
	W.db.bookMaxGold = 10
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(4)
	return w, r
end

-- her home answers her list question: its own D and a first list with only told rows
local function homeTells(w, r, rows)
	dFrom(w, r, LH, 6000, "busy")
	mFrom(w, r, LH, "f", rows)
	w:advance(2)
	r.W.UI.RefreshNow()
end

-- the plain Qs (no list field) from her to these names, among her Qs after the first `since` of them
local function plainQsTo(w, r, names, since)
	local n, to = 0, {}
	for i, q in ipairs(qsFrom(w, r.player.name)) do
		if i > (since or 0) and not q.ask then
			for _, name in ipairs(names) do
				if q.to:lower() == name:lower() then n = n + 1; to[name] = (to[name] or 0) + 1 end
			end
		end
	end
	return n, to
end

test("rings where: the simple 'Where to?' screen asks her home for every place, not the tile it picked by itself", function()
	local w, r = whereRider(51)
	local ui = r.W.Mod("UI.Kit").ui
	ok(ui.filter == nil and not ui.homeList, "the simple screen, no filter")
	ok(type(ui.wherePlace) == "string" and ui.wherePlace ~= "", "the screen has picked a tile by itself: " .. tostring(ui.wherePlace))
	local q
	for _, x in ipairs(qsFrom(w, r.player.name)) do
		if x.to:lower() == LH:lower() and x.ask == "l" and not q then q = x end
	end
	ok(q, "a list question went to her home")
	eq(q and q.fields[4], "", "for every place")
	T.clean(w)
end)

test("rings where: with only told rows, 'Where to?' whispers a told open driver, who answers and is offered and booked; one who does not answer never is", function()
	local w, r = whereRider(52)
	local A, B = "Ann Toldone", "Bea Toldtwo"
	local t0 = #qsFrom(w, r.player.name)
	homeTells(w, r, { row(A, 5000), row(B, 5500) })
	local RR = r.W.Mod("Net.RingRider")
	eq(RR.home(), r.W.Key(LH), "her home took her")
	ok(RR.isTold(r.W.drivers[r.W.Key(A)]) and RR.isTold(r.W.drivers[r.W.Key(B)]), "both rows are told")
	ok(P.says(r, "No driver is open right now."), "told rows are not counted before they answer: " .. P.words(r))
	w:advance(6)
	local n, to = plainQsTo(w, r, { A, B }, t0)
	ok(n >= 1 and n <= 2, "one or two plain questions to the told drivers: " .. n)
	ok((to[A] or 0) <= 1 and (to[B] or 0) <= 1, "each asked at most once")
	ok((to[A] or 0) == 1, "the cheaper one was asked first")
	-- Ann answers with her own D; Bea never answers (she closed)
	dFrom(w, r, A, 5000)
	w:advance(2)
	r.W.UI.RefreshNow()
	ok(not RR.isTold(r.W.drivers[r.W.Key(A)]), "her own D made Ann first-hand")
	ok(RR.isTold(r.W.drivers[r.W.Key(B)]), "Bea is still hearsay")
	ok(P.says(r, "1 driver open right now"), "Ann is counted, Bea is not: " .. P.words(r))
	r.W.Mod("UI.Kit").ui.wherePlace = SPOT
	r.W.UI.RefreshNow()
	ok(P.button(r, "Summon me"), "the button offers a summon")
	local plan = r.W.Booking.Plan(SPOT, 100000)
	eq(#plan.drivers, 1, "the booking finds one driver")
	eq(plan.drivers[1] and plan.drivers[1].key, r.W.Key(A), "and it is Ann, never the silent told row")
	T.clean(w)
end)

test("rings where: the questions to told drivers stay few: at most two in any half minute, each driver at most once in five minutes, none once one answered", function()
	local w, r = whereRider(53)
	local names, rows = {}, {}
	for i = 1, 6 do
		names[i] = "Tol" .. string.char(96 + i) .. " Driver"
		rows[i] = row(names[i], 5000 + i * 100)
	end
	local t0 = #qsFrom(w, r.player.name)
	homeTells(w, r, rows)
	w:advance(27)
	ok(plainQsTo(w, r, names, t0) <= 2, "at most two in the first half minute: " .. plainQsTo(w, r, names, t0))
	w:advance(91)
	local n, to = plainQsTo(w, r, names, t0)
	ok(n <= 8, "at most two each half minute over two minutes: " .. n)
	for _, name in ipairs(names) do ok((to[name] or 0) <= 1, name .. " asked at most once") end
	-- one answers: no more questions while a first-hand open driver is on the screen
	local answered
	for _, name in ipairs(names) do if (to[name] or 0) > 0 then answered = name break end end
	ok(answered, "somebody was asked")
	dFrom(w, r, answered, 5000)
	w:advance(1)
	r.W.UI.RefreshNow()
	local t1 = #qsFrom(w, r.player.name)
	w:advance(60)
	eq(plainQsTo(w, r, names, t1), 0, "no question once a first-hand open driver is on the screen")
	T.clean(w)
end)

-- guard: Advanced mode never asked told drivers before this change either; this keeps the new questions to the simple screen
test("rings where: in Advanced mode and on the driver list no told driver is whispered (the list shows them already)", function()
	local w, r = whereRider(54)
	r.W.db.advanced = true
	r.W.UI.RefreshNow()
	local t0 = #qsFrom(w, r.player.name)
	homeTells(w, r, { row("Ann Toldone", 5000) })
	w:advance(40)
	eq(plainQsTo(w, r, { "Ann Toldone" }, t0), 0, "no question in Advanced mode")
	T.clean(w)
end)

-- "Where to?" and the home's self-check (no second opinion to be had) both whisper told drivers: never the same one twice
test("rings where: with the home's self-check on too, each told driver is asked at most once", function()
	local w, r = whereRider(55)
	r.W.Mod("Net.RingRider").K.SELF_AUDIT = true
	local names, rows = {}, {}
	for i = 1, 6 do
		names[i] = "Selfc" .. string.char(96 + i) .. " Driver"
		rows[i] = row(names[i], 5000 + i * 100)
	end
	local t0 = #qsFrom(w, r.player.name)
	homeTells(w, r, rows)
	w:advance(150)
	local n, to = plainQsTo(w, r, names, t0)
	ok(n >= 1, "told drivers were asked: " .. n)
	for _, name in ipairs(names) do ok((to[name] or 0) <= 1, name .. " asked at most once: " .. (to[name] or 0)) end
	T.clean(w)
end)
