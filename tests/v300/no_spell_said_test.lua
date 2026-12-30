-- The Crew page says why a crew member who is a Warlock gets no turn: the summoning spell is not learned yet. The second line of their row
-- says it short, the tooltip says where the spell comes from, and both go by themselves once it is learned.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, CAL, DOT = "Ana Smith", "Cal Brown", "Dot Green"
local SHORT = "No summoning spell on this Warlock"
local LONG = "The summoning spell isn't known yet: a Warlock trainer teaches it at level 20."
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives; Cal (o: class, level, knowsRitual) and Dot the Warrior are the crew, all with Wuber; Ana looks at the Crew page
local function page(o)
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me)
		local crew = {}
		for _, m in ipairs({ { ANA, "lock" }, { CAL, o.class == "MAGE" and "helper" or "lock" }, { DOT, "helper" } }) do
			if m[1] ~= me then crew[#crew + 1] = { name = m[1], role = m[2], app = true } end
		end
		return { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local ana = w:addClient(ANA, { spot = "Ratchet", class = "WARLOCK", shards = 9, saved = saved(ANA) })
	local cal = w:addClient(CAL, { spot = "Ratchet", class = o.class or "WARLOCK", level = o.level, knowsRitual = o.knows == true, shards = 5, saved = saved(CAL) })
	w:addClient(DOT, { spot = "Ratchet", class = "WARRIOR", level = 12, saved = saved(DOT) })
	w:advance(12) -- (the spellbook is believed from here on)
	w:group({ ANA, CAL, DOT })
	w:advance(20)
	ana.W.UI.Toggle(true)
	w:advance(2)
	ana.W.UI.SelectTab("Drive")
	ana.W.UI.ShowDrive("crew")
	w:advance(1)
	return w, ana, cal
end
-- the member's row as drawn: its second line and its tooltip
local function row(c, name)
	for _, r in ipairs(c.W.Driver.ui.subs.crew.members.list) do
		if r.person and r.person.key == key(name) then return r.sub:GetText(), r.wuberShown and r.wuberShown.tip or nil end
	end
	error(name .. " has no row")
end

for _, level in ipairs({ 20, 12 }) do
	test("v300 no spell said: a level " .. level .. " Warlock without the spell clicks, and the captain's Crew page says why", function()
		local w, ana = page({ level = level })
		eq(ana.W.Drive.CantSummon(key(CAL)), true, "control: they get no turn")
		local sub, tip = row(ana, CAL)
		eq(sub, SHORT)
		eq(tip, LONG)
		local other, otherTip = row(ana, DOT)
		eq(other, "Clicks the portal", "a clicker of another class: as always")
		eq(otherTip, "Any other class: clicks the portal.")
		T.clean(w)
	end)
end

test("v300 no spell said: it goes by itself when the spell is learned, with the page open", function()
	local w, ana, cal = page({ level = 20 })
	eq(row(ana, CAL), SHORT)
	w:player(CAL).knowsRitual = true
	cal:fire("SPELLS_CHANGED")
	w:advance(25)
	eq(ana.W.Drive.CantSummon(key(CAL)), false, "control: they can summon now")
	local sub, tip = row(ana, CAL)
	eq(sub, "5 shards")
	eq(tip, "A Warlock: summons and clicks the portal.")
	T.clean(w)
end)

test("v300 no spell said: a Warlock with the spell and a low level Mage never read it", function()
	for _, o in ipairs({ { level = 20, knows = true }, { level = 12, knows = true }, { level = 12, class = "MAGE" } }) do
		local w, ana = page(o)
		local sub, tip = row(ana, CAL)
		ok(sub ~= SHORT and tip ~= LONG, (o.class or "WARLOCK") .. " " .. o.level .. ": " .. tostring(sub) .. " / " .. tostring(tip))
		T.clean(w)
	end
end)

test("v300 no spell said: worse news keeps the row's line, the tooltip still says why", function()
	local w, ana = page({ level = 20 })
	w:player(CAL).online = false
	ana:fire("GROUP_ROSTER_UPDATE")
	ana.W.Driver.Refresh(true)
	w:advance(3)
	eq(ana.W.Drive.CrewOffline(key(CAL)), true, "control: they lost the connection")
	local sub, tip = row(ana, CAL)
	ok(sub:find("offline", 1, true) and not sub:find(SHORT, 1, true), "the line: " .. sub)
	eq(tip, LONG)
	T.clean(w)
end)
