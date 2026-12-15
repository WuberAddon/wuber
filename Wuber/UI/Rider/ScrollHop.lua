-- Module: UI.Rider.ScrollHop
-- Purpose: Wuber-to-Wuber Scroll of Liminal Passage ("Scroll Hop") booking card on Ride home.
--   Shown only when W.SCROLL_HOP_ON is true, both sides have Wuber, the driver opted in
--   (allowScrollHop == true), and the player is a Mage. Never mixed into W.drivers or map pins.
-- API: Mod.DecideCard, Mod.HomeSlot, Mod.Target, Mod.UsedScroll
-- Internals: buildCard, updateCard, isMage, isResting, hasScrollReady, hopState
-- Uses: UI.Kit
-- Later: UI.Rider.Home (HomeSlot), UI.Secure (Target, UsedScroll)
-- Events: listens SCROLL_HOP, SETTINGS; fires -
-- Standalone: no
-- Test: tests/ui/rider/scroll_hop_card_test.lua
-- From: new in Wuber 2.6.1
--
local _, W = ...
local Mod = W.UI and W.UI.ScrollHopMod
if not Mod then
	Mod = W.Module("UI.Rider.ScrollHop", { "UI.Kit" })
	if W.UI then W.UI.ScrollHopMod = Mod end
end
if W.SCROLL_HOP_ON ~= true then
	function Mod.HomeSlot() return 0, nil end
	return
end
local T = W.Theme
local UI = W.UI

local PAD = 14
local N, S = W.Num, W.Str

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return a, b
end

local function inCombat()
	return type(W.InCombat) == "function" and W.InCombat() == true
end

local function isMage()
	if type(UnitClass) ~= "function" then return false end
	local _, cls = call(UnitClass, "player")
	return cls == "MAGE"
end

local function isResting()
	local fn = rawget(_G, "IsResting")
	if type(fn) ~= "function" then return false end
	return W.Plain(call(fn)) == true
end

local function hasScrollReady()
	local id = 213548
	local getCount = rawget(_G, "GetItemCount")
	if type(getCount) ~= "function" and type(C_Item) == "table" then getCount = C_Item.GetItemCount end
	if type(getCount) ~= "function" then return false end
	local count = N(call(getCount, id)) or 0
	if count <= 0 then return false end
	local getCd = rawget(_G, "GetItemCooldown")
	local cc = rawget(_G, "C_Container")
	if type(getCd) ~= "function" and type(cc) == "table" then getCd = cc.GetItemCooldown end
	if type(getCd) ~= "function" and type(C_Item) == "table" then getCd = C_Item.GetItemCooldown end
	if type(getCd) == "function" then
		local start, dur = call(getCd, id)
		start, dur = N(start) or 0, N(dur) or 0
		local t = type(W.Now) == "function" and W.Now() or 0
		if start > 0 and dur > 1.5 and (start + dur) > t then return false end
	end
	return true
end

-- Pure decide rule for the Scroll Hop booking card (matching PREVIEW-SCROLL-261.md).
function Mod.DecideCard(state)
	if type(state) ~= "table" then return nil end
	if state.enabled == false then return nil end
	if state.wuberOn ~= true or state.allowScrollHop ~= true or state.isMage ~= true then
		return nil
	end
	local fee = N(state.fee) or 5000
	local feeStr = type(W.Money) == "function" and W.Money(fee) or (tostring(math.floor(fee / 100)) .. "s")
	local bothResting = state.bothResting == true
	local scrollReady = state.hasScrollOffCooldown == true
	local combat = state.inCombat == true
	local hopState = S(state.hopState)
	local canHop = bothResting and scrollReady and not combat
	local whyNot = nil
	if hopState == "pending" then
		canHop = false
		whyNot = W.Lf("Waiting for %s to answer", S(state.driver) and W.ShowName(S(state.driver), "driver", "as") or "?")
	elseif hopState == "declined" then
		canHop = false
		whyNot = W.L["Declined"]
	elseif not bothResting then
		whyNot = W.L["Needs both of you resting in an inn or city."] -- drawn by a T.Para line (wraps; the card grows)
	elseif not scrollReady then
		whyNot = W.L["Needs a Scroll of Liminal Passage off cooldown."] -- drawn by a T.Para line (wraps; the card grows)
	elseif combat then
		whyNot = W.L["Not in combat."]
	end
	return {
		badge = W.L["Scroll Hop · Wuber-to-Wuber"], -- drawn by a T.Para line (wraps; the card grows)
		title = W.Lf("Hop to %s · %s", S(state.driver) and W.ShowName(S(state.driver), "driver", "as") or "?", feeStr),
		sub = W.L["Separate from Warlock summons · Paid by hand in trade"], -- drawn by a T.Para line (wraps; the card grows)
		reqResting = W.L["Both resting"], -- drawn by a T.Para line (wraps; the card grows)
		reqScroll = W.L["Scroll ready"], -- drawn by a T.Para line (wraps; the card grows)
		btnLabel = W.Lf("Hop with Scroll (%s)", feeStr),
		bothResting = bothResting,
		hasScrollOffCooldown = scrollReady,
		enabled = canHop,
		whyNot = whyNot,
		fee = fee,
		feeStr = feeStr,
		hopState = S(state.hopState),
	}
