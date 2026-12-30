-- 3.0.0: while a trade with somebody from outside the ride's group is open during a ride, red words stand on a red card where
-- "Type 50 in silver" stands otherwise, until that trade closes. They stay (no fading) and go with the trade; never beside what to type;
-- also when the trade was open before the arrival, for a partner named a moment late and on a free ride. The payee and the crew never see
-- them, and they change the moment the driver's message names the partner. The Mage of the rider's own accepted order is told of by what
-- the food costs. Whoever is or was in the rider's group (left, removed, a /reload, a raid, not named by the game) gets a toast only. Every language fits, and nothing in the trade is touched.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA, BEA, CAL, SLY = "Mia Runner", "Bea Jones", "Cal Brown", "Sly Fox"
local WRONG = "isn't your driver or crew. Don't pay this trade: pay "

-- a ride in the driver's group; alone (true): in no group yet
local function setup(over, alone)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w.cancelSummonOnExit = false
	w:addBot(MIA, { spot = "Orgrimmar" })
	w:advance(15)
	local x = { id = "abcdef", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	for k, v in pairs(over or {}) do x[k] = v end
	r.W.db.tipPct = 0
	r.W.ride = x
	r.W.Fire("RIDE")
	if not alone then w:group({ MIA, T.TESTCHAR }) end
	w:advance(1)
	return w, r
end

local function open(w, r, name)
	if not w:player(name) then w:addBot(name, { spot = "Orgrimmar" }) end
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(name), r.player), name .. " opens the trade")
end
local function close(w, r)
	w:tradeCancel(r.player)
	H.state[r.env.TradeFrame].shown = false
	w:advance(1)
end

local function has(r, text) return #r:findText(text, nil, true) > 0 end
-- which strips are up: "red", "gold", "both" or "none"
local function strips(r)
	local red, gold = has(r, WRONG), has(r, "Wuber: ")
	return red and gold and "both" or red and "red" or gold and "gold" or "none"
end

