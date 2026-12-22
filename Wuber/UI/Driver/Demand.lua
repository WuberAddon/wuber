-- Module: UI.Driver.Demand
-- Purpose: what riders want (bounties) on the driver's console: the "3 riders want Gadgetzan" line
--   (folded, above the riders), the "Wanted nearby" card (unfolded, on the left) and its sheet with "Serve it";
--   (2.6.0) the busy-zone hint, "5 riders looking for a ride" and under it "3 of them to Orgrimmar" (Net.BusyZones);
--   (2.8) "Where to drive now" in the busy-zone hint's place for a Warlock who is not open: the place most riders want
--   where Wuber hears nobody summoning, how many and how recent;
--   (2.6.5) closed-crew wish toast (05a) and Riders are looking nudge (05b: minimap gold dot + places hover, Drive tab mark, capped quiet toast).
--   (3.0) the same as plain data and named actions (Mod.Data and the other ...Data functions, Mod.Acts), near the end of the file;
--   their test is tests/v3_places/data_test.lua.
-- API: D.screens.demand, D.screens.places, D.DemandCard, D.EnsurePlacesPill, D.DrawPlacesPill, D.HidePlacesPill, D.PlacesBusinessSub
-- Internals: List, Range, Here, IsEligible, PlaceList, drawLine, hideLine, serve, Busy, busyText, drawBusy, hideBusy, maybeCrewWishToast, ridersLooking, ridersLookingTipLine, ridersLookingToastText, maybeRidersLookingToast, whereToDrive, drawWhere,
--   Data, SheetData, LineData, HintData, PillData, CardData, BusinessData, WantedData, WishToastData, LookingToastData, Acts, page
-- Uses: UI.Driver.Screens
-- Later: UI.Driver.State (RidersHere, run time), Net.Slots (W.ChannelNote, run time), Net.BusyZones (W.BusyZones.Summary, run time), Net.DriverList (W.DriverList.PlaceSummary, run time), UI.Driver.Mini (W.UI.ShowDrive, run time), UI.Minimap (W.UI.RefreshMinimap, run time), UI.Window (syncDriveTabMark, run time)
-- Events: listens BOUNTY, BUSYZONES, DRIVERS, DRIVE, SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, On ZONE_CHANGED_NEW_AREA, On PLAYER_ENTERING_WORLD; fires (none)
-- Standalone: no
-- Test: tests/ui/driver/demand_test.lua
-- From: new in Wuber 2.3.0
--
-- The data is Net.Bounty's W.Bounty.Demand() -> { { place, riders, low, high, newest }, ... }
-- (newest: seconds since the latest bounty for that place)
-- (riders who pinned a bounty for a place no open driver serves; anti-abuse, faction and the
-- range are Net.Bounty's). Shown only to the character running a selling service, and only
-- while the Driving setting "Show what riders want" (opts.watchBounty) is on. A bounty is a wish,
-- not a payment: nothing here moves gold. "Serve it" opens the price and place sheet with that
-- place chosen, only when the driver stands there (else its tip says "Go there to serve them").
-- Closed-crew wish toast caps (local UI only, nothing is sent): once per place per hour (WISH_HOUR = 3600)
-- and at most three notes per hour total (WISH_MAX_HOUR = 3), saved with time() in W.db.drive.wishToast;
-- never while open, short of crew in group, in combat or in an instance, and off when opts.watchBounty is off.
-- Nothing is made until there is something to show (an idle console keeps its 2.2 widgets).

local _, W = ...
local Mod = W.Module("UI.Driver.Demand", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local PAD, INNER = ScreensMod.PAD, ScreensMod.INNER
local call, dr, inCombat, money = ScreensMod.call, ScreensMod.dr, ScreensMod.inCombat, ScreensMod.money
local opts, safeScript, setShown = ScreensMod.opts, ScreensMod.safeScript, ScreensMod.setShown
local st = ScreensMod.st
local T = W.Theme

local DR = W.Drive
local D = W.Driver

local S, N = W.Str, W.Num

local MAX_PLACES = 5
local SIDE_MAX_PLACES = 2 -- compact side-pane preview; "See all" opens the full 12-row Places screen
local P = { MAX_SCREEN_ROWS = 12 } -- (2.9.2) Places right now helpers in one table (keeps chunk locals low)

-- Warlock summon drivers only: never Mages / Wuber Eats, never helpers, never raid mode.
function P.isEligible()
	local K = D.kit or {}
	if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then return false end
	if D.Role and D.Role() ~= "driver" then return false end
	local Eats = W.Eats
	if type(Eats) == "table" and type(Eats.IsMage) == "function" and Eats.IsMage() == true then return false end
	if type(W.IsWarlock) == "function" and W.IsWarlock() ~= true then return false end
	local cls = S(dr("Class"))
	if cls and cls:upper() == "MAGE" then return false end
	if dr("IsWarlock") == false then return false end
	return true
end

local function rawSummary()
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.PlaceSummary) ~= "function" then return {} end
	local list = DL.PlaceSummary()
	return type(list) == "table" and list or {}
end

function P.summary()
	if not P.isEligible() then return {} end
	return rawSummary()
end

---------------------------------------------------------------------------
-- The data
---------------------------------------------------------------------------

-- the places riders want, most riders first (then the newest), at most `max`; {} when the
-- setting is off, in raid summons, or for a helper
local function List(max)
	if opts().watchBounty == false then return {} end
	local K = D.kit or {}
	if K.RaidMode and K.RaidMode() then return {} end
	if D.Role and D.Role() ~= "driver" then return {} end
	local B = W.Bounty
	local raw = type(B) == "table" and call(B.Demand) or nil
	if type(raw) ~= "table" then return {} end
	local out = {}
	for _, e in ipairs(raw) do
		local place, riders = type(e) == "table" and S(e.place), type(e) == "table" and N(e.riders)
		if place and place ~= "" and riders and riders >= 1 then
			out[#out + 1] = { place = W.Clean(place, 32), riders = math.floor(riders), low = N(e.low), high = N(e.high), newest = N(e.newest) }
		end
	end
	-- (newest is an age in seconds: the smaller, the newer; none known sorts last)
	local huge = math.huge
	table.sort(out, function(a, b)
		if a.riders ~= b.riders then return a.riders > b.riders end
		if (a.newest or huge) ~= (b.newest or huge) then return (a.newest or huge) < (b.newest or huge) end
		return a.place < b.place
	end)
	for i = #out, (max or MAX_PLACES) + 1, -1 do out[i] = nil end
	return out
end

-- Korean/Chinese game fonts lack U+2013 (en-dash); use ASCII hyphen for CJK or when addon font is off.
function P.priceDash()
	if T.poppins == false then return "-" end
	local loc = W.Locale and type(W.Locale.Code) == "function" and W.Locale.Code() or nil
	if loc == "zhCN" or loc == "zhTW" or loc == "koKR" then return "-" end
	return "–"
end

-- "50s–1g" (one price when low = high), or nil when no pledge is known
local function Range(e, sep)
	local lo, hi = N(e.low), N(e.high)
	if not lo and not hi then return nil end
	lo, hi = lo or hi, hi or lo
	if lo > hi then lo, hi = hi, lo end
	if lo == hi then return money(lo) end
	return money(lo) .. (sep or P.priceDash()) .. money(hi)
end

-- how long ago the newest rider pinned it ("newest": W.Bounty.Demand's age in seconds; a time()
-- stamp, from an older caller, still reads right)
local function age(e)
	local at = N(e.newest)
	if not at then return nil end
	if at > 1e8 then return W.Ago(math.max(0, (N(call(time)) or at) - at)) end
	return W.Ago(math.max(0, at))
end

-- (2.8.2) where the driver stands, asked once for a whole refresh (false: nowhere known)
local function hereName()
	local here = type(W.DestHere) == "function" and call(W.DestHere) or nil
	if type(here) == "table" then here = here.name end
	return S(here) or false
end

-- at: the answer of hereName() when the caller already has it (every row of one refresh), else asked here
local function Here(place, at)
	local here = at
	if here == nil then here = hereName() end
	if not here or not place then return false end
	if type(W.SamePlace) == "function" then return call(W.SamePlace, here, place) == true end
	return here:lower() == place:lower()
end

local function detail(e, sep)
	local bits = { W.Plural(e.riders, "%d rider", "%d riders") }
	local range = Range(e, sep)
	if range then bits[#bits + 1] = range end
	local ago = age(e)
	if ago then bits[#bits + 1] = W.Lf("newest %s", ago) end
	return table.concat(bits, " · ")
end

-- "Serve it": the price and place sheet with that place chosen (only where the driver stands)
local function serve(place)
	if not Here(place) then
		ScreensMod.toast(W.Lf("Go to %s to serve them: Wuber summons riders to where you stand", W.PlaceLabel(place)), "info")
		return false
	end
	return D.ShowSheet("sheet", { dest = place }) == true
end

---------------------------------------------------------------------------
-- A place row (the sheet and the card): the place, "3 riders · 50s–1g · newest 2 min ago",
-- "Serve it"
---------------------------------------------------------------------------

local function placeRow(parent, w)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(w, 56) -- (design 3) the line under the place is the row's full width, below the button
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0, nil, "whole")
	r.coin = T.Icon(r, "coin", 16, "muted", "ARTWORK")
	r.coin:SetPoint("LEFT", r, "LEFT", 12, 0)
	r.place = T.Text(r, "body", "white", "LEFT", "bold")
	r.place:SetPoint("TOPLEFT", r, "TOPLEFT", 38, -12) -- (design 3, P) 12 above the place, the detail line 4 under it
	r.place:SetWidth(w - 38 - 100)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 38, -33)
	r.sub:SetWidth(w - 38 - 12)
	r.serve = T.Pill(r, W.L["Serve it"], "dark", 84, 26)
	r.serve:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -6)
	D.RoomyPill(r.serve, 90, 9) -- (w4) a long translated word: the pill grows to where the place's room ends
	safeScript(r.serve, "OnClick", function()
		if r.e and serve(r.e.place) and r.onServe then r.onServe() end
	end)
	T.Tip(r.serve, W.L["Serve it"], function()
		if r.e and not Here(r.e.place) then return W.L["Go there to serve them. Wuber summons riders to where you stand."] end
		return W.Lf("Opens your price and place with %s chosen. Riders who wanted it hear you serve it.", r.e and W.PlaceLabel(r.e.place) or W.L["this place"])
	end)
	r:EnableMouse(true)
	T.Tip(r, function() return r.e and W.PlaceLabel(r.e.place) or W.L["Wanted"] end, function()
		-- (the full line under the place is read here too, for a place or a range the row has to shrink)
		local line = r.e and (detail(r.e) .. "\n") or ""
		return line .. W.L["Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare."]
	end)
	-- (2.8.2) what each part holds is written when it differs from what it holds (the words, the font set, the
	-- theme); a row whose place, line and "here" are the same as last time is left alone. at: hereName() of this refresh.
	function r.Set(self, e, at)
		self.e = e
		local placeText = W.PlaceLabel(e.place) -- (display only: self.e.place keeps the English name)
		local subText = detail(e)
		local here = Here(e.place, at)
		local theme, poppins, size = T.activeTheme or T.ThemeId(), T.poppins, T.DrawnSize("caption")
		local was = self.drawn
		if not was then was = {} self.drawn = was end
		local font = was.theme ~= theme or was.poppins ~= poppins or was.size ~= size
			or was.pb ~= self.place.wuberBase or was.sb ~= self.sub.wuberBase
		if font or was.placeText ~= placeText or was.pt ~= self.place.wuberText then self.place:SetText(placeText) end
		if font or was.subText ~= subText or was.st ~= self.sub.wuberText then
			self.sub:SetText(subText)
			local sh = math.max(14, math.ceil(N(T.Try(self.sub, "GetStringHeight")) or 14))
			local rh = math.max(50, 28 + sh + 5)
			if self.rowH ~= rh then
				self.rowH = rh
				self:SetHeight(rh)
			end
		end
		if font or was.here ~= here then
			self.serve:SetStyle(here and "primary" or "dark")
			self.serve:SetActive(here)
			self.coin:SetVertexColor(T.RGB(here and "glow" or "muted"))
		end
		was.theme, was.poppins, was.size, was.pb, was.sb = theme, poppins, size, self.place.wuberBase, self.sub.wuberBase
		was.placeText, was.subText, was.here, was.pt, was.st = placeText, subText, here, self.place.wuberText, self.sub.wuberText
	end
	return r
end

---------------------------------------------------------------------------
-- The folded console: one line above the queue (round 13, I9), "3 riders want Gadgetzan" (tap: the sheet)
---------------------------------------------------------------------------

local function drawLine(v, y)
	local list = List(MAX_PLACES)
	if #list == 0 then
		if v.demand then v.demand:Hide() end
		return y
	end
	local b = v.demand
	if not b then
		b = CreateFrame("Button", nil, v.scroll.content)
		b:SetSize(INNER, 30)
		b:RegisterForClicks("LeftButtonUp")
		b.fill = T.PillFill(b, "card", 30, "BACKGROUND", 0)
		b.coin = T.Icon(b, "coin", 14, "muted", "ARTWORK")
		b.coin:SetPoint("LEFT", b, "LEFT", 12, 0)
		b.text = T.Text(b, "sub", "white", "LEFT", "medium")
		b.text:SetPoint("LEFT", b, "LEFT", 32, 0)
		b.text:SetPoint("RIGHT", b, "RIGHT", -26, 0)
		T.FitOrWrap(b.text) -- (one line while a smaller size holds the place and the count, else two)
		b.chev = T.Icon(b, "back", 9, "muted", "OVERLAY")
		b.chev:SetPoint("RIGHT", b, "RIGHT", -10, 0)
		T.Try(b.chev, "SetRotation", math.pi)
		safeScript(b, "OnEnter", function(self) self.fill:SetColor("hover") end)
		safeScript(b, "OnLeave", function(self) self.fill:SetColor("card") end)
		T.Press(b, { fill = b.fill })
		safeScript(b, "OnClick", function() D.ShowSheet("demand") end)
		T.Tip(b, W.L["What riders want"], W.L["Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one."])
		v.demand = b
	end
	local top = list[1]
	local more = #list > 1 and (" · " .. W.Lf("+%d more", #list - 1)) or ""
	b.text:SetText(W.Plural(top.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(top.place)) .. more)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	b:Show()
	return y + 30 + 10
end

local function hideLine(v)
	if v and v.demand then v.demand:Hide() end
end

---------------------------------------------------------------------------
-- The sheet (from the line): every place, each with "Serve it"
---------------------------------------------------------------------------

D.screens.demand = function(parent)
	local sh = T.Sheet(parent, 300, W.L["What riders want"])
	local s = { frame = sh, rows = {} }
	st.screens.demand = s
	local b = sh.body
	s.note = T.Text(b, "caption", "muted", "LEFT", "regular")
	s.note:SetWidth(320)
	T.Lines(s.note, 3) -- (a longer language takes a third line; the sheet is as tall as the lines drawn)
	s.note:SetText(W.L["A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold."])
	s.update = function()
		local list = List(MAX_PLACES)
		local y = 2
		local at = hereName() -- (2.8.2) once for the rows
		for i, e in ipairs(list) do
			local r = s.rows[i]
			if not r then
				r = placeRow(b, 320)
				r.onServe = function() end
				s.rows[i] = r
			end
			r:Set(e, at)
			-- (2.8.2) placed and shown when that changes (these two lines are the only ones that do either)
			if r.atY ~= y then
				r.atY = y
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
			end
			if r.on ~= true then r.on = true r:Show() end
			y = y + 64
		end
		for i = #list + 1, #s.rows do
			if s.rows[i].on ~= false then s.rows[i].on = false s.rows[i]:Hide() end
		end
		if #list == 0 then
			if not s.empty then
				s.empty = T.Text(b, "sub", "muted", "LEFT", "regular")
				s.empty:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -6)
				s.empty:SetWidth(320)
				s.empty:SetText(W.L["Nobody is asking for a place right now."])
			end
			s.empty:Show()
			y = y + 30
		elseif s.empty then
			s.empty:Hide()
		end
		s.note:ClearAllPoints()
		s.note:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 4))
		local noteH = math.max(28, math.ceil(tonumber(s.note:GetStringHeight()) or 28))
		sh:SetSheetHeight(66 + y + 12 + noteH)
	end
	s.enter = function()
		sh:SetTitle(W.L["What riders want"], W.L["Places nobody summons to right now"])
	end
	return s
