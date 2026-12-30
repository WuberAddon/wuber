-- (3.0.0) A driver heard first-hand who is somewhere else by now: another driver's table that names the new place gets that driver asked, as one
-- that names another state or price does. Their own answer brings the change, never the table; and the same place under another name asks
-- nothing. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ME, MOVER = T.TESTCHAR, "Mona Mover"
local TELLERS = { "Tia Teller", "Tom Teller", "Tess Teller", "Tim Teller", "Toni Teller", "Ted Teller", "Tara Teller", "Troy Teller" }
local HERE, THERE = "Ratchet", "Gadgetzan"

local function beacon(r, dest, price, state)
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7] = dest, "1413", "500", "500", tostring(price), state or "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", r.W.VERSION, "0", "1", "1"
	return "D~1~" .. table.concat(f, "~")
end
-- A rider with the window open, a driver heard at HERE, and eight more, so that a driver's turn comes round once in six minutes. Each of the
-- eight speaks of the first one in every table.
-- o: place, state, price (what the table says), mine (what I hold of the driver: a place, instead of HERE), was (their state), now (where they are when asked)
local function scene(seed, o)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, ME, { rewrite = R.onLists, packed = true, turn = true })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	w:addBot(MOVER, { spot = HERE })
	w:inject(MOVER, beacon(r, HERE, 6000, o.was), "CHANNEL", r)
	local teller = {}
	for _, name in ipairs(TELLERS) do
		teller[name] = true
		w:addBot(name, { spot = HERE })
		w:inject(name, beacon(r, HERE, 9000), "WHISPER", r)
	end
	w:advance(20)
	r.W.UI.Toggle(true)
	local s = { w = w, r = r, tables = 0, seen = 0, TT = r.W.Mod("Net.RingTurn").TT }
	function s.row() return r.W.drivers[r.W.Key(MOVER)] end
	function s.play(secs, each)
		for _ = 1, secs do
			w:advance(1)
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = s.seen + 1, #qs do
				local _, _, f = r.W.Decode(qs[i].text)
				if qs[i].target == MOVER then
					if s.tables > 0 and s.row() then s.before = s.before or s.row().dest end
					w:inject(MOVER, beacon(r, s.tables > 0 and o.now or HERE, 6000, o.was), "WHISPER", r)
				elseif teller[qs[i].target] then
					w:inject(qs[i].target, beacon(r, HERE, 9000), "WHISPER", r)
					if f and f[5] == "l" then
						if o.mine and s.row() then s.row().dest = o.mine end
						s.tables = s.tables + 1
						local fields = r.W.Mod("Net.RingList").buildZ("f", { { name = MOVER, state = o.state or "o", price = o.price or 6000, age = 0, mark = 1, place = o.place } }, nil, o.place)
						w:inject(qs[i].target, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
						if not s.first then s.first = w.time end
					end
				end
			end
			s.seen = #qs
			if each and each() then return true end
		end
	end
	return s
end

test("a driver who moved: a table that names the new place gets them asked, and their own answer moves the row", function()
	local s = scene(41, { place = THERE, now = THERE })
	ok(s.play(150, function() return s.row() and s.row().dest == THERE end), "at the new place in the end")
	eq(s.before, HERE, "not before they were asked: the table alone moves nothing")
	ok(s.w.time - s.first <= 60, "within a minute: " .. (s.w.time - s.first) .. " s")
	eq(s.row().told, nil, "by their own word")
	T.clean(s.w)
end)

test("a driver who moved: a busy one whom a table calls open elsewhere is not shown open before they say so", function()
	local s = scene(42, { place = THERE, was = "busy" })
	s.play(150, function() eq(s.row().state, "busy") end)
	ok(s.tables > 0, "control: a table spoke of them")
	eq(s.TT.st.freed, nil)
	T.clean(s.w)
end)

test("the same place under another name, a zone and a text that is no place ask nothing", function()
	local w = T.newWorld()
	local W = T.rider(w, ME).W
	local door
	for _, p in ipairs(W.PLACES) do if p.r and p.wire and not W.SamePlace(p.name, p.wire) then door = door or p.name end end
	ok(door, "control: a place that travels under another name")
	local cases = { { mine = door, place = W.PlaceWireText(door) }, { place = HERE }, { place = "Unknown" }, { place = "my own corner" } }
	T.clean(w)
	for i, o in ipairs(cases) do
		local s = scene(43 + i, o)
		s.play(100)
		ok(s.tables > 0, "control: a table spoke of them")
		eq(s.TT.st.conflicts, nil, "case " .. i .. ": " .. o.place)
		T.clean(s.w)
	end
end)
