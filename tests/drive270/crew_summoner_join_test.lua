-- A Warlock who joins the crew after the driver finished the setup casts too. The setup's last page saves who summons, and with
-- nobody else there that is the driver alone; a Warlock who tapped Yes later was in the crew ("Summons and clicks") and on
-- nobody's list: her button only ever said CLICK THE PORTAL. Everything here is done with the buttons a player uses.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BOB, CAM = "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function title(c) return c.W.Drive.Plan().title end
local function order(c) return table.concat(c.W.Drive.CastOrder(), ",") end

local function world(names)
	local w = H.NewWorld({})
	w.helperEvents = false
	local cl = {}
	for _, n in ipairs({ ANA, BEA, BOB, CAM }) do
		cl[n] = w:addClient(n, { spot = SPOT, class = (n == ANA or n == BEA) and "WARLOCK" or "MAGE", shards = 10 })
	end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE" }) end
	w:advance(3)
	if names then w:group(names) w:advance(3) end
	return w, cl
end

-- The driver goes through the setup alone. choose: "Choose who summons" is on, and "Who summons?" saves the driver alone (3.0.0: with the
-- switch off there is no such page and nothing is saved).
local function setupAlone(w, c, choose)
	if choose then c.W.Drive.SetOpt("chooseCaster", true) end
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c:clickText("Drive")
	w:advance(1)
	c.W.Driver.ShowScreen("wizard", 3)
	w:advance(1)
	if choose then
		c:clickOn(c.W.Mod("UI.Driver.Screens").st.wizard.next)
		w:advance(1)
		eq(c.W.Char().wizard, true, "the setup is done")
		c.W.Drive.SetCaster("")
	end
	eq(table.concat(c.W.Char().summoners, ","), choose and c.player.name or "", "what the setup saved")
	c.W.UI.Toggle(false)
	w:advance(1)
end

-- The driver offers, the other side taps Yes on the card.
local function join(w, ana, c)
	ok(ana.W.Drive.OfferCrew(c.player.name), "the offer goes out")
	w:advance(2)
	c:clickText("Yes")
	w:advance(2)
	eq(c.W.Drive.IsCaptain(), false, c.player.name .. " is in the crew")
end

local function serve(w, ana)
	for _, n in ipairs({ DAN, EVE }) do w:join(ana.player, w:player(n)) end
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(10) -- (the crew's line takes about one message a second: the joins before are still on it)
end

local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

for _, choose in ipairs({ false, true }) do
local how = choose and " (Choose who summons on)" or ""
test("crew summoner: the setup done alone, then a Warlock joins: she takes the next rider" .. how, function()
	local w, cl = world({ ANA, BEA, BOB, CAM })
	local ana, bea = cl[ANA], cl[BEA]
	setupAlone(w, ana, choose)
	for _, n in ipairs({ BEA, BOB, CAM }) do join(w, ana, cl[n]) end
	serve(w, ana)
	eq(order(ana), key(ANA) .. "," .. key(BEA), "she casts second")
	eq(order(bea), order(ana), "and her own window knows it")
	eq(title(ana), "Summon Dan", "the driver takes the first")
	press(ana)
	w:advance(2)
	eq(title(ana), "Summoning Dan")
	eq(title(bea), "Summon Eve")
	T.clean(w)
end)

test("crew summoner: she joined by name, before the group: the same once she is in it" .. how, function()
	local w, cl = world()
	local ana, bea = cl[ANA], cl[BEA]
	setupAlone(w, ana, choose)
	for _, n in ipairs({ BEA, BOB, CAM }) do join(w, ana, cl[n]) end
	w:group({ ANA, BEA, BOB, CAM })
	w:advance(3)
	serve(w, ana)
	press(ana)
	w:advance(2)
	eq(title(bea), "Summon Eve")
	T.clean(w)
end)
end

test("crew summoner: a Warlock the driver took off the list stays off it; a clicker is never put on it", function()
	local w, cl = world({ ANA, BEA, BOB, CAM })
	local ana = cl[ANA]
	setupAlone(w, ana, true)
	for _, n in ipairs({ BEA, BOB, CAM }) do join(w, ana, cl[n]) end
	eq(table.concat(ana.W.Char().summoners, ","), ANA .. "," .. BEA, "the clickers are not on it")
	ana.W.Drive.RemoveSummoner(BEA)
	-- asked again while she is in the crew (a second window, a lost card): her Yes changes nothing
	ana.W.Drive.offers[key(BEA)] = { name = BEA, at = w.time, state = "waiting" }
	cl[BEA].W.Drive.Whisper(ANA, "TY", "L")
	w:advance(2)
	eq(table.concat(ana.W.Char().summoners, ","), ANA, "the driver's own choice")
	T.clean(w)
end)

test("crew summoner: nobody chosen yet (no setup done): nothing is written, every crew Warlock casts as before", function()
	local w, cl = world({ ANA, BEA, BOB, CAM })
	join(w, cl[ANA], cl[BEA])
	eq(#cl[ANA].W.Char().summoners, 0)
	eq(order(cl[ANA]), key(ANA) .. "," .. key(BEA))
	T.clean(w)
end)
