-- 2.9.13: whom a rider is told to pay. While whoever clicks first summons, nobody is named before the cast; the greeting goes with
-- the cast and names the Warlock who casts. Breaks that cast off and another Warlock's goes through, their greeting, the rider's
-- window and the trade that opens name them. (3.0.0: every Warlock may, unless "Choose who summons" is on: choose.) With a main caster, with turns and with a captain who does not cast: as before.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local LONG = "Bartholomewson Featherstonehaugh"
local TOWN, HOME = "Undercity", "Orgrimmar"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function first(name) return (name:match("^%S+")) end

-- Ana leads (class: what she is), Bea and Cal are Warlocks; all three have Wuber. opts: list = who is ticked, in this order; caster ("-":
-- whoever clicks first); choose = "Choose who summons" is on, turns = "Take turns"; old[name] = that window runs 2.9.12; plain[name] = no Wuber.
local function crew(opts)
	local w = H.NewWorld({})
	local c, names = {}, { ANA, BEA, CAL }
	local plain, old = opts.plain or {}, opts.old or {}
	for i, me in ipairs(names) do
		if plain[me] then
			w:addBot(me, { spot = TOWN, class = "WARLOCK", shards = 10 })
		else
			local list = {}
			for _, n in ipairs(names) do
				if n ~= me then list[#list + 1] = { name = n, role = (n ~= ANA or not opts.class) and "lock" or "helper", app = not plain[n] } end
			end
			local char = { crew = list, captain = i == 1 and "" or ANA, wizard = true, price = 10000 }
			if i == 1 then
				char.summoners, char.caster = opts.list, opts.caster
			end
			c[me] = w:addClient(me, { spot = TOWN, class = i == 1 and opts.class or "WARLOCK", shards = 10,
				addonDirs = old[me] and { Wuber = old[me] } or nil, saved = { Wuber = {
					drive = i == 1 and { opts = { chooseCaster = opts.choose == true, takeTurns = opts.turns == true } } or nil, chars = { [key(me)] = char } } } })
		end
	end
	w:group(names)
	w:advance(3)
	ok(c[ANA].W.Drive.SetOpen(true), "open")
	w:advance(5)
	return w, c
end
local function row(c, who) return c.W.Drive.customers[key(who or DAN)] end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function untilTrue(w, secs, what, fn)
	for _ = 1, secs * 4 do if fn() then return end w:advance(0.25) end
	ok(fn(), what)
end
-- Dan asks by whisper, and stands in the group
local function join(w, c, who)
	w:addBot(who or DAN, { spot = HOME, class = "ROGUE", money = 500000 })
	w:botWhisper(who or DAN, c[ANA], "summon pls")
	untilTrue(w, 30, "in the group", function() return row(c[ANA], who) and row(c[ANA], who).state == "joined" end)
	w:advance(2)
end
-- Dan has Wuber and books Ana there
local function book(w, c, dir)
	local r = T.rider(w, DAN, { spot = HOME, class = "ROGUE", money = 500000, addonDirs = dir and { Wuber = dir } or nil })
	r.W.UI.Show("home")
	untilTrue(w, 120, "the rider hears Ana", function() local d = r.W.drivers[key(ANA)] return d and d.state == "open" end)
	T.requestVia(r, key(ANA))
	untilTrue(w, 60, "in the group", function() return row(c[ANA]) and row(c[ANA]).state == "joined" end)
	w:advance(3)
	return r
end
-- `by` presses the big button and casts; the two others click the portal; Dan accepts and stands there
local function cast(w, c, by, who)
	untilTrue(w, 15, by .. " is offered the summon: " .. tostring(c[by].W.Drive.Plan().title), function() return c[by].W.Drive.Plan().summon ~= nil end)
	press(c[by])
	w:advance(1.5)
	eq(row(c[ANA], who).caster, key(by), by .. " casts")
end
local function land(w, c, by, r)
	for _, n in ipairs({ ANA, BEA, CAL }) do if n ~= by then w:clickPortal(n) w:advance(0.5) end end
	w:advance(1)
	if r and r.player.pendingSummon then r.env.C_SummonInfo.ConfirmSummon() end
	untilTrue(w, 30, "landed", function() return row(c[ANA]).state == "arrived" end)
end
local function breakOff(w, c, by)
	w:cancelRitual(by)
	untilTrue(w, 90, "broken off", function() return row(c[ANA]).state == "joined" end)
	w:advance(3)
end
-- every whisper Dan got so far, one string each; and the one with a word about the trade
local function heard(w, who)
	local out = {}
	for _, x in ipairs(w:whispersTo(who or DAN)) do out[#out + 1] = { from = x.from, text = x.text } end
	return out
end
-- no whisper names another payee than `who`: "with me" only from their own window, their name from any other
local function onlyNames(w, who, rider)
	for _, x in ipairs(heard(w, rider)) do
		local said = x.text:match("trade with (.-) when you land") or x.text:match("trade with (.-) and type") or x.text:match("paid to (.-) by trade")
			or x.text:match("! (%S+ %S+) got your")
		if said == "me" then eq(x.from, who, "with me: " .. x.text)
		elseif said and said ~= "any of us" then eq(said, who, x.text) end
	end
end
local function trades(w, c)
	local out = {}
	for name, x in pairs(c) do
		local was = x.env.InitiateTrade
		x.env.InitiateTrade = function(...) out[#out + 1] = name return was(...) end
	end
	return out
end
local function page(r) return " " .. table.concat(r:visibleTexts(), " | ") .. " " end
-- everything the big buttons owe is whispered, for `secs` seconds; Dan pays whoever's trade window he has
local function rest(w, c, secs, pays)
	local dan = w:player(DAN)
	for _ = 1, secs do
		w:advance(1)
		for _, x in pairs(c) do
			local p = x.W.Drive.Plan()
			if p.macrotext and p.macrotext:find("/w Dan", 1, true) then press(x) end
		end
		if pays and dan.trade then
			w:typeTradeMoney(dan, 1, 0, 0) w:tradeAccept(dan) w:advance(0.3)
			for _, x in pairs(c) do if x.W.Drive.Plan().title:find("Accept", 1, true) then press(x) end end
			w:advance(1)
		end
	end
end

local WHO = { list = { ANA, BEA, CAL }, caster = "-" } -- all ticked, Ana first in the list, whoever clicks first

test("payee name: whoever clicks first: Bea casts, and every whisper, the rider's window and the trade name Bea", function()
	local w, c = crew(WHO)
	-- before the cast nobody is named, in no window
	for _, x in pairs(c) do
		local t = x.W.Drive.Text("offer", { name = DAN, key = key(DAN), price = 10000, state = "invited" })
		ok(t:find("it's 1g. Accept the invite", 1, true), t)
	end
	local r = book(w, c)
	eq(r.W.ride.payee, nil, "nobody casts yet: nobody is named")
	local opened = trades(w, c)
	cast(w, c, BEA)
	local g = heard(w)
	eq(g[#g].from, BEA, "Bea greets")
	ok(g[#g].text:find("please open a trade with me when you land.", 1, true), g[#g].text)
	eq(r.W.ride.payee, BEA, "the rider's window")
	land(w, c, BEA, r)
	w:advance(4)
	ok(page(r):find("Pay Bea", 1, true) or page(r):find("Trade Bea", 1, true), page(r))
	ok(not page(r):find("Pay Ana", 1, true) and not page(r):find("Trade Ana", 1, true), page(r))
	rest(w, c, 40, true)
	eq(table.concat(opened, ","), BEA, "one trade, Bea's")
	eq(w:player(DAN).money, 490000, "paid once")
	onlyNames(w, BEA)
	g = heard(w)
	ok(g[#g].from == BEA and g[#g].text:find("Thank you, Dan!", 1, true), g[#g].text) -- (3.0.0: "Bea Jones got your 1g" only with chosen Warlocks)
	T.clean(w)
end)

test("payee name: Bea casts and nobody pays: the reminder is Bea's and names her", function()
	local w, c = crew(WHO)
	join(w, c)
	cast(w, c, BEA)
	land(w, c, BEA)
	rest(w, c, 40)
	local g = heard(w)
	eq(g[#g].from, BEA, "Bea's window reminds")
	ok(g[#g].text:find("Please open a trade with me and type 1g.", 1, true), g[#g].text)
	onlyNames(w, BEA)
	T.clean(w)
end)

test("payee name: a main caster and taking turns: the names as before", function()
	for _, o in ipairs({ { list = { BEA, ANA, CAL }, choose = true }, { list = { ANA, BEA, CAL }, choose = true, turns = true } }) do
		local w, c = crew(o)
		join(w, c)
		local by = c[ANA].W.Drive.NextCaster(DAN) == key(BEA) and BEA or ANA
		if not o.turns then eq(by, BEA, "the first of the list is the main caster") end
		local t = c[ANA].W.Drive.Text("offer", { name = DAN, key = key(DAN), price = 10000, state = "invited" })
		ok(t:find("paid to " .. (by == ANA and "me" or by) .. " by trade", 1, true), t)
		cast(w, c, by)
		land(w, c, by)
		rest(w, c, 40)
		local g = heard(w)
		eq(#g, 2, "the greeting and the reminder")
		ok(g[1].from == by and g[1].text:find("please open a trade with me when you land.", 1, true), g[1].text)
		ok(g[2].from == by and g[2].text:find("Please open a trade with me and type 1g.", 1, true), g[2].text)
		T.clean(w)
	end
end)

test("payee name: Bea's cast breaks off and Ana's goes through: whisper, window and trade say Ana", function()
	local w, c = crew(WHO)
	local r = book(w, c)
	local opened = trades(w, c)
	cast(w, c, BEA)
	eq(r.W.ride.payee, BEA, "Bea first")
	breakOff(w, c, BEA)
	cast(w, c, ANA)
	local g = heard(w)
	eq(#g, 2, "a greeting from each")
	ok(g[2].from == ANA and g[2].text:find("please open a trade with me when you land.", 1, true), g[2].from .. ": " .. g[2].text)
	eq(r.W.ride.payee, ANA, "the rider's window follows")
	land(w, c, ANA, r)
	w:advance(4)
	ok(page(r):find("Pay Ana", 1, true) or page(r):find("Trade Ana", 1, true), page(r))
	ok(not page(r):find("Pay Bea", 1, true) and not page(r):find("Trade Bea", 1, true), page(r))
	rest(w, c, 40, true)
	eq(table.concat(opened, ","), ANA, "one trade, Ana's")
	eq(w:player(DAN).money, 490000, "paid once")
	T.clean(w)
end)

test("payee name: the same Warlock again after a broken cast does not greet twice; nor another, where the words name nobody", function()
	local w, c = crew(WHO)
	join(w, c)
	cast(w, c, BEA)
	breakOff(w, c, BEA)
	cast(w, c, BEA)
	eq(#heard(w), 1, "greeted once")
	T.clean(w)
	-- the driver's own words, without {payto}
	w, c = crew(WHO)
	for _, x in pairs(c) do ok(x.W.Drive.SetTemplate("greet", "Coming, {name}! {price} when you land, please."), "saved") end
	join(w, c)
	cast(w, c, BEA)
	breakOff(w, c, BEA)
	cast(w, c, ANA)
	local g = heard(w)
	eq(#g, 1, "greeted once")
	eq(g[1].text, "Coming, Dan! 1g when you land, please.")
	T.clean(w)
end)

test("payee name: paid already, then the other Warlock casts: no second word about the fare", function()
	local w, c = crew(WHO)
	join(w, c)
	cast(w, c, BEA)
	breakOff(w, c, BEA)
	for _, x in pairs(c) do row(x).paid = 10000 end
	cast(w, c, ANA)
	eq(#heard(w), 1, "greeted once")
	T.clean(w)
end)

test("payee name: Ana leads and may cast, Bea casts this rider: no greeting of Ana's says with me", function()
	-- the greeting goes by itself from Ana's window; Bea's hands her whispers to the chat box and sends none
	local w, c = crew(WHO)
	ok(c[ANA].W.Drive.SetLineOn("greet", true), "the greeting goes by itself")
	c[BEA].W.Drive.opts().whisperMode = "off"
	join(w, c)
	eq(c[ANA].W.Drive.MayCast(), true, "Ana may cast")
	cast(w, c, BEA)
	w:advance(3)
	local g = heard(w)
	eq(#g, 1, "one greeting")
	eq(g[1].from, ANA, "from Ana's window")
	ok(g[1].text:find("please open a trade with Bea Jones when you land.", 1, true), g[1].text)
	-- the words of that message, asked for in Ana's window at any time
	ok(not c[ANA].W.Drive.Text("greet", row(c[ANA])):find("with me", 1, true), "asked for by hand")
	T.clean(w)
end)

test("payee name: a greeting too long for the click that casts comes after the cast, from the Warlock who casts (3.0.0)", function()
	local w, c = crew(WHO)
	join(w, c, LONG)
	local DR = c[ANA].W.Drive
	ok(DR.SetTemplate("greet", "{service} here: your summon to {dest} is on its way, stay where you are and accept it when the window pops up. It is {price} and you open a trade with {payto} when you land, no hurry."), "saved")
	w:advance(2)
	local p = DR.Plan()
	ok(p.macrotext and p.macrotext:find("/cast", 1, true) and not p.macrotext:find("/w ", 1, true), "the cast alone: " .. tostring(p.macrotext))
	cast(w, c, ANA, LONG)
	eq(#heard(w, LONG), 0, "nothing said before it")
	press(c[ANA])
	w:advance(1)
	local g = heard(w, LONG)
	eq(#g, 1, "greeted by the next click")
	eq(g[1].from, ANA)
	ok(g[1].text:find("open a trade with me when you land", 1, true), g[1].text)
	T.clean(w)
end)

test("payee name: Ana greets alone and names herself, Bea is quicker: Bea's greeting goes with her cast", function()
	local w, c = crew(WHO)
	join(w, c)
	-- (what an Ana with 2.9.12 leaves behind: greeted, not cast)
	c[ANA].W.Drive.Do("GR", DAN)
	w:advance(1)
	cast(w, c, BEA)
	local g = heard(w)
	eq(#g, 1, "Bea's")
	ok(g[1].from == BEA and g[1].text:find("with me when you land", 1, true), g[1].text)
	T.clean(w)
end)

test("payee name: whispers by the chat box: the line that waits after Bea's click names Bea", function()
	local w, c = crew(WHO)
	c[BEA].W.Drive.opts().whisperMode = "box"
	join(w, c)
	local line
	local util = c[BEA].env.ChatFrameUtil
	local was = util and util.OpenChat
	if util then util.OpenChat = function(text, ...) line = text return was(text, ...) end
	else local f = c[BEA].env.ChatFrame_OpenChat c[BEA].env.ChatFrame_OpenChat = function(text, ...) line = text return f(text, ...) end end
	untilTrue(w, 15, "Bea is offered the summon", function() return c[BEA].W.Drive.Plan().summon ~= nil end)
	press(c[BEA])
	w:advance(1)
	ok(line and line:find("please open a trade with me when you land.", 1, true), tostring(line))
	T.clean(w)
end)

test("payee name: Ana may cast and asks a Warlock without Wuber to summon: the greeting names that Warlock", function()
	local w, c = crew({ list = { BEA, ANA, CAL }, choose = true, plain = { [BEA] = true } })
	join(w, c)
	local p = c[ANA].W.Drive.Plan()
	for line in tostring(p.macrotext):gmatch("[^\n]+") do
		if line:find("with me", 1, true) then ok(p.macrotext:find("/cast", 1, true), "with me only beside my own cast: " .. p.macrotext) end
	end
	c[ANA].W.Drive.PumpChat()
	local g = c[ANA].W.Drive.Text("greet", row(c[ANA]))
	ok(g:find("please open a trade with Bea Jones when you land.", 1, true), g)
	T.clean(w)
end)

test("payee name: a captain who does not cast: named as before", function()
	for _, class in ipairs({ "MAGE", "PRIEST" }) do
		local w, c = crew({ class = class, list = { BEA, CAL }, choose = true })
		join(w, c)
		local t = c[ANA].W.Drive.Text("offer", { name = DAN, key = key(DAN), price = 10000, state = "invited" })
		ok(t:find("paid to Bea Jones by trade", 1, true), t)
		t = c[ANA].W.Drive.Text("greet", row(c[ANA]))
		ok(t:find("please open a trade with Bea Jones when you land.", 1, true), t)
		cast(w, c, BEA)
		land(w, c, BEA)
		rest(w, c, 40, true)
		local g = heard(w)
		ok(g[1].from == BEA and g[1].text:find("with me when you land", 1, true), g[1].text)
		ok(g[#g].text:find("Bea Jones got your 1g", 1, true), g[#g].text)
		onlyNames(w, BEA)
		eq(w:player(DAN).money, 490000, "paid once")
		T.clean(w)
	end
end)

test("payee name: {caster} in the driver's own words is the one who casts now, also after a broken cast", function()
	local w, c = crew(WHO)
	for _, x in pairs(c) do ok(x.W.Drive.SetTemplate("greet", "{caster} summons you, pay {payto} {price} please."), "saved") end
	join(w, c)
	cast(w, c, BEA)
	breakOff(w, c, BEA)
	cast(w, c, ANA)
	local g = heard(w)
	eq(g[#g].from, ANA, "Ana greets")
	ok(g[#g].text:find("Ana Smith summons you", 1, true), g[#g].text)
	T.clean(w)
end)

test("payee name: a second greeting never pushes the dismount out of the click", function()
	local w, c = crew(WHO)
	join(w, c)
	cast(w, c, BEA)
	breakOff(w, c, BEA)
	c[ANA].env.IsMounted = function() return true end
	local DR = c[ANA].W.Drive
	local seen = {}
	for n = 60, 200, 5 do -- longer and longer words: with room both go, without it the greeting stays out
		local words = ("a "):rep(math.floor(n / 2))
		local real = DR.Text
		DR.Text = function(kind, ...) if kind == "greet" then return "pay {payto} " .. words .. tostring((select(1, ...)) and (select(1, ...)).payee) end return real(kind, ...) end
		DR.Button.Refresh()
		local p = DR.Plan()
		DR.Text = real
		ok(p.summon ~= nil and p.macrotext:find("/cast", 1, true), "it summons at " .. n .. ": " .. tostring(p.macrotext))
		ok(p.macrotext:find("/dismount", 1, true), "and dismounts at " .. n .. ": " .. p.macrotext)
		ok(#p.macrotext <= 255, "in one macro")
		seen[p.macrotext:find("pay {payto}", 1, true) and "with" or "without"] = true
	end
	ok(seen.with and seen.without, "both cases were played")
	T.clean(w)
end)

local dir, why = release("v2.9.12")
test("payee name: a rider with 2.9.12 reads the Warlock who casts, also after a broken cast", function()
	if not dir then print("SKIP payee name, beside 2.9.12: " .. tostring(why)) return end
	local w, c = crew(WHO)
	local r = book(w, c, dir)
	cast(w, c, BEA)
	eq(r.W.ride.payee, BEA, "Bea first")
	breakOff(w, c, BEA)
	cast(w, c, ANA)
	eq(r.W.ride.payee, ANA, "then Ana")
	land(w, c, ANA, r)
	w:advance(4)
	ok(page(r):find("Pay Ana", 1, true) or page(r):find("Trade Ana", 1, true), page(r))
	T.clean(w)
end)

test("payee name: a crew window with 2.9.12: whoever casts, the rider's window and the trade are right, paid once", function()
	if not dir then print("SKIP payee name, beside 2.9.12: " .. tostring(why)) return end
	for _, o in ipairs({ { old = BEA, by = BEA }, { old = BEA, by = ANA }, { old = ANA, by = BEA } }) do
		local w, c = crew({ list = WHO.list, caster = "-", old = { [o.old] = dir } })
		local r = book(w, c)
		local opened = trades(w, c)
		cast(w, c, o.by)
		land(w, c, o.by, r)
		w:advance(4)
		ok(page(r):find("Pay " .. first(o.by), 1, true) or page(r):find("Trade " .. first(o.by), 1, true), o.old .. " is old: " .. page(r))
		rest(w, c, 40, true)
		eq(table.concat(opened, ","), o.by, o.old .. " is old: one trade")
		eq(w:player(DAN).money, 490000, "paid once")
		local g = heard(w)
		if o.old ~= o.by then ok(g[1].from == o.by and g[1].text:find("with me when you land", 1, true), g[1].text) end
		T.clean(w)
	end
end)