end

---------------------------------------------------------------------------
-- (2.9.2) "Places right now": unified calm demand board (side-pane card, folded pill, pushed screen)
---------------------------------------------------------------------------

function P.statusInfo(e)
	local stKey = type(e) == "table" and e.status or "open"
	if stKey == "nodriver" then return W.L["No driver"], "glow" end
	if stKey == "busy" then return W.L["Busy"], "amber" end
	if stKey == "crowded" then return W.L["Crowded"], "muted" end
	return W.L["Open"], "teal"
end

function P.priceText(e, sep)
	if type(e) ~= "table" then return nil end
	sep = sep or P.priceDash()
	if N(e.lo) and N(e.hi) then
		if e.lo == e.hi then return money(e.lo) end
		return money(e.lo) .. sep .. money(e.hi)
	end
	if (N(e.bountyRiders) or 0) > 0 and (N(e.bountyLow) or N(e.bountyHigh)) then
		local lo, hi = N(e.bountyLow), N(e.bountyHigh)
		lo, hi = lo or hi, hi or lo
		if lo > hi then lo, hi = hi, lo end
		local r = lo == hi and money(lo) or (money(lo) .. sep .. money(hi))
		if r then return W.Lf("wish %s", r) end
	end
	return nil
end

function P.subText(e, compact, sep)
	local bits = {}
	local drv = N(e.drivers) or 0
	local wait = N(e.waiting) or 0
	local asked = N(e.askedHour) or 0
	local bty = N(e.bountyRiders) or 0
	local pr = P.priceText(e, sep)
	if drv > 0 then
		bits[#bits + 1] = W.Plural(drv, "%d driver", "%d drivers")
		if wait > 0 then
			bits[#bits + 1] = W.Lf("%d waiting", wait)
		elseif asked > 0 then
			bits[#bits + 1] = W.Lf("%d asked this hour", asked)
		else
			bits[#bits + 1] = W.L["0 waiting"]
		end
		if pr then bits[#bits + 1] = pr end
	elseif bty > 0 then
		if not compact then bits[#bits + 1] = W.L["0 drivers"] end
		bits[#bits + 1] = W.Plural(bty, "%d rider wishes", "%d riders wish")
		if pr then bits[#bits + 1] = pr end
		local ago = e.bountyNewest and age({ newest = e.bountyNewest }) or nil
		if ago then bits[#bits + 1] = W.Lf("newest %s", ago) end
	else
		bits[#bits + 1] = W.L["0 drivers"]
		if asked > 0 then bits[#bits + 1] = W.Lf("%d asked this hour", asked) end
	end
	return table.concat(bits, " · ")
end

function P.pillText(top)
	local label = W.PlaceLabel(top.place)
	local drv = N(top.drivers) or 0
	local wait = N(top.waiting) or 0
	local asked = N(top.askedHour) or 0
	local bty = N(top.bountyRiders) or 0
	if drv == 0 and bty > 0 then
		return W.Lf("Places · %s: %s", label, W.Plural(bty, "%d rider wishes", "%d riders wish"))
	elseif wait > 0 then
		return W.Lf("Places · %s: %s, %s", label, W.Plural(drv, "%d driver", "%d drivers"), W.Lf("%d waiting", wait))
	elseif asked > 0 then
		return W.Lf("Places · %s: %s, %s", label, W.Plural(drv, "%d driver", "%d drivers"), W.Lf("%d asked this hour", asked))
	end
	return W.Lf("Places · %s: %s", label, W.Plural(drv, "%d driver", "%d drivers"))
end

-- Quiet subtitle (and calm tone) for the "Places" row in "Your business" (e.g. "2 busy" or "1 wanted" or "")
local subListRef, subTxt, subTone
function D.PlacesBusinessSub(elig)
	if elig == false or (elig == nil and not P.isEligible()) then return "", "muted" end
	local list = rawSummary()
	if list == subListRef then return subTxt, subTone end
	local busy, wanted = 0, 0
	for _, e in ipairs(list) do
		if e.status == "busy" then busy = busy + 1
		elseif e.status == "nodriver" then wanted = wanted + 1 end
	end
	subListRef = list
	if busy > 0 then subTxt, subTone = W.Lf("%d busy", busy), "amber"
	elseif wanted > 0 then subTxt, subTone = W.Lf("%d wanted", wanted), "glow"
	else subTxt, subTone = "", "muted" end
	return subTxt, subTone
end

function P.attachPlacesTip(frame)
	T.Tip(frame, W.L["Places right now"], W.L["Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."])
end

function D.EnsurePlacesPill(v)
	local b = v and v.placesPill
	if b then return b end
	if not (v and v.scroll and v.scroll.content) then return nil end
	b = CreateFrame("Button", nil, v.scroll.content)
	b:SetSize(INNER, 30)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.PillFill(b, "card", 30, "BACKGROUND", 0)
	b.dot = T.Circle(b, 7, "accent", "ARTWORK")
	b.dot:SetPoint("LEFT", b, "LEFT", 12, 0)
	b.text = T.Text(b, "sub", "white", "LEFT", "medium")
	b.text:SetPoint("LEFT", b.dot, "RIGHT", 7, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -24, 0)
	b.text:SetWidth(INNER - 50)
	T.FitOrWrap(b.text)
	b.chev = T.Icon(b, "back", 9, "muted", "OVERLAY")
	b.chev:SetPoint("RIGHT", b, "RIGHT", -10, 0)
	T.Try(b.chev, "SetRotation", math.pi)
	safeScript(b, "OnEnter", function(self)
		self.fill:SetColor("hover")
		if not self.tipAttached then self.tipAttached = true; P.attachPlacesTip(self) end
	end)
	safeScript(b, "OnLeave", function(self) self.fill:SetColor("card") end)
	T.Press(b, { fill = b.fill })
	safeScript(b, "OnClick", function() D.ShowScreen("places") end)
	b:Hide()
	v.placesPill = b
	return b
end

-- Compact 1-line summary pill for the folded console (drawn BELOW active riders, Simple or Advanced, open or closed)
function D.DrawPlacesPill(v, y, elig)
	if elig == false or (elig == nil and not P.isEligible()) then
		if v and v.placesPill then v.placesPill:Hide() end
		return y
	end
	local list = rawSummary()
	if #list == 0 then
		if v and v.placesPill then v.placesPill:Hide() end
		return y
	end
	local b = D.EnsurePlacesPill(v)
	if not b then return y end
	if b.lastListRef ~= list then
		b.lastListRef = list
		local top = list[1]
		local _, tone = P.statusInfo(top)
		if b.drawnTone ~= tone then
			b.drawnTone = tone
			b.dot:SetVertexColor(T.RGB(tone))
		end
		local text = P.pillText(top)
		if b.text.wuberText ~= text then
			b.text:SetText(text)
			local th = math.ceil(N(T.Try(b.text, "GetStringHeight")) or 14)
			b.pillH = math.max(30, th + 12)
			b:SetHeight(b.pillH)
		end
	end
	local h = b.pillH or 30
	if b.atY ~= y then
		b.atY = y
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	end
	if not b:IsShown() then b:Show() end
	return y + h + 10
end

function D.HidePlacesPill(v)
	if v and v.placesPill then v.placesPill:Hide() end
end

-- Unified side-pane card row ("Places right now"): keeps r.coin, r.place, r.sub, r.serve geometry and dirty-checking
local function placesCardRow(parent, w)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(w, 50)
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
	r.coin = T.Icon(r, "ms_pin", 16, "muted", "ARTWORK")
	r.coin:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -8)
	r.place = T.Text(r, "body", "white", "LEFT", "bold")
	r.place:SetPoint("TOPLEFT", r, "TOPLEFT", 34, -9)
	r.place:SetWidth(w - 34 - 102)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	D.WrapLines(r.sub, 2)
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -28)
	r.sub:SetWidth(w - 24)
	r.serve = T.Pill(r, W.L["Serve it"], "dark", 84, 24)
	r.serve:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -4)
	D.RoomyPill(r.serve, 90, 9)
	safeScript(r.serve, "OnClick", function()
		if not r.e then return end
		if r.e.mine then -- (2.9.5) I summon there already: nothing to serve, nowhere to travel
			D.ShowScreen("places")
		elseif Here(r.e.place) then
			D.ShowSheet("sheet", { dest = r.e.place })
		else
			D.ShowScreen("places", { notePlace = r.e.place })
		end
	end)
	T.Tip(r.serve, function()
		if r.e and not r.e.mine and Here(r.e.place) then return W.L["Serve it"] end
		return W.L["Places right now"]
	end, function()
		if r.e and r.e.mine then
			local Tip = W.L["See all places Wuber hears right now and in the last hour."]
			return Tip
		end
		if r.e and Here(r.e.place) then
			return W.Lf("Opens your price and place with %s chosen. Riders who wanted it hear you serve it.", W.PlaceLabel(r.e.place))
		end
		return W.Lf("Travel to %s first. Wuber summons riders to where you stand.", r.e and W.PlaceLabel(r.e.place) or W.L["this place"])
	end)
	r:EnableMouse(true)
	T.Tip(r, function() return r.e and W.PlaceLabel(r.e.place) or W.L["Places right now"] end, function()
		local line = r.e and (P.subText(r.e, false) .. "\n") or ""
		local Tip = line .. W.L["Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."]
		return Tip
	end)
	function r.Set(self, e, at)
		self.e = e
		local placeText = W.PlaceLabel(e.place)
		local subText = P.subText(e, true)
		local here = not e.mine and Here(e.place, at) -- (a place I summon at already shows its status word)
		local tagWord, tone = P.statusInfo(e)
		local btnLabel = here and W.L["Serve it"] or tagWord
		local theme, poppins, size = T.activeTheme or T.ThemeId(), T.poppins, T.DrawnSize("caption")
		local was = self.drawn
		if not was then was = {} self.drawn = was end
		local font = was.theme ~= theme or was.poppins ~= poppins or was.size ~= size
			or was.pb ~= self.place.wuberBase or was.sb ~= self.sub.wuberBase
		if font or was.placeText ~= placeText or was.pt ~= self.place.wuberText then self.place:SetText(placeText) end
		if font or was.subText ~= subText or was.st ~= self.sub.wuberText then
			self.sub:SetText(subText)
			local sh = math.max(14, math.ceil(N(T.Try(self.sub, "GetStringHeight")) or 14))
			local rh = math.max(50, 28 + sh + 5)
			if self.rowH ~= rh then
				self.rowH = rh
				self:SetHeight(rh)
			end
		end
		if font or was.here ~= here or was.btnLabel ~= btnLabel or was.tone ~= tone then
			self.serve:SetLabel(btnLabel)
			self.serve:SetStyle(here and "primary" or "dark")
			self.serve:SetActive(here)
			self.coin:SetVertexColor(T.RGB(here and "glow" or tone))
		end
		was.theme, was.poppins, was.size, was.pb, was.sb = theme, poppins, size, self.place.wuberBase, self.sub.wuberBase
		was.placeText, was.subText, was.here, was.btnLabel, was.tone = placeText, subText, here, btnLabel, tone
		was.pt, was.st = self.place.wuberText, self.sub.wuberText
	end
	return r
end

-- D.DemandCard(parent, w) -> card; card:Update() -> its height (0 and hidden when nothing)
-- Unified "Places right now" top-5 card (live manned hubs + unserved bounties) with "See all" link.
function D.DemandCard(parent, w)
	w = w or INNER
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(w, 40)
	card.head = T.Text(card, "body", "white", "LEFT", "bold")
	card.head:SetPoint("TOPLEFT", card, "TOPLEFT", 4, 0)
	card.head:SetText(W.L["Places right now"])
	card.seeAll = T.Pill(card, W.L["See all"], "ghost", 72, 20)
	card.seeAll:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, 0)
	T.Box(card.seeAll.label, card.seeAll, { min = 56, max = 128, pad = 18, flow = true })
	safeScript(card.seeAll, "OnClick", function() D.ShowScreen("places") end)
	T.Tip(card.seeAll, W.L["Places right now"], W.L["See all places Wuber hears right now and in the last hour."])
	local saw = math.max(72, N(card.seeAll:GetWidth()) or 72)
	card.head:SetWidth(math.max(80, w - saw - 12))
	card:EnableMouse(true)
	P.attachPlacesTip(card)
	card.rows = {}
	function card.Update(self)
		local list = P.summary()
		local count = math.min(#list, SIDE_MAX_PLACES)
		local y = 22
		local at = hereName()
		for i = 1, count do
			local e = list[i]
			local r = self.rows[i]
			if not r then
				r = placesCardRow(self, w)
				self.rows[i] = r
			end
			r:Set(e, at)
			if r.atY ~= y then
				r.atY = y
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
			end
			if r.on ~= true then r.on = true r:Show() end
			y = y + (r.rowH or 50) + 3
		end
		for i = count + 1, #self.rows do
			if self.rows[i].on ~= false then self.rows[i].on = false self.rows[i]:Hide() end
		end
		local show = count > 0
		if self.shownState ~= show then
			self.shownState = show
			setShown(self, show)
		end
		if not show then return 0 end
		if self.heightIs ~= y then
			self.heightIs = y
			self:SetHeight(y)
		end
		return y
	end
	card:Hide()
	return card
end

---------------------------------------------------------------------------
-- (2.9.2) Lazy-built pushed screen D.screens.places ("Places right now")
---------------------------------------------------------------------------

local function sortPlacesForScreen(raw, mode)
	local out = {}
	for _, e in ipairs(raw) do
		if mode ~= "nodriver" or (N(e.drivers) or 0) == 0 then
			out[#out + 1] = e
		end
	end
	if mode == "waiting" then
		table.sort(out, function(a, b)
			local wa, wb = (N(a.waiting) or 0) + (N(a.bountyRiders) or 0), (N(b.waiting) or 0) + (N(b.bountyRiders) or 0)
			if wa ~= wb then return wa > wb end
			if (N(a.askedHour) or 0) ~= (N(b.askedHour) or 0) then return (N(a.askedHour) or 0) > (N(b.askedHour) or 0) end
			if (N(a.drivers) or 0) ~= (N(b.drivers) or 0) then return (N(a.drivers) or 0) < (N(b.drivers) or 0) end
			return a.place < b.place
		end)
	elseif mode == "nodriver" then
		table.sort(out, function(a, b)
			if (N(a.bountyRiders) or 0) ~= (N(b.bountyRiders) or 0) then return (N(a.bountyRiders) or 0) > (N(b.bountyRiders) or 0) end
			if (N(a.askedHour) or 0) ~= (N(b.askedHour) or 0) then return (N(a.askedHour) or 0) > (N(b.askedHour) or 0) end
			return a.place < b.place
		end)
	end
	while #out > P.MAX_SCREEN_ROWS do out[#out] = nil end
	return out
end

local function makeSortChip(parent, id, label, onPick)
	local b = T.Pill(parent, label, "dark", 80, 26)
	b.id = id
	T.Box(b.label, b, { min = 72, max = INNER, pad = 22, flow = true })
	function b.SetChosen(self, on)
		self.chosen = on and true or false
		self:SetStyle(on and "primary" or "dark")
	end
	safeScript(b, "OnClick", function() onPick(id) end)
	T.Tip(b, label, W.L["Sort places by this view."])
	return b
end

local function placesScreenRow(parent, w, onGoThere)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(w, 66)
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
	r.place = T.Text(r, "body", "white", "LEFT", "bold")
	r.place:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -10)
	r.place:SetWidth(w - 12 - 104)
	r.tag = T.Tag(r, "", { h = 20, size = "caption", weight = "bold", fill = "panel", text = "muted", pad = 8, min = 48 })
	r.tag:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -8)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	D.WrapLines(r.sub, 2)
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -32)
	r.sub:SetWidth(w - 12 - 106)
	r.btn = T.Pill(r, W.L["Go there"], "dark", 84, 24)
	r.btn:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -10, 8)
	safeScript(r.btn, "OnClick", function()
		if not r.e or r.e.mine then return end
		if Here(r.e.place) then
			onGoThere(nil)
			D.ShowSheet("sheet", { dest = r.e.place })
		else
			onGoThere(r.e.place)
		end
	end)
	T.Tip(r.btn, function()
		if r.e and Here(r.e.place) then return W.L["Serve it"] end
		return W.L["Go there"]
	end, function()
		if r.e and Here(r.e.place) then
			return W.Lf("Opens your price and place with %s chosen. Your price stays yours.", W.PlaceLabel(r.e.place))
		end
		return W.Lf("Travel to %s first. Wuber summons riders to where you stand.", r.e and W.PlaceLabel(r.e.place) or W.L["this place"])
	end)
	r:EnableMouse(true)
	T.Tip(r, function() return r.e and W.PlaceLabel(r.e.place) or W.L["Places right now"] end, function()
		local line = r.e and (P.subText(r.e, false) .. "\n") or ""
		local Tip = line .. W.L["Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."]
		return Tip
	end)
	function r.Set(self, e, at)
		self.e = e
		local here = Here(e.place, at)
		local placeText = W.PlaceLabel(e.place)
		if here then placeText = placeText .. " " .. W.L["(you are here)"] end
		local tagText, tagTone = P.statusInfo(e)
		self.tag:SetTag(tagText, "panel", tagTone)
		local tagW = N(self.tag:GetWidth()) or 72
		self.place:SetWidth(math.max(80, w - 12 - tagW - 18))
		self.place:SetText(placeText)
		local btnText = here and W.L["Serve it"] or W.L["Go there"]
		local bw = math.max(76, math.min(160, math.ceil((T.TextWidth(self.btn.label, btnText) or 50) * 1.15) + 28))
		self.btn:SetWidth(bw)
		self.btn:SetLabel(btnText)
		self.btn:SetStyle(here and "primary" or "dark")
		self.btn:SetActive(true)
		-- (2.9.5) a place I summon at already: its status word above is all there is to say, no "Serve it", no "Go there"
		self.btn:SetShown(not e.mine)
		self.sub:SetWidth(e.mine and w - 24 or math.max(90, w - 12 - bw - 18))
		self.sub:SetText(P.subText(e, false))
		local sh = math.max(16, math.ceil(N(T.Try(self.sub, "GetStringHeight")) or 16))
		local rh = math.max(64, 32 + sh + 8)
		self:SetHeight(rh)
		return rh
	end
	return r
end

D.screens.places = function(parent)
	local s = ScreensMod.Screen(parent, W.L["Places right now"])
	st.screens.places = s
	s.sort = "pressure"
	s.notePlace = nil
	s.rows = {}
	local c = s.content

	s.sub = T.Text(c, "caption", "muted", "LEFT", "regular")
	D.WrapLines(s.sub, 2)
	s.sub:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -2)
	s.sub:SetWidth(INNER - 8)
	s.sub:SetText(W.L["Where riders are waiting or asking"])

	local chipSpecs = {
		{ "pressure", W.L["Busy & few drivers"] },
		{ "waiting",  W.L["Most waiting"] },
		{ "nodriver", W.L["No driver yet"] },
	}
	s.chips = {}
	local function pickSort(id)
		s.sort = id
		s.update()
	end
	for i, spec in ipairs(chipSpecs) do
		s.chips[i] = makeSortChip(c, spec[1], spec[2], pickSort)
	end

	s.empty = ScreensMod.para(c, "sub", "muted", INNER - 16)
	s.empty:Hide()

	s.travelNote = T.Card(c, INNER, 48, { colour = "panel", radius = 12, shadow = false })
	s.travelNote.text = ScreensMod.para(s.travelNote, "caption", "white", INNER - 24)
	s.travelNote.text:SetPoint("TOPLEFT", s.travelNote, "TOPLEFT", 12, -10)
	s.travelNote:Hide()

	s.footer = ScreensMod.para(c, "caption", "muted", INNER - 8)

	local function setNotePlace(place)
		s.notePlace = place
		s.update()
	end

	s.update = function()
		local sh = math.max(16, math.ceil(N(T.Try(s.sub, "GetStringHeight")) or 16))
		local y = 2 + sh + 8
		-- Layout sort chips horizontally, wrapping to a second line cleanly in longer languages
		local cx, cy = PAD, y
		for _, ch in ipairs(s.chips) do
			ch:SetChosen(ch.id == s.sort)
			local cw = math.min(INNER, math.max(72, math.ceil((T.TextWidth(ch.label, ch.label:GetText() or "") or 50) * 1.15) + 28))
			ch:SetWidth(cw)
			if cx > PAD and cx + cw > PAD + INNER then
				cx = PAD
				cy = cy + 30
			end
			ch:ClearAllPoints()
			ch:SetPoint("TOPLEFT", c, "TOPLEFT", cx, -cy)
			ch:Show()
			cx = cx + cw + 6
		end
		y = cy + 26 + 6

		if s.notePlace and s.notePlace ~= "" then
			s.travelNote.text:SetText(W.Lf("Travel to %s first. Wuber summons riders to where you stand.", W.PlaceLabel(s.notePlace)))
			local nh = math.max(36, (s.travelNote.text.paraH or 22) + 14)
			s.travelNote:SetHeight(nh)
			s.travelNote:ClearAllPoints()
			s.travelNote:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			s.travelNote:Show()
			y = y + nh + 6
		else
			s.travelNote:Hide()
		end

		local all = P.summary()
		local list = sortPlacesForScreen(all, s.sort)
		local at = hereName()
		for i, e in ipairs(list) do
			local r = s.rows[i]
			if not r then
				r = placesScreenRow(c, INNER, setNotePlace)
				s.rows[i] = r
			end
			local rh = r:Set(e, at)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			r:Show()
			y = y + rh + 4
		end
		for i = #list + 1, #s.rows do s.rows[i]:Hide() end

		if #list == 0 then
			local msg = (s.sort == "nodriver" and #all > 0)
				and W.L["Every active place has a driver right now."] -- Para
				or W.L["No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here."]
			s.empty:SetText(msg)
			s.empty:ClearAllPoints()
			s.empty:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 8, -(y + 6))
			s.empty:Show()
			y = y + (s.empty.paraH or 36) + 14
		else
			s.empty:Hide()
		end

		s.footer:SetText(W.L["Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours."])
		s.footer:ClearAllPoints()
		s.footer:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -(y + 2))
		s.footer:Show()
		y = y + (s.footer.paraH or 32) + 14
		s.scroll:SetContentHeight(y)
		if type(s.scroll.Snap) == "function" then s.scroll:Snap() end
	end

	s.enter = function(arg)
		s.notePlace = (type(arg) == "table" and S(arg.notePlace)) or nil
		s.sort = s.sort or "pressure"
	end
	return s
end

---------------------------------------------------------------------------
-- (2.6.0) The busy-zone hint: a quiet line above the riders (and the busiest zone under it), folded or unfolded, from the riders Wuber heard
-- asking for a driver in the last 10 minutes (Net.BusyZones: each rider once). A zone shows only when a rider's own
-- request named a place in it: an ask never says where the rider stands, so none is guessed. Hidden when nobody
-- asked, for a helper and in raid summons. Nothing is sent.
---------------------------------------------------------------------------

local function Busy()
	local K = D.kit or {}
	if K.RaidMode and K.RaidMode() then return nil end
	if D.Role and D.Role() ~= "driver" then return nil end
	local q = dr("Sorted")
	if type(q) == "table" and #q > 0 then return nil end
	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary) or nil
	if type(s) ~= "table" or not N(s.riders) or s.riders < 1 then return nil end
	return s
end

local function askingText(n, capped)
	if capped then
		return W.Plural(n, "%d+ riders asked for a summon in the last 10 minutes", "%d+ riders asked for a summon in the last 10 minutes")
	end
	return W.Plural(n, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes")
end

local function checkingText(n, capped)
	if capped then
		return W.Plural(n, "%d+ Wuber players checked for drivers", "%d+ Wuber players checked for drivers")
	end
	return W.Plural(n, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers")
end

-- the line's parts: asking count, busiest zone ("2 of them to Orgrimmar"), and quieter checking count
local function busyText(s)
	local asking = N(s.asking) or 0
	local checking = N(s.checking) or 0
	local cap = s.capped == true and W.BusyZones and W.BusyZones.MAX or nil
	local text, zone, quiet
	if asking > 0 then
		text = askingText(asking, cap ~= nil and asking >= cap)
		local top = type(s.zones) == "table" and s.zones[1] or nil
		if type(top) == "table" and S(top.zone) and N(top.riders) then
			zone = W.Lf("%d of them to %s", top.riders, W.PlaceLabel(top.zone))
		end
		if checking > 0 then
			quiet = checkingText(checking, cap ~= nil and checking >= cap)
		end
	elseif checking > 0 then
		text = checkingText(checking, cap ~= nil and checking >= cap)
	end
	return text, zone, quiet
end

local function drawBusy(v, y)
	-- (2.8) not open and a place is worth naming: "Where to drive now" stands here instead, never both
	local whereY = Mod.drawWhere and Mod.drawWhere(v, y) or nil
	if whereY then
		if v.busy then v.busy:Hide() end
		return whereY
	end
	local s = Busy()
	if not s then
		if v.busy then v.busy:Hide() end
		return y
	end
	local b = v.busy
	if not b then
		b = CreateFrame("Frame", nil, v.scroll.content)
		b:SetSize(INNER, 18)
		b.text = T.Text(b, "caption", "muted", "LEFT", "regular")
		D.WrapLines(b.text, 2) -- (a long translation wraps to a second line, never cut)
		b.text:SetWidth(INNER - 8)
		b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -2)
		-- the busiest zone under it (two short parts: each fits whole in every language)
		b.zone = T.Text(b, "caption", "muted", "LEFT", "regular")
		D.WrapLines(b.zone, 2)
		b.zone:SetWidth(INNER - 8)
		b.zone:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
		b.checking = T.Text(b, "caption", "muted", "LEFT", "regular")
		D.WrapLines(b.checking, 2)
		b.checking:SetWidth(INNER - 8)
		b.checking:SetPoint("TOPLEFT", b.zone, "BOTTOMLEFT", 0, -2)
		b:EnableMouse(true)
		T.Tip(b, W.L["Riders looking"], W.L["Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it."])
		v.busy = b
	end
	local text, zone, quiet = busyText(s)
	if not text then
		b:Hide()
		return y
	end
	b.text:SetText(text)
	local th = math.max(14, math.ceil(N(T.Try(b.text, "GetStringHeight")) or 14))
	if zone then
		b.zone:SetText(zone)
		b.zone:Show()
		th = th + 2 + math.max(14, math.ceil(N(T.Try(b.zone, "GetStringHeight")) or 14))
	else
		b.zone:Hide()
	end
	if quiet then
		b.checking:ClearAllPoints()
		b.checking:SetPoint("TOPLEFT", zone and b.zone or b.text, "BOTTOMLEFT", 0, -2)
		b.checking:SetText(quiet)
		b.checking:Show()
		th = th + 2 + math.max(14, math.ceil(N(T.Try(b.checking, "GetStringHeight")) or 14))
	else
		b.checking:Hide()
	end
	b:SetHeight(th + 4)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	b:Show()
	return y + th + 4 + 8
end

local function hideBusy(v)
	if v and v.busy then v.busy:Hide() end
	if v and v.where then v.where:Hide() end
end

---------------------------------------------------------------------------
-- (2.6.5) Closed-crew wish note: for a Warlock online with a full crew in group (265-D14), not open, not in
-- combat or an instance, when BOUNTY "demand" fires and a place has 2+ riders: "2 riders want Gadgetzan  [Open my shift]"
---------------------------------------------------------------------------

local WISH_HOUR = 3600
local WISH_MAX_HOUR = 3
local WISH_QUIET_GAP, LOOKING_GAP, LOOKING_DAY, LOOKING_MAX_DAY, LOOKING_SILENCE = 600, 7200, 86400, 2, 7 * 86400
local LOOKING_HOVER_PLACES, LOOKING_TOAST_PLACES = 5, 3

local function wishStamp()
	return N(call(time))
end

local function openFromWishToast()
	if inCombat() and dr("IsOpen") ~= true then
		local K = D.kit or {}
		if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then
			ScreensMod.toast(W.L["Starting works after the fight"], "warn")
		else
			ScreensMod.toast(W.L["Opening works after the fight"], "warn")
		end
		return false
	end
	if dr("IsOpen") == true then return true end
	if type(D.SetOnline) ~= "function" then error("D.SetOnline missing") end
	return D.SetOnline(true)
end

local function showDriveConsole()
	local UI = W.UI
	if not UI then return end
	if type(UI.Toggle) ~= "function" then error("UI.Toggle missing") end
	if type(UI.ShowDrive) ~= "function" then error("UI.ShowDrive missing") end
	UI.Toggle(true)
	UI.ShowDrive("console")
end

local function maybeCrewWishToast()
	if opts().watchBounty == false then return false end
	if dr("IsOpen") == true then return false end
	if not DR.on or dr("Mode") ~= "sell" or dr("CrewShort") ~= false then return false end
	if dr("IsWarlock") ~= true or dr("IsCaptain") == false then return false end
	if dr("Lock") or W.provider then return false end
	if inCombat() then return false end
	if type(W.NewsHeldInside) ~= "function" then error("W.NewsHeldInside missing") end
	if W.NewsHeldInside() == true then return false end -- (2.8.2) a battleground lets it through with "Alerts in battlegrounds" on
	local UI = W.UI
	if not (type(UI) == "table" and type(UI.Toast) == "function") then return false end
	if type(UI.MayOpen) ~= "function" then error("UI.MayOpen missing") end
	if UI.MayOpen("toast") ~= true then return false end
	local t = wishStamp()
	local db = W.db
	if not t or type(db) ~= "table" then return false end
	if type(db.drive) ~= "table" then
		if type(DR.InitDB) ~= "function" then error("DR.InitDB missing") end
		DR.InitDB()
	end
	local d = db.drive
	if type(d) ~= "table" then return false end
	local wt = type(d.wishToast) == "table" and d.wishToast or {}
	local rawAt = type(wt.at) == "table" and wt.at or {}
	local rawByPlace = type(wt.byPlace) == "table" and wt.byPlace or {}
	local keptAt = {}
	for _, ts in ipairs(rawAt) do
		if type(ts) == "number" and t - ts < WISH_HOUR and ts <= t + 60 then
			keptAt[#keptAt + 1] = ts
		end
	end
	if #keptAt >= WISH_MAX_HOUR then return false end
	local keptByPlace = {}
	for pk, ts in pairs(rawByPlace) do
		if type(pk) == "string" and type(ts) == "number" and t - ts < WISH_HOUR and ts <= t + 60 then
			keptByPlace[pk] = ts
		end
	end
	local list = List(MAX_PLACES)
	local pick
	for _, e in ipairs(list) do
		local pk = e.place:lower()
		if e.riders >= 2 and not keptByPlace[pk] then
			pick = e
			break
		end
	end
	if not pick then return false end
	local text = W.Plural(pick.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(pick.place))
	local shown = UI.Toast(text, "ask", showDriveConsole, nil, { label = W.L["Open my shift"], tip = W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."], fn = openFromWishToast })
	if not shown then return false end
	if type(shown) == "table" then shown.tip = W.L["Click to open your driver console."] end
	keptAt[#keptAt + 1] = t
	keptByPlace[pick.place:lower()] = t
	d.wishToast = { at = keptAt, byPlace = keptByPlace }
	return true
end

-- (2.6.5 05b) Riders are looking: Warlock online and not driving, outside combat/instances, 2+ unserved asks or wishes
local function canonWantedPlace(place)
	place = S(place)
	if not place or place == "" then return nil end
	local cleaned = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	if type(W.ValidDest) == "function" and cleaned ~= "" then
		local name, valid = W.ValidDest(cleaned)
		if valid and S(name) then return name end
	end
	return W.Clean(place, 32)
end
local function isPlaceServedByOpen(place, openDests)
	if type(W.SamePlace) ~= "function" then error("W.SamePlace missing") end
	local isZone = false
	for _, p in ipairs(type(W.PLACES) == "table" and W.PLACES or {}) do
		if p.name == place then isZone = (p.kind == "zone") break end
	end
	local BZ = W.BusyZones
	for _, dest in ipairs(openDests) do
		if call(W.SamePlace, dest, place) == true then return true end
		if isZone and type(BZ) == "table" and type(BZ.ZoneOf) == "function" and call(BZ.ZoneOf, dest) == place then return true end
	end
	return false
end

-- list: the drivers as UI.Drivers() has just given them, when the caller has them to hand (else they are read here)
local function ridersLooking(list)
	if W.db and W.db.ridersWaiting == false then return nil end
	if type(W.IsWarlock) ~= "function" then error("W.IsWarlock missing") end
	if call(W.IsWarlock) ~= true or DR.on == false or dr("IsOpen") == true or dr("IsCaptain") == false then return nil end
	if dr("Lock") or W.provider or inCombat() then return nil end
	local K = D.kit or {}
	if (K.RaidMode and K.RaidMode()) or dr("Mode") == "raid" then return nil end
	if type(W.NewsHeldInside) ~= "function" then error("W.NewsHeldInside missing") end
	if W.NewsHeldInside() == true then return nil end -- (2.8.2) a battleground lets it through with "Alerts in battlegrounds" on
	local src = list ~= nil and list or (type(W.drivers) == "table" and W.drivers or {})
	local openDests, anyOpen, manned = {}, false, {} -- manned: where any driver heard is open or busy, hearsay too (whereToDrive)
	for k, drv in pairs(type(src) == "table" and src or {}) do
		local st = type(drv) == "table" and drv.state or nil
		if (st == "open" or st == "busy") and (list ~= nil or (drv.name ~= nil and (drv.key ~= nil or k ~= nil))) then
			local dest = S(drv.dest)
			if dest then manned[#manned + 1] = dest end
			if st == "open" and not (drv.told or (type(drv.raw) == "table" and drv.raw.told)) then
				anyOpen = true
				if dest and dest ~= "" and dest ~= "Unknown" then openDests[#openDests + 1] = dest end
			end
		end
	end
	local byPlace, seenKeys, unplaced = {}, {}, 0
	local newest = {} -- place -> seconds since the latest rider asked for it
	local function heardAt(place, age)
		if age and (not newest[place] or age < newest[place]) then newest[place] = age end
	end
	local rawB
	if opts().watchBounty ~= false then
		local B = W.Bounty
		rawB = type(B) == "table" and call(B.Demand) or nil
	end
	if type(rawB) == "table" then
		local live = type(W.bounties) == "table" and W.bounties or nil
		for _, e in ipairs(rawB) do
			local p, r = type(e) == "table" and S(e.place) or nil, type(e) == "table" and N(e.riders) or nil
			local cp = (p and p ~= "" and r and r >= 1) and canonWantedPlace(p) or nil
			if cp then
				heardAt(cp, N(e.newest))
				local senders = live and type(live[p]) == "table" and live[p] or nil
				if senders and next(senders) ~= nil then
					for k in pairs(senders) do
						if not seenKeys[k] then seenKeys[k] = true; byPlace[cp] = (byPlace[cp] or 0) + 1 end
					end
				else
					byPlace[cp] = (byPlace[cp] or 0) + math.floor(r)
				end
			end
		end
	end
	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary) or nil
	if type(s) == "table" and N(s.riders) and s.riders >= 1 then
		if type(s.byKey) == "table" then
			for k, dest in pairs(s.byKey) do
				if not seenKeys[k] then
					seenKeys[k] = true
					local cp = (type(dest) == "string" and dest ~= "") and canonWantedPlace(dest) or nil
					if cp then
						byPlace[cp] = (byPlace[cp] or 0) + 1
						heardAt(cp, type(s.ageByKey) == "table" and N(s.ageByKey[k]) or nil)
					else
						unplaced = unplaced + 1
					end
				end
			end
		else
			local placedSum = 0
			for _, z in ipairs(type(s.zones) == "table" and s.zones or {}) do
				local zp, zr = type(z) == "table" and S(z.zone) or nil, type(z) == "table" and N(z.riders) or nil
				local cp = (zp and zp ~= "" and zr and zr >= 1) and canonWantedPlace(zp) or nil
				if cp then local c = math.floor(zr); byPlace[cp] = (byPlace[cp] or 0) + c; placedSum = placedSum + c end
			end
			unplaced = unplaced + math.max(0, math.floor(s.riders) - placedSum)
		end
	end
	local places, placedTotal = {}, 0
	for place, cnt in pairs(byPlace) do
		if cnt >= 1 and not isPlaceServedByOpen(place, openDests) then
			places[#places + 1] = { place = place, riders = cnt, newest = newest[place] }
			placedTotal = placedTotal + cnt
		end
	end
	table.sort(places, function(a, b)
		if a.riders ~= b.riders then return a.riders > b.riders end
		return a.place < b.place
	end)
	local total = placedTotal
	if not anyOpen then total = total + unplaced end
	if total < 2 then return nil end
	return { total = total, places = places, manned = manned }
end

---------------------------------------------------------------------------
-- (2.8) "Where to drive now": for a Warlock who is not open, the one place most riders want where Wuber hears nobody
-- summoning: "3 riders want Gadgetzan · newest 4 min ago" and under it "No driver heard there right now". Only from
-- what this Wuber already heard (ridersLooking: pinned bounties and asks, each rider once). One rider is never enough,
-- and a place with a driver heard open or busy is left out. Silent while Wuber is off its channel (it hears nobody anywhere
-- then) and while anything about a rider is on the page. It informs: nothing is sent, opened or promised.
---------------------------------------------------------------------------

local WHERE_MIN = 2 -- riders for the same place
local function whereToDrive()
	if D.Role and D.Role() ~= "driver" then return nil end
	if W.Mod("UI.Driver.State").RidersHere() or (W.ChannelNote and W.ChannelNote()) then return nil end
	local info = ridersLooking()
	for _, e in ipairs(info and info.places or {}) do -- (most riders first)
		if e.riders >= WHERE_MIN and e.newest and not isPlaceServedByOpen(e.place, info.manned) then return e end
	end
	return nil
end

-- -> the y under it, or nil when there is nothing to say (the busy-zone hint then has the place)
local function drawWhere(v, y)
	local e = whereToDrive()
	local b = v.where
	-- what the console already says of that place is not said again: unfolded, its "Wanted nearby" row has it all; folded,
	-- the bounty line just above names the place and the riders
	local short = false
	if e then
		local wide = D.Wide and D.Wide("console")
		if wide or (v.demand and v.demand:IsShown()) then
			local list = List(MAX_PLACES)
			for i = 1, wide and #list or math.min(1, #list) do
				if W.SamePlace(list[i].place, e.place) == true and list[i].riders >= e.riders then
					if wide then e = nil else short = true end
					break
				end
			end
		end
	end
	if not e then
		if b then b:Hide() end
		return nil
	end
	if not b then
		b = CreateFrame("Frame", nil, v.scroll.content)
		b:SetSize(INNER, 36)
		b.text = T.Text(b, "caption", "white", "LEFT", "medium")
		D.WrapLines(b.text, 2)
		b.text:SetWidth(INNER - 8)
		b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -2)
		b.none = T.Text(b, "caption", "muted", "LEFT", "regular")
		D.WrapLines(b.none, 2)
		b.none:SetWidth(INNER - 8)
		b.none:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
		b:EnableMouse(true)
		T.Tip(b, W.L["Where to drive now"], W.L["Two or more riders asked for this place, and your Wuber hears no driver there. It only knows what it heard in the last 30 minutes: riders may have left since."])
		v.where = b
	end
	local ago = W.Lf("newest %s", W.Ago(e.newest))
	b.text:SetText(short and ago or (W.Plural(e.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(e.place)) .. " · " .. ago))
	b.none:SetText(W.L["No driver heard there right now"])
	local h = 2 + math.max(14, math.ceil(N(T.Try(b.text, "GetStringHeight")) or 14))
		+ 2 + math.max(14, math.ceil(N(T.Try(b.none, "GetStringHeight")) or 14)) + 2
	b:SetHeight(h)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	b:Show()
	return y + h + 8
end

local function formatWantedPlaces(places, limit)
	local parts = {}
	for i = 1, math.min(#places, limit) do parts[i] = string.format("%s (%d)", W.PlaceLabel(places[i].place), places[i].riders) end
	local listText = table.concat(parts, ", ")
	if #places > limit then listText = listText .. " " .. W.Lf("and %d more", #places - limit) end
	return W.Lf("Drivers wanted: %s. Nobody is open there.", listText)
end

local function ridersLookingTipLine(info)
	info = info or ridersLooking()
	if not info then return nil end
	if #info.places > 0 then return formatWantedPlaces(info.places, LOOKING_HOVER_PLACES) end
	return W.Plural(info.total, "Drivers wanted: %d riders asked, nobody is open.", "Drivers wanted: %d riders asked, nobody is open.") -- Tip line
end
local function ridersLookingToastText(info)
	info = info or ridersLooking()
	if not info then return nil end
	if #info.places > 0 then return formatWantedPlaces(info.places, LOOKING_TOAST_PLACES) end
	return W.Plural(info.total, "%d riders are looking for a ride. Nobody is open.", "%d riders are looking for a ride. Nobody is open.") -- Toast line
end
local function driverIsSetUp()
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) == "table" and (c.wizard == true or c.welcomed == true or c.drive == true or (type(c.rank) == "table" and (N(c.rank.n) or 0) > 0)) then return true end
	if type(D.CrewCount) == "function" and (N(D.CrewCount()) or 0) > 0 then return true end
	local life = dr("Stats")
	return type(life) == "table" and (N(life.rides) or 0) > 0
end
local function seeHowToDrive()
	local UI = W.UI
	if not UI then return end
	if type(UI.Show) ~= "function" then error("UI.Show missing") end
	if type(UI.ShowDrive) ~= "function" then error("UI.ShowDrive missing") end
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) == "table" then c.frontDoor = true end
	UI.Show("drive")
	if UI.state and UI.state.splashing and type(UI.EndSplash) == "function" then UI.EndSplash() end
	UI.ShowDrive("console")
end
local function clearLookingNotNow()
	local d = W.db and W.db.drive
	if type(d) == "table" and type(d.lookingToast) == "table" then d.lookingToast.notNow = 0 end
end
local function noteLookingNotNow()
	local d = W.db and W.db.drive
	if type(d) ~= "table" then return end
	local lt = type(d.lookingToast) == "table" and d.lookingToast or {}
	local n = (N(lt.notNow) or 0) + 1
	if n >= 2 then
		local t = wishStamp()
		if t then lt.quietUntil = t + LOOKING_SILENCE end
		lt.notNow = 0
	else
		lt.notNow = n
	end
	d.lookingToast = lt
end

local function maybeRidersLookingToast()
	local info, UI = ridersLooking(), W.UI
	if not info or not (type(UI) == "table" and type(UI.Toast) == "function") then return false end
	if type(UI.MayOpen) ~= "function" then error("UI.MayOpen missing") end
	if UI.MayOpen("toast") ~= true then return false end
	local t, db = wishStamp(), W.db
	if not t or type(db) ~= "table" then return false end
	if type(db.drive) ~= "table" then
		if type(DR.InitDB) ~= "function" then error("DR.InitDB missing") end
		DR.InitDB()
	end
	local d = db.drive
	if type(d) ~= "table" then return false end
	local wt = type(d.wishToast) == "table" and d.wishToast or nil
	for _, ts in ipairs(wt and type(wt.at) == "table" and wt.at or {}) do
		if type(ts) == "number" and t - ts < WISH_QUIET_GAP and ts <= t + 60 then return false end
	end
	local lt = type(d.lookingToast) == "table" and d.lookingToast or {}
	local quietUntil, notNow = N(lt.quietUntil), N(lt.notNow) or 0
	if quietUntil then
		if t < quietUntil and quietUntil <= t + LOOKING_SILENCE + 60 then return false end
		quietUntil, notNow = nil, (notNow >= 2 and 0 or notNow)
	end
	local keptAt = {}
	for _, ts in ipairs(type(lt.at) == "table" and lt.at or {}) do
		if type(ts) == "number" and t - ts < LOOKING_DAY and ts <= t + 60 then keptAt[#keptAt + 1] = ts end
	end
	if #keptAt >= LOOKING_MAX_DAY then return false end
	for _, ts in ipairs(keptAt) do
		if t - ts < LOOKING_GAP then return false end
	end
	local setUp = driverIsSetUp()
	local firstBtn = setUp
		and { label = W.L["Open up"], tip = W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."], fn = function() clearLookingNotNow() openFromWishToast() end } -- Toast pill
		or { label = W.L["See how"], tip = W.L["Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews)."], fn = function() clearLookingNotNow() seeHowToDrive() end } -- Toast pill
	local secondBtn = { label = W.L["Not now"], tip = W.L["Hide this card."], fn = noteLookingNotNow } -- Tip
	local shown = UI.Toast(ridersLookingToastText(info), "offer", function()
		clearLookingNotNow()
		if setUp then showDriveConsole() else seeHowToDrive() end
	end, nil, { firstBtn, secondBtn })
	if not shown then return false end
	if type(shown) == "table" then
		shown.tip = setUp and W.L["Click to open your driver console."] or W.L["Click to open Wuber."] -- Tip
	end
	keptAt[#keptAt + 1] = t
	d.lookingToast = { at = keptAt, notNow = notNow, quietUntil = quietUntil }
	return true
end

local function syncRidersLooking(mayToast)
	if mayToast then maybeRidersLookingToast() end
	local UI = W.UI
	if type(UI) == "table" and type(UI.RefreshMinimap) == "function" then UI.RefreshMinimap() end
	local wm = W.Mod("UI.Window")
	if type(wm) == "table" and type(wm.syncDriveTabMark) == "function" then pcall(wm.syncDriveTabMark) end
end

local function refreshPlacesUI()
	local ps = st.screens and st.screens.places
	if ps and ps.frame and ps.frame:IsShown() and type(ps.update) == "function" then
		call(ps.update)
	end
	if D.ui and D.ui.root and D.ui.root:IsVisible() and type(D.Refresh) == "function" then
		D.Refresh()
	end
end

W.Listen("BOUNTY", function(kind)
	if kind == "demand" then
		local crewShown = maybeCrewWishToast()
		syncRidersLooking(not crewShown)
		refreshPlacesUI()
	end
end)
W.Listen("BUSYZONES", function() syncRidersLooking(true); refreshPlacesUI() end)
W.Listen("DRIVERS", function() syncRidersLooking(true); refreshPlacesUI() end)
W.Listen("DRIVE", function() if dr("IsOpen") == true then clearLookingNotNow() end; syncRidersLooking(false) end)
W.Listen("SETTINGS", function(key) if key == "ridersWaiting" or key == "drive.watchBounty" then syncRidersLooking(key == "ridersWaiting"); refreshPlacesUI() end end)
for _, ev in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do W.On(ev, function() syncRidersLooking(false) end) end

---------------------------------------------------------------------------
-- (3.0) The same screens as plain data and named actions, for the version 3 drawing. Nothing below touches a frame, and
-- today's drawing above does not use it yet. One function per view, each (arg, out) -> out, or nil when there is
-- nothing to show; arg.wide: the window's two panes. A place's id is its English name, and every button carries it.
--   Data               the page "Places right now" (arg: Mod.page = { sort, note }, made by Acts.enter)
--   SheetData          the sheet "What riders want"
--   LineData, HintData the console above the riders: the bounty line; riders looking, or where to drive now
--   PillData, CardData the console: the pill under the riders (one pane), the card in the side pane (two panes)
--   BusinessData       the "Places" row of "Your business"
--   WantedData         the minimap's dot and line, the Drive tab's mark
--   WishToastData, LookingToastData  the two notices of a closed window (Acts.tellWish, Acts.tellLooking say them)
---------------------------------------------------------------------------

-- [data]
do
	local NO_ARG = {}
	local SORTS = { "pressure", "waiting", "nodriver" }

	-- a client's own font (Russian, Korean, Chinese) has no long dash. It is chosen at load (Locale.font) and stays when
	-- the player chose English, so the language shown now (Locale.Font) is only half the question
	local function dash()
		local L = W.Locale
		return (L.font or L.Font()) and "-" or "–"
	end

	-- one button; its table is used again. None here has an `off`: where the driver stands is asked in the click (Acts.serve),
	-- because a reason written when the button was drawn would still refuse a driver who has arrived since
	local function offer(t, field, label, act, arg, tip)
		local o = t[field]
		if not o then o = {} t[field] = o end
		o.label, o.act, o.arg, o.tip = label, act, arg, tip
		return o
	end

	-- the table of the thing `id` at place i of the list: the one it had before (wherever it stood), else a new one
	local function itemAt(list, i, id)
		for j = i, #list do
			if list[j].id == id then
				list[i], list[j] = list[j], list[i]
				return list[i]
			end
		end
		local t = { id = id }
		if list[i] then list[#list + 1] = list[i] end
		list[i] = t
		return t
	end
	local function trim(list, n)
		for i = #list, n + 1, -1 do list[i] = nil end
	end

	local function serveHint(place)
		return W.Lf("Opens your price and place with %s chosen. Riders who wanted it hear you serve it.", W.PlaceLabel(place)) -- Tip
	end
	local function travelHint(place)
		return W.Lf("Travel to %s first. Wuber summons riders to where you stand.", W.PlaceLabel(place))
	end
	local function boardHint()
		return W.L["Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."] -- Tip
	end

	-- what a place of the summary says, on the page and on the card
	local function placeItem(it, e, at, sep, compact)
		it.place = e.place
		it.title = W.PlaceLabel(e.place)
		it.status = S(e.status) or "open"
		it.word, it.tone = P.statusInfo(e)
		it.mine = e.mine == true
		it.here = Here(e.place, at)
		it.full = P.subText(e, false, sep) -- (the tooltip's first line; under it comes tipText)
		it.sub = compact and P.subText(e, true, sep) or it.full
		it.tipText = boardHint()
		return it
	end

	function Mod.Data(arg, out)
		arg, out = arg or NO_ARG, out or {}
		out.title = W.L["Places right now"] -- row
		out.sub = W.L["Where riders are waiting or asking"]
		out.foot = W.L["Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours."] -- Para
		local sort = arg.sort or SORTS[1]
		out.sort = sort
		out.sorts = out.sorts or {}
		for i, id in ipairs(SORTS) do
			local ch = out.sorts[i]
			if not ch then ch = { id = id } out.sorts[i] = ch end
			ch.on = id == sort
			offer(ch, "offer", id == "waiting" and W.L["Most waiting"] or id == "nodriver" and W.L["No driver yet"] or W.L["Busy & few drivers"],
				"sort", id, W.L["Sort places by this view."]) -- Tip
		end
		local note = S(arg.note)
		out.note = note and note ~= "" and travelHint(note) or nil
		local all = P.summary()
		local list = sortPlacesForScreen(all, sort)
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		for i, e in ipairs(list) do
			local it = placeItem(itemAt(out.items, i, e.place), e, at, sep, false)
			if it.here then it.title = it.title .. " " .. W.L["(you are here)"] end
			if it.mine then
				it.offer = nil -- (2.9.5) a place I summon at already: nothing to serve, nowhere to travel
			elseif it.here then
				offer(it, "offer", W.L["Serve it"], "serve", e.place, W.Lf("Opens your price and place with %s chosen. Your price stays yours.", W.PlaceLabel(e.place)))
			else
				offer(it, "offer", W.L["Go there"], "travel", e.place, travelHint(e.place))
			end
		end
		out.count = #list
		trim(out.items, out.count)
		if out.count > 0 then
			out.empty = nil
		elseif sort == "nodriver" and #all > 0 then
			out.empty = W.L["Every active place has a driver right now."] -- Para
		else
			out.empty = W.L["No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here."] -- Para
		end
		return out
	end

	function Mod.SheetData(_, out)
		out = out or {}
		out.title = W.L["What riders want"] -- Tip
		out.sub = W.L["Places nobody summons to right now"]
		out.foot = W.L["A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold."]
		local list = List(MAX_PLACES)
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		for i, e in ipairs(list) do
			local it = itemAt(out.items, i, e.place)
			it.place = e.place
			it.title = W.PlaceLabel(e.place)
			it.sub = detail(e, sep)
			it.full = it.sub
			it.tipText = W.L["Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare."] -- Tip
			it.here = Here(e.place, at)
			offer(it, "offer", W.L["Serve it"], "serve", e.place,
				it.here and serveHint(e.place) or W.L["Go there to serve them. Wuber summons riders to where you stand."]) -- Tip
		end
		out.count = #list
		trim(out.items, out.count)
		out.empty = out.count == 0 and W.L["Nobody is asking for a place right now."] or nil
		return out
	end

	-- the bounties the line over the riders is about: Advanced and one pane only (two panes: the card says it)
	local function lineList(arg)
		if arg.wide or not W.Advanced() then return nil end
		local list = List(MAX_PLACES)
		return #list > 0 and list or nil
	end

	function Mod.LineData(arg, out)
		local list = lineList(arg or NO_ARG)
		if not list then return nil end
		out = out or {}
		local top = list[1]
		local more = #list > 1 and (" · " .. W.Lf("+%d more", #list - 1)) or ""
		out.place, out.riders = top.place, top.riders
		out.title = W.L["What riders want"] -- Tip
		offer(out, "offer", W.Plural(top.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(top.place)) .. more, "openWanted", nil,
			W.L["Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one."]) -- Tip
		return out
	end

	-- "where": a closed Warlock and a place worth naming; else "looking": riders heard asking. Never both.
	-- text, then second, then third (nil: no such line); tone is text's, the others are always quiet
	function Mod.HintData(arg, out)
		arg = arg or NO_ARG
		local e, short = whereToDrive(), false
		if e then
			-- what the page says of that place already is not said again: the bounties beside it (two panes) say all of
			-- it, the bounty line above names the place and the riders
			local line = arg.wide and List(MAX_PLACES) or lineList(arg)
			for i = 1, line and (arg.wide and #line or 1) or 0 do
				if W.SamePlace(line[i].place, e.place) == true and line[i].riders >= e.riders then
					if arg.wide then e = nil else short = true end
					break
				end
			end
		end
		if e then
			out = out or {}
			local ago = W.Lf("newest %s", W.Ago(e.newest))
			out.kind, out.tone, out.place, out.riders = "where", "white", e.place, e.riders
			out.text = short and ago or (W.Plural(e.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(e.place)) .. " · " .. ago)
			out.second, out.third = W.L["No driver heard there right now"], nil
			out.title = W.L["Where to drive now"] -- Tip
			out.tipText = W.L["Two or more riders asked for this place, and your Wuber hears no driver there. It only knows what it heard in the last 30 minutes: riders may have left since."] -- Tip
			return out
		end
		local s = Busy()
		local text, zone, quiet
		if s then text, zone, quiet = busyText(s) end
		if not text then return nil end
		out = out or {}
		out.kind, out.tone, out.place, out.riders = "looking", "muted", nil, nil
		out.text, out.second, out.third = text, zone or quiet, zone and quiet or nil
		out.title = W.L["Riders looking"] -- Tip
		out.tipText = W.L["Wuber players who asked for a driver in the last 10 minutes, each counted once. Wuber does not know where riders stand: a zone shows only when a rider asked you for a summon to a place in it."] -- Tip
		return out
	end

	function Mod.PillData(arg, out)
		if (arg or NO_ARG).wide then return nil end
		local top = P.summary()[1]
		if not top then return nil end
		out = out or {}
		local _, tone = P.statusInfo(top)
		out.place, out.tone = top.place, tone
		out.title = W.L["Places right now"] -- row
		offer(out, "offer", P.pillText(top), "openPlaces", nil, boardHint())
		return out
	end

	function Mod.CardData(arg, out)
		if not (arg or NO_ARG).wide then return nil end
		local list = P.summary()
		if #list == 0 then return nil end
		out = out or {}
		out.title = W.L["Places right now"] -- row
		out.tipText = boardHint()
		local all = W.L["See all places Wuber hears right now and in the last hour."] -- Tip
		offer(out, "all", W.L["See all"], "openPlaces", nil, all) -- row
		local at, sep = hereName(), dash()
		out.items = out.items or {}
		out.count = math.min(#list, SIDE_MAX_PLACES)
		for i = 1, out.count do
			local e = list[i]
			local it = placeItem(itemAt(out.items, i, e.place), e, at, sep, true)
			-- the button is "Serve it" where I stand, else the status word: a click on it opens the page. A place I summon
			-- at has the status word too, so `here` (the strong button) is not said of it
			if it.mine then
				it.here = false
				offer(it, "offer", it.word, "openPlaces", nil, all)
			elseif it.here then
				offer(it, "offer", W.L["Serve it"], "serve", e.place, serveHint(e.place))
			else
				offer(it, "offer", it.word, "see", e.place, travelHint(e.place))
			end
		end
		trim(out.items, out.count)
		return out
	end

	function Mod.BusinessData(_, out)
		if not P.isEligible() then return nil end
		out = out or {}
		local value, tone = D.PlacesBusinessSub(true)
		out.value, out.tone = value ~= "" and value or nil, tone
		offer(out, "offer", W.L["Places"], "openPlaces", nil, -- row
			W.L["Where riders are waiting or asking right now, how many drivers are open, and going prices."]) -- Tip
		return out
	end

	-- arg.drivers: UI.Drivers()'s answer, when the caller has it to hand
	function Mod.WantedData(arg, out)
		local info = ridersLooking((arg or NO_ARG).drivers)
		if not info then return nil end
		out = out or {}
		out.riders, out.line = info.total, ridersLookingTipLine(info)
		return out
	end

	-- a saved list of times without the ones that no longer count (or lie ahead: the clock was put back)
	function P.recent(list, t, secs)
		local kept = {}
		for _, ts in ipairs(type(list) == "table" and list or {}) do
			if type(ts) == "number" and t - ts < secs and ts <= t + 60 then kept[#kept + 1] = ts end
		end
		return kept
	end
	function P.saved(name)
		local d = W.db and W.db.drive
		local t = type(d) == "table" and d[name] or nil
		return type(t) == "table" and t or NO_ARG
	end
	function P.placeHushed(t, place)
		local by = P.saved("wishToast").byPlace
		local ts = type(by) == "table" and by[place:lower()] or nil
		return type(ts) == "number" and t - ts < WISH_HOUR and ts <= t + 60
	end

	-- a closed crew, all in the group, and 2 riders for one place. nil too while a cap holds it back
	function Mod.WishToastData(_, out)
		if dr("IsOpen") == true then return nil end
		if not DR.on or dr("Mode") ~= "sell" or dr("CrewShort") ~= false then return nil end
		if dr("IsWarlock") ~= true or dr("IsCaptain") == false or dr("Lock") or W.provider then return nil end
		if inCombat() or W.NewsHeldInside() == true then return nil end
		local t = wishStamp()
		if not t or #P.recent(P.saved("wishToast").at, t, WISH_HOUR) >= WISH_MAX_HOUR then return nil end
		local pick
		for _, e in ipairs(List(MAX_PLACES)) do
			if e.riders >= 2 and not P.placeHushed(t, e.place) then pick = e break end
		end
		if not pick then return nil end
		out = out or {}
		out.kind, out.place, out.riders = "ask", pick.place, pick.riders
		out.text = W.Plural(pick.riders, "%d rider wants %s", "%d riders want %s", W.PlaceLabel(pick.place))
		out.act, out.tipText = "openConsole", W.L["Click to open your driver console."] -- Tip
		offer(out, "first", W.L["Open my shift"], "openShift", nil, -- Toast
			W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]) -- Tip
		return out
	end

	-- 2 riders nobody open serves. nil too while a cap, a wish note just shown or two "Not now" hold it back
	function Mod.LookingToastData(_, out)
		local info, t = ridersLooking(), wishStamp()
		if not info or not t then return nil end
		if #P.recent(P.saved("wishToast").at, t, WISH_QUIET_GAP) > 0 then return nil end
		local lt = P.saved("lookingToast")
		local quiet = N(lt.quietUntil)
		if quiet and t < quiet and quiet <= t + LOOKING_SILENCE + 60 then return nil end
		if #P.recent(lt.at, t, LOOKING_DAY) >= LOOKING_MAX_DAY or #P.recent(lt.at, t, LOOKING_GAP) > 0 then return nil end
		out = out or {}
		local known = driverIsSetUp()
		out.kind, out.riders, out.known = "offer", info.total, known
		out.text = ridersLookingToastText(info)
		if known then
			out.act, out.tipText = "lookingConsole", W.L["Click to open your driver console."] -- Tip
			offer(out, "first", W.L["Open up"], "openUp", nil, -- Toast
				W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]) -- Tip
		else
			out.act, out.tipText = "seeHow", W.L["Click to open Wuber."] -- Tip
			offer(out, "first", W.L["See how"], "seeHow", nil, -- Toast
				W.L["Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews)."]) -- Tip
		end
		offer(out, "second", W.L["Not now"], "notNow", nil, W.L["Hide this card."]) -- Tip
		return out
	end
end

-- [acts]
do
	Mod.page = { sort = "pressure", note = nil } -- what the page remembers: the sort stays, the note goes with each opening
	local KNOWN_SORT = { pressure = true, waiting = true, nodriver = true }
	local Acts = {}
	Mod.Acts = Acts

	local function redraw()
		if type(D.Refresh) == "function" then D.Refresh(true) end
		return true
	end
	local function priceSheet(place) -- (it only chooses the place: the price is never filled in for the driver)
		if D.ShowSheet("sheet", { dest = place }) == true then return true end
		return false, "closed"
	end
	local function places(note)
		if D.ShowScreen("places", note and { notePlace = note } or nil) == true then return true end
		return false, "closed"
	end
	local function openShift()
		if openFromWishToast() ~= false then return true end
		return false, inCombat() and "fight" or "closed"
	end

	-- the page is opened: arg.notePlace, the place the card was clicked for
	function Acts.enter(arg)
		Mod.page.note = type(arg) == "table" and S(arg.notePlace) or nil
		return true
	end
	function Acts.sort(id)
		if not KNOWN_SORT[id] then return false, "unknown" end
		Mod.page.sort = id
		return redraw()
	end
	-- Each button's words have an act of their own, so a click does what was read, also when the driver has walked since.
	-- "Serve it", on the page, the sheet and the card: the price and place sheet where the driver stands, else it says so
	function Acts.serve(place)
		if not Here(place) then
			serve(place) -- (the words why not)
			redraw()
			return false, "elsewhere"
		end
		if Mod.page.note then
			Mod.page.note = nil
			redraw()
		end
		return priceSheet(place)
	end
	-- "Go there", on the page: only the note "Travel to %s first" (none once the driver stands there). Moves and sends nothing
	function Acts.travel(place)
		Mod.page.note = not Here(place) and place or nil
		return redraw()
	end
	-- the status word on the card: the page, with that note
	function Acts.see(place) return places(not Here(place) and place or nil) end
	function Acts.openPlaces() return places() end
	function Acts.openWanted()
		if D.ShowSheet("demand") == true then return true end
		return false, "closed"
	end

	-- the notices' buttons
	function Acts.openConsole() showDriveConsole() return true end
	function Acts.openShift() return openShift() end
	function Acts.openUp() clearLookingNotNow() return openShift() end
	function Acts.lookingConsole() clearLookingNotNow() showDriveConsole() return true end
	function Acts.seeHow() clearLookingNotNow() seeHowToDrive() return true end
	function Acts.notNow() noteLookingNotNow() return true end

	-- says a notice, and only then counts it. nil data: "nothing"; the screen is busy or the toast was held back: "held"
	local function press(name)
		return function()
			local U = W.UI
			if type(U.Act) == "function" then return U.Act(Mod, name) end
			return Acts[name]()
		end
	end
	local function button(o) return { label = o.label, tip = o.tip, fn = press(o.act) } end
	local function say(d)
		if not d then return false, "nothing" end
		local U = W.UI
		if type(W.db) ~= "table" or U.MayOpen("toast") ~= true then return false, "held" end
		local shown = U.Toast(d.text, d.kind, press(d.act), nil, d.second and { button(d.first), button(d.second) } or button(d.first))
		if not shown then return false, "held" end
		if type(shown) == "table" then shown.tip = d.tipText end
		if type(W.db.drive) ~= "table" then DR.InitDB() end
		return true
	end
	function Acts.tellWish()
		local d = Mod.WishToastData()
		local okSaid, why = say(d)
		if not okSaid then return false, why end
		local t, was, by = wishStamp(), P.saved("wishToast"), {}
		for pk, ts in pairs(type(was.byPlace) == "table" and was.byPlace or {}) do
			if type(pk) == "string" and P.placeHushed(t, pk) then by[pk] = ts end
		end
		by[d.place:lower()] = t
		local at = P.recent(was.at, t, WISH_HOUR)
		at[#at + 1] = t
		W.db.drive.wishToast = { at = at, byPlace = by }
		return true
	end
	function Acts.tellLooking()
		local okSaid, why = say(Mod.LookingToastData())
		if not okSaid then return false, why end
		local t, was = wishStamp(), P.saved("lookingToast")
		local at, notNow = P.recent(was.at, t, LOOKING_DAY), N(was.notNow) or 0
		at[#at + 1] = t
		if N(was.quietUntil) and notNow >= 2 then notNow = 0 end -- (a silence that is over)
		W.db.drive.lookingToast = { at = at, notNow = notNow }
		return true
	end
end
-- [end]

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.List = List
Mod.Range = Range
Mod.Here = Here
Mod.IsEligible = P.isEligible
Mod.PlaceList = P.summary
Mod.drawLine = drawLine
Mod.hideLine = hideLine
Mod.serve = serve
Mod.Busy = Busy
Mod.busyText = busyText
Mod.drawBusy = drawBusy
Mod.hideBusy = hideBusy
Mod.maybeCrewWishToast = maybeCrewWishToast
Mod.ridersLooking = ridersLooking
Mod.whereToDrive = whereToDrive
Mod.drawWhere = drawWhere
Mod.ridersLookingTipLine = ridersLookingTipLine
Mod.ridersLookingToastText = ridersLookingToastText
Mod.maybeRidersLookingToast = maybeRidersLookingToast
