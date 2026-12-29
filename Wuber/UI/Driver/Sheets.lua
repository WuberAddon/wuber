-- Module: UI.Driver.Sheets
-- Purpose: Price and place sheet (with what open drivers ask now, 2.6.0), raid "pick summoners", the row menu, the
--   retire card, the end-of-shift card (its fair split and "Post to party").
-- API: D.screens.sheet, D.screens.raidpick, D.screens.menu, D.screens.retire, D.screens.shift,
--   D.screens.helpershift, D.SplitText, D.PaintSplit, D.MarketText
-- Internals: (none)
-- Uses: UI.Driver.Screens, UI.Driver.Wizard
-- Later: (none)
-- Events: listens SETTINGS, Listen DRIVE_EARNINGS_RESET; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/driver/sheets_test.lua
-- From: UI_Drive.lua 2111-2668 (Wuber 2.2.1); the shift card: UI.Driver.Earnings (2.2.3)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Sheets", { "UI.Driver.Screens", "UI.Driver.Wizard" })

local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local Char, INNER, Pool, call = ScreensMod.Char, ScreensMod.INNER, ScreensMod.Pool, ScreensMod.call
local dr, inCombat, money, nameOf = ScreensMod.dr, ScreensMod.inCombat, ScreensMod.money, ScreensMod.nameOf
local para, safeScript, setShown = ScreensMod.para, ScreensMod.safeScript, ScreensMod.setShown
local short, st, toast = ScreensMod.short, ScreensMod.st, ScreensMod.toast
-- (2.7.1) a rider's name for a sheet's title, as drawn (W.ShowName: "Streaming: hide names"); the word when there is no name
local function riderTitle(c, word)
	local n = type(c) == "table" and W.Str(c.name) or nil
	return n and W.ShowName(n, "rider", "as") or word
end
local indexOf, isWarlock, saveOrder = WizardMod.indexOf, WizardMod.isWarlock, WizardMod.saveOrder
local T = W.Theme
local noGlow = T.NoGlow -- (design round 1) the shared no-op glow, Theme.Widgets

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

local function adv() return type(W.Advanced) ~= "function" or W.Advanced() == true end

---------------------------------------------------------------------------
-- The price and place sheet
---------------------------------------------------------------------------

local function placeName(p)
	if type(p) == "table" then return S(p.name) end
	return S(p)
end

-- (2.6.0, 2.9.2) The price hint under "My price": what open drivers in `dest` ask now (W.DriverList.PriceRange(dest)),
-- falling back clearly to "Across all places" when alone there (or global when dest is nil). Words only: nothing is
-- sent and the driver's price is never pre-filled or changed.
function D.MarketText(dest)
	local DL = W.DriverList
	if type(DL) ~= "table" or type(DL.PriceRange) ~= "function" then return nil end
	local place = S(dest)
	if place and place ~= "" and place ~= "Unknown" then
		local label = W.PlaceLabel(place)
		local lo, mid, hi, n = DL.PriceRange(place)
		if lo then
			if n == 1 then return W.Lf("One open driver in %s asks %s now", label, money(lo)) end
			return W.Lf("Open drivers in %s now (%d): lowest %s, middle %s, highest %s", label, n, money(lo), money(mid), money(hi))
		end
		local glo, gmid, ghi, gn = DL.PriceRange()
		if not glo then return nil end
		if gn == 1 then return W.Lf("No other open drivers in %s. Across all places: one asks %s", label, money(glo)) end
		return W.Lf("No other open drivers in %s. Across all places: lowest %s, middle %s, highest %s", label, money(glo), money(gmid), money(ghi))
	end
	local lo, mid, hi, n = DL.PriceRange()
	if not lo then return nil end
	if n == 1 then return W.Lf("One open driver asks %s now", money(lo)) end
	return W.Lf("Open drivers now: lowest %s, middle %s, highest %s", money(lo), money(mid), money(hi))
end

