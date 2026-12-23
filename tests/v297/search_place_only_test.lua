-- (2.9.8) A place searched lists the drivers who go there and nobody else: "tb" once listed a driver to Gadgetzan whose own
-- name holds those letters, under the title "Drivers to Thunder Bluff".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(list)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.drivers = r.W.drivers or {}
	for i, d in ipairs(list) do
		local key = d[1]:lower()
		r.W.drivers[key] = { name = d[1], key = key, dest = d[2], price = 10000 + i, state = "open", team = 3, service = d[3], heard = r.env.GetTime(),
			queue = 0, ver = "2.3.0" }
	end
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	r.W.UI.Toggle(true) w:advance(3)
	r.W.UI.Show("home") w:advance(1.5)
	local function typed(text)
		local s = r.W.UI.state.screens.home
		s.search.edit:SetText(text)
		s.search.edit:GetScript("OnEnterPressed")(s.search.edit)
		w:advance(1)
		return T.list(r:visibleTexts()), s.header:GetText()
	end
	return w, typed
end
local function has(seen, text) return seen:find(text, 1, true) ~= nil end

test("v297 search: a place's short name lists only the drivers who go there", function()
	local w, typed = world({ { "Zed Pilot", "Thunder Bluff", "Bluff Cab" }, { "Hotbread Baker", "Gadgetzan", "Gadgetzan Taxi" }, { "Mia Runner", "Undercity", "Outback Rides" } })
	for _, text in ipairs({ "tb", "TB", "Thunder Bluff", "thunder" }) do
		local seen, title = typed(text)
		eq(title, "Drivers to Thunder Bluff", text .. ": the title")
		ok(has(seen, "Bluff Cab"), text .. ": the driver who goes there is listed: " .. seen:sub(1, 400))
		ok(not has(seen, "Gadgetzan Taxi"), text .. ": a driver to Gadgetzan is not: " .. seen:sub(1, 400))
		ok(not has(seen, "Outback Rides"), text .. ": nor one whose service holds the letters")
	end
	T.clean(w)
end)

test("v297 search: a driver named after a place is not listed as going there", function()
	local w, typed = world({ { "Zed Pilot", "Gadgetzan", "Zed's Rides" }, { "Mia Runner", "Undercity", "Gadgetzan Taxi" } })
	local seen, title = typed("Gadgetzan")
	eq(title, "Drivers to Gadgetzan", "the title")
	ok(has(seen, "Zed's Rides") and not has(seen, "Gadgetzan Taxi"), "only the driver who goes there: " .. seen:sub(1, 400))
	-- text that may be the driver's name or the place: both, and the title does not say that all go there
	seen, title = typed("Gadget")
	ok(has(seen, "Zed's Rides") and has(seen, "Gadgetzan Taxi"), "both are listed: " .. seen:sub(1, 400))
	eq(title, "Matching drivers", "the title of a list with other places in it")
	T.clean(w)
end)

test("v297 search: with nobody going there, letters inside a name list nobody", function()
	local w, typed = world({ { "Hotbread Baker", "Gadgetzan", "Gadgetzan Taxi" } })
	local seen = typed("tb")
	ok(not has(seen, "Gadgetzan Taxi"), "no driver to Gadgetzan under Thunder Bluff: " .. seen:sub(1, 400))
	T.clean(w)
end)

test("v297 search: a whole place name nobody goes to lists nobody, not even a driver named after it", function()
	local w, typed = world({ { "Mia Runner", "Undercity", "Ratchet Taxi" } })
	local seen, title = typed("Ratchet")
	ok(not has(seen, "Ratchet Taxi"), "the driver to Undercity is not listed: " .. seen:sub(1, 400))
	ok(title ~= "Matching drivers", "no list of matching drivers: " .. tostring(title))
	seen = typed("Ratchet Taxi")
	ok(has(seen, "Ratchet Taxi"), "their own name still finds them: " .. seen:sub(1, 400))
	T.clean(w)
end)
