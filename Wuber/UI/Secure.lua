-- Module: UI.Secure
-- Purpose: The secure Request/Cancel macro buttons, the advert/go overlays and the share overlay
--   (WuberShareButton): macros, overlay placement, UI.SyncSecure, combat lock handling. (2.6.0) A third advert overlay,
--   WuberEatsAdvertButton (which = "eats"), over the Mage's "Advertise deliveries" pill (W.Eats, guarded: made only when
--   Wuber Eats is built in, never shown in combat; the line is set only in the click itself from Eats.AdvertPlan).
--   (2.9.2) WuberEatsTargetButton (which = "eatsTarget") over the Mage's "Target <buyer>" pill: "/target <buyer>" from
--   Eats.TargetMacro, set only in the click, out of combat. WuberEatsPortalButton (which = "eatsPortal") over the Mage's
--   "Portal to <city>" pill: "/cast <portal spell>" from Eats.PortalMacro, the same way.
-- API: UI.SyncSecure, UI.ArmPlaceRequest, UI.RequestButtonState, UI.RequestButtonLine, UI.RequestMissed
-- Internals: BLOCK_TEXT, blockToast, buildSecure, cardBlock, cardSeen, cardToast, clickBlock, combatRequest, doCancel, hideOverlays,
--   requestBlock, requestMacro, settleLater, priceHeld, animHolds, mouseFoci, frameLabel, clickBlocker, placeSaid, ui.placePrice
--   (an overlay whose pill moved looks again every 0.1 s for half a second, so it follows a rising sheet)
-- Uses: UI.Kit
-- Later: UI.Share (Target, Macro, Shared: the share pill under WuberShareButton), UI.Rider.HeardRows (UI.HeardBlock.Target, Key: the Whisper pill under WuberHeardButton), Net.Heard (W.Heard.Whisper, Whispered)
-- Events: listens On UI_SCALE_CHANGED, On DISPLAY_SIZE_CHANGED; fires WINDOW_DRAG (UI.RequestMissed: a drag left hanging)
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
	nobody = W.L["No open driver under your price limit"],
	nonet = W.L["The network is unavailable"],
	price = W.L["Their price has just changed."], -- (clickBlock) every driver now asks more than the button said; (cardBlock) this one does
} end)

local function placeMaxCopper()
	local g = tonumber(W.db and W.db.bookMaxGold)
	if not g or g ~= g then g = 10 end
	g = math.max(1, math.min(20, math.floor(g + 0.5)))
	return g * 10000
end

local function bookingOn()
	return type(W.Booking) == "table" and W.Booking.ON == true
end

local function bookingState()
	return bookingOn() and type(W.Booking.State) == "function" and call(W.Booking.State) or nil
end

local function placePlan(place, cap)
	if not bookingOn() or type(W.Booking.Plan) ~= "function" then return nil end
	return call(W.Booking.Plan, place, cap or placeMaxCopper())
end

local function samePlace(a, b)
	if type(W.SamePlace) == "function" then return call(W.SamePlace, a, b) == true end
	return a == b
end

