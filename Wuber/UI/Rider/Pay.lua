-- Module: UI.Rider.Pay
-- Purpose: Tips (UI.TIP_STOPS, UI.SetTipPct, UI.TipFor, UI.PayTotal) and the how-to-pay strip under the
--   trade window (UI.TradePartnerOK).
-- API: UI.TIP_STOPS, UI.TIP_QUICK, UI.SetTipPct, UI.TipPct, UI.TipFor, UI.PayTotal, UI.TradePartnerOK, UI.GuildRide, UI.GuildTip,
--   UI.OpenForPay, UI.TradeToCome (3.0.0), UI.OVERPAY_TIMES, UI.OverpayLine,
--   (2.9.0 GLOW UP) UI.GlowWould, UI.GlowSignState, UI.GlowName, UI.GlowLine, UI.GlowBadgeTier, UI.GlowBadgeLine,
--   UI.GLOW_SIGN, UI.GlowSignFrame, UI.GlowBadgeFrame
-- Internals: tradePayWanted, Mod.FoodTrade (the food order the open trade is for), Mod.Strip (what stands under the trade, as plain values), Mod.ClickLeft ("Click Trade ..." once the sum is typed), drawStrip, showTradePay, lookForName, openForPay (the app
--   opens on the ride's pay screen), Mod.wordsOf, Mod.StripFrame
-- Uses: UI.Kit
-- Later: UI.Rider.Booking (Evenly), Eats.Track (Eats.IsOrderMage), Eats.Order (Eats.MyOrder), Eats.Handover (Eats.ByHandText), Net.Rides (W.GlowForecastFor, W.GlowDriverRow), Net.Beacons (W.GlowOf), FX.Moments (FX.GlowSign, FX.GlowBadge,
--   FX.GlowCoords) (at run time, nil-safe)
-- Events: listens On TRADE_SHOW, Listen RIDE and EATS (show the strip while a trade is open), On PLAYER_TRADE_MONEY (the red
--   line follows the gold typed), On GROUP_ROSTER_UPDATE, On TRADE_CLOSED; fires (none)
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

-- The tip (Uber-style, the author 18 Nov; buttons, the author's 04 v1 pick): No tip, 10%, 20% or Custom
-- (the stops 0 to 100%), rounded up to whole silver; the last choice is remembered for the
-- account (W.db.tipPct). The total drives every "what to type" line. The rider still types
-- the gold; Wuber never puts it in the trade.
UI.TIP_STOPS = { 0, 10, 15, 20, 25, 30, 40, 50, 75, 100 }
UI.TIP_QUICK = { 0, 10, 20 }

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

-- 2.8.1 BALLER MODE: flat +5g tip per ride (off until pressed; undoable before trade).
function UI.BallerOn(rv)
	local r = rv or rideView()
	if type(r) ~= "table" then return false end
	if type(r.raw) == "table" then return r.raw.baller == true end
	return r.baller == true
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

-- what to type for a ride: what is due plus the chosen tip (and BALLER tip when BALLER MODE is on)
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
Mod.Total = UI.PayTotal -- (the page's data half asks it by this name: "Pay" in a name reads as something that is done)

---------------------------------------------------------------------------
-- 2.9.0 GLOW UP on the rider's screens. Only for a driver whose glow riders see (W.GlowDriverRow: Wuber W.GLOW.VER or
-- newer, not switched off, a row heard); for anyone else every piece here is nil and the screens are the 2.8.2 ones.
-- Pictures come from FX (Moments.lua) and are looked up at run time; no words are drawn next to them but the tooltip's.
---------------------------------------------------------------------------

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

local function glowFX(name)
	local FX = W.FX
	local fn = type(FX) == "table" and FX[name] or nil
	return type(fn) == "function" and fn or nil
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
	local function ink() f.arrow:SetVertexColor(T.RGB("white")) end -- (a white picture: "white" is the ink in a light theme)
	ink()
	T.OnTheme(f, ink)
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
				arrowOn = true
			end
		end
		self.up = arrowOn
		if arrowOn then self.arrow:Show() else self.arrow:Hide() end
		T.PlaceOnce(self.sign, "LEFT", self, "LEFT", arrowOn and 0 or (G.gap + G.arrowW) / 2, 0) -- (alone it stands in the middle of its place)
		self:Show()
		return true
	end
	f:Hide()
	return f
end

-- (2.6.0) The overpay line: gold typed in the trade that is OVERPAY_TIMES (3) times what is due (the fare plus the
-- tip, UI.PayTotal) or more gets a red line under the strip ("50g typed for a 50s fare"). Only words: it never
-- blocks the trade, changes the gold or presses anything. (3.0.0) Far more than that is UI.Overpay's: a big card beside the trade.
UI.OVERPAY_TIMES = 3

-- The red line for typed copper against a ride view, or nil (nothing due, or under 3 times it).
function UI.OverpayLine(rv, typed)
	local due = UI.PayTotal(rv)
	typed = N(typed) or 0
	if due <= 0 or typed < due * UI.OVERPAY_TIMES then return nil end
	return W.Lf("Check the gold: you typed %s, but %s is due.", W.Money(typed), W.Money(due))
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

---------------------------------------------------------------------------
-- How to pay, right under the trade window: after the summon the app is usually closed, so when the driver's trade opens during a
-- ride, words under the game's trade window say exactly what to type ("Type 50 in silver, then click Trade"). Only words: the game
-- lets only the player put gold in a trade.
---------------------------------------------------------------------------

-- [data]
-- The order (Wuber Eats) that the partner of the open trade said yes to, else nil: that trade is for the food, so nobody is warned
-- about it, and what is said under it is what the food costs.
function Mod.FoodTrade(partner)
	local Eats = W.Eats
	if partner == nil or type(Eats) ~= "table" or type(Eats.IsOrderMage) ~= "function" or call(Eats.IsOrderMage, partner) ~= true then return nil end
	local o = call(Eats.MyOrder)
	return type(o) == "table" and o.state == "accepted" and o or nil
end

-- The gold this player has typed into the open trade (read only), copper.
local function typedGold()
	if type(GetPlayerTradeMoney) ~= "function" then return 0 end
	return N(call(GetPlayerTradeMoney)) or 0
end

-- (3.0.0) Exactly what is due stands in the open trade already: only the click is left. The words for it, else nil. The key stands in the middle
-- of a line elsewhere (Drive.Plan), so its first letter is made large here, a Cyrillic one too; Chinese and Korean have none.
function Mod.ClickLeft(total)
	if (N(total) or 0) <= 0 or typedGold() ~= total then return nil end
	local words = W.L["click Trade in the trade window"]
	local a, b = words:byte(1, 2)
	if a == 208 and b and b >= 176 and b <= 191 then return "\208" .. string.char(b - 32) .. words:sub(3) end
	if a == 209 and b and b >= 128 and b <= 143 then return "\208" .. string.char(b + 32) .. words:sub(3) end
	return words:sub(1, 1):upper() .. words:sub(2)
end

local function tradePayWanted()
	local rv = rideView()
	if not rv or not (rv.state == "arrived" or rv.state == "paying") then return nil end
	if not ((rv.price or 0) > 0 or UI.GuildTip(rv) > 0) or rv.raw and rv.raw.paid then return nil end
	if W.PayOnItsWay(rv.raw) then return nil end
	return rv
end

-- What stands under the open trade: text, over (the red line) and flight; or warn: somebody surely from outside the ride's group trades
-- (W.OutsideRideGroup), and it is all that stands under their window, in red, until the trade closes; or nothing at all. once: the same
-- words for anybody else who is not known as the driver or crew. Who is or was in the group may be the crew's (who only clicks the portal
-- is not named to us), so that is a toast and nothing stays. out: what stood there before (a ride that ends unpaid under a trade it warned
-- about still owes its fare, so the warning stays).
function Mod.Strip(out)
	out = out or {}
	local warned = out.warn ~= nil
	out.text, out.over, out.flight, out.warn, out.once = nil, nil, nil, nil, nil
	local rv, view = tradePayWanted(), rideView()
	local okPartner, partner = UI.TradePartnerOK(rv or view)
	local owed = warned and view and view.state == "done" and (N(view.price) or 0) > 0 and not (view.raw and view.raw.paid)
	if okPartner == false and (rideActive(view) or owed) then
		local food = Mod.FoodTrade(partner)
		if food then
			out.text = W.Lf("Wuber: %s", W.Eats.ByHandText(food))
			return out
		end
		local raw = (rv or view or {}).raw or {}
		local payTo = (S(raw.payto) and (S(raw.payee) and W.ShowName(S(raw.payee), "driver") or W.ShowName(S(raw.payto), "driver")))
			or (S(raw.driver) and W.ShowName(raw.driver, "driver")) or W.L["your driver"]
		local words = W.Lf("%s isn't your driver or crew. Don't pay this trade: pay %s.", W.ShowName(S(call(W.UnitName, "npc")) or partner, "rider"), payTo)
		if call(W.OutsideRideGroup, view.raw) == true then out.warn = words elseif rideActive(view) then out.once = words end
		return out
	end
	if not rv or okPartner ~= true then return out end -- (nil: the game has not said who it is yet, lookForName)
	local total = Mod.Total(rv)
	out.text = W.Lf("Wuber: %s", (rv.payto and (W.Lf("Pay %s", rv.payto) .. ". ") or "") .. (Mod.ClickLeft(total) or W.FareSteps(total)))
	-- what the summon really costs against flying (nothing without data)
	out.over, out.flight = UI.OverpayLine(rv, typedGold()), W.Advanced() and UI.FlightLine and UI.FlightLine(rv) or nil
	return out
end

-- [acts]
local showTradePay -- (below) a tip chosen with the trade open changes the words under it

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

function UI.ToggleBaller()
	if type(W.ToggleBaller) ~= "function" then return false, false end
	local ok, on = W.ToggleBaller()
	if ok then
		if on then W.FX.OnBaller() else W.FX.StopBaller() end -- (its gold moment plays, or ends)
		UI.Refresh(true)
		W.Safe("trade pay", showTradePay)
	end
	return ok, on
end

-- [draw]
-- Words too long for one line of this width, as two lines: after a sentence or in place of the " · " where both sides then fit,
-- else after a comma, else where the two come out nearest to each other. Words that need more lines, or that have no width yet: as they are.
local CLOSE = { ["。"] = 2, ["\239\188\140"] = 1 } -- (matched, never drawn)
function Mod.TwoLines(fs, words, room)
	if room <= 1 or words:find("\n", 1, true) or T.FitWidth(fs, words) <= room then return words end
	local best, least, rank
	local function try(a, b, good)
		if a == "" or b == "" or b:sub(1, 2) == "·" then return end
		local wide = math.max(T.FitWidth(fs, a), T.FitWidth(fs, b))
		if wide <= room and (not best or good > rank or good == rank and wide < least) then best, least, rank = a .. "\n" .. b, wide, good end
	end
	for at in words:gmatch("() ") do
		local a, b = words:sub(1, at - 1), words:sub(at + 1)
		if a:sub(-2) == "·" then try(a:sub(1, -4), b, 2) else try(a, b, a:find("[%.!%?]$") and 2 or a:sub(-1) == "," and 1 or 0) end
	end
	for mark, good in pairs(CLOSE) do -- (Chinese has no space after it)
		for at in words:gmatch(mark .. "()") do try(words:sub(1, at - 1), (words:sub(at):gsub("^ ", "")), good) end
	end
	return best or words
end

-- Words in a frame of their own: words can't take the mouse, and a page fades its parts one by one. l.text, l:Say(words or nil: away)
function Mod.wordsOf(parent, size, colour, justify, weight, title, tip)
	local l = CreateFrame("Frame", nil, parent)
	l.text = T.Text(l, size, colour, justify, weight)
	l.text:SetPoint("TOP", l, "TOP", 0, 0)
	function l.Fit(self, w)
		local fs, h = self.text, nil
		if justify == "CENTER" then -- (between two sentences where the width alone can do it: the words stay as they are)
			local a, b = Mod.TwoLines(fs, fs.wuberText or "", w):match("^(.-)\n(.*)$")
			local need = a and math.ceil(math.max(T.FitWidth(fs, a), T.FitWidth(fs, b))) + 1
			if a and a .. " " .. b == fs.wuberText and T.FitWidth(fs, a .. " " .. b:match("^%S+")) > need then h = T.FitPart(fs, math.min(w, need)) end
			h = h or W.Mod("UI.Rider.Booking").Evenly(fs, w)
		end
		h = h or T.FitPart(fs, w)
		self:SetSize(w, math.max(1, h))
		return h
	end
	function l.Say(self, words)
		if words then self.text:SetText(words) end
		self:SetShown(words ~= nil)
	end
	if title then
		l:EnableMouse(true)
		T.Tip(l, title, tip)
	end
	l:Hide()
	return l
end

local strip, stripData = nil, {}
local looked = false -- this open trade was looked at once

-- The strip under the trade window (host), as wide as it: what to type, the red line, and what flying would have cost; or, on a red card,
-- that this trade is not the driver's. It takes no mouse and touches nothing in the trade.
local function drawStrip(host)
	local d = Mod.Strip(stripData)
	if not (d.text or d.warn) then
		if strip then strip:Hide() end
		return
	end
	if not strip then
		strip = CreateFrame("Frame", nil, host)
		strip:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 0, -8)
		strip:SetFrameStrata("DIALOG")
		T.Surface(strip, "float")
		local c = T.Column(strip, { gap = "gap.small" })
		strip.column = c
		strip.words = c:Add(Mod.wordsOf(c.body, "body", "fare", "CENTER", "bold"))
		strip.label = strip.words.text
		strip.overpay = c:Add(Mod.wordsOf(c.body, "sub", "red", "CENTER", "bold"))
		strip.flight = c:Add(Mod.wordsOf(c.body, "caption", "quiet", "CENTER", "medium"))
		strip.wrong = c:Add(Mod.wordsOf(c.body, "body", "red", "CENTER", "bold"))
		-- (a red card is made to lie on a window of glass; here the world is behind it, so it gets a solid ground of its own shape, or its
		-- words are lost over snow)
		local ground = T.Wash(strip, "card", "alert.radius", "BACKGROUND", -6)
		local function paint()
			local r, g, b = T.RGB(T.Look("track.solid"))
			ground:SetColor({ r, g, b, 1 })
		end
		paint()
		T.OnTheme(ground, paint)
		strip.ground = ground
	end
	T.Surface(strip, d.warn and "alert" or "float")
	strip.ground:SetShown(d.warn ~= nil)
	strip.words:Say(d.text)
	strip.overpay:Say(d.over)
	strip.flight:Say(d.flight)
	strip.wrong:Say(d.warn)
	local w = N(host:GetWidth()) or 0
	strip:Show()
	strip:Fit(w >= 200 and w or 330)
