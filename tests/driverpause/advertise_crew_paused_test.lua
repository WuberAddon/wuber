-- (the maintainer's decision, 2 Dec) While a driver is open but paused because the crew is not complete, nothing is
-- advertised by itself (the advert reminder is off), so the Advertise pill must not post either: it shows greyed
-- (disabled, like Open while closed with the crew short) with a short tip saying why, and comes back on the moment
-- the crew is complete again. Before, the pill stayed live and a click posted an advert nobody could be served by.
-- The typed "/wuber drive ad" (the same advert, into the chat box) follows the pill.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"
local TIP = "No adverts while your crew is not complete."

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver with BEA and CAL on the crew list, all three in one group, the crew rule on, open
local function setup()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "the crew is complete: open")
	w:advance(1)
	return w, a, DR
end

local function tipText(b)
	local tip = b.wuberTip
	if not tip then return nil end
	local text = tip.text
	if type(text) == "function" then text = text(b) end
	if type(text) == "table" then text = type(text[1]) == "table" and text[1][1] or text[1] end -- (3.0.0: why it is off comes first, alone or over the rest)
	return text
end

-- no Refresh here: the pill must follow the crew state by itself (the roster change redraws the console)
local function console(a)
	return a.W.Driver.ui.console
end

test("advertise crew paused 1: paused for the crew, Advertise is greyed with a tip and a click posts nothing; crew back: live again", function()
	local w, a, DR = setup()
	T.openDrive(a)
	local v = console(a)
	ok(v and v.advert and H.visible(v.advert), "the Advertise pill shows")
	ok(not v.advert.inactive, "control: crew complete, Advertise is live")
	-- a crew member leaves: paused for the crew
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	ok(DR.IsOpen(), "still open")
	v = console(a)
	eq(v.advert.inactive, true, "Advertise is greyed while paused for the crew")
	eq(tipText(v.advert), TIP, "its tip says why")
	eq(a.W.Driver.AdvertTarget("advert"), nil, "no secure advert button lies over it")
	-- the player clicks where the pill is drawn: whatever is on top there gets the click
	a:clickOn(v.advert)
	w:advance(1)
	eq(a.W.db.advertAt, nil, "no advert was posted")
	-- the crew is back: live again at once
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	eq(DR.AutoPauseReason(), nil, "crew back: no pause")
	v = console(a)
	ok(not v.advert.inactive, "Advertise is live again")
	ok(tipText(v.advert) ~= TIP, "and its tip is the usual one")
	eq(a.W.Driver.AdvertTarget("advert"), v.advert, "the secure advert button lies over it again")
	a:clickOn(v.advert)
	w:advance(1)
	ok(a.W.db.advertAt ~= nil, "a click posts the advert again")
	T.clean(w)
end)

test("advertise crew paused 2: the typed /wuber drive ad posts nothing while paused for the crew", function()
	local w, a, DR = setup()
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	a.chatBox = nil
	a:slash("/wuber drive ad")
	w:advance(0.5)
	eq(a.chatBox, nil, "no advert line in the chat box")
	eq(a.W.db.advertAt, nil, "no advert recorded")
	ok(a:said(TIP), "it says why")
	w:join(w:player(ANA), w:player(CAL))
	w:advance(1.5)
	a:slash("/wuber drive ad")
	w:advance(0.5)
	ok(type(a.chatBox) == "string" and a.chatBox ~= "", "crew back: the advert line is in the chat box")
	T.clean(w)
end)
