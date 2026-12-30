-- Version 3: "Tell me when a driver opens" can be switched off again wherever the player is in the Ride tab, with drivers listed or not, and on
-- the note that rings. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ON, OFF = "We'll tell you when one's online", "Turn alert off"

local function rider(w, simple)
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", simple = simple })
	r.W.db.coach, r.W.db.sizeAsked = true, true
	r.W.SetAdvanced(not simple)
	return r
end
local function open(w, name, spot)
	local d = T.driver(w, name, { spot = spot })
	w:advance(2)
	T.goOnline(d, { price = 5000, spot = spot })
	w:advance(8)
	return d
end
-- the words on the window that switch the alert off, or nil
local function switch(r)
	for _, words in ipairs({ OFF, ON }) do
		for _, fs in ipairs(r:findText(words, nil, true)) do if H.visible(fs) then return words end end
	end
end
local function off(w, r, place, where)
	eq(r.W.IsWatched(place), true, where .. ": control, it is on")
	local words = switch(r)
	ok(words, where .. ": something on the page switches it off")
	r:clickText(words)
	w:advance(0.5)
	eq(r.W.IsWatched(place), false, where .. ": one click, and it is off")
	ok(not switch(r), where .. ": and nothing says that it is on")
end
local function done(w)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end

for _, simple in ipairs({ true, false }) do
	local mode = simple and "simple view" or "Advanced"
	for _, any in ipairs({ true, false }) do
		local what = any and "any driver" or "one place"
		test("alert off, " .. mode .. ", " .. what .. ": on every page, with nobody driving and with drivers listed", function()
			local w = T.newWorld()
			local r = rider(w, simple)
			T.settle(w)
			local UI, place = r.W.UI, any and r.W.WATCH_ANY or "Ratchet"
			local function on() if not r.W.IsWatched(place) then r.W.ToggleWatch(place) end UI.Refresh(true) w:advance(1) end
			UI.Toggle(true)
			w:advance(2)
			on() off(w, r, place, "nobody drives")
			UI.HomeView("list") UI.Refresh(true)
			on() off(w, r, place, "the list, nobody drives")
			open(w, T.ANITA, "Ratchet")
			on() off(w, r, place, "the list, a driver")
			UI.SetSearch("Ratchet") w:advance(1)
			on() off(w, r, place, "searched for Ratchet, a driver")
			UI.SetSearch("") w:advance(1)
			open(w, T.BOB, "Undercity")
			on() off(w, r, place, "the list, two drivers")
			if simple then
				UI.HomeView("where") UI.Refresh(true) w:advance(1)
				on() off(w, r, place, "Where to?, drivers to two places")
				r:clickText("Ratchet") w:advance(1)
				on() off(w, r, place, "Where to?, Ratchet picked")
				ok(#r:findText("Summon me", nil, true) > 0, "control: the gold button asks for the summon")
			end
			done(w)
		end)
	end
end

test("alert off: the note that rings has the switch on it, and a click on it opens nothing", function()
	for _, any in ipairs({ true, false }) do
		local w = T.newWorld()
		local r = rider(w, true)
		T.settle(w)
		local place = any and r.W.WATCH_ANY or "Ratchet"
		r.W.ToggleWatch(place)
		w:advance(10)
		r.W.UI.Toggle(false)
		local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
		w:advance(2)
		T.goOnline(d, { price = 5000, spot = "Ratchet" })
		for _ = 1, 40 do
			w:advance(0.5)
			if #r:findText("A driver to Ratchet is online", nil, true) > 0 then break end
		end
		ok(#r:findText("A driver to Ratchet is online", nil, true) > 0, "it rings")
		w:advance(0.6)
		eq(r.W.UI.IsShown(), false, "control: the window is shut")
		r:clickText(OFF)
		w:advance(1)
		eq(r.W.IsWatched(place), false, "off")
		eq(r.W.UI.IsShown(), false, "no window came")
		done(w)
	end
end)

test("alert off: several alerts at once go with one click; none on, no switch", function()
	local w = T.newWorld()
	local r = rider(w, true)
	T.settle(w)
	open(w, T.ANITA, "Ratchet")
	r.W.UI.Toggle(true)
	w:advance(2)
	ok(not switch(r), "none is on: nothing to switch off")
	r.W.ToggleWatch(r.W.WATCH_ANY) r.W.ToggleWatch("Undercity") r.W.ToggleWatch("Ratchet")
	r.W.UI.Refresh(true)
	w:advance(1)
	r:clickText(OFF)
	w:advance(1)
	eq(r.W.AnyWatch(), false, "all of them")
	ok(not switch(r), "and the switch has gone")
	done(w)
end)
