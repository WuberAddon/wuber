-- tests/v3_slots_request/data_test.lua: the data half of the pages that ask for a summon (Mod.Data of UI/Rider/Confirm.lua), over every
-- state of states.lua: what the page is told is plain data; what its button says and what its slot is given agree; a page that asks
-- nobody says why. Run through tests/run.lua.
--
--   Mod.Data({ view = "driver", key = } | { view = "place", place = } | { view = "where" } | { view = "ask", place = } | { view = "raid" })
--     ask    the main button, an offer: { label, act, arg, off, tip }; off: the reason in words, what the player reads
--     slot   what UI.Slot("request", button, slot, why) is given: { key, price, place, house } or { place, max }; nil: it asks nobody
--     why    the code of the reason, when slot is nil
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local States = dofile(T.dir .. "/v3_slots_request/states.lua")
local Words = assert(loadfile(T.dir .. "/gallery/words.lua"))({ plain = X.P.plain })
local C = X.C

-- plain data: texts, numbers, yes and no, and lists of these; no frame, no function. The same words again: the same data
local function plain(v, where)
	local kind = type(v)
	if kind == "table" then
		ok(getmetatable(v) == nil and T.H.state[v] == nil, where .. " is an object, not data")
		for k, x in pairs(v) do plain(x, where .. "." .. tostring(k)) end
	else
		ok(kind == "string" or kind == "number" or kind == "boolean", where .. " is a " .. kind)
	end
end
local function said(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	for i, k in ipairs(keys) do out[i] = k .. "=" .. said(v[k] == nil and v[tonumber(k)] or v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

for _, page in ipairs({ "driver", "place", "where", "ask", "raid" }) do
	test("slots-request data: " .. page .. ": every state is plain data; the button's words, its slot and the reason agree", function()
		for _, s in ipairs(States[page]) do
			local S, g = X.made(s.data)
			States.setUp(g)
			S.UI.Toggle(true)
			S.w:advance(3)
			States.open(g, page)
			if s.after then s.after(g) end
			local what = page .. ", " .. s.id .. ": "
			local Mod = S.W.Mod("UI.Rider.Confirm")
			ok(type(Mod.Data) == "function", "Mod.Data is not there yet")
			local arg = { view = page, key = page == "driver" and S.UI.state.confirmKey or nil, place = page == "place" and (s.data.place or "Ratchet") or s.data.find }
			C.mark(S)
			local db = said(S.W.db)
			local d = Mod.Data(arg)
			local first = said(d)
			eq(said(Mod.Data(arg)), first, what .. "asked twice")
			eq(said(S.W.db), db, what .. "reading changes nothing that is saved")
			X.nobody(C.sent(S), what .. "reading")
			plain(d, what .. "data")
			if s.asks then
				local o = d.slot
				ok(o, what .. "no slot")
				eq(o.place, s.asks.place, what .. "the slot's place")
				if o.key then
					eq(S.W.drivers[o.key].name, s.asks.to, what .. "the slot's driver")
					eq(o.price, s.asks.price, what .. "the slot's price")
				else
					ok(o.max >= s.asks.price, what .. "the slot's highest price")
				end
				eq(d.why, nil, what .. "no reason beside a slot")
				eq(d.ask.off, nil, what .. "the button is on")
			else
				eq(d.slot, nil, what .. "a slot for a button that asks nobody")
				if page ~= "ask" and page ~= "raid" then eq(d.why, s.why, what .. "why") end
			end
			if s.button and page ~= "ask" then
				ok(Words.is(S.W, s.button, d.ask.label), ("%sthe button says \"%s\", not \"%s\""):format(what, d.ask.label, s.button))
				ok(type(d.ask.tip) == "string" or type(d.ask.tip) == "table", what .. "a tooltip on it")
				eq(d.ask.off ~= nil, s.dead == true, what .. "grey when it asks nobody, and only then")
				ok(d.ask.off == nil or type(d.ask.off) == "string" and d.ask.off ~= "", what .. "why it is off, in words")
			end
			T.clean(S.w)
		end
	end)
end

test("slots-request data: Mod.Acts has every act the data offers, and to ask the raid and to cancel are two of them", function()
	local S, g = X.made(States.driver[1].data)
	States.setUp(g)
	S.UI.Toggle(true)
	S.w:advance(3)
	local Mod = S.W.Mod("UI.Rider.Confirm")
	ok(type(Mod.Acts.raidAsk) == "function" and type(Mod.Acts.raidCancel) == "function", "the acts of the raid are not apart yet")
	for _, page in ipairs({ "driver", "place", "where", "ask", "raid" }) do
		for _, s in ipairs(States[page]) do
			g.data = s.data
			States.setUp(g)
			States.open(g, page)
			local d = Mod.Data({ view = page, key = page == "driver" and S.UI.state.confirmKey or nil, place = page == "place" and (s.data.place or "Ratchet") or s.data.find })
			local function offers(v, where)
				if type(v) ~= "table" then return end
				if v.act then
					ok(v.label, where .. ": an offer without words")
					ok(v.act == "request" or type(Mod.Acts[v.act]) == "function", where .. ": nobody does \"" .. tostring(v.act) .. "\"")
				end
				for k, x in pairs(v) do offers(x, where .. "." .. tostring(k)) end
			end
			offers(d, page .. ", " .. s.id)
		end
	end
	T.clean(S.w)
end)
