-- Layout scenes for the Wuber Eats card (2.6.0: UI.Eats.Card, UI.Eats.Shop), the card alone at Ride home's width (UI.Kit
-- INNER), the Wuber window put away: so the sweep and the languages pass judge the card's own lines (Ride home's other
-- cards have their own shots). Installed by tests/layout/extra_screens.lua at its end (X.install calls this file's
-- install), so they work alone (--screen eats_card) and inside a whole sweep. The Mages heard, the card's state and the
-- order are stubs for the shot only (L.PhotoReset puts them back); each scene's hide closes the card again.
--   eats_card_one     the working card with one Mage delivering ("1 Mage delivering")
--   eats_card_list    the card opened on the Mage list: two Mages ("2 Mages delivering"), and the line a buyer reads when
--                     the Mage they picked stopped delivering ("That Mage isn't delivering any more")
--   eats_card_sheet   the order sheet for a Mage with water and food: both stack lines, the cap, the promise, Order
--   eats_card_ranks   the order sheet with rank picker (2.6.1 Mage: Stronger/Weaker, stepper, Ready now / Made to order)
--   eats_card_260     the order sheet for a 2.6.0 Mage (shows the "hasn't said what they can make" note)
--   eats_card_lower   the order sheet for a lower-level Mage (shows "This Mage's best")
--   eats_card_status  an accepted order: the status line and what was ordered, Cancel
--   eats_card_inn_wait  an accepted order while buyer is not resting: Inn hint shown
--   eats_card_inn_at    an accepted order while buyer is resting: fast-delivery Inn line shown
--   eats_card_inn_flight an accepted order while Mage is flying with scroll: wait-at-Inn flight line shown
--   eats_console      the Mage console: You can make, mixed ranks in bags, fee, advert
--   eats_offer        the Mage console with a ranked offer: buyer level, conjure hints, Accept / Decline
--   eats_offer_inn_at   the Mage console with accepted order, buyer resting and in group: Inn + scroll hint
--   eats_offer_inn_wait the Mage console with accepted order, buyer not resting: not-at-Inn + Ask button
--   eats_find         (2.9.2) the Mage console with an accepted order, the buyer in another zone: the buyer line and the
--                     compass line, Invite and Target on the hand-over
--   eats_more         (2.9.2) the Mage console with More open: You can make, the cap line, "Invite my buyers ..."
--   eats_tab_mage, eats_tab_buyer, eats_tab_empty  (#1282) the Eats tab
--   eats_portal_ride, eats_portal_open, eats_portal_drive, eats_portal_cast  Mage portals: Ride's card, Drive's card
--   home_eats_order   (2.8.0) Ride home with drivers open and the order screen opened from Order water: Order in view
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

-- the demo Mages (fee in copper; the first is a 2.6.1 Mage with rank fields, the second a 2.6.0 Mage in another zone,
-- the third a lower-level 2.6.1 Mage whose max rank is below a level 60 buyer's best)
local MAGES = {
	{ key = "mia-demo", name = "Miarosalind", map = 1423, sameZone = true, water = 20, food = 0, fee = 1500, rank = 12,
		maxWater = 7, maxFood = 7, readyWater = 64, readyFood = 0, age = 2 },
	{ key = "tal-demo", name = "Talvenorith", map = 1453, sameZone = false, water = "r", food = 0, fee = 25000, rank = 3, age = 9 },
	{ key = "low-demo", name = "Bramwell", map = 1423, sameZone = true, water = 0, food = 0, fee = 1000, rank = 1,
		maxWater = 4, maxFood = 0, readyWater = 0, readyFood = 0, age = 5 },
}

-- the driver's big button is held away while the card is up (its saved "shown" choice, given back by restoreStage), as
-- the weekly recap's scenes do (tests/layout/weekly_screens.lua)
local shownWas, stageGame
local function holdButton(w)
	stageGame = w
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then
		if shownWas == nil then shownWas = (b.shown == nil) and "nil" or b.shown end
		b.shown = false
	end
	local DR, D = w.Drive, w.Driver
	if type(DR) == "table" and type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then pcall(DR.Button.Refresh) end
	if type(D) == "table" then
		if type(D.SyncMini) == "function" then pcall(D.SyncMini) end
		if type(D.UpdateMini) == "function" then pcall(D.UpdateMini) end
	end
	local btn = type(DR) == "table" and DR.button
	if type(btn) == "table" and type(btn.Hide) == "function" then pcall(btn.Hide, btn) end
end
local function restoreStage()
	local w = stageGame
	if shownWas == nil or not w then return end
	local okc, Cast = pcall(w.Mod, "Drive.Cast")
	local b = okc and type(Cast) == "table" and type(Cast.btnDB) == "function" and Cast.btnDB() or nil
	if type(b) == "table" then if shownWas == "nil" then b.shown = nil else b.shown = shownWas end end
	shownWas = nil
end

-- the card alone: the Wuber window, the What's new card, the mid-flight card and the big button put away first
local function stage(w)
	w.db.coach = true
	local okc, Coach = pcall(w.Mod, "UI.Coach")
	if okc and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
	if type(w.UI.Toggle) == "function" then pcall(w.UI.Toggle, false) end
	local win = type(w.UI.state) == "table" and w.UI.state.win
	if type(win) == "table" and win.IsShown and win:IsShown() then pcall(win.Hide, win) end
	for _, name in ipairs({ "UI.WhatsNew", "UI.InFlight", "UI.Weekly" }) do
		local okm, M = pcall(w.Mod, name)
		if okm and type(M) == "table" and type(M.Hide) == "function" then pcall(M.Hide) end
	end
	holdButton(w)
end

function X.install(L, W)
	local added = {}
	local E0 = type(W.Eats) == "table" and W.Eats or nil
	if not (E0 and type(E0.HomeCard) == "function" and type(E0.ShopDraw) == "function") then return added end
	local K = L.PhotoKit
	-- the tour's reset before every screen (L.PhotoReset) also puts the card away, wrapped once, as the weekly recap's
	-- scenes do: the card is never up in a later shot
	local holders = {} -- every holder made (one per client)
	if not L.eatsResetWrapped then
		L.eatsResetWrapped = true
		local reset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			if reset then pcall(reset, w, ...) end
			for _, h in ipairs(holders) do pcall(h.Hide, h) end
		end
	end
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local shown, shownHolder, shownCon -- the card/console the last scene drew and its holder (closed and hidden again by hide)
	local function closeCard()
		local card, holder, con = shown, shownHolder, shownCon
		shown, shownHolder, shownCon = nil, nil, nil
		if type(holder) == "table" then pcall(holder.Hide, holder) end -- (the card under it goes with it: never up in a later shot)
		if type(con) == "table" then
			con.moreOpen = nil -- (2.9.2: eats_more opens More)
			pcall(con.Hide, con)
		end
		if type(card) ~= "table" then return end
		card.isOpen, card.mageOpen, card.note = false, false, nil
		local sh = card.shop
		if type(sh) == "table" and type(sh.st) == "table" then
			sh.st.mode, sh.st.mage, sh.st.water, sh.st.food, sh.st.waterId, sh.st.foodId, sh.st.note, sh.st.dismissed = "list", nil, 0, 0, nil, nil, nil, nil
		end
		pcall(card.Hide, card)
	end
	-- the holder the card or console is drawn in: separate frames on the client's UIParent (a shared holder lets
	-- RefreshCard redraw wuberEatsCard behind wuberEatsConsole during console shots)
	local function holderOf(w, slotName)
		local okg, G = pcall(getfenv, w.Mod) -- the client's own globals (the fake game runs each client in its own environment)
		if not (okg and type(G) == "table") then G = _G end
		local UIP = rawget(G, "UIParent") or G.UIParent
		local CF = rawget(G, "CreateFrame") or G.CreateFrame
		if not (UIP and CF) then return nil end
		local key = slotName or "wuberEatsShotHolder"
		local h = rawget(UIP, key)
		if not h then
			h = CF("Frame", nil, UIP)
			h:SetSize(10, 10)
			h:SetPoint("TOP", UIP, "TOP", 0, -80)
			rawset(UIP, key, h)
			holders[#holders + 1] = h
		end
		h:Show()
		return h
	end
	local function scene(id, title, o)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", title = title,
			run = function(w)
				local Eats = w.Eats
				if type(Eats) ~= "table" then return "W.Eats is not there" end
				closeCard()
				stage(w)
				local mages = {}
				for i = 1, o.mages do mages[i] = MAGES[i] end
				shotStub(w.db, "eatsCard", true)
				shotStub(w.db, "eatsOff", false)
				shotStub(Eats, "CardState", function() return "on" end)
				shotStub(Eats, "IsOn", function() return true end)
				shotStub(Eats, "Couriers", function() return mages end)
				shotStub(Eats, "IsMage", function() return o.console == true end)
				shotStub(Eats, "SilentText", function() return nil end)
				shotStub(Eats, "MyOrder", function() return o.order end)
				if o.level then shotStub(Eats, "MyLevel", function() return o.level end) end
				if o.resting ~= nil then shotStub(Eats, "IsResting", function() return o.resting end) end
				if o.console then
					if not shotStub(Eats, "SignedUp", function() return true end) then return "no shot stub (L.PhotoKit)" end
					shotStub(Eats, "Delivering", function() return true end)
					shotStub(Eats, "Fee", function() return 5000 end)
					shotStub(Eats, "CanMake", function(kind) return kind == "water" and 7 or 6 end)
					if o.offerInn then
						local order = { id = "demo4", role = "mage", buyer = "bea-demo", buyerName = "Bea", map = 1411, level = 37,
							fee = 5000, state = "accepted", at = 1, acceptedAt = 0, buyerResting = o.buyerResting,
							rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } }
						shotStub(Eats, "Stock", function()
							return { water = 20, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 }, { id = 8075, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return { order } end)
						shotStub(Eats, "ActiveOrder", function() return order end)
						shotStub(Eats, "BuyerInGroup", function() return o.inGroup == true end)
						shotStub(Eats, "HasScrollReady", function() return true end)
						shotStub(Eats, "InviteBlock", function() return o.inGroup and "grouped" or nil end)
					elseif o.find then
						-- (2.9.2) an accepted order, the buyer in another zone: the buyer line, the compass line, Invite and
						-- Target on the hand-over
						local order = { id = "demo3", role = "mage", buyer = "bea-demo", buyerName = "Bea", map = 1411, level = 37,
							fee = 5000, state = "accepted", at = 1, acceptedAt = 0, rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } }
						shotStub(Eats, "Stock", function()
							return { water = 20, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 }, { id = 8075, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return { order } end)
						shotStub(Eats, "ActiveOrder", function() return order end)
						shotStub(Eats, "InviteBlock", function() return nil end)
						shotStub(Eats, "PinView", function()
							return { state = "zone", zone = "Durotar", line = w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar") }
						end)
						shotStub(Eats, "FindLines", function()
							return w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar"),
								w.Lf("About %d yards southeast. About %d min (a guess).", 777, 2)
						end)
					elseif o.offer then
						shotStub(Eats, "Stock", function()
							return { water = 20, food = 0, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function()
							return { { id = "demo2", role = "mage", buyer = "bea-demo", buyerName = "Bea",
								map = 1434, level = 37, fee = 5000, state = "waiting", at = 1,
								rows = { { item = 8077, stacks = 2 }, { item = 8075, stacks = 1 } } } }
						end)
					else
						shotStub(Eats, "Stock", function()
							return { water = 60, food = 20, byHand = false, rows = {
								{ id = 8077, kind = "water", count = 20 },
								{ id = 8079, kind = "water", count = 40 },
								{ id = 8076, kind = "food", count = 20 },
							} }
						end)
						shotStub(Eats, "Offers", function() return {} end)
					end
					local holder = holderOf(w, "wuberEatsShotConsoleHolder")
					if not holder then return "no UIParent to hold the console" end
					local okk, Kit = pcall(w.Mod, "UI.Kit")
					local inner = (okk and type(Kit) == "table" and tonumber(Kit.INNER) or 320) - 28
					local con = Eats.Console(holder, inner)
					if not (con and con:IsShown()) then return "the Wuber Eats console did not show" end
					shownCon, shownHolder = con, holder
					if o.more then
						con.moreOpen = true
						Eats.RefreshConsole()
					end
					con:ClearAllPoints()
					con:SetPoint("TOP", holder, "TOP", 0, 0)
					return true
				end
				local holder = holderOf(w)
				if not holder then return "no UIParent to hold the card" end
				local okk, Kit = pcall(w.Mod, "UI.Kit")
				local inner = okk and type(Kit) == "table" and tonumber(Kit.INNER) or 320
				local card = Eats.HomeCard(holder, inner)
				shownHolder = holder
				if not (card and card:IsShown()) then return "the Wuber Eats card did not show" end
				shown, shownHolder = card, holder
				card:ClearAllPoints()
				card:SetPoint("TOP", holder, "TOP", 0, 0)
				if o.open then
					card.open(true) -- (builds the buyer's screens: the list)
					local st = card.shop and card.shop.st
					if not st then return "the card did not open the buyer's screens" end
					st.mode, st.mage = "sheet", o.mage or "gone-demo" -- a Mage not heard any more: the list with its line
					st.water, st.food = o.water or 0, o.food or 0
					Eats.RefreshCard()
				end
				return true
			end,
			hide = function() closeCard() restoreStage() end }
		added[#added + 1] = id
	end
	scene("eats_card_one", "Wuber Eats card: one Mage delivering", { mages = 1 })
	scene("eats_card_list", "Wuber Eats card opened: two Mages, the picked Mage stopped delivering", { mages = 2, open = true })
	scene("eats_card_sheet", "Wuber Eats order sheet: water and food, the cap and the promise",
		{ mages = 2, open = true, mage = MAGES[1].key, water = 4, food = 2 })
	scene("eats_card_ranks", "Wuber Eats order sheet: level 37 rank picker, Stronger/Weaker and stepper",
		{ mages = 2, open = true, mage = MAGES[1].key, water = 2, food = 1, level = 37 })
	scene("eats_card_260", "Wuber Eats order sheet: 2.6.0 Mage with the hasn't-said note",
		{ mages = 2, open = true, mage = MAGES[2].key, water = 1, food = 0, level = 37 })
	scene("eats_card_lower", "Wuber Eats order sheet: lower-level Mage with This Mage's best",
		{ mages = 3, open = true, mage = MAGES[3].key, water = 1, food = 0, level = 60 })
	scene("eats_card_status", "Wuber Eats card with an accepted order: the status, what was ordered, Cancel",
		{ mages = 1, order = { id = "demo1", state = "accepted", mageName = MAGES[1].name, mage = MAGES[1].key,
			rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } })
	scene("eats_card_inn_wait", "Wuber Eats card accepted order: buyer not resting, faster-delivery Inn hint",
		{ mages = 1, resting = false, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = true, mageName = MAGES[1].name, mage = MAGES[1].key,
			rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } })
	scene("eats_card_inn_at", "Wuber Eats card accepted order: buyer resting, fast-delivery Inn confirmation",
		{ mages = 1, resting = true, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = true, mageName = MAGES[1].name, mage = MAGES[1].key,
			rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } })
	scene("eats_card_inn_flight", "Wuber Eats card accepted order: Mage flying with scroll, wait at an Inn",
		{ mages = 1, resting = false, order = { id = "demo1", role = "buyer", state = "accepted", mageScroll = "landing", mageName = MAGES[1].name, mage = MAGES[1].key,
			rows = { { item = "w", stacks = 4 }, { item = "f", stacks = 2 } }, fee = 1500, at = 0 } })
	scene("eats_console", "Wuber Eats Mage console: You can make and mixed ranks in bags",
		{ mages = 0, console = true })
	scene("eats_offer", "Wuber Eats Mage offer: buyer level, conjure hints, Accept and Decline",
		{ mages = 0, console = true, offer = true })
	scene("eats_offer_inn_at", "Wuber Eats Mage console accepted offer: buyer resting and in group",
		{ mages = 0, console = true, offerInn = true, buyerResting = true, inGroup = true })
	scene("eats_offer_inn_wait", "Wuber Eats Mage console accepted offer: buyer not resting, Ask button shown",
		{ mages = 0, console = true, offerInn = true, buyerResting = false, inGroup = false })
	scene("eats_find", "Wuber Eats Mage console, accepted order: where the buyer is, Invite and Target",
		{ mages = 0, console = true, find = true })
	scene("eats_more", "Wuber Eats Mage console with More open: You can make, the cap line, the invite setting",
		{ mages = 0, console = true, more = true })

	-- Mage portals (UI.Eats.Portal): the buyer's card (Ride) and the Mage's (Drive), each in a plain holder
	local function portalScene(id, title, o)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", title = title, run = function(w)
			local Eats = w.Eats
			if type(Eats) ~= "table" or type(Eats.PortalSlot) ~= "function" then return "no portals" end
			closeCard()
			stage(w)
			local keys = w.Faction() == "A" and "SID" or "OUT"
			local rows = { { item = "p" .. keys:sub(3, 3), stacks = 1 } }
			local order = o.state and { id = "demo5", role = o.mage and "mage" or "buyer", buyer = "bea-demo", buyerName = "Bea", mage = MAGES[1].key,
				mageName = MAGES[1].name, map = 1411, level = 37, fee = 10000, state = o.state, at = 1, acceptedAt = 0, rows = rows } or nil
			shotStub(w.db, "eatsCard", true)
			shotStub(w.db, "eatsOff", false)
			shotStub(Eats, "CardState", function() return "on" end)
			shotStub(Eats, "IsOn", function() return true end)
			shotStub(Eats, "IsMage", function() return o.mage == true end)
			shotStub(Eats, "Couriers", function()
				return { { key = MAGES[1].key, name = MAGES[1].name, map = 1411, water = 0, food = 0, fee = 5000, portals = keys, portalFee = 12345 } }
			end)
			shotStub(Eats, "MyOrder", function(kind) return kind == "portal" and order or nil end)
			shotStub(Eats, "Offers", function(kind) return kind == "portal" and o.mage and order and { order } or {} end)
			shotStub(Eats, "ActiveOrder", function(kind) return kind == "portal" and o.mage and o.state == "accepted" and order or nil end)
			shotStub(Eats, "KnownPortals", function() return keys end)
			shotStub(Eats, "PortalsOn", function() return true end)
			shotStub(Eats, "PortalsReady", function() return o.noRune and "" or keys end)
			shotStub(Eats, "PortalOpened", function() return o.opened == true end)
			shotStub(Eats, "PortalOpen", function() return o.opened == true end)
			shotStub(Eats, "InviteBlock", function() return nil end)
			shotStub(Eats, "PortalMacro", function() return nil, "group" end)
			if o.mage then
				shotStub(Eats, "PinView", function() return { state = "zone", zone = "Durotar", line = w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar") } end)
				shotStub(Eats, "FindLines", function()
					return w.Lf("%s is near %s in %s", "Bea", "Razor Hill", "Durotar"), w.Lf("About %d yards southeast. About %d min (a guess).", 777, 2)
				end)
			end
			shotStub(Eats, "BookSum", function() return { n = 9, fee = 123456, week = { n = 9, fee = 123456 }, today = { n = 0, fee = 0 }, days = {} } end)
			local holder = holderOf(w, o.mage and "wuberPortalShotDrive" or "wuberPortalShotRide")
			if not holder then return "no UIParent to hold the card" end
			local card
			if o.mage then
				card = Eats.PortalPanel(holder, 340)
			else
				local _
				_, card = Eats.PortalSlot(holder, 324, 0, 0, nil)
				if card and o.pick then
					card.chosen = keys:sub(3, 3)
					_, card = Eats.PortalSlot(holder, 324, 0, 0, nil)
				end
			end
			if not (card and card:IsShown()) then return "the Portals card did not show" end
			shown, shownHolder = card, holder
			card:ClearAllPoints()
			card:SetPoint("TOP", holder, "TOP", 0, 0)
			return true
		end, hide = function() closeCard() restoreStage() end }
		added[#added + 1] = id
	end
	portalScene("eats_portal_ride", "Ride's Portals card: a capital chosen, Order", { pick = true })
	portalScene("eats_portal_open", "Ride's Portals card: the portal is open", { state = "accepted", opened = true })
	portalScene("eats_portal_drive", "Drive's Portals card: on, no rune, an order to answer", { mage = true, noRune = true, state = "waiting" })
	portalScene("eats_portal_cast", "Drive's Portals card: an accepted order", { mage = true, state = "accepted" })

	-- (#1282) the Eats tab, on the lab's trips screen (the window open on a tab): the book is a stub of the shot
	local function tabScene(id, title, o)
		local b
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "trips" then b = s break end end
		if not (b and type(b.run) == "function") then return end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "rider", title = title, run = function(w)
			local Eats = w.Eats
			if type(Eats) ~= "table" or type(Eats.UpdateTab) ~= "function" then return "no Eats tab" end
			local r = b.run(w)
			if r ~= true then return r end
			shotStub(w.db, "eatsCard", true)
			shotStub(w.db, "eatsOff", false)
			shotStub(Eats, "CardState", function() return "on" end)
			shotStub(Eats, "IsOn", function() return true end)
			shotStub(Eats, "Couriers", function() return o.mages or {} end)
			shotStub(Eats, "IsMage", function() return o.mage == true end)
			shotStub(Eats, "CanDeliver", function() return false end)
			shotStub(Eats, "SilentText", function() return nil end)
			shotStub(Eats, "MyOrder", function() return nil end)
			local log = {}
			for i = 1, o.n do
				log[i] = { at = 1733000000 - i * 86400, side = "mage", who = MAGES[i % 3 + 1].name, fee = 123456 * i, stars = i % 6,
					rows = { { item = 8077, stacks = 4 }, { item = i % 2 == 0 and 8075 or "f", stacks = 2 } } }
			end
			local days = {}
			for i = 1, 7 do days[i] = { n = o.n > 0 and i % 4 or 0, fee = o.n > 0 and (i % 4) * 250000 or 0, wday = i } end
			local any = o.n > 0 and 1 or 0
			shotStub(Eats, "BookLog", function() return log end)
			shotStub(Eats, "BookHas", function(side) return o.n > 0 and (o.both or side == "buyer") end)
			shotStub(Eats, "BookSum", function()
				return { n = 128 * any, fee = 12345678 * any, today = { n = 3 * any, fee = 750000 * any },
					week = { n = 10 * any, fee = 2500000 * any }, days = days }
			end)
			shotStub(Eats, "Tally", function() return { got = 0, delivered = 128 * any, verified = 0, stars = 48, rated = o.mage and 10 or 0 } end)
			if w.UI.SelectTab("Eats") == false then return "no Eats tab" end
			Eats.UpdateTab()
			local t = Eats.Tab()
			if not (t and t.money:IsShown()) then return "the Eats tab drew nothing" end
			return true
		end, hide = b.hide }
		added[#added + 1] = id
	end
	tabScene("eats_tab_mage", "Eats tab: a Mage with both sides in the book: the switch, earnings, rating, deliveries", { mage = true, both = true, n = 24 })
	tabScene("eats_tab_buyer", "Eats tab: a buyer, two Mages delivering, orders in the book", { n = 5, mages = { MAGES[1], MAGES[2] } })
	tabScene("eats_tab_empty", "Eats tab: a buyer's first look, no Mage delivering, nothing in the book", { n = 0 })

	-- Ride home (empty, no drivers) with the Wuber Eats card shown in its states (2.6.2 step 14):
	-- "Why?" and the card must not overlap, and no text may be cut by a button.
	local function homeScene(id, title, o)
		local b
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home_empty" then b = s break end end
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title = id, title
		e.run = function(w, view)
			local Eats = w.Eats
			if type(Eats) ~= "table" then return "W.Eats is not there" end
			shotStub(w.db, "eatsCard", true)
			shotStub(w.db, "eatsOff", o.state == "off")
			shotStub(Eats, "CardState", function() return o.state end)
			if o.state == "unavailable" then
				shotStub(Eats, "State", function() return "unavailable", o.reason or "addon" end)
			end
			shotStub(Eats, "IsOn", function() return o.state == "on" end)
			shotStub(Eats, "Couriers", function() return o.mages or {} end)
			shotStub(Eats, "IsMage", function() return o.mage == true end)
			shotStub(Eats, "SignedUp", function() return o.mage == true end)
			shotStub(Eats, "SilentText", function() return nil end)
			shotStub(Eats, "MyOrder", function() return nil end)
			local r = b.run(w, view)
			if r ~= true then return r end
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return true
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	homeScene("home_eats_off", "Rider home, nobody online: Wuber Eats card off", { state = "off" })
	homeScene("home_eats_unavail", "Rider home, nobody online: Wuber Eats card unavailable (longest reason)", { state = "unavailable", reason = "addon" })
	homeScene("home_eats_mage", "Rider home, nobody online: Wuber Eats card on (Mage)", { state = "on", mage = true, mages = { MAGES[1] } })
	homeScene("home_eats_on", "Rider home, nobody online: Wuber Eats card on (not Mage)", { state = "on", mage = false, mages = { MAGES[1] } })

	-- (2.8.0 release fix) the maintainer's state: Ride home with drivers open in the list (the tour's "home" scene), a level
	-- 60 buyer pressed Order water on the gnome card, and the order screen opened inside the list. Order (gold) must stand
	-- wholly inside the list's visible area by itself, at the normal size as at Wide (tests/eats/order_fold_test.lua proves it
	-- with a real click; this is the shot the sweep and the languages pass judge).
	do
		local b
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home" then b = s break end end
		if b and type(b.run) == "function" then
			local e = {}
			for k, v in pairs(b) do e[k] = v end
			e.id, e.title, e.video = "home_eats_order", "Rider home, drivers open: the Wuber Eats order screen opened from Order water", nil
			e.run = function(w, view)
				local Eats = w.Eats
				if type(Eats) ~= "table" or type(Eats.OpenOrder) ~= "function" then return "W.Eats is not there" end
				closeCard()
				shotStub(w.db, "eatsCard", true)
				shotStub(w.db, "eatsOff", false)
				shotStub(Eats, "CardState", function() return "on" end)
				shotStub(Eats, "IsOn", function() return true end)
				shotStub(Eats, "Couriers", function() return { MAGES[1] } end)
				shotStub(Eats, "IsMage", function() return false end)
				shotStub(Eats, "SignedUp", function() return false end)
				shotStub(Eats, "SilentText", function() return nil end)
				shotStub(Eats, "MyOrder", function() return nil end)
				shotStub(Eats, "MyLevel", function() return 60 end)
				local r = b.run(w, view)
				if r ~= true then return r end
				if not Eats.OpenOrder({ water = true }) then return "the order screen did not open" end
				if w.UI.RefreshNow then w.UI.RefreshNow() end
				local home = type(w.UI.state) == "table" and type(w.UI.state.screens) == "table" and w.UI.state.screens.home
				local card = home and home.content and home.content.wuberEatsCard
				if not (card and card.shop and card.shop.st.mode == "sheet") then return "the Wuber Eats order screen is not on Ride home" end
				shown = card
				return true
			end
			local bHide = b.hide
			e.hide = function(...)
				closeCard()
				if bHide then return bHide(...) end
			end
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
			added[#added + 1] = e.id
		end
	end
	return added
end

return X
