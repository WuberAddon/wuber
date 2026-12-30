-- The words of version 3: what a question typed in Settings answers, a trip nobody rated, and a price of nothing in every language.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function settings(warlock)
	local w = T.newWorld()
	local c = warlock and T.driver(w, T.BOB) or T.rider(w)
	T.settle(w)
	c.W.db.coach = true
	c.env.date = function(f, t) return f == "%m" and "12" or os.date(f, t) end -- (December: the hat has its row)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings()
	w:advance(1)
	return w, c, c.W.UI.settings, c.W.Mod("UI.Settings.Find")
end
local function first(Find, words)
	local m = Find.match(words)[1]
	return m and m.label or "nothing"
end

test("v3 plain words: a question typed in Settings gets its answer first", function()
	local w, c, st, Find = settings()
	for _, one in ipairs({ { "bug", "Bug report" }, { "report", "Bug report" }, { "it is broken", "Bug report" },
		{ "how do I pay", "Pay when you land" }, { "price", "Pay when you land" }, { "hat", "Christmas hat" }, { "sound", "Sounds" },
		{ "update", "Help: how Wuber finds drivers" } }) do
		eq(first(Find, one[1]), one[2], one[1])
	end
	local function finds(words, label) -- "helper" is the PC program, "clicker" the people who click
		for _, m in ipairs(Find.match(words)) do if m.label == label then return true end end
		return false
	end
	ok(finds("helper", "Help: how Wuber finds drivers"), "helper finds the page about the Helper")
	ok(not finds("clicker", "Help: how Wuber finds drivers"), "clicker does not: nobody who clicks is called a helper")
	for _, words in ipairs({ "font", "text size", "notifications" }) do ok(#Find.match(words) > 0, words .. " finds something") end
	for _, m in ipairs(Find.match("price")) do ok(m.label ~= "Your price", "a rider has no price of their own to change") end
	T.clean(w)
	w, c, st, Find = settings(true)
	for _, words in ipairs({ "change my price", "price", "lowest fare" }) do eq(first(Find, words), "Your price", "a driver: " .. words) end
	eq(first(Find, "how do I pay"), "Pay when you land", "a driver asks how to pay")
	T.clean(w)
end)

test("v3 plain words: words that start with what was typed come before words that only hold it", function()
	local w, _, _, Find = settings()
	local function row(label, y, desc) return { label = label, key = "riding", y = y, desc = desc or "", tip = "", find = "" } end
	local function order(words, rows)
		local out = {}
		for i, m in ipairs(Find.match(words, rows)) do out[i] = m.label end
		return table.concat(out, ", ")
	end
	eq(order("hat", { row("Show chat", 1), row("Other", 2, "a hat"), row("Christmas hat", 3), row("Hats", 4) }), "Christmas hat, Hats, Other, Show chat")
	eq(order("sound", { row("Alerts", 1, "sounds"), row("Sounds", 2) }), "Sounds, Alerts", "its name still wins")
	eq(order("\236\134\140\235\166\172", { row("A", 1, "\236\134\140\235\166\172"), row("\237\154\168\234\179\188\236\134\140\235\166\172", 2) }),
		"\237\154\168\234\179\188\236\134\140\235\166\172, A", "a language that writes its words together: the name wins as before")
	T.clean(w)
end)

test("v3 plain words: the answers in the search open what they name", function()
	local w, c, st, Find = settings(true)
	local box = st.find.box
	local function press(words, label)
		c.W.UI.OpenSettings()
		w:advance(1)
		c:type(box.edit, words, false)
		w:advance(0.5)
		for _, b in ipairs(st.find.items) do
			if H.visible(b) and b.m and b.m.label == label then
				c:clickOn(b)
				w:advance(1)
				return
			end
		end
		ok(false, "no row " .. label .. " for " .. words)
	end
	press("bug", "Bug report")
	ok(c.W.UI.Bug.Shown(), "the report is open")
	T.clean(w)
	w, c, st, Find = settings(true)
	box = st.find.box
	press("how do I pay", "Pay when you land")
	ok(#c:findText("How Wuber finds drivers") > 0, "Help is open")
	T.clean(w)
	w, c, st, Find = settings(true)
	box = st.find.box
	press("change my price", "Your price")
	ok(not c.W.UI.SettingsShown(), "Settings is closed")
	eq(c.W.UI.state.tab, "Drive", "the Drive tab, where the price is")
	T.clean(w)
end)

test("v3 plain words: a trip nobody rated says nothing about it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.db.rides = { { dest = "Ratchet", driver = "Mia Runner", price = 5000, at = r.env.time() }, { dest = "Gadgetzan", driver = "Mia Runner", price = 5000, at = r.env.time(), stars = 5 } }
	local d = W.Mod("UI.Rider.Trips").Data()
	ok(d.trips[1].tip():find("You gave 5 stars.", 1, true), "a rated one from before: " .. d.trips[1].tip())
	ok(not d.trips[2].tip():find("ated", 1, true), "an unrated one: " .. d.trips[2].tip())
	T.clean(w)
end)

test("v3 plain words: a zeppelin's price of nothing is said in the player's language", function()
	for _, code in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w = T.newWorld()
		local r = w:addClient("Miles", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = code })
		w:advance(5)
		eq(r.W.Locale.Code(), code, "the client's language")
		local d = r.W.Mod("UI.Rider.Booking").Data({ view = "compare", info = { flySecs = 300, flightCost = 0, fare = 5000, crossing = "zeppelin", timeSaved = 240, wait = 30, waitKnown = true } })
		ok(type(d.flyCost) == "string" and d.flyCost ~= "" and d.flyCost ~= "free", code .. ": " .. tostring(d.flyCost))
		T.clean(w)
	end
end)
