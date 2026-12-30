-- One scene for each of Wuber's invisible buttons, as a player gets there, and every sheet and card that can lie over the window. For the click tests in
-- tests/clicks/:   local C = assert(loadfile(T.dir .. "/lib/click_scenes.lua"))(T)
--   C.languageTests(lang, locale)   registers a test for every button in that language
--   C.BUTTONS[<global name of the invisible button>] = { { what the player sees, function(opts) ... end }, ... }
--     the function returns S: S.w the world, S.c the client, S.b the invisible button, S.pill the drawn one it lies on (checked at every point).
--     opts: {} or C.language("deDE"), a player with that language and the words measured with the game's own fonts.
--   C.state(S)     all that a click on any of these buttons can do, as one line: the same line before and after means the click did nothing
--   C.anywhere(c)  what can lie over the window on every page: { name, open, close, anytime = it opens in a fight and beside the world map too }
--   C.looks(w, c, when)   no click goes to the wrong thing (O.faults): at once, as it slides, at rest
--   C.clickSheet(S, when) the player clicks the sheet where the drawn button was, beside the sheet's own buttons if there is room: C.state stays as it was
-- tests/clicks/sheets_every_button_test.lua makes sure that no name in O.NAMES (tests/lib/overlays.lua) is without a scene.
local T = ...
local H, ok = T.H, T.ok
local O = dofile(T.dir .. "/lib/overlays.lua")
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local RIDE = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local PAGES = dofile(T.dir .. "/attacks/screens.lua")(T)
local C = { language = RIDE.language }

function C.anywhere(c)
	local UI = c.W.UI
	local function bug(name, open, close, shown)
		return { name, function()
			open()
			ok(shown() == true, name .. " is open")
		end, close, anytime = true }
	end
	return {
		bug("Report a bug", UI.Bug.Open, UI.Bug.Close, UI.Bug.Shown),
		bug("Send feedback", UI.Bug.OpenFeedback, UI.Bug.CloseFeedback, UI.Bug.FeedbackShown),
		bug("Improve Wuber", UI.Bug.OpenImprove, UI.Bug.CloseImprove, UI.Bug.ImproveShown),
		bug("Network report", UI.Bug.OpenNetReport, UI.Bug.CloseNetReport, UI.Bug.NetReportShown),
		-- a card in the window that no list of sheets names: it lies over the page, and the page stays what it is
		{ "A card", function()
			local win = UI.state.win
			if not win.testCard then
				local holder = c.env.CreateFrame("Frame", nil, win)
				holder:SetFrameStrata("FULLSCREEN_DIALOG")
				holder:SetFrameLevel(400)
				holder:SetAllPoints(win)
				win.testCard = c.W.Theme.Sheet(holder, 200, "A card", { head = UI.HEAD_H })
			end
			win.testCard:Open()
			ok(H.visible(win.testCard), "the card is open")
		end, function() UI.state.win.testCard:Close() end },
		-- (3.0.0: its first row, Bug report, is as wide as the page: the click that shows that nothing goes through it may open that sheet)
		{ "Settings", function() UI.OpenSettings() ok(UI.state.settingsOpen, "Settings is open") end, function() UI.Bug.Close(true) UI.CloseSettings() end, anytime = true },
	}
end

