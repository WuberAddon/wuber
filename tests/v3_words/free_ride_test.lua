-- The greeting of a ride with nothing to pay (a fare of 0, a gift) asks for no trade, in every language; a guild ride on the house has its own.
-- A ride with a fare, and words the driver wrote, stay as they are. Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local FREE = "{service}: summoning you to {dest} now - please accept the summon! The ride is free."
-- the word for a trade as the greeting of a paid ride says it
local TRADE = { deDE = "Handel", esES = "intercambio", esMX = "intercambio", frFR = "échange", koKR = "거래", ptBR = "negociação", ruRU = "обмен",
	zhCN = "交易", zhTW = "交易" }

local function row(o) o.name, o.key, o.payee = "Dan Rider", "dan rider", T.ANITA return o end

test("free ride: the greeting asks for no trade when nothing is to be paid", function()
	local w = T.newWorld()
	local DR = T.driver(w, T.ANITA).W.Drive
	T.settle(w)
	local paid = DR.Text("greet", row({ price = 5000 }))
	ok(paid:find("The ride is 50s; ", 1, true) and paid:find("trade", 1, true), "a fare: " .. paid)
	for what, c in pairs({ free = row({ price = 0 }), gift = row({ price = 5000, gifted = true }) }) do
		local said = DR.Text("greet", c)
		ok(said:find("please accept the summon! The ride is free.$"), what .. ": " .. said)
		ok(not said:find("trade", 1, true), what .. " names no trade")
	end
	local guild = DR.Text("greet", row({ price = 0, guildHouse = true }))
	ok(guild:find("On the house (guild): nothing to pay, no trade. ", 1, true) == 1, "a guild ride says whose gift it is: " .. guild)
	eq(DR.TemplateSpam(FREE), nil, "it passes the spam filter")
	ok(DR.SetTemplate("greet", "Coming, {name}! {price}, trade me."), "the driver's own words")
	eq(DR.Text("greet", row({ price = 0 })), "Coming, Dan! free, trade me.", "are sent as written")
	T.clean(w)
end)

test("free ride: the same in the nine languages", function()
	for lang, trade in pairs(TRADE) do
		local w = T.newWorld()
		local W = T.driver(w, T.ANITA, { locale = lang, languageOn = true }).W
		T.settle(w)
		local paid, free = W.Drive.Text("greet", row({ price = 5000 })), W.Drive.Text("greet", row({ price = 0 }))
		ok(paid:find(trade, 1, true), lang .. ", a fare: " .. paid)
		ok(not free:find(trade, 1, true) and not free:find("The ride is", 1, true), lang .. ", free: " .. free)
		T.clean(w)
	end
end)
