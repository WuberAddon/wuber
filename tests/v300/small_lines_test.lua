-- 3.0.0: small mends in several files, one test each: the SUPERNOVA clock in a pause, a stop whose place is missing for a moment, the
-- crew offer's card, the search for a place nobody serves, the line for the guild, and the thank-you line of who chose English.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

test("v300 small lines: the SUPERNOVA clock stands still while the driver is paused, by hand or by itself, and the glow stays", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.SetPrice(10000)
	T.goOnline(d)
	w:advance(1)
	local at = 1800000000
	d.env.time = function() return at end
	local DR, G = d.W.Drive, d.W.GLOW
	d.W.Char().glow = { bars = G.MAX, road = 0, seen = at, top = d.W.GlowTier(G.MAX), novas = 0, nova = G.NOVA_SECS }
	d.W.Mod("Drive.Glow").reset()
	DR.GlowTick()
	local function run(secs) for _ = 1, secs / 50 do at = at + 50 DR.GlowTick() end end
	local function left() return d.W.Char().glow.nova end
	run(100)
	local n = left()
	ok(n < G.NOVA_SECS, "control: it runs down on the road")
	local paused, auto = DR.IsPaused, DR.AutoPauseReason
	DR.IsPaused = function() return true end
	run(600)
	eq(left(), n, "paused by hand")
	DR.IsPaused = paused
	DR.AutoPauseReason = function() return "crew" end
	run(600)
	eq(left(), n, "paused by itself")
	DR.AutoPauseReason = auto
	eq(d.W.Char().glow.bars, G.MAX, "the glow is what it was")
	run(200)
	ok(left() < n and left() >= n - 200, "and it goes on from there")
	T.clean(w)
end)

test("v300 small lines: a stop whose place is missing for a moment does not switch the reader off (Polestar, RestedXP, TomTom)", function()
	local secret = 7.25 -- (a number the game hides)
	for _, case in ipairs({ "polestar", "rxp", "tomtom" }) do
		for _, bad in ipairs({ "none", "hidden" }) do
			local w = T.newWorld()
			local x, send = 0.5, nil
			local stop = setmetatable({}, { __index = function(_, k)
				if k == "map" or k == "zone" or k == 1 then return 1446 end
				if k == "x" or k == 2 then return x end
				if k == "y" or k == 3 then return 0.285 end
			end })
			local names = { polestar = "Polestar", rxp = "RXPGuides", tomtom = "TomTom" }
			local r = T.rider(w, nil, { prepare = function(env)
				local was, hides = env.C_AddOns.IsAddOnLoaded, env.issecretvalue
				env.issecretvalue = function(v) return v == secret or hides ~= nil and hides(v) end
				local function loaded(name) if name == names[case] then return true, true end return was(name) end
				env.C_AddOns.IsAddOnLoaded, env.IsAddOnLoaded = loaded, loaded
				if case == "polestar" then
					env.Polestar = { API = { version = 1 }, On = function() end, Nav = { API = { version = 1, minor = 1, Target = function() return stop end } } }
				elseif case == "tomtom" then
					env.TomTom = { IsCrazyArrowEmpty = function() return false end, CrazyArrowIsHijacked = function() return false end,
						IsValidWaypoint = function() return true end, SetCrazyArrow = function() end, RegisterCallback = function(_, _, fn) send = fn end }
				else
					local el = setmetatable({ arrow = true, step = { active = true, elements = { { tag = "goto" } } } }, { __index = function(_, k)
						if k == "zone" then return 1446 elseif k == "y" then return 28.5 elseif k == "x" then return x and x ~= secret and x * 100 or x end
					end })
					env.RXPG_ARROW = { IsShown = function() return true end, element = el }
				end
			end })
			T.settle(w)
			r.env.C_Map.GetBestMapForUnit = function() return 1413 end
			r.env.C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
			r.W.TravelSaved = function() return 600 end
			r.W.Heading.OnChange(function() end)
			if send then send("ArrowTargetChanged", stop) end
			local function found() w:advance(12) for _, t in ipairs(r.W.Heading.Targets(true)) do return t end end
			ok(found(), case .. ": control: a stop")
			x = bad == "hidden" and secret or nil
			eq(found(), nil, case .. ", " .. bad .. ": no stop now")
			x = 0.5
			ok(found(), case .. ", " .. bad .. ": and there again")
			T.clean(w)
		end
	end
end)