test("v300 trade warning: the red strip stays under it until the trade closes; the driver's trade has the pay strip", function()
	local w, r = setup()
	local said, toast = {}, r.W.UI.Toast
	r.W.UI.Toast = function(t, ...) said[#said + 1] = tostring(t) return toast(t, ...) end
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red")
	ok(has(r, "Sly " .. WRONG .. "Mia."), "who it is and who to pay")
	r.W.Fire("RIDE")
	w:advance(20)
	eq(strips(r), "red")
	eq(table.concat(said, " | "):find(WRONG, 1, true), nil, "said once, by the strip")
	w:tradeCancel(r.player)
	w:advance(0.1)
	eq(strips(r), "none", "gone with the trade")
	H.state[r.env.TradeFrame].shown = false
	w:advance(1)
	open(w, r, MIA)
	w:advance(1)
	eq(strips(r), "gold", "the driver's own trade")
	close(w, r)
	w:leave(T.TESTCHAR, "removed")
	open(w, r, SLY)
	for _ = 1, 24 do
		w:advance(5)
		eq(strips(r), "red", "it does not fade")
	end
	eq(r.W.ride.state, "done", "(the ride ended unpaid meanwhile: the fare is still owed)")
	ok(r.player.trade, "the trade is still open: nothing closed it")
	eq(r.player.trade.money[r.player.name], 0, "no gold put in")
	eq(r.player.trade.accepted[r.player.name], 0, "nothing accepted")
	close(w, r)
	eq(strips(r), "none")
	T.clean(w)
end)

test("v300 trade warning: the same corner, width and layer as the pay strip, and no mouse", function()
	local w, r = setup()
	local tf = r.env.TradeFrame
	local function strip(text)
		local fs = r:findText(text, nil, true)[1]
		fs = type(fs) == "table" and (fs.obj or fs.fs or fs) or fs
		local f = fs:GetParent()
		while f and f:GetParent() ~= tf do f = f:GetParent() end
		return ok(f, "it hangs under the trade window") or f
	end
	local function place(f)
		local p, rel, rp, x, y = f:GetPoint(1)
		return table.concat({ p, tostring(rel == tf), rp, x, y }, " ") .. " " .. f:GetFrameStrata() .. " w" .. f:GetWidth() .. " mouse " .. tostring(f:IsMouseEnabled())
	end
	open(w, r, MIA)
	w:advance(1)
	local gold = place(strip("Wuber: "))
	ok(not H.visible(strip("Wuber: ").ground.parts.M), "the pay strip has no ground of its own")
	close(w, r)
	open(w, r, SLY)
	w:advance(1)
	local red = strip(WRONG)
	eq(place(red), gold)
	-- (the world is behind it, no window: the red card lies on a solid ground, in every look, and the pay strip has none)
	for _, look in ipairs(r.W.Theme.LOOK_ORDER) do
		r.W.Theme.SetLook(look)
		local _, _, _, a = red.ground.parts.M:GetVertexColor()
		ok(H.visible(red.ground.parts.M) and a == 1, look .. ": a solid ground under the red words")
	end
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: open before the arrival, through the ride, and gone when the ride ends first", function()
	local w, r = setup({ state = "summoning" })
	open(w, r, SLY)
	w:advance(20)
	eq(strips(r), "red", "before the arrival")
	r.W.ride.state = "arrived"
	r.W.Fire("RIDE")
	w:advance(1)
	eq(strips(r), "red", "after it: no pay strip under this trade")
	r.W.ride.state, r.W.ride.price = "failed", 5000
	r.W.Fire("RIDE")
	w:advance(1)
	eq(strips(r), "none", "no ride, nothing to pay")
	T.clean(w)
end)

test("v300 trade warning: a partner the game names a moment late", function()
	local w, r = setup()
	local real, named = r.env.UnitName, false
	r.env.UnitName = function(u, ...)
		if not named and tostring(u):lower() == "npc" then return nil end
		return real(u, ...)
	end
	open(w, r, SLY)
	w:advance(1.4)
	ok(strips(r) ~= "red", "not named yet")
	named = true
	w:advance(0.4)
	eq(strips(r), "red")
	close(w, r)
	named = false
	open(w, r, MIA)
	w:advance(1)
	named = true
	w:advance(1)
	eq(strips(r), "gold", "the driver named late")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: a free ride", function()
	local w, r = setup({ price = 0, gifted = true, guildRide = true })
	open(w, r, SLY)
	w:advance(20)
	eq(strips(r), "red")
	close(w, r)
	open(w, r, MIA)
	w:advance(1)
	ok(not has(r, WRONG), "never under the driver's")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: no ride, no strip", function()
	local w, r = setup()
	r.W.ride = nil
	open(w, r, SLY)
	w:advance(2)
	eq(strips(r), "none")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: never for the driver, the payee, the summoner or a named crew member", function()
	local w, r = setup({ payee = BEA, payto = "Bea", summoner = "Dee Lane", crew = { "cal brown" } })
	for _, n in ipairs({ MIA, BEA, "Dee Lane", CAL }) do
		open(w, r, n)
		for _ = 1, 8 do
			w:advance(0.25)
			ok(not has(r, WRONG), n)
		end
		eq(strips(r), "gold", n)
		close(w, r)
	end
	T.clean(w)
end)

for _, c in ipairs({
	{ "crew", "S~1~abcdef~arrived~Bea Jones~Cal Brown", CAL },
	{ "the payee", "S~1~abcdef~arrived~Bea Jones", BEA },
}) do
	test("v300 trade warning: a partner the driver's message names as " .. c[1] .. " while the trade is open", function()
		local w, r = setup()
		open(w, r, c[3])
		w:advance(1)
		eq(strips(r), "red", "not named so far")
		w:inject(MIA, c[2], "WHISPER", r)
		w:advance(0.2)
		eq(strips(r), "gold", "at once")
		w:advance(5)
		eq(strips(r), "gold")
		close(w, r)
		T.clean(w)
	end)
end

test("v300 trade warning: the Mage of the rider's own accepted order is no stranger", function()
	local w, r = setup()
	local state = "accepted"
	r.W.Eats.IsOrderMage = function(k) return k == "sly fox" end
	r.W.Eats.ByHandText = function() return "Type 50s" end
	r.W.Eats.MyOrder = function() return { id = "o1", role = "buyer", state = state, mage = "sly fox", mageName = SLY, at = 1 } end
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "gold", "what the food costs")
	close(w, r)
	state = "done"
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red", "no order open with them")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: the words fit in every language, with long names, and the card is as high as they need", function()
	H.textMetrics = dofile(H.root .. "/tools/preview/textlayout.lua")
	local LATIN = { "Maximilianus", "Wolfgangster" }
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local names = loc == "ruRU" and { "Максимилиану", "Железнобокий" } or LATIN
		local w = T.newWorld()
		local r = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 100000, locale = loc ~= "enUS" and loc or nil, languageOn = loc ~= "enUS" or nil })
		w:advance(5)
		r.env.TradeFrame:SetSize(336, 424)
		r.W.ride = { id = "abcdef", driver = names[1], driverKey = r.W.Key(names[1]), dest = "Undercity", price = 5000, state = "arrived",
			at = r.env.GetTime(), payee = names[1], payto = names[1], summoner = names[1] }
		w:addBot(names[1], { spot = "Orgrimmar" })
		w:group({ names[1], T.TESTCHAR })
		open(w, r, names[2])
		w:advance(1)
		local words = r.W.Lf("%s isn't your driver or crew. Don't pay this trade: pay %s.", names[2], names[1])
		local found = r:findText(words, nil, true)[1]
		ok(found, loc .. ": the words")
		local card = found
		while card:GetParent() ~= r.env.TradeFrame do card = card:GetParent() end
		eq(card.wuberSurface.kind, "alert", loc .. ": a red card")
		ok(found:GetNumLines() <= 3, loc .. ": " .. found:GetNumLines() .. " lines")
		ok(not found:IsTruncated(), loc .. ": cut")
		ok(found:GetStringHeight() <= card:GetHeight() - 12, loc .. ": " .. found:GetStringHeight() .. " high in " .. card:GetHeight())
	end
