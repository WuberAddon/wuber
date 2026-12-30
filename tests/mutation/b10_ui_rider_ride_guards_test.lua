-- Mutation run guards for Wuber/UI/Rider/Ride.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupRider()
	local w = T.newWorld()
	local c = w:addClient("Dan Miller", { spot = "Orgrimmar", class = "WARRIOR", faction = "Horde" })
	w:advance(2)
	return w, c, c.W, c.W.UI
end

-- guards Wuber/UI/Rider/Ride.lua:174 (cmp ~=->==: RitualText returns nil without ritual table)
-- guards Wuber/UI/Rider/Ride.lua:178 (cmp ==->~=: RitualText phase q formats position)
-- guards Wuber/UI/Rider/Ride.lua:181 (cmp ==->~=: RitualText phase t formats caster)
-- guards Wuber/UI/Rider/Ride.lua:185 (cmp ==->~=: RitualText phase h formats tapped/need)
-- guards Wuber/UI/Rider/Ride.lua:187 (cmp ==->~=: RitualText phase s returns Summon sent)
-- guards Wuber/UI/Rider/Ride.lua:189 (cmp ==->~=: RitualText phase f returns rift closed)
test("mutation b10 ui ride: RitualText formats all six ritual phases and returns nil when absent", function()
	local w, c, W, UI = setupRider()
	eq(UI.RitualText(nil), nil, "nil rv returns nil")
	eq(UI.RitualText({ raw = {} }), nil, "missing ritual table returns nil")

	local t1, tap1, need1 = UI.RitualText({ short = "Ana", position = 2, raw = { ritual = { phase = "q", need = 2 } } })
	ok(t1:find("In the queue", 1, true) ~= nil and t1:find("2nd", 1, true) ~= nil, "phase q includes ordinal position")
	eq(tap1, 0, "phase q tapped 0")
	eq(need1, 2, "phase q need 2")

	local t2 = UI.RitualText({ short = "Ana", raw = { ritual = { phase = "t", caster = "Bea Jones", need = 2 } } })
	eq(t2, "Bea is getting ready", "phase t uses short caster name")

	local t3 = UI.RitualText({ short = "Ana", raw = { ritual = { phase = "c", need = 2 } } })
	eq(t3, "Opening rift...", "phase c text")

	local t4, tap4, need4 = UI.RitualText({ short = "Ana", raw = { ritual = { phase = "h", tapped = 1, need = 2 } } })
	eq(t4, "Opening rift... 1/2 clickers clicked", "phase h text")
	eq(tap4, 1, "phase h tapped 1")
	eq(need4, 2, "phase h need 2")

	local t5, tap5, need5 = UI.RitualText({ short = "Ana", raw = { ritual = { phase = "s", need = 2 } } })
	eq(t5, "Summon sent - accept it!", "phase s text")
	eq(tap5, 2, "phase s tapped == need")
	eq(need5, 2, "phase s need 2")

	local t6 = UI.RitualText({ short = "Ana", raw = { ritual = { phase = "f", need = 2 } } })
	eq(t6, "The portal closed - trying again", "phase f text")

	eq(UI.RitualText({ short = "Ana", raw = { ritual = { phase = "z" } } }), nil, "unknown phase returns nil")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Ride.lua:277 (swap or->and: FlexText returns nil without dest)
-- guards Wuber/UI/Rider/Ride.lua:281 (swap and->or: FlexText appends saved time only when >= 60s)
-- guards Wuber/UI/Rider/Ride.lua:283 (swap or->and: FlexText omits about for own/shared savedHow)
-- guards Wuber/UI/Rider/Ride.lua:287 (swap and->or: FlexText suppresses line when SentenceSpam is true)
test("mutation b10 ui ride: FlexText formats saved duration, about qualifier, and SentenceSpam filter", function()
	local w, c, W, UI = setupRider()
	eq(UI.FlexText({}), nil, "missing dest returns nil")

	local shortLine = UI.FlexText({ dest = "Orgrimmar", short = "Ana", saved = 30 })
	eq(shortLine, "Summoned to Orgrimmar by Ana with Wuber.", "saved < 60s omits saved duration")

	local exactLine = UI.FlexText({ dest = "Orgrimmar", summoner = "Ana", saved = 180, raw = { savedHow = "own" } })
	ok(exactLine:find("about ", 1, true) == nil and exactLine:find("saved.", 1, true) ~= nil, "own savedHow omits about")

	local estLine = UI.FlexText({ dest = "Orgrimmar", summoner = "Ana", saved = 180, raw = {} })
	ok(estLine:find("about ", 1, true) ~= nil, "unknown savedHow includes about")

	local origSpam = W.SentenceSpam
	W.SentenceSpam = function() return true end
	eq(UI.FlexText({ dest = "Orgrimmar", short = "Ana" }), nil, "SentenceSpam suppresses FlexText")
	W.SentenceSpam = origSpam

	T.clean(w)
end)

-- guards Wuber/UI/Rider/Ride.lua:1213 (if cond negated: DoAction pay blocks in combat)
-- guards Wuber/UI/Rider/Ride.lua:1218 (DoAction pay uses PayTotal and FareSteps)
-- guards Wuber/UI/Rider/Ride.lua:1244 (if cond negated: DoAction summon blocks in combat)
test("mutation b10 ui ride: DoAction blocks pay and summon in combat and formats pay toast", function()
	local w, c, W, UI = setupRider()
	local toasts = {}
	local origToast, origPayFare, origPayTotal, origFareSteps = UI.Toast, W.PayFare, UI.PayTotal, W.FareSteps
	UI.Toast = function(msg, kind) toasts[#toasts + 1] = { msg = msg, kind = kind } end

	c.env.InCombatLockdown = function() return true end
	UI.DoAction("pay")
	eq(toasts[#toasts].msg, "Leave combat first", "pay blocked in combat")
	UI.DoAction("summon")
	eq(toasts[#toasts].msg, "Leave combat first", "summon blocked in combat")

	c.env.InCombatLockdown = function() return false end
	W.PayFare = function() return true, "fallback" end
	UI.PayTotal = function() return 5000 end
	W.FareSteps = function(total) return "Type " .. total end
	UI.DoAction("pay")
	eq(toasts[#toasts].msg, "Type 5000", "pay out of combat uses FareSteps for positive total")
	eq(toasts[#toasts].kind, "found", "pay toast kind is found")

	UI.Toast, W.PayFare, UI.PayTotal, W.FareSteps = origToast, origPayFare, origPayTotal, origFareSteps
	T.clean(w)
end)
