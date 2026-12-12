-- Module: UI.Driver.Demand
-- Purpose: what riders want (bounties) on the driver's console: the "3 riders want Gadgetzan" line
--   (folded, above the riders), the "Wanted nearby" card (unfolded, on the left) and its sheet with "Serve it";
--   (2.6.0) the busy-zone hint, "5 riders looking for a ride" and under it "3 of them to Orgrimmar" (Net.BusyZones);
--   (2.6.5) one quiet toast for a closed Warlock with a full crew in group when 2+ riders want a place
--   ("2 riders want Gadgetzan  [Open my shift]", capped at once per place per hour and 3 per hour total, saved across /reload).
-- API: D.screens.demand, D.DemandCard
-- Internals: List, Range, Here, drawLine, hideLine, serve, Busy, busyText, drawBusy, hideBusy, maybeCrewWishToast
-- Uses: UI.Driver.Screens
-- Later: Net.BusyZones (W.BusyZones.Summary, run time), UI.Driver.Mini (W.UI.ShowDrive, run time)
-- Events: listens BOUNTY; fires (none)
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

-- "50s–1g" (one price when low = high), or nil when no pledge is known
local function Range(e)
	local lo, hi = N(e.low), N(e.high)
	if not lo and not hi then return nil end
	lo, hi = lo or hi, hi or lo
	if lo > hi then lo, hi = hi, lo end
	if lo == hi then return money(lo) end
	return money(lo) .. "–" .. money(hi)
end

-- how long ago the newest rider pinned it ("newest": W.Bounty.Demand's age in seconds; a time()
-- stamp, from an older caller, still reads right)
local function age(e)
	local at = N(e.newest)
	if not at then return nil end
	if at > 1e8 then return W.Ago(math.max(0, (N(call(time)) or at) - at)) end
	return W.Ago(math.max(0, at))
end

local function Here(place)
	local here = type(W.DestHere) == "function" and call(W.DestHere) or nil
	if type(here) == "table" then here = here.name end
	here = S(here)
	if not here or not place then return false end
	if type(W.SamePlace) == "function" then return call(W.SamePlace, here, place) == true end
	return here:lower() == place:lower()
end

local function detail(e)
	local bits = { W.Plural(e.riders, "%d rider", "%d riders") }
	local range = Range(e)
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
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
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
		return W.L["Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare."]
	end)
	function r.Set(self, e)
		self.e = e
		self.place:SetText(W.PlaceLabel(e.place)) -- (display only: self.e.place keeps the English name)
		self.sub:SetText(detail(e))
		local here = Here(e.place)
		self.serve:SetStyle(here and "primary" or "dark")
		self.serve:SetActive(here)
		self.coin:SetVertexColor(T.RGB(here and "glow" or "muted"))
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
	T.Lines(s.note, 2)
	s.note:SetText(W.L["A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold."])
	s.empty = T.Text(b, "sub", "muted", "LEFT", "regular")
	s.empty:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -6)
	s.empty:SetWidth(320)
	s.empty:SetText(W.L["Nobody is asking for a place right now."])
	s.update = function()
		local list = List(MAX_PLACES)
		local y = 2
		for i, e in ipairs(list) do
			local r = s.rows[i]
			if not r then
				r = placeRow(b, 320)
				r.onServe = function() end
				s.rows[i] = r
			end
			r:Set(e)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
			r:Show()
			y = y + 64
		end
		for i = #list + 1, #s.rows do s.rows[i]:Hide() end
		setShown(s.empty, #list == 0)
		if #list == 0 then y = y + 30 end
		s.note:ClearAllPoints()
		s.note:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 4))
		sh:SetSheetHeight(66 + y + 40)
	end
	s.enter = function()
		sh:SetTitle(W.L["What riders want"], W.L["Places nobody summons to right now"])
	end
	return s
end

---------------------------------------------------------------------------
-- The unfolded console's "Wanted nearby" card (top five places): on the left pane since round 13 (I9)
---------------------------------------------------------------------------

-- D.DemandCard(parent, w) -> card; card:Update() -> its height (0 and hidden when nothing)
function D.DemandCard(parent, w)
	w = w or INNER
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(w, 40)
	card.head = T.Text(card, "body", "white", "LEFT", "bold")
	card.head:SetPoint("TOPLEFT", card, "TOPLEFT", 4, 0)
	card.head:SetText(W.L["Wanted nearby"])
	card.sub = T.Text(card, "caption", "muted", "RIGHT", "regular")
	card.sub:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -2)
	card.sub:SetWidth(w - 130)
	card.sub:SetText(W.L["a wish, not a payment"])
	-- (w4) a heading wider than its half of the line: the wish takes what is left (else w - 130)
	if T.poppins ~= false and card.head.wuberBase then
		local hw = math.ceil(T.MeasureText(card.head.wuberText or "", card.head.wuberBase, card.head.wuberWeight) * 1.06) + 1
		card.sub:SetWidth(math.max(60, math.min(w - 130, w - 8 - hw - 6)))
	end
	card:EnableMouse(true)
	T.Tip(card, W.L["Wanted nearby"], W.L["Riders pinned bounties for these places: nobody summons there right now. They still pay your fare; Wuber never moves gold."])
	card.rows = {}
	function card.Update(self)
		local list = List(MAX_PLACES)
		local y = 22
		for i, e in ipairs(list) do
			local r = self.rows[i]
			if not r then
				r = placeRow(self, w)
				self.rows[i] = r
			end
			r:Set(e)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
			r:Show()
			y = y + 60
		end
		for i = #list + 1, #self.rows do self.rows[i]:Hide() end
		setShown(self, #list > 0)
		if #list == 0 then return 0 end
		self:SetHeight(y)
		return y
	end
	card:Hide()
	return card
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
end

---------------------------------------------------------------------------
-- (2.6.5) Closed-crew wish note: for a Warlock online with a full crew in group (265-D14), not open, not in
-- combat or an instance, when BOUNTY "demand" fires and a place has 2+ riders: "2 riders want Gadgetzan  [Open my shift]"
---------------------------------------------------------------------------

local WISH_HOUR = 3600
local WISH_MAX_HOUR = 3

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
	if type(W.InInstance) ~= "function" then error("W.InInstance missing") end
	if W.InInstance() == true then return false end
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

W.Listen("BOUNTY", function(kind)
	if kind == "demand" then maybeCrewWishToast() end
end)

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.List = List
Mod.Range = Range
Mod.Here = Here
Mod.drawLine = drawLine
Mod.hideLine = hideLine
Mod.serve = serve
Mod.Busy = Busy
Mod.busyText = busyText
Mod.drawBusy = drawBusy
Mod.hideBusy = hideBusy
Mod.maybeCrewWishToast = maybeCrewWishToast