D.screens.sheet = function(parent)
	local sh = T.Sheet(parent, 412, W.L["Price and place"])
	local s = { frame = sh }
	st.screens.sheet = s
	local b = sh.body
	local y = 4
	-- (w4; text fit, rows that flow) a row's label and the box beside it: a label that would run under the box (another
	-- language) stops short of it and takes two lines. The box is a width or the frame itself, read now (a segmented
	-- control is as wide as its words); the label is measured as the game draws it (T.FlowNeed)
	local function besideBox(l, box)
		local bw = type(box) == "table" and N(box:GetWidth()) or N(box) or 0
		local free = (N(b:GetWidth()) or 360) - 40 - bw - 6
		local need = type(T.FlowNeed) == "function" and T.FlowNeed(l)
			or T.MeasureText(l:GetText() or "", "caption", "medium") * 1.05 -- (Theme/Flow.lua not loaded after a /reload)
		if need > free then
			l:SetWidth(free)
			D.WrapLines(l, 2)
		end
	end
	local function rowLabel(text, yy, besideW)
		local l = T.Text(b, "caption", "muted", "LEFT", "medium")
		l:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -yy)
		l:SetWidth(200)
		l:SetText(text)
		if besideW then besideBox(l, besideW) end
		return l
	end
	rowLabel(W.L["My price"], y + 9)
	s.price = T.Field(b, 140, 32, { justify = "RIGHT", max = 16, onChange = function() s.check() end,
		onEnter = function() s.commit(true) end })
	s.price:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -y)
	T.Tip(s.price.edit, W.L["My price"], W.L["What one summon costs. Type 50s, 1g or 1g 50s, then Enter or Save. Wuber's lowest fare is 50s."])
	s.priceNote = T.Text(b, "caption", "muted", "RIGHT", "regular")
	s.priceNote:SetPoint("TOPRIGHT", b, "TOPRIGHT", -22, -(y + 36))
	s.priceNote:SetWidth(300)
	-- (2.6.0) what open drivers ask now (D.MarketText): its room is only taken while it has words (s.layout moves the rows
	-- under it down by its height), so with nobody heard the sheet is as tall as before; the widest sums and the longer
	-- languages wrap to a second line, never cut
	s.market = T.Text(b, "caption", "muted", "RIGHT", "regular")
	s.market:SetPoint("TOPRIGHT", b, "TOPRIGHT", -22, -(y + 54))
	s.market:SetWidth(328)
	T.Try(s.market, "SetWordWrap", true)
	T.Try(s.market, "SetMaxLines", 4)
	function s.currentDest()
		if s.mode == "choose" then
			local txt = S(s.search and s.search:Text()) or S(s.dest)
			if txt and txt ~= "" and txt ~= "Unknown" then return W.PlaceTyped(txt) end
		end
		local here = type(W.DestHere) == "function" and call(W.DestHere) or nil
		local p = placeName(here)
		if p == "Unknown" then return nil end
		return p
	end
	function s.refreshMarket()
		s.market:SetText(D.MarketText(s.currentDest()) or "")
	end
	y = y + 56
	s.yTo = y
	s.toLabel = rowLabel(W.L["Summon to"], y + 7)
	s.where = T.Segmented(b, {
		{ value = "here", label = W.L["Where I stand"], tip = W.L["Riders are summoned to the place you're standing in (it follows you)."] },
		{ value = "choose", label = W.L["Choose"], tip = W.L["Pick a place by name: only listed while you stand there."] },
	}, "here", function(v)
		s.mode = v
		s.refreshMarket()
		s.layout()
	end, 220, 28, { byLabel = true }) -- (#262) each segment as wide as its words, the spare shared: "Where I stand" is the longer one
	D.CalmSegmented(s.where)
	s.where:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -y)
	besideBox(s.toLabel, s.where)
	y = y + 38
	s.yChoose = y
	s.search = T.Field(b, 320, 32, { placeholder = W.L["Search places (Undercity, Ratchet...)"], max = 40,
		onChange = function(text)
			s.results(text)
			local prev = s.market:GetText() or ""
			s.refreshMarket()
			if (s.market:GetText() or "") ~= prev then s.layout() end
		end,
		onEnter = function() s.commit(true) end }) -- (#304) Enter saves, like in the price box
	T.Tip(s.search.edit, W.L["Choose a place"], W.L["Type part of a place's name and tap it below."])
	-- an empty place box means "where I stand" (ING-04): say so under it
	s.emptyNote = T.Text(b, "caption", "muted", "LEFT", "regular")
	D.WrapLines(s.emptyNote, 2)
	s.emptyNote:SetWidth(320)
	s.emptyNote:SetText(W.L["Leave it empty to use where you stand."])
	s.capH = 18
	s.hits = {}
	for i = 1, 3 do
		local h = T.Pill(b, "", "dark", 100, 26)
		h.fill:SetColor("raised")
		h:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
		safeScript(h, "OnClick", function(self)
			s.dest = self.place
			s.search:SetText(W.PlaceBox(self.place))
			pcall(s.search.edit.ClearFocus, s.search.edit)
			for _, x in ipairs(s.hits) do x:Hide() end
			s.hitRows = 0
			s.refreshMarket()
			s.layout()
			s.check()
		end)
		T.Tip(h, function(self) return W.PlaceLabel(self.place) end, W.L["Summon riders to this place."])
		h:Hide()
		s.hits[i] = h
	end
	s.alsoLabel = rowLabel(W.L["Also called"], 0, 190)
	s.also = T.Field(b, 190, 30, { placeholder = W.L["uc, under city"], max = 60, onEnter = function() s.commit(true) end }) -- (#304)
	T.Tip(s.also.edit, W.L["Also called"], W.L["Other words riders use for this place, separated by commas (uc, under city). Wuber spots them in chat."])
	s.nameLabel = rowLabel(W.L["Name riders see"], 0, 190)
	s.service = T.Field(b, 190, 32, { max = 32, onChange = function() s.check() end, onEnter = function() s.commit(true) end,
		placeholder = W.myName or W.L["Your name"] })
	T.Tip(s.service.edit, W.L["Name riders see"], W.L["On your card, your map pin and in your whispers. Leave it empty to use your character's name."])
	s.why = T.Text(b, "caption", "red", "RIGHT", "regular")
	s.why:SetWidth(320)
	s.save = T.Pill(b, W.L["Save"], "primary", 320, 46)
	safeScript(s.save, "OnClick", function() s.commit() end)
	T.Tip(s.save, W.L["Save"], W.L["Riders see the new price and place at once; your crew gets them too."])
	function s.results(text)
		local list = (text and text ~= "" and type(W.SearchPlaces) == "function") and call(W.SearchPlaces, text, 3) or {}
		local x, row = 20, 0
		for i, h in ipairs(s.hits) do
			local name = list and placeName(list[i])
			local shown = name and W.PlaceLabel(name) -- (w4) the client's own name of a city or zone; h.place stays the English identity
			local wd = name and math.min(320, math.floor(T.MeasureText(shown, h.label.wuberBase or "caption", h.label.wuberWeight) + 36))
			-- a name that does not fit the rest of the row wraps onto the next row (the sheet grows by it), never skipped
			if name and x > 20 and x + wd > 340 then x = 20 row = row + 1 end
			if name then
				h.place = name
				-- width first, so the label fits that room at its normal size; pills past the card's edge are not placed
				h:SetWidth(wd)
				h:SetLabel(shown)
				h.label.wuberRoom = wd - 26 -- (the label sits 13 in from each edge)
				h:ClearAllPoints()
				h:SetPoint("TOPLEFT", b, "TOPLEFT", x, -(s.yChoose + (s.mk or 0) + 38 + (s.capH or 0) + row * 32))
				x = x + wd + 6
				h:Show()
			else
				h:Hide()
			end
		end
		if (s.hitRows or 0) ~= row then
			s.hitRows = row
			s.layout()
		end
	end
	function s.check()
		local copper = W.ParseMoney(s.price:Text())
		local floor = W.MIN_PRICE or 5000
		local okPrice = true
		if not copper then
			s.priceNote:SetText(W.L["Type it like 50s, 1g or 1g 50s"])
			s.priceNote:SetTextColor(T.RGB("red"))
			okPrice = false
		elseif copper < floor then
			s.priceNote:SetText(W.Lf("Wuber's lowest fare is %s: it'll be %s", money(floor), money(floor)))
			s.priceNote:SetTextColor(T.RGB("muted"))
		else
			s.priceNote:SetText(W.Lf("Wuber's lowest fare is %s", money(floor)))
			s.priceNote:SetTextColor(T.RGB("muted"))
		end
		local name = s.service:Text()
		local why = (adv() and name ~= "" and type(W.SpamReason) == "function") and call(W.SpamReason, name) or nil
		if why then
			s.why:SetText(W.Lf("That name looks like spam to the filter (%s). Try another.", tostring(why)))
			s.why:Show()
		else
			s.why:Hide()
		end
		s.save:SetActive(okPrice and not why)
		return okPrice and not why
	end
	-- 2+ stations: each Warlock summons where they stand; no place to choose
	s.multi = T.Text(b, "sub", "white", "LEFT", "medium")
	s.multi:SetWidth(320)
	s.multi:SetText(W.L["Each Warlock summons to where they stand"])
	s.multiSub = T.Text(b, "caption", "muted", "LEFT", "regular")
	s.multiSub:SetWidth(320)
	function s.layout()
		-- (2.6.0) the price hint's room: none while it is empty, else its lines (one 18, two about 34)
		local mk = 0
		if (s.market:GetText() or "") ~= "" then
			mk = math.max(18, math.ceil(N(call(s.market.GetStringHeight, s.market), 14)) + 4)
		end
		s.mk = mk
		setShown(s.market, mk > 0)
		s.toLabel:ClearAllPoints()
		s.toLabel:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(s.yTo + 7 + mk))
		s.where:ClearAllPoints()
		s.where:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -(s.yTo + mk))
		local yy = s.yChoose + mk
		local list = D.Stations and D.Stations() or {}
		local multi = #list >= 2
		s.isMulti = multi
		setShown(s.toLabel, not multi)
		setShown(s.where, not multi)
		setShown(s.multi, multi)
		setShown(s.multiSub, multi)
		if multi then
			local names = {}
			for _, st in ipairs(list) do names[#names + 1] = W.PlaceLabel(S(st.place)) end
			s.multi:ClearAllPoints()
			s.multi:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(yy - 34))
			s.multiSub:ClearAllPoints()
			s.multiSub:SetPoint("TOPLEFT", s.multi, "BOTTOMLEFT", 0, -4)
			s.multiSub:SetText(W.Lf("Right now: %s", table.concat(names, " · ")))
			yy = yy + 8
		end
		local isAdv = adv()
		local choose = s.mode == "choose" and not multi
		local showAlso = choose and isAdv
		setShown(s.search, choose)
		setShown(s.emptyNote, choose)
		setShown(s.alsoLabel, showAlso)
		setShown(s.also, showAlso)
		if choose then
			s.search:ClearAllPoints()
			s.search:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -yy)
			s.emptyNote:ClearAllPoints()
			s.emptyNote:SetPoint("TOPLEFT", b, "TOPLEFT", 22, -(yy + 36))
			s.capH = math.max(18, math.ceil(N(call(s.emptyNote.GetStringHeight, s.emptyNote), 14)) + 6)
			yy = yy + 70 + s.capH + (s.hitRows or 0) * 32
			if showAlso then
				s.alsoLabel:ClearAllPoints()
				s.alsoLabel:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(yy + 8 - (s.alsoLabel.wuberWrapped and 7 or 0)))
				s.also:ClearAllPoints()
				s.also:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -yy)
				yy = yy + 40
			end
		else
			for _, h in ipairs(s.hits) do h:Hide() end
			s.hereText = s.hereText or T.Text(b, "sub", "white", "LEFT", "medium")
			yy = yy + 2
		end
		if s.hereText then
			setShown(s.hereText, not choose and not multi)
			s.hereText:ClearAllPoints()
			s.hereText:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -yy)
			s.hereText:SetWidth(320)
			local here = type(W.DestHere) == "function" and call(W.DestHere) or nil
			s.hereText:SetText(W.Lf("Right now: %s", W.PlaceLabel(placeName(here)) or W.L["where you are"]))
			if not choose and not multi then yy = yy + 30 end
		end
		setShown(s.nameLabel, isAdv)
		setShown(s.service, isAdv)
		if isAdv then
			s.nameLabel:ClearAllPoints()
			s.nameLabel:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(yy + 9 - (s.nameLabel.wuberWrapped and 7 or 0)))
			s.service:ClearAllPoints()
			s.service:SetPoint("TOPRIGHT", b, "TOPRIGHT", -20, -yy)
			yy = yy + 38
			s.why:ClearAllPoints()
			s.why:SetPoint("TOPRIGHT", b, "TOPRIGHT", -22, -yy)
			yy = yy + 18
		else
			s.why:Hide()
		end
		s.save:ClearAllPoints()
		s.save:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -yy)
		sh:SetSheetHeight(62 + yy + 46 + 20)
	end
	function s.commit(byKey)
		if not s.check() then return end
		local c = Char()
		if not c then return end
		local copper = W.ParseMoney(s.price:Text()) or W.MIN_PRICE or 5000
		local floor = W.MIN_PRICE or 5000
		if copper < floor then
			copper = floor
			toast(W.Lf("Wuber's lowest fare is %s: your price is %s", money(floor), money(floor)), "info")
		end
		if type(DR.SetPrice) == "function" then dr("SetPrice", math.floor(copper + 0.5)) else c.price = math.floor(copper + 0.5) end
		-- with 2+ stations the place is where each Warlock stands: it isn't changed here
		if not s.isMulti then
			local dest = s.mode == "choose" and W.Clean(s.search:Text(), 40) or ""
			if type(DR.SetDest) == "function" then dr("SetDest", dest) else c.dest = dest end
			c.destWords = s.mode == "choose" and W.Clean(s.also:Text(), 60) or ""
		end
		local ok, why = true, nil
		if type(DR.SetService) == "function" then ok, why = dr("SetService", s.service:Text()) else c.service = s.service:Text() end
		if ok == false then
			s.why:SetText(W.Lf("Name not saved: %s", S(why) or W.L["refused"]))
			s.why:Show()
			return
		end
		W.Fire("SETTINGS", "price")
		if type(W.SendBeacon) == "function" then call(W.SendBeacon) end
		call(DR.Changed)
		if byKey then W.Sound("click") end -- Enter in a field: no control was pressed (Save clicks by itself)
		sh:Close()
		D.Refresh(true)
	end
	s.enter = function(arg)
		local c = Char() or {}
		s.price:SetText(money((K.Price and K.Price()) or N(c.price) or 5000))
		s.dest = S(c.dest) ~= "" and S(c.dest) or nil
		-- (2.3) "Serve it" from what riders want: that place chosen
		local want = type(arg) == "table" and S(arg.dest) or nil
		if want and want ~= "" then s.dest = W.Clean(want, 40) end
		s.mode = s.dest and "choose" or "here"
		s.where:SetValue(s.mode)
		s.search:SetText(W.PlaceBox(s.dest or ""))
		s.also:SetText((want and want ~= "" and not W.SamePlace(want, S(c.dest) or "")) and "" or (S(c.destWords) or ""))
		s.service:SetText(S(c.service) or "")
		s.refreshMarket()
		for _, h in ipairs(s.hits) do h:Hide() end
		s.hitRows = 0
		s.layout()
		s.check()
	end
	return s