end

local cardRef = nil

local function findHopDriver()
	local list
	if type(W.DriversSorted) == "function" then
		list = call(W.DriversSorted)
	end
	if type(list) ~= "table" and type(W.drivers) == "table" then
		list = {}
		for _, d in pairs(W.drivers) do list[#list + 1] = d end
	end
	if type(list) ~= "table" then return nil end
	local best = nil
	for _, d in ipairs(list) do
		if type(d) == "table" and S(d.name) and d.allowScrollHop == true then
			local key = S(d.key) or (type(W.Key) == "function" and call(W.Key, d.name))
			local hidden = key and type(W.IsHidden) == "function" and call(W.IsHidden, key) == true
			local selfDriver = key and W.myKey and key == W.myKey
			local stateOk = d.state == nil or d.state == "open"
			if not hidden and not selfDriver and stateOk then
				local rest = d.resting == true
				local fee = N(d.scrollHopFee) or 5000
				if not best then
					best = d
				else
					local bestRest = best.resting == true
					local bestFee = N(best.scrollHopFee) or 5000
					if (rest and not bestRest) or (rest == bestRest and fee < bestFee) then
						best = d
					end
				end
			end
		end
	end
	return best
end

local function currentOffer()
	if W.SCROLL_HOP_ON ~= true then return nil end
	local h = W.scrollHop
	if type(h) == "table" and h.driver then
		local d = type(W.drivers) == "table" and h.driverKey and W.drivers[h.driverKey] or nil
		local driverResting = true
		if type(d) == "table" and d.resting ~= nil then
			driverResting = (d.resting == true)
		end
		return {
			enabled = true,
			wuberOn = true,
			allowScrollHop = true,
			isMage = isMage(),
			driver = h.driver,
			fee = h.fee or 5000,
			bothResting = isResting() and driverResting,
			hasScrollOffCooldown = hasScrollReady(),
			inCombat = inCombat(),
			hopState = h.state,
		}
	end
	local d = findHopDriver()
	if d then
		return {
			enabled = true,
			wuberOn = true,
			allowScrollHop = true,
			isMage = isMage(),
			driver = d.name,
			fee = N(d.scrollHopFee) or 5000,
			bothResting = isResting() and (d.resting == true),
			hasScrollOffCooldown = hasScrollReady(),
			inCombat = inCombat(),
			hopState = nil,
		}
	end
	return nil
end

local function setPt(f, p, y)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -y)
end

local function buildCard(parent, width)
	local iw = width - PAD * 2
	local card = T.Card(parent, width, 120, { colour = "card", radius = 14, border = "accent" })
	card.badge = T.Para(card, "caption", "accent", iw, "bold")
	setPt(card.badge, card, 12)
	card.title = T.Para(card, "body", "white", iw, "bold")
	card.sub = T.Para(card, "caption", "muted", iw, "medium")
	card.reqResting = T.Para(card, "caption", "teal", math.floor((iw - 8) / 2), "medium")
	card.reqScroll = T.Para(card, "caption", "teal", math.floor((iw - 8) / 2), "medium")
	card.btn = T.Pill(card, W.Lf("Hop with Scroll (%s)", "50s"), "primary", iw, 32)
	T.Box(card.btn.label, card.btn, { min = 140, max = iw, pad = 24, flow = true })
	card.why = T.Para(card, "caption", "muted", iw, "medium")
	card.btn:SetScript("OnClick", function()
		if not (card.spec and card.spec.enabled) then return end
		local h = W.scrollHop
		if type(h) == "table" and h.state == "accepted" then return end
		if card.driverName and type(W.RequestScrollHop) == "function" then
			W.RequestScrollHop(card.driverName, card.spec.fee)
			if UI and type(UI.Refresh) == "function" then UI.Refresh(true) end
		end
	end)
	card:Hide()
	return card
