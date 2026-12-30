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
--   deaf = true        and among it was the rider's request message: the driver's Wuber has only the chat whisper, and drives him as
--                      it drives a rider without Wuber
--   inviteAgain = true the server sends a waiting invite again to the new window (default: the invite box does not come back)
--   order = "old"      the game keeps the old file order (default: the new .toc's)
-- and: cancel = true (the rider cancels after the /reload instead), closes = true (at = "queued": the driver closes instead),
-- quiet = 600 (nobody touches anything for so many seconds, and there the test ends), dir / extra (a changed copy: Old.update), after(w, ride) =
-- called right after the /reload, noThanks = true (the driver's thank-you is another test's), quietUpdate = true
-- (whether the restart message comes is not looked at), restart = true (some seconds after the /reload the player does what the
-- message says: out of the game and in again, with every file), fight = true (the /reload comes in a fight, which ends 3 s later), "later" (it
-- starts when the new window is up and Request lies ready, and Request is clicked in it; leaves = true: a card leaves the screen as it starts) or
-- "ask" / "cancel" (and Request / Cancel is clicked while it goes on), lang = "deDE" (the game speaks German: this tree's screens are
-- read in German, a released pack's stay English, it holds no language files), advert = "due" | "recent" (at = "closed"),
-- fare = 5000 (the driver's price in copper: under 1g the ride ends at it, and the updated driver's own price is 1g from then on).
return function(T)
local H, ok, eq = T.H, T.ok, T.eq
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local Ride = { Old = Old }
local DRIVER, RIDER = "Anita Lift", "Dana Reed"
local HELPERS = { "Kim Ford", "Lou Grey" }
local HERE, FAR = "Undercity", "Orgrimmar"
local OWN_FARE = 16500 -- (not the price a new driver starts with: a price lost on the way would show; 1g or more, which stays as it is)
local FARE = OWN_FARE -- (of the ride being played: Ride.play)
local RESTART = "Restart the game to finish updating Wuber."
Ride.RESTART, Ride.DRIVER, Ride.RIDER = RESTART, DRIVER, RIDER
-- what each player had set in his Wuber, none of it as it comes: all of it must be there at the end
local SET = {
	[DRIVER] = { db = { minimapAngle = 77, timeValue = 250000, tipsOn = false }, char = { price = FARE }, opts = { adEvery = 25, inviteCap = 11 } },
	[RIDER] = { db = { minimapAngle = 123, timeValue = 340000, thankText = "Cheers {driver}, see you!", heardSellers = false }, char = {}, opts = {} },
}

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
	{ "onway", "the rider has accepted the summon and is on the way" },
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
Ride.AT.closed = 0 -- (not a moment of the ride: the driver has not opened yet, tests/reload/open_test.lua)
local CLOSED = "the driver is closed"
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

-- the words a window shows for one of Wuber's texts, as a pattern: its own language, and "%s" is what is given (or a capture)
local function esc(x) return (x:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local function words(c, text, ...)
	local own = c.W.L and c.W.L[text] or text
	local given, i = { ... }, 0
	return (esc(own):gsub("%%%%s", function() i = i + 1 return given[i] and (esc(given[i]):gsub("%%", "%%%%")) or "(.-)" end))
end
local function line(c, text, ...) return "^" .. words(c, text, ...) .. "$" end
-- the button that asks for the ride: "Summon me", and "Request summon" in a Wuber older than 3.0
local function askWords(c)
	local old = words(c, "Request summon")
	return #c:findText("^" .. old) > 0 and old or words(c, "Summon me")
end

-- the fare as the windows write it: "1g 65s", "50s"
local function fareWords()
	local g, sil = math.floor(FARE / 10000), math.floor(FARE % 10000 / 100)
	return (g > 0 and g .. "g" or "") .. (g > 0 and sil > 0 and " " or "") .. (sil > 0 and sil .. "s" or "")
end
-- "65s", "1g 20s" -> copper
local function copper(text)
	local n, any = 0, false
	for num, unit in tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("([%d%.,]+)%s*([gsc])") do
		n, any = n + tonumber((num:gsub(",", "."))) * (unit == "g" and 10000 or unit == "s" and 100 or 1), true
	end
	return any and math.floor(n + 0.5) or nil
end

-- can the player see this button at all? It has a word, a plain colour, or a picture the running game knows (client.unseen: the
-- pictures it does not, tests/harness.lua H.checkFile)
local function drawn(c, f)
	local pictures, lost = 0, {}
	local function look(x)
		for _, g in ipairs({ x:GetRegions() }) do
			if g:IsVisible() and (g:GetEffectiveAlpha() or 1) > 0.05 then
				if g:GetObjectType() == "FontString" then if (g:GetText() or "") ~= "" then return true end
				elseif g:GetObjectType() == "Texture" then
					local path = H.state[g].texture
					local name = type(path) == "string" and path:gsub("\\", "/"):lower():match("^interface/addons/wuber/(.+)$")
					if name and c.unseen and c.unseen[name] then lost[#lost + 1] = name
					elseif path ~= nil or H.state[g].atlas or H.state[g].color then pictures = pictures + 1 end
				end
			end
		end
		for _, ch in ipairs({ x:GetChildren() }) do if ch:IsVisible() and look(ch) then return true end end
	end
	if look(f) then return true end
	return #lost == 0 or pictures > 0, table.concat(lost, ", ")
end
Ride.drawn = drawn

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
				if c and not self.restart[name] and #c:findText(c.W.L[RESTART], true, true) > 0 then self.restart[name] = w.time - self.reloadedAt end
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

-- a click on the big button, where it is drawn; want: its title, as Wuber writes it ("Summon %s", "Dana")
function R:big(title, ...)
	local max = 12
	local want = words(self:driver(), title, ...)
	want = "^" .. want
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

-- the rider finds the driver as a player does: Home, and a click on the driver's card where it is drawn; the driver's page with
-- Request must come up
function R:findDriver()
	local r = self:rider()
	self:waitFor("the rider's Wuber knows the driver", function() return r.W.drivers[key(DRIVER)] end, 60)
	self:openRide()
	if r.W.UI.state.screen ~= "home" then r.W.UI.Show("home") self:wait(1) end
	self:waitFor("the driver's card is on Home", function() return #r:findText("^" .. DRIVER) > 0 end, 10)
	self:trace("click: the driver's card")
	r:clickText("^" .. DRIVER, { pattern = true })
	local ask
	for _ = 1, 16 do ask = "^" .. askWords(r) if #r:findText(ask) > 0 then break end self:wait(0.25) end
	if #r:findText(ask) == 0 then self:fail("the click on the driver's card did not open the driver's page: " .. table.concat(r:visibleTexts(), " | ")) end
	eq(copper(r:findText(ask)[1]:GetText()), FARE, "the fare on the Request button")
	if not r.player.combat then self:waitFor("the invisible Request button lies over Request", function() return H.visible(r.env.WuberRequestButton) end, 4) end
end

-- whether a toast that came up since `from` says this (it fades in: in its first moment nobody sees it yet)
local function toast(c, text, from)
	local UI = c.W.UI
	for _, t in ipairs(UI and type(UI.ToastFrames) == "function" and UI.ToastFrames() or {}) do
		if type(t.message) == "string" and t.message:find(text) and (t.at or 0) >= from then return true end
	end
	return false
end

-- a click on a text of the rider's window; button: the global name of the invisible button that must take it
function R:click(c, text, button)
	local t = 0
	while #c:findText(text, true) == 0 and t < 3 do self:wait(0.25) t = t + 0.25 end -- (a page draws itself up to a second later)
	if #c:findText(text, true) == 0 then self:fail("no '" .. text .. "' on " .. c.player.name .. "'s screen: " .. table.concat(c:visibleTexts(), " | ")) end
	self:trace("click: " .. text)
	-- (3.0.0) a button that changed less than half a second ago says "One moment - click again" and does nothing: the player reads it and
	-- clicks again, once
	local again = words(c, "One moment - click again")
	local said, from = #c:findText(again, true) > 0, c.env.GetTime()
	local f = c:clickText(text, { pattern = true })
	if not said and #c:findText(again, true) > 0 or toast(c, again, from) then
		self:wait(0.75)
		self:trace("click again: " .. text)
		f = c:clickText(text, { pattern = true })
	end
	if button and (type(f) ~= "table" or f ~= c.env[button]) then
		self:fail("the click on '" .. text .. "' did not land on " .. button .. " but on " .. tostring(type(f) == "table" and f.GetDebugName and f:GetDebugName() or f))
	end
	return f
end

-- the whispers the rider's own click sent to the driver, since `from` (a number of whispers before): exactly these words, once
function R:whispered(from, what, ...)
	local got = {}
	for i = from + 1, #self.w.whispers do
		local x = self.w.whispers[i]
		if x.from == RIDER then got[#got + 1] = x end
	end
	if #got ~= 1 then self:fail(what .. ": the click has to send one whisper to the driver, it sent " .. #got) end
	eq(got[1].to, DRIVER, what .. " goes to the driver")
	eq(got[1].how, "macro", what .. " is sent by the click itself")
	for _, must in ipairs({ ... }) do
		if not got[1].text:find(must, 1, true) then self:fail(what .. " does not say '" .. must .. "': " .. got[1].text) end
	end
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

local BUTTONS = { "WuberRequestButton", "WuberCancelButton", "WuberDriveButton" }

-- every single value that was saved is in the new window's saved data, as it was; what is missing or different, as lines
-- (the driver's list is read once and dropped, savedAt and orderLast are clocks, newsSeen is this version from now on)
local MOVES = { queue = true, newsSeen = true, savedAt = true, orderLast = true }
local GOES_ON = { state = true, stage = true, changed = true, stageSeen = true } -- (gap: the ride went on while there was no window)
-- (3.0.0) a character's own price under 1g, the least that can be set now, is 1g from the first login on
local function raised(k, v, n, path) return k == "price" and path:find("%.chars%.[^%.]+$") ~= nil and v < 10000 and n == 10000 end
-- (3.0.0) twelve invites a minute: 8 was the default before, and no page ever offered another number
local function moreInvites(k, v, n) return k == "inviteCap" and v == 8 and n == 12 end
-- (3.0.0) "Remove riders after the thanks": the old default, "When full", is "At once" from the first login on; only once, and "Off" stays
-- (3.0.2) the shift timer is gone: the minutes chosen on its button are cleared at login
local function noTimer(k, n, path) return k == "shiftMinutes" and n == nil and path:find("%.chars%.[^%.]+$") ~= nil end
local firstTime -- (what was saved comes from a Wuber that had not done that yet)
local function atOnce(k, v, n, opts) return firstTime and k == "kickNow" and v == false and n == true and opts.kickAfter ~= false end
local ONE_SESSION = { keepFreeSince = true } -- (Net/Base.lua: when this login first looked for a free channel number; a new login looks anew)
local function lostValues(was, now, path, out, gap)
	if type(was.drive) == "table" then firstTime = was.drive.removeV == nil end
	for k, v in pairs(was) do
		local log = k == "log" and path:find("saved data$") -- (3.0.0, Core/Log.lua: what happened lately, for a bug report; it is written on)
		if not MOVES[k] and not log and not (gap and GOES_ON[k] and path:find("%.ride$")) then
			local at = path .. "." .. tostring(k)
			local n = type(now) == "table" and now[k] or nil
			if type(v) == "table" then lostValues(v, n, at, out, gap)
			elseif n ~= v and not (type(now) == "table" and now[k] == v) and not raised(k, v, n, path) and not moreInvites(k, v, n) and not noTimer(k, n, path) and not atOnce(k, v, n, was) then out[#out + 1] = ("%s was %s and is %s"):format(at, tostring(v), tostring(n)) end
		end
	end
	return out
end

function R:who() if self.o.who == "nobody" then return {} end return self.o.who == "both" and { RIDER, DRIVER } or { self.o.who == "rider" and RIDER or DRIVER } end

-- the invisible buttons and the big button are made again (they are made at login only: a missing one stays missing)
function R:hasButtons(name, had)
	local has = secureButtons(self.w:clientOf(name))
	for b in pairs(had) do if not has[b] then self:fail(name .. " has no " .. b .. " after the /reload") end end
end

function R:update()
	local o, w = self.o, self.w
	self:errors() -- (the released code's own, in the window that closes now)
	self.reloaded, self.reloadedAt, self.watch, self.restart = true, w.time, {}, {}
	local missing = 0
	local hadOf = {}
	for _, name in ipairs(self:who()) do
		local c = w:clientOf(name)
		local had = secureButtons(c)
		hadOf[name] = had
		for _, b in ipairs(BUTTONS) do ok(had[b], "control: " .. name .. " had " .. b) end
		eq(c.W.VERSION, o.from, "control: " .. name .. " ran the released code until now")
		if o.fight and o.fight ~= "later" then w:enterCombat(c) end
		if c.player.trade and o.trade ~= "stays" then w:tradeCancel(c.player) end
		local trade = c.player.trade
		if o.channel == "gone" and name == DRIVER then w:cancelRitual(DRIVER) end
		local errors = #w.errors
		local was = Old.throughDisk(rawget(c.env, "WuberDB"))
		local n = Old.update(w, c, { from = o.from, order = o.order, dir = o.dir, extra = o.extra, gap = o.gap })
		self.reloadedAt = w.time
		if n.player.trade and (n.player.trade ~= trade or name == RIDER) then self.blind = n.player.trade end
		if #w.errors > errors then self:fail("a file of the new version stopped while it loaded: " .. tostring(w.errors[errors + 1])) end
		local lost = lostValues(was, n.W.db, name .. "'s saved data", {}, o.gap)
		if #lost > 0 then self:fail("the update lost what was saved: " .. table.concat(lost, "; ", 1, math.min(5, #lost))) end
		self.watch[name] = true
		self.notLoaded = Old.missing(o.from, o.dir, o.extra)
		missing = #self.notLoaded
		if o.order ~= "old" then eq(table.concat(n.notLoaded, ", "), table.concat(self.notLoaded, ", "), "control: exactly the new code files were not loaded") end
		if not o.fight or o.fight == "later" then self:hasButtons(name, had) end
		if o.inviteAgain then ok(w:showInvite(n.player), "control: an invite was waiting") end
	end
	self.missing = missing
	self:trace("updated")
	self:wait(0.5) -- (no hand is on a button sooner)
	if o.fight then self:fought(hadOf) end
	if o.after then o.after(w, self) end
	if o.restart then self:restartGame() end
end

-- the card of the week beside the window: it leaves the screen when a fight starts. -> the card
function R:weekCard()
	local Weekly = self:rider().W.Mod("UI.Weekly")
	ok(Weekly.Show("last", { week = { rides = 12, saved = 5400, spent = 20000, topDriver = DRIVER, topCount = 3, medals = { "first" }, summons = 0,
		riders = 0, earned = 0, about = true }, rank = {} }, false), "control: the card of the week opens")
	self:wait(0.5)
	ok(H.visible(Weekly.Card()) and H.visible(self:rider().env.WuberRequestButton), "control: the card is up, and not over Request")
	return Weekly.Card()
end

-- the fight the /reload came in goes on for some seconds and ends: only then can a secure button be made
function R:fought(hadOf)
	local w = self.w
	self:wait(3)
	if self.o.fight == "ask" or self.o.fight == "later" then
		local before = #w.whispers
		self:findDriver()
		local later, r = self.o.fight == "later", self:rider()
		local sentBefore = #w:messages("R", RIDER)
		if later then -- (the new window has made its buttons, Request is ready, and a fight starts)
			local request = r.env.WuberRequestButton
			ok(H.visible(request), "control: the invisible Request button is laid before the fight")
			local card = self.o.leaves and self:weekCard()
			w:enterCombat(r)
			-- Wuber puts its invisible buttons away as a fight starts. A card that leaves the screen at that moment has them laid again,
			-- just before the game locks them: then the click lands on the invisible one (o.leaves). Both ways ask the same.
			eq(H.visible(request), card and true or false, "the invisible Request button in the fight")
			self:wait(1)
			if card then ok(not H.visible(card), "control: the card has left") end
		end
		local asked = askWords(r)
		local f = self:click(r, asked, later and self.o.leaves and "WuberRequestButton" or nil)
		if later then
			if not self.o.leaves then ok(f ~= r.env.WuberRequestButton, "control: the click fell on the drawn button") end
			ok(#r:findText(words(r, "Request sent. No whisper in combat.")) > 0, "the player reads that no whisper went out")
			local where = H.rect(f)
			r:clickAt(where.l + where.w / 2, where.b + where.h / 2) -- (at once, on the same spot: a double click)
		end
		self:wait(0.5)
		eq(self:ride() and self:ride().state ~= nil and self:ride().price, FARE, "Request in a fight asks for the ride")
		if later then
			local id = self:ride().id
			-- (that the rider then comes into the group is asked further on, as in every ride here: STEPS, "both windows know it")
			self:waitFor("the driver has the request and has said yes", function() return self:row() and self:ride() and self:ride().state == "accepted" end, 5)
			eq(self:ride().id, id, "it is one and the same ride")
			eq(#w:messages("R", RIDER) - sentBefore, 1, "one request left the rider's window, however often he clicked")
		end
		for i = before + 1, #w.whispers do if w.whispers[i].from == RIDER then self:fail("a whisper in a fight: no secure button can send one there") end end
		self.id = self:ride().id
	elseif self.o.fight == "cancel" then
		self:openRide()
		self:click(self:rider(), line(self:rider(), "Cancel ride"))
		self:wait(0.5)
	end
	for name, had in pairs(hadOf) do
		w:leaveCombat(w:clientOf(name))
		self:wait(1)
		self:hasButtons(name, had)
	end
end

-- the player does what the message says: he leaves the game and comes back, and now every file is there
function R:restartGame()
	local w = self.w
	self:wait(10.5 - (w.time - self.reloadedAt))
	self:errors()
	self:message()
	self.told = true
	for _, name in ipairs(self:who()) do
		local c = w:clientOf(name)
		local had = secureButtons(c)
		local trade = c.player.trade
		if trade then w:tradeCancel(c.player) end
		local saved = Old.throughDisk(w:logout(c).Wuber)
		local was = Old.throughDisk(saved)
		for k in pairs(ONE_SESSION) do was[k] = nil end
		self:wait(20) -- (the game starts)
		local n = w:addClient(name, { saved = { Wuber = saved }, class = c.player.class, addonDirs = self.o.dir and { Wuber = self.o.dir } or nil,
			savedAfterFiles = true, simple = true, channelsArrive = "real", allowMissing = true })
		eq(#n.notLoaded, 0, "control: after the restart every file is loaded")
		eq(n.W.VERSION, w:clientOf(name).W.VERSION)
		local lost = lostValues(was, n.W.db, name .. "'s saved data", {})
		if #lost > 0 then self:fail("the restart lost what was saved: " .. table.concat(lost, "; ", 1, math.min(5, #lost))) end
		self:hasButtons(name, had)
		self:wait(8)
		eq(#n:findText(n.W.L[RESTART], true, true), 0, "after the restart nobody is asked to restart again")
	end
	self:trace("restarted")
end

---------------------------------------------------------------------------
-- The ride
---------------------------------------------------------------------------

local STEPS = {}

-- the driver opens or closes: a click on the pill of the Drive page
local function openPill(s, want)
	local d = s:driver()
	T.openDrive(d)
	T.clickGo(d)
	s:waitFor(want and "the driver is open after the click on Open" or "the driver is closed after the click on Close",
		function() return (d.W.Drive.IsOpen() == true) == want end, 4)
end

-- (at = "closed") the driver has not opened when he updates; advert = "recent": he was open just before, so no advert is due
function STEPS.closed(s)
	if s.o.at ~= "closed" then return end
	if s.o.advert == "recent" then
		openPill(s, true)
		s:wait(5)
		openPill(s, false)
		s:driver().W.UI.Toggle(false)
		s:wait(5)
	end
	eq(s:driver().W.Drive.IsOpen(), false, "control: the driver is closed")
	eq(s:driver().W.db.advertAt ~= nil, s.o.advert == "recent", "control: an advert was " .. (s.o.advert == "recent" and "" or "not ") .. "posted lately")
end

function STEPS.looking(s)
	s.w:group({ DRIVER, HELPERS[1], HELPERS[2] })
	openPill(s, true)
	s:wait(3)
	local d = s:driver()
	-- (the driver invites by hand where the rider has to be seen waiting in his list: only the driver's own message can tell him)
	s.byHandInvite = s.o.at == "queued" or (not s.o.inviteLost and s.o.who == "rider" and (s.o.at == "looking" or s.o.at == "asking"))
	d.W.Drive.opts().autoInvite = not s.byHandInvite
	local r = s:rider()
	if s.o.at == "invited" then r.W.db.autoAccept = false end
	s:findDriver()
end

function STEPS.asking(s)
	if s.id then return end -- (asked in the fight)
	local r = s:rider()
	if s.reloaded then s:findDriver() end -- (the window is closed: the player opens the driver again)
	local before = #s.w.whispers
	s:click(r, askWords(r), "WuberRequestButton")
	eq(s:ride() and s:ride().state, "requesting", "the ride is asked for")
	s.id = s:ride().id
	eq(s:ride().price, FARE, "the fare is the one the rider saw")
	s:whispered(before, "the Request whisper", HERE, fareWords())
end

function STEPS.queued(s)
	s:waitFor("the driver has the rider on the list", function() return s:row() end)
	if s.byHandInvite then -- (nobody invites yet: what the rider knows now he read in the driver's messages)
		s:waitFor("the rider reads that the driver accepted", function() return s:ride() and s:ride().state == "accepted" end)
		s:waitFor("the rider reads his place in the queue", function() return s:ride() and s:ride().position == 1 end)
		eq(s:ride().price, FARE, "the fare in the driver's answer")
	end
end

function STEPS.invited(s)
	if s.o.at ~= "invited" then return end
	s:waitFor("the invite box is open", function() return s:rider().popups.PARTY_INVITE end)
	s:wait(0.5)
end

function STEPS.group(s)
	if s.o.at == "invited" then
		local r = s:openRide()
		-- (what must be right before the button is looked for)
		eq(s:ride() and s:ride().state, "invited", "the rider's ride is still there, invited")
		ok(#r:findText(words(r, "Accept the invite")) > 0, "the rider's page asks him to accept the invite: " .. table.concat(r:visibleTexts(), " | "))
		if s.o.answer == "game" then -- (the player accepts in the game's own way: a macro, another addon)
			ok(r.env.AcceptGroup or r.env.C_PartyInfo, "control: the game can accept an invite")
			r.env.AcceptGroup()
		else
			ok(s.o.who == "driver" or s.o.inviteAgain or not r.popups.PARTY_INVITE, "control: the game's invite box is gone with the /reload")
			s:click(r, line(r, "Accept invite"))
		end
	end
	if s.byHandInvite then
		local d = s:driver()
		T.openDrive(d)
		s:click(d, "^[ ·]*" .. words(d, "in the queue") .. "$") -- (the row; a dot stands before the words up to 2.9.6)
	end
	s:waitFor("the rider is in the driver's group", function()
		local p = s.w:player(RIDER)
		return p.group and p.group == s.w:player(DRIVER).group
	end, 25)
	s:waitFor("both windows know it", function() return s:row() and s:row().state == "joined" and s:ride().state == "ingroup" end)
end

function STEPS.portal(s)
	s:big("Summon %s", "Dana")
	s:waitFor("the driver channels", function() local rit = s.w.rituals and s.w.rituals[DRIVER] return rit and rit.stage == "channel" end, 4)
	eq(s.w.rituals[DRIVER].target.name, RIDER, "the summon is for the rider")
	-- (no summon box yet: the rider can only know it from the driver's message)
	if s.o.deaf then ok(not s:row().wuberRide, "control: the driver's Wuber never heard the ride's own request")
	else s:waitFor("the rider reads that his summon is under way", function() return s:ride() and (s:rider().W.RIDE_RANK[s:ride().state] or 0) >= 5 end, 6) end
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

function STEPS.onway(s)
	local r = s:openRide()
	s:click(r, line(r, "Accept summon"))
	s:wait(0.5)
	ok(s.w:player(RIDER).zone ~= HERE, "control: the rider is still on the way")
end

function STEPS.landed(s)
	s:waitFor("the rider lands", function() return s.w:player(RIDER).zone == HERE end)
	s:waitFor("both windows know it", function() return s:row() and s:row().state == "arrived" and s:ride().state == "arrived" end)
end

-- the rider pays what his Wuber tells him to: the amount is read off his screen, wherever it stands, and typed
local PAY = { { "Type %s, click Trade" }, { "Put %s in the trade window." }, { "Trade %s %s", DRIVER } }
local function typeGold(s)
	local r = s:openRide()
	local at = {}
	for _ = 1, 24 do if #r:findText(line(r, PAY[1][1])) > 0 then break end s:wait(0.25) end
	if #r:findText(line(r, PAY[1][1])) == 0 then s:fail("the rider's page does not say what to type: " .. table.concat(r:visibleTexts(), " | ")) end
	for _, p in ipairs(PAY) do
		local pat = line(r, p[1], p[2])
		for _, x in ipairs(r:findText(pat)) do
			local n = copper(x:GetText():match(pat))
			if n ~= FARE then s:fail("the rider is told to pay another sum than the fare: " .. x:GetText()) end
			at[#at + 1] = n
		end
	end
	local pay = at[1]
	eq(s.w:typeTradeMoney(r.player, math.floor(pay / 10000), math.floor(pay / 100) % 100, pay % 100) ~= false, true, "the rider types the fare")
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
	s:big("Accept %s from %s", fareWords(), "Dana")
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

-- thanks: the driver's from the big button, and the rider's end of the ride on the Done page: a window of an old release asks for stars and
-- gets five; this tree's (3.0.0) asks for none, and Done ends the ride there
function R:asksStars() return (self.o.who == "driver" or self.o.who == "nobody") and self.o.from:find("^2%.") ~= nil end
function STEPS.thanks(s)
	if not s.o.noThanks then
		local before = #s.w:whispersTo(RIDER)
		s:big(s:driver().W.L["Thank"] .. " %s", "Dana")
		s:waitFor("the thank-you whisper", function() return #s.w:whispersTo(RIDER) > before end, 5)
	end
	local r = s:openRide()
	if not s:asksStars() then
		s:waitFor("the Done page thanks the rider", function() return #r:findText((words(r, "Thank you for\nriding with %s", "Anita"):gsub("\n", "%%s"))) > 0 end)
		eq(#r:findText("^" .. words(r, "Tap a star"), true), 0, "nobody is asked for stars")
		s:click(r, line(r, "Done"))
		s:wait(1)
		s:errors() -- (a click that stopped says why)
		eq(#r:findText(line(r, "Done")), 0, "Done leaves the page")
		return
	end
	-- the rider's: five stars on the Done page
	local label
	local at = s.w.time
	s:waitFor("the Done page asks for stars", function() label = r:findText("^" .. words(r, "Tap a star"))[1] return label end)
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
	local seen, lost = drawn(r, best)
	if not seen then s:fail("the star is drawn only with a picture the running game does not have: " .. lost) end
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
	if self.told then return end -- (looked at before the restart)
	if self.missing > 0 then
		for _, name in ipairs(self:who()) do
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
	local given = s:asksStars() and 5 or nil
	local trips = 0
	for _, t in ipairs(r.W.db.rides or {}) do
		if t.id == s.id then
			trips = trips + 1
			ok(not t.unpaid, "the rider's trip is not marked unpaid")
			eq(t.price, FARE, "the trip's price")
			eq(t.stars, given, "the stars kept with the rider's trip")
		end
	end
	eq(trips, 1, "the rider's trips hold the ride once")
	local stars = 0
	for _, e in ipairs(w:messages("T", RIDER)) do if e.text:find("~" .. s.id .. (given and "~5" or "~"), 1, true) then stars = stars + 1 end end
	eq(stars, given and 1 or 0, "how often the driver was sent the five stars")
	local kept = 0
	for _, x in ipairs(d.W.db.drive.log.ratings or {}) do if tostring(x):find("," .. s.id .. ",", 1, true) then kept = kept + 1 end end
	eq(kept, given and not s.o.deaf and 1 or 0, "how often the driver's log holds the five stars")
	-- nobody was asked twice: one invite to the rider, and no message kind more often than the same ride without a /reload plus what a
	-- new window has to say again
	local invites = 0
	for _, x in ipairs(w.invites) do if key(x.to) == key(RIDER) then invites = invites + 1 end end
	if not s.o.inviteLost then eq(invites, 1, "the rider was invited once") end
	s:kinds()
	s:settings()
end

-- what each player had set is still set, in the window and in what will be saved
function R:settings()
	for name, set in pairs(SET) do
		local c = self.w:clientOf(name)
		for k, v in pairs(set.db) do eq(c.W.db[k], v, name .. "'s setting " .. k) end
		for k, v in pairs(set.char) do
			if k == "price" and c.W.MIN_PRICE_HEARD then v = math.max(v, c.W.MIN_PRICE) end -- (this tree's window: 3.0.0 raises a saved price under 1g)
			eq(c.W.Char()[k], v, name .. "'s setting " .. k)
		end
		for k, v in pairs(set.opts) do eq(c.W.Drive.opts()[k], v, name .. "'s setting " .. k) end
	end
end

function R:kindsOf()
	local out = {}
	for _, e in ipairs(self.w.addonLog) do
		if e.prefix == "WUBER" and e.chatType == "WHISPER" then
			local k = (e.from == RIDER and "rider " or e.from == DRIVER and "driver " or "? ") .. tostring(e.text):match("^(%a)")
			out[k] = (out[k] or 0) + 1
		end
	end
	return out
end
-- how often each kind may go from one to the other in one ride with one /reload (measured over every moment, both releases; the first
-- row is the ride itself, where a second one does something a second time). A new kind, or more of one, is a change of what Wuber sends:
-- look at docs/POLITE-SENDING.md before a number here goes up.
local MOST = { ["rider R"] = 1, ["rider Y"] = 1, ["rider L"] = 1, ["rider T"] = 1, ["driver A"] = 1,
	["rider F"] = 2, ["rider Q"] = 3, ["driver D"] = 2, ["driver G"] = 3, ["driver P"] = 2, ["driver Q"] = 1, ["driver S"] = 6, ["driver Z"] = 1 }
-- (3.0.0) rider R: after a new login the ride is asked for once more, for the driver may have taken the rider off the list (Net/Rides.lua, backAgain); driver A: a driver who still has them says yes again
local AGAIN = { ["rider R"] = 1, ["driver A"] = 1, ["driver P"] = 1, ["rider F"] = 1, ["rider Q"] = 2, ["driver D"] = 1, ["driver G"] = 1, ["driver Q"] = 1, ["driver S"] = 1, ["driver Z"] = 1 } -- (one more new window)
function R:kinds()
	local o = self.o
	if o.inviteLost then return end -- (that one is two rides)
	for k, n in pairs(self:kindsOf()) do
		local most = (MOST[k] or 0) + (o.restart and AGAIN[k] or 0) + (o.channel == "gone" and k == "driver G" and 2 or 0) -- (G: each cast's own news)
		if n > most then self:fail(("%s was sent %d times to the other player, at most %d is right"):format(k, n, most)) end
	end
	-- the whispers a player reads: the request, the driver's before the cast (again with a second cast) and the two thank-yous
	local ask, cheers, rest = 0, 0, 0
	for _, x in ipairs(self.w.whispers) do
		if x.from == RIDER and x.text:find("WTB summon", 1, true) then ask = ask + 1
		elseif x.from == RIDER and x.text:find("Cheers " .. DRIVER .. ", see you!", 1, true) then cheers = cheers + 1
		else rest = rest + 1 end
	end
	eq(ask, (o.fight == "ask" or o.fight == "later") and 0 or 1, "the rider's request whisper")
	eq(cheers, 1, "the rider's thank-you, in the words he had set")
	eq(rest, o.noThanks and 1 or 2, "the driver's whispers")
end

local ORDER = { "closed", "looking", "asking", "queued", "invited", "group", "portal", "box", "onway", "landed", "trade", "accepted", "paid", "thanks", "finish" }

function Ride.play(o)
	FARE = o.fare or OWN_FARE
	SET[DRIVER].char.price = FARE
	local w = T.newWorld({ seed = SEED })
	if o.lang then w:setLocale(o.lang) end
	local s = setmetatable({ o = o, w = w, restart = {} }, R)
	w:addClient(DRIVER, Old.opts(o.from, { spot = HERE, class = "WARLOCK", shards = 10 }))
	w:addClient(RIDER, Old.opts(o.from, { spot = FAR, class = "WARRIOR", money = 200000 }))
	for _, n in ipairs(HELPERS) do w:addBot(n, { spot = HERE, class = "PRIEST" }) end
	T.settle(w)
	for name, set in pairs(SET) do
		local c = w:clientOf(name)
		for k, v in pairs(set.db) do ok(c.W.db[k] ~= v, "control: " .. k .. " is not like that anyway") c.W.db[k] = v end
		for k, v in pairs(set.char) do ok(o.fare or c.W.Char()[k] ~= v, "control: " .. k .. " is not like that anyway") c.W.Char()[k] = v end
		for k, v in pairs(set.opts) do ok(c.W.Drive.opts()[k] ~= v, "control: " .. k .. " is not like that anyway") c.W.Drive.opts()[k] = v end
	end
	s.purse, s.till = w:player(RIDER).money, w:player(DRIVER).money
	assert(Ride.AT[o.at], "no such moment: " .. tostring(o.at))
	for _, step in ipairs(ORDER) do
		s.step = step
		STEPS[step](s)
		s:trace("done")
		if step == o.at then
			s:update()
			if o.cancel then return s:cancelled() end
			if o.closes then return s:refused() end
			if o.quiet then w:advance(o.quiet) s:errors() return s end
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
	self.id = nil
	STEPS.asking(self)
end

-- every picture of this tree, "Media/v3/glow.tga"
local pictures
function Ride.pictures()
	if pictures then return pictures end
	local out = {}
	local function look(dir)
		for _, path in ipairs(H.listFiles(H.ADDONS.Wuber .. "/" .. dir)) do
			local name = path:match("([^/\\]+)$")
			if not name:find("%.") then look(dir .. "/" .. name)
			elseif name:lower():find("%.tga$") then out[#out + 1] = dir .. "/" .. name end
		end
	end
	look("Media")
	ok(#out > 200, "control: this tree's pictures were found: " .. #out)
	pictures = out
	return out
end

-- the restart message alone: a window of release `from` is updated; when the player sees the message (seconds), or nil
function Ride.restartMessage(o)
	local w = T.newWorld({ seed = SEED })
	if o.lang then w:setLocale(o.lang) end
	local c = w:addClient(RIDER, Old.opts(o.from, { spot = HERE, class = "WARRIOR" }))
	T.settle(w)
	-- (extra = one thing at a time: where a code file is missing the game knows the pictures, or they would bring the message by themselves)
	local extra = {}
	for _, name in ipairs(o.extra or {}) do extra[#extra + 1] = name end
	if o.extra and #Old.missing(o.from, o.dir, extra) > 0 then for _, name in ipairs(Ride.pictures()) do extra[#extra + 1] = name end end
	local n = Old.update(w, c, { from = o.from, dir = o.dir, extra = extra })
	local at
	for _ = 1, 40 do
		w:advance(0.25)
		if not at and #n:findText(n.W.L[RESTART], true, true) > 0 then at = w.time end
	end
	T.clean(w)
	eq(#n.W.errorLog, 0, "no Lua error")
	return at, n, w
end

-- the rider cancels after the /reload: the ride is over on both sides, nobody is summoned, nothing is paid
function R:cancelled()
	local w = self.w
	self.step = "cancel"
	local r = self:rider()
	if self.o.fight ~= "cancel" then
		self:wait(2)
		self:openRide()
		local before = #w.whispers
		self:click(r, line(r, "Cancel ride"), "WuberCancelButton")
		self:wait(1)
		self:whispered(before, "the Cancel whisper", "have to cancel")
	end
	self:waitFor("the rider's ride is over", function() local x = r.W.ride return not x or not r.W.RideActive() end)
	self:waitFor("the driver's list lets the rider go", function() local c = self:row() return not c or c.state == "lead" end, 20)
	if self.watch then self:wait(10.5 - (w.time - self.reloadedAt)) end
	self:errors()
	self:message()
	eq(#w.summons, 0, "nobody is summoned")
	eq(w:player(RIDER).money, self.purse, "nothing is paid")
	return self
end

-- the driver closes after the /reload while the rider is still in the queue: the rider's Wuber has to read the driver's no and say so at once
function R:refused()
	local w = self.w
	self.step = "closes"
	self:wait(1)
	local r, d = self:rider(), self:driver()
	ok(r.W.RideActive(), "control: the rider still waits for the driver")
	local n = #w:messages("N", RIDER) + #w:messages("N", DRIVER)
	T.openDrive(d)
	T.clickGo(d)
	-- (up to 3.0.2 Wuber asks first in the game's own box, a rider is still with him: its third button is Yes)
	local ask = d.popups.WUBER_CLOSE_RIDERS and d.env.StaticPopupDialogs.WUBER_CLOSE_RIDERS
	if ask then
		ok(not d.W.Drive.StopWaiting and ask.button3 == "Yes", "only an older Wuber asks before closing")
		d.popups.WUBER_CLOSE_RIDERS = nil
		ask.OnAlt()
	end
	self:waitFor("the driver sends the rider a no", function() return #w:messages("N", RIDER) + #w:messages("N", DRIVER) > n end, 30)
	self:waitFor("the rider's ride ends as declined", function() local x = r.W.ride return x and x.state == "declined" and x.reason == "closed" end, 3)
	ok(not d.W.Drive.IsOpen or not d.W.Drive.IsOpen(), "the driver is closed")
	self:openRide()
	self:waitFor("the rider reads that the driver closed", function() return #r:findText(DRIVER:match("^%a+"), false) > 0 and #r:findText("^" .. words(r, "Cancel ride") .. "$") == 0 end, 5)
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

function Ride.name(o)
	return ("reload %s, %s while %s"):format(o.from, WHO[o.who], o.at == "closed" and CLOSED or Ride.MOMENTS[Ride.AT[o.at]][2])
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
		T.test(Ride.name(o), function() Ride.play(o) end)
		if o.at == "invited" and who ~= "driver" then -- (the game shows its invite box on PARTY_INVITE_REQUEST only: Wuber's button, or the game's own way)
			local g = { from = from, who = who, at = "invited", answer = "game" }
			T.test(Ride.name(g) .. "; he joins without Wuber's button", function() Ride.play(g) end)
		end
	end
end

return Ride
end
