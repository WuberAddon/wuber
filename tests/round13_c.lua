-- Round 13 (a reviewer's in-game screenshot findings, ITEMS13), agent C (rider and map): I8, I12, I14,
-- I15, I16, I21, I22, I23, I25. Test names start "r13 c:". Loaded by run.lua with the module tests'
-- helpers (as round12_c.lua).
--   I8   no "ritual" in anything a player can see (every string literal in Wuber, the TOC, the
--        rider's ride screens); the spell's own name still reaches the game.
--   I12  Trips: one ride count on the whole page; a milestone whose rule holds shows earned.
--   I14  Confirm by zeppelin or boat: compared against that (free), never "Fly ... 23s".
--   I15  Earnings: the bars, the summary and the heatmap come from one log and agree (Wuber code;
--        the tour's numbers are the lab's).
--   I16  Found: the route and the level chip on a dark bar above the portal; "Orgrimmar" whole.
--   I21  World map: every listed driver has a pin (above the bounty coins); the legend names
--        zeppelins; a band over the art's own lettering.
--   I22  Home chips: every place a driver goes, most drivers first.
--   I23  Bounty: the live price lit; Take down a quiet button.
--   I25  Trips: "TIME SAVED" is a label, not a pill; the milestone glows stay in their cells.

local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA = "Mia Runner"
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end
local function R(f) return H.rect(f) end
local function inside(a, b, slack)
	slack = slack or 0.5
	return a.l >= b.l - slack and a.l + a.w <= b.l + b.w + slack and a.b >= b.b - slack and a.b + a.h <= b.b + b.h + slack
end
local function apart(a, b)
	return a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5
end

local function driverEntry(r, name, dest, state, extra)
	local key = name:lower()
	local e = { name = name, key = key, dest = dest, price = 5000, state = state or "open", team = 3,
		service = name:match("^(%S+)") .. "'s Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	for k, v in pairs(extra or {}) do e[k] = v end
	r.W.drivers[key] = e
	return e
end

-- a rider in Orgrimmar with Mia open to Undercity; folded unless wide
local function riderWorld(wide)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, wide and { screenW = 2560, screenH = 1440 } or { screenW = 1365, screenH = 768 })
	if wide then r.wide = true end
	w:advance(15)
	r.W.drivers = r.W.drivers or {}
	driverEntry(r, MIA, "Undercity")
	if wide then r.W.db.coach = true else r.W.db.fold = { v = 1, pages = {}, narrow = true } end
	return w, r
end

local function withRide(w, r, state, extra)
	local ride = { id = "r13", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = MIA, payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
end

local function show(w, r, screen, key)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Show(screen, key)
	w:advance(1.5)
	return r.W.UI.state.screens[screen]
end

---------------------------------------------------------------------------
-- I8. No "ritual" a player can see
---------------------------------------------------------------------------

-- Lua string literals with their line numbers (comments skipped; short and long strings)
local function literals(src)
	local out, i, n, line = {}, 1, #src, 1
	local function count(a, b)
		local _, k = src:sub(a, b):gsub("\n", "")
		line = line + k
	end
	while i <= n do
		local ch = src:sub(i, i)
		if ch == "\n" then
			line = line + 1
			i = i + 1
		elseif ch == "-" and src:sub(i, i + 1) == "--" then
			local long = src:match("^%-%-%[(=*)%[", i)
			local e
			if long then
				_, e = src:find("%]" .. long .. "%]", i + 4 + #long)
			else
				e = (src:find("\n", i, true) or (n + 1)) - 1
			end
			e = e or n
			count(i, e)
			i = e + 1
		elseif ch == '"' or ch == "'" then
			local j, buf = i + 1, {}
			while j <= n do
				local c2 = src:sub(j, j)
				if c2 == "\\" then
					buf[#buf + 1] = src:sub(j, j + 1)
					j = j + 2
				elseif c2 == ch or c2 == "\n" then
					break
				else
					buf[#buf + 1] = c2
					j = j + 1
				end
			end
			out[#out + 1] = { s = table.concat(buf), line = line }
			i = j + 1
		elseif ch == "[" and src:match("^%[=*%[", i) then
			local eq0 = src:match("^%[(=*)%[", i)
			local s0 = i + 2 + #eq0
			local _, e = src:find("%]" .. eq0 .. "%]", s0)
			e = e or n
			out[#out + 1] = { s = src:sub(s0, e - 2 - #eq0), line = line }
			count(i, e)
			i = e + 1
		else
			i = i + 1
		end
	end
	return out
end

-- The only literals with "ritual" in them: the spell's English name handed to the game, the
-- internal names (events, the saved option, the old addon's saved data and globals, its name
-- matched so it is never shown). Each one only on a line that does that (file, literal, line pattern).
local ALLOWED = {
	{ "Drive/Core.lua", "Ritual of Summoning", "^DR%.RITUAL_NAME = " },
	{ "Drive/Cast.lua", "Ritual of Summoning", "^return \"Ritual of Summoning\"$" },
	{ "Drive/Cast.lua", "Ritual", "call%(\"Ritual\"%)" },
	{ "Drive/Commands.lua", "Ritual", "call%(\"Ritual\"%)" },
	{ "Drive/Commands.lua", "ritual", "^setOpt%(\"ritual\"" },
	{ "Drive/Core.lua", "ritual", "\"tellBlocked\", \"ritual\", \"helpSeen\"" },
	{ "Drive/Service.lua", "ritual", "^if key == \"ritual\" then" },
	{ "UI/Settings/Pages.lua", "drive.ritual", "^%[\"drive%.ritual\"%] = function%(%) return" },
	{ "UI/Settings/Pages.lua", "drive.ritual", "= field%(\"drive%.ritual\", W%.L%[" },
	{ "*", "RITUAL", "^W%.Fire%(\"RITUAL\"" },
	{ "*", "RITUAL", "^W%.Listen%(\"RITUAL\"" },
	{ "*", "DRIVE_RITUAL", "W%.Fire%(\"DRIVE_RITUAL\"" },
	{ "*", "DRIVE_RITUAL", "^W%.Listen%(\"DRIVE_RITUAL\"" },
	{ "*", "RitualRides", "rawget%(_G, \"RitualRides\"%)" },
	{ "*", "RitualRides", "DisableAddOn, \"RitualRides\"%)" },
	{ "*", "RitualRidesDB", "rawget%(_G, \"RitualRidesDB\"%)" },
	{ "*", "RitualRides_Team", "rawget%(_G, \"RitualRides_Team\"%)" },
	{ "*", "ritual%s*rides", ":find%(\"ritual%%s%*rides\"%)" },
}

local function allowed(file, lit, srcLine)
	local code = srcLine:gsub("^%s+", ""):gsub("%s+$", "")
	for _, a in ipairs(ALLOWED) do
		if (a[1] == "*" or a[1] == file) and a[2] == lit and code:find(a[3]) then return true end
	end
	return false
end

-- (3.0.0) a side's time and its price are two labels now: read together, "9 min · costing 23s"
local function said(time, cost) return cost:IsShown() and time.wuberText .. " · " .. cost.wuberText or time.wuberText end

test("r13 c: I8 - no string a player can see says ritual (every literal in Wuber's files and the TOC)", function()
	local root = T.dir .. "/../Wuber/"
	local toc = assert(T.readFile(root .. "Wuber.toc"), "the TOC")
	for l in toc:gmatch("[^\r\n]+") do
		if not l:match("^##%s*SavedVariables") then ok(not l:lower():find("ritual", 1, true), "the TOC: " .. l) end
	end
	local bad, files = {}, 0
	for l in toc:gmatch("[^\r\n]+") do
		local f = l:match("^%s*([^#%s][^\r\n]-%.lua)%s*$")
		if f then
			f = f:gsub("\\", "/")
			local src = T.readFile(root .. f)
			ok(src, "read " .. f)
			files = files + 1
			ok(not f:lower():find("ritual", 1, true), "a file named ritual: " .. f)
			local lines = {}
			for ln in (src .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = ln end
			for _, lit in ipairs(literals(src)) do
				if lit.s:lower():find("ritual", 1, true) and not allowed(f, lit.s, lines[lit.line] or "") then
					bad[#bad + 1] = f .. ":" .. lit.line .. ": \"" .. lit.s .. "\""
				end
			end
		end
	end
	ok(files > 80, "files read: " .. files)
	eq(#bad, 0, "visible ritual:\n" .. table.concat(bad, "\n"))
end)

test("r13 c: I8 - the rider's ride screens never say ritual; the summoning step says 'Your summon is under way'", function()
	local w, r = riderWorld()
	local s
	for _, st in ipairs({ "accepted", "invited", "ingroup", "summoning", "portal", "arrived", "paying" }) do
		withRide(w, r, st, st == "portal" and { portalUp = true } or nil)
		s = s or show(w, r, "found")
		r.W.UI.Refresh(true)
		w:advance(1)
		for _, t in ipairs(r:visibleTexts()) do
			ok(not tostring(t):lower():find("ritual", 1, true), st .. ": " .. tostring(t))
		end
		if st == "summoning" then
			eq((s.title.wuberText:gsub("\n", " ")), "Your summon is under way", "the summoning title")
			ok(has(r, "^Summon on its way$"), "the button adds to it, not the same words: " .. texts(r))
		end
		if st == "ingroup" then
			ok(has(r, "Stay put", true) and has(r, "Click Accept when the summon comes.", true), "the stay-put line (word rule): " .. texts(r))
		end
	end
	clean(w)
end)

test("r13 c: I8 - the spell's own name still reaches the game (the button's /cast and the spell lookup)", function()
	local w = newWorld()
	local d = T.driver(w, T.ANITA)
	w:advance(15)
	local DR = d.W.Drive
	eq(DR.RITUAL_NAME, "Ritual of Summoning", "the English name handed to the game")
	local spell = DR.Ritual()
	eq(spell, "Ritual of Summoning", "the lookup /cast uses")
	ok(DR.COMMANDS.spell and DR.COMMANDS.spell == DR.COMMANDS.ritual, "/wuber drive spell (the help's word) and ritual (the old one) are one command")
	-- the reasons a crew member can't summon read "summoning spell" / "summon on cooldown"
	local _, why = DR.CanCast("nobody here")
	ok(not tostring(why):lower():find("ritual", 1, true), "why: " .. tostring(why))
	clean(w)
end)

---------------------------------------------------------------------------
-- I14. Confirm by zeppelin
---------------------------------------------------------------------------

test("r13 c: I14 - Orgrimmar to Undercity by zeppelin: Confirm compares against the zeppelin (free), not a 23s flight", function()
	local w, r = riderWorld()
	r.W.TravelSaved = function() return 300, "by zeppelin" end
	r.W.FlightCost = function() return 2300, 1 end -- (the photo tour's flight price: no route has one)
	local s = show(w, r, "confirm", "mia runner")
	local dial = s.dial
	ok(H.visible(dial), "the dial: " .. texts(r))
	eq(dial.flyHead.wuberText, "Zeppelin", "the left side is the zeppelin")
	eq(said(dial.flyText, dial.flyCost), "about 5 min · free", "its time, and free")
	ok(not said(dial.summonText, dial.sumCost):find("net", 1, true), "no net against a free trip: " .. said(dial.summonText, dial.sumCost))
	ok(not dial.verdict.wuberText:find("Flying", 1, true), "the verdict: " .. dial.verdict.wuberText)
	ok(not has(r, "vs flying", true), "nothing says vs flying: " .. texts(r))
	ok(not has(r, "^Fly$"), "no Fly head: " .. texts(r))
	-- flights to the port and then the zeppelin (a priced route with the crossing on it)
	r.W.FlightCost = function() return 2300, 1, "table", "boat" end
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(dial.flyHead.wuberText, "Fly + zeppelin", "flights and the zeppelin")
	ok(said(dial.flyText, dial.flyCost):find("23", 1, true), "the flights' price: " .. said(dial.flyText, dial.flyCost))
	-- a flight on one continent: as before
	r.W.TravelSaved = function() return 300 end
	r.W.FlightCost = function() return 2300, 1 end
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(dial.flyHead.wuberText, "Fly", "a plain flight")
	clean(w)
end)

---------------------------------------------------------------------------
-- I16. Found: the header bar
---------------------------------------------------------------------------

test("r13 c: I16 - the portal screen's route and level chip sit on a dark bar above the portal; Orgrimmar whole", function()
	local w, r = riderWorld()
	r.W.DestHere = function() return "Orgrimmar", { name = "Orgrimmar", kind = "city" } end
	r.W.TravelSaved = function() return 300, "by zeppelin" end
	r.W.Tier = function() return 2 end
	withRide(w, r, "portal", { portalUp = true })
	local s = show(w, r, "found")
	r.W.UI.Refresh(true)
	w:advance(1)
	-- (3.0.0) no bar any more: the route stands in the page's header row, the chip has a row of its own under the clickers
	ok(H.visible(s.head), "the header row")
	ok(H.visible(s.route), "the route: " .. texts(r))
	eq(s.route.from.wuberText, "Orgrimmar", "the start whole, not Or...")
	ok(not H.visible(s.route.via), "no crossing beside a summon: \"zeppelin\" would read as what the player gets (r47/r47_l3_zeppelin_test.lua)")
	ok(inside(R(s.route), R(s.head), 1), "the route in the header row")
	if H.visible(s.tier) then
		ok(inside(R(s.tier), R(s.column), 1), "the level chip on the page")
		ok(apart(R(s.route), R(s.tier)), "the route clear of the chip")
	end
	-- a short route
	r.W.DestHere = function() return "Brill", { name = "Brill", kind = "town" } end
	r.W.TravelSaved = function() return 300 end
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(H.visible(s.tier), "the chip shows with room: " .. texts(r))
	ok(inside(R(s.tier), R(s.column), 1) and apart(R(s.route), R(s.tier)), "chip and route each in their place")
	local hero, head = R(s.portal), R(s.head)
	ok(hero.b + hero.h <= head.b + 0.5, "the portal below the header row: " .. (hero.b + hero.h) .. " vs " .. head.b)
	ok(apart(R(s.route), hero) and apart(R(s.tier), hero), "route and chip clear of the portal")
	ok(apart(R(s.title), hero), "the title clear of the portal")
	-- arrived (the pay look): Share stands where the route was
	withRide(w, r, "arrived")
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(not H.visible(s.route), "no route on the pay look")
	clean(w)
end)

---------------------------------------------------------------------------
-- I22, I23. Home
---------------------------------------------------------------------------

local function chipLabels(s)
	local out = {}
	for _, c in ipairs(s.chips.list) do
		if H.visible(c) then out[#out + 1] = c.tag.label.wuberText end
	end
	return table.concat(out, ", ")
end

test("r13 c: I22 - Home's chips: every place a driver goes, most drivers first (your own advert counts)", function()
	local w, r = riderWorld()
	local W = r.W
	-- the photo tour: you (driving to Undercity) and Mia to Undercity, Bob to Ratchet, Ivy busy to Booty Bay
	driverEntry(r, "Bob Rides", "Ratchet", "open", { price = 6000, team = 1 })
	driverEntry(r, "Ivy Express", "Booty Bay", "busy", { price = 7500, team = 2, queue = 2 })
	local me = r.W.myKey or (W.Key and W.Key(T.TESTCHAR))
	driverEntry(r, T.TESTCHAR, "Undercity", "open")
	W.drivers[T.TESTCHAR:lower()].key = me
	local s = show(w, r, "home")
	eq(chipLabels(s), "All, Undercity, Booty Bay, Ratchet", "every place, Undercity (two drivers) first")
	for _, c in ipairs(s.chips.list) do
		if H.visible(c) then ok(inside(R(c), R(s.frame), 1), "chip inside the page: " .. c.tag.label.wuberText) end
	end
	clean(w)
end)

test("r13 c: I23 - a live bounty lights its price; Take down is a quiet button", function()
	local w, r = riderWorld()
	local mine = { place = "Gadgetzan", copper = 10000, at = r.env.time() }
	r.W.Bounty = { Mine = function() return mine end, Cancel = function() mine = nil return true end, Demand = function() return {} end,
		Pin = function(place, copper) mine = { place = place, copper = copper, at = r.env.time() } return true end }
	local s = show(w, r, "home")
	r.W.UI.SetSearch("Gadgetzan")
	w:advance(1)
	-- (3.0.0: the page's block "ask", its pills found by their words)
	local pick = {}
	for i, words in ipairs({ "1g", "1g 50s", "2g", "Custom" }) do pick[i] = r:button(words) or error("no pill " .. words .. ": " .. texts(r)) end
	eq(pick[1].style, "violet", "1g lit")
	ok(not pick[1].inactive, "lit, not greyed")
	for i = 2, 4 do ok(pick[i].inactive, "the other prices quiet: " .. i) end
	-- (design 2) Take down is a link on your bounty's row (no gold, no x); Pin, the main button, hides while it is up
	ok(not r:button("^Ask for a summon", { pattern = true }), "no Pin while the bounty is up") -- (3.0.0: Pin says "Ask for a summon · 1g")
	local mineRow = s.parts.bounty
	local down = mineRow.controls[1].frame
	ok(H.visible(mineRow) and H.visible(down), "your bounty's row and its button: " .. texts(r))
	eq(down.label:GetText(), "Remove", "Remove")
	ok(down.style ~= "primary", "a quiet button, not the gold one: " .. tostring(down.style))
	-- clicking another price while it is up changes nothing
	pick[2]:Click()
	w:advance(0.5)
	eq(pick[1].style, "violet", "still 1g")
	-- an amount of your own: Custom lit
	mine.copper = 16000
	r.W.UI.Refresh(true)
	w:advance(1)
	eq(pick[4].style, "violet", "Custom lit for 1g 60s")
	ok(not pick[4].inactive, "Custom not greyed")
	-- taken down: Pin is the gold button again
	down:Click()
	w:advance(1)
	local pin = r:button("^Ask for a summon · ", { pattern = true })
	ok(pin and H.visible(pin), "Pin is back: " .. texts(r))
	eq(pin.style, "primary", "Pin is gold again")
	eq(mine, nil, "control: nothing is pinned")
	r:clickOn(pin)
	w:advance(0.5)
	ok(mine and mine.place == "Gadgetzan", "and a press on it pins again")
	eq(mine.copper, 10000, "for the price its words name: " .. tostring(pin.label:GetText()))
	clean(w)
end)

---------------------------------------------------------------------------
-- I15. Earnings: one log, three views that agree
---------------------------------------------------------------------------

test("r13 c: I15 - Earnings: the hour bars, the summary and the heatmap agree for Today, 7 days and 30 days", function()
	local w = newWorld()
	local d = T.driver(w, T.ANITA)
	w:advance(15)
	local DR, env = d.W.Drive, d.env
	local l = DR.Log()
	local now = env.time()
	-- rides every 5 hours over 20 days, an hour open around each
	for k = 0, 95 do
		local at = now - k * 5 * 3600 - 600
		l.rides[#l.rides + 1] = table.concat({ at, 5000 + (k % 3) * 1000, "Rider" .. k, "Undercity", "t", 5000 }, ",")
		local hk = env.date("%Y%m%d%H", at)
		l.open[hk] = (l.open[hk] or 0) + 60
	end
	d.W.Fire("DRIVE_LOG")
	for _, days in ipairs({ 1, 7, 30 }) do
		local hours = DR.Hours(days, "me")
		local tot = DR.LogTotals(DR.LogSince(days), "me")
		local c, o, n = 0, 0, 0
		for h = 0, 23 do c, o, n = c + hours[h].copper, o + hours[h].open, n + hours[h].rides end
		eq(c, tot.copper, days .. " days: the bars' gold is the summary's")
		eq(o, tot.open, days .. " days: the bars' open time is the summary's")
		eq(n, tot.rides, days .. " days: the bars' rides are the summary's")
		-- the heatmap (at least 7 days) holds every hour the bars show
		local grid = DR.Heatmap(math.max(days, 7), "me")
		for h = 0, 23 do
			local col = 0
			for wd = 0, 6 do col = col + grid[wd][h].copper end
			ok(col >= hours[h].copper, days .. " days, " .. h .. ":00: heatmap " .. col .. " vs bars " .. hours[h].copper)
			if days >= 7 then eq(col, hours[h].copper, days .. " days, " .. h .. ":00: the same gold") end
		end
	end
	clean(w)
end)

test("r13 c: I14 - a ride by zeppelin saves no flight cost: the pay card agrees with Confirm (free)", function()
	for _, via in ipairs({ false, "boat" }) do
		local w, r = riderWorld()
		r.W.FlightCost = function() return 2300, 1, nil, via or nil end
		show(w, r, "home")
		local ride = r.W.RequestRide("mia runner")
		ok(type(ride) == "table", "the ride asked")
		if via then
			eq(r.W.ride.flightCost, 2300, "a priced route with the zeppelin on it keeps its price")
		else
			eq(r.W.ride.flightCost, nil, "by zeppelin: no flight cost")
			r.W.ride.state = "arrived"
			r.W.Fire("RIDE")
			r.W.UI.Show("found")
			w:advance(2)
			ok(not has(r, "Flying here costs", true), "the pay card: " .. texts(r))
		end
		clean(w)
	end
end)
