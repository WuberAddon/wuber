-- The crew of one real player, played with the buttons that player uses: four accounts in one group. Ana (Warlock, the crew leader) and
-- Bea (Warlock) summon, Cal is a level 1 Warlock who only clicks, Dot is a level 1 clicker on a trial account (the game refuses every
-- addon message it sends, so its Yes never arrives; "Start" takes it along all the same). With the two riders the party of four becomes
-- a raid group on the way. While Ana casts, what does Bea's big button read?
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DOT = "Ana Smith", "Bea Jones", "Cal Brown", "Dot Green"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"
local CREW = { ANA, BEA, CAL, DOT }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function title(c) return c.W.Drive.Plan().title end
local function order(c) return table.concat(c.W.Drive.CastOrder(), ",") end
local function saved(c) return table.concat(c.W.Char().summoners, ",") end

-- o: late (true: Bea, Cal and Dot come after the setup), dot (Dot's class), cal (Cal's own client options)
local function world(o)
	o = o or {}
	local w = H.NewWorld({})
	w.helperEvents = false
	local cl = {}
	cl[ANA] = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 118 })
	cl[BEA] = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 119 })
	local cal = { spot = SPOT, class = "WARLOCK", shards = 0, level = 1, knowsRitual = false }
	for k, v in pairs(o.cal or {}) do cal[k] = v end
	cl[CAL] = w:addClient(CAL, cal)
	cl[DOT] = w:addClient(DOT, { spot = SPOT, class = o.dot or "WARRIOR", shards = 0, level = 1, knowsRitual = false })
	cl[DOT].addonFails = true
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE" }) end
	w:advance(12) -- (the spellbook is believed from here on)
	w:group(CREW)
	w:advance(4)
	return w, cl
end

local function wizard(w, ana, step)
	if not ana.W.UI.IsShown() then ana.W.UI.Toggle(true) w:advance(2.5) end
	ana:clickText("Drive")
	w:advance(1)
	ana.W.Driver.ShowScreen("wizard", step)
	w:advance(1)
	return ana.W.Mod("UI.Driver.Screens").st.wizard
end

local function done(w, ana, wz)
	ana:clickOn(wz.next)
	w:advance(1)
	ana.W.UI.Toggle(false)
	w:advance(1)
end

