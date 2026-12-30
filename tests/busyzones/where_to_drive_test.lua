-- "Where to drive now" (2.8, UI.Driver.Demand whereToDrive / drawWhere): a Warlock who is not open sees, where the busy-zone
-- hint stands on the Drive page, the one place most riders want where Wuber hears nobody summoning: how many riders, how
-- recent, "No driver heard there right now". Never from one rider, never with a driver heard open or busy there, never
-- while open, and nothing is sent. Riders are heard over the wire (W, R) and the page is read as drawn.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, R1, R2, R3, DRV = T.ANITA, "Dan Rider", "Eva Rider", "Fay Rider", "Zed Driver"
local NOBODY = "No driver heard there right now"

-- a set-up Warlock in Undercity, not open, the Drive page up (folded unless o.wide; o.simple: the Simple page)
local function idle(o)
	o = o or {}
	local w = T.newWorld()
	-- (the Simple page shows the console to a Warlock with a crew; else "Sell summons with Wuber")
	local crew = { { name = T.BEA, role = "helper", app = false }, { name = "Cal Brown", role = "helper", app = false } }
	local d = T.driver(w, ANITA, { spot = "Undercity", simple = o.simple,
		saved = { Wuber = { chars = { [ANITA:lower()] = { captain = "", wizard = true, crew = o.simple and crew or {} } } } } })
	for _, r in ipairs({ R1, R2, R3 }) do w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" }) end
	w:addBot(DRV, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)
	d.wide = o.wide
	d.W.db.coach = true
	d.W.Char().frontDoor = true
	if d.W.UI.WindowWide then d.W.UI.WindowWide(o.wide == true) end
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	ok(d.W.Drive.IsOpen() ~= true, "not open")
	return w, d
end
local function wish(w, who, place) w:inject(who, "W~1~" .. place .. "~6000~H~30", "CHANNEL") end
local function ask(w, d, who, place) w:inject(who, "R~1~" .. who:sub(1, 3):lower() .. "rid~" .. place .. "~5000", "WHISPER", d) end
local function beacon(w, dest, state)
	w:inject(DRV, table.concat({ "D", "1", dest, "1454", "500", "500", "5000", "Fast Rides", state, "3", "4", "", "2.6.5", "", "0", "1", "", "1" }, "~"), "CHANNEL")
end
local function page(w, d)
	w:advance(2)
	d.W.Driver.RefreshNow()
	return "\n" .. table.concat(d:visibleTexts(), "\n") .. "\n"
end
local function has(txt, s) return txt:find("\n" .. s .. "\n", 1, true) ~= nil end

for _, simple in ipairs({ true, false }) do
	test("where to drive now: one rider says nothing; two for the same place name it, with how many and how recent (" .. (simple and "Simple" or "Advanced") .. ")", function()
		local w, d = idle({ simple = simple })
		wish(w, R1, "Gadgetzan")
		ok(not has(page(w, d), NOBODY), "one rider is not enough")
		wish(w, R1, "Gadgetzan")
		ask(w, d, R1, "Gadgetzan")
		ok(not has(page(w, d), NOBODY), "the same rider three times is still one")
		w:advance(240)
		ask(w, d, R2, "Everlook")
		ok(not has(page(w, d), NOBODY), "two riders for two places: no place is named")
		w:advance(60)
		wish(w, R2, "Gadgetzan")
		w:advance(180)
		local txt = page(w, d)
		ok(has(txt, NOBODY), "two riders for one place: " .. txt)
		if simple then
			ok(has(txt, "2 riders want Gadgetzan") and has(txt, "newest 3 min ago"), "place, riders, how recent: " .. txt)
		else
			ok(has(txt, "2 riders want Gadgetzan"), "the bounty line names the place: " .. txt)
			ok(has(txt, "newest 3 min ago"), "under it only how recent, the place is not said twice: " .. txt)
		end
		T.clean(w)
	end)
end

test("where to drive now: asks count without a bounty; the tip says what Wuber knows; it goes when the asks are old", function()
	local w, d = idle()
	ask(w, d, R1, "Everlook")
	ask(w, d, R2, "Everlook")
	w:advance(1)
	local txt = page(w, d)
	ok(has(txt, "2 riders want Everlook") and has(txt, "newest just now"), txt)
	ok(not txt:find("asked for a summon in the last", 1, true), "in the busy-zone hint's place, never both")
	local v = d.W.Driver.ui.console
	d:clickOn(v.where.text)
	w:advance(1)
	ok(d.W.Drive.IsOpen() ~= true, "a click opens nothing")
	H.state[v.where].scripts.OnEnter(v.where)
	local tip = table.concat(d:visibleTexts(), "\n")
	ok(tip:find("Where to drive now", 1, true) and tip:find("riders may have left since", 1, true), "the tip: " .. tip)
	H.state[v.where].scripts.OnLeave(v.where)
	w:advance(660)
	ok(not has(page(w, d), NOBODY), "after 10 minutes the asks no longer count")
	T.clean(w)
end)

test("where to drive now: a driver heard open or busy there, or going open myself, takes it away", function()
	local w, d = idle({ simple = true })
	wish(w, R1, "Gadgetzan") wish(w, R2, "Gadgetzan")
	ok(has(page(w, d), NOBODY), "nobody there")
	beacon(w, "Gadgetzan", "busy")
	ok(not has(page(w, d), NOBODY), "a busy driver summons there")
	beacon(w, "Gadgetzan", "open")
	ok(not has(page(w, d), NOBODY), "an open driver")
	w:inject(DRV, "X~1", "CHANNEL")
	ok(has(page(w, d), NOBODY), "the driver left")
	local sent = #w.addonLog
	page(w, d)
	for i = sent + 1, #w.addonLog do
		ok(not tostring(w.addonLog[i].text or w.addonLog[i].msg or ""):find("Gadgetzan", 1, true), "nothing is sent about it")
	end
	d.W.Drive.IsOpen = function() return true end -- stub: what the real one returns once open; opening for real needs a crew in the group
	ok(not has(page(w, d), NOBODY), "open: the page is about my riders")
	T.clean(w)
end)

test("where to drive now: unfolded, a place the Wanted nearby card has is not said twice; an asked one is", function()
	local w, d = idle({ wide = true })
	wish(w, R1, "Gadgetzan") wish(w, R2, "Gadgetzan")
	local txt = page(w, d)
	if not d.W.Driver.Wide("console") then T.clean(w) error("the console did not unfold") end
	ok(has(txt, "Places right now"), "the card: " .. txt)
	ok(not has(txt, NOBODY), "not twice")
	wish(w, R1, "Ratchet") w:advance(30) wish(w, R2, "Ratchet")
	d.W.bounties = {}
	ask(w, d, R1, "Everlook") ask(w, d, R2, "Everlook")
	txt = page(w, d)
	ok(txt:find("2 riders want Everlook\nnewest ", 1, true) and has(txt, NOBODY), "asks only: the line: " .. txt)
	T.clean(w)
end)
