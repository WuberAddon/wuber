-- Version 3, the riding screen: what it says in every state, whatever it looks like. The made-up rides are in rides.lua, the reading in
-- setup.lua (S.look): from UI.Rider.Ride's Mod.Data. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local Rides = S.Rides

local FACTS = { "act", "cancel", "finish", "leave", "taps", "tips", "baller", "trade", "note", "share", "total", "row" }

local function check(c, st)
	local got, say = S.look(c), st.says
	eq(got.page, st.page, st.id .. ": the page")
	for _, k in ipairs(FACTS) do
		if say[k] ~= nil then eq(got[k], say[k], st.id .. ": " .. k) end
	end
	if say.to then ok(tostring(got.to):find(say.to, 1, true), st.id .. ": who gets the money (" .. say.to .. "): " .. tostring(got.to)) end
	if say.trade then eq(got.typed, say.total, st.id .. ": with the trade open the button names the same sum as the page") end
	if st.page == "riding" or st.page == "finding" then eq(got.total, nil, st.id .. ": no sum to type before the landing") end
end

-- ten states a test: each in a game of its own
local function every(page)
	local list = Rides.of(page)
	for from = 1, #list, 10 do
		local upto = math.min(#list, from + 9)
		test(("v3 riding data: %s, %s to %s"):format(page, list[from].id, list[upto].id), function()
			for i = from, upto do
				local w, c = S.scene(list[i])
				check(c, list[i])
				eq(#w.errors, 0, list[i].id .. ": " .. tostring(w.errors[1]))
				T.H.release()
			end
		end)
	end
end
every("finding")
every("riding")
every("pay")

test("v3 riding data: the strip under the trade window says the same sum as the page, and names who trades", function()
	for _, st in ipairs(Rides.of("strip")) do
		local w, c = S.scene(st, { shut = true })
		local strip = S.strip(c)
		eq(S.wrong(c) ~= nil, st.says.wrong == true, st.id .. ": the red words")
		eq(strip == nil, st.says.wrong == true, st.id .. ": the strip is there")
		if strip then
			eq(strip.copper, (tonumber(st.says.strip) or 0) * 100, st.id .. ": the sum in it: " .. strip.text)
			eq(strip.copper, c.W.UI.PayTotal(c.W.UI.Ride()), st.id .. ": the page's own sum")
			if st.ride.payto then ok(strip.text:find(st.ride.payto, 1, true), st.id .. ": who gets it: " .. strip.text) end
			eq(strip.over ~= nil, st.says.over == true, st.id .. ": the red line")
		end
		eq(#w.errors, 0, st.id .. ": " .. tostring(w.errors[1]))
		T.H.release()
	end
end)

test("v3 riding data: a stranger's trade gets no strip; a friend of the ride gets it", function()
	for _, case in ipairs({ { "stranger", false }, { "stranger_free", false }, { "strip_payee", true } }) do
		local w, c = S.scene(case[1], { shut = true })
		eq(S.strip(c) ~= nil, case[2], case[1] .. ": what to type stands under the trade")
		eq(S.wrong(c) ~= nil, not case[2], case[1] .. ": or the red words")
		eq(#w.errors, 0)
		T.H.release()
	end
end)

---------------------------------------------------------------------------
-- The data half itself: the plan's shape (reports/slots-riding-plan.md)
---------------------------------------------------------------------------

local function plain(v, at, seen)
	seen = seen or {}
	local t = type(v)
	if t == "function" or t == "userdata" or t == "thread" then error(at .. " is a " .. t .. ": the data half gives plain values", 0) end
	if t ~= "table" or seen[v] then return end
	seen[v] = true
	ok(type(rawget(v, 0)) ~= "userdata", at .. " is a frame")
	for k, x in pairs(v) do plain(x, at .. "." .. tostring(k), seen) end
end

local function half(c)
	local Mod = c.W.Mod("UI.Rider.Ride")
	ok(type(Mod.Data) == "function" and type(Mod.Acts) == "table", "the riding page has its data half")
	return Mod
end

test("v3 riding data half: plain values, and nothing changes when they are read", function()
	for _, id in ipairs({ "asked", "third", "invited", "two_taps", "portal", "arrived", "part_paid", "stranger" }) do
		local w, c = S.scene(id, { shut = true })
		local Mod = half(c)
		local before = { ride = {}, tip = c.W.db.tipPct, sent = #w.addonLog }
		for k, v in pairs(c.W.ride) do before.ride[k] = v end
		local d = Mod.Data()
		plain(d, id)
		for k, v in pairs(c.W.ride) do eq(v, before.ride[k], id .. ": reading changed ride." .. tostring(k)) end
		eq(c.W.db.tipPct, before.tip)
		eq(#w.addonLog, before.sent, id .. ": reading sent something")
		-- (at the landing Wuber opens by itself)
		if not d.pay then eq(c.W.UI.state.screens.found, nil, id .. ": the page itself was not needed") end
		T.H.release()
	end
end)

test("v3 riding data half: every offer names an act that is there, or is a slot", function()
	for _, st in ipairs(Rides.states) do
		if st.page ~= "strip" then
			local _, c = S.scene(st, { shut = true })
			local Mod = half(c)
			local d = Mod.Data()
			local offers = { d.main, d.finish, d.leave, d.back, d.pay and d.pay.baller }
			for _, t in ipairs(d.pay and d.pay.tips or {}) do offers[#offers + 1] = t end
			for _, o in pairs(offers) do
				if type(o) == "table" and o.act then ok(type(Mod.Acts[o.act]) == "function", st.id .. ": no act called " .. o.act) end
			end
			ok(d.cancel == nil or d.cancel.act == nil, st.id .. ": Cancel is a slot, never an act")
			T.H.release()
		end
	end
end)

test("v3 riding data half: what the portal is told goes with the step", function()
	for id, want in pairs({ asked = { open = 0, sweep = true, hot = 0 }, casting = { open = 0.35, sweep = false }, one_tap = { open = 1, dots = 1 },
		two_taps = { open = 1, dots = 2 }, portal = { open = 1, hot = 1 }, arrived = { open = 1, hot = 0 } }) do
		local _, c = S.scene(id, { shut = true })
		local p = half(c).Data().portal
		for k, v in pairs(want) do eq(p[k], v, id .. ": portal." .. k) end
		T.H.release()
	end
end)

test("v3 riding data half: a /reload while invited: the game shows no invite, so the page waits for the next one and does not say the rider is joining", function()
	local w, c = S.scene("invited")
	eq(S.look(c).act, "invite", "control: Accept invite")
	c.W.ride.restored = true
	c.popups.PARTY_INVITE = nil
	c.W.Fire("RIDE")
	w:advance(1)
	local d = half(c).Data()
	eq(d.main.label, c.W.L["Waiting for the invite"])
	eq(d.main.act, nil, "no button for an invite that is not there")
	ok(d.line:find("Accept the invite when it comes", 1, true), d.line)
	c.popups.PARTY_INVITE = { which = "PARTY_INVITE" }
	c.W.Fire("RIDE")
	w:advance(1)
	eq(S.look(c).act, "invite", "the driver invites again")
	T.H.release()
end)

test("v3 riding data half: a driver of 2.9 who asks 50s is shown and paid at 50s, not at version 3's lowest price", function()
	local _, c = S.scene("arrived", { shut = true })
	local Mod = half(c)
	c.W.ride.price = 5000
	eq(Mod.Data().pay.total, 5000)
	c.W.ride.price = 10000
	eq(Mod.Data().pay.total, 10000)
end)
