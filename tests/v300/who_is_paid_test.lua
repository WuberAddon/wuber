-- Who gets the rider's gold, as the rider reads it, from the invite to the payment: while any Warlock of the crew may still summon
-- them nobody is named; whoever casts is named from the cast on, in the whispers and in the rider's own Wuber, also when the first
-- cast broke off and another Warlock's went through.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local ANA, BEA, CAL, DAN = P.DRIVER, P.THIRD, P.SECOND, P.RIDER
local function first(name) return name:match("^%S+") end

-- three Warlocks in one group, ANA the captain, open. choose: "Choose who summons" is on and this one is picked
local function crew(w, choose, extra)
	local c = P.crew(w, { ANA, BEA, CAL }, {}, { extra = extra, before = function(cs)
		if not choose then return end
		cs[1].W.Drive.SetOpt("chooseCaster", true)
		cs[1].W.Drive.SetSummoners({ choose })
		w:advance(5)
	end })
	return c, { [ANA] = c[1], [BEA] = c[2], [CAL] = c[3] }
end
local function others(who)
	local out = {}
	for _, n in ipairs({ ANA, BEA, CAL }) do if n ~= who then out[#out + 1] = n end end
	return out[1], out[2]
end

-- everything the rider reads: { "0 s  whisper from Ana: ..." }
local function reader(w, r)
	local said, page = {}, nil
	local seen, t0 = 0, w.time
	return function(when)
		local list = w:whispersTo(DAN)
		for i = seen + 1, #list do said[#said + 1] = ("%s: %s whispers: %s"):format(when, first(list[i].from or "?"), list[i].text) end
		seen = #list
		if r then
			local names = {}
			for _, x in ipairs(r:visibleTexts()) do
				if x:find("Pay ", 1, true) or x:find("Trade ", 1, true) or x:find("trade", 1, true) or x:find("Paid ", 1, true) then names[#names + 1] = x end
			end
			local now = table.concat(names, " / ")
			if now ~= page and now ~= "" then said[#said + 1] = when .. ": the page: " .. now end
			page = now
		end
		return said, w.time - t0
	end
end
local function has(said, words)
	for _, x in ipairs(said) do if x:find(words, 1, true) then return x end end
end
local function show(said)
	if os.getenv("WUBER_SHOW_LINES") == "1" then print("\n    " .. table.concat(said, "\n    ")) end
	return "\n        " .. table.concat(said, "\n        ")
end

-- a rider without Wuber whispers, is cast by `who`, lands and pays
local function plainRide(w, by, who)
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	local read = reader(w)
	w:botWhisper(DAN, by[ANA], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(by[ANA], DAN) == "joined" end)
	w:advance(3)
	read("the invite")
	P.cast(w, by[who], DAN)
	read("the cast")
	P.portal(w, others(who))
	w:advance(40)
	P.wait(w, 40, "Dan lands", function() return P.rowState(by[ANA], DAN) == "arrived" end)
	for _ = 1, 40 do
		w:advance(1)
		for _, c in pairs(by) do
			local p = c.W.Drive.Plan()
			if p.macrotext and p.macrotext:find("/w " .. first(DAN), 1, true) then P.press(c) end
		end
	end
	return (read("landed"))
end

for _, o in ipairs({ { "anybody may summon", nil }, { "Bea is chosen to summon", BEA } }) do
	for _, who in ipairs(o[2] and { o[2] } or { ANA, BEA }) do
		test(("who is paid: %s, %s casts: a rider without Wuber reads the caster's name with the cast and after landing"):format(o[1], first(who)), function()
			local w = T.newWorld()
			local _, by = crew(w, o[2])
			local said = plainRide(w, by, who)
			local all = show(said)
			local greet = has(said, "summoning you to")
			ok(greet and greet:find(first(who) .. " whispers", 1, true) and greet:find("open a trade with me when you land", 1, true), "the greeting: " .. all)
			local pay = has(said, "landed: ")
			ok(pay and pay:find(first(who) .. " whispers", 1, true) and pay:find("open a trade with me", 1, true), "the reminder: " .. all)
			ok(not has(said, "any of us"), "nobody is left open: " .. all)
			for _, x in ipairs(said) do if not x:find(first(who) .. " whispers", 1, true) and x:find("trade", 1, true) then error("another window asks for the gold too: " .. all) end end
			T.clean(w)
		end)

		test(("who is paid: %s, %s casts: the rider's own Wuber names them from the cast on"):format(o[1], first(who)), function()
			local w = T.newWorld()
			local _, by = crew(w, o[2])
			local r = P.rider(w, DAN)
			P.knows(w, r, ANA)
			P.request(w, r, ANA)
			local read = reader(w, r)
			P.reach(w, r, "ingroup")
			w:advance(3)
			read("the invite")
			if not o[2] then eq(r.W.ride.payee, nil, "nobody is named while it is open") end
			P.cast(w, by[who], DAN)
			w:advance(1)
			read("the cast")
			if who ~= ANA then eq(r.W.ride.payee, who, "named with the cast") end
			P.portal(w, others(who))
			P.takeSummon(w, r)
			P.reach(w, r, "arrived")
			w:advance(4)
			read("landed")
			eq(first(r.W.UI.RideView and r.W.UI.RideView().payto or r.W.ride.payto or r.W.ride.driver), first(who), "the page's name")
			P.pay(w, by[who], r, 10000)
			w:advance(2)
			local said = read("paid")
			show(said)
			T.clean(w)
		end)
	end
end

test("who is paid: Bea's summon breaks off and Ana's goes through: the page and the whispers say Ana, never Bea", function()
	for _, app in ipairs({ true, false }) do
		local w = T.newWorld()
		local _, by = crew(w)
		local r
		if app then
			r = P.rider(w, DAN)
			P.knows(w, r, ANA)
			P.request(w, r, ANA)
			P.reach(w, r, "ingroup")
		else
			w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
			w:botWhisper(DAN, by[ANA], "summon to ratchet pls")
			P.wait(w, 30, "Dan joins", function() return P.rowState(by[ANA], DAN) == "joined" end)
		end
		w:advance(3)
		P.cast(w, by[BEA], DAN)
		if r then eq(r.W.ride.payee, BEA, "Bea casts") end
		w:cancelRitual(BEA)
		P.wait(w, 90, "Dan waits again", function() return P.rowState(by[ANA], DAN) == "joined" end)
		w:advance(3)
		local c = P.row(by[ANA], DAN)
		eq(by[ANA].W.Driver.PayeeName(c), nil, "nobody is named while he waits again")
		local before = #w:whispersTo(DAN)
		P.cast(w, by[ANA], DAN)
		P.portal(w, BEA, CAL)
		if r then
			P.takeSummon(w, r)
			P.reach(w, r, "arrived")
			w:advance(2)
			ok(r.W.ride.payee == nil or r.W.ride.payee == ANA, "the page says " .. tostring(r.W.ride.payee))
			ok(P.sees(r, "Trade Anita 1g"), T.list(r:visibleTexts()))
		else
			w:advance(40)
			P.wait(w, 40, "Dan lands", function() return P.rowState(by[ANA], DAN) == "arrived" end)
			for _ = 1, 40 do
				w:advance(1)
				for _, x in pairs(by) do
					local p = x.W.Drive.Plan()
					if p.macrotext and p.macrotext:find("/w " .. first(DAN), 1, true) then P.press(x) end
				end
			end
			local list = w:whispersTo(DAN)
			ok(#list > before, "Dan is reminded")
			for i = before + 1, #list do ok(not list[i].text:find("Bea", 1, true) and list[i].from == ANA, tostring(list[i].from) .. ": " .. list[i].text) end
		end
		T.clean(w)
	end
end)

-- Dan waits in the group, `one` casts and it breaks off, then `two` casts; between(by) may change something. Returns his whispers
local function twice(one, two, between)
	local w = T.newWorld()
	local _, by = crew(w)
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, by[ANA], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(by[ANA], DAN) == "joined" end)
	w:advance(3)
	P.cast(w, by[one], DAN)
	w:cancelRitual(one)
	P.wait(w, 90, "Dan waits again", function() return P.rowState(by[ANA], DAN) == "joined" end)
	if between then between(by) end
	w:advance(3)
	P.cast(w, by[two], DAN)
	local out = {}
	for _, x in ipairs(w:whispersTo(DAN)) do out[#out + 1] = x end
	T.clean(w)
	return out
end

test("who is paid: a summon breaks off and another Warlock casts: their own greeting goes with that cast", function()
	local g = twice(BEA, ANA)
	eq(#g, 2, "a greeting from each")
	eq(g[2].from, ANA, "Ana's")
	ok(g[2].text:find("open a trade with me when you land", 1, true), g[2].text)
	eq(#twice(BEA, BEA), 1, "the same Warlock again greets once")
end)

test("who is paid: no second greeting to who paid already, nor in words that name nobody", function()
	eq(#twice(BEA, ANA, function(by) for _, x in pairs(by) do P.row(x, DAN).paid = 10000 end end), 1, "paid")
	eq(#twice(BEA, ANA, function(by) by[ANA].W.Drive.SetTemplate("greet", "Coming, {name}! {price}, please.") end), 1, "the driver's own words")
end)

test("who is paid: {caster} in the driver's own words is the one who casts now, also after a broken cast", function()
	local g = twice(BEA, ANA, function(by) by[ANA].W.Drive.SetTemplate("greet", "{caster} summons you, pay {payto} {price} please.") end)
	eq(#g, 2, "a greeting from each")
	eq(g[2].text, "Anita Lift summons you, pay me 1g please.", "Ana's")
	-- and in the first greeting
	local w = T.newWorld()
	local _, by = crew(w)
	by[BEA].W.Drive.SetTemplate("greet", "{caster} summons you, pay {payto} {price} please.")
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, by[ANA], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(by[BEA], DAN) == "joined" end)
	w:advance(3)
	P.cast(w, by[BEA], DAN)
	local last
	for _, x in ipairs(w:whispersTo(DAN)) do last = x end
	eq(last.from, BEA, "Bea greets") eq(last.text, "Bea Jones summons you, pay me 1g please.", "Bea's")
	T.clean(w)
end)

test("who is paid: a second greeting never pushes the dismount out of the click", function()
	local seen = {}
	twice(BEA, ANA, function(by)
		local c = by[ANA]
		local DR, mounted, real = c.W.Drive, c.env.IsMounted, c.W.Drive.Text
		c.env.IsMounted = function() return true end
		for n = 60, 200, 5 do -- longer and longer words: with room both go, without it the greeting stays out
			local words = ("a "):rep(math.floor(n / 2))
			-- stub: a greeting of any length that names who is paid
			DR.Text = function(kind, row, ...) if kind == "greet" then return "pay " .. tostring(DR.PayeeKey(row, kind)) .. " " .. words end return real(kind, row, ...) end
			DR.Button.Refresh()
			local p = DR.Plan()
			DR.Text = real
			ok(p.summon ~= nil and p.macrotext:find("/cast", 1, true), "it summons at " .. n .. ": " .. tostring(p.macrotext))
			ok(p.macrotext:find("/dismount", 1, true), "and dismounts at " .. n .. ": " .. p.macrotext)
			ok(#p.macrotext <= 255, "in one macro")
			seen[p.macrotext:find("/w ", 1, true) and "with" or "without"] = true
		end
		c.env.IsMounted = mounted
		DR.Button.Refresh()
	end)
	ok(seen.with and seen.without, "both cases were played")
end)

test("who is paid: the offer names nobody while anybody may summon, and the chosen Warlock as soon as there is one", function()
	local w = T.newWorld()
	local c, by = crew(w)
	local DR = c[1].W.Drive
	local row = { name = DAN, key = P.key(DAN), price = 10000, state = "lead" }
	eq(DR.Text("offer", row), "Anita Lift: saw you need a summon to Ratchet - it's 1g. Accept the invite and we'll bring you right over!", "open")
	eq(DR.Text("price", row), "Anita Lift: a summon to Ratchet is 1g. Whisper me \"summon\" and your invite is on its way.", "the price")
	DR.SetTemplate("price", "{price}, trade {payto}")
	eq(DR.Text("price", row), "1g, trade any of us", "the driver's own words, while it is open")
	DR.SetOpt("chooseCaster", true)
	DR.SetSummoners({ BEA })
	w:advance(3)
	eq(DR.Text("offer", row), "Anita Lift: saw you need a summon to Ratchet - it's 1g, paid to Bea Jones by trade. Accept the invite and we'll bring you right over!", "chosen")
	eq(DR.Text("price", row), "1g, trade Bea Jones", "and in the driver's own words")
	-- landed, and nobody saw whose summon it was: one window asks for the gold, the captain's
	DR.SetOpt("chooseCaster", false)
	w:advance(5)
	local n = 0
	for name, x in pairs(by) do
		local D = x.W.Drive
		local late = { name = DAN, key = P.key(DAN), price = 10000, state = "arrived" }
		eq(D.PayeeKey(late), P.key(ANA), first(name) .. "'s window: the captain")
		if D.Speaks(D.PayeeKey(late)) then n = n + 1 end
	end
	eq(n, 1, "one window speaks")
	T.clean(w)
end)