function C.clean(c, when)
	local f = O.faults(c)
	ok(#f == 0, when .. ", a click goes to the wrong thing: " .. table.concat(f, "; "))
end
function C.looks(w, c, when)
	C.clean(c, when .. " (at once)")
	w:advance(0.15)
	C.clean(c, when .. " (0.15 s)")
	w:advance(1.2)
	C.clean(c, when .. " (at rest)")
end

-- The sheet is what the player sees over drawn frame `f`: at every point, what lies on top there belongs to it (an invisible button above it is C.clean's business)
function C.sheetSeen(c, f, when, ...)
	local skip = { ... }
	for _, p in ipairs(O.points(f)) do
		local on
		for _, h in ipairs(c:framesAt(p[1], p[2])) do
			local b = false
			for _, s in ipairs(skip) do b = b or s == h end
			if not b then on = h break end
		end
		ok(O.name(on):find("WuberSheet", 1, true), when .. ", the sheet is not what the player sees: " .. O.name(on) .. " lies there")
	end
end

function C.clickSheet(S, when)
	local spot
	local points = O.points(S.b)
	for _, p in ipairs(points) do
		for _, f in ipairs(S.c:framesAt(p[1], p[2])) do
			if f ~= S.b then -- (what the player sees there; the invisible button itself may be on top: that is the fault looked for)
				if not spot and H.state[f].otype ~= "Button" then spot = p end
				break
			end
		end
	end
	spot = spot or points[1] -- (a wide button of the sheet covers it all: none of them does what C.state looks at)
	local before = C.state(S)
	S.c:clickAt(spot[1], spot[2])
	S.w:advance(0.5)
	local after = C.state(S)
	ok(after == before, when .. ", a click on it did something. Before: " .. before .. ". After: " .. after)
end

function C.state(S)
	local w, c = S.w, S.c
	local W, p = c.W, c.player
	local ride = W.ride
	local asked = 0
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBER" and e.from == p.name then
			local kind = T.fields(e)[1]
			if kind == "R" or kind == "C" then asked = asked + 1 end
		end
	end
	return table.concat({
		"ride " .. tostring(ride and ride.id) .. " " .. tostring(ride and ride.state), "requests and cancels " .. asked, "whispers " .. #w.whispers,
		"public posts " .. #(w.chatPosts or {}), "group posts " .. #(w.groupPosts or {}), "guild lines " .. #(w.guildPosts or {}),
		"target " .. tostring(p.target and p.target.name), "driver open " .. tostring(W.Drive.IsOpen()), "group of " .. (p.group and #p.group.members or 0),
		"scroll hop " .. tostring(W.scrollHop and W.scrollHop.state), "macro " .. tostring(H.state[S.b].attrs.macrotext),
		"blocked " .. #w.violations,
	}, ", ")
end

local function ready(w, c, name, pill)
	local S = { w = w, c = c, b = c.env[name], pill = pill }
	ok(S.b and H.visible(S.b), name .. " is up")
	ok(pill and H.visible(pill), name .. ": its drawn button shows")
	local all, got = O.reach(c, pill, S.b)
	ok(all == O.ALL and got == O.ALL, name .. " lies on its drawn button (" .. got .. " of " .. all .. " points)")
	return S
end
local function calm(c) c.W.db.coach, c.W.db.sizeAsked = true, true c.W.Char().wizard = true c.W.Char().frontDoor = true end

-- a rider on the card of the only driver
local function card(opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR, { locale = opts.locale, languageOn = opts.languageOn })
	T.settle(w)
	T.goOnline(d)
	calm(c)
	T.openConfirm(c, "anita lift")
	w:advance(1.5)
	return w, c, d
end
-- a rider who asked a driver; `yes`: the driver said yes
local function asked(opts, yes)
	local S = RIDE.booked(PAGES.confirm, { locale = opts.locale, languageOn = opts.languageOn })
	calm(S.r)
	if yes then RIDE.accepted(S) end
	S.w:advance(1.5)
	return S.w, S.r
end

local function drive(opts, open)
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Orgrimmar", locale = opts.locale, languageOn = opts.languageOn })
	T.settle(w)
	calm(c)
	local W = c.W
	W.Driver.AdvertPlan = function() return { channel = "1. General", macro = "/1 [Wuber] Summons to Orgrimmar 50s", text = "[Wuber] Summons to Orgrimmar 50s" } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	if open then W.Driver.SetOnline(true) w:advance(1.5) end
	return w, c, W.Driver.ui.console
end
C.drive = drive

-- a rider on Home with four sellers heard in chat (a list longer than its view), the first one's Whisper pill scrolled in
C.SELLERS = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller" }
-- (as many as it takes for the edge of the list to cut a Whisper pill at some notches, in every language)
C.SIX_SELLERS = { "Dan Seller", "Bea Seller", "Cal Seller", "Eve Seller", "Fox Seller", "Gus Seller" }
function C.heard(opts)
	local w = T.newWorld()
	T.driver(w, T.ANITA)
	local c = T.rider(w, T.TESTCHAR, { locale = opts.locale, languageOn = opts.languageOn })
	T.settle(w)
	calm(c)
	c.W.db.heardSellers = true
	local sellers = opts.sellers or C.SELLERS
	for _, n in ipairs(sellers) do w:addBot(n, { class = "WARLOCK" }) end
	if opts.prep then opts.prep(c) end
	c.W.UI.Toggle(true)
	w:advance(2.5)
	for _, n in ipairs(sellers) do w:chatFrom(n, "WTS summons to Undercity 2g", "CHANNEL", "Trade") w:advance(0.5) end
	w:advance(3)
	local s = c.W.UI.state.screens.home
	ok(s.heardPool and s.heardPool[#sellers] and s.heardPool[#sellers]:IsShown(), "all " .. #sellers .. " sellers are listed")
	ok(c:scrollIntoView(s.heardPool[1].button), "the first Whisper pill can be scrolled in")
	w:advance(1.5)
	return w, c, s
end

-- a Mage who delivers, on the page of Wuber Eats ("Advertise deliveries" is pinned at its foot)
function C.mage(opts)
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, { locale = opts.locale, languageOn = opts.languageOn })
	T.settle(w)
	calm(m)
	if opts.frontDoor then m.W.Char().frontDoor = nil end
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	m.W.Eats.OpenMage()
	w:advance(4)
	local pill = m.W.Eats.AdvertTarget()
	ok(pill and H.visible(pill), "the Advertise deliveries pill is drawn")
	return w, m, pill, m.W.Mod("UI.Eats.Card").page.frame
end

C.BUTTONS = {
	WuberRequestButton = { { "Request on a driver's card", function(opts)
		local w, c = card(opts)
		return ready(w, c, "WuberRequestButton", c.W.UI.state.screens.confirm.request)
	end } },
	WuberCancelButton = {
		{ "Cancel while a driver is looked for", function(opts)
			local w, c = asked(opts)
			return ready(w, c, "WuberCancelButton", c.W.UI.state.screens.finding.cancel)
		end },
		{ "Cancel on the ride's page", function(opts)
			local w, c = asked(opts, true)
			return ready(w, c, "WuberCancelButton", c.W.UI.state.screens.found.cancel)
		end },
	},
	WuberGoButton = { { "Open on the Drive tab", function(opts)
		local w, c, v = drive(opts)
		return ready(w, c, "WuberGoButton", v.open)
	end } },
	WuberAdvertButton = { { "Advertise on the Drive tab", function(opts)
		local w, c, v = drive(opts, true)
		return ready(w, c, "WuberAdvertButton", v.advert)
	end } },
	WuberScrollKickButton = { { "Kick & Block on the Drive tab", function(opts)
		local w, c, v = drive(opts, true)
		w:addBot("Castmage", { class = "MAGE", spot = "Orgrimmar" })
		w:group({ T.ANITA, "Castmage" })
		c.W.Drive.scrollAbuse["castmage"] = { key = "castmage", name = "Castmage", status = "casting scroll", kickPending = true, hopFeeDue = 5000, at = w.now }
		c.W.Driver.RefreshNow()
		w:advance(1.5)
		local pill = c.W.Driver.ScrollKickTarget()
		if not pill then for _ = 1, 6 do c:wheelOn(v.scroll, -1) w:advance(0.6) pill = pill or c.W.Driver.ScrollKickTarget() end end
		return ready(w, c, "WuberScrollKickButton", pill)
	end } },
	WuberHeardButton = { { "Whisper beside a heard seller", function(opts)
		local w, c, s = C.heard(opts)
		return ready(w, c, "WuberHeardButton", s.heardPool[1].button)
	end } },
	WuberShareButton = { { "Tell a Warlock on an empty Home", function(opts)
		local w = T.newWorld()
		local c = T.rider(w, T.TESTCHAR, { locale = opts.locale, languageOn = opts.languageOn })
		c.player.guild = "Night Owls"
		T.settle(w)
		calm(c)
		c.W.UI.Toggle(true)
		w:advance(3)
		local pill = c.W.UI.state.screens.home.tell
		ok(H.visible(pill), "Tell a Warlock is drawn")
		c:scrollIntoView(pill)
		w:advance(1.5)
		return ready(w, c, "WuberShareButton", pill)
	end } },
	WuberScrollHopButton = { { "Hop with Scroll on Home", function(opts)
		local w = T.newWorld()
		local on = { name = "the scroll hop's switch, off in the addon", edits = { { file = "Core/Base.lua", find = "W.SCROLL_HOP_ON = false", put = "W.SCROLL_HOP_ON = true" } } }
		local c = A.with(on, function() return E.mage(w, T.ALICE, { locale = opts.locale, languageOn = opts.languageOn }) end)
		T.settle(w)
		calm(c)
		c.env.IsResting = function() return true end
		c:setBag(213548, 1)
		c.W.scrollHop = { driver = "Bob", driverKey = "bob", fee = 5000, state = "accepted", rideId = "hopAAA" }
		c.W.UI.Toggle(true)
		w:advance(3)
		local pill
		for _ = 1, 8 do
			pill = c.W.Mod("UI.Rider.ScrollHop").Target()
			if pill then break end
			c:wheelOn(c.W.UI.state.screens.home.clip, -1)
			w:advance(0.6)
		end
		w:advance(1)
		return ready(w, c, "WuberScrollHopButton", pill)
	end } },
	WuberEatsAdvertButton = { { "Advertise deliveries on a Mage's page", function(opts)
		local w, m, pill, clip = C.mage(opts)
		local r, k = H.rect(pill), H.rect(clip)
		ok(r.b >= k.b and r.b + r.h <= k.b + k.h, "the pill is wholly on the page")
		return ready(w, m, "WuberEatsAdvertButton", pill)
	end } },
	WuberEatsTargetButton = { { "Target <buyer> on a Mage's page", function(opts)
		local w, m = E.accepted({ mageOpts = opts })
		calm(m)
		m.W.Eats.OpenMage()
		w:advance(4)
		local pill = m.W.Eats.TargetPill()
		ok(pill, "Target <buyer> is drawn")
		return ready(w, m, "WuberEatsTargetButton", pill)
	end } },
}

-- For every button, a player with that language (tests/clicks/german_test.lua, russian_test.lua): the longest words, so drawn buttons in other places and of other sizes.
-- Each invisible button still lies on its drawn one at every point, and a sheet still sends it away.
function C.languageTests(lang, locale)
	for _, name in ipairs(O.NAMES) do
		for _, scene in ipairs(C.BUTTONS[name]) do
			T.test("clicks languages: " .. lang .. ": " .. scene[1] .. ": the invisible button lies on it, and goes away for a sheet", function()
				local S = scene[2](C.language(locale))
				C.clean(S.c, "before")
				local sheet = C.anywhere(S.c)[2] -- (the smallest sheet: laying the report's long text out with the game's own fonts takes seconds)
				T.eq(sheet[1], "Send feedback", "the sheet")
				sheet[2]()
				S.w:advance(1)
				T.eq(H.visible(S.b), false, "the invisible button is away while the sheet is open")
				C.clean(S.c, "Send feedback open")
				C.clickSheet(S, "Send feedback open")
				T.clean(S.w)
			end)
		end
	end
end

return C