test("v300 small lines: a crew offer's card that nobody answers makes room for the next Warlock's question at once", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local DR = c.W.Drive
	c.W.UI.CrewOffer("Anita Lift", "Stormwind")
	w:advance(2)
	local f = c.env.WuberCrewOffer
	ok(f and f:IsShown(), "control: the card")
	DR.pendingOffers["bob stone"] = { name = "Bob Stone", service = "Bob's", at = c.env.GetTime() }
	local drawn, was = 0, c.W.Driver.Refresh
	c.W.Driver.Refresh = function(...) if f.from == nil then drawn = drawn + 1 end return was(...) end
	for _ = 1, 70 do
		w:advance(1)
		if f.from == nil then break end
	end
	eq(f.from, nil, "control: a minute, and it goes")
	ok(drawn > 0, "the page is drawn anew in the same moment")
	T.clean(w)
end)

test("v300 small lines: a chip's width is measured where the game gives none, not counted in bytes", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(5)
	local Th = d.W.Theme
	Th.TextWidth, Th.FitWidth = function() return 0 end, function() return 0 end
	d.W.Driver.ReplyChipState = function() return "on" end
	local asked, was = {}, Th.MeasureText
	Th.MeasureText = function(text, ...) asked[#asked + 1] = text return was(text, ...) end
	d.W.Driver.ReplyChip(d.env.UIParent)
	eq(asked[1], "Whisper back: on")
	T.clean(w)
end)

test("v300 small lines: where the crew offer's three buttons are too wide, No thanks gives way to the two others", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local Th, wide = c.W.Theme, { ["No thanks"] = 60, Yes = 90 }
	local was = Th.FitWidth
	Th.FitWidth = function(fs, text, ...) return wide[text] or text == c.W.L["Hide them"] and 130 or was(fs, text, ...) end
	c.W.UI.CrewOffer("Anita Lift", "Stormwind")
	w:advance(1)
	local f = c.env.WuberCrewOffer
	eq(f.no:GetWidth(), 92, "as wide as its words need")
	wide["No thanks"], wide.Yes = 20, 150
	c.W.UI.CrewOffer("Bob Stone", "Stormwind")
	w:advance(1)
	eq(f.no:GetWidth(), 76, "never narrower than this")
	T.clean(w)
end)

test("v300 small lines: a search for a place nobody serves draws the page once, with its button, not for ever", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:advance(15)
	r.W.AlreadyAt = function() return nil end
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.HomeView("list")
	r.W.UI.SetSearch("Ratchet", true)
	w:advance(3)
	local n, was = 0, r.W.UI.Refresh
	r.W.UI.Refresh = function(...) n = n + 1 return was(...) end
	w:advance(4)
	ok(n <= 4, "drawn " .. n .. " times in four seconds")
	T.clean(w)
end)

test("v300 small lines: the line for the guild counts as used only when the chat box took it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	w:setGuild(T.TESTCHAR, "Night Shift")
	local Mod, view = r.W.Mod("UI.Rider.Done"), { view = "done" }
	r.W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 0, state = "done", at = r.env.GetTime(),
		gifted = true, saved = 840, payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
	r.W.db.giftSaved = { id = "r9", saved = 30000 }
	ok(Mod.Data(view).tell, "control: the button")
	local box = r.W.Drive.ChatBox
	r.W.Drive.ChatBox = function() return false end
	r.W.UI.Act(Mod, "tell")
	ok(Mod.Data(view).tell, "no chat box came: it is still there")
	r.W.Drive.ChatBox = box
	eq(r.W.UI.Act(Mod, "tell"), true)
	eq(Mod.Data(view).tell, nil, "once a ride")
	T.clean(w)
end)

test("v300 small lines: who chose English on a German client gets the first thank-you line in English", function()
	for _, english in ipairs({ true, false }) do
		local w = T.newWorld()
		local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, saved = { Wuber = { showEnglish = english or nil } },
			prepare = function(env) env.GetLocale = function() return "deDE" end end })
		T.settle(w)
		eq(c.W.Locale.Code(), english and "enUS" or "deDE")
		eq(c.W.db.thankText == "Thank you, {driver}! o/", english, tostring(c.W.db.thankText))
		T.clean(w)
	end
end)