end)

---------------------------------------------------------------------------
-- Who is, or was, in the rider's group never gets the red strip: a short toast as before, and no pay strip
---------------------------------------------------------------------------

-- a ride in the driver's group (with `others` in it too), and the toasts said since
local function grouped(others, over, raid)
	local w, r = setup(over, true)
	local names = { MIA, T.TESTCHAR }
	for _, n in ipairs(others or {}) do names[#names + 1] = n end
	for _, n in ipairs(names) do if not w:player(n) then w:addBot(n, { spot = "Orgrimmar" }) end end
	local g = w:group(names)
	if raid then g.raid = true w:rosterChanged(g) end
	w:advance(1)
	return w, r
end
local function toasts(r)
	local said, toast = { n = 0 }, r.W.UI.Toast
	r.W.UI.Toast = function(t, ...)
		if tostring(t):find(WRONG, 1, true) then said.n = said.n + 1 end
		return toast(t, ...)
	end
	return said
end
-- the trade of somebody who must not get the red strip: watched for some seconds
local function quiet(w, r, name, why)
	local said = toasts(r)
	open(w, r, name)
	w:advance(1)
	ok(said.n >= 1, why .. ": the toast as before")
	for _ = 1, 5 do
		local n = #r:findText(WRONG, nil, true)
		ok(n <= 1, why .. ": the toast alone")
		ok(not has(r, "Wuber: "), why .. ": no pay strip")
		w:advance(1)
	end
	eq(strips(r), "none", why .. ": nothing stays")
	close(w, r)
end

test("v300 trade warning: a clicker in the group, named by nobody: the toast as before, nothing that stays", function()
	local w, r = grouped({ CAL })
	quiet(w, r, CAL, "in the group")
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red", "(a stranger outside)")
	close(w, r)
	T.clean(w)
end)

for _, c in ipairs({
	{ "the driver took the rider out", function(w) w:leave(T.TESTCHAR, "removed") end },
	{ "the rider left", function(w) w:leave(T.TESTCHAR) end },
	{ "the clicker left", function(w) w:leave(CAL) end },
}) do
	test("v300 trade warning: a clicker of this ride's group, after " .. c[1], function()
		local w, r = grouped({ CAL })
		c[2](w)
		w:advance(1)
		quiet(w, r, CAL, "at once")
		open(w, r, SLY)
		w:advance(1)
		eq(strips(r), "red", "(a stranger)")
		close(w, r)
		T.clean(w)
	end)
end

test("v300 trade warning: the group is remembered for the whole ride, not a minute", function()
	local w, r = grouped({ CAL, "Dee Lane" })
	w:leave(CAL)
	w:advance(200)
	r.W.ride.state = "arrived"
	r.W.Fire("RIDE")
	quiet(w, r, CAL, "over three minutes later")
	T.clean(w)
end)

test("v300 trade warning: a /reload between the landing and the trade", function()
	local w, r = grouped({ CAL })
	w:leave(T.TESTCHAR, "removed")
	w:advance(1)
	r = w:reload(r)
	w:advance(3)
	eq(r.W.ride and r.W.ride.state, "arrived")
	quiet(w, r, CAL, "after the reload")
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red", "(a stranger)")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: a ride saved without its group (by the version before) stays with the toast", function()
	local w, r = grouped({ CAL })
	w:leave(CAL)
	w:advance(1)
	r.W.db.ride.mates = nil
	r.W.ride.mates = nil
	r = w:reload(r)
	w:advance(3)
	quiet(w, r, CAL, "nobody knows who was in the group")
	T.clean(w)
end)

test("v300 trade warning: a raid", function()
	local others = { CAL, BEA, "Dee Lane", "Eve Moss", "Fay Hill", "Gus Pike" }
	local w, r = grouped(others, nil, true)
	quiet(w, r, "Gus Pike", "the last one in the raid")
	w:leave("Eve Moss")
	w:advance(1)
	quiet(w, r, "Eve Moss", "left the raid")
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red", "(a stranger)")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: a stranger who joins the group while the trade is open", function()
	local w, r = grouped({})
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red")
	w:join(w:player(MIA), w:player(SLY))
	w:advance(0.2)
	ok(not has(r, "Wuber: "), "no pay strip")
	w:advance(5)
	eq(strips(r), "none", "in the group now")
	w:leave(SLY)
	w:advance(5)
	eq(strips(r), "none", "and out again: they were in it")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: a clicker who leaves the group while the trade is open", function()
	local w, r = grouped({ CAL })
	open(w, r, CAL)
	w:advance(6)
	eq(strips(r), "none")
	w:leave(CAL)
	r.W.Fire("RIDE")
	w:advance(6)
	eq(strips(r), "none")
	w:leave(T.TESTCHAR, "removed")
	r.W.Fire("RIDE")
	w:advance(6)
	eq(strips(r), "none")
	close(w, r)
	T.clean(w)
end)

test("v300 trade warning: somebody of the group just before the ride", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	for _, n in ipairs({ MIA, CAL }) do w:addBot(n, { spot = "Orgrimmar" }) end
	w:group({ CAL, T.TESTCHAR })
	w:advance(90)
	w:leave(T.TESTCHAR)
	w:advance(20)
	r.W.db.tipPct = 0
	r.W.ride = { id = "abcdef", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA }
	r.W.Fire("RIDE")
	w:group({ MIA, T.TESTCHAR })
	w:advance(1)
	quiet(w, r, CAL, "in the group half a minute ago")
	T.clean(w)
end)

test("v300 trade warning: not in the ride's group yet: the toast", function()
	local w, r = setup({ state = "accepted" }, true)
	quiet(w, r, SLY, "nobody has seen the crew's group yet")
	T.clean(w)
end)

-- (whose name the game holds back: by unit)
local function hide(r, who)
	local real, st = r.env.UnitName, { on = true }
	r.env.UnitName = function(u, ...)
		local first, surname = real(u, ...)
		if st.on and tostring(u):lower() ~= "npc" and first and (first .. " " .. (surname or "")) == who then return st.as, nil end
		return first, surname
	end
	return st
end

test("v300 trade warning: a member the game does not name is anybody: the toast, until every name is known", function()
	local w, r = setup(nil, true)
	for _, n in ipairs({ CAL, SLY }) do w:addBot(n, { spot = "Orgrimmar" }) end
	local st = hide(r, CAL)
	w:group({ MIA, T.TESTCHAR, CAL })
	w:advance(1)
	quiet(w, r, CAL, "not named in the group")
	quiet(w, r, SLY, "could be the one without a name")
	st.on = false
	w:advance(2)
	open(w, r, SLY)
	w:advance(1)
	eq(strips(r), "red", "every name known: a stranger")
	close(w, r)
	quiet(w, r, CAL, "named now")
	T.clean(w)
end)

test("v300 trade warning: a member who left before the game named them", function()
	local w, r = setup(nil, true)
	for _, n in ipairs({ CAL, "Dee Lane" }) do w:addBot(n, { spot = "Orgrimmar" }) end
	hide(r, CAL)
	w:group({ MIA, T.TESTCHAR, CAL, "Dee Lane" })
	w:advance(1)
	w:leave(CAL)
	w:advance(2)
	quiet(w, r, CAL, "somebody without a name was in the group")
	r = w:reload(r)
	w:advance(3)
	quiet(w, r, CAL, "still so after a reload")
	T.clean(w)
end)

test("v300 trade warning: a group the game keeps hidden counts as one with everybody in it", function()
	local w, r = grouped({ CAL })
	for _, fn in ipairs({ "IsInGroup", "GetNumGroupMembers" }) do
		local was = r.env[fn]
		r.env[fn] = function() return H.SECRET end
		quiet(w, r, SLY, fn .. " hidden")
		r.env[fn] = was
	end
	T.clean(w)
end)

test("v300 trade warning: a name with and without its second part or its server is the same player", function()
	for _, as in ipairs({ "Cal", "Cal Brown-CAMWOWEU4Realm7PvE", "Cal-CAMWOWEU4Realm7PvE" }) do
		local w, r = setup(nil, true)
		for _, n in ipairs({ CAL }) do w:addBot(n, { spot = "Orgrimmar" }) end
		hide(r, CAL).as = as
		w:group({ MIA, T.TESTCHAR, CAL })
		w:advance(1)
		quiet(w, r, CAL, as)
		w:leave(CAL)
		w:advance(1)
		quiet(w, r, CAL, as .. ", gone")
		T.clean(w)
	end
end)

test("v300 trade warning: a name close to the driver's is a stranger all the same", function()
	local w, r = grouped({ CAL })
	for _, n in ipairs({ "Mia Runer", "Mia Runnerr", "Cal Browne" }) do
		open(w, r, n)
		w:advance(1)
		eq(strips(r), "red", n)
		close(w, r)
	end
	T.clean(w)
end)

test("v300 trade warning: the next ride starts with its own group", function()
	local w, r = grouped({ CAL })
	w:leave(T.TESTCHAR)
	w:advance(1)
	r.W.ride.state = "done"
	r.W.Fire("RIDE")
	w:advance(90)
	r.W.ride = { id = "bbcdef", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA }
	r.W.Fire("RIDE")
	w:group({ MIA, T.TESTCHAR })
	w:advance(1)
	open(w, r, CAL)
	w:advance(1)
	eq(strips(r), "red")
	close(w, r)
	T.clean(w)
end)
