-- Module: UI.Secure
-- Purpose: The secure Request/Cancel macro buttons, the advert/go overlays and the share overlay
--   (WuberShareButton): macros, overlay placement, UI.SyncSecure, combat lock handling. (2.6.0) A third advert overlay,
--   WuberEatsAdvertButton (which = "eats"), over the Mage's "Advertise deliveries" pill (W.Eats, guarded: made only when
--   Wuber Eats is built in, never shown in combat; the line is set only in the click itself from Eats.AdvertPlan).
--   (2.9.2) WuberEatsTargetButton (which = "eatsTarget") over the Mage's "Target <buyer>" pill: "/target <buyer>" from
--   Eats.TargetMacro, set only in the click, out of combat.
--   (3.0.0) Slots: a page says which button it drew for an act that asks, spends, casts or posts, and what that button shows
--   (UI.Slot). Every way in then goes by what was shown (UI.StillTrue): the whisper made before the click, the request sent after
--   it, an invisible button stuck in a fight, and the drawn button itself. UI.Cover says what lies over the page.
--   (2.9.6) A driver who asks more than the page opened with is said once before anybody is asked (agree, refuse), and the second half of
--   that double-click does nothing (held). (3.0.0) A driver whom the rider's purse can't pay is not asked ("purse": W.DriverList.Lacks). (2.9.9) A place's button asks at most a price it has shown long enough to be read (placePrice).
-- API: UI.SyncSecure, UI.Slot, UI.Picked, UI.StillTrue, UI.Cover, UI.Covered, UI.SlotButtons, UI.HoldSlots, UI.ReleaseSlots,
--   UI.ArmPlaceRequest, UI.RequestButtonState, UI.RequestButtonLine, UI.RequestMissed
-- Internals: BLOCK_TEXT, agree, buildSecure, clickBlock, held, stuckClick, slotClick, doCancel, hideOverlays, requestBlock, requestMacro, settleLater,
--   ownScript, mouseOn, standsOver, hookPillEnter, animHolds, mouseFoci, frameLabel, clickBlocker
--   (an overlay whose pill moved looks again every 0.1 s for half a second, so it follows a rising sheet)
-- Uses: UI.Kit
-- Later: UI.Share (Target, Macro, Shared: the share pill under WuberShareButton), UI.Rider.HeardRows (UI.HeardBlock.Target, Key: the Whisper pill under WuberHeardButton), Net.Heard (W.Heard.Whisper, Whispered)
-- Events: listens On UI_SCALE_CHANGED, On DISPLAY_SIZE_CHANGED, On PLAYER_MONEY; fires WINDOW_DRAG (UI.RequestMissed: a drag left hanging)
-- Standalone: no
-- Test: tests/ui/secure_test.lua
-- From: UI.lua 613-907 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Secure", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local cancellable = KitMod.cancellable
local inCombat = KitMod.inCombat
local inGroup = KitMod.inGroup
local inGroupWith = KitMod.inGroupWith
local macroSafe = KitMod.macroSafe
local money = KitMod.money
local myKey = KitMod.myKey
local now = KitMod.now
local onNetwork = KitMod.onNetwork
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local ui = KitMod.ui
local UI = W.UI

---------------------------------------------------------------------------
-- Secure buttons (Request and Cancel whispers)
---------------------------------------------------------------------------

local secure = {}

-- (3.0.0) This account's hidden messages reach nobody: only the chat whisper asks a driver, and no whisper goes out in a fight.
local function whisperOnly() return W.net ~= nil and W.net.cantSend == true or W.ListenOnly() end

-- The request: driver key and the macro, if this click may go ahead.
local function requestBlock(key)
	local d = UI.Driver(key)
	if not d then return "gone" end
	if d.key == myKey() then return "self" end
	if d.state == "paused" then return "paused" end
	if rideActive() then return "active" end
	if type(W.AlreadyAt) == "function" and call(W.AlreadyAt, d.dest, d) then return "here", d end
	if inGroup() and not inGroupWith(d.key) then return "group" end
	if not onNetwork() and not (W.drivers and W.drivers[d.key]) then return "offline" end
	if W.DriverList.Lacks(d) then return "purse", d end
	if inCombat() and whisperOnly() then return "combat", d end
	return nil, d
end

local BLOCK_TEXT = W.LWords(function() return {
	gone = W.L["That driver has gone offline"],
	self = W.L["That's you!"],
	paused = W.L["That driver has paused for now"],
	active = W.L["You already have a ride under way"],
	group = W.L["Leave your group first"],
	offline = W.L["The network is unavailable"],
	here = W.L["You're already there"],
	nobody = W.L["Nobody summons there right now"],
	nonet = W.L["The network is unavailable"],
	purse = W.L["You don't have enough gold for this ride."], -- (the button says how much: Mod.needWords)
	price = W.L["Their price has just changed."], -- (UI.StillTrue) dearer now than the button said
	place = W.L["They have just moved to another place."],
	driver = W.L["That has just changed. Look again."], -- another player, or another line, than the button said
	under = W.L["Something lies over this button. Close it, then click again."],
	combat = W.L["Not in combat."],
} end)
-- (3.0.0) What the grey button says when the purse can't pay, and its tooltip. copper: what is due (W.DriverList.Lacks, or a plan's need)
local function needWords(copper) return W.Lf("You need %s", money(copper)) end
local function needTip() return W.L["You pay when you land. You can ask as soon as you have enough gold."] end

local function bookingOn()
	return type(W.Booking) == "table" and W.Booking.ON == true
end

local function bookingState()
	return bookingOn() and type(W.Booking.State) == "function" and call(W.Booking.State) or nil
end

-- The most a place's button may come to: 10g, or, where every open driver asks more, the fare of the cheapest of them (3.0.0: no setting and
-- no dead end; the button says that fare, and nobody is asked above what it said: clickBlock). No place: 10g. (4.2.1: that number is W.USUAL_MOST now, as
-- the order of the drivers and the map go by it too)
local function placeMaxCopper(place)
	local least
	for _, d in ipairs(place and W.DriverList.OpenFor(place) or {}) do least = math.min(least or math.huge, N(d.price) or 0) end
	return math.max(W.USUAL_MOST, least or 0)
end

local function placePlan(place, cap)
	if not bookingOn() or type(W.Booking.Plan) ~= "function" then return nil end
	-- (on the house: the usual fare counts up to that most; cap under 0: nothing of this place has been read, placePrice)
	local most = placeMaxCopper(place)
	return call(W.Booking.Plan, place, cap or most, (cap or 0) >= 0 and most or nil)
end

-- (4.2.1) Where the rider lands with the driver whom a place's button asks first: the place, or the entrance in or near it where that driver stands. The
-- pages name it, and a click is only good for the landing place that the button named.
local function landsAt(plan, place)
	local first = plan and plan.drivers and plan.drivers[1]
	local dest = first and first.driver and S(first.driver.dest)
	return dest and W.AtEntrance(dest, place) and dest or place
end

local function samePlace(a, b)
	if type(W.SamePlace) == "function" then return call(W.SamePlace, a, b) == true end
	return a == b
end

