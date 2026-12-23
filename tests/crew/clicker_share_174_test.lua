-- #174: a clicker could not see what they earn. The fair split (Drive.Cut) is counted the same in every crew
-- window, but in Simple (the default) the Earnings screen drew none of it, so a crew member who only clicks had
-- to wait for the Warlock to tell them their share. Simple Earnings now shows a crew member (not the captain, who
-- runs the split) their own share this shift; the rest of the split stays in Advanced. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- how many visible texts on the client's screen contain s
local function count(c, s)
	local n = 0
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(s, 1, true) then n = n + 1 end
	end
	return n
end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- Ana (captain) and Bea cast, Cal only clicks; two riders; open, grouped
local function team()
	local w = H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(name, names, ANA) } })
		cs[i].W.VERSION = "2.5.2"
	end
	for _, n in ipairs({ "Dan Miller", "Eve Moss" }) do w:addBot(n, { spot = "Orgrimmar" }) end
	w:group({ ANA, BEA, CAL, "Dan Miller", "Eve Moss" })
	w:advance(1)
	cs[1].W.Drive.SetOpen(true)
	w:advance(3)
	return w, cs[1], cs[2], cs[3]
end

local function summon(w, rider, caster, helpers)
	caster.W.Drive.Do("CAST", rider)
	w:advance(1)
	for _, h in ipairs(helpers) do h.W.Drive.Do("HELP", rider) end
	w:advance(1)
	caster.W.Drive.Do("END", rider, 1)
	w:advance(1)
end

-- the shift of the cut test: Cal clicks 4 times, never casts; 5g paid; By clicks 40 %: Cal's share is 1g 50s
-- (2.9.6: a rider's second summon for the same ride is no second cast, so Ana has Dan and Bea has Eve; Ana takes the gold,
-- because gold a member holds comes off their own share: tests/v296/crew_share_test.lua)
local function shift()
	local w, ana, bea, cal = team()
	summon(w, "Dan Miller", ana, { bea, cal })
	summon(w, "Dan Miller", ana, { bea, cal })
	summon(w, "Eve Moss", bea, { ana, cal })
	summon(w, "Eve Moss", bea, { ana, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 30000)
	ana.W.Drive.Do("PAID", "Eve Moss", 20000)
	w:advance(1)
	return w, ana, bea, cal
end

-- the player's own way to Earnings: the window, the Drive console, a click on the Earnings link
local function openEarnings(w, c, advanced)
	c.W.SetAdvanced(advanced == true)
	w:advance(0.5)
	if c.W.UI.WindowWide then c.W.UI.WindowWide(false) end
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	w:advance(1)
	c.W.Driver.RefreshNow()
	w:advance(1)
	local link = c.W.Driver.ui.console.links.earnings
	ok(link and link:IsShown(), c.player.name .. ": the Earnings link is on the console")
	-- (the link may sit below the console's view with a crew listed: open the page it opens)
	c.W.Driver.ShowScreen("earnings")
	w:advance(1)
	local s = c.W.UI.drive.screens.earnings
	ok(s and H.visible(s.frame), c.player.name .. ": the click opened Earnings")
	return s
end

local function shareOf(c, name)
	for _, r in ipairs((c.W.Drive.Cut())) do
		if r.name == name then return r.share end
	end
	return nil
end

test("#174 clickers' earnings: a clicker in Simple sees their own share this shift on Earnings", function()
	local w, ana, bea, cal = shift()
	eq(shareOf(cal, CAL), 15000, "control: Cal's window counts Cal's share (1g 50s)")
	openEarnings(w, cal, false)
	eq(cal.W.Advanced(), false, "Simple")
	ok(count(cal, cal.W.Money(15000)) > 0, "Cal reads their share, " .. cal.W.Money(15000) .. ", on the screen")
	ok(count(cal, "You") > 0, "on the row named You")
	-- only their own share in Simple: the other members' rows stay in Advanced
	eq(count(cal, cal.W.Money(shareOf(cal, ANA))), 0, "not Ana's share")
	eq(count(cal, cal.W.Money(shareOf(cal, BEA))), 0, "not Bea's share")
	T.clean(w)
end)

test("#174 clickers' earnings: the split follows new clicks and gold while Earnings is open", function()
	local w, ana, bea, cal = shift()
	openEarnings(w, cal, false)
	ok(count(cal, cal.W.Money(15000)) > 0, "1g 50s first")
	summon(w, "Dan Miller", ana, { bea, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 10000)
	w:advance(2)
	local now = shareOf(cal, CAL)
	ok(now and now ~= 15000, "the share changed: " .. tostring(now))
	ok(count(cal, cal.W.Money(now)) > 0, "the screen shows the new share " .. cal.W.Money(now))
	T.clean(w)
end)

test("#174 clickers' earnings: the captain's Simple Earnings is unchanged (no split), Advanced still lists everyone", function()
	local w, ana, bea, cal = shift()
	local s = openEarnings(w, ana, false)
	ok(not (s.cut and H.visible(s.cut)), "captain, Simple: no split card (the v24 Simple rule)")
	eq(count(ana, "Fair split"), 0, "captain, Simple: no Fair split words")
	T.clean(w)
	w, ana, bea, cal = shift()
	openEarnings(w, cal, true)
	for _, n in ipairs({ ANA, BEA, CAL }) do
		ok(count(cal, cal.W.Money(shareOf(cal, n))) > 0, "Advanced: " .. n .. "'s share is listed")
	end
	T.clean(w)
end)
