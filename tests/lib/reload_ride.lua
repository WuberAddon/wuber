-- tests/lib/reload_ride.lua: one whole paid ride by hand, with an update and a /reload in the middle (tests/reload/).
--
-- local Ride = dofile(dir .. "/lib/reload_ride.lua")(T)        (T = the helper table a test file gets)
--   Ride.tests("2.9.0", "rider", "early")                       the tests of one release and one side, a test per moment
--   Ride.play({ from = "2.9.0", who = "rider" | "driver" | "both", at = <moment>, ... })
--
-- Both players run the released code of `from`. At the moment `at` the players in `who` replace the addon's folder and type
-- /reload: this tree's files, without those the game did not know when it started (tests/lib/oldwuber.lua). Then the ride
-- goes on to its end. Every step is a click where the button is drawn, and the click must land on the button that does it
-- (the invisible Request and Cancel buttons, the big button): a dead or missing button stops the ride and the test.
-- Ride.MOMENTS says what each moment is. Everything that must be true at the end is in finish().
-- Other fields, each one a thing nobody knows about the real game (docs/RELOAD-PROOF.md), so both ways are played:
--   trade = "stays"    the server keeps the trade open over the /reload (default: it is closed). The game's own trade window is
--                      not on the screen then: it opens on TRADE_SHOW and TRADE_UPDATE only (71037 TradeFrame.lua:37)
--   channel = "gone"   the /reload ends the driver's channel (default: it goes on)
--   gap = 8            seconds the /reload takes, and what is sent to that window meanwhile is lost (default: none)
--   order = "old"      the game keeps the old file order (default: the new .toc's)
-- and: cancel = true (the rider cancels after the /reload instead), dir / extra (a changed copy: Old.update), after(w, ride) =
-- called right after the /reload, noThanks = true (the driver's thank-you is another test's), quietUpdate = true
-- (whether the restart message comes is not looked at).
return function(T)
local H, ok, eq = T.H, T.ok, T.eq
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local Ride = { Old = Old }
local DRIVER, RIDER = "Anita Lift", "Dana Reed"
local HELPERS = { "Kim Ford", "Lou Grey" }
local HERE, FAR = "Undercity", "Orgrimmar"
local FARE = 5000
local RESTART = "Restart the game to finish updating Wuber."
Ride.RESTART, Ride.DRIVER, Ride.RIDER = RESTART, DRIVER, RIDER

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- the moments, in the order of the ride: name, what it is
Ride.MOMENTS = {
	{ "looking", "the rider's page with the invisible Request button is open, nothing asked yet" },
	{ "asking", "Request was clicked, no answer yet" },
	{ "queued", "the driver has the rider in the queue, not invited" },
	{ "invited", "the driver's invite box is open on the rider's screen, and the rider answers invites by hand" },
	{ "group", "the rider is in the group, no summon yet" },
	{ "portal", "the driver channels, one of two clickers has clicked" },
	{ "box", "the summon box is open on the rider's screen" },
	{ "landed", "the rider has arrived and has not paid" },
	{ "trade", "the trade window is open with the gold in it, nobody has accepted" },
	{ "accepted", "the rider has accepted the trade, the driver has not" },
	{ "paid", "the gold has changed hands, nobody has said thanks" },
}
Ride.AT = {}
for i, m in ipairs(Ride.MOMENTS) do Ride.AT[m[1]] = i end

-- (WUBER_RELOAD_TRACE=1 prints every step)
-- (WUBER_RELOAD_SEED=n plays the same rides with other random numbers: ids, waiting times. The hosted machines have other ones
-- than a PC with the same seed, so a change here is tried with several.)
local SEED = tonumber(os.getenv("WUBER_RELOAD_SEED") or "") or 42
local TRACE = os.getenv("WUBER_RELOAD_TRACE") == "1"

local R = {}
R.__index = R

function R:driver() return self.w:clientOf(DRIVER) end
function R:rider() return self.w:clientOf(RIDER) end
function R:row() local DR = self:driver().W.Drive return DR and DR.customers and DR.customers[key(RIDER)] end
function R:plan() local DR = self:driver().W.Drive local good, p = pcall(DR.Plan) return good and p or nil end
function R:ride() return self:rider().W.ride end
function R:trade() return self:rider().player.trade end

function R:says()
	local ride, row, plan = self:ride(), self:row(), self:plan()
	return ("ride %s, row %s, big button '%s'%s%s; %s"):format(tostring(ride and ride.state), tostring(row and row.state), tostring(plan and plan.title),
		self:trade() and ", trade open" or "", self.reloaded and ", after the /reload" or "", self.step or "?")
end

function R:fail(why) error(("%s (%s)"):format(why, self:says()), 0) end

-- time passes; the restart message is looked for where the player would see it, for 10 s after the /reload
function R:wait(s)
	local w = self.w
	local left = s
	while left > 1e-6 do
		local dt = math.min(0.25, left)
		w:advance(dt)
		left = left - dt
		if self.watch then
			for name in pairs(self.watch) do
				local c = w:clientOf(name)
				if c and not self.restart[name] and #c:findText(RESTART, true, true) > 0 then self.restart[name] = w.time - self.reloadedAt end
			end
			if w.time - self.reloadedAt > 10 then self.watch = nil end
		end
	end
end

function R:waitFor(what, pred, max)
	local t = 0
	while true do
		local v = pred()
		if v then return v end
		if t >= (max or 12) then self:fail("never happened: " .. what) end
		self:wait(0.25)
		t = t + 0.25
	end
end

function R:trace(...)
	if TRACE then print(("%8.2f"):format(self.w.time), ..., self:says()) end
end

-- a click on the big button, where it is drawn; want: a pattern of its title
function R:big(want, max)
	self:waitFor("the big button says '" .. want .. "'", function()
		local p = self:plan()
		local d = self:driver()
		local b = d.env.WuberDriveButton
		return p and tostring(p.title):find(want) and b and H.visible(b)
	end, max)
	local d = self:driver()
	local b = d.env.WuberDriveButton
	self:trace("click: big button")
	local f = d:clickOn(b)
	if f ~= b then self:fail("the click on the big button landed on " .. tostring(f:GetDebugName())) end
end

-- the rider's window is open on the ride (a /reload closes it)
function R:openRide()
	local r = self:rider()
	if not r.W.UI.IsShown() then r.W.UI.Toggle(true) self:wait(2.5) end
	return r
end

-- a click on a text of the rider's window; button: the global name of the invisible button that must take it
function R:click(c, text, button)
	local t = 0
	while #c:findText(text, true) == 0 and t < 3 do self:wait(0.25) t = t + 0.25 end -- (a page draws itself up to a second later)
	if #c:findText(text, true) == 0 then self:fail("no '" .. text .. "' on " .. c.player.name .. "'s screen: " .. table.concat(c:visibleTexts(), " | ")) end
	self:trace("click: " .. text)
	local f = c:clickText(text, { pattern = true })
	if button and (type(f) ~= "table" or f ~= c.env[button]) then
		self:fail("the click on '" .. text .. "' did not land on " .. button .. " but on " .. tostring(type(f) == "table" and f.GetDebugName and f:GetDebugName() or f))
	end
	return f
end

---------------------------------------------------------------------------
-- The update
---------------------------------------------------------------------------

local function secureButtons(c)
	local out = {}
	for _, f in ipairs(c:secureButtons()) do
		local n = f:GetName()
		if n and n:find("^Wuber") then out[n] = true end
	end
	return out
end

function R:update()
	local o, w = self.o, self.w
	self.reloaded, self.reloadedAt, self.watch, self.restart = true, w.time, {}, {}
	local names = o.who == "both" and { RIDER, DRIVER } or { o.who == "rider" and RIDER or DRIVER }
	local missing = 0
	for _, name in ipairs(names) do
		local c = w:clientOf(name)
		local had = secureButtons(c)
		for _, b in ipairs({ "WuberRequestButton", "WuberCancelButton", "WuberDriveButton" }) do ok(had[b], "control: " .. name .. " had " .. b) end
		eq(c.W.VERSION, o.from, "control: " .. name .. " ran the released code until now")
		if c.player.trade and o.trade ~= "stays" then w:tradeCancel(c.player) end
		local trade = c.player.trade
		if o.channel == "gone" and name == DRIVER then w:cancelRitual(DRIVER) end
		local errors = #w.errors
		local n = Old.update(w, c, { from = o.from, order = o.order, dir = o.dir, extra = o.extra, gap = o.gap })
		self.reloadedAt = w.time
		if n.player.trade and (n.player.trade ~= trade or name == RIDER) then self.blind = n.player.trade end
		if #w.errors > errors then self:fail("a file of the new version stopped while it loaded: " .. tostring(w.errors[errors + 1])) end
		self.watch[name] = true
		self.notLoaded = Old.missing(o.from, o.dir, o.extra)
		missing = #self.notLoaded
		if o.order ~= "old" then eq(table.concat(n.notLoaded, ", "), table.concat(self.notLoaded, ", "), "control: exactly the new code files were not loaded") end
		-- the invisible buttons and the big button are made again (they are made at login only: a missing one stays missing)
		local has = secureButtons(n)
		for b in pairs(had) do if not has[b] then self:fail(name .. " has no " .. b .. " after the /reload") end end
	end
	self.missing = missing
	if o.after then o.after(w, self) end
	self:trace("updated")
end

---------------------------------------------------------------------------
-- The ride
---------------------------------------------------------------------------

local STEPS = {}

function STEPS.looking(s)
	local d = s:driver()
	T.openDrive(d)
	T.clickGo(d)
	s:wait(3)
	ok(d.W.Drive.on, "control: the driver is open")
	d.W.Drive.opts().autoInvite = s.o.at ~= "queued"
	local r = s:rider()
	if s.o.at == "invited" then r.W.db.autoAccept = false end
	s:waitFor("the rider sees the driver", function() return r.W.drivers[key(DRIVER)] end)
	T.openConfirm(r, key(DRIVER))
	ok(H.visible(r.env.WuberRequestButton), "control: the invisible Request button lies over Request")
end

function STEPS.asking(s)
	local r = s:rider()
	if s.reloaded then -- (the window is closed: the player opens the driver again)
		s:waitFor("the rider sees the driver again", function() return r.W.drivers[key(DRIVER)] end, 60)
		T.openConfirm(r, key(DRIVER))
	end
	s:click(r, "^Request", "WuberRequestButton")
	eq(s:ride() and s:ride().state, "requesting", "the ride is asked for")
	s.id = s:ride().id
	eq(s:ride().price, FARE, "the fare is the one the rider saw")
end

function STEPS.queued(s)
	s:waitFor("the driver has the rider on the list", function() return s:row() end)
	if s.o.at == "queued" then s:waitFor("the rider reads that the driver accepted", function() return s:ride().state == "accepted" end) end
end

function STEPS.invited(s)
	if s.o.at ~= "invited" then return end
	s:waitFor("the invite box is open", function() return s:rider().popups.PARTY_INVITE end)
	s:wait(0.5)
end

function STEPS.group(s)
	if s.o.at == "invited" then -- (the game does not open its invite box again after a /reload: Wuber's own button has to do it)
		ok(not s:rider().popups.PARTY_INVITE or s.o.who == "driver", "control: the game's invite box is gone with the /reload")
		s:click(s:openRide(), "^Accept invite$")
	end
	if s.o.at == "queued" then
		local d = s:driver()
		T.openDrive(d)
		s:click(d, "^ · in the queue$")
	end
	s:waitFor("the rider is in the driver's group", function()
		local p = s.w:player(RIDER)
		return p.group and p.group == s.w:player(DRIVER).group
	end, 25)
	s:waitFor("both windows know it", function() return s:row() and s:row().state == "joined" and s:ride().state == "ingroup" end)
end

function STEPS.portal(s)
	s:big("^Summon Dana$")
	s:waitFor("the driver channels", function() local rit = s.w.rituals and s.w.rituals[DRIVER] return rit and rit.stage == "channel" end, 4)
	eq(s.w.rituals[DRIVER].target.name, RIDER, "the summon is for the rider")
	s:wait(2)
	ok(s.w:clickPortal(HELPERS[1]), "the first clicker clicks")
end

function STEPS.box(s)
	if s.reloaded and s.o.channel == "gone" then
		s:wait(3)
		STEPS.portal(s)
	end
	s:wait(1)
	ok(s.w:clickPortal(HELPERS[2]), "the second clicker clicks: the portal is still there")
	s:waitFor("the summon box is open", function() return s.w:player(RIDER).pendingSummon end, 4)
	s:waitFor("the rider's ride knows it", function() return s:ride() and s:ride().state == "portal" end, 4)
end

function STEPS.landed(s)
	local r = s:openRide()
	s:click(r, "^Accept summon$")
	s:waitFor("the rider lands", function() return s.w:player(RIDER).zone == HERE end)
	s:waitFor("both windows know it", function() return s:row() and s:row().state == "arrived" and s:ride().state == "arrived" end)
end

local function typeGold(s)
	eq(s.w:typeTradeMoney(s:rider().player, 0, 50, 0) ~= false, true, "the rider types the fare")
	s:wait(0.5)
	local shown = s:driver().W.Drive.trade
	ok(shown and shown.money == FARE, "the driver's Wuber sees the fare in the trade window: " .. tostring(shown and shown.money))
end

function STEPS.trade(s)
	if s.blind and s:trade() == s.blind then -- (no trade window on the reloaded screen: the other one closes his, and it is opened again)
		s:wait(2)
		s.w:tradeCancel(s:driver().player)
	end
	s.blind = nil
	-- the driver's Wuber opens the window by itself; when it does not, the rider does, as players do
	for _ = 1, 60 do if s:trade() then break end s:wait(0.25) end
	s.byHand = not s:trade()
	if s.byHand then ok(s.w:openTrade(s:rider(), s:driver()), "the rider opens the trade") end
	s:trace("trade open by " .. (s.byHand and "hand" or "Wuber"))
	s:wait(0.5)
	typeGold(s)
end

function STEPS.accepted(s)
	if not s:trade() or s.blind then STEPS.trade(s) end
	s.w:tradeAccept(s:rider().player)
	s:wait(0.5)
end

function STEPS.paid(s)
	if not s:trade() or s.blind then STEPS.accepted(s) end
	s:big("^Accept 50s from Dana")
	s:waitFor("the gold changes hands", function() return not s:trade() and s.w:player(RIDER).money == s.purse - FARE end, 5)
	s:waitFor("the driver's list says paid", function() return s:row() and s:row().state == "paid" end, 6)
	s:waitFor("the rider's ride says paid", function() return (s:ride() and s:ride().paid or 0) >= FARE end, 6)
end

local function textsIn(f)
	local out = {}
	for _, x in ipairs({ f:GetRegions() }) do
		if x:GetObjectType() == "FontString" and (x:GetText() or "") ~= "" then out[#out + 1] = x end
	end
	return out
end

-- thanks: the driver's from the big button, the rider's from the Done page
function STEPS.thanks(s)
	if not s.o.noThanks then
		local before = #s.w:whispersTo(RIDER)
		s:big("^Thank")
		s:waitFor("the thank-you whisper", function() return #s.w:whispersTo(RIDER) > before end, 5)
	end
	-- the rider's: five stars on the Done page
	local r = s:openRide()
	local label
	local at = s.w.time
	s:waitFor("the Done page asks for stars", function() label = r:findText("^Tap a star")[1] return label end)
	local x, y = label:GetCenter()
	s:waitFor("the page stands still", function() local x0, y0 = x, y x, y = label:GetCenter() return s.w.time > at and x == x0 and y == y0 end)
	local best
	for _, f in ipairs(r.frames) do -- the five stars are buttons in one row by those words; the last one is the fifth
		local fx, fy = f:GetCenter()
		if fx and H.visible(f) and f:GetObjectType() == "Button" and math.abs(fx - x) < 160 and math.abs(fy - y) < 60 and r:topAt(f) == f and #textsIn(f) == 0 then
			if not best or fx > best:GetCenter() then best = f end
		end
	end
	if not best then s:fail("no star to tap") end
	r:clickOn(best)
	s:wait(1)
end

---------------------------------------------------------------------------
-- What must be true at the end
---------------------------------------------------------------------------

local function rideLines(d)
	local n, log = 0, d.W.db.drive and d.W.db.drive.log
	for _, line in ipairs(log and log.rides or {}) do
		local name = tostring(line):match("^[^,]*,[^,]*,([^,]*),")
		if name and key(name) == key(RIDER) then n = n + 1 end
	end
	return n
end

function R:errors()
	local w = self.w
	for _, c in ipairs(w.clients) do
		for _, e in ipairs(c.W and c.W.errorLog or {}) do
			self:fail("a Lua error in " .. c.player.name .. "'s window: " .. tostring(e.where) .. ": " .. tostring(e.text))
		end
	end
	T.clean(w)
end

function R:message()
	if self.missing > 0 then
		for _, name in ipairs(self.o.who == "both" and { RIDER, DRIVER } or { self.o.who == "rider" and RIDER or DRIVER }) do
			if not self.restart[name] then self:fail(name .. " was never told to restart the game; not loaded: " .. table.concat(self.notLoaded, ", ")) end
		end
	else
		eq(next(self.restart), nil, "nothing is missing: no restart message")
	end
end

function STEPS.finish(s)
	local w = s.w
	if s.watch then s:wait(10.5 - (w.time - s.reloadedAt)) end
	s:errors()
	if not s.o.quietUpdate then s:message() end
	local d, r = s:driver(), s:rider()
	eq(w.trades, 1, "one trade")
	eq(#w.summons, 1, "one summon")
	eq(w:player(RIDER).money, s.purse - FARE, "the rider paid the fare once")
	eq(w:player(DRIVER).money, s.till + FARE, "the driver got it")
	eq(d.W.Drive.Stats().copper, FARE, "the driver's earnings hold the fare once")
	eq(rideLines(d), 1, "the driver's log holds the ride once")
	local trips = 0
	for _, t in ipairs(r.W.db.rides or {}) do
		if t.id == s.id then
			trips = trips + 1
			ok(not t.unpaid, "the rider's trip is not marked unpaid")
			eq(t.price, FARE, "the trip's price")
			eq(t.stars, 5, "the rider's five stars are kept with the trip")
		end
	end
	eq(trips, 1, "the rider's trips hold the ride once")
	local stars = 0
	for _, e in ipairs(w:messages("T", RIDER)) do if e.text:find("~" .. s.id .. "~5", 1, true) then stars = stars + 1 end end
	eq(stars, 1, "the driver was sent the five stars once")
end

local ORDER = { "looking", "asking", "queued", "invited", "group", "portal", "box", "landed", "trade", "accepted", "paid", "thanks", "finish" }

function Ride.play(o)
	local w = T.newWorld({ seed = SEED })
	local s = setmetatable({ o = o, w = w, restart = {} }, R)
	w:addClient(DRIVER, Old.opts(o.from, { spot = HERE, class = "WARLOCK", shards = 10 }))
	w:addClient(RIDER, Old.opts(o.from, { spot = FAR, class = "WARRIOR", money = 200000 }))
	for _, n in ipairs(HELPERS) do w:addBot(n, { spot = HERE, class = "PRIEST" }) end
	T.settle(w)
	w:group({ DRIVER, HELPERS[1], HELPERS[2] })
	s.purse, s.till = w:player(RIDER).money, w:player(DRIVER).money
	assert(Ride.AT[o.at], "no such moment: " .. tostring(o.at))
	for _, step in ipairs(ORDER) do
		s.step = step
		STEPS[step](s)
		s:trace("done")
		if step == o.at then
			s:update()
			if o.cancel then return s:cancelled() end
			if o.inviteLost then s:askAgain() end
		end
	end
	return s
end

-- the invite came while the window was closed and is lost: the ride has to end by itself, and asking again has to work
function R:askAgain()
	self:waitFor("the ride nobody can join any more ends by itself", function() return not self:rider().W.RideActive() end, 120)
	eq(self.w:player(RIDER).money, self.purse, "nothing was paid for it")
	self.w:player(RIDER).pendingInvite = nil -- (the server forgets an invite nobody answers)
	self:waitFor("the driver's list is free of it", function() local c = self:row() return not c or c.state ~= "invited" end, 120)
	STEPS.asking(self)
end

-- the restart message alone: a window of release `from` is updated; when the player sees the message (seconds), or nil
function Ride.restartMessage(o)
	local w = T.newWorld({ seed = SEED })
	local c = w:addClient(RIDER, Old.opts(o.from, { spot = HERE, class = "WARRIOR" }))
	T.settle(w)
	local n = Old.update(w, c, { from = o.from, dir = o.dir, extra = o.extra })
	local at
	for _ = 1, 40 do
		w:advance(0.25)
		if not at and #n:findText(RESTART, true, true) > 0 then at = w.time end
	end
	T.clean(w)
	eq(#n.W.errorLog, 0, "no Lua error")
	return at, n, w
end

-- the rider cancels after the /reload: the ride is over on both sides, nobody is summoned, nothing is paid
function R:cancelled()
	local w = self.w
	self.step = "cancel"
	self:wait(2)
	local r = self:openRide()
	self:click(r, "^Cancel ride$", "WuberCancelButton")
	self:wait(1)
	if r.W.ride and #r:findText("^Yes") > 0 then self:click(r, "^Yes", "WuberCancelButton") end
	self:waitFor("the rider's ride is over", function() local x = r.W.ride return not x or not r.W.RideActive() end)
	self:waitFor("the driver's list lets the rider go", function() local c = self:row() return not c or c.state == "lead" end, 20)
	if self.watch then self:wait(10.5 - (w.time - self.reloadedAt)) end
	self:errors()
	self:message()
	eq(#w.summons, 0, "nobody is summoned")
	eq(w:player(RIDER).money, self.purse, "nothing is paid")
	return self
end

---------------------------------------------------------------------------
-- The tests
---------------------------------------------------------------------------

local red = dofile(T.dir .. "/lib/known_red.lua")(T)
Ride.red = red
local WHO = { rider = "the rider updates", driver = "the driver updates", both = "both update" }

-- (known red, today's addon) the rider answers invites by hand, and the /reload took the game's invite box away (the game shows it
-- on PARTY_INVITE_REQUEST only): the page says "Click Accept invite below" and there is no such button (UI/Rider/Ride.lua
-- invitePending looks for the game's box), so the rider cannot join any more
Ride.NO_INVITE = { fails = "no '^Accept invite$' on", turns = "Wuber has to offer Accept invite after a /reload without the game's box" }

function Ride.name(o)
	return ("reload %s, %s while %s"):format(o.from, WHO[o.who], Ride.MOMENTS[Ride.AT[o.at]][2])
end

-- one test per moment (at: a list of moments, or "early": up to the group, or "late": from the portal on)
function Ride.tests(from, who, at)
	if type(at) == "string" then
		local half = at
		at = {}
		for i, m in ipairs(Ride.MOMENTS) do if (i < Ride.AT.portal) == (half == "early") then at[#at + 1] = m end end
	end
	for _, m in ipairs(at) do
		local o = { from = from, who = who, at = type(m) == "table" and m[1] or m }
		if o.at == "invited" and who ~= "driver" then red(Ride.name(o), Ride.NO_INVITE, function() Ride.play(o) end)
		else T.test(Ride.name(o), function() Ride.play(o) end) end
	end
end

return Ride
end