-- "Who summons?" (3.0.0: only with "Choose who summons" on), the ticks as wanted (a list of names; nil: as the page shows them) and
-- "Whoever clicks first".
local function ticks(w, ana, wz, want, whoever)
	local shown = {}
	if want then
		local on = {}
		for _, n in ipairs(want) do on[key(n)] = true end
		for _ = 1, 8 do
			local changed = false
			for i = 1, 8 do
				local r = wz.summoners[i] or (wz.summoners.list and wz.summoners.list[i])
				if r and r:IsShown() and r.p then
					local is = ana.W.Mod("UI.Driver.Wizard").indexOf(wz.order, r.p.key) ~= nil
					if is ~= (on[r.p.key] == true) then
						ana:scrollIntoView(r.toggle)
						ana:clickOn(r.toggle)
						w:advance(1)
						changed = true
						break
					end
				end
			end
			if not changed then break end
		end
	end
	for _, k in ipairs(wz.order) do shown[#shown + 1] = k end
	if wz.any:IsShown() and wz.data.anyone.on ~= (whoever == true) then ana:scrollIntoView(wz.any) ana:clickOn(wz.any) w:advance(1) end
	return table.concat(shown, ",")
end

-- The whole setup with everybody there: Start, and one Yes each (Dot's never arrives). want or whoever: this driver also chooses.
local function setup(w, cl, want, whoever)
	local ana = cl[ANA]
	local wz = wizard(w, ana)
	ana:clickOn(wz.next)
	w:advance(3)
	eq(ana.W.Drive.IsOpen(), true, "Start opens")
	for _, n in ipairs({ BEA, CAL, DOT }) do cl[n]:clickText("Yes") w:advance(2) end
	w:advance(24)
	for _, n in ipairs({ BEA, CAL, DOT }) do ok(ana.W.Drive.CrewEntry(key(n)), n .. " is in the crew") end
	eq(ana.W.Char().wizard, true, "the setup is done")
	if not want and whoever == nil then
		ana.W.UI.Toggle(false)
		w:advance(1)
		return
	end
	ana.W.Drive.SetOpt("chooseCaster", true)
	wz = wizard(w, ana, 3)
	ticks(w, ana, wz, want, whoever)
	done(w, ana, wz)
end

local function on(w)
	w:advance(2)
end

-- Both riders come in (the sixth makes it a raid group), Ana opens and presses her button.
local function cast(w, cl)
	local ana = cl[ANA]
	for _, n in ipairs({ DAN, EVE }) do w:join(ana.player, w:player(n)) w:advance(1) end
	eq(ana.env.IsInRaid(), true, "a raid group by now")
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(10)
	ana.W.Drive.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	eq(title(ana), "Summoning Dan", "Ana casts")
end

-- name, the ticks (nil: as the page shows them), "Whoever clicks first", true: the driver left Bea out
local CHOICES = {
	{ "the page as it comes up" },
	{ "only Ana ticked", { ANA }, nil, true },
	{ "Ana and Bea ticked", { ANA, BEA } },
	{ "Ana, Bea and Cal ticked", { ANA, BEA, CAL } },
	{ "whoever clicks, Ana and Bea ticked", { ANA, BEA }, true },
	{ "whoever clicks, Ana, Bea and Cal ticked", { ANA, BEA, CAL }, true },
}

for _, c in ipairs(CHOICES) do
	test("crew like the player: " .. c[1], function()
		local w, cl = world()
		setup(w, cl, c[2], c[3])
		on(w, cl)
		cast(w, cl)
		local p = cl[BEA].W.Drive.Plan()
		if c[4] then
			eq(p.title, "CLICK THE PORTAL", "the driver's own choice")
			ok(p.sub:find('you are not ticked under "Who summons?"', 1, true), p.sub)
			eq(saved(cl[ANA]), ANA)
		else
			eq(p.title, "Summon Eve", p.sub)
			eq(saved(cl[ANA]), c[2] and ANA .. "," .. BEA or "", c[2] and "Cal cannot summon: never on the list" or "nothing was chosen")
			for _, n in ipairs({ ANA, BEA }) do eq(order(cl[n]), key(ANA) .. "," .. key(BEA), n .. "'s window") end
		end
		for _, n in ipairs({ CAL, DOT }) do eq(title(cl[n]), "CLICK THE PORTAL", n) end
		eq(cl[CAL].W.Drive.Plan().sub, "right-click the portal (Ana is casting)", "no reason for one who cannot summon at all")
		T.clean(w)
	end)
end

-- The crew as the player had it: the setup was done first, the others said Yes after it. (On 2.7.5 Bea then only ever clicked, and
-- "Run the setup again" with both ticked was the cure.) choose: "Choose who summons" is on (off: there is nothing to save)
local function setupAlone(w, cl, choose)
	local ana = cl[ANA]
	if choose then ana.W.Drive.SetOpt("chooseCaster", true) end
	local wz = wizard(w, ana, 3)
	if choose then
		done(w, ana, wz)
		eq(saved(ana), ANA, "the driver alone")
	else
		eq(wz.step, 1, "no page to choose on")
		ana.W.UI.Toggle(false)
		w:advance(1)
	end
end

local function joinLate(w, cl)
	for _, n in ipairs({ BEA, CAL }) do
		ok(cl[ANA].W.Drive.OfferCrew(n))
		w:advance(2)
		cl[n]:clickText("Yes")
		w:advance(2)
	end
	cl[ANA].W.Drive.AddPlainHelper(DOT)
	w:advance(2)
end

test("crew like the player: the setup first, the second Warlock after it: she summons, Cal does not", function()
	for _, choose in ipairs({ false, true }) do
		local w, cl = world()
		setupAlone(w, cl, choose)
		joinLate(w, cl)
		eq(saved(cl[ANA]), choose and ANA .. "," .. BEA or "")
		on(w, cl)
		cast(w, cl)
		eq(title(cl[BEA]), "Summon Eve")
		eq(title(cl[CAL]), "CLICK THE PORTAL")
		T.clean(w)
	end
end)

-- A crew 2.7.5 saved with the driver alone on the list looks exactly like one where the driver left Bea out on purpose. (3.0.0) An old
-- list rules no more: everybody summons. A driver who chooses, and left her out, is obeyed.
local function savedBy275(w, cl, choose)
	setupAlone(w, cl, choose)
	joinLate(w, cl)
	cl[ANA].W.Drive.SetSummoners({ key(ANA) }) -- (as 2.7.5 left it)
	on(w, cl)
end

test("crew like the player: a crew 2.7.5 saved without her: she summons after the update to 3.0", function()
	local w, cl = world()
	savedBy275(w, cl, false)
	eq(saved(cl[ANA]), ANA, "control: the old list is still there")
	cast(w, cl)
	eq(title(cl[BEA]), "Summon Eve")
	T.clean(w)
end)

test("crew like the player: with \"Choose who summons\" on, a crew saved without her stays as it was saved: a clicker, told why", function()
	local w, cl = world()
	savedBy275(w, cl, true)
	cast(w, cl)
	eq(title(cl[BEA]), "CLICK THE PORTAL")
	local sub = cl[BEA].W.Drive.Plan().sub
	ok(sub:find('you are not ticked under "Who summons?"', 1, true), sub)
	T.clean(w)
end)

test("crew like the player: \"Who summons?\" opened again with both ticked cures it", function()
	local w, cl = world()
	savedBy275(w, cl, true)
	local ana = cl[ANA]
	local wz = wizard(w, ana, 3)
	eq(ticks(w, ana, wz, nil), key(ANA), "the page shows what was saved")
	ticks(w, ana, wz, { ANA, BEA })
	done(w, ana, wz)
	cast(w, cl)
	eq(title(cl[BEA]), "Summon Eve")
	T.clean(w)
end)

test("crew like the player: a Warlock who says Yes while \"Who summons?\" is open is ticked too; one the driver unticks stays off", function()
	local w, cl = world()
	local ana = cl[ANA]
	ana.W.Drive.SetOpt("chooseCaster", true)
	for _, n in ipairs({ BEA, CAL }) do ok(ana.W.Drive.OfferCrew(n)) w:advance(2) end
	local wz = wizard(w, ana, 3)
	eq(table.concat(wz.order, ","), key(ANA), "nobody has answered yet")
	cl[BEA]:clickText("Yes")
	w:advance(3)
	eq(table.concat(wz.order, ","), key(ANA) .. "," .. key(BEA))
	ticks(w, ana, wz, { ANA })
	eq(table.concat(wz.order, ","), key(ANA), "unticked")
	cl[CAL]:clickText("Yes")
	w:advance(3)
	eq(table.concat(wz.order, ","), key(ANA), "the driver's tick counts from now on")
	done(w, ana, wz)
	eq(saved(ana), ANA)
	T.clean(w)
end)

-- A Warlock who cannot summon is a clicker ------------------------------------------------------------------------------------

local function crewOf(o)
	local w, cl = world(o)
	joinLate(w, cl)
	on(w, cl)
	w:advance(16) -- (a hello from everybody)
	return w, cl
end

local function row(c, name)
	for _, m in ipairs(c.W.Drive.Crew()) do if m.key == key(name) then return m end end
end

test("crew like the player: no setup, Soul Shards not asked for: the level 1 Warlock never gets the turn", function()
	local w, cl = crewOf()
	for _, n in ipairs({ ANA, BEA, CAL }) do cl[n].W.Drive.SetOpt("needShards", false) end
	for _, n in ipairs({ ANA, BEA, CAL }) do eq(order(cl[n]), key(ANA) .. "," .. key(BEA), n .. "'s window") end
	eq(row(cl[ANA], CAL).role, "helper") eq(row(cl[ANA], CAL).shards, nil, "no shard count for a clicker")
	cast(w, cl)
	eq(cl[ANA].W.Drive.NextCaster(EVE), key(BEA))
	eq(title(cl[BEA]), "Summon Eve")
	T.clean(w)
end)

test("crew like the player: an older Wuber on the level 1 Warlock says nothing of the spell: the level tells", function()
	local w, cl = crewOf()
	local D = cl[ANA].W.Drive
	D.peers[key(CAL)].ritual = nil -- (what a 2.7.5 hello leaves)
	eq(D.CantSummon(key(CAL)), true)
	w:player(CAL).level = 20
	eq(D.CantSummon(key(CAL)), false, "level 20: perhaps")
	w:player(CAL).level = 0
	eq(D.CantSummon(key(CAL)), false, "the game does not say: as before")
	D.units[key(CAL)] = nil
	eq(D.CantSummon(key(CAL)), false, "not in the group: as before")
	eq(D.CantSummon(nil), false)
	T.clean(w)
end)

test("crew like the player: a level 30 Warlock who never learned the spell says so; once learned, they can be ticked", function()
	local w, cl = crewOf({ cal = { level = 30, shards = 5 } })
	local ana = cl[ANA]
	for _, n in ipairs({ ANA, BEA, CAL }) do eq(cl[n].W.Drive.CantSummon(key(CAL)), true, n .. "'s window") end
	ana.W.Drive.SetSummoners({ key(ANA), key(BEA), key(CAL) })
	w:advance(3)
	eq(order(cl[BEA]), key(ANA) .. "," .. key(BEA))
	w:player(CAL).knowsRitual = true
	w:advance(17)
	eq(row(ana, CAL).role, "lock") eq(row(ana, CAL).shards, 5)
	for _, n in ipairs({ ANA, BEA, CAL }) do eq(order(cl[n]), key(ANA) .. "," .. key(BEA) .. "," .. key(CAL), n .. "'s window") end
	T.clean(w)
end)

test("crew like the player: a Warlock below level 20 who knows the spell all the same summons", function()
	local w, cl = crewOf({ cal = { level = 12, shards = 5, knowsRitual = true } })
	eq(cl[ANA].W.Drive.CantSummon(key(CAL)), false)
	eq(order(cl[ANA]), key(ANA) .. "," .. key(BEA) .. "," .. key(CAL))
	T.clean(w)
end)

test("crew like the player: the trial clicker is a level 1 Warlock too, added without Wuber: a clicker, never called to summon", function()
	local w, cl = world({ dot = "WARLOCK" })
	setup(w, cl, { ANA, BEA })
	eq(saved(cl[ANA]), ANA .. "," .. BEA)
	on(w, cl)
	eq(order(cl[ANA]), key(ANA) .. "," .. key(BEA))
	eq(row(cl[ANA], DOT).role, "helper")
	cast(w, cl)
	eq(title(cl[BEA]), "Summon Eve")
	T.clean(w)
end)

test("crew like the player: a level 1 Warlock who leads the group still invites: the others see a window that can", function()
	local w, cl = crewOf()
	cl[ANA].player.group.leader = CAL
	w:rosterChanged(cl[ANA].player.group)
	w:advance(2)
	eq(cl[ANA].W.Drive.CanInvite(), true)
	eq(cl[ANA].W.Drive.NetDriver(), false, "one window on the network, the leader's")
	eq(cl[CAL].W.Drive.NetDriver(), true)
	T.clean(w)
end)

test("crew like the player: the raid picker never lists a Warlock who cannot summon", function()
	local w, cl = crewOf()
	local names = {}
	for _, r in ipairs(cl[ANA].W.Drive.RaidWarlocks()) do names[#names + 1] = r.name end
	eq(table.concat(names, ","), ANA .. "," .. BEA)
	T.clean(w)
end)

-- The party becomes a raid group while a portal is up ---------------------------------------------------------------------------

test("crew like the player: the party becomes a raid group under an open portal: same crew, same turn, same one who invites", function()
	local w, cl = crewOf()
	local ana, bea = cl[ANA], cl[BEA]
	w:join(ana.player, w:player(DAN))
	ana.W.Drive.SetOpen(true)
	w:advance(2)
	ana.W.Drive.Do("ADD", DAN)
	w:advance(8)
	ana.W.Drive.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	eq(title(ana), "Summoning Dan")
	eq(ana.env.IsInRaid(), false)
	local function facts(c)
		local D = c.W.Drive
		local here = {}
		for _, n in ipairs(CREW) do here[#here + 1] = tostring(D.units[key(n)] ~= nil and D.Here(D.units[key(n)])) end
		return table.concat(here, " ") .. " | " .. D.PortalClickers(key(BEA)) .. " | " .. tostring(D.CanInvite()) .. " | " .. order(c)
			.. " | " .. tostring(D.NetDriver()) .. " | " .. D.CrewHere()
	end
	local was = {}
	for _, n in ipairs(CREW) do was[n] = facts(cl[n]) end
	w:join(ana.player, w:player(EVE))
	w:advance(1)
	ana.W.Drive.Do("ADD", EVE)
	w:advance(3)
	eq(ana.env.IsInRaid(), true)
	for _, n in ipairs(CREW) do eq(facts(cl[n]), was[n], n .. "'s window") end
	ok(bea.W.Drive.units[key(ANA)]:find("^raid"), "the units are the raid's")
	eq(bea.W.Drive.GroupChannel(), "RAID")
	eq(title(bea), "Summon Eve")
	bea.W.Drive.Button.Refresh()
	bea:clickOn(bea.env.WuberDriveButton)
	w:advance(2)
	eq(w.rituals[BEA].target.name, EVE)
	for _, n in ipairs({ ANA, BEA }) do eq(cl[n].W.Drive.customers[key(EVE)].caster, key(BEA), n .. " knows who casts") end
	T.clean(w)
end)

-- /wuber debug's counts ---------------------------------------------------------------------------------------------------------

test("crew like the player: the leader's own next cast within 3 s is counted, by the button or by hand, and no second portal is", function()
	for _, hand in ipairs({ false, true }) do
		local w, cl = world()
		setup(w, cl, { ANA })
		on(w, cl)
		cast(w, cl)
		local ana = cl[ANA]
		w:advance(1)
		w:clickPortal(CAL) w:clickPortal(DOT)
		ana:fire("BAG_UPDATE_DELAYED")
		w:advance(0.8)
		eq(title(ana), "Summon Eve")
		if hand then ana:setTarget(w:player(EVE)) w:cast(ana, w.ritualName) else ana.W.Drive.Button.Refresh() ana:clickOn(ana.env.WuberDriveButton) end
		w:advance(2)
		eq(w.casts, 2)
		local f = ana.W.Drive.PortalFacts()
		eq(f.next, 1, hand and "cast by hand" or "cast by the button") eq(f.two, nil) eq(f.beside, nil) eq(f.refused, nil)
		eq(cl[BEA].W.Drive.PortalFacts().next, nil, "nothing in the other Warlock's window")
		T.clean(w)
	end
end)
