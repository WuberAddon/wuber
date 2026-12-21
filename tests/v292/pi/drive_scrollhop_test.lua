local T = ...
local test, eq = T.test, T.eq

test("pi292 Drive.ScrollHop: RequestScrollHop uses GetTime not W.Now for scroll cooldown", function()
	local w = T.newWorld()
	local m = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "MAGE" })
	local origNow = m.W.Now

	m.W.SCROLL_HOP_ON = true
	m.env.IsResting = function() return true end
	m.env.GetItemCount = function(id)
		return id == m.W.Drive.SCROLL_ITEM_ID and 1 or 0
	end
	-- Real WoW: GetTime() is client uptime seconds, while W.Now() is Unix epoch seconds.
	m.env.GetTime = function() return 100 end
	m.env.GetItemCooldown = function(id)
		if id == m.W.Drive.SCROLL_ITEM_ID then return 90, 3600 end
		return 0, 0
	end
	m.W.Now = function() return 1700000000 end
	m.W.SendTo = function() return true end

	local sent, why = m.W.RequestScrollHop("Testchar", 5000)
	m.W.Now = origNow

	eq(sent, false, "RequestScrollHop must refuse when scroll is on cooldown")
	eq(why, "cooldown", "RequestScrollHop returns cooldown reason")
	T.clean(w)
end)

test("pi292 Drive.ScrollHop: ignores non-start/succeeded spellcast events", function()
	local w = T.newWorld()
	local d = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = d.W.Drive
	local origUnitName = d.W.UnitName
	d.W.UnitName = function(unit)
		if unit == "party1" then return "Anita Lift" end
		return origUnitName and origUnitName(unit)
	end
	local key = d.W.Key("Anita Lift")
	DR.customers = DR.customers or {}
	local c = {
		key = key,
		name = "Anita Lift",
		class = "MAGE",
		state = "invited",
		paid = 0,
	}
	DR.customers[key] = c

	local handled = DR.OnPartySpellcast("UNIT_SPELLCAST_STOP", "party1", nil, DR.SCROLL_SPELL_ID)
	eq(handled, false, "UNIT_SPELLCAST_STOP should return false")
	eq(c.scrollCastSeen, nil, "UNIT_SPELLCAST_STOP must not mark scrollCastSeen")
	eq(c.scrollCastAt, nil, "UNIT_SPELLCAST_STOP must not set scrollCastAt")
	eq(DR.OnArrivalWithoutSummon(c), true, "arrival warning must still fire when no cast started/succeeded")
	T.clean(w)
end)