local function placeBlock(place)
	place = S(place)
	if not place then return "gone" end
	if W.net and W.net.cantSend then return "nonet" end
	local bs = bookingState()
	if rideActive() or (bs and bs.active) then return "active" end
	if type(W.AlreadyAt) == "function" and call(W.AlreadyAt, place, true) then return "here" end
	local plan = placePlan(place)
	if not (plan and plan.drivers and #plan.drivers > 0) then
		if inGroup() and type(W.drivers) == "table" then
			local maxC = placeMaxCopper()
			local me = myKey()
			for _, d in pairs(W.drivers) do
				if type(d) == "table" and d.key ~= me and not (type(W.IsHidden) == "function" and call(W.IsHidden, d.key))
					and samePlace(d.dest, place) and d.state == "open" and (N(d.price) or 0) <= maxC and not inGroupWith(d.key) then
					return "group", plan
				end
			end
		end
		return "nobody", plan
	end
	return nil, plan
end

-- The price the place buttons (Home's and the place's page) have shown long enough to be read: KitMod.ReadPrice.
-- placeSaid(button, place, copper): UI.Rider.Confirm and UI.ArmPlaceRequest say what they draw on it.
ui.placePrice = KitMod.ReadPrice(samePlace)
local function placeSaid(button, place, copper)
	button.shownMax = N(copper)
	ui.placePrice.Say(place, copper)
end

-- A click on a place's Request button: placeBlock, the plan and the booking's price limit. The rider agreed to the
-- highest price the button said when it was drawn (button.shownMax, set with its words by placeSaid), and not to one that
-- has only just risen there (ui.placePrice), so that is the limit for every driver asked, never more than the one in
-- Settings; a button that said no price keeps the Settings limit. "price": there are drivers, but all of them ask more.
local function clickBlock(button, place)
	local why, plan = placeBlock(place)
	local limit = placeMaxCopper()
	local shown = button and N(button.shownMax)
	if shown then shown = math.min(shown, ui.placePrice.Read(place) or shown) end
	if why or not shown or shown >= limit then return why, plan, limit end
	plan = placePlan(place, shown)
	if not (plan and plan.drivers and #plan.drivers > 0) then return "price", plan, shown end
	return nil, plan, shown
end

-- The second click of a double-click comes before anybody can read the new price: after that refusal a click on the same
-- page's Request button does nothing for PRICE_HOLD seconds (no request, no words). A flag the click handlers read: the
-- secure button itself is not changed by it, in a fight or out of one.
local PRICE_HOLD = 0.6
local priceHold = nil -- { page, till }
local function askPage() return tostring(ui.screen) .. "|" .. tostring(ui.confirmKey) .. "|" .. tostring(ui.placeName) end
local function priceHeld() return priceHold ~= nil and now() < priceHold.till and priceHold.page == askPage() end

-- Says why a click asked nobody; after a change of price (or, on a driver's card, of place) the page is drawn again as it is now.
local function blockToast(why, other)
	UI.Toast(BLOCK_TEXT[why or ""] or other, "warn")
	if why == "price" or why == "place" then
		priceHold = { page = askPage(), till = now() + PRICE_HOLD }
		if why == "price" then ui.placePrice.Forget() end -- (told now: the price it is drawn with next is the one the next click is for)
		UI.Refresh(true)
	end
end

-- One driver's card (however it was opened): the rider agreed to the price the card opened with, or to a lower one it
-- showed since. ui.cardPrice = { key, copper, dest } holds it; the card draws a new price within a tenth of a second, too soon to
-- be read, so a click at a higher one asks nobody, says so once, and the next click is for the price then shown.
-- (2.9.12) dest: the place the card opened with, kept the same way: a click asks nobody once the driver goes to another one.
-- cardSeen(d, agreed): UI.Rider.Confirm says which driver it draws; agreed: the card opens now (or a click was just refused).
local function cardFare(d)
	if type(W.GuildRideWith) == "function" and call(W.GuildRideWith, d) == true then return 0 end -- on the house: no fare shown
	return N(d.price) or 0
end

local function cardSeen(d, agreed)
	local seen, fare = ui.cardPrice, cardFare(d)
	if agreed or not seen or seen.key ~= d.key then
		ui.cardPrice = { key = d.key, copper = fare, dest = d.dest }
	elseif fare < seen.copper then
		seen.copper = fare -- (the place stays the one agreed to)
	end
end

-- A click on that card's Request button: requestBlock, "place" when the driver now goes to another place than that (two names
-- of one place are the same: W.SamePlace), and "price" when the driver now asks more.
local function cardBlock(key)
	local why, d = requestBlock(key)
	local seen = ui.cardPrice
	if not why and seen and seen.key == d.key then
		if seen.dest ~= d.dest and not samePlace(seen.dest, d.dest) then
			why = "place"
		elseif cardFare(d) > seen.copper then
			why = "price"
		end
	end
	return why, d
end

local function cardToast(why, other)
	local d = (why == "price" or why == "place") and UI.Driver(ui.confirmKey)
	if d then
		cardSeen(d, true)
		if why == "place" then other = W.Lf("Summon to %s", W.PlaceLabel(d.dest)) end
	end
	blockToast(why, other)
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

-- "/uninvite Name-Realm" checked: one line, no pipe or slash in target, at most 255 bytes.
local function checkKickMacro(macro)
	macro = S(macro)
	if not macro or macro:find("[\r\n|]") or #macro > 255 then return nil end
	local kickTarget = macro:match("^/uninvite (%S+)$")
	if not kickTarget or kickTarget:find("/", 1, true) then return nil end
	return "/uninvite " .. kickTarget, kickTarget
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
		macro = "/w " .. tostring(target) .. " WTB summon to " .. d.dest .. " for " .. money(d.price)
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
local function doCancel(whispered)
	local rv = rideView()
	local bs = bookingState()
	if bs and bs.active then
		call(W.Booking.Cancel)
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
	for _ = 1, 20 do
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
local function onSettle()
	settling = false
	if UI.SyncSecure then UI.SyncSecure() end
end
local function settleLater()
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

local function armedPlaceTarget()
	local ap = ui.armedPlace
	if not (ap and ap.button and ap.place and ap.button:IsVisible() and not ap.button.inactive) then return nil end
	local win = ui.win
	if isDescendant(ap.button, win) then
		if not (win and win:IsShown()) or ui.moving or ui.splashing or ui.settingsOpen or ui.closing or animHolds("request") then
			return nil
		end
	end
	if placeBlock(ap.place) then return nil end
	return ap.button, ap.place
end

local function confirmActive()
	local win = ui.win
	return win and win:IsShown() and ui.tab == "Ride" and ui.screen == "confirm"
		and not (ui.moving or ui.splashing or ui.settingsOpen or ui.closing or animHolds("request"))
end

local function activePlaceTarget()
	if confirmActive() then
		if ui.placeName and not ui.confirmKey then
			if not placeBlock(ui.placeName) then
				local scr = ui.screens and ui.screens.confirm
				if scr and scr.request then return scr.request, ui.placeName end
			end
			return nil
		end
		if ui.confirmKey then return nil end
	end
	return armedPlaceTarget()
end

-- True while a modal sheet (Report a bug, Improve Wuber, netreport, Send feedback, Raincheck offer) is open over the window.
local function modalSheetUp()
	if ui.rcOffer ~= nil and type(ui.rcOffer.IsVisible) == "function" and ui.rcOffer:IsVisible() == true then
		return true
	end
	local B = UI.Bug
	if type(B) ~= "table" then return false end
	return (type(B.Shown) == "function" and call(B.Shown) == true)
		or (type(B.ImproveShown) == "function" and call(B.ImproveShown) == true)
		or (type(B.NetReportShown) == "function" and call(B.NetReportShown) == true)
		or (type(B.FeedbackShown) == "function" and call(B.FeedbackShown) == true)
end

-- What each overlay sits on, and whether it may be used now. The Drive tab's two (GO when
-- it would also post the advert, and the Advertise pill) come from Driver.lua.
local function overlayTarget(which, sheetUp)
	if sheetUp == true or (sheetUp == nil and modalSheetUp()) then return nil end
	local win = ui.win
	if which == "request" then
		local placeBtn = activePlaceTarget()
		if placeBtn then return placeBtn end
	end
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
	if which == "eatsPortal" then
		-- the Mage's "Portal to <city>" pill (Wuber Eats' hand-over), wherever it is drawn
		if win and win:IsShown() and (ui.moving or ui.splashing or ui.settingsOpen or ui.closing or now() < ui.animUntil) then
			return nil
		end
		local Ea = W.Eats
		if type(Ea) ~= "table" or type(Ea.PortalPill) ~= "function" then return nil end
		return call(Ea.PortalPill)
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
	if ui.tab ~= "Ride" then return nil end
	local scr = ui.screens and ui.screens[ui.screen]
	if not scr then return nil end
	if which == "request" then
		if ui.screen ~= "confirm" or not ui.confirmKey then return nil end
		if requestBlock(ui.confirmKey) then return nil end
		return scr.request
	else
		local rv = rideView()
		local bs = bookingState()
		if not (cancellable(rv) or (bs and bs.active)) then return nil end
		return scr.cancel
	end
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
	-- lay beside the pill for those players and every click on Request fell on the pill ("One moment - click Request again")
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

