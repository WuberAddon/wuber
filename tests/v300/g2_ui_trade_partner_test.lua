-- The game says who a trade is with a moment after it opened. Until then nothing says what to type into it, neither the strip under it nor
-- the Riding page; the page says who is to be paid all the same. The moment the driver is named, both say the fare.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local MIA, SLY = "Mia Runner", "Sly Fox"

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w.cancelSummonOnExit = false
	for _, name in ipairs({ MIA, SLY }) do w:addBot(name, { spot = "Orgrimmar" }) end
	w:advance(15)
	r.W.db.tipPct, r.W.db.coach = 0, true
	r.W.ride = { id = "abcdef", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 50000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	r.W.Fire("RIDE")
	w:group({ MIA, T.TESTCHAR })
	r.W.UI.Toggle(true)
	r.W.UI.Show("ride")
	w:advance(3)
	local s = { w = w, r = r, W = r.W }
	local real = r.env.UnitName
	r.env.UnitName = function(u, ...)
		if not s.named and tostring(u):lower() == "npc" then return nil end
		return real(u, ...)
	end
	function s.open(name)
		H.state[r.env.TradeFrame].shown = true
		ok(w:openTrade(w:player(name), r.player), name .. " opens the trade")
		w:advance(1)
		r.W.UI.RefreshNow()
	end
	function s.pay() return r.W.Mod("UI.Rider.Ride").Data(nil, {}).pay end
	return s
end
local function has(r, text) return #r:findText(text, nil, true) > 0 end

test("v300 trade partner: not named yet, nothing says what to type; the page says who is paid", function()
	for _, who in ipairs({ SLY, MIA }) do
		local s = setup()
		eq(s.pay().typed, nil, "control: no trade yet")
		s.open(who)
		ok(not has(s.r, "Wuber: "), who .. ": no strip yet")
		eq(s.pay().typed, nil, who .. ": the page neither")
		ok(has(s.r, "Mia") and has(s.r, "5g"), who .. ": the page still says who is paid and how much")
		s.named = true
		s.w:advance(1.5)
		s.W.UI.RefreshNow()
		if who == MIA then
			ok(has(s.r, "Wuber: "), "the strip says the fare")
			eq(s.pay().typed, 50000, "and so does the page")
		else
			ok(not has(s.r, "Wuber: ") and has(s.r, "Sly isn't your driver or crew"), "the red words")
			eq(s.pay().typed, nil, "nothing to type")
		end
		eq(#s.w.errors, 0, tostring(s.w.errors[1]))
		T.clean(s.w)
	end
end)
