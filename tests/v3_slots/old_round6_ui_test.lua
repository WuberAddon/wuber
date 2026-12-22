-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

local MIA, BEA, DAN, GUS, SLY = "Mia Runner", "Bea Jones", "Dan Rider", "Gus Hill", "Sly Fox"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

-- a rider whose ride (driven by Mia, summoned by Bea) is at `state`
local function riderWithRide(state, extra, opts)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	local ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = BEA, payto = "Bea", summoner = BEA, service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.db.tipPct = 0
	r.W.Fire("RIDE")
	return w, r
end

-- the text of every toast this client asked for (UI.Toast wrapped)
local function catchToasts(c)
	local seen = {}
	local orig = c.W.UI.Toast
	c.W.UI.Toast = function(text, kind, onClick)
		seen[#seen + 1] = tostring(text) .. " [" .. tostring(kind) .. "]"
		return orig(text, kind, onClick)
	end
	return seen
end

local function anyFind(l, pattern)
	for _, t in ipairs(l) do if tostring(t):find(pattern, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- tradecheck (#3): the pay strip only for the driver or the crew; a stranger gets a warning
---------------------------------------------------------------------------

test("r6 ui: tradecheck - a stranger's trade mid-ride gets no pay strip and a warning toast; the driver's trade gets the strip", function()
	local w, r = riderWithRide("arrived")
	local seen = catchToasts(r)
	w:addBot(SLY, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(SLY), r.player), "the stranger opens trade")
	w:advance(1)
	ok(#r:findText("^Wuber: ") == 0, "no 'Wuber: Pay Bea. Type 50 in silver' under a stranger's trade: " .. texts(r))
	ok(anyFind(seen, "Sly isn't your driver"), "warning toast: " .. list(seen))
	ok(anyFind(seen, "[warn]"), "a warning: " .. list(seen))
	w:tradeCancel(r.player)
	w:advance(0.5)
	-- the driver (Mia) opens trade: the strip says what to type
	w:addBot(MIA, { spot = "Orgrimmar" })
	ok(w:openTrade(w:player(MIA), r.player), "Mia opens trade")
	w:advance(1)
	ok(#r:findText("^Wuber: Pay Bea") > 0, "the strip for the driver: " .. texts(r))
	w:tradeCancel(r.player)
	w:advance(0.5)
	-- someone else in the ride's group is not the crew (review 2.2 #1: a group full of riders)
	w:addBot(GUS, { spot = "Orgrimmar" })
	w:group({ MIA, T.TESTCHAR, GUS })
	w:advance(0.5)
	ok(w:openTrade(w:player(GUS), r.player), "Gus (in the group, not named crew) opens trade")
	w:advance(1)
	ok(#r:findText("^Wuber: Pay Bea") == 0, "no strip for a group member the driver never named: " .. texts(r))
	eq(r.W.UI.TradePartnerOK(r.W.UI.Ride()), false, "Gus is not the crew")
	w:tradeCancel(r.player)
	w:advance(0.5)
	-- a crew member the driver named in its S counts
	r.W.ride.crew = { key(GUS) }
	ok(w:openTrade(w:player(GUS), r.player), "Gus (named crew) opens trade")
	w:advance(1)
	ok(#r:findText("^Wuber: Pay Bea") > 0, "the strip for the crew: " .. texts(r))
	eq(r.W.UI.TradePartnerOK(r.W.UI.Ride()), true, "Gus is fine")
	clean(w)
end)

---------------------------------------------------------------------------
-- mapcheck (#26): a warning line before Accept summon, never a block
---------------------------------------------------------------------------

test("r6 ui: mapcheck - Accept summon shows the warning line when nobody is in the booked place, and stays clickable", function()
	local w, r = riderWithRide("portal", { summonUp = true })
	local answer, where = false, "Deadwind Pass"
	local asked = 0
	r.W.SummonerMapOK = function(ride)
		asked = asked + 1
		eq(ride, r.W.ride, "called with the ride")
		return answer, where
	end
	r.W.UI.Show("found")
	w:advance(2)
	ok(asked > 0, "asked the engine")
	-- the amber safety card over Accept summon (03 v1)
	ok(has(r, "Summoner is in Deadwind Pass", true) and has(r, "Not Undercity - check before accepting", true), "the warning: " .. texts(r))
	local s = r.W.UI.state.screens.found
	ok(H.visible(s.alert), "the amber card")
	ok(H.rect(s.alert).b > H.rect(s.action).b + H.rect(s.action).h, "above Accept summon")
	ok(has(r, "Accept summon", true), "Accept summon still there: " .. texts(r))
	local btn = r:button("Accept summon")
	ok(btn and not btn.inactive, "and active (a warning, not a block)")
	-- no name: the general line
	where = nil
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(has(r, "Nobody in this group seems to be in Undercity.", true), texts(r))
	-- fine or unknown: nothing
	for _, a in ipairs({ true, "nil" }) do
		answer = a ~= "nil" and a or nil
		r.W.UI.Refresh(true)
		w:advance(1)
		ok(not has(r, "Summoner is in", true) and not has(r, "seems to be in", true) and not H.visible(r.W.UI.state.screens.found.alert),
			tostring(a) .. ": no warning: " .. texts(r))
	end
	clean(w)
end)

-- (round 20, B7) shot 14: the "60s" pay card is dimmed while the stranger warning shows (a shaded card that is
-- Shown/Hidden, as the real client draws it), and back to normal for the driver's own trade
test("r6 ui: tradecheck r20 B7 - the pay card is dimmed under a stranger's warning, not for the driver", function()
	local w, r = riderWithRide("arrived")
	r.W.UI.Toggle(true)
	w:advance(3)
	local pay = r.W.UI.state.screens.found.pay
	ok(pay and pay.dim, "the pay card has a dim layer")
	ok(not H.visible(pay.dim), "no trade: not dimmed")
	w:addBot(SLY, { spot = "Orgrimmar" })
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(SLY), r.player), "the stranger opens trade")
	w:advance(1.5)
	ok(has(r, "isn't your driver", true), "the warning shows: " .. texts(r))
	ok(H.visible(pay.dim), "the pay card is dimmed while the warning shows")
	local pr, dr = H.rect(pay), H.rect(pay.dim)
	ok(math.abs(pr.l - dr.l) < 1 and math.abs(pr.w - dr.w) < 1 and math.abs(pr.h - dr.h) < 1, "the dim covers the whole card")
	w:tradeCancel(r.player)
	w:advance(1.5)
	ok(not H.visible(pay.dim), "the stranger left: normal again")
	w:addBot(MIA, { spot = "Orgrimmar" })
	ok(w:openTrade(w:player(MIA), r.player), "Mia opens trade")
	w:advance(1.5)
	ok(not H.visible(pay.dim), "the driver's trade: the card is not dimmed")
	clean(w)
end)