-- (red-team a) an overlay the fight left up (it cannot be hidden or moved then) may be over nothing now: the window shut,
-- another page opened, or the window was dragged away. Its click acts only while the pill it was laid over is still
-- on the screen AND still where the overlay lies (the place placeOverlay saw: b.sig).
local function overPill(b)
	local pill = b.pill
	if not (pill and pill:IsVisible() == true) then return false end
	local l, bt, w, h
	if type(pill.GetRect) == "function" then
		l, bt, w, h = pill:GetRect()
		l, bt, w, h = N(l), N(bt), N(w), N(h)
	else
		l, bt = N(pill:GetLeft()), N(pill:GetBottom())
		w, h = N(pill:GetWidth()), N(pill:GetHeight())
	end
	local pe, ue = N(pill:GetEffectiveScale()), N(UIParent:GetEffectiveScale())
	if not (l and bt and w and h and pe and ue) or ue <= 0 then return false end
	local ox, oy = KitMod.ScreenOrigin()
	return b.sig == overlaySig(l, bt, w, h, pe / ue, ox, oy)
end

-- A click on the Request overlay in a fight. The overlay is put away as a fight begins (UI.Window),
-- but if the lockdown came first it stays over the pill with an empty macro (nothing protected runs).
-- Book as the pill does in a fight (UI.Rider.Confirm): the request goes, the whisper doesn't. Only
-- while the open card's own Request pill is under it, for a driver who can still be asked;
-- W.RequestRide sends nothing again for a ride already asked for, so one click is one request.
local function combatPlaceRequest(b, place)
	local pill = b.pill
	if not (place and pill and overPill(b) and pill:IsVisible() and not pill.inactive) then
		UI.Toast(W.L["Can't request in combat"], "warn")
		return
	end
	if isDescendant(pill, ui.win) and not (ui.win and ui.win:IsShown() and not (ui.closing or ui.settingsOpen or ui.moving)) then
		UI.Toast(W.L["Can't request in combat"], "warn")
		return
	end
	local why, _, limit = clickBlock(pill, place)
	local ride
	if not why then ride, why = call(W.Booking.Start, place, limit) end
	if not ride then
		blockToast(why, W.L["Couldn't send the request"])
		return
	end
	UI.Toast(W.L["Request sent. No whisper in combat."], "info")
	ui.manual = "home"
	UI.Refresh(true)
