-- Cases taken out of tests/mutation/b12_drive_log_fx_theme_guards_test.lua when version 3 was split up: they look at the screens of the part "plates" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL, ANITA = T.TESTCHAR, T.BOB, T.CAL, T.ANITA

local function setupRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	return w, r, r.W
end

---------------------------------------------------------------------------
-- Wuber/FX/Emblem.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Emblem.lua:157 (if cond negated: heardOff expires after HEARD_TTL)
test("mutation b12 fx: emblem heard hide flag expires after 6 hours", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.EmblemHeard(BOB, "0")
	eq(W.Emblem.Kind(W.Key(BOB)), nil, "hidden immediately after heard flag 0")
	w:advance(6 * 3600 + 10)
	eq(W.Emblem.Kind(W.Key(BOB)), "rider", "visible again after 6h TTL expires")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:177 (swap or->and: EmblemHeard ignores non-pioneers)
test("mutation b12 fx: EmblemHeard never grants an emblem to a non-pioneer", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.EmblemHeard("Dee Nobody", "1")
	eq(W.Emblem.Kind(W.Key("Dee Nobody")), nil, "non-pioneer stays without emblem")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:200 (cmp ==->~=: EmblemFlag returns 0 only when pioneer hid their own emblem)
test("mutation b12 fx: EmblemFlag returns 0 only when pioneer sets myEmblem to false", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { TESTCHAR } }, drivers = {} }
	W.db.myEmblem = nil
	eq(W.EmblemFlag(), nil, "nil when myEmblem is not false")
	W.db.myEmblem = false
	eq(W.EmblemFlag(), "0", "returns 0 when pioneer hid own emblem")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:369 (cmp ==->~=: preview shows emblem only on target unit, not other plates)
test("mutation b12 fx: emblem preview attaches only to target plate when emblems are off", function()
	local w, r, W = setupRider()
	w:addBot("Dee Nobody", { spot = "Orgrimmar", class = "MAGE" })
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.db.emblems = false
	r.player.target = w:player("Dee Nobody")
	r:showPlate("Dee Nobody", { force = true })
	r:showPlate(CAL, { force = true })
	W.Emblem.Preview(true, "driver")
	eq(W.Emblem.Count(), 1, "preview attaches only 1 emblem to target plate, not non-target plate")
	W.Emblem.Preview(false)
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:420 (swap and->or: preview stays active until preview.till expires)
test("mutation b12 fx: emblem preview stays active before 120s and ends after 120s", function()
	local w, r, W = setupRider()
	W.Emblem.Preview(true, "rider")
	w:advance(10)
	local on = W.Emblem.Previewing()
	eq(on, true, "preview stays active at 10s")
	w:advance(120)
	local on2 = W.Emblem.Previewing()
	eq(on2, false, "preview expires after 120s")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Nameplates.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Nameplates.lua:105 (swap and->or: hidden drivers do not get a nameplate badge)
test("mutation b12 fx: hidden driver does not get a nameplate badge", function()
	local w, r, W = setupRider()
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star", dest = "Orgrimmar", price = 5000 }
	eq(W.Plates.LookFor(key), "badge", "visible driver gets badge")
	W.db.hidden[key] = true
	eq(W.Plates.LookFor(key), nil, "hidden driver gets no badge")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:139 (cmp ~=->==: GetPlate skips forbidden nameplates)
test("mutation b12 fx: GetPlate returns nil for forbidden plates and returns normal plates", function()
	local w, r, W = setupRider()
	local normalPlate = { IsForbidden = function() return false end }
	local forbiddenPlate = { IsForbidden = function() return true end }
	r.env.C_NamePlate.GetNamePlateForUnit = function(u)
		return u == "nameplate1" and forbiddenPlate or normalPlate
	end
	eq(W.Plates.GetPlate("nameplate1"), nil, "forbidden plate is skipped")
	eq(W.Plates.GetPlate("nameplate2"), normalPlate, "non-forbidden plate is returned")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:224 (cmp ==->~=: OnPlateAdded skips player unit)
test("mutation b12 fx: OnPlateAdded ignores player unit and attaches to other units", function()
	local w, r, W = setupRider()
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star" }
	r:showPlate(CAL, { force = true })
	W.Plates.OnPlateAdded("player")
	eq(W.Plates.Count(), 1, "only other unit plate gets holder, player unit is skipped")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:415 (if cond negated: TurnOnFriendlyPlates refuses in combat)
test("mutation b12 fx: TurnOnFriendlyPlates refuses in combat and succeeds out of combat", function()
	local w, r, W = setupRider()
	r.player.combat = true
	eq(W.Plates.TurnOnFriendlyPlates(), false, "refused in combat")
	r.player.combat = false
	eq(W.Plates.TurnOnFriendlyPlates(), true, "succeeds out of combat")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:477 (cmp ~=->==: tooltip hook only adds line to GameTooltip)
test("mutation b12 fx: tooltip hook adds line to GameTooltip for driver mouseover", function()
	local w, r, W = setupRider()
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star", dest = "Undercity", price = 5000 }
	local lines = r:hover(CAL)
	local found = false
	for _, txt in ipairs(lines) do
		if tostring(txt):find("Wuber driver", 1, true) then found = true end
	end
	ok(found, "GameTooltip receives driver line")
	T.clean(w)
end)