end

---------------------------------------------------------------------------
-- (Group Finder, B1) "List me in the Group Finder": the steps and a short note in big letters for the driver to TYPE by hand
-- (the game's Note box refuses paste and addon SetText, so there is no copy box). Wuber never creates the listing: he does it in
-- Blizzard's own window. Words: W.GroupFinder.DRAFT_WORDS (drafts).
---------------------------------------------------------------------------

D.screens.gflist = function(parent)
	local WD = W.GroupFinder.DRAFT_WORDS
	local sh = T.Sheet(parent, 300, WD.listButton)
	local s = { frame = sh }
	local b = sh.body
	s.steps = T.Para(b, "caption", "muted", 320)
	s.steps:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -8)
	-- the note to type: big letters, never edited here (a label, not a box)
	s.note = T.Para(b, "title", "white", 320, "bold")
	-- a label takes no mouse, so the steps' tip sits on a frame laid over it
	local hit = CreateFrame("Frame", nil, b)
	hit:SetAllPoints(s.note)
	hit:EnableMouse(true)
	T.Tip(hit, WD.listButton, WD.steps)
	s.enter = function()
		local dest = K.Dest and K.Dest() or WD.here
		s.text = string.format(WD.note, dest)
		local h = s.steps:SetPara(WD.steps)
		s.note:ClearAllPoints()
		s.note:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(8 + h + 12))
		local nh = s.note:SetPara(s.text)
		sh:SetSheetHeight(56 + 8 + h + 12 + nh + 24)
	end
	return s
end

---------------------------------------------------------------------------
-- Raid summons: "Pick summoners": the raid's Warlocks, tick who summons
---------------------------------------------------------------------------

-- the raid's Warlocks (DR.RaidWarlocks(): key, name, shards, app), me first when I'm one
local function raidWarlocks()
	local out, seen = {}, {}
	local list = dr("RaidWarlocks")
	if isWarlock() and W.myKey then
		out[1] = { key = W.myKey, name = W.Me and W.Me() or "Me", me = true, app = true, shards = dr("Shards"), class = "WARLOCK" }
		seen[W.myKey] = true
	end
	if type(list) == "table" then
		for _, x in ipairs(list) do
			local k = type(x) == "table" and S(x.key) or (S(x.name) and W.Key(x.name))
			if k and not seen[k] then
				seen[k] = true
				out[#out + 1] = { key = k, name = S(x.name) or nameOf(k), app = x.app ~= false, shards = x.shards,
					offer = S(x.offer), picked = x.picked == true, class = S(x.class) or "WARLOCK" }
			end
		end
	end
	return out
end

local function pickRow(parent, onTick)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(320, 48)
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
	r.disc = T.Circle(r, 30, "panel", "ARTWORK")
	r.disc:SetPoint("LEFT", r, "LEFT", 9, 0)
	r.num = T.Text(r, "body", "white", "CENTER", "bold")
	r.num:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.icon = T.Icon(r, "summon", 15, "muted", "OVERLAY")
	r.icon:SetPoint("CENTER", r.disc, "CENTER")
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -8)
	r.name:SetPoint("RIGHT", r, "RIGHT", -128, 0)
	r.name.wuberRoom = 320 - 48 - 128
	T.FitOrWrap(r.name)
	r.app = T.Chip(r, "Wuber", "glow")
	r.app:SetPoint("TOPRIGHT", r, "TOPRIGHT", -62, -6)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -27)
	r.sub:SetPoint("RIGHT", r, "RIGHT", -62, 0)
	r.toggle = T.Toggle(r, false, function(on) onTick(r, on) end)
	r.toggle:SetPoint("RIGHT", r, "RIGHT", -10, 0)
	T.Tip(r.toggle, W.L["Summons for the raid"], function()
		if r.p and r.p.me then return W.L["On: you summon raiders too."] end
		if r.p and not r.p.app then return W.L["On: this Warlock has no Wuber, so your big button asks them in raid chat to summon each raider."] end
		return W.L["On: this Warlock gets a card to say yes; then their big button summons the next raider."]
	end)
	r:EnableMouse(true)
	T.Tip(r, function() local n = r.p and S(r.p.name) return n and W.ShowName(n, "driver", "as") or W.L["Warlock"] end, function() return r.tipText end)
	return r
end