end

local function combatRequest(b)
	local key, win = ui.confirmKey, ui.win
	local scr = ui.screens and ui.screens.confirm
	local pill = scr and scr.request
	if not (key and pill and b.pill == pill and overPill(b) and ui.tab == "Ride" and ui.screen == "confirm" and win and win:IsShown()
		and pill:IsVisible() and not pill.inactive and not (ui.closing or ui.settingsOpen or ui.moving)) then
		UI.Toast(W.L["Can't request in combat"], "warn")
		return
	end
	local ride
	local why = cardBlock(key)
	if not why then ride, why = call(W.RequestRide, key) end
	if not ride then
		cardToast(why, W.L["Couldn't send the request"])
		return
	end
	UI.Toast(W.L["Request sent. No whisper in combat."], "info")
	ui.manual = "home"
	UI.Refresh(true)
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
	secure.scrollKick = makeSecure("WuberScrollKickButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if overlayTarget("scrollKick") == nil then return end
		local Dr = W.Driver
		local _, name = call(Dr and Dr.ScrollKickTarget)
		if not name then return end
		local macro = checkKickMacro("/uninvite " .. name)
		if not macro then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = name
	end, function(_, armed)
		if armed then
			local Dr = W.Driver
			if Dr and type(Dr.OnScrollKicked) == "function" then call(Dr.OnScrollKicked, armed) end
		elseif inCombat() then
			UI.Toast(W.L["Not in combat."], "warn")
		end
		UI.Refresh(true)
	end)
end
local function ensureScrollHopButton()
	if secure.scrollHop or W.SCROLL_HOP_ON ~= true then return end
	secure.scrollHop = makeSecure("WuberScrollHopButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if overlayTarget("scrollHop") == nil then return end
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
		elseif inCombat() then
			UI.Toast(W.L["Not in combat."], "warn")
		end
		UI.Refresh(true)
	end)
end
-- Lays the secure buttons over their pills (out of combat only).
local syncing = false
local function runSync()
	if W.SCROLL_HOP_ON == true and not secure.scrollHop then ensureScrollHopButton() end
	if not secure.scrollKick then ensureScrollKickButton() end
	local sheetUp = modalSheetUp()
	if secure.request then placeOverlay(secure.request, not sheetUp and overlayTarget("request", false) or nil) end
	if secure.cancel then placeOverlay(secure.cancel, not sheetUp and overlayTarget("cancel", false) or nil) end
	if secure.go then placeOverlay(secure.go, not sheetUp and overlayTarget("go", false) or nil) end
	if secure.advert then placeOverlay(secure.advert, not sheetUp and overlayTarget("advert", false) or nil) end
	if secure.eats then placeOverlay(secure.eats, not sheetUp and overlayTarget("eats", false) or nil) end
	if secure.eatsTarget then placeOverlay(secure.eatsTarget, not sheetUp and overlayTarget("eatsTarget", false) or nil) end
	if secure.eatsPortal then placeOverlay(secure.eatsPortal, not sheetUp and overlayTarget("eatsPortal", false) or nil) end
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
	local fn = pill:GetScript(script)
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
	if not inCombat() then self:SetAttribute("macrotext", "") end
	local ok, err = pcall(self._post, self, armed)
	if not ok then W.Error("secure button", err) end
