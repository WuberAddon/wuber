-- The discount for regulars is gone (3.0.0): the driver's price is the price. A rule saved by 2.9.x (W.Char().regulars) does nothing
-- any more: not to the fare, not to a whisper, not to the settings; a deal the driver took still counts. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOLD = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	DR.char().price = GOLD
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

-- n finished rides for name, a day apart (so each counts as its own ride)
local function history(a, DR, name, n)
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, n do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 86400, GOLD, name, "Undercity", "t", GOLD }, ",")
	end
end

local function say(w, faction, text, name)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction }) end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
	return name
end

local RULE = { after = 3, off = 10 } -- as 2.9.x saved it

test("regulars 1: no code asks for the saved rule, and it is left as it was", function()
	local w, a, DR = openDriver()
	for _, name in ipairs({ "Regulars", "SetRegulars", "SetRegularsPart", "RegularPrice", "REGULAR_MAX_OFF" }) do eq(DR[name], nil, name) end
	DR.char().regulars, DR.char().regularsAt = RULE, 5
	history(a, DR, "Pat Rider", 9)
	w:advance(30)
	eq(DR.char().regulars, RULE)
	eq(RULE.after .. " " .. RULE.off, "3 10", "an older Wuber finds its own rule again")
	T.clean(w)
end)

test("regulars 2: many rides, few or none: everybody hears the same fare, whatever rule was saved", function()
	for _, rule in ipairs({ { after = 3, off = 10 }, { after = 1, off = 50 }, { after = "2", off = "20" } }) do
		local w, a, DR, f = openDriver()
		DR.char().regulars = rule
		history(a, DR, "Pat Rider", 9)
		history(a, DR, "New Rider", 2)
		for _, name in ipairs({ "Pat Rider", "New Rider", "Nobody Here" }) do
			local c = DR.customers[key(say(w, f, "wtb summon to uc", name))]
			eq(c and c.price, GOLD, name)
			eq(c.agreed, nil, "and no deal is noted")
		end
		T.clean(w)
	end
end)

test("regulars 3: every whisper and what is due name the driver's price", function()
	local w, a, DR, f = openDriver()
	DR.char().regulars = RULE
	history(a, DR, "Pat Rider", 5)
	local c = DR.customers[key(say(w, f, "wtb summon to uc", "Pat Rider"))]
	eq(DR.Due(c), GOLD)
	for _, kind in ipairs({ "price", "greet", "pay" }) do
		local text = DR.Text(kind, c)
		ok(text:find("1g", 1, true) and not text:find("90s", 1, true), kind .. ": " .. text)
	end
	T.clean(w)
end)

test("regulars 4: a lower price they typed and the driver takes is still their fare", function()
	local w, a, DR, f = openDriver()
	DR.char().regulars = RULE
	DR.SetOpt("skipLowOffers", false)
	DR.char().price = 20000
	DR.SetLowestPrice(16000)
	history(a, DR, "Pat Rider", 5)
	local c = DR.customers[key(say(w, f, "wtb summon to uc 1g 70s", "Pat Rider"))]
	eq(c and c.price, 17000, "what they offered")
	T.clean(w)
end)

test("regulars 5: a broken or half a rule in the saved data breaks nothing at login", function()
	for _, rule in ipairs({ "3,10", 5, { after = 3 }, { off = 10 }, { after = "x", off = {} } }) do
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { chars = { [key(T.ANITA)] = { price = 20000, wizard = true, regulars = rule, regularsAt = "x" } } } } })
		T.settle(w)
		local DR = a.W.Drive
		ok(DR.SetOpen(true))
		history(a, DR, "Pat Rider", 9)
		w:addBot("Pat Rider", { spot = "Ratchet", acceptsInvites = false })
		w:botWhisper("Pat Rider", a, "summon pls")
		w:advance(1)
		eq(DR.customers["pat rider"].price, 20000, type(rule))
		T.clean(w)
	end
end)

test("regulars 6: Settings, Driving has neither row, and the search finds none", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	d.W.Drive.char().regulars = RULE
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local C = d.W.UI.settings.controls
	ok(C["drive.lowestPrice"], "control: the page is there")
	eq(C["drive.regularsAfter"], nil)
	eq(C["drive.regularsOff"], nil)
	for _, card in ipairs(d.W.Mod("UI.Settings.Pages").Data("drivingAdv").groups) do
		for _, row in ipairs(card.rows) do ok(not tostring(row.title):lower():find("regular", 1, true), tostring(row.title)) end
	end
	T.clean(w)
end)
