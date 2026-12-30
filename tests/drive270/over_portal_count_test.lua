-- /wuber debug, "Cast over my own open portal: N, that rider got it: N": the proof whether one Warlock may start the next summon once
-- both clickers have clicked, before the Soul Shard is gone. The driver casts from the spellbook (the button never does it). Every order of the game's events must count, and only the first portal's own
-- summon counts as "got it", never a second summon of the same rider. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup()
	local w = H.NewWorld({})
	w.helperEvents = false -- (recorded in the game: a click on a portal sends no spell event to anybody)
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } }, captain = "", wizard = true } } } } })
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE", acceptsSummon = false }) end
	w:group({ ANA, BOB, CAM, DAN, EVE })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	w:advance(3)
	for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(1)
	return w, ana, ana.W.Drive
end

local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

-- Dan's portal is up; then Ana targets Eve and casts from the spellbook. startFirst: the new cast's START comes before the old
-- channel's STOP; heard: both clicks on Dan's portal were told to this window.
local function castOver(w, ana, o)
	eq(ana.W.Drive.Plan().title, "Summon Dan")
	press(ana)
	w:advance(3)
	local old = w.rituals[ANA]
	ok(old and old.stage == "channel" and old.target.name == DAN, "Dan's portal is up")
	if o.heard then
		for _, n in ipairs({ BOB, CAM }) do ana.W.Drive.Do("HELP", DAN, n) end
		w:advance(0.2)
	end
	w.rituals[ANA] = nil
	local function stop() ana:fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", old.guid, w:spellId(), "") end
	if not o.startFirst then stop() end
	ana:setTarget(w:player(EVE))
	w:castBy(w:player(ANA), w.ritualName, ana)
	if o.startFirst then stop() end
end

local function counts(DR)
	local f = DR.PortalFacts()
	return f.over or 0, f.overGot or 0
end

for _, o in ipairs({ { what = "the old channel's end first" }, { what = "the new cast first", startFirst = true },
	{ what = "both clicks heard", heard = true }, { what = "both clicks heard, the new cast first", heard = true, startFirst = true } }) do
	test("cast over my own portal, one Warlock, two clickers (" .. o.what .. "): counted once; the first rider's box makes it \"got it\"", function()
		local w, ana, DR = setup()
		castOver(w, ana, o)
		eq((counts(DR)), 1, "counted at the cast")
		eq(DR.PortalFacts().next, nil, "and not as a cast after a portal that was done")
		w:advance(2)
		w:summon(ana, DAN) -- the game kept the first summon
		w:advance(3)
		local n, got = counts(DR)
		eq(n, 1) eq(got, 1, "Dan got it")
		ok(table.concat(DR.PortalFactLines(), "\n"):find("Cast over my own open portal: 1, that rider got it: 1.", 1, true), "the line to read")
		T.clean(w)
	end)
end

test("cast over my own portal: the first rider's summon is lost and they are summoned again: that is no \"got it\"", function()
	local w, ana, DR = setup()
	castOver(w, ana, {})
	w:advance(1)
	w:clickPortal(BOB) w:clickPortal(CAM) -- Eve's portal
	ana:fire("BAG_UPDATE_DELAYED")
	w:advance(3)
	eq(DR.Plan().title, "Summon Dan", "Dan is next again")
	press(ana)
	w:advance(3)
	w:clickPortal(BOB) w:clickPortal(CAM)
	ana:fire("BAG_UPDATE_DELAYED")
	w:advance(4)
	eq(DR.customers[key(DAN)].state, "waiting", "Dan has a summon now, from the second portal")
	local n, got = counts(DR)
	eq(n, 1) eq(got, 0, "the first one was lost")
	w:advance(95)
	eq(select(2, counts(DR)), 0)
	T.clean(w)
end)

test("cast over my own portal: a summon that was done, then the next cast at once, is no cast over it", function()
	local w, ana, DR = setup()
	press(ana)
	w:advance(3)
	w:clickPortal(BOB) w:clickPortal(CAM)
	ana:fire("BAG_UPDATE_DELAYED")
	press(ana)
	w:advance(0.2)
	eq(w.casts, 2)
	eq((counts(DR)), 0)
	eq(DR.PortalFacts().next, 1, "a cast right after my last portal")
	T.clean(w)
end)

test("cast over my own portal: a crew whose driver has an older Wuber with the setting off: nothing is counted", function()
	local w, ana, DR = setup()
	DR.TakesNext = function() return false end -- stub: that driver's word
	castOver(w, ana, {})
	w:advance(3)
	eq(next(DR.PortalFacts()), nil)
	T.clean(w)
end)
