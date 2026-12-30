-- tests/attacks/fight_pages_test.lua: a page first opened in a fight, the two halves of a request (message and whisper), and a sheet
-- over a button that is stuck in a fight. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local H, eq, ok = T.H, T.eq, T.ok

for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	A.attack("fresh-" .. screen.id, screen.name .. " first opened in a fight: Request asks, Cancel cancels, after the fight both halves go", function()
		C.openedInFight(screen)
	end)
	A.attack("halves-" .. screen.id, screen.name .. ": no request without its whisper out of a fight", function()
		C.bothOrNeither(screen)
	end)
end

local function toastsOf(c)
	local out, real = {}, c.W.UI.Toast
	c.W.UI.Toast = function(t, ...) out[#out + 1] = tostring(t) return real(t, ...) end
	return out
end

A.attack("fresh-go", "the driver's Open button, its page first opened in a fight", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	w:enterCombat(d)
	T.openDrive(d)
	local pill, toasts = d.W.Driver.ui.console.open, toastsOf(d)
	C.saysSoInFight(w, d, pill, toasts)
	A.promise(not d.W.Drive.IsOpen(), "Open stays closed in a fight")
	w:leaveCombat(d)
	w:advance(3)
	d:clickOn(pill)
	w:advance(1)
	A.promise(d.W.Drive.IsOpen(), "after the fight the first click on Open opens")
	T.clean(w)
end)

A.attack("fresh-heard", "the Whisper button of a seller heard in chat, first drawn in a fight", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot("Dan Seller", { class = "WARLOCK" })
	T.settle(w)
	r.W.db.coach, r.W.db.heardSellers = true, true
	w:enterCombat(r)
	r.W.UI.Show("home")
	w:advance(2.5)
	w:chatFrom("Dan Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(3)
	local pill = r.W.UI.state.screens.home.heardPool[1].button
	ok(r:scrollIntoView(pill), "control: the player scrolls to the seller")
	w:advance(1.5)
	local toasts = toastsOf(r)
	C.saysSoInFight(w, r, pill, toasts)
	w:leaveCombat(r)
	w:advance(3)
	r:clickOn(pill)
	w:advance(0.5)
	A.promise(#w:whispersTo("Dan Seller", "macro") == 1, "after the fight the first click whispers the seller")
	T.clean(w)
end)

-- (3.0.0: with nobody online Ride home has a Share button of its own at its foot, "Tell a Warlock". These two cases bring theirs.)
local function driverOnline(r)
	r.W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3, heard = r.env.GetTime() }
end

A.attack("fresh-share", "a Share button, first drawn in a fight", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.coach = true
	w:group({ T.TESTCHAR, "Sly Fox" })
	driverOnline(r)
	w:enterCombat(r)
	r.W.UI.Show("home")
	w:advance(3)
	local tab = r.W.UI.GetTab("Ride")
	local pill = r.W.Theme.Pill(tab, "Share", "dark", 200, 40)
	pill:SetPoint("BOTTOM", tab, "BOTTOM", 0, 20)
	pill:SetFrameLevel(tab:GetFrameLevel() + 50)
	r.W.UI.Share.Register(pill, function() return "My ride took 2 min" end, { label = "Share" })
	r.W.UI.RefreshNow()
	C.saysSoInFight(w, r, pill, toastsOf(r), "Share after combat")
	w:leaveCombat(r)
	w:advance(3)
	r:clickOn(pill)
	w:advance(0.5)
	A.promise(#(w.groupPosts or {}) == 1, "after the fight the first click on Share posts the line")
	T.clean(w)
end)

A.attack("sheet-share", "a sheet with a Share button of its own lies over a page with one", function()
	local w = T.newWorld()
	local r = T.rider(w)
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	local W = r.W
	W.db.coach = true
	w:group({ T.TESTCHAR, "Sly Fox" })
	driverOnline(r)
	W.UI.Show("home")
	w:advance(3)
	local tab = W.UI.GetTab("Ride")
	local function pill(at, y, words)
		local b = W.Theme.Pill(at, "Share", "dark", 200, 40)
		b:SetPoint("BOTTOM", at, "BOTTOM", 0, y)
		b:SetFrameLevel(at:GetFrameLevel() + 5)
		W.UI.Share.Register(b, function() return words end, { label = "Share" })
		return b
	end
	local under = pill(tab, 20, "The page's line")
	W.UI.RefreshNow()
	eq(r:topAt(under), r.env.WuberShareButton, "control: the invisible button lies on the page's Share")
	local sheet = W.Theme.Sheet(tab, 260, "A sheet")
	local own = pill(sheet.body, 90, "The sheet's line")
	sheet:Open()
	w:advance(1)
	W.UI.RefreshNow()
	r:clickOn(under)
	w:advance(0.5)
	A.promise(#(w.groupPosts or {}) == 0, "a click on the sheet over the page's Share posts nothing")
	if not H.visible(sheet) then sheet:Open() w:advance(1) end -- (a click beside its card closes it)
	W.UI.RefreshNow()
	r:clickOn(own)
	w:advance(0.5)
	A.promise(#(w.groupPosts or {}) == 1, "the first click on the sheet's own Share posts")
	A.promise(w.groupPosts[1].text:find("The sheet's line", 1, true), "its own line")
	T.clean(w)
end)

local function report(S) S.r.W.UI.Bug.Open() ok(S.r.W.UI.Bug.Shown(), "control: the sheet is open") end
for _, name in ipairs({ "confirm", "place" }) do
	local screen = SCREENS[name]
	A.attack("sheet-" .. screen.id, "a sheet opens over " .. screen.name .. " while Request is stuck in a fight", function()
		local S = C.scene()
		local b = C.open(S, screen)
		C.sheetCovers(S, b, S.r.env.WuberRequestButton, report)
	end)
end
A.attack("sheet-cancel", "a sheet opens over the page that looks for a driver while Cancel is stuck in a fight", function()
	local S = C.booked(SCREENS.confirm)
	C.sheetCovers(S, S.r.W.UI.state.screens.finding.cancel, S.r.env.WuberCancelButton, report)
end)
