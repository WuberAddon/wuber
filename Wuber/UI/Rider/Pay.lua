-- Module: UI.Rider.Pay
-- Purpose: Tips (UI.TIP_STOPS, UI.SetTipPct, UI.TipFor, UI.PayTotal) and the how-to-pay strip under the
--   trade window (UI.TradePartnerOK).
-- API: UI.TIP_STOPS, UI.TIP_QUICK, UI.SetTipPct, UI.TipPct, UI.TipFor, UI.PayTotal, UI.TradePartnerOK, UI.GuildRide, UI.GuildTip,
--   UI.RaincheckCover, UI.RaincheckLine, UI.OpenForPay, UI.OVERPAY_TIMES, UI.OverpayLine,
--   (2.9.0 GLOW UP) UI.GlowWould, UI.GlowSignState, UI.GlowName, UI.GlowLine, UI.GlowBadgeTier, UI.GlowBadgeLine,
--   UI.GLOW_SIGN, UI.GlowSignFrame, UI.GlowBadgeFrame
-- Internals: tradePayWanted, showTradePay, typedGold, drawOverpay (the red line under the strip), openForPay (the app
--   opens on the ride's pay screen)
-- Uses: UI.Kit
-- Later: Net.Rides (W.GlowForecastFor, W.GlowDriverRow), Net.Beacons (W.GlowOf), FX.Moments (FX.GlowSign, FX.GlowBadge,
--   FX.GlowCoords) (at run time, nil-safe)
-- Events: listens On TRADE_SHOW, Listen RIDE (shows the strip while a trade is open), On PLAYER_TRADE_MONEY (the red
--   line follows the gold typed), On TRADE_CLOSED; fires (none)
--   (UI.Moments calls UI.OpenForPay("arrived") from its RIDE toast)
-- Standalone: no
-- Test: tests/ui/rider/pay_test.lua
-- From: UI.lua 2904-2944, 5295-5376 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Rider.Pay", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local inCombat = KitMod.inCombat
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local ui = KitMod.ui
local T = W.Theme
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- Screen: Driver found (accepted to paying)
---------------------------------------------------------------------------

-- The tip (Uber-style, the author 18 Nov; buttons, the author's 04 v1 pick): No tip, 10%, 20% or Custom
-- (the stops 0 to 100%), rounded up to whole silver; the last choice is remembered for the
-- account (W.db.tipPct). The total drives every "what to type" line. The rider still types
-- the gold; Wuber never puts it in the trade.
UI.TIP_STOPS = { 0, 10, 15, 20, 25, 30, 40, 50, 75, 100 }
UI.TIP_QUICK = { 0, 10, 20 }

local showTradePay -- defined below; a tip picked under an open trade redraws the strip
local drawOverpay -- defined below (the red overpay line)

function UI.SetTipPct(pct)
	pct = N(pct) or 0
	local okStop = false
	for _, x in ipairs(UI.TIP_STOPS) do if x == pct then okStop = true end end
	if not okStop then return false end
	if W.db then W.db.tipPct = pct end
	UI.Refresh(true)
	W.Safe("trade pay", showTradePay)
	return true
end

function UI.TipPct()
	local p = N(W.db and W.db.tipPct) or 0
	for _, x in ipairs(UI.TIP_STOPS) do if x == p then return p end end
	return 0
end

-- the tip in copper for a fare at pct (whole silver, rounded up)
function UI.TipFor(price, pct)
	price, pct = N(price) or 0, N(pct) or UI.TipPct()
	if price <= 0 or pct <= 0 then return 0 end
	return math.ceil(price * pct / 100 / 100 - 1e-9) * 100
end

-- A raincheck on this ride (Net.Rides keeps W.ride.voucher, .voucherCover,
-- .voucherTaken / .voucherRefused from the driver's A, and .fare = the full fare while .price is
-- what is due): cover (copper), taken (true: the driver's book took it; false: it didn't, normal
-- fare; nil: not answered yet), id. nil when the ride carries none.
function UI.RaincheckCover(rv)
	local r = type(rv) == "table" and (rv.raw or rv) or nil
	if not r or not S(r.voucher) then return nil end
	local cover = N(r.voucherCover)
	if not cover or cover <= 0 then return nil end
	local taken = nil
	if W.Plain(r.voucherTaken) == true then taken = true elseif W.Plain(r.voucherRefused) == true then taken = false end
	return cover, taken, S(r.voucher)
end

-- "Raincheck covers 50s · nothing to pay" / "Raincheck covers 40s · type 10s" / "Raincheck not
-- taken: normal fare"; nil without one (or before the driver answered).
function UI.RaincheckLine(rv)
	local cover, taken = UI.RaincheckCover(rv)
	if not cover or taken == nil then return nil end
	if not taken then return W.L["Raincheck not taken: normal fare"] end
	local r = rv.raw or rv
	local fare = N(r.fare) or N(rv.price) or 0
	local due = UI.PayTotal(rv)
	if due > 0 then return W.Lf("Raincheck covers %s · type %s", W.Money(math.min(cover, fare)), W.Money(due)) end
	return W.Lf("Raincheck covers %s · nothing to pay", W.Money(math.min(cover, fare)))
end

-- 2.8.1 BALLER MODE: flat +5g tip per ride (off until pressed; undoable before trade).
function UI.BallerOn(rv)
	local r = rv or rideView()
	if type(r) ~= "table" then return false end
	if type(r.raw) == "table" then return r.raw.baller == true end
	return r.baller == true
end

function UI.ToggleBaller()
	if type(W.ToggleBaller) ~= "function" then return false, false end
	local ok, on = W.ToggleBaller()
	if ok then
		UI.Refresh(true)
		W.Safe("trade pay", showTradePay)
	end
	return ok, on
end

-- (2.8.2) A guild ride on the house (the driver's gift said "g"): true when this ride view is one.
function UI.GuildRide(rv)
	local r = type(rv) == "table" and (type(rv.raw) == "table" and rv.raw or rv) or nil
	return r ~= nil and r.guildRide == true
end

-- (2.8.2) What a guild ride's rider types: nothing, or BALLER MODE's tip (+5g, or +2g 50s in WUBER HOUR) while on and not paid yet.
function UI.GuildTip(rv)
	if not UI.GuildRide(rv) or not UI.BallerOn(rv) then return 0 end
	local r = type(rv.raw) == "table" and rv.raw or rv
	if r.paid then return 0 end
	return W.BallerTipFor(r)
end

-- what to type for a ride: what is due (the fare, less a raincheck the driver took: Net.Rides
-- already put that in the ride's price) plus the chosen tip (and BALLER tip when BALLER MODE is on)
function UI.PayTotal(rv)
	local price = rv and N(rv.price) or 0
	if price <= 0 then return UI.GuildTip(rv) end
	-- part already paid (a trade that took only some of it): only what is left, plus the tip as before
	local raw = rv and type(rv.raw) == "table" and rv.raw or nil
	local paid = raw and N(raw.paidSoFar) or 0
	local left = price
	if paid > 0 and paid < price then left = price - paid end
	local baller = (raw and raw.baller == true) or (rv and rv.baller == true)
	return left + UI.TipFor(price) + (baller and W.BallerTipFor(raw or rv) or 0)
end

---------------------------------------------------------------------------
-- 2.9.0 GLOW UP on the rider's screens. Only for a driver whose glow riders see (W.GlowDriverRow: Wuber W.GLOW.VER or
-- newer, not switched off, a row heard); for anyone else every piece here is nil and the screens are the 2.8.2 ones.
-- Pictures come from FX (Moments.lua) and are looked up at run time; no words are drawn next to them but the tooltip's.
---------------------------------------------------------------------------

local function glowFX(name)
	local FX = W.FX
	local fn = type(FX) == "table" and FX[name] or nil
	return type(fn) == "function" and fn or nil
end

local function glowKeyOf(rv)
	local r = type(rv) == "table" and (type(rv.raw) == "table" and rv.raw or rv) or nil
	if not r then return nil end
	return S(r.driverKey) or S(rv.driverKey) or (S(r.driver) and W.Key(r.driver)) or nil
end

-- UI.GlowWould(rv) -> nil (the chosen tip does not count, or this driver shows no glow), or the tier the driver would be
-- on after this tip, and wouldGoUp (true when that is a higher tier than the bars last heard). The tip is the card's: the
-- chosen percentage of what is due, plus W.BALLER_TIP while BALLER MODE is on.
function UI.GlowWould(rv)
	if type(rv) ~= "table" or type(W.GlowForecastFor) ~= "function" then return nil end
	local price = N(rv.price) or (type(rv.raw) == "table" and N(rv.raw.price)) or 0
	if price <= 0 then return nil end
	local r = type(rv.raw) == "table" and rv.raw or rv
	local btip = W.BallerTipFor(r)
	local tip = UI.TipFor(price) + (UI.BallerOn(rv) and btip or 0)
	local tier, up = W.GlowForecastFor(glowKeyOf(rv), price, tip, btip)
	if not tier then return nil end
	return tier, up == true
end

-- UI.GlowSignState(rv) -> nil (no sign: an older driver, "0", an unknown row, nothing due), or the sign's look: "off"
-- (dark: the chosen tip is under the rule, 0 % included), "lit" (it counts), "baller" (white-gold: BALLER MODE is on),
-- and up (true: show the small up arrow, this tip would take the driver up a tier)
function UI.GlowSignState(rv)
	if type(rv) ~= "table" or type(W.GlowDriverRow) ~= "function" or not W.GlowDriverRow(glowKeyOf(rv)) then return nil end
	if (N(rv.price) or 0) <= 0 then return nil end
	local tier, up = UI.GlowWould(rv)
	if UI.BallerOn(rv) then return "baller", up == true end
	if tier then return "lit", up == true end
	return "off", false
end

-- "LIT" .. "SUPERNOVA" (kept in English in every language, as BALLER MODE), nil for 0 or an unknown tier
function UI.GlowName(tier)
	local names = W.GLOW and W.GLOW.NAMES
	local n = type(names) == "table" and names[N(tier) or 0] or nil
	return n and W.L[n] or nil
end

-- The rider's line for a counted ride (the moment's and the Done row's): "Your tip took Mia to BLAZING" when it went
-- up, "Your tip keeps Mia GLOWING" when not. glow: the ride's r.glow; who: the driver's shown name. nil without one.
function UI.GlowLine(glow, who)
	if type(glow) ~= "table" then return nil end
	local name = UI.GlowName(glow.tier)
	if not name then return nil end
	who = S(who) or "?"
	if glow.up then return W.Lf("Your tip took %s to %s", who, name) end
	return W.Lf("Your tip keeps %s %s", who, name)
end

-- The tier a driver's badge shows on the rider's rows and request card (1..4), or nil (no badge: tier 0, an older
-- driver, switched off, hidden, a row never heard first-hand). Never read for the list's order.
function UI.GlowBadgeTier(key)
	if not key or type(W.GlowOf) ~= "function" then return nil end
	local ok, tier = pcall(W.GlowOf, key)
	tier = ok and N(tier) or 0
	if not tier or tier < 1 then return nil end
	return math.min(4, math.floor(tier))
end

-- the badge's one tooltip line: "GLOW UP: BLAZING. Riders have been tipping this driver."
function UI.GlowBadgeLine(tier)
	local name = UI.GlowName(tier)
	return name and W.Lf("GLOW UP: %s. Riders have been tipping this driver.", name) or nil
end

-- A badge frame (size px, square): the tier badge picture and the one-line tooltip. f:SetTier(tier) shows it (true) or
-- hides it (nil/0, or no picture yet). It takes the mouse for its tooltip only.
function UI.GlowBadgeFrame(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.tex = f:CreateTexture(nil, "OVERLAY")
	f.tex:SetAllPoints(f)
	f:EnableMouse(true)
	T.Tip(f, function() return f.line end)
	function f.SetTier(self, tier)
		local badge = glowFX("GlowBadge")
		tier = N(tier) or 0
		local ok = tier >= 1 and badge ~= nil and badge(self.tex, tier) == true
		self.tier = ok and tier or nil
		self.line = ok and UI.GlowBadgeLine(tier) or nil
		if ok then self:Show() else self:Hide() end
		return ok
	end
	f:Hide()
	return f
end

-- The pay card's five-star sign: sign 2:1 (h high), then the small up arrow; the frame is as wide as both so the BALLER
-- row's width never jumps when the arrow comes and goes.
UI.GLOW_SIGN = { h = 26, arrowW = 16, arrowH = 8, gap = 2, rowGap = 6 }

function UI.GlowSignFrame(parent)
	local G = UI.GLOW_SIGN
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(G.h * 2 + G.gap + G.arrowW, G.h)
	f.sign = f:CreateTexture(nil, "ARTWORK")
	f.sign:SetSize(G.h * 2, G.h)
	f.sign:SetPoint("LEFT", f, "LEFT", 0, 0)
	f.arrow = f:CreateTexture(nil, "ARTWORK")
	f.arrow:SetSize(G.arrowW, G.arrowH)
	f.arrow:SetPoint("LEFT", f.sign, "RIGHT", G.gap, 0)
	f.arrow:Hide()
	f:EnableMouse(true) -- (its tooltip; a click on it does nothing)
	T.Tip(f, W.L["GLOW UP"], function()
		return W.Lf("A tip of %d%% or more adds to your driver's GLOW UP.", (W.GLOW and W.GLOW.MIN_PCT) or 10)
	end)
	-- f:Paint(state, up): state "off" | "lit" | "baller" (nil hides the sign); up shows the arrow
	function f.Paint(self, state, up)
		local sign = glowFX("GlowSign")
		if not state or not sign or sign(self.sign, state) ~= true then
			self.state = nil
			self.arrow:Hide()
			self:Hide()
			return false
		end
		self.state = state
		local arrowOn = false
		if up then
			local coords = glowFX("GlowCoords")
			local l, r, t, b
			if coords then l, r, t, b = coords("chevron") end
			if l then
				pcall(self.arrow.SetTexture, self.arrow, W.GLOW.TEX)
				pcall(self.arrow.SetTexCoord, self.arrow, l, r, t, b)
				pcall(self.arrow.SetVertexColor, self.arrow, 1, 1, 1, 1)
				arrowOn = true
			end
		end
		self.up = arrowOn
		if arrowOn then self.arrow:Show() else self.arrow:Hide() end
		self:Show()
		return true
	end
	f:Hide()
	return f
end

---------------------------------------------------------------------------
-- How to pay, right under the trade window: after the summon the app is usually closed, so
-- when the driver's trade opens during a ride a gold strip under the game's trade window says
-- exactly what to type ("Type 50 in silver, then click Trade"). It is only words: the game
-- lets only the player put gold in a trade.
---------------------------------------------------------------------------

local tradePay

-- (2.6.0) The overpay line: gold typed in the trade that is OVERPAY_TIMES (3) times what is due (the fare plus the
-- tip, UI.PayTotal) or more gets a red line under the strip ("50g typed for a 50s fare"). Only words: it never
-- blocks the trade, changes the gold or presses anything.
UI.OVERPAY_TIMES = 3

-- The red line for typed copper against a ride view, or nil (nothing due, or under 3 times it).
function UI.OverpayLine(rv, typed)
	local due = UI.PayTotal(rv)
	typed = N(typed) or 0
	if due <= 0 or typed < due * UI.OVERPAY_TIMES then return nil end
	return W.Lf("Check the gold: you typed %s, but %s is due.", W.Money(typed), W.Money(due))
end

-- The gold this player has typed into the open trade (read only), copper.
local function typedGold()
	if type(GetPlayerTradeMoney) ~= "function" then return 0 end
	return N(call(GetPlayerTradeMoney)) or 0
end

local function tradePayWanted()
	local rv = rideView()
	if not rv or not (rv.state == "arrived" or rv.state == "paying") then return nil end
	local covered = UI.RaincheckCover(rv)
	if not ((rv.price or 0) > 0 or covered or UI.GuildTip(rv) > 0) or rv.raw and rv.raw.paid then return nil end
	return rv
end

-- Who opened the trade (review #3, 2.2 #1): true = the driver, the summoner to pay, or a crew
-- member the driver named (never just anyone in the group: other riders are in it too);
-- false = anyone else; nil = the game didn't say.
function UI.TradePartnerOK(rv)
	local partner = W.Key(S(call(W.UnitName, "npc")))
	if not partner then return nil, nil end
	local r = rv and rv.raw or {}
	if type(W.RideTrader) == "function" then return call(W.RideTrader, r, partner) == true, partner end
	for _, f in ipairs({ "driverKey", "driver", "payee", "summoner", "summonedBy" }) do
		if S(r[f]) and W.Key(r[f]) == partner then return true, partner end
	end
	return false, partner
end

function showTradePay()
	local tf = TradeFrame
	if type(tf) ~= "table" or type(tf.IsShown) ~= "function" or W.Plain(call(tf.IsShown, tf)) ~= true then return end
	local rv = tradePayWanted()
	local okPartner, partner = UI.TradePartnerOK(rv or rideView())
	if okPartner == false and rideActive(rideView()) then
		-- a stranger opened trade mid-ride: no "Type 50 in silver" under their trade, a warning
		if tradePay then tradePay:Hide() end
		local raw = (rv or rideView() or {}).raw or {}
		local payTo = (S(raw.payto) and (S(raw.payee) and W.ShowName(S(raw.payee), "driver") or W.ShowName(S(raw.payto), "driver")))
			or (S(raw.driver) and W.ShowName(raw.driver, "driver")) or W.L["your driver"]
		UI.Toast(W.Lf("%s isn't your driver or crew. Don't pay this trade: pay %s.", W.ShowName(S(call(W.UnitName, "npc")) or partner, "rider"), payTo), "warn")
		return
	end
	if not rv then
		if tradePay then tradePay:Hide() end
		return
	end
	if not tradePay then
		-- (Design 2) the main button's height, the width of the trade window it hangs under (it cannot sit over the trade)
		tradePay = T.Pill(tf, "", "primary", tonumber((tf.GetWidth and tf:GetWidth())) or 330, T.MAIN.h)
		tradePay:SetPoint("TOPLEFT", tf, "BOTTOMLEFT", 0, -8)
		tradePay:SetPoint("TOPRIGHT", tf, "BOTTOMRIGHT", 0, -8)
		tradePay:SetHeight(T.MAIN.h)
		tradePay:SetFrameStrata("DIALOG")
		Try(tradePay, "EnableMouse", false)
	end
	local total = UI.PayTotal(rv)
	local rcLine = UI.RaincheckLine(rv)
	if total <= 0 and rcLine then
		tradePay:SetLabel(W.Lf("Wuber: %s", rcLine))
	else
		tradePay:SetLabel(W.Lf("Wuber: %s", (rv.payto and (W.Lf("Pay %s", rv.payto) .. ". ") or "") .. (rcLine and (rcLine .. ". ") or "") .. W.FareSteps(total)))
	end
	tradePay:Show()
	-- what the summon really costs against flying (under the strip; hidden without data)
	local line = UI.FlightLine and UI.FlightLine(rv)
	if line then
		if not tradePay.flight then
			-- a dark band (it sits over the game world), gold words
			local fb = CreateFrame("Frame", nil, tradePay)
			fb:SetSize(330, 24)
			fb:SetPoint("TOP", tradePay, "BOTTOM", 0, -4)
			fb.bg = T.Rounded(fb, { 0.07, 0.07, 0.13, 0.92 }, 12, "BACKGROUND", 0)
			fb.text = T.Text(fb, "caption", "gold", "CENTER", "medium")
			fb.text:SetPoint("CENTER", fb, "CENTER", 0, 0)
			fb.text:SetWidth(318)
			tradePay.flight = fb
		end
		tradePay.flight.text:SetText(line)
		tradePay.flight:Show()
	elseif tradePay.flight then
		tradePay.flight:Hide()
	end
	drawOverpay(rv)
end

-- The red overpay line right under the strip (the flight line moves under it while it shows).
function drawOverpay(rv)
	if not (tradePay and tradePay:IsShown()) then return end
	local line = rv and UI.OverpayLine(rv, typedGold()) or nil
	local ob = tradePay.overpay
	if line then
		if not ob then
			ob = CreateFrame("Frame", nil, tradePay)
			ob:SetSize(330, 24)
			ob:SetPoint("TOP", tradePay, "BOTTOM", 0, -4)
			ob.bg = T.Rounded(ob, { 0.07, 0.07, 0.13, 0.92 }, 12, "BACKGROUND", 0)
			ob.text = T.Text(ob, "caption", "red", "CENTER", "medium")
			ob.text:SetPoint("CENTER", ob, "CENTER", 0, 0)
			ob.text:SetWidth(318)
			Try(ob.text, "SetWordWrap", true)
			tradePay.overpay = ob
		end
		ob.text:SetText(line)
		local h = math.ceil(N(call(ob.text.GetStringHeight, ob.text)) or 0)
		ob:SetHeight(math.max(24, h + 10))
		ob:Show()
	elseif ob then
		ob:Hide()
	end
	local fb = tradePay.flight
	if fb then
		fb:ClearAllPoints()
		if ob and ob:IsShown() then
			fb:SetPoint("TOP", ob, "BOTTOM", 0, -4)
		else
			fb:SetPoint("TOP", tradePay, "BOTTOM", 0, -4)
		end
	end
end

---------------------------------------------------------------------------
-- The app opens on the ride's pay screen (the author's test, 18 Nov #1: "Wuber didn't open for the
-- passenger when he got there"). On arrival with something still due, once per ride; when the
-- driver's (or the payee's) trade opens with something due. Never in combat (it opens when combat
-- ends, if still wanted); a window already open is left as it is; an open trade keeps its
-- keyboard focus (the player types the gold there: Wuber only says what to type).
---------------------------------------------------------------------------

local payOpened = {} -- ride id -> true (the arrival open happened, or the window was already open)
local payWaiting -- a combat-deferred open is queued: the reason it will run with ("arrived" outranks "trade")

local function tradeOpen()
	local tf = TradeFrame
	return type(tf) == "table" and type(tf.IsShown) == "function" and W.Plain(call(tf.IsShown, tf)) == true
end

local PAY_MAP_WAIT = 20 -- seconds the open world map holds the pay window back (money is owed, so then it opens anyway)

local function openForPay(why, go)
	local rv = tradePayWanted()
	if not rv or (N(rv.price) or 0) <= 0 then return false end
	if why == "arrived" and payOpened[rv.id] then return false end
	if UI.IsShown and UI.IsShown() then
		payOpened[rv.id] = true
		return false
	end
	if why == "trade" and UI.TradePartnerOK(rv) ~= true then return false end
	if inCombat() then
		-- an arrival that comes while a trade open waits takes its place (that trade may be closed by then)
		local queued = payWaiting
		if why == "arrived" then payWaiting = "arrived" else payWaiting = payWaiting or why end
		if not queued then
			W.AfterCombat(function()
				local reason = payWaiting or why
				payWaiting = nil
				openForPay(reason)
			end)
		end
		return false
	end
	-- (may it open now?) a cinematic holds it as long as it plays, the world map up to 20 seconds
	if not go then
		local okNow = UI.MayOpen("pay")
		if not okNow then
			UI.WhenMayOpen("pay", function() openForPay(why, true) end, {
				every = 1,
				override = function(reason, waited) return reason == "map" and waited >= PAY_MAP_WAIT end,
			})
			return false
		end
	end
	payOpened[rv.id] = true
	-- the ride's own screen, not a look at Home or a dismissed view
	ui.peek = nil
	if type(ui.dismissed) == "table" then ui.dismissed[rv.id] = nil end
	if ui.settingsOpen and UI.CloseSettings then UI.CloseSettings(true) end
	UI.Toggle(true)
	if ui.tab ~= "Ride" and UI.SelectTab then UI.SelectTab("Ride") end
	-- (no edit box of the pay screen takes the keyboard: an open trade's gold box keeps it)
	UI.Refresh(true)
	return true
end

-- UI.OpenForPay("arrived" | "trade"): true when it opened the window now.
function UI.OpenForPay(why)
	return openForPay(why == "trade" and "trade" or "arrived")
end

W.On("TRADE_SHOW", function()
	W.After(0.15, function()
		W.Safe("trade pay", showTradePay)
		if tradeOpen() then W.Safe("pay open", openForPay, "trade") end
	end)
end)
-- (AU24-08) the arrival can be noticed after the 0.15 s look above: show the strip when the ride changes with a trade open
W.Listen("RIDE", function()
	if tradeOpen() then W.Safe("trade pay", showTradePay) end
end)
-- (2.6.0) the rider types the gold: the red overpay line follows it (only the line: no toast, no reopen)
W.On("PLAYER_TRADE_MONEY", function()
	if tradeOpen() and tradePay and tradePay:IsShown() then W.Safe("trade overpay", drawOverpay, tradePayWanted()) end
end)
W.On("TRADE_CLOSED", function()
	if tradePay then tradePay:Hide() end
end)
