-- 3.0.0: a paid rider who left and comes back is a new ride in every window of the crew: a clicker's window, which decides nothing, follows
-- the captain's, so that the second fare is a fare there too and no tip. A ride without a fare stays one everywhere.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local BEA, MIA, PIA, DAN = "Bea Jones", "Mia Stone", "Pia Rose", "Dan Miller"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- Bea is the captain, Mia a priest who clicks, Pia one too (or a second Warlock). sent: how often each window told the crew "ADD Dan"
local function crewWorld(pia)
	local w = T.newWorld()
	local sent = {}
	local real = w.sendAddon
	function w:sendAddon(client, prefix, text, ...)
		if tostring(text):find("ADD~.*Dan Miller") then sent[#sent + 1] = client.player.name end
		return real(self, client, prefix, text, ...)
	end
	local function crew(me)
		local out = {}
		for _, n in ipairs({ BEA, MIA, PIA }) do
			if n ~= me then out[#out + 1] = { name = n, role = (n == BEA or n == PIA and pia == "WARLOCK") and "lock" or "helper", app = true } end
		end
		return { Wuber = { chars = { [key(me)] = { crew = out, captain = me == BEA and "" or BEA, wizard = true, price = 20000 } } } }
	end
	local all = {}
	for i, n in ipairs({ BEA, MIA, PIA }) do
		all[i] = w:addClient(n, { spot = "Orgrimmar", class = n == BEA and "WARLOCK" or n == PIA and pia or "PRIEST", shards = 10, saved = crew(n) })
	end
	w:group({ BEA, MIA, PIA })
	T.settle(w)
	ok(all[1].W.Drive.SetOpen(true), "setup: open")
	w:advance(3)
	w:addBot(DAN, { spot = "Undercity", class = "ROGUE" })
	return w, all, sent
end
local function row(c) return c.W.Drive.customers[key(DAN)] end
local function joins(w) if not w:player(DAN).group then w:join(w:player(BEA), w:player(DAN)) end w:advance(4) end
local function asks(w, whom) ok(w:botWhisper(DAN, whom, "summon to orgrimmar pls"), "whispered") w:advance(8) joins(w) end
local function summon(w, bea)
	bea:setTarget(w:player(DAN))
	w:cast(bea, w.ritualName)
	w:advance(2) w:clickPortal(MIA) w:clickPortal(PIA) w:advance(4)
	if w:player(DAN).pendingSummon then w:answerSummon(DAN, true) end
	w:advance(5)
end
local function pay(w, to, copper)
	for _, n in ipairs({ DAN, to }) do if w:player(n).trade then w:tradeCancel(w:player(n)) w:advance(1) end end
	ok(w:openTrade(w:player(DAN), w:player(to)), "a trade with " .. to) w:advance(1)
	w:tradeMoney(w:player(DAN), copper) w:advance(1)
	w:tradeAccept(w:player(DAN)) w:tradeAccept(w:player(to)) w:advance(3)
end
local function away(w) w:leave(DAN) w:advance(1) w:move(DAN, "Undercity") w:advance(20) end
local function each(all, what, state, due)
	for _, c in ipairs(all) do
		local name = c.player.name
		eq(row(c) and row(c).state, state, what .. ", " .. name)
		eq(c.W.Drive.Due(row(c)), due, what .. ", due in the window of " .. name)
	end
end

for _, way in ipairs({ "by hand", "by a whisper to the captain", "by a whisper to a clicker" }) do
	for _, pia in ipairs({ "PRIEST", "WARLOCK" }) do
		test("back again, crew: " .. way .. ", the other one a " .. pia:lower() .. ": a new ride in every window, and the clicker's gold is a fare", function()
			local w, all, sent = crewWorld(pia)
			local bea, mia = all[1], all[2]
			asks(w, all[1])
			summon(w, bea)
			pay(w, BEA, 20000)
			each(all, "control: paid", "paid", 0)
			away(w)
			for i = #sent, 1, -1 do sent[i] = nil end
			if way == "by hand" then joins(w) else asks(w, way == "by a whisper to a clicker" and mia or bea) end
			each(all, "back", "joined", 20000)
			ok(#sent <= 1, "told once at most: " .. table.concat(sent, ", "))
			if way == "by hand" then eq(sent[1], BEA, "by the captain") end
			w:advance(20)
			each(all, "a while later", "joined", 20000)
			summon(w, bea)
			local before = mia.W.Drive.Stats()
			local rides, tips = before.rides, before.tips or 0
			pay(w, MIA, 20000)
			each(all, "paid to the clicker", "paid", 0)
			local ever = mia.W.Drive.Stats()
			eq(ever.rides, rides + 1, "a ride in the clicker's book") eq(ever.tips or 0, tips, "and no tip")
			T.clean(w)
		end)
	end
end

test("back again, crew: a gift not used yet is one in every window when the rider is back, a used one owes nothing anywhere", function()
	for _, kind in ipairs({ "gift", "guild" }) do
		local w, all, sent = crewWorld("WARLOCK")
		local DR = all[1].W.Drive
		asks(w, all[1])
		row(all[1]).guildGift = kind == "guild" or nil
		ok(DR.GiftRide(row(all[1])), "given away")
		w:advance(2)
		each(all, "control: " .. kind, "joined", 0)
		away(w)
		joins(w)
		each(all, "back, " .. kind, "joined", 0)
		for _, c in ipairs(all) do eq(row(c).guildGift, kind == "guild" or nil, "what it is called, " .. c.player.name) end
		summon(w, all[1])
		for _, c in ipairs(all) do eq(c.W.Drive.Due(row(c)), 0, "landed, " .. c.player.name) end
		-- gold for it all the same: the row says paid, and coming back brings no fare
		pay(w, BEA, 500)
		if row(all[1]) and row(all[1]).state == "paid" then
			away(w)
			for i = #sent, 1, -1 do sent[i] = nil end
			joins(w)
			for _, c in ipairs(all) do if row(c) then eq(c.W.Drive.Due(row(c)), 0, "back after a used gift, " .. c.player.name) end end
			eq(#sent, 0, "nobody is told of a new ride")
		end
		T.clean(w)
	end
end)
