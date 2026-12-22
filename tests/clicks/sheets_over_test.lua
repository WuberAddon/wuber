-- A pop-up sheet or card over a drawn button that has an invisible one on it (attack 5 of the first list: "modal sheets"). The invisible button hangs on UIParent
-- in a higher strata than any sheet of the window, so unless it is put away it takes the click that was meant for the sheet: a summon is
-- asked for, or a message goes out, by a player who pressed "Send". Every sheet the window can open is opened over every invisible button.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local red = dofile(T.dir .. "/lib/known_red.lua")(T)

local function clean(c, when)
	local f = O.faults(c)
	ok(#f == 0, "a click goes to the wrong thing, " .. when .. ": " .. table.concat(f, "; "))
end
-- three looks: at once, as it slides, at rest
local function looks(w, c, when)
	clean(c, when .. " (at once)")
	w:advance(0.15)
	clean(c, when .. " (0.15 s)")
	w:advance(1.2)
	clean(c, when .. " (at rest)")
end

local function raincheck(c)
	c.W.Raincheck.Mine = function()
		return { { id = "rc300", state = "offered", driver = "Anita Lift", cover = 5000, expires = os.time() + 6 * 86400 } }
	end
	return c.W.UI.RaincheckOffer()
end
-- what can lie over the window whatever page it shows: { name, open, close }
local function anywhere(c)
	local UI = c.W.UI
	return {
		{ "Report a bug", UI.Bug.Open, UI.Bug.Close },
		{ "Send feedback", UI.Bug.OpenFeedback, UI.Bug.CloseFeedback },
		{ "Improve Wuber", UI.Bug.OpenImprove, UI.Bug.CloseImprove },
		{ "Raincheck", function() raincheck(c) end, function() UI.state.rcOffer:Close() end },
		{ "Settings", UI.OpenSettings, UI.CloseSettings },
	}
end

local function confirm()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	c.W.db.coach = true
	T.openConfirm(c, "anita lift")
	w:advance(1.5)
	local b, pill = c.env.WuberRequestButton, c.W.UI.state.screens.confirm.request
	local all, got = O.reach(c, pill, b)
	ok(all == 21 and got == 21, "the invisible button lies on Request (" .. got .. " of " .. all .. " points)")
	return w, c, b, pill
end

test("clicks sheets: every sheet over the card's Request button takes its own clicks, and Request works again when it is shut", function()
	local w, c, b, pill = confirm()
	for _, s in ipairs(anywhere(c)) do
		s[2]()
		looks(w, c, s[1] .. " open")
		local r = H.rect(pill)
		c:clickAt(r.l + 6, r.b + r.h / 2) -- (the button's left end: the sheets' own buttons are elsewhere)
		w:advance(0.3)
		eq(#T.msgs(w, "R", T.TESTCHAR), 0, s[1] .. ": a click on it asks nobody for a summon")
		eq(#w.whispers, 0, s[1] .. ": and whispers to nobody")
		s[3]()
		w:advance(1.5)
		if c.W.UI.state.screen ~= "confirm" then T.openConfirm(c, "anita lift") w:advance(1) end
		local all, got = O.reach(c, pill, b)
		ok(all == 21 and got == 21, s[1] .. " shut: Request is whole again (" .. got .. " of " .. all .. ")")
	end
	c:clickOn(pill)
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "and one click asks once")
	eq(#w.whispers, 1, "with one whisper")
	T.clean(w)
end)

local function heard(prep)
	local w = T.newWorld()
	T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.db.heardSellers = true
	c.W.db.coach = true
	if prep then prep(c) end
	c.W.UI.Toggle(true)
	w:advance(2.5)
	for _, n in ipairs({ "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }) do
		w:addBot(n, { class = "WARLOCK" })
		w:chatFrom(n, "WTS summons to Undercity 2g", "CHANNEL", "Trade")
		w:advance(0.5)
	end
	w:advance(3)
	local row = c.W.UI.state.screens.home.heardPool[1]
	ok(c:scrollIntoView(row.button), "the Whisper pill is scrolled in")
	w:advance(1.5)
	if not prep then ok(c.env.WuberHeardButton:IsShown(), "the invisible button is up") end
	return w, c, row
end

test("clicks sheets: every sheet over a heard seller's Whisper button takes its own clicks", function()
	local w, c = heard()
	clean(c, "before")
	local list = anywhere(c)
	list[#list + 1] = { "Trophy shelf", c.W.UI.OpenShelf, function() end }
	for _, s in ipairs(list) do
		s[2]()
		looks(w, c, s[1] .. " open")
		s[3]()
		w:advance(1)
	end
	eq(#w.whispers, 0, "nobody was whispered to")
	T.clean(w)
end)

red("clicks sheets: a login tip over a heard seller's Whisper button takes its own clicks",
	{ fails = "WuberHeardButton takes the click on WuberSheet", turns = "when UI/Secure.lua modalSheetUp knows the tip card" }, function()
	local w, c = heard()
	c.W.Mod("UI.Tips").ShowNow()
	ok(H.visible(c.W.Mod("UI.Tips").Card()), "the tip is up")
	looks(w, c, "the tip up")
	T.clean(w)
end)

red("clicks sheets: the first-open guide over a heard seller's Whisper button takes its own clicks",
	{ fails = "WuberHeardButton takes the click on", turns = "when UI/Secure.lua modalSheetUp knows the first-open guide" }, function()
	local w, c, row = heard(function(c) c.W.db.coach = nil end)
	ok(c.W.UI.state.coaching and H.visible(c.W.UI.state.coach), "the guide is up")
	local r = H.rect(row.button)
	ok(O.isUnder(c:framesAt(r.l + r.w / 2, r.b + r.h / 2)[2] or c:topAt(row.button), c.W.UI.state.coach) or O.isUnder(c:topAt(row.button), c.W.UI.state.coach),
		"the guide lies over the Whisper pill")
	looks(w, c, "the guide up")
	T.clean(w)
end)

-- the Mage's advert goes into a public channel: the worst of these to send by mistake
red("clicks sheets: the one-time \"Have a Warlock friend?\" card over the Mage's advert button: a click on the card posts nothing",
	{ fails = "a click on the card posted an advert", turns = "when UI/Secure.lua modalSheetUp knows the front-door card" }, function()
	local E = dofile(T.dir .. "/eats/lib.lua")(T)
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	m.W.db.coach, m.W.db.sizeAsked = true, true
	m:setBag(5350, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	m.W.UI.Toggle(true)
	w:advance(5)
	local card, pill = m.env.WuberFrontDoorCard, m.W.Eats.AdvertTarget()
	ok(card and H.visible(card), "the card came up by itself")
	ok(pill and H.visible(pill), "the advert pill is drawn under it")
	local r = H.rect(pill)
	local x, y = r.l + r.w / 2, r.b + r.h / 2
	local on = m:framesAt(x, y)
	ok(O.isUnder(on[1], card) or O.isUnder(on[2], card), "the player sees the card there (" .. O.name(on[1]) .. " / " .. O.name(on[2]) .. ")")
	m:clickAt(x, y)
	w:advance(1)
	ok(#(w.chatPosts or {}) == 0, "a click on the card posted an advert: " .. tostring(w.chatPosts and w.chatPosts[1] and w.chatPosts[1].text))
	T.clean(w)
end)

test("clicks sheets: every sheet and page of the Drive tab over the big button and the advert button takes its own clicks", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	W.Driver.AdvertPlan = function() return { channel = "1. General", macro = "/1 [Wuber] Summons to Orgrimmar 50s", text = "[Wuber] Summons to Orgrimmar 50s" } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	W.Driver.SetOnline(true)
	w:advance(1.5)
	local v, advert, big = W.Driver.ui.console, d.env.WuberAdvertButton, d.env.WuberDriveButton
	local function whole(when)
		local all, got = O.reach(d, v.advert, advert)
		ok(all > 0 and got == all, when .. ": the advert button (" .. got .. " of " .. all .. ")")
		all, got = O.reach(d, v.slot, big)
		ok(all == 21 and got == 21, when .. ": the big button (" .. got .. " of " .. all .. ")")
	end
	whole("before")
	for _, name in ipairs({ "sheet", "gflist", "menu", "note", "shift", "demand", "reach", "raidpick", "crew", "customers", "earnings", "messages" }) do
		ok(W.Driver.ShowScreen(name), name .. " opens")
		looks(w, d, name .. " open")
		local s = W.Driver.ui.sheets[name]
		if s and s.frame.open then
			local r = H.rect(v.slot)
			-- the sheet has the screen now: the big button must be out of its way, not behind or over it
			for _, f in ipairs(d:framesAt(r.l + r.w / 2, r.b + r.h / 2)) do ok(f ~= big, name .. ": the big button is still in its slot under the sheet") end
			s.frame:Close(true)
		end
		W.Driver.ShowScreen("console")
		w:advance(1.5)
		whole("after " .. name)
	end
	for _, s in ipairs(anywhere(d)) do
		s[2]()
		looks(w, d, s[1] .. " open")
		s[3]()
		w:advance(1.5)
		whole("after " .. s[1])
	end
	eq(#(w.chatPosts or {}), 0, "no advert was posted")
	T.clean(w)
end)

-- A fight starts: Wuber puts its invisible buttons away at PLAYER_REGEN_DISABLED. When the lock came first (the code's own note in UI/Secure.lua) Request's
-- stays up, can no longer be hidden, and its click still books, whatever lies over the card.
local function lockedFirst()
	local w, c, b, pill = confirm()
	c.player.combat = true
	c:fire("PLAYER_REGEN_DISABLED")
	w:advance(0.5)
	ok(b:IsShown(), "the lock came first: the invisible button is still up")
	return w, c, b, pill
end

test("clicks sheets: in a fight the invisible Request button is away, and the drawn one asks once", function()
	local w, c, b, pill = confirm()
	w:enterCombat(c)
	w:advance(0.5)
	eq(b:IsShown(), false, "put away in time")
	c.W.UI.Bug.Open()
	looks(w, c, "Report a bug open in a fight")
	c.W.UI.Bug.Close()
	w:advance(0.5)
	eq(c:clickOn(pill), pill, "the drawn button takes the click")
	w:advance(1)
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, "one request")
	eq(#w.violations, 0, "nothing blocked")
	T.clean(w)
end)

test("clicks sheets: the lock came first: with Settings, another tab or no window over the place, the invisible button asks nobody", function()
	for _, over in ipairs({
		{ "Settings", function(UI) UI.OpenSettings() end },
		{ "Trips", function(UI) UI.SelectTab("Trips") end },
		{ "the window shut", function(UI) UI.Toggle(false) end },
	}) do
		local w, c, b = lockedFirst()
		over[2](c.W.UI)
		w:advance(1)
		local r = H.rect(b)
		eq(c:clickAt(r.l + r.w / 2, r.b + r.h / 2), b, over[1] .. ": the click still falls on the invisible button")
		w:advance(1)
		eq(#T.msgs(w, "R", T.TESTCHAR), 0, over[1] .. ": it asks nobody")
		eq(#w.whispers, 0, over[1] .. ": no whisper")
		eq(#w.violations, 0, over[1] .. ": nothing blocked")
		T.clean(w)
	end
end)

red("clicks sheets: the lock came first: a click on a sheet over the card does not ask for a summon",
	{ fails = "a click on Report a bug asked for a summon", turns = "when UI/Secure.lua combatRequest refuses while modalSheetUp()" }, function()
	local w, c, b = lockedFirst()
	c.W.UI.Bug.Open()
	w:advance(1)
	ok(c.W.UI.Bug.Shown(), "the sheet is open")
	local r = H.rect(b)
	local x, y = r.l + r.w / 2, r.b + r.h / 2
	ok(tostring(O.name(c:framesAt(x, y)[2])):find("WuberSheet", 1, true), "the player sees the sheet there")
	c:clickAt(x, y)
	w:advance(1)
	eq(#w.whispers, 0, "no whisper")
	ok(#T.msgs(w, "R", T.TESTCHAR) == 0, "a click on Report a bug asked for a summon")
	T.clean(w)
end)
