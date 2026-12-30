-- Module: Features.RidingSOS.SOS
-- Purpose: selects a ready summon on a manual click and manages the floating button.
-- API: Mod.Start, Mod.Sync, Mod.Offer, Mod.Fare, Mod.Icon, Mod.SetFare, Mod.SetIcon, Mod.SettingsGroup, Mod.Stop, Mod.Views
-- Test: Wuber/Features/RidingSOS/tests/riding_sos_test.lua
local _, W = ...
local Mod = W.Module("Features.RidingSOS.SOS", {})
local button, buttonIcon, feedback, heading, offerText, note, glow, badge, count, pending
local CONFIRM_FOR, MIN_CONFIRM_GAP = 8, 0.35
local dragged = false
local ICON_PATH = "Interface\\AddOns\\Wuber\\Features\\RidingSOS\\Icon"

function Mod.Fare()
	local fare = tonumber(W.db.ridingSOSFare)
	return fare and fare >= W.MIN_PRICE_HEARD and fare <= 99990000 and fare or 20000
end

function Mod.Icon()
	local icon = W.db.ridingSOSIcon
	return (icon == "2" or icon == "3") and icon or "1"
end

function Mod.SetFare(value)
	local fare = W.ParseMoney(value)
	if not fare or fare < W.MIN_PRICE_HEARD or fare > 99990000 then
		return false, "Enter a fare from 50s to 9999g."
	end
	W.db.ridingSOSFare = fare
end

function Mod.SetIcon(value)
	if value ~= "1" and value ~= "2" and value ~= "3" then return end
	W.db.ridingSOSIcon = value
	Mod.Sync()
end

function Mod.Offer()
	W.ExpireDrivers()
	local best
	for _, d in ipairs(W.DriverList.Sorted(nil, { free = true })) do
		local listed = tonumber(d.price)
		if not d.told and (tonumber(d.danger) or 0) == 0 and d.destOk and type(d.dest) == "string" and (tonumber(d.team) or 0) >= 3
			and (tonumber(d.seats) or 0) > 0 and listed and listed >= 0 then
			local house = W.GuildRideWith(d) == true
			local price = house and 0 or listed
			if price <= Mod.Fare() and (not best or price < best.price) then
				local offer = { key = d.key, name = d.name, place = d.dest, price = price, house = house }
				if W.UI.StillTrue("request", offer, true) then best = offer end
			end
		end
	end
	return best
end

-- All preview controls are ordinary frames; changing them never changes a secure button.
local message, displayId
local function hidePreview()
	feedback:Hide()
	glow:Hide()
	badge:Hide()
	button:SetScript("OnUpdate", nil)
end

local function updateCountdown()
	local now = W.Now()
	local left = pending and pending.untilAt - now or 0
	if left <= 0 then
		pending = nil
		hidePreview()
		return
	end
	local number = tostring(math.ceil(left))
	if count:GetText() ~= number then count:SetText(number) end
	glow:SetAlpha(0.65 + 0.30 * math.sin(now * 7))
end

local function say(text, offer)
	if not offer and message == text and feedback:IsShown() then return end
	hidePreview()
	message, displayId = text, {}
	local id = displayId
	local y = 14 + heading:SetPara(text) + 6
	offerText:ClearAllPoints()
	offerText:SetPoint("TOPLEFT", feedback, "TOPLEFT", 16, -y)
	if offer then
		y = y + offerText:SetPara((offer.name or offer.key) .. " → " .. offer.place
			.. "\nQuoted fare " .. W.MoneyShown(offer.price)) + 8
		offerText:Show()
	else
		offerText:Hide()
	end
	note:ClearAllPoints()
	note:SetPoint("TOPLEFT", feedback, "TOPLEFT", 16, -y)
	if offer then
		y = y + note:SetPara("Click SOS again to confirm.\nThe driver list may be incomplete.")
		note:Show()
		glow:Show()
		badge:Show()
		updateCountdown()
		button:SetScript("OnUpdate", updateCountdown)
	else
		note:Hide()
	end
	feedback:SetHeight(y + 14)
	feedback:Show()
	W.After(offer and CONFIRM_FOR or 4, function()
		if displayId == id then
			pending, message = nil, nil
			hidePreview()
		end
	end)
end

local function sameOffer(a, b)
	return a and a.key == b.key and a.place == b.place and a.price == b.price and a.house == b.house
end

