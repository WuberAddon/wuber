-- An order beside a ride: the Mage's own group invite is not the driver's, and the order's page gives way when the summon comes.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)

for _, st in ipairs({ "accepted", "booking" }) do
test("v3 eats beside a ride: a rider waits for a driver (" .. st .. ") and the Mage of their order says yes: the Mage's invite is not shown as the driver's, and does not stay open", function()
	local S = X.scene()
	X.order(S)
	R.put(S.w, S.b, st)
	S.w:advance(1)
	ok(S.b.W.RideActive(), "control: a ride is on")
	local was = S.b.W.ride.state
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "control: the Mage said yes")
	eq(#S.w.invites, 1, "control: the Mage's window invited by itself")
	eq(S.b.W.ride.state, was, "the ride did not move by the Mage's invite")
	ok(not R.P.sees(S.b, "Accept invite"), "a button to join the driver's group, and the invite is the Mage's: " .. T.list(S.b:visibleTexts()))
	eq(S.b.player.pendingInvite and S.b.player.pendingInvite.name or "none", "none", "whose invite waits on the rider's screen")
	eq(S.b.W.InGroup(), false, "in the Mage's group")
	T.clean(S.w)
end)
end

-- The other way round: what does belong to the ride still counts, with a food order open beside it.
local MIA = "Mia Runner" -- the driver of the rides of tests/v3_slots_riding/rides.lua
for _, when in ipairs({ "before the Mage has answered", "after the Mage said yes" }) do
	test("v3 eats beside a ride: the driver's own invite is taken as ever, " .. when, function()
		local S = X.scene()
		X.order(S)
		R.put(S.w, S.b, "accepted")
		S.w:advance(1)
		local mia = S.w:addClient(MIA, { spot = "Undercity", class = "WARLOCK" })
		if when:find("^after") then
			X.press(S, S.m, "Accept")
			S.w:advance(1)
			eq(X.state(S.b), "accepted", "control: the Mage said yes")
		end
		eq(S.b.W.ride.driver, MIA, "control: her ride")
		S.w:invite(mia, X.BUYER)
		S.w:advance(1)
		eq(S.b.W.InGroupWith(S.b.W.Key(MIA)), true, "in the driver's group")
		eq(S.b.W.ride.state, "ingroup")
		ok(X.state(S.b) == "accepted" or X.state(S.b) == "waiting", "the order goes on: " .. tostring(X.state(S.b)))
		T.clean(S.w)
	end)
end

for _, part in ipairs({ "payee", "summoner", "crew" }) do
	test("v3 eats beside a ride: the order's Mage is the ride's " .. part .. " too: the invite counts for the ride", function()
		local S = X.scene()
		X.order(S)
		R.put(S.w, S.b, "accepted")
		S.w:advance(1)
		local key = S.b.W.Key(X.MAGE)
		if part == "crew" then S.b.W.ride.crew = { key } else S.b.W.ride[part] = X.MAGE end
		X.press(S, S.m, "Accept")
		S.w:advance(1)
		eq(X.state(S.b), "accepted", "control: the Mage said yes")
		eq(#S.w.invites, 1, "control: one invite")
		eq(S.b.W.ride.state, "invited", "the ride goes on")
		eq(S.b.W.ride.inviter, key, "by the invite of the driver's own team")
		eq(S.b.player.pendingInvite and S.b.player.pendingInvite.name, X.MAGE, "not turned down")
		ok(R.P.sees(S.b, "Accept invite"), "Accept invite: " .. T.list(S.b:visibleTexts()))
		T.clean(S.w)
	end)
end

local function overRide(st)
	local S = X.scene()
	X.accepted(S)
	R.put(S.w, S.b, st or "ingroup")
	S.w:advance(1)
	local live
	local function walk(f)
		if live or not H.visible(f) then return end
		for _, r in ipairs({ f:GetRegions() }) do
			if type(r.GetText) == "function" and H.visible(r) and X.E.text(r):sub(1, 3) == "Ana" then live = f return end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
	end
	for _, t in ipairs(S.b.W.UI.state.tabs) do if t.name == "Ride" then walk(t.body) end end
	ok(live, "control: the live line")
	S.b:clickOn(live)
	S.w:advance(1)
	ok(S.b.W.Mod("UI.Eats.Card").page:IsOpen(), "control: the order's page")
	return S
end

test("v3 eats beside a ride: the order's page is open over the ride when the summon comes: Accept summon is on the screen", function()
	local S = overRide()
	R.goOn(S.w, S.b, "portal")
	S.w:advance(1)
	ok(R.P.sees(S.b, "Accept summon"), "Accept summon: " .. T.list(S.b:visibleTexts()))
	eq(X.state(S.b), "accepted", "the order goes on")
	T.clean(S.w)
end)

test("v3 eats beside a ride: a click on the order's page that was on its way when the summon came does nothing to the ride", function()
	for _, words in ipairs({ "Cancel", "I got it" }) do
		for _, gap in ipairs({ 0, 0.05, 0.15, 0.3, 0.45 }) do
			local S = overRide()
			local did = R.watch(S.b)
			local at = X.point(S, S.b, words)
			R.goOn(S.w, S.b, "portal")
			if gap > 0 then S.w:advance(gap) end
			at.press()
			eq(table.concat(did, ", "), "", words .. " after " .. gap .. " s")
			T.clean(S.w)
		end
	end
end)