D.screens.raidpick = function(parent)
	local sh = T.Sheet(parent, 420, W.L["Pick summoners"])
	local s = { frame = sh }
	st.screens.raidpick = s
	local b = sh.body
	s.scroll = T.Scroll(b)
	s.scroll:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	s.scroll:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 64)
	local c = s.scroll.content
	s.none = para(c, "sub", "muted", 300, 3)
	s.none:SetPoint("TOPLEFT", c, "TOPLEFT", 22, -6)
	-- (AUD-226) a full crew and one more Warlock ticked: said, with the real limit
	local function crewFull()
		local max = tonumber(DR.CREW_MAX) or 8
		local c = dr("char")
		if type(c) ~= "table" or type(c.crew) ~= "table" or #c.crew >= max then toast(W.Lf("Crew is full (%d players)", tonumber(W.Drive.CREW_MAX) or 8), "warn") end
	end
	local function onTick(r, on)
		local p = r.p
		if not p then return end
		local order = {}
		for _, k in ipairs(type(dr("Summoners")) == "table" and dr("Summoners") or {}) do order[#order + 1] = k end
		local at = indexOf(order, p.key)
		if on then
			if p.me then
				if not at then order[#order + 1] = p.key end
				saveOrder(order)
			elseif p.app then
				local inCrew = dr("CrewEntry", p.key) -- (already crew: no card, he summons at once)
				local okOffer = dr("OfferCrew", p.name, "raid")
				if not inCrew or okOffer == false then toast(okOffer == false and W.Lf("Couldn't ask %s", ScreensMod.crewName(p.name)) or W.Lf("Asked %s to summon", ScreensMod.crewName(p.name)), okOffer == false and "warn" or "info") end
			elseif type(DR.AddPlainSummoner) == "function" then
				-- nil: the crew is full, he is not added, so no "summons" toast (the switch flips back off)
				if dr("AddPlainSummoner", p.name) then
					toast(W.Lf("%s summons (no Wuber: your button calls them in raid chat)", ScreensMod.crewName(p.name)), "info")
				else
					crewFull()
				end
			else
				if dr("AddPlainHelper", p.name, "L") then
					toast(W.Lf("%s summons (no Wuber: your button calls them in raid chat)", ScreensMod.crewName(p.name)), "info")
				else
					crewFull()
				end
			end
		else
			if at then table.remove(order, at) saveOrder(order) end
			if not p.me then dr("RemoveCrew", p.name) end
		end
		D.Refresh(true)
		s.update()
	end
	s.rows = Pool(c, function(p) return pickRow(p, onTick) end)
	s.done = T.Pill(b, W.L["Done"], "primary", 320, 44)
	s.done:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 20, 14)
	safeScript(s.done, "OnClick", function() sh:Close() end)
	T.Tip(s.done, W.L["Done"], W.L["Back to the raid console. Ticked Warlocks who said yes summon in this order."])
	s.update = function()
		local list = raidWarlocks()
		local order = dr("Summoners")
		order = type(order) == "table" and order or {}
		local pos = {}
		for i, k in ipairs(order) do pos[k] = i end
		local y = 4
		for i, p in ipairs(list) do
			local r = s.rows.get(i)
			r.p = p
			local n = pos[p.key]
			local o = type(DR.offers) == "table" and DR.offers[p.key] or nil
			local waiting = not n and ((type(o) == "table" and o.state == "waiting") or p.offer == "waiting")
			local said = not n and ((type(o) == "table" and o.state) or p.offer)
			r.name:SetText(p.me and W.Lf("You (%s)", ScreensMod.crewName(p.name)) or ScreensMod.crewName(p.name))
			r.name:SetTextColor(T.RGB(D.ClassColour and D.ClassColour(p.class) or "glow"))
			local wrapped = r.name.wuberWrapped == true
			local subY = wrapped and (8 + 2 * T.DrawnSize("body") + T.Spacing("body") + 3) or 27
			local rowH = wrapped and math.max(48, subY + T.DrawnSize("caption") + 8) or 48
			r:SetHeight(rowH)
			r.sub:ClearAllPoints()
			r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 48, -subY)
			r.sub:SetPoint("RIGHT", r, "RIGHT", -62, 0)
			r.app:SetChip(p.app and "Wuber" or W.L["no Wuber"], p.app and "glow" or "off")
			local bits = {}
			if n then bits[#bits + 1] = n == 1 and W.L["summons first"] or (n == 2 and W.L["summons second"]) or (n == 3 and W.L["summons third"]) or W.Lf("summons %s", W.UI.Ordinal(n)) end
			if waiting then bits[#bits + 1] = W.L["waiting for a yes"] elseif said == "no" then bits[#bits + 1] = W.L["said no"] end
			local sh2 = N(p.shards)
			bits[#bits + 1] = sh2 and W.Plural(sh2, "%d shard", "%d shards") or W.L["shards unknown"]
			r.sub:SetText(table.concat(bits, " · "))
			r.sub:SetTextColor(T.RGB((sh2 and sh2 == 0) and "red" or (n and "glow" or "muted")))
			r.num:SetText(n and tostring(n) or "")
			setShown(r.icon, not n)
			r.toggle:SetOn(n ~= nil or waiting == true)
			r.tipText = p.app and W.L["Has Wuber: gets the big button and the portal call."] or W.L["No Wuber: you call them in raid chat when it's their turn."]
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -y)
			r:Show()
			y = y + rowH + 6
		end
		s.rows.hideFrom(#list)
		if #list == 0 then
			s.none:SetText(W.L["No Warlocks in your raid yet. Invite them, then tick who summons here."])
			s.none:Show()
			y = y + 50
		else
			s.none:Hide()
		end
		-- the sheet grows first, so the scroll range is worked out against the new window height
		sh:SetSheetHeight(math.min(470, 66 + math.max(y, 60) + 72))
		s.scroll:SetContentHeight(y + 4)
	end
	s.enter = function()
		sh:SetTitle(W.L["Pick summoners"], W.L["Warlocks in your raid · tick who summons"])
		s.scroll:ScrollTo(0, true)
	end
	return s
end

---------------------------------------------------------------------------
-- The row menu (hold a name, or its "..."): big labelled rows
---------------------------------------------------------------------------

local MENU_FOOT = 18 -- the row menu's space under its last option

D.screens.menu = function(parent)
	local sh = T.Sheet(parent, 380, W.L["Rider"])
	local s = { frame = sh }
	st.menu = s
	local b = sh.body
	s.items = {}
	-- (hunt F014) the options scroll inside the sheet when they are taller than the room under the header (the Sell /
	-- Raid summons switch lives there): the sheet never grows over it
	s.scroll = T.Scroll(b)
	s.scroll:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	s.scroll:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, MENU_FOOT)
	s.list = s.scroll.content
	local function item(id, text, sub, glyph, colour)
		local r = T.ListButton(s.list, 320, 46, text, sub, glyph, colour)
		r.id = id
		safeScript(r, "OnClick", function(self) s.pick(self.id) end)
		T.Tip(r, function() return (r.label and r.label:GetText()) or text end, function() return (r.sub and r.sub:GetText()) or sub end)
		s.items[id] = r
		return r
	end
	item("invite", W.L["Invite"], W.L["Invite them to your group now"], "ride", "glow")
	item("next", W.L["Summon next"], W.L["Their summon comes before the others"], "summon", "glow")
	item("paid", W.L["Mark as paid"], W.L["They paid some other way (Ctrl-click)"], "coin", "glow")
	item("helper", W.L["Not a rider (a clicker)"], W.L["They came to click the portal: never billed"], "star", "glow")
	item("oops", W.L["Oops, wrong invite"], W.L["Says sorry and removes them"], "close", "glow")
	item("falselead", W.L["Oops, false lead"], W.L["Not a ride request: their same words stay hidden until you reload"], "close", "glow")
	item("drop", W.L["Take off the list"], W.L["Nothing is said (right-click)"], "close", "muted")
	item("block", W.L["Block..."], W.L["Never serve them again (shift-right-click)"], "lock", "red")
	-- raid summons: no money, no blocks
	item("top", W.L["Move to top"], W.L["Summoned next, before the others (click)"], "summon", "glow")
	item("rdrop", W.L["Take off the list"], W.L["Nothing is said (right-click)"], "close", "muted")
	-- the block step: a reason, then Block
	s.reason = T.Field(b, 320, 34, { max = 60, placeholder = W.L["Why (they're told if you chose Block and tell them)"],
		-- (job 2767) Enter confirms like the Block button
		onEnter = function()
			local click = s.doBlock and s.doBlock:GetScript("OnClick")
			if click and s.doBlock:IsShown() then pcall(click, s.doBlock) end
		end })
	s.reason:Hide()
	T.Tip(s.reason.edit, W.L["Reason"], W.L["A few words on why. Shared with your crew; told to them if that setting is on."])
	s.doBlock = T.Pill(b, W.L["Block"], "danger", 320, 42)
	s.doBlock:Hide()
	safeScript(s.doBlock, "OnClick", function()
		local why = W.Clean(s.reason:Text(), 60)
		if K and D.RowAction then D.RowAction(s.c, "block", why ~= "" and why or "blocked by hand") end
		sh:Close()
	end)
	T.Tip(s.doBlock, W.L["Block"], W.L["They won't be invited or summoned again by your crew. Undo it in Blocked."])
	function s.pick(id)
		-- round 9: "Get Wuber", "Note..." and "Gifted" (UI.Driver.Customers)
		if D.CustomerPick and D.CustomerPick(s, id) then return end
		if id == "top" or id == "rdrop" then
			D.RaidAction(s.c, id == "top" and "top" or "drop")
			sh:Close()
			return
		end
		if id == "raincheck" then
			D.GiveRaincheck(s.c)
			sh:Close()
			return
		end
		if id == "block" then
			s.blocking = true
			s.layout()
			pcall(s.reason.edit.SetFocus, s.reason.edit)
			return
		end
		D.RowAction(s.c, id)
		sh:Close()
	end
	function s.layout()
		local c = s.c or {}
		for _, r in pairs(s.items) do r:Hide() end
		s.reason:Hide()
		s.doBlock:Hide()
		local y = 0
		if s.blocking then
			sh:SetTitle(W.Lf("Block %s?", short(c.name)), W.L["They won't be served again"])
			s.reason:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
			s.reason:Show()
			s.doBlock:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 46))
			s.doBlock:Show()
			sh:SetSheetHeight(66 + 46 + 42 + 30)
			return
		end
		local isAdv = adv()
		local list = {}
		if s.raid then
			list = { "top", "rdrop" }
			if S(c.claimedBy) then list = { "rdrop" } end
		end
		if not s.raid and c.state == "lead" then
			list[#list + 1] = "invite"
			-- a rider's friend who is in the group already ("came with Dan?"): the words of the row's own pill
			local add = D.CanAddRider and D.CanAddRider(c)
			s.items.invite.label:SetText(add and W.L["Add rider"] or W.L["Invite"])
			s.items.invite.sub:SetText(add and W.L["They want a summon too: puts them in your queue."] or W.L["Invite them to your group now"]) -- (a menu row: a long line wraps and the row grows)
		end
		local iou = isAdv and not s.raid and D.RaincheckRide and D.RaincheckRide(c) ~= nil
		-- (2.3) a paid ride that failed before they arrived: one free summon later
		-- (the row is made the first time it is offered)
		if iou and not s.items.raincheck then
			item("raincheck", W.L["Give raincheck"], W.L["One summon later at no charge from your crew, instead of a refund"], "coin", "glow")
		end
		if c.iouOnly then
			list = iou and { "raincheck" } or {}
		elseif not s.raid then
			if c.state == "joined" or c.state == "waiting" then
				list[#list + 1] = "next"
				s.items.next.label:SetText((c.state == "waiting" or (N(c.tries) or 0) > 0) and W.L["Summon again"] or W.L["Summon next"])
			end
			if isAdv then
				list[#list + 1] = "paid"
				if iou then list[#list + 1] = "raincheck" end
				list[#list + 1] = "helper"
			end
			if dr("CanOops", c) == true then list[#list + 1] = "oops"
			elseif dr("CanFalseLead", c) == true then list[#list + 1] = "falselead" end -- (#1131)
			s.items.drop.sub:SetText(isAdv and W.L["Nothing is said (right-click)"] or W.L["Nothing is said"])
			s.items.block.sub:SetText(isAdv and W.L["Never serve them again (shift-right-click)"] or W.L["Never serve them again"])
			list[#list + 1] = "drop"
			list[#list + 1] = "block"
		end
		-- round 9: the customer book's items (UI.Driver.Customers)
		if D.CustomerMenu then D.CustomerMenu(s, list, item, c) end
		local tight = #list >= 7
		local gap = tight and 3 or 6
		local foot = tight and 10 or MENU_FOOT
		s.scroll:ClearAllPoints()
		s.scroll:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
		s.scroll:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, foot)
		local roomH = (N(sh:GetHeight()) or 0) - (N(W.UI and W.UI.HEAD_H) or 56)
		local maxView = roomH - 66 - foot
		local fitY = 0
		for _, id in ipairs(list) do
			local r = s.items[id]
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", s.list, "TOPLEFT", 16, -y)
			r:SetPoint("TOPRIGHT", s.list, "TOPRIGHT", -16, -y) -- the sheet is the phone's width: the row takes what it has
			-- words are never cut: a second line that does not fit its room wraps, and the row grows to hold it
			local room = (b:GetWidth() or 360) - 32 - 64
			local text = r.sub and r.sub.GetText and r.sub:GetText()
			local fitW = (text and text ~= "" and type(T.FitWidth) == "function") and (N((T.FitWidth(r.sub, text))) or 0) or 0
			local cjk = text and text:find("[\227-\237]") ~= nil
			local scale = cjk and 0.55 or (text and text:find("[\128-\255]")) and 0.8 or 1
			local long = text and text ~= "" and (T.MeasureText(text, "caption", "regular") * 1.04 > room or fitW > room * scale or (cjk and #text >= 30))
			-- (#1131) a wrapped line takes the lines its words need (two as before, more in a longer language): the game is
			-- asked whether they hold it (T.ParaFit) and the row grows with it, so the rows under it move down
			local subH = 13
			if r.sub then
				r.sub:SetWordWrap(long and true or false)
				if long then
					T.Try(r.sub, "SetNonSpaceWrap", cjk)
					local est = type(T.ParaLines) == "function" and T.ParaLines(text, "caption", "regular", room) or 2
					local function heightOf(n)
						if n <= 2 or type(T.TextHeight) ~= "function" then return 28 end
						return math.max(28, 28 + T.TextHeight(r.sub, n) - T.TextHeight(r.sub, 2))
					end
					if type(T.ParaFit) == "function" then
						local _, h = T.ParaFit(r.sub, math.max(2, est), heightOf)
						subH = N(h) or 28
					else
						subH = 28
						r.sub:SetHeight(subH)
					end
				else
					T.Try(r.sub, "SetMaxLines", 0)
					r.sub:SetHeight(subH)
				end
			end
			local rh = long and (34 + subH) or 46
			r:SetHeight(rh)
			r:Show()
			if maxView > 46 and y + rh <= maxView then fitY = y + rh end
			y = y + rh + gap
		end
		-- at most the page under the header zone (UI.HEAD_H); a longer list scrolls cleanly at a row gap
		local want = 66 + y + foot
		local sheetH = (roomH > 66 + foot + 46 and want > roomH and fitY > 46) and (66 + fitY + foot)
			or (roomH > 66 + foot + 46 and math.min(want, roomH) or want)
		sh:SetSheetHeight(sheetH)
		s.scroll:SetContentHeight(y)
		s.scroll:ScrollTo(0, true)
	end
	s.enter = function(c)
		s.c = c
		s.blocking = nil
		s.raid = K.RaidMode and K.RaidMode() == true
		-- a Pioneer rider's header says so first (the shipped list only)
		local look = T.PioneerLook(S(c and c.name))
		local pioneer = look and (T.PioneerLabel(S(c and c.name), look) or T.PIONEER[look].word) or nil
		if s.raid then
			sh:SetTitle(riderTitle(c, W.L["Raider"]), (pioneer and (pioneer .. " · ") or "") .. W.L["Raid summon · no charge"])
			s.layout()
			if W.db then W.db.holdTip = true end
			return
		end
		if c and c.iouOnly then
			-- (2.3) from the raincheck alert: only "Give raincheck"
			local yes, why = nil, nil
			if D.RaincheckRide then yes, why = D.RaincheckRide(c) end
			sh:SetTitle(riderTitle(c, W.L["Rider"]), yes and W.L["Paid by trade · the summon failed before they arrived"]
				or (S(why) or W.L["No raincheck for this ride now"]))
			s.layout()
			return
		end
		local reason = (c and (N(c.paid) or 0) == 0 and (c.state == "arrived" or c.state == "waiting")) and "didn't pay" or "blocked by hand"
		s.reason:SetText(reason)
		local sub = S(c and c.wuberLabel) or (c and c.source == "wuber" and W.L["Booked through Wuber"]) or nil
		-- (2.3) the app rider's passphrase in the header
		local pass = D.Passphrase and D.Passphrase(c) or nil
		if pass then sub = (sub and (sub .. " · ") or "") .. pass end
		if pioneer then sub = pioneer .. (sub and (" · " .. sub) or "") end
		sh:SetTitle(riderTitle(c, W.L["Rider"]), sub)
		s.layout()
		if W.db then W.db.holdTip = true end
	end
	return s
end

---------------------------------------------------------------------------
-- The retire card (in the Drive tab's provider view while the old 1.x summoning addon still
-- drives). Never names it on screen (the author, 18 Nov): "Your old summoning addon is still on".
---------------------------------------------------------------------------

local laterThisSession = false

local function disableRR()
	-- what the old addon recorded since the import comes over now, while its data is loaded
	dr("MergeRetired")
	local done = false
	if type(C_AddOns) == "table" and type(C_AddOns.DisableAddOn) == "function" then
		done = pcall(C_AddOns.DisableAddOn, "RitualRides")
	elseif type(DisableAddOn) == "function" then
		done = pcall(DisableAddOn, "RitualRides")
	end
	return done
end

D.screens.retire = function(parent)
	local card = T.Card(parent, INNER, 186, { colour = "card", radius = 16, shadow = false })
	card.glow = noGlow() -- (design 1) no gold outline or halo
	local icon = T.Icon(card, "summon", 20, "glow", "OVERLAY")
	icon:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
	card.title = T.Text(card, "body", "white", "LEFT", "bold")
	card.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	card.title:SetWidth(INNER - 60)
	card.title:SetText(W.L["Your old summoning addon is still on"])
	card.text = para(card, "caption", "muted", INNER - 32, 3)
	card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -44)
	card.text:SetText(W.L["Your price, crew, messages, blocked list and earnings are copied into Wuber. Switch the old addon off and Wuber drives from now on."])
	card.go = T.Pill(card, W.L["Switch it off and reload"], "primary", INNER - 32, 40)
	card.go:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, 46)
	safeScript(card.go, "OnClick", function()
		if inCombat() then toast(W.L["After the fight"], "warn") return end
		if disableRR() then
			-- (#230) ReloadUI from addon code is blocked in the real client (tainted): the player types it
			card.text:SetText(W.L["Type /reload to finish"])
			return
		end
		card.failed = true
		card.text:SetText(W.L["Untick your old summoning addon in the AddOns list (Esc > AddOns), then type /reload."])
		card.text:SetTextColor(T.RGB("red"))
	end)
	T.Tip(card.go, W.L["Switch it off"], W.L["Turns your old summoning addon off and asks you to type /reload to finish. Wuber then drives with everything it had."])
	card.later = T.Pill(card, W.L["Later"], "ghost", 100, 30)
	card.later:SetPoint("BOTTOM", card, "BOTTOM", 0, 10)
	card.later.label:SetTextColor(T.RGB("muted"))
	safeScript(card.later, "OnClick", function()
		laterThisSession = true
		local db = DR.db or (W.db and W.db.drive)
		if type(db) == "table" then db.rrCard = "later" end
		D.Refresh(true)
	end)
	T.Tip(card.later, W.L["Later"], W.L["Keep the old addon driving for now. The card comes back next time you log in."])
	card.update = function()
		local db = DR.db or (W.db and W.db.drive)
		local imported = type(db) == "table" and db.imported ~= nil
		local want = dr("Lock") == "rr" and imported and not laterThisSession
		setShown(card, want)
		return want
	end
	st.retire = card
	return card
end

---------------------------------------------------------------------------
-- The end-of-shift card (review #20): when a seller closes, what the shift brought
---------------------------------------------------------------------------

-- (moved here from UI.Driver.Earnings in 2.3: the card is a sheet) "1.5g" an hour, "2.5 h" open
local function gph(copper)
	copper = N(copper) or 0
	if copper >= 10000 then
		local g = copper / 10000
		return W.Locale.Decimal(g >= 10 and tostring(math.floor(g + 0.5)) or (("%.1f"):format(g):gsub("%.0$", ""))) .. "g"
	end
	return money(copper)
end

local function hoursText(minutes)
	minutes = N(minutes) or 0
	if minutes < 60 then return W.Lf("%d min", math.floor(minutes + 0.5)) end
	local h = minutes / 60
	return W.Lf("%s h", W.Locale.Decimal(h >= 10 and tostring(math.floor(h + 0.5)) or (("%.1f"):format(h):gsub("%.0$", ""))))
end


-- (2.3) The fair split under the tiles: "Farra · 9 clicks · 1g 40s" per person (from
-- the cut taken when the shift closed: D.lastShift.cut), the rule in small words, "Wuber never
-- moves gold", and "Post to party" (a share pill: the secure WuberShareButton posts it on the
-- player's click, once per card). Without a crew's casts or clicks the card is as in 2.2.
local SPLIT_MAX = 6

-- the line "Post to party" shares (<= 240 characters; nil when there is nothing to share)
function D.SplitText(cut)
	if type(cut) ~= "table" then return nil end
	local text = S(cut.text)
	if not text then
		local bits = {}
		for _, x in ipairs(cut.rows or {}) do
			if N(x.share) and x.share > 0 then bits[#bits + 1] = W.ShowName(x.name, "driver", "full") .. " " .. money(x.share) end
		end
		if #bits == 0 then return nil end
		text = "Shift split: " .. table.concat(bits, ", ")
	end
	return W.Clean(text, 240)
end

local function inGroup() return type(W.InGroup) == "function" and call(W.InGroup) == true end

local function postPillWidth()
	local m = T.MeasureText and tonumber((T.MeasureText(W.L["Share after combat"], "body", "medium"))) or 0
	return math.max(156, math.ceil(m * 1.06) + 46)
end

local function buildSplit(s, b, sh)
	local p = {}
	p.head = T.Text(b, "body", "white", "LEFT", "bold")
	p.head:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -218)
	p.head:SetText(W.L["Fair split"])
	p.headHit = CreateFrame("Frame", nil, b)
	p.headHit:SetPoint("TOPLEFT", p.head, "TOPLEFT", 0, 2)
	p.headHit:SetSize(math.ceil(T.MeasureText(W.L["Fair split"], "body", "bold") * 1.1) + 8, 18)
	p.headHit:EnableMouse(true)
	T.Tip(p.headHit, W.L["Fair split"], function()
		local cut = D.lastShift and D.lastShift.cut
		if type(cut) ~= "table" then return D.CutRuleText() end
		return D.CutRuleText(cut.rule, cut.pct, cut.rows)
	end)
	p.lines = {}
	p.rule = T.Text(b, "caption", "muted", "LEFT", "regular")
	p.rule:SetWidth(320)
	T.Lines(p.rule, 2)
	p.note = T.Text(b, "caption", "muted", "LEFT", "medium")
	p.note:SetWidth(320)
	p.note:SetText(W.L["Pay your clickers by trade."])
	p.post = T.Pill(b, W.L["Post to party"], "primary", 156, 44)
	p.post:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 20, 14)
	if type(p.post.HookScript) == "function" then
		call(p.post.HookScript, p.post, "OnSizeChanged", function(_, w)
			if p.post:IsShown() and s.done then
				s.done:SetWidth(math.max(76, 320 - 8 - (tonumber(w) or 156)))
			end
		end)
	end
	-- (text fit) the secure share overlay lies on it: sized once for both its words and locked (T.Reserve)
	if type(T.Reserve) == "function" then T.Reserve(p.post, { W.L["Post to party"], W.L["Share after combat"] }) end
	safeScript(p.post, "OnClick", function()
		-- reached only when the secure share button isn't over it: say why
		if call(W.InCombat) == true then toast(W.L["Share after combat"], "warn") return end
		toast(W.L["Join a party to post the split"], "info")
	end)
	T.Tip(p.post, W.L["Post to party"], function()
		local line = D.SplitText(D.lastShift and D.lastShift.cut)
		return (call(W.InCombat) == true and W.L["Waits for the fight to end, then you can post the split in party chat (raid chat in a raid), once, on your click."]
			or W.L["Posts the split in party chat (raid chat in a raid), once, on your click."])
			.. (line and ("\n\n" .. line) or "") .. "\n\n" .. W.L["Nothing is paid by this: trade your clickers their share."]
	end)
	-- the share overlay (UI.Share, the secure WuberShareButton) docks over the pill; once per card
	local function textFn()
		local sum = D.lastShift
		if not adv() or not (sum and sum.cut) or s.sharedAt == sum.at or not sh.open then return nil end
		return D.SplitText(sum.cut)
	end
	-- (#16) the pill shows at once, but while the card rises it lies under the window's foot: the secure overlay
	-- must not dock there. pill.dockHold (read by UI.Share.Target and UI.Secure) is true while the sheet moves and the
	-- pill is outside the window; the sheet's own OnUpdate looks again each frame and docks the overlay when it clears.
	local function inside()
		local pb, pt = tonumber((call(p.post.GetBottom, p.post))), tonumber((call(p.post.GetTop, p.post)))
		local sb, st = tonumber((call(sh.GetBottom, sh))), tonumber((call(sh.GetTop, sh)))
		return not (pb and pt and sb and st) or (pb >= sb - 0.5 and pt <= st + 0.5)
	end
	s.holdDock = function() p.post.dockHold = (sh.run ~= nil and not inside()) or nil end
	if type(sh.HookScript) == "function" then
		call(sh.HookScript, sh, "OnUpdate", function()
			if p.post.dockHold and inside() then
				p.post.dockHold = nil
				if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
			end
		end)
	end
	local function shared()
		s.sharedAt = D.lastShift and D.lastShift.at
		if s.update then call(s.update) end
	end
	p.post.onShared = shared
	if W.UI and W.UI.Share and type(W.UI.Share.Register) == "function" then
		call(W.UI.Share.Register, p.post, textFn, { label = W.L["Post to party"], onShared = shared })
	end
	s.split = p
	return p
end

-- how tall the shift card may be: its top stays under the driver status strip (the real
-- client drew it over the strip's words). nil when the console's rects are not known yet.
local function roomUnderStrip()
	local ui = D.ui
	local sb = ui and ui.console and ui.console.statusBox
	local top, base = sb and tonumber((call(sb.GetBottom, sb))), ui and ui.root and tonumber((call(ui.root.GetBottom, ui.root)))
	if top and base and top > base then return top - base - 10 end
	return nil
end

-- the four tiles: normal, or squeezed (lower and flatter) when the card must give up room
local function layoutTiles(s, b, compact)
	local tw = math.floor((320 - 8) / 2)
	local h, pitch = compact and 56 or 66, compact and 60 or 74
	local isAdv = adv()
	for i, t in ipairs(s.tiles) do
		setShown(t, i <= 2 or isAdv)
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		t:SetHeight(h)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", b, "TOPLEFT", 20 + col * (tw + 8), -(66 + row * pitch))
		t.label:ClearAllPoints()
		t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 12, compact and -6 or -8)
		t.value:ClearAllPoints()
		t.value:SetPoint("TOPLEFT", t, "TOPLEFT", 12, compact and -19 or -26)
		t.sub:ClearAllPoints()
		t.sub:SetPoint("TOPLEFT", t, "TOPLEFT", 12, compact and -41 or -50)
	end
end

local bestNightState = {}
W.Listen("DRIVE_EARNINGS_RESET", function() bestNightState = {} end)

-- (2.6.3, 263-D12) "New best night!" once per server day at shift end when tonight beats every prior night.
function D.ShiftBestNight(sum)
	if type(sum) ~= "table" then return false end
	if sum.bestNight == true then return true end
	if sum.bestNight == false then return false end
	local today = type(DR.ServerDay) == "function" and DR.ServerDay() or nil
	if bestNightState.shiftAt ~= nil and sum.at ~= nil and sum.at == bestNightState.shiftAt then
		return true
	end
	if today ~= nil and bestNightState.day == today then
		return false
	end
	if type(DR.IsBestNight) == "function" and DR.IsBestNight(sum) then
		bestNightState.day = today
		bestNightState.shiftAt = sum.at
		return true
	end
	return false
end

local function measureBestNight(s)
	local bn = s.bestNight
	if not bn then return 0, false end
	if not D.ShiftBestNight(D.lastShift) then
		bn:Hide()
		return 0, false
	end
	local hgt = bn:SetPara(W.L["New best night!"])
	return (bn.paraLines or 1) <= 1 and 24 or (10 + hgt), true
end

local function placeBestNight(s, b, underY, shown)
	local bn = s.bestNight
	if not (bn and shown) then return end
	bn:ClearAllPoints()
	bn:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(underY + 10))
	bn:Show()
end

-- the rank countdown line under the tiles (hidden at the top title)
local function measureRank(s)
	local r = s.rank
	if not r then return 0, nil end
	local info = type(DR.RankInfo) == "function" and DR.RankInfo() or nil
	local nxt = type(info) == "table" and info.rung and type(W.RANKS) == "table" and W.RANKS[info.rung + 1] or nil
	if not (nxt and info.nextAt) then
		r:Hide()
		return 0, nil
	end
	local toNext = math.max(0, math.floor(N(info.toNext) or 0))
	local line = W.Plural(toNext, "%d more verified summon to %s", "%d more verified summons to %s", W.L[nxt.title]) -- drawn by a T.Para line (wraps; the card grows)
	local hgt = r:SetPara(line)
	return (r.paraLines or 1) <= 1 and 24 or (10 + hgt), line
end

local function placeRank(s, b, underY, line)
	local r = s.rank
	if not (r and line) then return end
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(underY + 10))
	r:Show()
end

-- (2.6.4, 06b) riders helped line under the tiles/rank
local function measureHelped(s)
	local h = s.helped
	if not h then return 0, nil end
	local sum = D.lastShift or {}
	local total = type(DR.RidersHelped) == "function" and (N((DR.RidersHelped())) or 0) or 0
	local tonight = math.min(total, N(sum.rides) or 0)
	local line = type(D.RidersHelpedText) == "function" and D.RidersHelpedText(total, tonight) or nil
	if not line then
		h:Hide()
		return 0, nil
	end
	local hgt = h:SetPara(line)
	return (h.paraLines or 1) <= 1 and 24 or (10 + hgt), line
end

local function placeHelped(s, b, underY, line)
	local h = s.helped
	if not (h and line) then return end
	h:ClearAllPoints()
	h:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(underY + 10))
	h:Show()
end

local function measureGoal(s)
	local g = s.goal
	if not g or type(D.ShiftGoalText) ~= "function" then return 0, nil end
	local line, reached = D.ShiftGoalText(D.lastShift)
	if not line then
		setShown(g, false)
		return 0, nil
	end
	if T and T.SetFont then pcall(T.SetFont, g, "sub", reached and "bold" or "regular") end
	g:SetTextColor(T.RGB(reached and "gold" or "muted"))
	local hgt = g:SetPara(line)
	return (g.paraLines or 1) <= 1 and 24 or (10 + hgt), line
end

local function placeGoal(s, b, underY, line)
	local g = s.goal
	if not (g and line) then return end
	g:ClearAllPoints()
	g:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(underY + 10))
	setShown(g, true)
end

function D.PaintSplit(s, sh)
	local isAdv = adv()
	local cut = isAdv and D.lastShift and D.lastShift.cut
	local rows = type(cut) == "table" and type(cut.rows) == "table" and cut.rows or {}
	local p = s.split
	local b0 = sh.body
	local goalH, goalLine = measureGoal(s)
	local bestH, hasBest = measureBestNight(s)
	local rankH, rankLine = measureRank(s)
	local helpedH, helpedLine = measureHelped(s)
	if #rows == 0 then
		s.compact = false
		layoutTiles(s, b0, false)
		local underY = isAdv and 206 or 132
		placeGoal(s, b0, underY, goalLine)
		placeBestNight(s, b0, underY + goalH, hasBest)
		placeRank(s, b0, underY + goalH + bestH, rankLine)
		placeHelped(s, b0, underY + goalH + bestH + rankH, helpedLine)
		if p then
			for _, f in ipairs({ p.head, p.headHit, p.rule, p.note, p.post }) do if f then f:Hide() end end
			for _, l in ipairs(p.lines) do l.name:Hide() l.what:Hide() end
			local Share = W.UI and W.UI.Share
			if Share and type(Share.Sync) == "function" then call(Share.Sync) end
		end
		s.done:SetWidth(320)
		s.done:ClearAllPoints()
		s.done:SetPoint("BOTTOMLEFT", b0, "BOTTOMLEFT", 20, 14)
		sh:SetSheetHeight((isAdv and 352 or 278) + goalH + bestH + rankH + helpedH)
		return
	end
	local b = sh.body
	p = p or buildSplit(s, b, sh)
	-- the card's top must clear the status strip: first squeeze the tiles, then drop the countdown, then show fewer rows
	local room = roomUnderStrip()
	local function need(rowsN, compact, gH, rH, hH)
		return ((sh.card and sh.card.topPad) or 56) + (compact and 214 or 238) + gH + bestH + rH + hH + 20 * rowsN + 48 + 6 + 44 + 14
	end
	local n = math.min(#rows, SPLIT_MAX)
	local compact = room ~= nil and need(n, false, goalH, rankH, helpedH) > room + 0.01
	if compact then
		if helpedH > 0 and need(n, true, goalH, rankH, helpedH) > room + 0.01 then
			helpedH, helpedLine = 0, nil
			if s.helped then s.helped:Hide() end
		end
		if rankH > 0 and need(n, true, goalH, rankH, helpedH) > room + 0.01 then
			rankH, rankLine = 0, nil
			if s.rank then s.rank:Hide() end
		end
		while n > 1 and need(n, true, goalH, rankH, helpedH) > room + 0.01 do n = n - 1 end
		if goalH > 0 and need(n, true, goalH, rankH, helpedH) > room + 0.01 then
			goalH, goalLine = 0, nil
			if s.goal then setShown(s.goal, false) end
		end
	end
	s.compact = compact
	layoutTiles(s, b, compact)
	local underY = compact and 182 or 206
	placeGoal(s, b, underY, goalLine)
	placeBestNight(s, b, underY + goalH, hasBest)
	placeRank(s, b, underY + goalH + bestH, rankLine)
	placeHelped(s, b, underY + goalH + bestH + rankH, helpedLine)
	p.head:ClearAllPoints()
	p.head:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -((compact and 194 or 218) + goalH + bestH + rankH + helpedH))
	local y = (compact and 214 or 238) + goalH + bestH + rankH + helpedH
	for i = 1, n do
		local x = rows[i]
		local l = p.lines[i]
		if not l then
			l = { name = T.Text(b, "sub", "white", "LEFT", "medium"), what = T.Text(b, "sub", "gold", "RIGHT", "bold") }
			l.name:SetWidth(230)
			l.what:SetWidth(86)
			l.name.wuberMin = T.SIZE.sub -- one size for every row: never shrunk to fit
			l.what.wuberMin = T.SIZE.sub
			p.lines[i] = l
		end
		-- one size: a line too long for 230 px drops its casts and clicks, never shrinks
		local who = x.key == W.myKey and W.L["You"] or W.ShowName(x.name, "driver", "full")
		local words = " · " .. D.CutWords(x.casts, x.clicks)
		if T.MeasureText(who .. words, "sub", "medium") * 1.04 > 230 then words = "" end
		l.name:SetText(who .. T.Code("muted") .. words .. "|r")
		l.what:SetText(N(x.share) and money(x.share) or "-")
		l.name:ClearAllPoints()
		l.name:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
		l.what:ClearAllPoints()
		l.what:SetPoint("TOPRIGHT", b, "TOPLEFT", 340, -y)
		l.name:Show()
		l.what:Show()
		y = y + 20
	end
	for i = n + 1, #p.lines do p.lines[i].name:Hide() p.lines[i].what:Hide() end
	p.head:Show()
	if p.headHit then p.headHit:Show() end
	p.rule:SetText((#rows > n and W.Lf("+%d more in Earnings. ", #rows - n) or "") .. D.CutRuleText(cut.rule, cut.pct, rows, true))
	p.rule:ClearAllPoints()
	p.rule:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 2))
	p.rule:Show()
	p.note:ClearAllPoints()
	p.note:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -(y + 30))
	p.note:Show()
	-- the share pill: only in a group and with a line to share; in a fight it waits. UI.Share
	-- owns its words and whether it shows (UI.Share.State); without it, the same rules here.
	local Share = W.UI and W.UI.Share
	-- a fight may have ended while the card was closed: bring the pill's words and dimming up to date first
	if Share and type(Share.Sync) == "function" then call(Share.Sync) end
	local state = Share and type(Share.State) == "function" and call(Share.State, p.post) or nil
	local show
	if state ~= nil then
		show = state == "ok" or state == "combat"
	else
		local posted = s.sharedAt ~= nil and s.sharedAt == D.lastShift.at
		show = inGroup() and D.SplitText(cut) ~= nil
		local fight = call(W.InCombat) == true
		p.post:SetWidth(fight and postPillWidth() or 156)
		p.post:SetLabel(posted and W.L["Posted"] or (fight and W.L["Share after combat"] or W.L["Post to party"]))
		p.post:SetActive(not posted and not fight)
	end
	setShown(p.post, show)
	local doneW = show and math.max(76, 320 - 8 - (tonumber((p.post:GetWidth())) or 156)) or 320
	s.done:SetWidth(doneW)
	s.done:ClearAllPoints()
	s.done:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", 340, 14)
	sh:SetSheetHeight(((sh.card and sh.card.topPad) or 56) + y + 48 + 6 + 44 + 14)
end

-- one tile of the shift card: a small label, the number, a quiet line under it
local function tile(parent, w, h, label, colour)
	local t = T.Card(parent, w, h, { colour = "hover", radius = 12, shadow = false })
	t.label = T.Text(t, "caption", "muted", "LEFT", "medium")
	t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 12, -8)
	t.label:SetWidth(w - 24)
	t.label:SetText(label)
	t.value = T.Text(t, "heading", colour or "white", "LEFT", "bold")
	t.value:SetPoint("TOPLEFT", t, "TOPLEFT", 12, -26)
	t.value:SetWidth(w - 24)
	t.sub = T.Text(t, "caption", "muted", "LEFT", "regular")
	t.sub:SetPoint("TOPLEFT", t, "TOPLEFT", 12, -50)
	t.sub:SetWidth(w - 24)
	return t
end

-- (run 1, group o) the sheet's top must not land inside the console's Open / Pause / Advertise row, which showed
-- the pills' labels cut in half (an in-game screenshot): when it would, the sheet grows to cover the whole row (never past
-- the status strip). Units are the phone's own: the pills' edges less the root's bottom.
local function coverPills(sh)
	local ui = D.ui
	local v, root = ui and ui.console, ui and ui.root
	local base = root and tonumber((call(root.GetBottom, root)))
	local h = sh and sh.sheetH
	if not (v and base and h) then return end
	local top
	for _, name in ipairs({ "open", "pause", "advert", "pick" }) do
		local p = v[name]
		if p and call(p.IsShown, p) then
			local t, b = tonumber((call(p.GetTop, p))), tonumber((call(p.GetBottom, p)))
			if t and b and b - base + 0.5 < h and h < t - base - 0.5 then top = math.max(top or 0, t - base) end
		end
	end
	if not top then return end
	local want = top + 6
	local room = roomUnderStrip()
	if room and want > room + 0.01 then return end
	sh:SetSheetHeight(want)
end

D.screens.shift = function(parent)
	local sh = T.Sheet(parent, 376, W.L["Shift complete"])
	local s = { frame = sh }
	st.screens.shift = s
	local b = sh.body
	s.gold = T.Text(b, "display", "gold", "LEFT", "bold")
	s.gold:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -6)
	s.gold:SetWidth(320)
	s.goldSub = T.Text(b, "caption", "muted", "LEFT", "regular")
	s.goldSub:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -40)
	s.goldSub:SetWidth(320)
	local tw = math.floor((320 - 8) / 2)
	s.tiles = {}
	for i, def in ipairs({ { W.L["Rides"], "white" }, { W.LC("gold received", "Tips"), "gold" }, { W.L["Best hour"], "glow" }, { W.LC("hours open", "Open"), "white" } }) do
		local t = tile(b, tw, 66, def[1], def[2])
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		t:SetPoint("TOPLEFT", b, "TOPLEFT", 20 + col * (tw + 8), -(70 + row * 74))
		setShown(t, i <= 2 or adv())
		s.tiles[i] = t
	end
	s.goal = T.Para(b, "sub", "gold", 320, "bold")
	s.bestNight = T.Para(b, "sub", "gold", 320, "bold")
	s.rank = T.Para(b, "sub", "muted", 320, "regular")
	s.helped = T.Para(b, "sub", "muted", 320, "regular")
	s.done = T.Pill(b, W.L["Nice"], "primary", 320, 44)
	s.done:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 20, 14)
	safeScript(s.done, "OnClick", function() sh:Close() end)
	T.Tip(s.done, W.L["Done"], W.L["Back to your console. Earnings has every shift's numbers."])
	-- (#16) a closed card has no line to share: the pill and its overlay go with the first frame of the drop
	sh.onClose = function()
		local Share = W.UI and W.UI.Share
		if Share and type(Share.Sync) == "function" then call(Share.Sync) end
	end
	s.update = function()
		D.PaintSplit(s, sh)
		if s.holdDock then s.holdDock() end
		coverPills(sh)
		local sum = D.lastShift or {}
		local copper, rides, tips = N(sum.copper) or 0, N(sum.rides) or 0, N(sum.tips) or 0
		local crewR, crewC = N(sum.crewRides) or 0, N(sum.crewCopper) or 0
		local open = N(sum.open)
		-- (round 13, I11) the fair split below shares the crew's whole takings (mine and what my crew
		-- took), so the headline and the rate are that total; "your crew took" (not "to your crew",
		-- which read as their share)
		local whole = copper + crewC
		s.gold:SetText(money(whole))
		local rate = (open and open >= 600) and (" · " .. W.Lf("%s an hour", gph(whole / (open / 3600)))) or ""
		-- (review 13) with a crew the whole isn't all mine: "taken", beside "your crew took"
		s.goldSub:SetText(W.L["this shift"] .. rate)
		s.tiles[1].value:SetText(tostring(rides + crewR))
		s.tiles[1].sub:SetText(crewR > 0 and W.Lf("%s yours · %s crew", rides, crewR) or (rides == 1 and W.L["rider paid"] or W.L["riders paid"]))
		s.tiles[2].value:SetText(tips > 0 and money(tips) or "-")
		s.tiles[2].sub:SetText("")
		local bh = N(sum.bestHour)
		s.tiles[3].value:SetText(bh and ("%02d:00"):format(bh) or "-")
		s.tiles[3].sub:SetText((bh and N(sum.bestCopper)) and money(sum.bestCopper) or "")
		s.tiles[4].value:SetText(open and hoursText(open / 60) or "-")
		s.tiles[4].sub:SetText("")
	end
	return s
end

D.screens.helpershift = function(parent)
	local sh = T.Sheet(parent, 224, W.L["Shift complete"])
	local s = { frame = sh }
	st.screens.helpershift = s
	local b = sh.body
	s.share = T.Para(b, "heading", "gold", 320, "bold")
	s.share:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -10)
	s.clicks = T.Para(b, "body", "white", 320, "medium")
	s.note = T.Para(b, "caption", "muted", 320, "regular")
	s.done = T.Pill(b, W.L["Nice"], "primary", 320, 44)
	s.done:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 20, 14)
	safeScript(s.done, "OnClick", function() sh:Close() end)
	T.Tip(s.done, W.L["Done"], W.L["Back to your console. Earnings has every shift's numbers."])
	s.update = function()
		local sum = D.lastHelperShift or {}
		local clicks = math.max(0, math.floor(N(sum.clicks) or 0))
		local share = math.max(0, math.floor(N(sum.share) or 0))
		local shareText = share > 0 and money(share) or "0c"
		local shareH = s.share:SetPara(W.Lf("Suggested share: %s", shareText))
		local y = 10 + shareH + 10
		s.clicks:ClearAllPoints()
		s.clicks:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
		local clicksH = s.clicks:SetPara(W.Plural(clicks, "%d portal clicked this shift", "%d portals clicked this shift"))
		y = y + clicksH + 10
		s.note:ClearAllPoints()
		s.note:SetPoint("TOPLEFT", b, "TOPLEFT", 20, -y)
		local noteH = s.note:SetPara(W.L["This is a suggested split, not a promise of payment."])
		y = y + noteH + 16
		local topPad = (sh.card and sh.card.topPad) or 56
		sh:SetSheetHeight(topPad + y + 44 + 14)
	end
	return s
end

W.Listen("SETTINGS", function(key)
	if key == "drive.goal" then
		local shift = st.screens and st.screens.shift
		if shift and shift.frame and shift.frame.open then shift.update() end
		return
	end
	if key ~= "advanced" then return end
	local sheet = st.screens and st.screens.sheet
	if sheet and sheet.frame and sheet.frame.open then
		sheet.layout()
		sheet.check()
	end
	local menu = st.menu
	if menu and menu.frame and menu.frame.open then menu.layout() end
	local shift = st.screens and st.screens.shift
	if shift and shift.frame and shift.frame.open then shift.update() end
end)