local function ask()
	if not W.FeatureOn("ridingsos") or not W.db.ridingSOSEnabled then return end
	if W.RideActive() then
		pending = nil
		say("You already have a ride under way.")
		return
	end
	if not W.net or W.net.cantSend or W.ListenOnly() then
		pending = nil
		say("SOS requires addon messages on this account.")
		return
	end
	local offer = Mod.Offer()
	if not offer then
		pending = nil
		say("No eligible summon heard within your fare limit. The driver list may be incomplete.")
		return
	end
	local now = W.Now()
	if pending and now >= pending.untilAt then pending = nil end
	if not sameOffer(pending, offer) then
		offer.shownAt, offer.untilAt = now, now + CONFIRM_FOR
		local title = pending and "Offer changed" or "Confirm SOS ride"
		pending = offer
		say(title, offer)
		return
	end
	if now - pending.shownAt < MIN_CONFIRM_GAP then return end
	pending = nil
	if W.UI.StillTrue("request", offer, true) and W.RequestRide(offer.key, offer.price, true) then
		say("SOS request sent.")
	else
		say("Couldn't send the SOS request.")
	end
end

function Mod.Sync()
	if not button then return end
	buttonIcon:SetTexture(ICON_PATH .. Mod.Icon())
	local enabled = W.FeatureOn("ridingsos") and W.db.ridingSOSEnabled == true
	button:SetShown(enabled)
	if not enabled then
		pending, message, displayId = nil, nil, nil
		hidePreview()
	end
end

function Mod.Start()
	if button then return Mod.Sync() end
	button = CreateFrame("Button", nil, UIParent)
	button:SetSize(40, 40)
	button:SetMovable(true)
	button:SetClampedToScreen(true)
	local T = W.Theme
	glow = T.Tex(button, "glow", "BACKGROUND")
	glow:SetSize(80, 80)
	glow:SetPoint("CENTER", button)
	glow:SetVertexColor(1, 0.08, 0.16)
	buttonIcon = button:CreateTexture(nil, "ARTWORK")
	buttonIcon:SetPoint("CENTER", button)
	buttonIcon:SetSize(40, 40)
	badge = CreateFrame("Frame", nil, button)
	badge:SetSize(19, 19)
	badge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 0)
	local disk = T.Circle(badge, 19, "ink", "ARTWORK")
	disk:SetPoint("CENTER", badge)
	disk:SetVertexColor(0.62, 0.08, 0.14)
	count = T.Text(badge, "caption", "white", "CENTER", "bold", "OVERLAY")
	count:SetPoint("CENTER", badge)
	T.Tip(button, "SOS", "Click to see an offer. Click again to confirm. Drag outside combat to move.")
	feedback = T.Card(UIParent, 306, 54, { kind = "float" })
	feedback:SetPoint("TOP", UIParent, "TOP", 0, -146)
	feedback:SetFrameStrata("DIALOG")
	heading = T.Para(feedback, "heading", "white", 274, "bold")
	heading:SetPoint("TOPLEFT", feedback, "TOPLEFT", 16, -14)
	offerText = T.Para(feedback, "body", "white", 274, "medium")
	note = T.Para(feedback, "sub", "muted", 274)
	hidePreview()
	local pos = type(W.db.ridingSOSPosition) == "table" and W.db.ridingSOSPosition or {}
	button:SetPoint("CENTER", UIParent, "CENTER", tonumber(pos.x) or 120, tonumber(pos.y) or -160)
	button:RegisterForClicks("LeftButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnMouseDown", function()
		dragged = false
		buttonIcon:SetSize(36, 36)
		buttonIcon:SetVertexColor(0.78, 0.78, 0.78)
	end)
	button:SetScript("OnMouseUp", function()
		buttonIcon:SetSize(40, 40)
		buttonIcon:SetVertexColor(1, 1, 1)
	end)
	button:SetScript("OnDragStart", function(self)
		dragged = true
		pending, message, displayId = nil, nil, nil
		hidePreview()
		if not W.InCombat() then self:StartMoving() end
	end)
	button:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		local px, py = UIParent:GetCenter()
		if x and y and px and py then
			W.db.ridingSOSPosition = { x = x - px, y = y - py }
		end
	end)
	button:SetScript("OnClick", function() if not dragged then ask() end end)
	Mod.Sync()
end

function Mod.Views()
	return button, feedback, count
end

function Mod.Stop()
	Mod.Sync()
end

function Mod.SettingsGroup(page)
	if page ~= "riding" then return end
	local choices = {}
	for i, title in ipairs({ "SOS icon 1", "SOS icon 2", "SOS icon 3" }) do
		choices[i] = { value = tostring(i), label = "", tip = title, texture = ICON_PATH .. i }
	end
	return { id = "sos", title = "SOS", rows = {
		{ id = "sosEnabled", kind = "switch", title = "Enable SOS", on = W.db.ridingSOSEnabled == true,
			tip = "Click to see a summon offer, then click again to confirm.",
			commit = function(on)
				W.db.ridingSOSEnabled = on == true
				Mod.Sync()
			end },
		{ id = "sosIcon", kind = "choice", title = "SOS icon", value = Mod.Icon(), choices = choices, commit = Mod.SetIcon },
		{ id = "sosFare", kind = "field", title = "Maximum SOS fare", value = W.MoneyShown(Mod.Fare()),
			max = 18, tip = "Enter 50s or more, for example 1g 25s.", commit = Mod.SetFare },
	} }
end