end

makeSecure = function(name, pre, post)
	local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
	b:SetSize(10, 10)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameLevel(120)
	b:RegisterForClicks("LeftButtonUp")
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", "")
	b:Hide()
	b._name, b._pre, b._post = name, pre, post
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
	secure.request = makeSecure("WuberRequestButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		if priceHeld() then return end
		local button, place = activePlaceTarget()
		if place then
			local why, plan, limit = clickBlock(button, place)
			if why then return end
			local first = plan and plan.drivers and plan.drivers[1]
			local d = first and (first.driver or first)
			local macro = d and requestMacro(first.key, d)
			if macro then
				self:SetAttribute("type", "macro")
				self:SetAttribute("macrotext", macro)
			end
			self.armed = { place = place, maxCopper = limit }
			return
		end
		local key = ui.confirmKey
		local why, d = cardBlock(key)
		if why then return end
		local macro = requestMacro(d.key, d)
		if not macro then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = d.key
	end, function(self, armed)
		if not armed and priceHeld() then return end
		if type(armed) == "table" and armed.place then
			local ride, why = call(W.Booking.Start, armed.place, armed.maxCopper)
			if not ride and why then UI.Toast(BLOCK_TEXT[why] or W.L["Couldn't send the request"], "warn") end
			ui.manual = "home"
			UI.Refresh(true)
		elseif armed then
			local ride, why = call(W.RequestRide, armed)
			if not ride and why then UI.Toast(BLOCK_TEXT[why] or W.L["Couldn't send the request"], "warn") end
			ui.manual = "home"
			UI.Refresh(true)
		elseif inCombat() then
			local ap = ui.armedPlace
			if ap and self.pill == ap.button and ap.place then
				combatPlaceRequest(self, ap.place)
			elseif ui.placeName and not ui.confirmKey and self.pill == (ui.screens and ui.screens.confirm and ui.screens.confirm.request) then
				combatPlaceRequest(self, ui.placeName)
			else
				combatRequest(self)
			end
		else
			local ap = ui.armedPlace
			local why
			if ap and self.pill == ap.button and ap.place then
				why = clickBlock(ap.button, ap.place)
			elseif ui.placeName and not ui.confirmKey then
				why = clickBlock(self.pill, ui.placeName)
			else
				why = cardBlock(ui.confirmKey)
			end
			cardToast(why, W.L["Couldn't send the request"])
		end
	end)
	secure.cancel = makeSecure("WuberCancelButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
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
		if armed == nil and inCombat() and not overPill(self) then return end
		doCancel(armed == "whisper")
	end)
	-- the Drive tab: GO ONLINE that also posts the advert, and the Advertise pill. The line is
	-- only set here, in the click itself, when Driver.lua's plan allows it (out of combat,
	-- not within 15 min of the last, a public channel joined). (2.6.0) which = "eats": the Mage's
	-- advert, planned by Wuber Eats (W.Eats.AdvertPlan / AdvertClicked) the same way.
	local function planner(which)
		if which == "eats" then return W.Eats end
		return W.Driver
	end
	local function advertButton(name, which)
		return makeSecure(name, function(self, _, down)
			self.armed = nil
			if down or inCombat() then return end
			self:SetAttribute("macrotext", "")
			local Dr = planner(which)
			if type(Dr) ~= "table" or type(Dr.AdvertPlan) ~= "function" then return end
			if overlayTarget(which) == nil then return end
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
			if armed == nil and inCombat() and not overPill(self) then return end
			local Dr = planner(which)
			if type(Dr) == "table" and type(Dr.AdvertClicked) == "function" then
				call(Dr.AdvertClicked, which, type(armed) == "table" and armed or nil)
			end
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
		secure.eatsTarget = makeSecure("WuberEatsTargetButton", function(self, _, down)
			self.armed = nil
			if down or inCombat() then return end
			self:SetAttribute("macrotext", "")
			local Ea = W.Eats
			if type(Ea) ~= "table" or type(Ea.TargetMacro) ~= "function" or overlayTarget("eatsTarget") == nil then return end
			local macro = S(call(Ea.TargetMacro))
			if not macro or #macro > 255 or not macro:match("^/target %S") or macro:sub(9):find("[%c|;/\\%[%]]") then return end
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
			self.armed = true
		end, function(_, armed)
			local Ea = W.Eats
			if type(Ea) == "table" and type(Ea.TargetClicked) == "function" then
				call(Ea.TargetClicked, armed == true)
			elseif type(Ea) == "table" and type(Ea.RefreshConsole) == "function" then
				call(Ea.RefreshConsole)
			end
		end)
	end
	-- the Mage's "Portal to <city>": "/cast <portal spell>" (W.Eats.PortalMacro), set only in the click itself, emptied after;
	-- never in combat
	if type(W.Eats) == "table" then
		secure.eatsPortal = makeSecure("WuberEatsPortalButton", function(self, _, down)
			self.armed = nil
			if down or inCombat() then return end
			self:SetAttribute("macrotext", "")
			local Ea = W.Eats
			if type(Ea) ~= "table" or type(Ea.PortalMacro) ~= "function" or overlayTarget("eatsPortal") == nil then return end
			local macro = S(call(Ea.PortalMacro))
			if not macro or #macro > 255 or not macro:match("^/cast %S") or macro:sub(7):find("[%c|;/\\%[%]]") then return end
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
			self.armed = true
		end, function()
			local Ea = W.Eats
			if type(Ea) == "table" and type(Ea.PortalClicked) == "function" then call(Ea.PortalClicked) end
		end)
	end
	-- the share pills: "/p <line>", "/ra <line>", or "/g <line>" (guild pills),
	-- set only in the click itself by UI.Share from the pill under it, emptied after; never in combat
	secure.share = makeSecure("WuberShareButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		local pill = overlayTarget("share")
		local Sh = UI.Share
		if not (pill and Sh) then return end
		local macro, line = call(Sh.Macro, pill)
		macro = S(macro)
		if not macro or macro:find("[\r\n|]") or #macro > 255 or not (macro:match("^/r?[ap] %S") or macro:match("^/g %S")) then return end
		self:SetAttribute("type", "macro")
		self:SetAttribute("macrotext", macro)
		self.armed = { pill = pill, line = line }
	end, function(_, armed)
		local Sh = UI.Share
		if type(armed) == "table" then
			if Sh then call(Sh.Shared, armed.pill, armed.line) end
		elseif inCombat() then
			UI.Toast(W.L["Share after combat"], "warn")
		end
		UI.Refresh(true)
	end)
	-- the Whisper pill of a heard seller (Heard in chat): "/w <name> WTB summon to <place>[ for <money>]", set only in the click itself
	-- from W.Heard.Whisper (the sender, Wuber's own place and W.Money: nothing of the seller's text), emptied after; never in combat
	secure.heard = makeSecure("WuberHeardButton", function(self, _, down)
		self.armed = nil
		if down or inCombat() then return end
		self:SetAttribute("macrotext", "")
		local HB = UI.HeardBlock
		if overlayTarget("heard") == nil or type(HB) ~= "table" then return end
		local key = call(HB.Key)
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
		elseif inCombat() then
			UI.Toast(W.L["Not in combat."], "warn")
		end
		UI.Refresh(true)
	end)
	ensureScrollKickButton()
	ensureScrollHopButton()
	UI.secure = secure
end

-- Arms a Request button (on Confirm, Home, or a standalone UIParent card) to start a place booking.
-- shown (copper, optional): the highest price the button says, the limit of the booking a click on it starts (clickBlock).
-- woke (optional): the button said something else until now ("Tell me when a driver opens") and the player tapped nothing: a
-- click already on its way does nothing (priceHeld: a flag, the secure button is not changed by it).
function UI.ArmPlaceRequest(button, place, shown, woke)
	if not button then
		ui.armedPlace = nil
		ui.placePrice.Say(nil)
		if not inCombat() and UI.SyncSecure then UI.SyncSecure() end
		return
	end
	place = S(place)
	if not place then
		if ui.armedPlace and ui.armedPlace.button == button then ui.armedPlace = nil end
		if not inCombat() and UI.SyncSecure then UI.SyncSecure() end
		return
	end
	placeSaid(button, place, shown)
	if woke then priceHold = { page = askPage(), till = now() + PRICE_HOLD } end
	ui.armedPlace = { button = button, place = place }
	if not button._wuberPlaceHooked and type(button.HookScript) == "function" then
		button._wuberPlaceHooked = true
		button:HookScript("OnShow", function() if not inCombat() and UI.SyncSecure then UI.SyncSecure() end end)
		button:HookScript("OnHide", function() if not inCombat() and UI.SyncSecure then UI.SyncSecure() end end)
		button:HookScript("OnClick", function(self)
			if self.inactive or priceHeld() then return end
			local ap = ui.armedPlace
			if not (ap and ap.button == self and ap.place) then return end
			if inCombat() then
				local why, _, limit = clickBlock(self, ap.place)
				if why then
					blockToast(why, W.L["Couldn't send the request"])
					return
				end
				local ride, rwhy = call(W.Booking.Start, ap.place, limit)
				if not ride and rwhy then
					UI.Toast(BLOCK_TEXT[rwhy] or W.L["Couldn't send the request"], "warn")
				else
					UI.Toast(W.L["Request sent. No whisper in combat."], "info")
					ui.manual = "home"
					UI.Refresh(true)
				end
			else
				local why = clickBlock(self, ap.place)
				if why then
					blockToast(why, W.L["Couldn't send the request"])
					return
				end
				UI.RequestMissed() -- (2.9.1) let go of what kept the overlay off, lay it again, keep why
				UI.Toast(W.L["One moment - click Request again"], "info")
			end
		end)
	end
	if not inCombat() and UI.SyncSecure then UI.SyncSecure() end
end

---------------------------------------------------------------------------
-- (2.9.1) Is the Request overlay where it should be? (/wuber status, and a click that reached the pill itself)
---------------------------------------------------------------------------

-- the Request pill on the screen now (a driver's card, a place card, an armed Request elsewhere), if any
local function requestPillShown()
	local ap = ui.armedPlace
	if ap and ap.button and ap.button:IsVisible() and not ap.button.inactive then return ap.button end
	local scr = ui.screens and ui.screens.confirm
	local p = scr and scr.request
	if p and p:IsVisible() and not p.inactive then return p end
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
	if okn and type(name) == "string" and name ~= "" then return name end
	local okk, kind = pcall(function() return f:GetObjectType() end)
	kind = (okk and type(kind) == "string") and kind or "Frame"
	local at = type(f.GetParent) == "function" and f:GetParent() or nil
	for _ = 1, 20 do
		if not at then break end
		local okp, pn = pcall(function() return at:GetName() end)
		if okp and type(pn) == "string" and pn ~= "" then return pn .. " > " .. kind end
		at = type(at.GetParent) == "function" and at:GetParent() or nil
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

local function clickBlocker(b, pill, duringClick)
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

function UI.RequestButtonState()
	local b = secure.request
	if not b then return "notbuilt" end
	if inCombat() then return "combat" end
	local pill = requestPillShown()
	if not pill then return "ready" end -- (nothing to lie over now: it is laid when a Request button shows)
	local target = overlayTarget("request")
	if target ~= pill then return "notplaced", holdReason() or (requestBlock(ui.confirmKey) or "page") end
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
	local win = ui.win
	if ui.moving and win then
		ui.moving = false
		pcall(win.StopMovingOrSizing, win)
		W.Fire("WINDOW_DRAG", false)
	end
	if ui.splashing and UI.EndSplash then W.Safe("splash", UI.EndSplash) end
	ui.animUntil = 0
	if UI.SyncSecure then UI.SyncSecure() end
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

-- internals other modules use (bound at load by later modules, or called late)
Mod.BLOCK_TEXT = BLOCK_TEXT
Mod.blockToast = blockToast
Mod.buildSecure = buildSecure
Mod.cardBlock = cardBlock
Mod.cardSeen = cardSeen
Mod.cardToast = cardToast
Mod.clickBlock = clickBlock
Mod.doCancel = doCancel
Mod.hideOverlays = hideOverlays
Mod.priceHeld = priceHeld
Mod.placeBlock = placeBlock
Mod.placeMaxCopper = placeMaxCopper
Mod.placePlan = placePlan
Mod.placeSaid = placeSaid
Mod.requestBlock = requestBlock
Mod.requestMacro = requestMacro