end
-- [end]
function Mod.StripFrame() return strip end -- (UI.Overpay's card keeps clear of it)

local function tradeOpen()
	local tf = TradeFrame
	return type(tf) == "table" and type(tf.IsShown) == "function" and W.Plain(call(tf.IsShown, tf)) == true
end

-- (3.0.0) UI.TradeToCome(): the ride has landed, gold is due and no trade for it is open yet. What the trade says then ("Trade Mia 3g") is
-- the news of the landing (UI.Moments).
function UI.TradeToCome()
	local rv = tradePayWanted()
	return rv ~= nil and (N(rv.price) or 0) > 0 and not tradeOpen()
end

function showTradePay()
	if not tradeOpen() then return end
	looked = true
	drawStrip(TradeFrame)
	if stripData.once then UI.Toast(stripData.once, "warn") end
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

-- The game can name the trade partner a moment after the window opens: look again until it does.
local NAME_EVERY = 0.25
local asking = false
local function lookForName()
	asking = false
	local view = rideView()
	if not tradeOpen() or not rideActive(view) then return end
	if UI.TradePartnerOK(view) ~= nil then
		W.Safe("trade pay", showTradePay)
		W.Safe("pay open", openForPay, "trade")
		UI.Refresh(true)
		return
	end
	asking = true
	W.After(NAME_EVERY, lookForName)
end

W.On("TRADE_SHOW", function()
	looked = false
	W.After(0.15, function()
		W.Safe("trade pay", showTradePay)
		if not asking and tradeOpen() and UI.TradePartnerOK(rideView()) == nil then lookForName() end
		if tradeOpen() then W.Safe("pay open", openForPay, "trade") end
		-- (3.0.0) no gold came of the trade before after all: the words then
		if tradeOpen() and W.PayOnItsWay(W.ride) then W.After(3, function() W.Safe("trade pay", showTradePay) end) end
	end)
end)
-- The strip once more, and the toast only when it is a new one.
local function lookAgain()
	local was = stripData.once
	drawStrip(TradeFrame)
	if stripData.once and stripData.once ~= was then UI.Toast(stripData.once, "warn") end
end
-- (AU24-08) the arrival can be noticed after the 0.15 s look above: show the strip when the ride changes with a trade open
W.Listen("RIDE", function()
	if tradeOpen() then W.Safe("trade pay", looked and lookAgain or showTradePay) end
end)
-- The food order that the open trade is for was called off, or its Mage says yes only now: the strip says the same as the ride's page. The
-- toast comes when it is a new one, not at every word of Wuber Eats.
W.Listen("EATS", function()
	if looked and tradeOpen() then W.Safe("trade pay", lookAgain) end
end)
-- The group changed under an open trade: whether its partner is from outside is looked at again.
W.On("GROUP_ROSTER_UPDATE", function()
	if looked and tradeOpen() then W.Safe("trade pay", lookAgain) end
end)
-- (2.6.0) the rider types the gold: the words and the red overpay line follow it, on the ride's page too (no toast, no reopen)
W.On("PLAYER_TRADE_MONEY", function()
	if tradeOpen() and strip and strip:IsShown() then W.Safe("trade overpay", drawStrip, TradeFrame) end
	if tradeOpen() and tradePayWanted() then UI.Refresh() end
end)
W.On("TRADE_CLOSED", function()
	looked, stripData.warn, stripData.once = false, nil, nil
	if strip then strip:Hide() end
end)