local function placeBlock(place)
	place = S(place)
	if not place then return "gone" end
	if W.net and W.net.cantSend or W.ListenOnly() then return "nonet" end
	local bs = bookingState()
	if rideActive() or (bs and bs.active) then return "active" end
	if type(W.AlreadyAt) == "function" and call(W.AlreadyAt, place, true) then return "here" end
	local plan = placePlan(place)
	if not (plan and plan.drivers and #plan.drivers > 0) then
		if inGroup() and type(W.drivers) == "table" then
			local me = myKey()
			for _, d in pairs(W.drivers) do
				if type(d) == "table" and d.key ~= me and not (type(W.IsHidden) == "function" and call(W.IsHidden, d.key))
					and call(W.GoesTo, d.dest, place) == true and d.state == "open" and not inGroupWith(d.key) then
					return "group", plan
				end
			end
		end
		if plan and plan.need then return "purse", plan end -- (somebody goes there, and the purse can pay none of them)
		return "nobody", plan
	end
	return nil, plan
end

-- (2.9.9) The price that a place's button, Ride home's or the one of the place's page, has shown long enough to be read
-- (KitMod.ReadPrice; agree says what is drawn). This is the one rule for a place's price: a dearer one is no offer that has to be
-- read first (unread), it only does not count yet.
local placePrice = KitMod.ReadPrice(samePlace)

-- A click on a place's Request button: placeBlock, the plan and the booking's price limit. The rider agreed to the
-- highest price the button said when it was drawn (max, copper), and not to one that has only just risen there (placePrice),
-- so that is the limit for every driver asked; a button that said no price: 10g. "price": there are drivers, but all of them ask more
-- than that. "driver": nobody is left (the button named a fare, so somebody was there a moment ago).
local function clickBlock(place, max)
	local why, plan = placeBlock(place)
	local limit = placeMaxCopper(place)
	if max then max = math.min(max, placePrice.Read(place) or max) end
	max = max or W.USUAL_MOST -- (4.2.1: the 10g, now for all files in Core/Base.lua)
	if why == "nobody" then why = "driver" end
	if why or max >= limit then return why, plan, limit end
	plan = placePlan(place, max)
	if not (plan and plan.drivers and #plan.drivers > 0) then return "price", plan, max end
	return nil, plan, max
end

-- "/w Name-Surname text" checked: one line, a plain name, at most 255 bytes.
local function checkMacro(macro)
	macro = S(macro)
	if not macro or macro:find("[\r\n|]") then return nil end
	local target, line = macro:match("^/w (%S+) (.+)$")
	if not target or target:find("/", 1, true) then return nil end
	line = macroSafe(line, 200)
	if not line then return nil end
	local out = "/w " .. target .. " " .. line
	if #out > 255 then return nil end
	return out, line
end

-- "/uninvite Name" checked: one line of at most 255 bytes with nothing but a name behind the command. A name is one word or several with
-- one space between them ("Cora Frost", sent as Drive/Plan.lua sends its own), a realm may follow it ("Cora-Area52"). Each word begins
-- with a letter (of any alphabet) and holds letters, digits, hyphens and apostrophes: nothing the game reads as a condition, a second
-- command or a code.
local function checkKickMacro(macro)
	macro = S(macro)
	if not macro or #macro > 255 then return nil end
	local name = macro:match("^/uninvite ([%a\128-\255][%w\128-\255' %-]*)$")
	if not name or (name .. " "):find("[ %-'][ %-']") or name:find(" [^%a\128-\255]") then return nil end
	return "/uninvite " .. name, name
end

-- "/use item:<digits>" checked: one line, no pipe, digits only, at most 255 bytes.
local function checkItemMacro(macro)
	macro = S(macro)
	if not macro or macro:find("[\r\n|]") or #macro > 255 then return nil end
	local itemId = macro:match("^/use item:(%d+)$")
	if not itemId then return nil end
	return "/use item:" .. itemId, itemId
end

local function requestMacro(key, d)
	local macro
	if type(W.RequestMacro) == "function" then
		macro = call(W.RequestMacro, key)
	elseif type(W.RequestWhisper) == "function" then
		local line, target = call(W.RequestWhisper, key)
		if line and target then macro = "/w " .. tostring(target) .. " " .. tostring(line) end
	elseif d then
		local target = W.Tell and call(W.Tell, d.name) or (d.name:gsub("%s+", "-"))
		macro = "/w " .. tostring(target) .. " WTB summon to " .. d.dest .. " for " .. W.Money(d.price)
	end
	return checkMacro(macro)
end

local CANCEL_LINE = "Sorry, I have to cancel - thanks anyway"

local function cancelMacro(rv)
	local macro
	if type(W.CancelMacro) == "function" then macro = call(W.CancelMacro) end
	local ok, line = checkMacro(macro)
	if not ok and rv and rv.driver then
		local target = W.Tell and call(W.Tell, rv.driver) or rv.driver:gsub("%s+", "-")
		ok, line = checkMacro("/w " .. tostring(target) .. " " .. CANCEL_LINE)
	end
	if not ok then return nil end
	-- the line must never read as a new request
	if line:lower():find("summon", 1, true) then
		ok = checkMacro((ok:match("^(/w %S+ )") or "") .. CANCEL_LINE)
	end
	return ok
end

-- Cancels the ride (C to the driver) or active booking; the secure overlay has already whispered if it could.
local did -- (below: this click did the act of a slot)
local function doCancel(whispered)
	local rv = rideView()
	local bs = bookingState()
	if bs and bs.active then
		call(W.Booking.Cancel)
		did("cancel")
		if rv then ui.dismissed[rv.id] = true end
		call(W.ClearRide)
		ui.manual = "home"
		if whispered or not inCombat() then
			UI.Toast(W.L["Ride cancelled"], "info")
		else
			UI.Toast(W.L["Ride cancelled. No whisper in combat."], "info")
		end
		UI.Refresh(true)
		return
	end
	if not cancellable(rv) then
		UI.Toast(W.L["Too late to cancel now"], "warn")
		return
	end
	local ok = call(W.CancelRide)
	if ok == false then
		UI.Toast(W.L["Too late to cancel now"], "warn")
		return
	end
	did("cancel")
	ui.dismissed[rv.id] = true
	call(W.ClearRide)
	ui.manual = "home"
	if whispered or not inCombat() then
		UI.Toast(W.L["Ride cancelled"], "info")
	else
		UI.Toast(W.L["Ride cancelled. No whisper in combat."], "info")
	end
	UI.Refresh(true)
end

local function isDescendant(frame, ancestor)
	if not (frame and ancestor) then return false end
	local cur = frame
	for _ = 1, 40 do
		if cur == ancestor then return true end
		cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
		if not cur then break end
	end
	return false
end

-- (prep-242 r3 H) a pill that moves on its own (the shift card's sheet rises for 0.32 s, UI.Driver.Sheets) leaves no
-- call behind it: the overlay docked at the first place it saw (off the screen's foot) and stayed there until the
-- next 1 s refresh. So for half a second after its place last changed the overlay looks again every 0.1 s
-- (a sheet may start to move a frame after it opens), until the pill holds still.
local SETTLE = 0.5
local settling = false
local lookUntil = 0 -- (3.0.0) a slot or a cover changed: looks go on until then, for a page that lays its button a moment later
local settleLater
local function onSettle()
	settling = false
	if UI.SyncSecure then UI.SyncSecure() end
	if now() < lookUntil and not inCombat() then settleLater() end
end
function settleLater()
	if settling or type(W.After) ~= "function" then return end
	settling = true
	W.After(0.1, onSettle)
end

-- Whether the window's animation (ui.animUntil) keeps an overlay off its pill now. (2.9.1) Not the Request overlay out of
-- combat: Confirm's card slides up for 0.3 s as it opens (A.SlideUp), and a click in that time fell on the pill ("One
-- moment - click Request again"). It docks on the moving pill and looks again every 0.1 s (settleLater) until it holds still.
local function animHolds(which)
	if now() >= (N(ui.animUntil) or 0) then return false end
	if which == "request" and not inCombat() then
		settleLater()
		return false
	end
	return true
end

-- True while a modal sheet (Bug report, Send feedback) is open over the window.
local function modalSheetUp()
	local B = UI.Bug
	if type(B) ~= "table" then return false end
	return (type(B.Shown) == "function" and call(B.Shown) == true)
		or (type(B.FeedbackShown) == "function" and call(B.FeedbackShown) == true)
		or (type(B.ClaimShown) == "function" and call(B.ClaimShown) == true)
end

---------------------------------------------------------------------------
-- (3.0.0) Slots: which drawn button asks, spends, casts or posts now, and what it shows
---------------------------------------------------------------------------
-- UI.Slot(name, button, shown, why) -> on, why. Called in the redraw that sets the button's words, only for a button that is
-- drawn; shown nil turns it off, with why for the player (a key of BLOCK_TEXT or words). shown is copied. The drawn button gets
-- its click here: a page never writes one. A slot lets go of a button that is not on the screen, and takes one that has no
-- place yet. Slots: request { key, price, place, house } (a driver; (3.0.0) others: the place where, on the house as well, the
-- next one is asked after a no or no answer) or { place, max, lands } (a place; lands, 4.2.1: where the button says the rider lands); cancel, go, advert, eats, scroll {}; eatsTarget { key, name };
-- heard { key, name, place, price }; kick { key, name }. share: UI.Share.Register.
-- For half a second after the button of a slot that compares shows another offer or a worse one, nobody can have read it: a click
-- asks nobody and says so. That holds for a button that showed no offer until now too: tell it off (shown nil) while its words are
-- others. A page just opened counts from the first click, and so does what the player picked himself: the page says that (UI.Picked).
-- One record for each button: { button, name, offer = what it shows now or nil, why, was, wasUntil = what the player still has in
-- mind (BLANK: no offer) and until when that counts, cameAt, hidAt }.
local SLOT_KEY = { request = "request", cancel = "cancel", go = "go", advert = "advert", eats = "eats", eatsTarget = "eatsTarget",
	heard = "heard", scroll = "scrollHop", kick = "scrollKick", share = "share" } -- slot name -> its invisible button in secure
local NAME = { scrollHop = "scroll", scrollKick = "kick" } -- and back, where they differ
local UNREAD = 0.5 -- seconds in which nobody can have read a new offer
local OPENING = 0.1 -- a page that comes on the screen is put together in this time: what it showed in it nobody has seen
local BLANK = {} -- what a button without an offer shows
-- last: slot name -> the record said last; picked: slot name -> { at, most } (UI.Picked); did: the last act of a click (tooSoon)
-- gone: what lay over the page -> { at, left, bottom, right, top }: when and where it went away (justUncovered)
local Slots = { recs = {}, last = {}, said = {}, covers = {}, gone = {}, holds = {}, lists = {}, inList = {}, picked = {}, did = {}, dirty = false }

-- a frame's edges on the screen in the game's own pixels: left, bottom, right, top; nil without a place
local function edgesOf(f)
	local l, b, w, h
	if type(f.GetRect) == "function" then
		l, b, w, h = f:GetRect()
	else
		l, b, w, h = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight()
	end
	l, b, w, h = N(l), N(b), N(w), N(h)
	local k = N(f:GetEffectiveScale())
	if not (l and b and w and h and k) or w <= 0 or h <= 0 or k <= 0 then return nil end
	return l * k, b * k, (l + w) * k, (b + h) * k
end

-- the edges of the part of f that can be seen: a list cuts off what sticks out of it. nil: nothing is left.
local function seenEdges(f)
	local l, b, r, t = edgesOf(f)
	local under, up = f, type(f.GetParent) == "function" and f:GetParent() or nil
	for _ = 1, 40 do
		if not l or type(up) ~= "table" then break end
		if type(up.DoesClipChildren) == "function" and up:DoesClipChildren() == true
			or type(up.GetScrollChild) == "function" and up:GetScrollChild() == under then
			local ul, ub, ur, ut = edgesOf(up)
			if not ul then return nil end
			l, b, r, t = math.max(l, ul), math.max(b, ub), math.min(r, ur), math.min(t, ut)
			if r - l < 1 or t - b < 1 then return nil end
		end
		under, up = up, type(up.GetParent) == "function" and up:GetParent() or nil
	end
	return l, b, r, t
end

-- is the mouse on the part of f that can be seen
local function mouseOn(f)
	local x, y = call(GetCursorPosition)
	x, y = N(x), N(y)
	local l, b, r, t = seenEdges(f)
	return x ~= nil and y ~= nil and l ~= nil and x >= l and x <= r and y >= b and y <= t
end

-- (3.0.0) A list that scrolls takes its buttons along; the invisible one hangs on the screen. It is away from the first notch of the
-- wheel until the list stands still, looked at every 0.1 s, a second at most: a click between lands on what is drawn there.
local function listMoves(list)
	if inCombat() then return end
	local waits, at = Slots.lists[list] ~= nil, nil
	Slots.lists[list] = now() + 1
	if UI.SyncSecure then UI.SyncSecure() end
	if waits then return end
	local first = now()
	local function look()
		local pill = Slots.inList[list]
		local _, y = nil, nil
		if pill then _, y = edgesOf(pill) end
		local still = at ~= nil and y ~= nil and math.abs(y - at) < 0.1 and now() - first >= 0.15
		at = y
		if not still and pill and pill:IsVisible() == true and now() < Slots.lists[list] then return W.After(0.1, look) end
		Slots.lists[list] = nil
		if UI.SyncSecure then UI.SyncSecure() end
	end
	W.After(0.1, look)
end
-- the script that a page gave to one of Wuber's own frames: a drawn button, or a list round one
local function ownScript(f, name) return type(f.GetScript) == "function" and f:GetScript(name) or nil end

-- the list that a drawn button scrolls in, or nil; its wheel is listened to from then on
local function listOf(pill)
	local up = type(pill.GetParent) == "function" and pill:GetParent() or nil
	for _ = 1, 40 do
		if type(up) ~= "table" or up == UIParent then return nil end
		if ownScript(up, "OnMouseWheel") then
			if not up.wuberSlotList then
				up.wuberSlotList = true
				up:HookScript("OnMouseWheel", function(self) W.Safe("secure", listMoves, self) end)
			end
			return up
		end
		up = type(up.GetParent) == "function" and up:GetParent() or nil
	end
	return nil
end

local function standsOver(f, b)
	local fr, br = KitMod.StrataRank(S(call(f.GetFrameStrata, f))), KitMod.StrataRank(S(call(b.GetFrameStrata, b)))
	if fr ~= br then return fr > br end
	return (N(call(f.GetFrameLevel, f)) or 0) > (N(call(b.GetFrameLevel, b)) or 0)
end

-- What lies over a button now, or nil: a visible cover that touches it (or is under the mouse at x, y) and stands above it. A
-- cover never covers a button inside it. leaving false: a sheet on its way out no longer counts.
local function coverOver(button, x, y, leaving)
	if next(Slots.covers) == nil then return nil end
	local l, b, r, t = edgesOf(button)
	if not l then return nil end
	for f in pairs(Slots.covers) do
		if f:IsVisible() == true and not (leaving == false and f.open == false) and not isDescendant(button, f) and standsOver(f, button) then
			local fl, fb, fr, ft = edgesOf(f)
			if fl then
				if x then
					if x >= fl and x <= fr and y >= fb and y <= ft then return f end
				elseif fl < r - 0.5 and fr > l + 0.5 and fb < t - 0.5 and ft > b + 0.5 then
					return f
				end
			end
		end
	end
	return nil
end

-- UI.Covered(button) -> true | false: something that UI.Cover was told of lies over this button now.
function UI.Covered(button)
	if type(button) ~= "table" or type(button.IsVisible) ~= "function" or button:IsVisible() ~= true then return false end
	return coverOver(button) ~= nil
end

local function samePlayer(a, b)
	if a == nil or b == nil then return false end
	return a == b or (type(W.Key) == "function" and W.Key(a) == W.Key(b))
end

-- the rider whom Remove from group would remove now: the name the game knows
local function kickName(key)
	local _, name = call(W.Driver and W.Driver.ScrollKickTarget)
	if samePlayer(name, key) then return name end
	return nil
end

local function targetMacro()
	local Ea = W.Eats
	local macro = type(Ea) == "table" and S(call(Ea.TargetMacro)) or nil
	if not macro or #macro > 255 or not macro:match("^/target %S") or macro:sub(9):find("[%c|;/\\%[%]]") then return nil end
	return macro
end

-- Is what was shown still true? COMPARE[slot](shown) -> true, or false and why. No entry: that slot never compares.
local COMPARE = {}

-- a driver: the same one, at the same place, nothing dearer. -> true, nil, her view. A place: a driver at or under the highest
-- price shown is left. -> true, nil, the plan, the booking's limit
function COMPARE.request(o)
	if not o.key then
		local why, plan, limit = clickBlock(o.place, o.max)
		if not why and o.lands and not samePlace(landsAt(plan, o.place), o.lands) then why = "driver" end -- (4.2.1: whoever is asked first now would take the rider to another place than the button says)
		return why == nil, why, plan, limit
	end
	local why, d = requestBlock(o.key)
	if why then return false, why end
	if o.place and d.dest ~= o.place and not samePlace(d.dest, o.place) then return false, "place" end
	if not o.house and (N(d.price) or 0) > o.price then return false, "price" end
	if o.house and not (type(W.GuildRideWith) == "function" and call(W.GuildRideWith, d) == true) then return false, "price" end
	return true, nil, d
end

function COMPARE.heard(o)
	local H = W.Heard
	if type(H) ~= "table" or not H.On() then return false, "off" end
	for _, row in ipairs(H.List()) do
		if samePlayer(row.key, o.key) then
			if o.place and row.place ~= o.place and not samePlace(row.place, o.place) then return false, "place" end
			local price = N(row.price)
			if price and (not o.price or price > o.price) then return false, "price" end
			return true
		end
	end
	return false, "driver"
end

function COMPARE.kick(o)
	if kickName(o.key) then return true end
	return false, "driver"
end

function COMPARE.eatsTarget(o)
	local macro = targetMacro()
	if macro and samePlayer(macro:sub(9), o.key) then return true end
	return false, "driver"
end

-- The record a slot belongs to now: on the screen and on; the one said last when there are two.
local function activeRec(name)
	local rec = Slots.last[name]
	if rec and rec.name == name and rec.offer and rec.button:IsVisible() == true then return rec end
	local best
	for _, x in pairs(Slots.recs) do
		if x.name == name and x.offer and x.button:IsVisible() == true and (not best or x.serial > best.serial) then best = x end
	end
	return best
end

-- UI.StillTrue(name, shown, reached) -> true | false, why: "driver", "price", "place", "covered", "off" or one of today's reasons.
-- The one question all four ways in ask. reached: the click arrived at the drawn button itself, so nothing lay over it there.
-- (After why, for the click itself: the driver's view, or the plan and the booking's limit.)
function UI.StillTrue(name, shown, reached)
	if not SLOT_KEY[name] or type(shown) ~= "table" then return false, "off" end
	if not reached then
		local rec = activeRec(name)
		if rec and coverOver(rec.button) then return false, "covered" end
	end
	if not COMPARE[name] then return true end
	return COMPARE[name](shown)
end

-- Is `new` for another driver, seller, player or place than `old`? (BLANK: there was no offer. 4.2.1: or for another landing place, lands)
local function another(old, new)
	if old == BLANK then return true end
	if old.key or new.key then return not samePlayer(old.key, new.key) end
	return old.place ~= new.place and not samePlace(old.place, new.place)
		or old.lands ~= nil and new.lands ~= nil and old.lands ~= new.lands and not samePlace(old.lands, new.lands)
end

-- (2.9.6) One driver's fare: the rider agreed to the one the page opened with, or to a lower one it showed since (rec.agreed = { key,
-- copper, place }). A dearer one is on the button within a tenth of a second: a click at it asks nobody and says so, once (refuse), and
-- the next one is for the fare then shown. A place's button has the highest price it showed long enough instead (placePrice).
-- (2.9.12) The place he goes to is kept the same way: once the driver goes to another one, however long ago, a click says so first.
local function fareNow(d)
	if type(W.GuildRideWith) == "function" and call(W.GuildRideWith, d) == true then return 0 end -- on the house: no fare shown
	return N(d.price) or 0
end
-- afresh: the page has just opened with this offer, or the rider picked it. most: what was read of a place's price where it was picked.
-- till: when the button was last on the screen before that
local function agree(rec, afresh, most, till)
	local o, a = rec.offer, rec.agreed
	if rec.name ~= "request" then return end
	if not (o and o.key) then
		if rec.button:IsVisible() ~= true then return end -- (nobody reads it)
		if afresh then placePrice.Pick(most, till) end
		return placePrice.Say(o and o.place, o and o.max)
	end
	local fare = o.house and 0 or o.price
	if afresh or not a or not samePlayer(a.key, o.key) then
		rec.agreed = { key = o.key, copper = fare, place = o.place }
	elseif fare < a.copper then
		rec.agreed = { key = a.key, copper = fare, place = a.place } -- (a lower fare is no word about another place)
	end
end

-- The question for one button's record: what it shows now, and for half a second after that changed for the worse also what it
-- showed before, because nobody can have read the new words yet. What was for somebody or somewhere else can't be asked for now.
local function stillTrue(rec)
	local ok, why, d, limit = UI.StillTrue(rec.name, rec.offer, true)
	if not ok and why ~= "price" then return false, why end
	local reads = rec.was and now() < rec.wasUntil
	if reads and another(rec.was, rec.offer) then return false, "driver" end
	if not ok then return false, why end
	local a = rec.agreed
	if a and rec.name == "request" and samePlayer(a.key, rec.offer.key) and a.place and d.dest ~= a.place and not samePlace(d.dest, a.place) then return false, "place" end
	if a and rec.name == "request" and samePlayer(a.key, rec.offer.key) and fareNow(d) > a.copper then return false, "price" end
	if reads then
		ok, why, d, limit = UI.StillTrue(rec.name, rec.was, true)
		if not ok then return false, why end
	end
	return true, nil, d, limit
end

-- what a page said, copied into this file's own table; nil and why when it can't be a slot
local function copyOffer(name, shown)
	if type(shown) ~= "table" then return nil, "shown is no table" end
	local o = { key = S(shown.key), name = S(shown.name), place = S(shown.place), price = N(shown.price), max = N(shown.max),
		house = shown.house == true or nil, others = shown.house == true and S(shown.others) or nil, lands = S(shown.lands) } -- (4.2.1: lands)
	if name == "request" then
		if o.key and not o.price then return nil, "a driver without her price" end
		if not o.key and not o.place then return nil, "no driver and no place" end
	elseif (name == "heard" or name == "kick" or name == "eatsTarget") and not o.key then
		return nil, "no player"
	end
	return o
end
local FIELDS = { "key", "name", "place", "price", "max", "house", "others", "lands" } -- (4.2.1: "lands")
local function sameOffer(a, b)
	if a == b then return true end
	if not (a and b) then return false end
	for _, k in ipairs(FIELDS) do if a[k] ~= b[k] then return false end end
	return true
end

-- Must the player read `new` first, when `old` is what he has in mind? Always when it is for somebody or somewhere else, and when it
-- costs more or goes elsewhere for the same one (a place's price: placePrice). mine: what he picked himself (UI.Picked).
local function unread(name, old, new, mine)
	if another(old, new) then return not mine end
	if name == "kick" or name == "eatsTarget" or not new.key then return false end
	return (old.place ~= new.place and not samePlace(old.place, new.place)) or not new.house and (new.price or 0) > (old.price or 0)
		or (old.house and not new.house)
end

-- `old` counts until the new words can have been read: half a second from the redraw, or from the first frame that has them on the
-- screen when the game stood still between the two. (No frame at all: three seconds, never a button that is off for good.)
local function toRead(rec, old, t)
	local wait = {}
	rec.was, rec.wasUntil, rec.wait = old, t + 3, wait
	W.After(0, function()
		if rec.wait == wait then rec.wasUntil, rec.wait = (now() - t > OPENING and now() or t) + UNREAD, nil end
	end)
end

-- UI.Picked(name, most): the player has just picked himself what the button of this slot shows next: a driver's row, a place's tile.
-- Its next redraw counts from the first click. A page that does not say it loses nothing but the clicks of half a second. most (2.9.9): the price of that place that its tile has had long enough to be
-- read; a dearer one on the button has only just risen (KitMod.ReadPrice). (3.0.0) The page that opens by the same click says Picked too,
-- without a price: the one said a moment before, in the same frame and not used yet, stays.
function UI.Picked(name, most)
	if not COMPARE[name] then
		W.Error("UI.Picked", "no such slot: " .. tostring(name))
		return false
	end
	local t, before = now(), Slots.picked[name]
	most = N(most) or (before and before.at == t and before.most) or nil
	Slots.picked[name] = { at = t, most = most }
	return true
end
-- the pick that a redraw of this button answers; it is used up by it, whatever the redraw brought
local function takePick(name, button)
	local pick = Slots.picked[name]
	if not pick or button:IsVisible() ~= true then return nil end
	Slots.picked[name] = nil
	if now() - pick.at >= UNREAD then return nil end
	return true, pick.most
end

-- something about the slots changed: the invisible buttons are laid again in the next frame, and looked at for half a second
local waiting = false
local function layAgain()
	Slots.dirty = true
	lookUntil = now() + SETTLE
	if waiting or inCombat() then return end
	waiting = true
	W.After(0, function()
		waiting = false
		if inCombat() then return end
		if Slots.dirty and UI.SyncSecure then UI.SyncSecure() end
		settleLater()
	end)
end

local slotClick -- (below)
-- (3.0.0) Request takes no click in its first 0.4 s on the screen, and says so: the second half of a double-click on a driver's row, on
-- "Ride again" or on a card presses whatever the next page draws there, and nobody has read a price in that time. Counted from the
-- first frame that shows the button, so a slow frame doesn't use the time up. Request only: Cancel and Whisper answer at once.
local FRESH = 0.4
local function firstSeen(rec)
	local came = rec.cameAt
	rec.freshUntil = came + 3 -- (until that frame has been drawn)
	W.After(0, function() if rec.cameAt == came then rec.freshUntil = (now() - came > OPENING and now() or came) + FRESH end end)
end
-- The same for the second half of a double-click on what lay over it (a sheet's Accept, its cross): for a fifth of a second after that
-- went. No longer: a sheet needs a quarter to go, and the first click after it is gone has to book (2.9.3).
local justUncovered -- (below)
local AFTER_COVER = 0.2
local function tooFresh(rec)
	return rec ~= nil and rec.name == "request" and (now() < (rec.freshUntil or 0) or justUncovered(rec.button, AFTER_COVER))
end

local function hookSlot(rec)
	local b = rec.button
	if type(b.HookScript) ~= "function" then return end
	b:HookScript("OnShow", function()
		-- back on the screen: a page just opened, so its first click counts. Hidden and shown in one redraw is no opening.
		if rec.hidAt ~= now() then
			rec.cameAt, rec.was, rec.wait = now(), nil, nil
			-- (3.0.0) the page came by a click on a row that said a fare: that is what was read. The redraw uses the pick up, not this
			local pick = Slots.picked[rec.name]
			agree(rec, true, pick and now() - pick.at < UNREAD and pick.most or nil, rec.hidAt)
			firstSeen(rec)
		end
		W.Safe("slot", layAgain)
	end)
	b:HookScript("OnHide", function()
		rec.hidAt = now()
		W.Safe("slot", layAgain)
	end)
	b:HookScript("OnClick", function() W.Safe("slot click", slotClick, rec) end)
end

local serial = 0
function UI.Slot(name, button, shown, why)
	if not SLOT_KEY[name] or name == "share" or type(button) ~= "table" or type(button.IsVisible) ~= "function" then
		W.Error("UI.Slot", "no such slot, or no button: " .. tostring(name))
		return false, "slot"
	end
	local offer
	if shown ~= nil then
		local bad
		offer, bad = copyOffer(name, shown)
		local f = button
		for _ = 1, 40 do
			if type(f) ~= "table" then break end
			if f.wuberListed then offer, bad = nil, "a slot's button never stands in a list" break end
			f = type(f.GetParent) == "function" and f:GetParent() or nil
		end
		if bad then
			W.Error("UI.Slot", name .. ": " .. bad)
			why = "off"
		end
	end
	local rec = Slots.recs[button]
	if not rec then
		rec = { button = button, name = name, serial = 0, cameAt = now() }
		Slots.recs[button] = rec
		firstSeen(rec)
		hookSlot(rec)
	elseif rec.name ~= name then
		if not offer then return false, why or "off" end -- (another slot has this button now)
		rec.name, rec.offer, rec.was, rec.wait, rec.agreed, rec.heldFor = name, nil, nil, nil, nil, nil
	end
	if offer then Slots.said[name] = true end
	local t, mine, most = now(), takePick(name, button)
	local opens = t - rec.cameAt < OPENING or mine
	if not sameOffer(rec.offer, offer) then
		local held = rec.was and t < rec.wasUntil and rec.was or nil
		local old = held or rec.offer or BLANK
		-- (a button that was not on the screen, or has only just come, showed nobody the old offer)
		local seen = t - rec.cameAt >= OPENING and (button:IsVisible() == true or rec.hidAt == t)
		if not seen or not COMPARE[name] then
			rec.was, rec.wait = nil, nil
		elseif not offer then
			-- off for this redraw: what it showed is remembered as long as nobody can have read what comes next
			rec.was, rec.wasUntil, rec.wait = old, t + UNREAD, nil
		elseif not unread(name, old, offer, mine) then
			rec.was, rec.wait = nil, nil
		elseif held and rec.offer and not unread(name, rec.offer, offer, mine) then
			rec.was = old -- (better than what came a moment ago, not than before that: the time goes on running)
		else
			toRead(rec, old, t)
		end
		rec.offer = offer
		layAgain()
	end
	agree(rec, opens, most)
	rec.why = not offer and why or nil
	if offer and Slots.last[name] ~= rec then
		Slots.last[name] = rec
		layAgain()
	end
	if offer then
		serial = serial + 1
		rec.serial = serial
	end
	return offer ~= nil, not offer and (why or "off") or nil
end

-- until when a hold keeps the slots off (UI.HoldSlots); 0 for none
local function holdUntil()
	local last = 0
	for owner, at in pairs(Slots.holds) do
		if at <= now() then Slots.holds[owner] = nil else last = math.max(last, at) end
	end
	return last
end

-- the window is not there for a click now, or something moves (ui.*); a button outside of it minds the holds only
local function windowBusy(which)
	local win = ui.win
	return not (win and win:IsShown()) or ui.moving or ui.splashing or ui.settingsOpen or ui.closing or animHolds(which)
end

-- the drawn button of a slot that a page has said (UI.Slot), when its invisible button may lie on it now
local function slotTarget(which)
	local rec = activeRec(NAME[which] or which)
	if not rec then return nil end
	local b, o = rec.button, rec.offer
	if b.inactive then return nil end
	if isDescendant(b, ui.win) then
		if windowBusy(which) then return nil end
	elseif which ~= "request" and holdUntil() > now() then
		return nil
	end
	if which == "request" then
		if o.key and requestBlock(o.key) or not o.key and placeBlock(o.place) then return nil end
	elseif which == "cancel" then
		local bs = bookingState()
		if not (cancellable(rideView()) or (bs and bs.active)) then return nil end
	end
	return b
end

-- What each overlay sits on, and whether it may be used now. The Drive tab's two (GO when
-- it would also post the advert, and the Advertise pill) come from Driver.lua. (3.0.0) A slot that a page has said is asked
-- first (slotTarget); the rest of this list is for the pages that don't say theirs yet.
local function oldTarget(which)
	local win = ui.win
	if which == "share" then
		-- the visible share pill of the current page or standalone card (UI.Share: flex, wrapped, cut, rank)
		if win and win:IsShown() and (ui.moving or ui.splashing or ui.settingsOpen or ui.closing or now() < ui.animUntil) then
			return nil
		end
		local Sh = UI.Share
		return Sh and call(Sh.Target) or nil
	end
	if which == "eats" then
		-- (2.6.0) the Mage's "Advertise deliveries" pill (Wuber Eats' console), wherever it is drawn
		if win and win:IsShown() and (ui.moving or ui.splashing or ui.settingsOpen or ui.closing or now() < ui.animUntil) then
			return nil
		end
		local Ea = W.Eats
		if type(Ea) ~= "table" or type(Ea.AdvertTarget) ~= "function" then return nil end
		return call(Ea.AdvertTarget)
	end
	if which == "eatsTarget" then
		-- (2.9.2) the Mage's "Target <buyer>" pill (Wuber Eats' hand-over), wherever it is drawn
		if win and win:IsShown() and (ui.moving or ui.splashing or ui.settingsOpen or ui.closing or now() < ui.animUntil) then
			return nil
		end
		local Ea = W.Eats
		if type(Ea) ~= "table" or type(Ea.TargetPill) ~= "function" then return nil end
		return call(Ea.TargetPill)
	end
	if not (win and win:IsShown()) or ui.moving or ui.splashing or ui.settingsOpen or ui.closing then return nil end
	if animHolds(which) then return nil end
	if which == "heard" then
		-- the Whisper pill of a heard seller on Home (UI.HeardBlock): the one under the pointer, else the first
		if ui.tab ~= "Ride" or ui.screen ~= "home" then return nil end
		local HB = UI.HeardBlock
		if type(HB) ~= "table" or not W.Heard or not W.Heard.On() then return nil end
		local pill, key = call(HB.Target)
		if not (pill and key) then return nil end
		if not W.Heard.Whisper(key) then return nil end -- not for a seller who is gone, asked lately or over the limit
		return pill
	end
	if which == "go" or which == "advert" then
		if ui.tab ~= "Drive" then return nil end
		local Dr = W.Driver
		if type(Dr) ~= "table" or type(Dr.AdvertTarget) ~= "function" then return nil end
		return call(Dr.AdvertTarget, which)
	end
	if which == "scrollKick" then
		if ui.tab ~= "Drive" then return nil end
		local Dr = W.Driver
		if type(Dr) ~= "table" or type(Dr.ScrollKickTarget) ~= "function" then return nil end
		local pill = call(Dr.ScrollKickTarget)
		return pill
	end
	if which == "scrollHop" then
		if ui.tab ~= "Ride" or ui.screen ~= "home" then return nil end
		local Sh = W.Mod and W.Mod("UI.Rider.ScrollHop")
		if type(Sh) ~= "table" or type(Sh.Target) ~= "function" then return nil end
		local pill = call(Sh.Target)
		return pill
	end
	return nil
end

local function overlayTarget(which, sheetUp)
	if sheetUp == true or (sheetUp == nil and modalSheetUp()) then return nil end
	local said = Slots.said[NAME[which] or which] == true
	local target
	if said then target = slotTarget(which) else target = oldTarget(which) end
	-- (a page that doesn't say its slots yet gets Request and Cancel back as its sheet begins to close, as before 3.0.0. All others post,
	-- whisper, share, target or remove somebody: they wait until the sheet is gone)
	said = said or which ~= "request" and which ~= "cancel"
	if target and coverOver(target, nil, nil, said) then return nil end
	local list = target and which ~= "request" and which ~= "cancel" and listOf(target) -- (those two are pinned, never in a list)
	if list then
		Slots.inList[list] = target
		if Slots.lists[list] then return nil end
	end
	return target
end

-- (settleLater: above, before overlayTarget, which uses it)

-- where an overlay lies: the pill's rect, the scale between them and UIParent's corner on the screen
local function overlaySig(l, bt, w, h, s, ox, oy)
	return ("%.1f:%.1f:%.1f:%.1f:%.4f:%.1f:%.1f"):format(l, bt, w, h, s, N(ox) or 0, N(oy) or 0)
end

-- (2.9.3) Highest strata/level along pill's parent chain up to (not including) UIParent / WorldFrame.
-- Returns top ancestor, maxStrata, maxRank, maxLevel, and the frame carrying that highest rank/level.
local function topAncestor(frame)
	local cur = frame
	local top, high = frame, frame
	local maxStrata, maxRank, maxLevel = nil, 0, 0
	for _ = 1, 20 do
		if not cur or cur == UIParent or cur == WorldFrame then break end
		top = cur
		local cs = cur.GetFrameStrata and cur:GetFrameStrata() or nil
		local cr = KitMod.StrataRank(cs)
		local cl = cur.GetFrameLevel and cur:GetFrameLevel() or 0
		if cr > maxRank or (cr == maxRank and cl > maxLevel) then
			maxStrata, maxRank, maxLevel, high = cs, cr, cl, cur
		elseif cr == maxRank and cl == maxLevel and cur == ui.win then
			high = cur
		end
		cur = type(cur.GetParent) == "function" and cur:GetParent() or nil
	end
	return top, maxStrata, maxRank, maxLevel, high
end

local function hookPillEnter(pill)
	if not (pill and not pill._wuberEnterSyncHooked and type(pill.HookScript) == "function") then return end
	pill._wuberEnterSyncHooked = true
	pill:HookScript("OnEnter", function()
		if inCombat() or not UI.SyncSecure then return end
		for _, ov in pairs(secure) do
			if ov._forwarding then return end
		end
		W.Safe("secure", UI.SyncSecure)
	end)
end

local resyncSeq = 0

local function placeOverlay(b, pill)
	if inCombat() then return end
	if not (pill and pill:IsVisible()) or pill.dockHold then -- (#16) dockHold: the pill is under the window while its sheet rises
		if b:IsShown() then b:Hide() end
		b.sig = nil
		return
	end
	hookPillEnter(pill)
	local l, bt, w, h
	if type(pill.GetRect) == "function" then
		l, bt, w, h = pill:GetRect()
		l, bt, w, h = N(l), N(bt), N(w), N(h)
	else
		l, bt = N(pill:GetLeft()), N(pill:GetBottom())
		w, h = N(pill:GetWidth()), N(pill:GetHeight())
	end
	local pe, ue = N(pill:GetEffectiveScale()), N(UIParent:GetEffectiveScale())
	if not (l and bt and w and h and pe and ue) or w <= 0 or h <= 0 or pe <= 0 or ue <= 0 then
		if b:IsShown() then b:Hide() end
		return
	end
	local s = pe / ue
	-- (3.0.0) only as far as it can be seen: what sticks out of its list is another place on the screen. Request and Cancel are
	-- pinned, never in a list: theirs is laid whole, also while their page slides in from the window's edge
	local sl, sb, sr, st = l * pe, bt * pe, (l + w) * pe, (bt + h) * pe
	if b.slot ~= "request" and b.slot ~= "cancel" then sl, sb, sr, st = seenEdges(pill) end
	if not sl then
		if b:IsShown() then b:Hide() end
		b.sig = nil
		return
	end
	if sl > l * pe + 0.01 or sb > bt * pe + 0.01 or sr < (l + w) * pe - 0.01 or st < (bt + h) * pe - 0.01 then
		l, bt, w, h = sl / pe, sb / pe, (sr - sl) / pe, (st - sb) / pe
	end
	local curStrata = b.GetFrameStrata and b:GetFrameStrata() or nil
	local curLevel = b.GetFrameLevel and b:GetFrameLevel() or nil
	local ps = pill.GetFrameStrata and pill:GetFrameStrata() or nil
	local pl = pill.GetFrameLevel and pill:GetFrameLevel() or nil
	local win = ui.win
	local ws = win and win.GetFrameStrata and win:GetFrameStrata() or nil
	local wl = win and win.GetFrameLevel and win:GetFrameLevel() or nil
	local map = type(WorldMapFrame) == "table" and WorldMapFrame or nil
	local mapShown = map and map.IsShown and (map:IsShown() == true) or false
	local animActive = (b == secure.request and now() < (N(ui.animUntil) or 0))
	if b:IsShown() and b.pill == pill and not animActive and (not b.movedAt or now() - b.movedAt >= SETTLE)
		and b._l == l and b._bt == bt and b._w == w and b._h == h and b._pe == pe and b._ue == ue
		and b._resyncSeq == resyncSeq and b.strata == curStrata and b.level == curLevel
		and b._ps == ps and b._pl == pl and b._ws == ws and b._wl == wl and b._mapShown == mapShown then
		return
	end
	-- (2.9.1) from UIParent's corner, wherever a UI addon put it (KitMod.ScreenOrigin): from the screen's corner the overlay
	-- lay beside the pill for those players and every click on Request fell on the pill ("One moment - click again")
	local ox, oy = KitMod.ScreenOrigin()
	local sig = b.sig
	if sig == nil or b._l ~= l or b._bt ~= bt or b._w ~= w or b._h ~= h or b._s ~= s or b._ox ~= ox or b._oy ~= oy then
		sig = overlaySig(l, bt, w, h, s, ox, oy)
	end
	-- (2.9.3) Read live strata/level of pill and its top-level ancestor (and of b itself, never trusting cached b.level/b.strata).
	-- When the window or standalone card is already at FULLSCREEN_DIALOG (WorldMapFrame open, overOptions, overPaused) or higher,
	-- SetToplevel raises within that strata and both would tie at 10000: escalate to TOOLTIP so a raise can never bury the overlay.
	local _, _, pRank, pLevel = topAncestor(pill)
	local fdRank = KitMod.StrataRank("FULLSCREEN_DIALOG")
	local strata, level
	if pRank >= fdRank then
		strata = "TOOLTIP"
		local base = (pRank > fdRank) and pLevel or 0
		level = math.min(10000, math.max(120, base + 100))
	else
		strata = "FULLSCREEN_DIALOG"
		level = math.min(10000, math.max(120, pLevel + 100))
	end
	-- over the open world map too (the game raises a map that opens after the overlay was placed)
	local mapLevel
	strata, mapLevel = KitMod.OverMap(strata, level, false)
	if curStrata ~= strata or curLevel ~= mapLevel then
		if curStrata ~= strata then b:SetFrameStrata(strata) end
		if curLevel ~= mapLevel then b:SetFrameLevel(mapLevel) end
	end
	b.level, b.strata = mapLevel, strata
	b._l, b._bt, b._w, b._h, b._pe, b._ue, b._resyncSeq = l, bt, w, h, pe, ue, resyncSeq
	b._s, b._ox, b._oy = s, ox, oy
	b._ps, b._pl, b._ws, b._wl, b._mapShown = ps, pl, ws, wl, mapShown
	if b.sig ~= sig then
		b:SetScale(s)
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - ox / pe, bt - oy / pe)
		b:SetSize(w, h)
		b.sig = sig
		b.movedAt = now()
	end
	if (b.movedAt and now() - b.movedAt < SETTLE) or (b == secure.request and now() < (N(ui.animUntil) or 0)) then settleLater() end
	b.pill = pill
	if not b:IsShown() then b:Show() end
	if KitMod.StrataRank(strata) == pRank and mapLevel <= pLevel and type(b.Raise) == "function" then
		call(b.Raise, b)
	end
end

---------------------------------------------------------------------------
-- (3.0.0) The clicks of a slot that no macro runs for: on the drawn button, and on an invisible one stuck in a fight
---------------------------------------------------------------------------

-- The second half of a double-click does no other slot's act: the page changed under the mouse, so Request twice would ask and
-- cancel at once, and Cancel twice would cancel and ask. All ways a click arrives go by it.
local TWICE, NEAR = 0.6, 12 -- seconds, pixels
local clickPoint -- (below)
local function clickedAt()
	local b = Slots.clicked
	if not b then return nil end
	local x, y = clickPoint(b)
	if x then return x, y end
	local l, bt, r, t = edgesOf(b)
	if l then return (l + r) / 2, (bt + t) / 2 end
	return nil
end
-- this click did the act of slot `name`
function did(name)
	local d = Slots.did
	d.name, d.at, d.second = name, now(), nil
	d.x, d.y = clickedAt()
end
-- is this click on `name` the second half of a double-click that did another slot's act?
local function tooSoon(name)
	local d = Slots.did
	if not d.name or d.name == name or now() - d.at > TWICE then return false end
	local x, y = clickedAt()
	if x and d.x and (math.abs(x - d.x) > NEAR or math.abs(y - d.y) > NEAR) then return false end
	d.second = name
	return true
end
local function sayTwice()
	local d = Slots.did
	if d.name == "request" and d.second == "cancel" then return UI.Toast(W.L["Request sent. Click again to cancel."], "info") end
	UI.Toast(d.name == "cancel" and W.L["Ride cancelled"] or W.L["One moment - click again"], "info")
end

-- lets go of what keeps the invisible buttons off (a drag the game never ended, the splash, an animation, a hold) and lays them
local function heal()
	local win = ui.win
	if ui.moving and win then
		ui.moving = false
		pcall(win.StopMovingOrSizing, win)
		W.Fire("WINDOW_DRAG", false)
		W.Safe("place", W.Mod("UI.Window").savePosition) -- (3.0.0) the window stays here, also at the next open
	end
	if ui.splashing and UI.EndSplash then W.Safe("splash", UI.EndSplash) end
	for owner in pairs(Slots.holds) do Slots.holds[owner] = nil end
	ui.animUntil = 0
	if UI.SyncSecure then UI.SyncSecure() end
end

-- (2.9.6) After "Their price has just changed." a click on that same offer does nothing for PRICE_HOLD seconds, without a word: it is
-- the second click of a double-click, and nobody has read the new price by then. (2.9.12) The same after a driver's new place.
local PRICE_HOLD = 0.6
local function held(rec)
	return rec ~= nil and rec.heldFor ~= nil and now() < rec.heldUntil and rec.offer ~= nil and not another(rec.heldFor, rec.offer)
end

-- A click that asks nobody says why, and the page draws what is true now; another offer at once: the player can read it from here
-- on, and UNREAD counts from its redraw. sending: the offer held, the request itself failed. rec: the button's record, for Request.
local function refuse(why, sending, rec)
	if why == "held" then return end
	if rec and rec.name == "request" and rec.offer and (why == "price" or why == "place" or why == "driver") then -- (told now: what is drawn next is what the next click is for)
		placePrice.Forget()
		if why ~= "driver" then rec.heldFor, rec.heldUntil = rec.offer, now() + PRICE_HOLD end
		local d = rec.offer.key and UI.Driver(rec.offer.key)
		if d then rec.agreed = { key = rec.offer.key, copper = fareNow(d), place = d.dest } end
	end
	if why == "covered" then
		if UI.SyncSecure then UI.SyncSecure() end
		return
	elseif why == "late" then
		if UI.SyncSecure then UI.SyncSecure() end
		return UI.Toast(W.L["One moment - click again"], "info")
	elseif why == "twice" then
		if UI.SyncSecure then UI.SyncSecure() end
		return sayTwice()
	end
	UI.Toast(BLOCK_TEXT[why or ""] or sending and W.L["Couldn't send the request"] or W.L["Can't request right now"], "warn")
	if (why == "price" or why == "place" or why == "driver") and UI.RefreshNow then UI.RefreshNow() end
	UI.Refresh(true)
end

-- the request itself, for what was shown: the driver by her key, the place with the booking's limit, or a place on the house, that
-- driver first. -> the ride, or nil and why
local function sendRequest(o, limit)
	local ride, why
	if o.others and bookingOn() then
		ride, why = call(W.Booking.Start, o.others, nil, o.key)
	elseif o.key then
		ride, why = call(W.RequestRide, o.key, o.house and 0 or nil)
	else
		ride, why = call(W.Booking.Start, o.place, limit, nil, placeMaxCopper(o.place))
	end
	if ride then did("request") end
	return ride, why
end

-- Asks without the whisper: in a fight, and out of one when something lies over the button's edge.
local function askQuietly(rec)
	if whisperOnly() then return UI.Toast(inCombat() and BLOCK_TEXT.combat or BLOCK_TEXT.under, "warn") end
	local ok, why, _, limit = stillTrue(rec)
	if not ok then return refuse(why, false, rec) end
	local ride
	ride, why = sendRequest(rec.offer, limit)
	if not ride then return refuse(why, true, rec) end
	if inCombat() then UI.Toast(W.L["Request sent. No whisper in combat."], "info") end
	ui.manual = "home"
	UI.Refresh(true)
end

local function planner(which)
	if which == "eats" then return W.Eats end
	return W.Driver
end
-- the advert buttons' own words and acts (UI.Driver, W.Eats); plan nil: no line went out with this click
local function advertClicked(which, plan)
	did(which)
	local P = planner(which)
	if type(P) == "table" and type(P.AdvertClicked) == "function" then call(P.AdvertClicked, which, plan) end
end

-- in a fight, each slot's own act: only Request and Cancel work then
local FIGHT = {
	request = askQuietly,
	cancel = function() doCancel(false) end,
	go = function() advertClicked("go") end,
	advert = function() advertClicked("advert") end,
	eats = function() UI.Toast(W.L["Not in combat."], "warn") end,
	eatsTarget = function()
		local Ea = W.Eats
		if type(Ea) == "table" and type(Ea.TargetClicked) == "function" then return call(Ea.TargetClicked, false) end
		UI.Toast(W.L["Not in combat."], "warn")
	end,
	share = function() UI.Toast(W.L["Share after combat"], "warn") end,
}
local function notNow() UI.Toast(W.L["Not in combat."], "warn") end

-- out of a fight a click reaches the drawn button only when the invisible one was not on it
local CALM = {
	cancel = FIGHT.cancel,
	go = FIGHT.go, -- (it opens; the line needs the invisible button)
	request = function(rec)
		if coverOver(rec.button) or modalSheetUp() then return askQuietly(rec) end
		local ok, why = stillTrue(rec)
		if not ok then return refuse(why, false, rec) end
		UI.RequestMissed() -- (2.9.1) let go of what kept the overlay off, lay it again, keep why
		UI.Toast(W.L["One moment - click again"], "info")
	end,
}
local function clickAgain(rec)
	local ok, why = stillTrue(rec)
	if not ok then return refuse(why) end
	if rec.name == "advert" and not call(planner("advert").AdvertPlan, "advert") then return advertClicked("advert") end
	if coverOver(rec.button) then return UI.Toast(BLOCK_TEXT.under, "warn") end
	heal()
	UI.Toast(W.L["One moment - click again"], "info")
end

-- The second half of a double-click on the cross of a sheet that lay over Cancel must not end the ride (nor whisper the driver). As long
-- as for Request (tooFresh).
local function closedOverCancel(rec) return rec ~= nil and rec.name == "cancel" and justUncovered(rec.button, AFTER_COVER) end

-- the drawn button's click (UI.Slot gives it). A greyed one says why by itself (b:SetOff).
function slotClick(rec)
	if rec.button.inactive then return end
	if not rec.offer then
		if rec.why and rec.why ~= "off" then UI.Toast(BLOCK_TEXT[rec.why] or rec.why, "warn") end
		return
	end
	Slots.clicked = rec.button
	if held(rec) then return end
	if tooSoon(rec.name) then return refuse("twice") end
	if tooFresh(rec) or closedOverCancel(rec) then return refuse("late") end
	if inCombat() then return (FIGHT[rec.name] or notNow)(rec) end
	return (CALM[rec.name] or clickAgain)(rec)
end

-- where this click fell, in pixels; nil when the mouse is not on the button that got it (a click made by code)
function clickPoint(b)
	local x, y = call(GetCursorPosition)
	x, y = N(x), N(y)
	local l, bt, r, t = edgesOf(b)
	if x and y and l and x >= l and x <= r and y >= bt and y <= t then return x, y end
	return nil
end

-- Every drawn button a stuck click may be meant for, in UI.Slot's words or a page's own: fn(button, record or nil, slot name)
local function eachDrawn(fn)
	for b, rec in pairs(Slots.recs) do fn(b, rec, rec.name) end
	local v = W.Driver and W.Driver.ui and W.Driver.ui.console
	if type(v) == "table" then
		if not Slots.said.go then fn(v.open, nil, "go") end
		if not Slots.said.advert then fn(v.advert, nil, "advert") end
		if not Slots.said.kick then fn(v.scrollKickPill, nil, "kick") end
	end
	for _, e in ipairs(W.Mod("UI.Share").pills or {}) do fn(e.pill, nil, "share") end
	for key, b in pairs(secure) do
		local name = NAME[key] or key
		if not Slots.said[name] and name ~= "share" then fn(b.pill, nil, name) end
	end
end

-- The drawn button under this click on the stuck invisible button b, the highest one: button, record, slot name, x, y.
local function drawnUnder(b)
	local x, y = clickPoint(b)
	local bl, bb, br, bt = edgesOf(b)
	local best = {}
	if not bl then return nil end
	local win = ui.win
	eachDrawn(function(f, rec, name)
		if type(f) ~= "table" or f == best.button or f:IsVisible() ~= true then return end
		-- (not ui.moving: who clicks here is not dragging the window, so a drag still going on is one whose end was lost)
		if isDescendant(f, win) and (ui.settingsOpen or name == "request" and ui.closing) then return end
		local l, bo, r, t = seenEdges(f)
		if not l then return end
		local area = (math.min(r, br) - math.max(l, bl)) * (math.min(t, bt) - math.max(bo, bb))
		if x then
			if x < l or x > r or y < bo or y > t then return end
			area = 1
		elseif math.min(r, br) - math.max(l, bl) <= 0.5 or math.min(t, bt) - math.max(bo, bb) <= 0.5 then
			return
		end
		if not best.button or area > best.area + 1 or (area > best.area - 1 and standsOver(f, best.button)) then
			best.button, best.rec, best.name, best.area = f, rec, name, area
			best.x, best.y = (math.min(r, br) + math.max(l, bl)) / 2, (math.min(t, bt) + math.max(bo, bb)) / 2
		end
	end)
	return best.button, best.rec, best.name, x or best.x, y or best.y
end

-- A click on an invisible button that a fight left where it was (it can't be hidden or moved then). It belongs to the drawn slot
-- button under the mouse now, whichever slot that is, and does that one's act in a fight. Never the act of the slot the invisible
-- button used to belong to. Something that lies over the drawn button there takes the click.
local function stuckClick(b)
	local button, rec, name, x, y = drawnUnder(b)
	if not button then
		if b.slot == "request" then return UI.Toast(rideActive() and BLOCK_TEXT.active or W.L["Can't request in combat"], "warn") end
		if b.slot ~= "cancel" and b.slot ~= "go" and b.slot ~= "advert" then (FIGHT[b.slot] or notNow)() end -- (words only)
		return
	end
	local over = coverOver(button, x, y)
	if over then
		if over.open == false or over.leaving then return UI.Toast(W.L["One moment - click again"], "info") end -- (on its way out)
		return UI.Toast(BLOCK_TEXT.under, "warn")
	end
	if rec and (button.inactive or not rec.offer) then -- (a button that is off: why, and no act)
		local said = button.inactive and button.wuberOffer and button.wuberOffer.why or rec.why
		local words = BLOCK_TEXT[said or ""] or (said ~= "off" and S(said)) or (name == "request" and W.L["Can't request in combat"]) -- (a toast)
		if not words then return notNow() end
		return UI.Toast(words, "warn")
	end
	if held(rec) then return end
	if tooSoon(name) then return refuse("twice") end
	if tooFresh(rec) or closedOverCancel(rec) then return refuse("late") end
	return (FIGHT[name] or notNow)(rec)
end

-- What the invisible button b may do with this click, out of a fight: the record of the button it lies on, when that is still on
-- the screen, nothing lies over the mouse and what it shows still holds. nil and why else.
local function goAhead(b)
	local pill = b.pill
	local rec = pill and Slots.recs[pill]
	if not (rec and rec.name == b.slot and rec.offer and pill:IsVisible() == true and not pill.inactive) then return nil, "off" end
	if coverOver(pill, clickPoint(b)) then return nil, "covered" end
	local ok, why, d, limit = stillTrue(rec)
	if not ok then return nil, why end
	return rec, nil, d, limit
end

-- The mouse is on the invisible button b, but what it serves is drawn somewhere else by now (a list moved it, no redraw came yet).
local function leftBehind(b, pill)
	local x, y = clickPoint(b)
	if not x then return false end
	local l, bt, r, t = seenEdges(pill)
	return not l or x < l - 1 or x > r + 1 or y < bt - 1 or y > t + 1
end

-- The button that the invisible button b lay on went away under the mouse. Nothing is done; when another slot's button is drawn there
-- now, the player hears that the next click counts.
local function pageMoved(b)
	local button, _, name, x, y = drawnUnder(b)
	if button and not coverOver(button, x, y) then return refuse(tooSoon(name) and "twice" or "late") end
	UI.SyncSecure()
end

-- (3.0.0) A click within half a second after a sheet or a card over the button went away was meant for that (a double click on its
-- cross): it must not post, whisper or share what lay under it.
function justUncovered(b, seconds)
	local l, bt = clickPoint(b)
	local r, t = l, bt
	if not l then l, bt, r, t = edgesOf(b) end -- (a click by a key or by code has no place: what lay over any part of the button counts)
	for _, g in pairs(Slots.gone) do
		if now() - g[1] < (seconds or UNREAD) and (not l or r >= g[2] and t >= g[3] and l <= g[4] and bt <= g[5]) then return true end
	end
	return false
end

-- The same for the slots that a page may still arm the old way (go, advert, eats, eatsTarget, heard, kick, scroll): true or nil,
-- and why is kept for the click's end.
local function mayGo(b)
	if tooSoon(b.slot) then
		b.why = "twice"
		return nil
	end
	local pill = overlayTarget(SLOT_KEY[b.slot])
	if pill == nil then return nil end
	if leftBehind(b, pill) then
		b.why = "late"
		return nil
	end
	if justUncovered(b) then
		b.why = "late"
		return nil
	end
	if not Slots.said[b.slot] then return true end
	local rec, why = goAhead(b)
	b.why = why
	return rec
end

local makeSecure
local function isDriverOrCrew()
	local pclass
	if type(UnitClass) == "function" then _, pclass = call(UnitClass, "player") end
	if pclass == "WARLOCK" then return true end
	local Dr = W.Drive
	if type(Dr) == "table" and type(Dr.Role) == "function" then
		local role = call(Dr.Role)
		return role == "driver" or role == "helper"
	end
	return false
end
local function ensureScrollKickButton()
	if secure.scrollKick then return end
	if not (isDriverOrCrew() or overlayTarget("scrollKick") ~= nil) then return end
	secure.scrollKick = makeSecure("WuberScrollKickButton", "kick", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if not mayGo(self) then return end
		local Dr = W.Driver
		local _, name = call(Dr and Dr.ScrollKickTarget)
		if not name then return end
		local macro = checkKickMacro("/uninvite " .. name)
		self.armed, self.sent = name, macro ~= nil
		if not macro then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
	end, function(self, armed)
		if armed then -- (the page looks whether they are out, and says so when they are not)
			local Dr = W.Driver
			if Dr and type(Dr.OnScrollKicked) == "function" then call(Dr.OnScrollKicked, armed, self.sent) end
		elseif self.why then
			return refuse(self.why)
		end
		UI.Refresh(true)
	end)
end
local function ensureScrollHopButton()
	if secure.scrollHop or W.SCROLL_HOP_ON ~= true then return end
	secure.scrollHop = makeSecure("WuberScrollHopButton", "scroll", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if not mayGo(self) then return end
		local Sh = W.Mod and W.Mod("UI.Rider.ScrollHop")
		local _, itemId = call(Sh and Sh.Target)
		if not itemId then return end
		local macro = checkItemMacro("/use item:" .. tostring(itemId))
		if not macro then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = itemId
	end, function(_, armed)
		if armed then
			local Sh = W.Mod and W.Mod("UI.Rider.ScrollHop")
			if Sh and type(Sh.UsedScroll) == "function" then call(Sh.UsedScroll) end
		end
		UI.Refresh(true)
	end)
end
-- Lays the secure buttons over their pills (out of combat only).
local syncing = false
local function runSync()
	Slots.dirty = false
	if W.SCROLL_HOP_ON == true and not secure.scrollHop then ensureScrollHopButton() end
	if not secure.scrollKick then ensureScrollKickButton() end
	-- (the first-open guide's card lies over the page; its own file says so once it is built from UI.Float)
	if ui.coach and not Slots.covers[ui.coach] then UI.Cover(ui.coach, true) end
	local sheetUp = modalSheetUp()
	if secure.request then placeOverlay(secure.request, not sheetUp and overlayTarget("request", false) or nil) end
	if secure.cancel then placeOverlay(secure.cancel, not sheetUp and overlayTarget("cancel", false) or nil) end
	if secure.go then placeOverlay(secure.go, not sheetUp and overlayTarget("go", false) or nil) end
	if secure.advert then placeOverlay(secure.advert, not sheetUp and overlayTarget("advert", false) or nil) end
	if secure.eats then placeOverlay(secure.eats, not sheetUp and overlayTarget("eats", false) or nil) end
	if secure.eatsTarget then placeOverlay(secure.eatsTarget, not sheetUp and overlayTarget("eatsTarget", false) or nil) end
	if secure.share then placeOverlay(secure.share, not sheetUp and overlayTarget("share", false) or nil) end
	if secure.heard then placeOverlay(secure.heard, not sheetUp and overlayTarget("heard", false) or nil) end
	if secure.scrollKick then placeOverlay(secure.scrollKick, not sheetUp and overlayTarget("scrollKick", false) or nil) end
	if secure.scrollHop then placeOverlay(secure.scrollHop, not sheetUp and overlayTarget("scrollHop", false) or nil) end
	-- the big driver button docks over its slot on the Drive tab, else floats (Driver.lua)
	local Dr = W.Driver
	if type(Dr) == "table" and type(Dr.SyncDock) == "function" then call(Dr.SyncDock) end
end
function UI.SyncSecure()
	if inCombat() or syncing then return end
	syncing = true
	local ok, err = pcall(runSync)
	syncing = false
	if not ok then W.Error("SyncSecure", err) end
end

local function hideOverlays()
	if inCombat() then return end
	for _, b in pairs(secure) do
		b:SetAttribute("macrotext", "")
		b:Hide()
		b.sig = nil
	end
end

local function forward(b, script, pill)
	pill = pill or b.pill
	if not pill then return end
	local fn = ownScript(pill, script)
	if fn then pcall(fn, pill) end
end

local function fwdEnter(self)
	self._forwarding = true
	pcall(forward, self, "OnEnter")
	self._forwarding = nil
end
local function fwdLeave(self) forward(self, "OnLeave") end
local function fwdDown(self) forward(self, "OnMouseDown") end
local function fwdUp(self) forward(self, "OnMouseUp") end

local function securePreClick(self, button, down)
	if not down then W.Crumb("click " .. tostring(self._name)) end
	Slots.clicked = self
	local ok, err = pcall(self._pre, self, button, down)
	if not ok then
		self.armed = nil
		W.Error("secure button", err)
	end
end

local function securePostClick(self, _, down)
	if down then return end
	local armed = self.armed
	self.armed = nil
	local fight = inCombat()
	if not fight then self:SetAttribute("macrotext", "") end
	local ok, err
	Slots.clicked = self
	if fight and not armed then ok, err = pcall(stuckClick, self) else ok, err = pcall(self._post, self, armed) end
	if armed and self.slot ~= "request" and self.slot ~= "cancel" then did(self.slot) end -- (those two say it when it is done)
	if not ok then W.Error("secure button", err) end
end

makeSecure = function(name, slot, pre, post)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:SetSize(10, 10)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameLevel(120)
	b:RegisterForClicks("LeftButtonUp")
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "")
	b:Hide()
	b._name, b.slot, b._pre, b._post = name, slot, pre, post
	b:SetScript("PreClick", securePreClick)
	b:SetScript("PostClick", securePostClick)
	-- the pill underneath shows hover and press
	b:SetScript("OnEnter", fwdEnter)
	b:SetScript("OnLeave", fwdLeave)
	b:SetScript("OnMouseDown", fwdDown)
	b:SetScript("OnMouseUp", fwdUp)
	return b
end

local function buildSecure()
	if secure.request then return end
	if inCombat() then
		if W.AfterCombat then W.AfterCombat(buildSecure) end
		return
	end
	secure.request = makeSecure("WuberRequestButton", "request", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if held(self.pill and Slots.recs[self.pill]) then
			self.why = "held"
			return
		end
		local rec, why, d, limit = goAhead(self)
		if tooSoon("request") then rec, why = nil, "twice" elseif tooFresh(rec) then rec, why = nil, "late" end
		if not rec then
			self.why = why
			return
		end
		local o = rec.offer
		local macro
		if o.key then
			macro = requestMacro(d.key, d)
			if not macro then return end
		else
			-- the place's plan, made once in this click: its first driver gets the whisper, the booking the same limit
			local first = d.drivers[1]
			macro = requestMacro(first.key, first.driver or first)
		end
		if macro then
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
		end
		self.armed = { name = "request", offer = o, was = rec.was, wasUntil = rec.wasUntil, limit = limit, agreed = rec.agreed, rec = rec }
	end, function(self, armed)
		if armed then
			local ok, why, _, limit = stillTrue(armed)
			if not ok then return refuse(why, false, armed.rec) end
			local ride
			ride, why = sendRequest(armed.offer, limit)
			if not ride and why then UI.Toast(BLOCK_TEXT[why] or W.L["Couldn't send the request"], "warn") end
			ui.manual = "home"
			UI.Refresh(true)
		elseif self.why == "off" then
			-- its button went away under the mouse: nothing is asked; the one that is drawn now works with the next click
			if not activeRec("request") then return pageMoved(self) end
			UI.RequestMissed()
			UI.Toast(W.L["One moment - click again"], "info")
		else
			refuse(self.why, true, self.pill and Slots.recs[self.pill])
		end
	end)
	secure.cancel = makeSecure("WuberCancelButton", "cancel", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		local rec, why = goAhead(self)
		if tooSoon("cancel") then rec, why = nil, "twice" elseif closedOverCancel(rec) then rec, why = nil, "late" end
		if not rec then
			self.why = why
			return
		end
		local rv = rideView()
		local bs = bookingState()
		if not (cancellable(rv) or (bs and bs.active)) then return end
		local macro = rv and cancelMacro(rv)
		if not macro then
			self.armed = "quiet"
			return
		end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = "whisper"
	end, function(self, armed)
		if self.why == "twice" or self.why == "late" then return refuse(self.why) end
		if self.why == "off" then
			-- the page changed under the mouse before this button moved along: another Cancel drawn there cancels, without the whisper
			local button, rec, name, x, y = drawnUnder(self)
			if name == "cancel" and rec and rec.offer and not button.inactive and not coverOver(button, x, y) then
				if closedOverCancel(rec) then return refuse("late") end
				return doCancel(false)
			end
			return pageMoved(self)
		end
		if self.why then return UI.SyncSecure() end
		doCancel(armed == "whisper")
	end)
	-- the Drive tab: GO ONLINE that also posts the advert, and the Advertise pill. The line is
	-- only set here, in the click itself, when Driver.lua's plan allows it (out of combat,
	-- not within 15 min of the last, a public channel joined). (2.6.0) which = "eats": the Mage's
	-- advert, planned by Wuber Eats (W.Eats.AdvertPlan / AdvertClicked) the same way.
	local function advertButton(name, which)
		return makeSecure(name, which, function(self, _, down)
			self.armed, self.why = nil, nil
			if down or inCombat() then return end
			self:SetAttribute("macrotext", "")
			local Dr = planner(which)
			if type(Dr) ~= "table" or type(Dr.AdvertPlan) ~= "function" then return end
			if not mayGo(self) then return end
			local plan = call(Dr.AdvertPlan, which)
			local macro = type(plan) == "table" and S(plan.macro)
			if not macro or macro:find("[\r\n|]") or #macro > 255 or not macro:match("^/%d+ %S") then
				self.armed = false
				return
			end
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
			self.armed = plan
		end, function(self, armed)
			if self.why then return refuse(self.why) end
			if armed == nil then return pageMoved(self) end -- (what it lay on is gone; false: it may go ahead, without a line)
			advertClicked(which, type(armed) == "table" and armed or nil)
			UI.Refresh(true)
		end)
	end
	secure.go = advertButton("WuberGoButton", "go")
	secure.advert = advertButton("WuberAdvertButton", "advert")
	-- (2.6.0) the Mage's Eats advert: only when Wuber Eats is built in (its code switch, Eats/Switch.lua)
	if type(W.Eats) == "table" then secure.eats = advertButton("WuberEatsAdvertButton", "eats") end
	-- (2.9.2) the Mage's "Target <buyer>": "/target <buyer>" (W.Eats.TargetMacro), set only in the click itself, emptied after;
	-- never in combat. Targeting needs a secure button: Wuber never calls TargetUnit.
	if type(W.Eats) == "table" then
		secure.eatsTarget = makeSecure("WuberEatsTargetButton", "eatsTarget", function(self, _, down)
			self.armed, self.why = nil, nil
			if down or inCombat() then return end
			self:SetAttribute("macrotext", "")
			if not mayGo(self) then return end
			local macro = targetMacro()
			if not macro then return end
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
			self.armed = true
		end, function(self, armed)
			if self.why then return refuse(self.why) end
			local Ea = W.Eats
			if type(Ea) == "table" and type(Ea.TargetClicked) == "function" then
				call(Ea.TargetClicked, armed == true)
			elseif type(Ea) == "table" and type(Ea.RefreshConsole) == "function" then
				call(Ea.RefreshConsole)
			end
		end)
	end
	-- the share pills: "/p <line>", "/ra <line>", or "/g <line>" (guild pills),
	-- set only in the click itself by UI.Share from the pill under it, emptied after; never in combat
	secure.share = makeSecure("WuberShareButton", "share", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		local pill = overlayTarget("share")
		local Sh = UI.Share
		if tooSoon("share") then
			self.why = "twice"
			return
		end
		if not (pill and Sh) then return end
		if coverOver(pill, clickPoint(self)) or leftBehind(self, pill) then
			self.why = coverOver(pill, clickPoint(self)) and "covered" or "late"
			return
		end
		if justUncovered(self) then
			self.why = "late"
			return
		end
		local macro, line = call(Sh.Macro, pill)
		if macro and line ~= call(W.Mod("UI.Share").Line, pill) then
			self.why = "driver" -- (not the line that was drawn: nothing goes, and the page draws again)
			return
		end
		macro = S(macro)
		if not macro or macro:find("[\r\n|]") or #macro > 255 or not (macro:match("^/r?[ap] %S") or macro:match("^/g %S")) then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = { pill = pill, line = line }
	end, function(self, armed)
		local Sh = UI.Share
		if type(armed) == "table" and Sh then
			call(Sh.Shared, armed.pill, armed.line)
		elseif self.why then
			if Sh then W.Safe("share", Sh.Sync) end
			return refuse(self.why)
		end
		UI.Refresh(true)
	end)
	-- the Whisper pill of a heard seller (Heard in chat): "/w <name> WTB summon to <place>[ for <money>]", set only in the click itself
	-- from W.Heard.Whisper (the sender, Wuber's own place and W.Money: nothing of the seller's text), emptied after; never in combat
	secure.heard = makeSecure("WuberHeardButton", "heard", function(self, _, down)
		self.armed, self.why = nil, nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		local rec = mayGo(self)
		if not rec then return end
		local key
		if rec == true then key = call(UI.HeardBlock and UI.HeardBlock.Key) else key = rec.offer.key end
		local line, to = nil, nil
		if key and W.Heard then line, to = W.Heard.Whisper(key) end
		if not (line and to) then return end
		local macro = checkMacro("/w " .. to .. " " .. line)
		if not macro then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = key
	end, function(self, armed)
		if armed then
			if W.Heard then W.Heard.Whispered(armed) end
		elseif self.why then
			return refuse(self.why)
		end
		UI.Refresh(true)
	end)
	ensureScrollKickButton()
	ensureScrollHopButton()
	UI.secure = secure
end

-- COVER of UI.Slot("request", button, { place =, max = }) (Where to? still arms its button this way; one at a time).
-- shown (copper, optional): the highest price the button says, the limit of the booking a click on it starts (clickBlock).
-- lands (optional, 4.2.1): where the button says the rider lands; a click asks nobody when the first driver asked now goes elsewhere.
-- ui.armedPlace stays readable: UI.Window follows an armed button that stands outside of the window by it.
function UI.ArmPlaceRequest(button, place, shown, lands)
	local before = ui.armedPlace and ui.armedPlace.button
	place = S(place)
	if button and place then
		if before and before ~= button then UI.Slot("request", before, nil) end
		ui.armedPlace = { button = button, place = place }
		UI.Slot("request", button, { place = place, max = shown, lands = lands })
	else
		if not button or before == button then ui.armedPlace = nil end
		if button or before then UI.Slot("request", button or before, nil) end
	end
	if not inCombat() and UI.SyncSecure then UI.SyncSecure() end
end

---------------------------------------------------------------------------
-- (3.0.0) What lies over the page, what keeps the slots off for a moment, and which buttons they are on
---------------------------------------------------------------------------

local function protected(f)
	local ok, yes = pcall(f.IsProtected, f)
	return not ok or W.Plain(yes) == true
end

-- In a fight the big button can't move out of the way and can't ask first: a frame outside of the window that lies over it goes
-- above it. (A sheet inside the window goes there with the window: D.SyncDock.) Back in its own layer after the fight.
local function liftCovers()
	local big = rawget(_G, "WuberDriveButton")
	if type(big) ~= "table" or big:IsVisible() ~= true then return end
	local l, b, r, t = edgesOf(big)
	if not l then return end
	for f, c in pairs(Slots.covers) do
		if f:IsVisible() == true and not isDescendant(f, ui.win) and not standsOver(f, big) and not protected(f) then
			local fl, fb, fr, ft = edgesOf(f)
			if fl and fl < r and fr > l and fb < t and ft > b then
				c.strata, c.level = c.strata or f:GetFrameStrata(), c.level or f:GetFrameLevel()
				local top = KitMod.StrataRank("TOOLTIP")
				local over = KitMod.StrataRank(big:GetFrameStrata()) >= top and (N(big:GetFrameLevel()) or 0) + 20 or c.level
				f:SetFrameStrata("TOOLTIP")
				f:SetFrameLevel(math.min(10000, over))
			end
		end
	end
end
local function putBack(f, c)
	if not c.strata then return end
	if f:GetFrameStrata() == "TOOLTIP" then
		f:SetFrameStrata(c.strata)
		f:SetFrameLevel(c.level)
	end
	c.strata, c.level = nil, nil
end

-- frame lay over the page until now (told once for each time it was up: by its OnHide, or by the "off" that comes before that)
local function wentAway(frame)
	local c = Slots.covers[frame]
	if not (c and c.up) then return end
	c.up = nil
	for f, g in pairs(Slots.gone) do if now() - g[1] >= UNREAD then Slots.gone[f] = nil end end
	local l, b, r, t = edgesOf(frame)
	if l then Slots.gone[frame] = { now(), l, b, r, t } end
end

local function coversChanged()
	if not inCombat() then
		if UI.SyncSecure then UI.SyncSecure() end
		return layAgain() -- (a sheet rises, a card is put in its place: looked at again for half a second)
	end
	local Dr = W.Driver
	if type(Dr) == "table" and type(Dr.SyncDock) == "function" then call(Dr.SyncDock) end
	liftCovers()
end

-- UI.Cover(frame, on): frame lies over the page now (a sheet with its dim, a floating card), or no longer. The slots under it
-- are covered while it is visible, touches their button and stands above it: a hidden frame covers nothing, so a forgotten
-- "off" can't stop a summon. Told twice is harmless.
function UI.Cover(frame, on)
	if type(frame) ~= "table" or type(frame.IsVisible) ~= "function" then return false end
	local c = Slots.covers[frame]
	if on then
		Slots.covers[frame] = c or {}
		if frame:IsVisible() == true then Slots.covers[frame].up = true end
		if not frame.wuberCoverHooked and type(frame.HookScript) == "function" then
			frame.wuberCoverHooked = true
			for _, script in ipairs({ "OnShow", "OnHide" }) do
				frame:HookScript(script, function()
					local rec = Slots.covers[frame]
					if not rec then return end
					if script == "OnHide" then W.Safe("UI.Cover", wentAway, frame) else rec.up = true end
					W.Safe("UI.Cover", coversChanged)
				end)
			end
		end
	elseif c then
		W.Safe("UI.Cover", wentAway, frame)
		putBack(frame, c)
		Slots.covers[frame] = nil
	else
		return true
	end
	coversChanged()
	return true
end
W.On("PLAYER_REGEN_ENABLED", function()
	for f, c in pairs(Slots.covers) do W.Safe("UI.Cover", putBack, f, c) end
	if UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
end)

-- UI.HoldSlots(owner, seconds): no slot while something slides (at most a second; it ends by itself). Request goes on following
-- its button out of a fight (animHolds). UI.ReleaseSlots(owner): it stands still. ui.animUntil says until when.
function UI.HoldSlots(owner, seconds)
	seconds = N(seconds)
	if owner == nil or not seconds or seconds <= 0 then
		W.Error("UI.HoldSlots", "needs an owner and seconds")
		return false
	end
	seconds = math.min(seconds, 1)
	Slots.holds[owner] = now() + seconds
	local before = N(ui.animUntil) or 0
	if before ~= Slots.heldTo then Slots.animWas = before end -- (somebody else's: it stays when the holds go)
	Slots.heldTo = math.max(before, holdUntil())
	ui.animUntil = Slots.heldTo
	if UI.SyncSecure then UI.SyncSecure() end
	W.After(seconds + 0.02, function() if UI.SyncSecure then UI.SyncSecure() end end)
	return true
end
function UI.ReleaseSlots(owner)
	if owner == nil or not Slots.holds[owner] then return false end
	Slots.holds[owner] = nil
	if ui.animUntil == Slots.heldTo then
		Slots.heldTo = math.max(Slots.animWas or 0, holdUntil())
		ui.animUntil = Slots.heldTo
	end
	if UI.SyncSecure then UI.SyncSecure() end
	return true
end

-- UI.SlotButtons() -> { [slot] = the drawn button }: every slot that is on, in a fight too. A slot that no page has said (UI.Slot)
-- answers with the button its invisible one was last laid over.
function UI.SlotButtons()
	local out = {}
	for name, key in pairs(SLOT_KEY) do
		local rec = activeRec(name)
		local b = rec and rec.button
		if not b and not Slots.said[name] then
			b = name == "share" and call(W.Mod("UI.Share").Drawn) or secure[key] and secure[key].pill
		end
		if b and b:IsVisible() == true and not b.inactive then out[name] = b end
	end
	return out
end

---------------------------------------------------------------------------
-- (2.9.1) Is the Request overlay where it should be? (/wuber status, and a click that reached the pill itself)
---------------------------------------------------------------------------

-- the Request pill on the screen now (a driver's card, a place card, an armed Request elsewhere), if any
local function requestPillShown()
	local rec = activeRec("request")
	if rec and not rec.button.inactive then return rec.button end
	return nil
end

-- why the overlay is off the pill on purpose now (a word for /wuber status), or nil
local function holdReason()
	if modalSheetUp() then return "sheet" end
	if ui.moving then return "moving" end
	if ui.splashing then return "splash" end
	if ui.settingsOpen then return "settings" end
	if ui.closing then return "closing" end
	if now() < (N(ui.animUntil) or 0) then return "animating" end
	return nil
end

-- UI.RequestButtonState() -> "ready" | "notbuilt" | "combat" | "notplaced", reason | "off", px | "covered", frame name
-- (2.9.1) the frames the game says are under the pointer, top first (GetMouseFoci; the older GetMouseFocus: one), or nil
local function mouseFoci()
	if type(GetMouseFoci) == "function" then
		local ok, list = pcall(GetMouseFoci)
		if ok and type(list) == "table" then return list end
	elseif type(GetMouseFocus) == "function" then
		local ok, one = pcall(GetMouseFocus)
		if ok and one ~= nil then return { one } end
	end
	return nil
end

-- a frame's name for /wuber status: its own, else its nearest named parent's and its kind ("WuberFrame > Button")
local function frameLabel(f)
	if type(f) ~= "table" then return "?" end
	local okn, name = pcall(function() return f:GetName() end)
	name = okn and W.Str(name)
	if name and name ~= "" then return name end
	local okk, kind = pcall(function() return f:GetObjectType() end)
	kind = okk and W.Str(kind) or "Frame"
	local at = W.Plain((call(f.GetParent, f)))
	for _ = 1, 20 do
		if not at then break end
		local okp, pn = pcall(function() return at:GetName() end)
		pn = okp and W.Str(pn)
		if pn and pn ~= "" then return pn .. " > " .. kind end
		at = W.Plain((call(at.GetParent, at)))
	end
	return "unnamed " .. kind
end

-- (2.9.1) the frame that takes a click on the Request button instead of its overlay, or nil: the pointer is over the pill
-- (or the overlay) and the top frame there is neither the overlay nor a part of it (another addon's frame, the pill itself)
local function isMouseOverFrame(f)
	if not f or type(f.IsMouseOver) ~= "function" then return false end
	local ok, over = pcall(f.IsMouseOver, f)
	return ok and W.Plain(over) == true
end

local function topOver(b, pill, duringClick)
	local foci = mouseFoci()
	if not foci or foci[1] == nil then return nil end
	if not duringClick then
		local over = false
		for _, f in ipairs(foci) do
			if f == b or f == pill or isDescendant(f, pill) or isDescendant(f, b) then
				over = true
				break
			end
		end
		if not over and (isMouseOverFrame(b) or isMouseOverFrame(pill)) then
			over = true
		end
		if not over then return nil end
	end
	local top = foci[1]
	if top == b or isDescendant(top, b) or top == UIParent or top == WorldFrame then return nil end
	return top
end
-- (3.0.0) one of the game's own frames under the pointer may not be asked by an addon: then nobody is named, and the overlay is
-- laid again all the same (an error here would end the click without a word)
local function clickBlocker(...)
	local good, top = pcall(topOver, ...)
	return good and top or nil
end

function UI.RequestButtonState()
	local b = secure.request
	if not b then return "notbuilt" end
	if inCombat() then return "combat" end
	local pill = requestPillShown()
	if not pill then return "ready" end -- (nothing to lie over now: it is laid when a Request button shows)
	local target = overlayTarget("request")
	if target ~= pill then
		local _, why = UI.StillTrue("request", activeRec("request").offer)
		return "notplaced", holdReason() or why or "page"
	end
	if not b:IsShown() then return "notplaced", "hidden" end
	local bl, bb, be = N(b:GetLeft()), N(b:GetBottom()), N(b:GetEffectiveScale())
	local pl, pb, pe = N(pill:GetLeft()), N(pill:GetBottom()), N(pill:GetEffectiveScale())
	if not (bl and bb and be and pl and pb and pe) then return "notplaced", "nopos" end
	local bw, bh = N(b:GetWidth()), N(b:GetHeight())
	local pw, ph = N(pill:GetWidth()), N(pill:GetHeight())
	local off = math.max(math.abs(bl * be - pl * pe), math.abs(bb * be - pb * pe))
	if bw and bh and pw and ph then
		off = math.max(off, math.abs((bl + bw) * be - (pl + pw) * pe), math.abs((bb + bh) * be - (pb + ph) * pe))
	end
	if off > 2 then return "off", math.floor(off + 0.5) end
	-- (2.9.3) the pill or its top-level ancestor (or ui.win) in a higher strata, or in the same strata at/above the overlay
	local br = KitMod.StrataRank(S(call(b.GetFrameStrata, b)))
	local bl = N(call(b.GetFrameLevel, b)) or 0
	local _, _, pRank, pLevel, highFrame = topAncestor(pill)
	if pRank > br or (pRank == br and pLevel >= bl) then
		return "covered", frameLabel(highFrame or pill)
	end
	local win = ui.win
	if win and isDescendant(pill, win) then
		local wr = KitMod.StrataRank(S(call(win.GetFrameStrata, win)))
		local wl = N(call(win.GetFrameLevel, win)) or 0
		if wr > br or (wr == br and wl >= bl) then
			return "covered", (win.GetName and win:GetName()) or "WuberFrame"
		end
	end
	-- (2.9.1) the pointer is on the button and the game says another frame is on top there: name it
	local blocker = clickBlocker(b, pill)
	if blocker then return "covered", frameLabel(blocker) end
	return "ready"
end

-- the /wuber status line
function UI.RequestButtonLine()
	local state, why = UI.RequestButtonState()
	local line
	if state == "notbuilt" then
		line = W.L["Request button: not set up yet."]
	elseif state == "notplaced" then
		line = W.Lf("Request button: not placed (%s).", tostring(why))
	elseif state == "off" then
		line = W.Lf("Request button: %s px off the button.", tostring(why))
	elseif state == "covered" then
		line = W.Lf("Request button: covered by %s.", tostring(why))
	else
		line = W.L["Request button: ready."]
	end
	local miss = ui.requestMiss
	if miss and now() - (N(miss.at) or 0) < 600 then
		line = line .. " " .. W.Lf("Last missed click: %s.", tostring(miss.why))
	end
	return line
end

-- A click reached the Request pill itself, out of combat, for a request that may go: the overlay was not over it. What may be
-- left over is let go (a drag the game never ended, the splash, an animation), the overlay is laid again (level and place) and
-- why it was missing is kept for /wuber status. The caller asks for the second click.
function UI.RequestMissed()
	local state, why = UI.RequestButtonState()
	local said = state == "ready" and "late" or (why and (state .. " " .. tostring(why)) or state)
	-- (2.9.1) the frame the game had on top where the click fell (GetMouseFoci), when it was not the overlay: /wuber status
	-- names the exact frame that took the click ("covered" names it already)
	local b, pill = secure.request, requestPillShown()
	local top = b and pill and state ~= "covered" and clickBlocker(b, pill, true) or nil
	local topName = top and frameLabel(top) or nil
	if topName then
		if state == "ready" then
			said = "covered " .. topName
		else
			said = said .. ", top: " .. topName
		end
	end
	ui.requestMiss = { at = now(), why = said, top = topName or (state == "covered" and why or nil) }
	W.Crumb("request missed " .. tostring(ui.requestMiss.why))
	heal()
end

-- (2.9.1) the game's interface scale or window size changed: UIParent moved or grew, the overlays follow at once
-- (2.9.3) If triggered during combat (e.g. EllesmereUI UIParent:SetScale), defer via W.AfterCombat so overlays re-align on combat end.
local resyncPending = false
local function resync()
	resyncSeq = resyncSeq + 1
	if inCombat() then
		if not resyncPending and type(W.AfterCombat) == "function" then
			resyncPending = true
			W.AfterCombat(function()
				resyncPending = false
				if not inCombat() and UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
			end)
		end
		return
	end
	if UI.SyncSecure then W.Safe("secure", UI.SyncSecure) end
end
W.On("UI_SCALE_CHANGED", resync)
W.On("DISPLAY_SIZE_CHANGED", resync)
W.On("PLAYER_ENTERING_WORLD", resync)
-- (2.9.3) UI addons (e.g. EllesmereUI) call UIParent:SetScale(...) at login / 2s / 5s / live WITHOUT firing UI_SCALE_CHANGED;
-- hooksecurefunc catches it in the same call stack, taint-free, out of combat.
local upScaleHooked = false
local function hookUIParentScale()
	if upScaleHooked or type(hooksecurefunc) ~= "function" or type(UIParent) ~= "table" or type(UIParent.SetScale) ~= "function" then return end
	upScaleHooked = true
	local busy = false
	hooksecurefunc(UIParent, "SetScale", function()
		if busy then return end
		busy = true
		resync()
		busy = false
	end)
end
W.OnLogin(hookUIParentScale)
hookUIParentScale()

-- gold came or went: what can be asked for may have changed
W.On("PLAYER_MONEY", function() UI.Refresh(true) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.BLOCK_TEXT = BLOCK_TEXT
Mod.buildSecure = buildSecure
Mod.clickBlock = clickBlock
Mod.doCancel = doCancel
Mod.hideOverlays = hideOverlays
Mod.hookPillEnter = hookPillEnter
Mod.landsAt = landsAt -- (4.2.1: for the rider's pages, UI/Rider/Confirm.lua)
Mod.mouseOn = mouseOn
Mod.needTip = needTip
Mod.needWords = needWords
Mod.ownScript = ownScript
Mod.standsOver = standsOver
Mod.placeBlock = placeBlock
Mod.placeMaxCopper = placeMaxCopper
Mod.placePlan = placePlan
Mod.requestBlock = requestBlock
Mod.requestMacro = requestMacro
