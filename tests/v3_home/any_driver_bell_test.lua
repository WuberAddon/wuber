-- Version 3: "Tell me when a driver opens" while nobody drives means any driver, not one to a town the page picked; and once pressed the button
-- says that it is on. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local OFF, ON = "Tell me when a driver opens", "We'll tell you when one's online"
-- (a rider in Orgrimmar and what the bell says to them: got[i] = the place, notes[i] = the words)
local function rider(w, o)
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	r.W.db.coach, r.W.db.sizeAsked = true, true
	local got, notes = {}, {}
	r.W.Listen("WATCH_HIT", function(d, n, list)
		got[#got + 1] = r.W.WatchKey(d.dest)
		eq(n, #list, "as many as in the list")
		for _, one in ipairs(list) do eq(r.W.WatchKey(one.dest), got[#got], "all of them to the place that is named") end
	end)
	local toast = r.W.UI.Toast
	r.W.UI.Toast = function(text, kind, ...)
		if kind == "watch" or kind == "info" then notes[#notes + 1] = text end
		return toast(text, kind, ...)
	end
	if o and o.simple then r.W.SetAdvanced(false) end
	return r, got, notes
end
local function online(w, d, price, spot)
	T.goOnline(d, { price = price or 5000, spot = spot })
	w:advance(6)
end
local function gone(w, d, wait)
	d.W.Driver.SetOnline(false)
	w:advance(wait or 1)
end
local function done(w)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end

test("any driver bell: rings for the first driver to any place, once, and again only after 15 minutes without one", function()
	local w = T.newWorld()
	local r, got = rider(w)
	local a, b = T.driver(w, T.ANITA, { spot = "Ratchet" }), T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	eq(r.W.IsWatched(r.W.WATCH_ANY), false, "control: off")
	eq(r.W.ToggleWatch(r.W.WATCH_ANY), true)
	eq(r.W.IsWatched(r.W.WATCH_ANY), true)
	eq(r.W.AnyWatch(), true, "drivers who closed are asked again as for any bell")
	eq(r.W.IsWatched("Ratchet"), false, "no place is watched by it")
	online(w, a, 5000, "Ratchet")
	eq(table.concat(got, " "), r.W.WatchKey("Ratchet"), "the first one")
	online(w, b, 4000, "Undercity")
	eq(#got, 1, "somebody is open: not again")
	gone(w, a) gone(w, b, 400)
	online(w, b, 4000, "Undercity")
	eq(#got, 1, "nor after a few minutes")
	gone(w, b, 1400)
	online(w, a, 5000, "Ratchet")
	eq(#got, 2, "after a quarter of an hour with nobody: again")
	done(w)
end)

test("any driver bell: only for a driver the rider can ride with", function()
	local w = T.newWorld()
	local r, got = rider(w)
	local here, dear, good = T.driver(w, T.ANITA, { spot = "Orgrimmar" }), T.driver(w, T.BOB, { spot = "Ratchet" }), T.driver(w, "Cal Dora", { spot = "Undercity" })
	T.settle(w)
	r.W.ToggleWatch(r.W.WATCH_ANY)
	online(w, here, 5000, "Orgrimmar")
	eq(#got, 0, "to where they stand: no")
	online(w, dear, 110000, "Ratchet")
	eq(#got, 0, "over 10 gold: no")
	eq(r.W.WatchFits({ dest = "Stormwind" }, r.W.WATCH_ANY), false, "to the other faction's town: no")
	online(w, good, 5000, "Undercity")
	eq(table.concat(got, " "), r.W.WatchKey("Undercity"), "the first who can take them, though two are open")
	done(w)
end)

test("any driver bell: with a watched place beside it one note comes, not two; two drivers at once are one note too", function()
	local w = T.newWorld()
	local r, got = rider(w)
	local a, b = T.driver(w, T.ANITA, { spot = "Ratchet" }), T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	r.W.ToggleWatch(r.W.WATCH_ANY)
	r.W.ToggleWatch("Ratchet")
	T.goOnline(a, { price = 5000, spot = "Ratchet" }) T.goOnline(b, { price = 4000, spot = "Undercity" })
	w:advance(25)
	eq(#got, 1, table.concat(got, " "))
	done(w)
	w = T.newWorld()
	r, got = rider(w)
	a, b = T.driver(w, T.ANITA, { spot = "Ratchet" }), T.driver(w, T.BOB, { spot = "Undercity" })
	T.settle(w)
	r.W.ToggleWatch(r.W.WATCH_ANY)
	T.goOnline(a, { price = 5000, spot = "Ratchet" }) T.goOnline(b, { price = 4000, spot = "Undercity" })
	w:advance(25)
	eq(#got, 1, table.concat(got, " "))
	done(w)
end)

test("any driver bell: it ends when the player switches it off, had a ride, or a day has gone by", function()
	local w = T.newWorld()
	local r, got = rider(w)
	local a = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local ANY = r.W.WATCH_ANY
	r.W.ToggleWatch(ANY)
	eq(r.W.ToggleWatch(ANY), false, "off by a second press")
	online(w, a, 5000, "Ratchet")
	eq(#got, 0, "and silent")
	r.W.ToggleWatch(ANY)
	r.W.Fire("RIDE", { state = "arrived", dest = "Undercity" })
	eq(r.W.IsWatched(ANY), false, "after a ride")
	r.W.ToggleWatch(ANY)
	r.W.db.watchAt[ANY] = r.W.db.watchAt[ANY] - 86400
	eq(r.W.IsWatched(ANY), false, "after a day")
	eq(r.W.WatchEnded(ANY), true)
	done(w)
end)

for _, simple in ipairs({ true, false }) do
	test("any driver bell: nobody drives, the big button in " .. (simple and "Simple" or "Advanced") .. " mode: pressed, it shows that it is on, and any driver is told of", function()
		local w = T.newWorld()
		local r, got, notes = rider(w, { simple = simple })
		local a = T.driver(w, T.ANITA, { spot = "Ratchet" })
		T.settle(w)
		local UI = r.W.UI
		UI.Toggle(true)
		w:advance(3)
		local s = UI.state.screens.home
		eq(s.where ~= nil and s.where:IsVisible() and true or false, simple, "control: which page it is")
		local big = simple and s.where.go or s.main
		local function words() return (simple and big.title or big.label):GetText() end
		eq(words(), OFF)
		eq(big.style, "primary")
		r:clickOn(big)
		w:advance(0.5)
		eq(words(), ON, "it says so")
		eq(big.style, "violet", "in the colour of a thing that is on")
		eq(notes[#notes], ON, "and a note names no place")
		eq(r.W.IsWatched(r.W.WATCH_ANY), true)
		for k in pairs(r.W.db.watch) do eq(k, r.W.WATCH_ANY, "no town was picked for the player") end
		r:clickOn(big)
		w:advance(0.5)
		eq(words(), OFF, "a second press: off, and it says so")
		eq(notes[#notes], OFF .. " · off")
		r:clickOn(big)
		w:advance(0.5)
		UI.Toggle(false)
		online(w, a, 10000, "Ratchet")
		w:advance(3)
		eq(#got, 1, "a driver to a place nobody asked for")
		ok(H.visible(r:findText("A driver to Ratchet is online", false, true)[1]), "the note is on the screen, the window is shut")
		done(w)
	end)
end

test("any driver bell: a place the player searched keeps a bell of its own", function()
	local w = T.newWorld()
	local r = rider(w)
	T.settle(w)
	r.W.UI.Toggle(true)
	-- (3.0.0: where a price can be offered, asking tells the player too, and there is no second button. The town they stand in has the bell)
	r.W.UI.SetSearch("Undercity")
	w:advance(2)
	local d = r.W.UI.state.screens.home.data
	ok(d.ask and not d.bell and not d.main, "the amounts alone")
	r.W.UI.SetSearch("Orgrimmar")
	w:advance(2)
	d = r.W.UI.state.screens.home.data
	eq(d.main.arg, "Orgrimmar")
	r.W.UI.SetSearch("")
	w:advance(2)
	eq(r.W.UI.state.screens.home.data.main.arg, r.W.WATCH_ANY, "nothing searched: any driver")
	done(w)
end)

-- The key it is saved under is no place: a list an older Wuber saved works as it did, and nothing a player reads ever says the key.
test("any driver bell: with the bells an older Wuber saved, and saved itself; no words name the key as a place", function()
	for _, simple in ipairs({ true, false }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", saved = { Wuber = { coach = true, sizeAsked = true, advanced = not simple,
			watch = { ratchet = true, ["booty bay"] = true }, watchAt = { ["booty bay"] = 1 } } } })
		local W, notes, looked = r.W, {}, 0
		local toast = W.UI.Toast
		W.UI.Toast = function(text, ...) notes[#notes + 1] = tostring(text) return toast(text, ...) end
		local ANY = W.WATCH_ANY
		local function look(where)
			W.UI.Refresh(true)
			w:advance(1)
			for _, fs in ipairs(r:findText("", false, true)) do
				looked = looked + 1
				ok(not tostring(fs:GetText()):find(ANY, 1, true), where .. " says the key: " .. tostring(fs:GetText()))
			end
		end
		T.settle(w)
		eq(W.IsWatched("Ratchet"), true, "a bell of the older Wuber is still on")
		eq(W.IsWatched("Booty Bay"), false, "one that is older than a day has ended")
		eq(W.IsWatched(ANY), false, "and none of them is the bell for any driver")
		eq(W.PlaceKey(ANY), "", "no place's name can become the key")
		eq(W.CleanDest(ANY), "", "nor can a driver say it as their place")
		W.ToggleWatch(ANY)
		W.UI.Toggle(true)
		w:advance(3)
		look("nobody online")
		W.UI.HomeView("list") look("the list")
		W.UI.Show("trips") look("Trips")
		W.UI.OpenSettings("riding") look("Settings")
		W.UI.Show("home")
		T.goOnline(T.driver(w, T.ANITA, { spot = "Undercity" }), { price = 5000, spot = "Undercity" })
		w:advance(8)
		look("a driver")
		-- the list as it is saved now, at the next login
		local kept, at = {}, {}
		for k, v in pairs(W.db.watch) do kept[k], at[k] = v, W.db.watchAt[k] end
		eq(kept.ratchet, true)
		eq(kept[ANY], true)
		for _, note in ipairs(notes) do ok(not note:find(ANY, 1, true), "a note says the key: " .. note) end
		ok(#notes > 0 and looked > 50, "control: there was something to read")
		done(w)
		w = T.newWorld()
		r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", saved = { Wuber = { coach = true, sizeAsked = true, advanced = not simple, watch = kept, watchAt = at } } })
		T.settle(w)
		eq(r.W.IsWatched(ANY), true, "on again after the login")
		r.W.UI.Toggle(true)
		w:advance(3)
		eq(#r:findText(ON, false, true) > 0, true, "and the button says so")
		done(w)
	end
end)
