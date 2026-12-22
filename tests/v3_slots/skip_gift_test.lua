-- Skip and Gift ride (DR.SkipTarget, DR.CanSkip, DR.Skip in Drive.Button): "Gift ride" is promised at any point of a ride, so with nobody left to
-- summon they are about the ride that is under way; Skip never costs a driver a fare. The small bar under the big button is used throughout, the
-- main window shut from login on.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local DRIVER = "Ana Smith"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function world()
	local w = T.newWorld()
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:advance(10)
	local W = d.W
	W.db.advanced, W.db.dragTipSeen = true, true
	W.Fire("SETTINGS", "advanced")
	W.Drive.SetOpen(true)
	w:advance(5)
	ok(not (d.env.WuberFrame and d.env.WuberFrame:IsShown()), "control: the window is shut")
	return w, d, W.Drive
end
-- a rider who only whispered: no Wuber on their side
local function chat(w, d, DR, name)
	DR.opts().autoInvite = false
	w:addBot(name, { spot = "Ratchet", class = "MAGE" })
	w:botWhisper(name, d, "summon pls")
	w:advance(2)
	return assert(DR.customers[key(name)], name .. " is on the list")
end
local function wuber(w, d, DR, name)
	local r = w:addClient(name, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(10)
	local asked
	for _ = 1, 12 do -- (the rider's Wuber has to hear of the driver first)
		asked = r.W.RequestRide(key(DRIVER))
		if asked then break end
		w:advance(5)
	end
	ok(asked, "booked")
	w:advance(9)
	return assert(DR.customers[key(name)], name .. " is on the list")
end
-- the rider in the group, their ride as far as s
local IN_GROUP = { joined = true, summoning = true, waiting = true, arrived = true }
local function to(w, d, DR, c, s)
	if IN_GROUP[s] and not DR.units[c.key] then
		w:join(d.player, w:player(c.name))
		w:advance(2)
		ok(DR.units[c.key], "control: " .. c.name .. " is in the group")
	end
	c.state = s
	if s == "summoning" or s == "waiting" then c.castAt, c.tries = d.env.GetTime(), 1 end
	DR.Changed()
	DR.Button.Refresh() -- (else the button still holds the plan of a moment ago, and Skip and Gift with it)
end
local function clean(w)
	eq(#(w.violations or {}), 0, "nothing blocked")
	T.clean(w)
end

for _, how in ipairs({ { "a rider with Wuber", wuber, T.TESTCHAR }, { "a rider who only whispered", chat, "Dan Miller" } }) do
	for _, s in ipairs({ "queued", "invited", "joined", "summoning", "waiting", "arrived" }) do
		test("skip and gift: " .. how[1] .. ", " .. s .. ": Gift ride is on the small bar and works, and the big button does not change", function()
			local w, d, DR = world()
			local c = how[2](w, d, DR, how[3])
			to(w, d, DR, c, s)
			eq(c.state, s, "control: the state")
			local b = d.env.WuberDriveButton
			if s == "waiting" or s == "arrived" then ok(not (b.plan and b.plan.summon), "control: the next click summons nobody") end
			local title, macro = b.title:GetText(), H.state[b].attrs.macrotext
			local who = DR.SkipTarget()
			ok(who == c, "Skip and Gift are about them: " .. tostring(who and who.name))
			local m = d.env.WuberDriveMini
			m.dirty = true
			d.W.Driver.UpdateMini()
			ok(m:IsVisible() and m.gift:IsVisible(), "Gift ride is on the bar")
			eq(b.title:GetText(), title, "the big button says what it said")
			eq(H.state[b].attrs.macrotext, macro, "and does what it did")
			d:clickOn(m.gift)
			ok(c.gifted == true and DR.Due(c) == 0, "one click: no fare for this ride")
			ok(DR.customers[c.key] == c, "and they are still on the list")
			clean(w)
		end)
	end
end

test("skip and gift: a ride that is paid or over is nobody's to skip or gift", function()
	local w, d, DR = world()
	local c = chat(w, d, DR, "Dan Miller")
	for _, s in ipairs({ "paid", "done" }) do
		c.state = s
		eq(DR.SkipTarget(), nil, s)
		eq(DR.CanSkip(), false, s)
	end
	eq(DR.Skip(false), nil, "nothing happens")
	clean(w)
end)

test("skip and gift: who waits comes first; a double click on Skip takes one rider, never the fare of the ride under way", function()
	local w, d, DR = world()
	local dan = chat(w, d, DR, "Dan Miller")
	to(w, d, DR, dan, "arrived")
	dan.price, dan.paid = 10000, 0
	local eve = chat(w, d, DR, "Eve Long")
	ok(DR.SkipTarget() == eve, "Eve waits")
	ok(DR.Skip(false) == eve, "skipped")
	eq(DR.customers[eve.key], nil, "off the list")
	ok(DR.SkipTarget() == dan, "then it is about Dan, who has arrived")
	eq(DR.Skip(false), nil, "the second click of the double one")
	eq(DR.Skip(true), nil, "with Shift")
	w:advance(5)
	eq(DR.CanSkip(), false, "Dan owes the fare")
	eq(DR.Skip(false), nil, "still not a while later")
	ok(DR.customers[dan.key] == dan and DR.Due(dan) == 10000, "Dan is on the list and owes what he owed")
	eq(DR.BlockEntry and DR.BlockEntry(dan.key), nil, "and is not blocked")
	clean(w)
end)

test("skip and gift: a gifted ride can be skipped once the portal is down, not by the click that skipped another", function()
	local w, d, DR = world()
	local dan = chat(w, d, DR, "Dan Miller")
	to(w, d, DR, dan, "summoning")
	ok(DR.GiftRide(dan), "a gift")
	dan.state = "summoning"
	DR.Button.Refresh()
	ok(DR.SkipTarget() == dan, "control: it is about Dan")
	eq(DR.CanSkip(), false, "the portal is up")
	eq(DR.Skip(false), nil, "nothing")
	local eve = chat(w, d, DR, "Eve Long")
	DR.SetState(dan, "waiting")
	ok(DR.Skip(false) == eve, "Eve is skipped")
	eq(DR.Skip(false), nil, "the double click stops there")
	w:advance(3)
	DR.SetState(dan, "waiting")
	ok(DR.SkipTarget() == dan and DR.CanSkip(), "nothing is owed: Skip may")
	ok(DR.Skip(false) == dan, "and does")
	eq(DR.customers[dan.key], nil, "off the list")
	clean(w)
end)

test("skip and gift: two rides under way: the one summoned last", function()
	local w, d, DR = world()
	local dan, eve = chat(w, d, DR, "Dan Miller"), chat(w, d, DR, "Eve Long")
	dan.castAt, eve.castAt = 200, 100
	dan.state, eve.state = "waiting", "arrived"
	ok(DR.SkipTarget() == dan, "Dan, though Eve came later")
	dan.castAt, eve.castAt = 100, 200
	ok(DR.SkipTarget() == eve, "Eve")
	dan.castAt, eve.castAt = nil, nil
	ok(DR.SkipTarget() == dan, "nothing known of the casts: the first on the list")
	clean(w)
end)