end

function Mod.HomeSlot(parent, width, x, y, offerOverride)
	local offer = offerOverride or currentOffer()
	local spec = Mod.DecideCard(offer)
	if not spec then
		if cardRef then cardRef:Hide() end
		return 0, nil
	end
	if not cardRef or cardRef:GetParent() ~= parent then cardRef = buildCard(parent, width) end
	local iw = width - PAD * 2
	cardRef.spec, cardRef.driverName = spec, offer.driver
	cardRef.badge:SetText(spec.badge)
	local cy = 12 + (cardRef.badge.paraH or 14) + 4
	cardRef.title:SetText(spec.title)
	setPt(cardRef.title, cardRef, cy)
	cy = cy + (cardRef.title.paraH or 16) + 4
	cardRef.sub:SetText(spec.sub)
	setPt(cardRef.sub, cardRef, cy)
	cy = cy + (cardRef.sub.paraH or 14) + 8
	cardRef.reqResting:SetTextColor(T.RGB(spec.bothResting and "teal" or "muted"))
	cardRef.reqResting:SetText(spec.reqResting)
	setPt(cardRef.reqResting, cardRef, cy)
	cardRef.reqScroll:SetTextColor(T.RGB(spec.hasScrollOffCooldown and "teal" or "muted"))
	cardRef.reqScroll:SetText(spec.reqScroll)
	cardRef.reqScroll:ClearAllPoints()
	cardRef.reqScroll:SetPoint("TOPLEFT", cardRef, "TOPLEFT", PAD + math.floor(iw / 2), -cy)
	cy = cy + math.max(cardRef.reqResting.paraH or 14, cardRef.reqScroll.paraH or 14) + 10
	cardRef.btn.label:SetText(spec.btnLabel)
	T.Box(cardRef.btn.label, cardRef.btn, { min = 140, max = iw, pad = 24, flow = true })
	if cardRef.btn.SetActive then cardRef.btn:SetActive(spec.enabled) end
	setPt(cardRef.btn, cardRef, cy)
	cardRef.btn:Show()
	cy = cy + 38
	if spec.whyNot then
		cardRef.why:SetText(spec.whyNot)
		setPt(cardRef.why, cardRef, cy)
		cardRef.why:Show()
		cy = cy + (cardRef.why.paraH or 14) + 10
	else
		cardRef.why:Hide()
		cy = cy + 6
	end
	cardRef:SetSize(width, cy)
	cardRef:ClearAllPoints()
	cardRef:SetPoint("TOPLEFT", parent, "TOPLEFT", x or PAD, -(y or 0))
	cardRef:Show()
	return cy + 8, cardRef
end

function Mod.Target()
	if not (cardRef and cardRef:IsVisible() and cardRef.btn and cardRef.btn:IsVisible()) then return nil end
	if not (cardRef.spec and cardRef.spec.enabled and cardRef.spec.hopState == "accepted") then return nil end
	local s = UI and UI.state and UI.state.screens and UI.state.screens.home
	local clip = s and s.clip
	if clip then
		local top, bottom = N(clip:GetTop()), N(clip:GetBottom())
		local pt, pb = N(cardRef.btn:GetTop()), N(cardRef.btn:GetBottom())
		if top and bottom and pt and pb and (pt > top + 0.5 or pb < bottom - 0.5) then return nil end
	end
	return cardRef.btn, 213548
end

function Mod.UsedScroll()
	if type(W.ClearScrollHop) == "function" then W.ClearScrollHop() end
end

if W.Listen then
	W.Listen("SCROLL_HOP", function()
		if UI and type(UI.Refresh) == "function" then UI.Refresh(true) end
	end)
end
