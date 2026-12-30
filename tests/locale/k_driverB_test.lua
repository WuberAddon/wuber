-- Phase K, group driverB: the driver screens Customers, Sheets, Earnings, Messages, Wizard and Crew show their
-- sentences (a name, a count, a day in them) through W.Lf / W.Plural, so a German client reads the language's
-- sentence with the values filled in, and an English client reads exactly the old English.
-- A made-up German pack marks each translated key with "[de] ", put into Locales/deDE.lua as the client loads it.
local T = ...
local test, eq, ok, list = T.test, T.eq, T.ok, T.list

local KEYS = {
	-- Customers
	"Note: %s", "Gifted on %s: you gave them a ride as a gift.", "%d customer", "%d customers", "%d ride", "%d rides",
	"last %s", "%d ride with you", "%d rides with you", "Gifted %s",
	-- Earnings
	"%d summon", "%d summons", "%d click", "%d clicks",
	"Nobody clicked: the Warlocks share it all by summons. Silver left over goes to the driver.",
	"Nobody summoned: the clickers share it all by clicks. Silver left over goes to the driver.",
	"%s open",
	-- Messages
	"Sent %s.", "sent %s.", "%d player", "%d players", "%s can ride with you again",
	-- Sheets
	"Wuber's lowest fare is %s", "Wuber's lowest fare is %s: it'll be %s",
	-- Wizard, Crew
	"%d clicker", "%d clickers", "%d shard", "%d shards",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

local function client(w, german)
	local opts = { spot = "Ratchet", class = "WARLOCK", shards = 20 }
	if german then
		local extra = packSource()
		opts.locale, opts.languageOn = "deDE", true
		opts.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local d = w:addClient("Anita", opts)
	T.settle(w)
	return d
end

local function shows(c, text) return #c:findText(text, false, true) > 0 end
local function seen(c) return list(c:visibleTexts()) end

-- the sentences that come back from functions (no screen needed)
test("locale k driverB: the split card's casts and clicks, and its rule, read German and English", function()
	local w = T.newWorld()
	local d = client(w, true)
	local D = d.W.Driver
	eq(D.CutWords(2, 1), "[de] 2 summons · [de] 1 click", "casts and clicks, German")
	eq(D.CutWords(0, 5), "[de] 5 clicks", "only clicks, German")
	eq(D.CutRuleText("clicks", 40, { { casts = 2, clicks = 0 } }),
		"[de] Nobody clicked: the Warlocks share it all by summons. Silver left over goes to the driver.", "nobody clicked, German")
	eq(D.CutRuleText("clicks", 40, { { casts = 0, clicks = 2 } }),
		"[de] Nobody summoned: the clickers share it all by clicks. Silver left over goes to the driver.", "nobody cast, German")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	local E = e.W.Driver
	eq(E.CutWords(2, 1), "2 summons · 1 click", "casts and clicks, English")
	eq(E.CutWords(1, 0), "1 summon", "one cast, English")
	eq(E.CutRuleText("clicks", 40, { { casts = 2, clicks = 0 } }),
		"Nobody clicked: the Warlocks share it all by summons. Silver left over goes to the driver.", "nobody clicked, English")
	eq(E.CutRuleText("clicks", 40, { { casts = 0, clicks = 2 } }),
		"Nobody summoned: the clickers share it all by clicks. Silver left over goes to the driver.", "nobody cast, English")
	T.clean(w2)
end)

local function tipLines(d)
	local DR = d.W.Drive
	DR.SetNote("Dan Rider", "Hello")
	DR.SetGifted("Dan Rider")
	local lines = {}
	d.W.Driver.CustomerTip({ name = "Dan Rider" }, lines)
	return lines
end

test("locale k driverB: a customer's tooltip lines (note, gift) read German and English", function()
	local w = T.newWorld()
	local d = client(w, true)
	local lines = tipLines(d)
	eq(lines[1], "[de] Note: Hello", "the note line, German")
	local day = tostring(lines[2]):match("^%[de%] Gifted on (.-): you gave them a ride as a gift%.$")
	ok(day, "the gift line, German (" .. tostring(lines[2]) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	local el = tipLines(e)
	eq(el[1], "Note: Hello", "the note line, English")
	local eday = tostring(el[2]):match("^Gifted on (.-): you gave them a ride as a gift%.$")
	ok(eday, "the gift line, English (" .. tostring(el[2]) .. ")")
	eq(el[2], "Gifted on " .. eday .. ": you gave them a ride as a gift.", "the gift line, exact English")
	T.clean(w2)
end)

local function customersScreen(d, w)
	local DR = d.W.Drive
	DR.Log().rides[1] = table.concat({ d.env.time() - 600, 5000, "Dan Rider", "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote("Dan Rider", "Hello")
	T.openDrive(d)
	d.W.Driver.ShowScreen("customers")
	w:advance(1)
end

test("locale k driverB: the Customers screen counts and describes riders in the client's language", function()
	local w = T.newWorld()
	local d = client(w, true)
	customersScreen(d, w)
	ok(shows(d, "[de] 1 customer"), "the count is plural-formed (" .. seen(d) .. ")")
	ok(shows(d, "[de] 1 ride"), "the row's rides (" .. seen(d) .. ")")
	ok(shows(d, "[de] last "), "the row's last day (" .. seen(d) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	customersScreen(e, w2)
	ok(shows(e, "1 customer"), "English count (" .. seen(e) .. ")")
	ok(shows(e, "1 ride"), "English rides")
	ok(shows(e, "last "), "English last day")
	eq(#e:findText("[de]", false, true), 0, "no made-up German in English")
	T.clean(w2)
end)

test("locale k driverB: the Blocked screen counts players in the client's language", function()
	local w = T.newWorld()
	local d = client(w, true)
	d.W.Drive.Blacklist("Zed Rider", "no tip")
	T.openDrive(d)
	d.W.Driver.ShowScreen("blocked")
	w:advance(1)
	ok(shows(d, "[de] 1 player"), "the count (" .. seen(d) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	e.W.Drive.Blacklist("Zed Rider", "no tip")
	T.openDrive(e)
	e.W.Driver.ShowScreen("blocked")
	w2:advance(1)
	ok(shows(e, "1 player"), "English count (" .. seen(e) .. ")")
	T.clean(w2)
end)

test("locale k driverB: a message's editor says when it is sent in the client's language", function()
	local w = T.newWorld()
	local d = client(w, true)
	T.openDrive(d)
	d.W.Driver.ShowScreen("messages", "greet")
	w:advance(1)
	ok(shows(d, "[de] Sent when you start their summon.") or shows(d, "[de] sent when you start their summon."), "the line (" .. seen(d) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	T.openDrive(e)
	e.W.Driver.ShowScreen("messages", "greet")
	w2:advance(1)
	local lines = e:visibleTexts()
	local found = false
	for _, t in ipairs(lines) do
		if t == "Sent when you start their summon." or t == "Greeting · sent when you start their summon." then found = true end
	end
	ok(found, "English line (" .. seen(e) .. ")")
	T.clean(w2)
end)

-- (3.0.0: the sheet says it when a lower price is typed, and as the reason why - rests at the lowest one)
local function lowFare(w, c)
	T.openDrive(c)
	c.W.Driver.ShowSheet("sheet")
	w:advance(1)
	local s = c.W.UI.drive.screens.sheet
	c:type(s.price.edit, "1g", false)
	w:advance(0.5)
	local why = s.less.why
	c:type(s.price.edit, "50s", false)
	w:advance(0.5)
	return tostring(why)
end
test("locale k driverB: the price sheet names the lowest fare in the client's language", function()
	local w = T.newWorld()
	local d = client(w, true)
	local why = lowFare(w, d)
	ok(why:find("[de] Wuber's lowest fare is ", 1, true), "why - rests (" .. why .. ")")
	ok(shows(d, "[de] Wuber's lowest fare is "), "the line (" .. seen(d) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	why = lowFare(w2, e)
	ok(why:find("^Wuber's lowest fare is "), "why - rests, English (" .. why .. ")")
	ok(shows(e, "Wuber's lowest fare is "), "English line (" .. seen(e) .. ")")
	eq(#e:findText("[de]", false, true), 0, "no made-up German in English")
	T.clean(w2)
end)

test("locale k driverB: the Earnings summary line counts rides and open time in the client's language", function()
	local w = T.newWorld()
	local d = client(w, true)
	T.openDrive(d)
	d.W.Driver.ShowScreen("earnings")
	w:advance(1)
	ok(shows(d, "[de] 0 rides"), "the rides (" .. seen(d) .. ")")
	ok(shows(d, "[de] 0 min open"), "the open time (" .. seen(d) .. ")")
	T.clean(w)
	local w2 = T.newWorld()
	local e = client(w2, false)
	T.openDrive(e)
	e.W.Driver.ShowScreen("earnings")
	w2:advance(1)
	ok(shows(e, "0 rides"), "English rides (" .. seen(e) .. ")")
	ok(shows(e, "0 min open"), "English open time")
	T.clean(w2)
end)
