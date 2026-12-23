-- (2.9.1, Part A) Blank button text at login on What's new and other login cards.
-- Combined proof covering every root cause found across the 2.9.1 Part A investigation:
--   1. Two-sided unmeasured frames (GetWidth() == 0, GetLeft() == nil) before card placement:
--      Box.fit/T.Fit fitted "Read more" into a 1-unit room (floor size 11, wrap on), then a later
--      fit set the font back to 14 without rewriting text, leaving an empty layout in real WoW.
--   2. Unlaid-out T.SheetCard / T.Sheet (width 0 while hidden) collapsed T.MainButton's box.min
--      and wuberRoom, had no OnSizeChanged refit, never called T.RefreshTextUnder on Open(), and
--      WhatsNew's 0.25s idle watch called layFoot() -> ClearAllPoints() unconditionally.
--   3. Cold-start T.WatchFont() had no ARIALN baseline in probeWidth() (returning nil on 0-width
--      cold fonts and bailing out as "ready" without polling) and never warmed Inter-Medium/Bold
--      on 2.9.1's deferred-window login.
--   4. T.SetFont()'s GameFontNormal fallback reset dark "ink" text on T.MainButton to yellow
--      (1.0, 0.82, 0.0) after pillPaint, ruining contrast on the gold primary fill.
--   5. Full sweep of What's new (small + expanded), Weekly recap, Login tip, and Helper nudge
--      across classic, daylight, and all 9 living skins (incl. arcane_plasma, daylight_deluxe),
--      plus glass/theme/colorblind toggles, draw order, and 2.8.0 "Not now" hidden design.
-- Loaded automatically by tests/run.lua (auto-discovered folder tests/bugsnext/).
local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H
local S = H.state

local LOOKS = {
	"classic", "daylight",
	"arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost",
	"shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
}
local MIN_CONTRAST = 4.5
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

-- Models real WoW's two-sided pre-layout behaviour (scoped to fn, always restored):
--   (1) a frame or FontString with >= 2 anchor points whose rect cannot yet be computed returns width 0;
--   (2) a FontString whose text was last written while measuring 0 wide at a different font/size
--       than it currently shows counts as drawn empty.
local function asTheGame(fn)
	local R, FS = H.classes.Region, H.classes.FontString
	local getW, setText = R.GetWidth, FS.SetText
	R.GetWidth = function(self)
		local s = S[self]
		if s and #s.points >= 2 and not H.rect(self) then return 0 end
		return getW(self)
	end
	FS.SetText = function(self, text)
		local s = S[self]
		local path, size = self:GetFont()
		s.wroteFont = tostring(path) .. "@" .. tostring(size)
		s.wroteW = self:GetWidth()
		return setText(self, text)
	end
	local okRun, err = pcall(fn)
	R.GetWidth, FS.SetText = getW, setText
	if not okRun then error(err, 0) end
end

local function drawnEmpty(fs)
	local s = S[fs]
	if not s or s.wroteW == nil or s.wroteW > 0 then return false end
	local path, size = fs:GetFont()
	return s.wroteFont ~= tostring(path) .. "@" .. tostring(size)
end

local function srgbLin(c)
	c = math.max(0, math.min(1, tonumber(c) or 0))
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function relLum(r, g, b)
	return 0.2126 * srgbLin(r) + 0.7152 * srgbLin(g) + 0.0722 * srgbLin(b)
end

local function contrast(fg, bg)
	local l1 = relLum(fg[1], fg[2], fg[3])
	local l2 = relLum(bg[1], bg[2], bg[3])
	if l1 < l2 then l1, l2 = l2, l1 end
	return (l1 + 0.05) / (l2 + 0.05)
end

local function blendOver(fg, bg)
	local a = fg[4]
	if a == nil then a = 1 end
	a = math.max(0, math.min(1, a))
	return {
		fg[1] * a + bg[1] * (1 - a),
		fg[2] * a + bg[2] * (1 - a),
		fg[3] * a + bg[3] * (1 - a),
		1,
	}
end

local function pillFillRGB(btn, panelRGB)
	local fill = btn and btn.fill
	local mid = (fill and fill.capsule == false and fill.rect and fill.rect.parts and fill.rect.parts.M)
		or (fill and fill.round and fill.round.parts and fill.round.parts.M)
		or (fill and fill.parts and (fill.parts.M or fill.parts[2] or fill.parts.TL or fill.parts[1]))
	if mid and mid.GetVertexColor then
		local r, g, b, a = mid:GetVertexColor()
		if r then
			if (a or 1) < 0.99 and panelRGB then
				return blendOver({ r, g, b, a or 1 }, panelRGB)
			end
			return { r, g, b, a or 1 }
		end
	end
	return panelRGB
end

local function checkButton(W, btn, bgRGB, what, bad, expectText, checkEmpty)
	local fs = btn and btn.label
	if not btn or not H.visible(btn) then bad[#bad + 1] = what .. ": button not visible" return end
	if not fs or not H.visible(fs) then bad[#bad + 1] = what .. ": label not visible" return end
	local text = fs:GetText()
	if type(text) ~= "string" or text == "" then bad[#bad + 1] = what .. ": empty label" end
	if expectText and text ~= expectText then bad[#bad + 1] = what .. ": expected '" .. expectText .. "', got '" .. tostring(text) .. "'" end
	local path, fsz = fs:GetFont()
	if type(path) ~= "string" or path == "" or (tonumber(fsz) or 0) <= 0 then bad[#bad + 1] = what .. ": no font" end
	local cr, cg, cb, ca = fs:GetTextColor()
	if (fs:GetEffectiveAlpha() or 0) <= 0.9 or (ca or 1) <= 0.5 then bad[#bad + 1] = what .. ": see-through label" end
	local fg = blendOver({ cr or 0, cg or 0, cb or 0, ca or 1 }, bgRGB)
	local cr2 = contrast(fg, bgRGB)
	if cr2 < MIN_CONTRAST then
		bad[#bad + 1] = ("%s: '%s' contrast %.2f:1 < %.1f:1"):format(what, tostring(text), cr2, MIN_CONTRAST)
	end
	if checkEmpty and drawnEmpty(fs) then
		bad[#bad + 1] = ("%s: '%s' drawn empty (wrote at %s in 0-wide room, now %s@%s)"):format(
			what, tostring(text), tostring(S[fs].wroteFont), tostring((path or ""):match("([^\\]+)$")), tostring(fsz))
	end
end

local function emptyOnScreen(client, bad, what)
	for _, e in ipairs(H.drawnTexts(client)) do
		for _, obj in ipairs(client.widgets) do
			local s = S[obj]
			if s.otype == "FontString" and s.text == e.text and obj:IsVisible() and drawnEmpty(obj) then
				bad[#bad + 1] = ("%s: '%s' (%s) drawn empty"):format(what, e.text, tostring(e.name))
				break
			end
		end
	end
end

test("login card words (2.9.1): What's new card main button keeps its words at login in every look (no 0-wide empty layout, even mid-fade)", function()
	local bad, seen = {}, 0
	asTheGame(function()
		for _, look in ipairs(LOOKS) do
			local w = T.newWorld()
			local r = T.rider(w, T.TESTCHAR, {
				spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
				saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = look, glass = 20 } },
			})
			T.settle(w)
			-- Stop right after login delay (3s) + 1 frame, BEFORE the 0.16s fade finishes, to prove
			-- Box.fit waited instead of shrinking to 11px and leaving drawnEmpty before RefreshTextUnder runs.
			w:advance(3.05)
			local W = r.W
			local Th = W.Theme
			local Mod = W.Mod("UI.WhatsNew")
			local card = Mod.Card()
			if H.visible(card) then
				if drawnEmpty(card.got.label) then
					bad[#bad + 1] = look .. " mid-fade: main button drawn empty before fade completed"
				end
				w:advance(12)
				seen = seen + 1
				eq(Th.activeTheme, look, look .. ": look applied at login")
				eq(Mod.Pending(), Mod.Version(), look .. ": card is current version")
				local panelRGB = { Th.RGB("panel") }
				checkButton(W, card.got, pillFillRGB(card.got, panelRGB), look .. " news small", bad, "Read more", true)
				-- (2.8.0) Small card keeps x and hides "Not now" by design
				ok(H.visible(card.close), look .. ": x button shown")
				ok(not (card.notNow and H.visible(card.notNow)), look .. ": Not now stays hidden on small card (2.8.0)")
				emptyOnScreen(S[r.env.UIParent].client, bad, look)
			else
				bad[#bad + 1] = look .. ": What's new card did not show (" .. tostring(Mod.Why()) .. ")"
			end
			eq(#w.errors, 0, look .. ": Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end)
	eq(seen, #LOOKS, "card showed at login in every look")
	eq(#bad, 0, #bad .. " problems -- " .. table.concat(bad, "; "))
end)

test("login card words (2.9.1): Weekly, Login tip, and Helper nudge cards keep readable button labels across all looks and toggles", function()
	local demoWeek = {
		week = {
			rides = 12, saved = 5400, spent = 20000, topDriver = "Anita Lift", topCount = 3,
			medals = { "first" }, summons = 0, riders = 0, earned = 0, about = true,
		},
		rank = {},
	}
	local bad = {}
	asTheGame(function()
		for _, look in ipairs(LOOKS) do
			local w = T.newWorld({ realm = H.FOUNDER_REALM })
			local r = T.rider(w, T.TESTCHAR, {
				spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
				saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = look, glass = 20, tipsOn = true } },
			})
			local W = r.W
			local Th = W.Theme
			local panelRGB = { Th.RGB("panel") }

			-- 1. What's new expanded
			local WN = W.Mod("UI.WhatsNew")
			w:advance(5)
			local news = WN.Card()
			ok(news and H.visible(news), look .. ": What's new opens")
			WN.Expand()
			w:advance(0.5)
			checkButton(W, news.got, pillFillRGB(news.got, panelRGB), look .. " news expanded", bad, "Got it", true)
			WN.Hide()
			w:advance(0.5)

			-- 2. Weekly recap (built and placed in one go under real-game 0-width rule)
			local WK = W.Mod("UI.Weekly")
			ok(WK.Show("last", demoWeek, false), look .. ": Weekly opens")
			w:advance(0.5)
			local week = WK.Card()
			checkButton(W, week.got, pillFillRGB(week.got, panelRGB), look .. " weekly main", bad, "See my week", true)
			checkButton(W, week.notNow, panelRGB, look .. " weekly notNow", bad, "Not now", true)
			emptyOnScreen(S[r.env.UIParent].client, bad, look .. " weekly")
			WK.Hide()
			w:advance(0.5)

			-- 3. Login tip card (inside phone)
			W.UI.Toggle(true)
			w:advance(1)
			local Tips = W.Mod("UI.Tips")
			local tipCard = Tips.Card()
			if not (tipCard and H.visible(tipCard)) then
				Tips.ShowNow()
				w:advance(0.5)
				tipCard = Tips.Card()
			end
			ok(tipCard and H.visible(tipCard), look .. ": Tip card opens")
			checkButton(W, tipCard.show, pillFillRGB(tipCard.show, panelRGB), look .. " tip show", bad)
			checkButton(W, tipCard.next, pillFillRGB(tipCard.next, panelRGB), look .. " tip next", bad)
			checkButton(W, tipCard.never, panelRGB, look .. " tip never", bad)
			Tips.Hide()
			W.UI.Toggle(false)
			w:advance(0.5)

			-- 4. Helper nudge card
			local Bird = W.Mod("UI.Bird")
			w:advance(65)
			if Bird.ShowHelperNudge() then
				w:advance(0.5)
				local hc = Bird.HelperCard()
				ok(hc and H.visible(hc), look .. ": Helper card opens")
				local hcBG = { 0.09, 0.08, 0.17, 1 }
				checkButton(W, hc.primary, pillFillRGB(hc.primary, hcBG), look .. " helper primary", bad)
				checkButton(W, hc.notNow, pillFillRGB(hc.notNow, hcBG), look .. " helper notNow", bad)
				checkButton(W, hc.never, hcBG, look .. " helper never", bad)
				Bird.HideHelperNudge()
				w:advance(0.5)
			end
			eq(#w.errors, 0, look .. ": Lua errors (" .. table.concat(w.errors, "; ") .. ")")
			T.clean(w)
		end
	end)
	eq(#bad, 0, #bad .. " problems -- " .. table.concat(bad, "; "))
end)

test("login card words (2.9.1): unlaid-out SheetCard, post-fade RefreshTextUnder (skip on abort), idle watch stability, OnSizeChanged, draw order, and toggles", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = "arcane_plasma", glass = 20 } },
	})
	local W = r.W
	local Th = W.Theme

	-- Track RefreshTextUnder calls
	local origRefreshUnder = Th.RefreshTextUnder
	local refreshed = {}
	Th.RefreshTextUnder = function(frame, ...)
		refreshed[#refreshed + 1] = frame
		return origRefreshUnder(frame, ...)
	end

	-- Simulate hidden 2-point frames returning 0 width before layout
	local rawCreate = r.env.CreateFrame
	local hiddenZero = true
	r.env.CreateFrame = function(...)
		local f = rawCreate(...)
		local origGetWidth = f.GetWidth
		f.GetWidth = function(self)
			if hiddenZero and not self:IsVisible() then
				local leftRel, rightRel
				for i = 1, (self:GetNumPoints() or 0) do
					local p, rel = self:GetPoint(i)
					if type(p) == "string" then
						if p:find("LEFT", 1, true) then leftRel = rel end
						if p:find("RIGHT", 1, true) then rightRel = rel end
					end
				end
				if leftRel and rightRel then
					if not (S[self] and tonumber(S[self].w) and S[self].w > 0) then return 0 end
					if leftRel == rightRel and type(leftRel) == "table" and leftRel.GetWidth then
						if (tonumber(leftRel:GetWidth()) or 0) <= 0 then return 0 end
					end
				end
			end
			return origGetWidth(self)
		end
		return f
	end

	local WN = W.Mod("UI.WhatsNew")
	w:advance(5)
	hiddenZero = false
	local card = WN.Card()
	ok(card and H.visible(card), "What's new card opens")
	local btn = card.got
	local fs = btn.label
	ok(fs.wuberBox and fs.wuberBox.min and fs.wuberBox.min > 100,
		"MainButton box.min > 100 (got " .. tostring(fs.wuberBox and fs.wuberBox.min) .. ")")
	ok(fs.wuberRoom and fs.wuberRoom > 100,
		"MainButton wuberRoom > 100 (got " .. tostring(fs.wuberRoom) .. ")")
	eq(fs.wuberPx, fs.wuberBase, "MainButton label stays at full base size")
	ok(not fs.wuberWrapped, "MainButton label is not wrapped")

	local hitOpen = false
	for _, fr in ipairs(refreshed) do
		if fr == card or fr == card.card then hitOpen = true end
	end
	ok(hitOpen, "the card refreshes the text in it once its fade completes")

	-- Aborting Open() via Close() mid-fade must NOT fire RefreshTextUnder
	-- (3.0.0: What's new is no T.SheetCard any more; the cards that still are keep this)
	local other = Th.SheetCard(r.env.UIParent, 300, 200, "Another card")
	other:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 0, 0)
	other:Open()
	w:advance(0.5)
	local countBefore = #refreshed
	other:Close(true)
	other:Show()
	other:Open()
	other:Close(true)
	eq(#refreshed, countBefore, "aborted SheetCard:Open() does not call RefreshTextUnder")

	-- Idle 0.25s watch ticks must not thrash ClearAllPoints on card.got
	local clears = 0
	local origClear = btn.ClearAllPoints
	btn.ClearAllPoints = function(self, ...)
		clears = clears + 1
		return origClear(self, ...)
	end
	w:advance(2)
	eq(clears, 0, "idle watch ticks must not re-anchor main button")
	btn.ClearAllPoints = origClear

	-- Draw order and glass safety
	ok((tonumber(btn:GetFrameLevel()) or 0) >= (tonumber(card.card:GetFrameLevel()) or 0),
		"btn frame level >= the card's own")
	local lblLayer = fs:GetDrawLayer()
	local fillLayer = "BACKGROUND"
	if btn.fill and btn.fill.rect and btn.fill.rect.parts then
		for _, part in pairs(btn.fill.rect.parts) do fillLayer = part:GetDrawLayer() break end
	end
	ok((LAYER[lblLayer] or 0) > (LAYER[fillLayer] or 0), "label layer above pill fill")
	ok(not (btn.fill and btn.fill.glass), "btn.fill not glass")
	ok(not (card.card.bg and card.card.bg.glass), "the card's fill is not glass")

	-- Live toggles: RefreshText, Glass, Theme, Colorblind, main window Show
	local bad = {}
	local function checkNow(step)
		local pRGB = { Th.RGB("panel") }
		checkButton(W, btn, pillFillRGB(btn, pRGB), step, bad, "Read more")
	end
	Th.RefreshText() checkNow("RefreshText")
	Th.RefreshTextUnder(card) checkNow("RefreshTextUnder")
	Th.SetGlass(0) checkNow("SetGlass(0)")
	Th.SetGlass(40) checkNow("SetGlass(40)")
	Th.SetGlass(20) checkNow("SetGlass(20)")
	Th.SetTheme("daylight_deluxe") checkNow("SetTheme(daylight_deluxe)")
	Th.SetTheme("arcane_plasma") checkNow("SetTheme(arcane_plasma)")
	Th.Skins.SetColorblind(true) checkNow("colorblind true")
	Th.Skins.SetColorblind(false) checkNow("colorblind false")
	if W.UI and W.UI.Show then W.UI.Show() end
	w:advance(1)
	checkNow("after main window show")
	eq(#bad, 0, "toggles: " .. table.concat(bad, "; "))

	-- Late resize via OnSizeChanged refits both a locked narrow pill and an unlocked caller-widened pill
	local p = Th.Pill(r.env.UIParent, "Read more", "primary", 60, 46)
	p:SetPoint("CENTER", r.env.UIParent, "CENTER")
	p.label.wuberBox.locked = true
	p:SetLabel("Read more")
	ok(p.label.wuberPx < p.label.wuberBase or p.label.wuberWrapped, "control: narrow locked pill collapses")
	p:SetWidth(268)
	ok(p.label.wuberRoom and p.label.wuberRoom > 100, "OnSizeChanged restores pill wuberRoom")
	eq(p.label.wuberPx, p.label.wuberBase, "OnSizeChanged refits pill label to base size")
	ok(not p.label.wuberWrapped, "OnSizeChanged clears spurious wrap")

	local q = Th.Pill(r.env.UIParent, "OK", "dark", 80, 32)
	q:SetPoint("CENTER", r.env.UIParent, "CENTER")
	q:SetWidth(220)
	eq(q:GetWidth(), 220, "OnSizeChanged never shrinks a caller-widened unlocked pill back to old box.min")

	Th.RefreshTextUnder = origRefreshUnder
	T.clean(w)
end)

test("login card words (2.9.1): cold-start WatchFont warms all Inter weights and polls when initial probe returns 0 or nil", function()
	-- Case A: FontString without ARIALN baseline reports 0 before fontReadyAt
	local w2 = T.newWorld()
	w2.fontReadyAt = w2.time + 6
	local warmed = {}
	local r2 = T.rider(w2, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = "arcane_plasma", glass = 20 } },
		prepare = function(env)
			local origCF = env.CreateFrame
			env.CreateFrame = function(...)
				local f = origCF(...)
				local origCFS = f.CreateFontString
				f.CreateFontString = function(self, ...)
					local fs = origCFS(self, ...)
					local origSetFont, origGetSW = fs.SetFont, fs.GetStringWidth
					local hadBase = false
					fs.SetFont = function(s, path, ...)
						if type(path) == "string" then
							warmed[path] = true
							if path == "Fonts\\ARIALN.TTF" then hadBase = true end
						end
						return origSetFont(s, path, ...)
					end
					fs.GetStringWidth = function(s)
						if w2.time < w2.fontReadyAt and not hadBase then return 0 end
						return origGetSW(s)
					end
					return fs
				end
				return f
			end
		end,
	})
	local fired = 0
	r2.W.Listen("FONT_READY", function() fired = fired + 1 end)
	w2:advance(4)
	local card2 = r2.W.Mod("UI.WhatsNew").Card()
	ok(card2 and H.visible(card2), "cold start: What's new card opens while font is still loading")
	ok(warmed[r2.W.Theme.FONTS.regular], "WatchFont warms Inter-Regular at login")
	ok(warmed[r2.W.Theme.FONTS.medium], "WatchFont warms Inter-Medium at login")
	ok(warmed[r2.W.Theme.FONTS.bold], "WatchFont warms Inter-Bold at login")
	w2:advance(4)
	ok(fired >= 1, "cold start: WatchFont polled instead of bailing out and fired FONT_READY")
	ok(not (S[card2.got.label] and S[card2.got.label].stale),
		"cold start: MainButton label refreshed after FONT_READY")

	-- Case B: probeWidth() returns nil even with baseline at t=0, becomes ready later
	local w3 = T.newWorld()
	w3.fontReadyAt = w3.time + 5
	local r3 = T.rider(w3, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = "arcane_plasma", glass = 20 } },
		prepare = function(env)
			local origCF = env.CreateFrame
			env.CreateFrame = function(...)
				local f = origCF(...)
				local origCFS = f.CreateFontString
				f.CreateFontString = function(self, ...)
					local fs = origCFS(self, ...)
					local origGetSW = fs.GetStringWidth
					fs.GetStringWidth = function(s)
						if w3.time < w3.fontReadyAt then return 0 end
						return origGetSW(s)
					end
					return fs
				end
				return f
			end
		end,
	})
	local fired3 = 0
	r3.W.Listen("FONT_READY", function() fired3 = fired3 + 1 end)
	w3:advance(7)
	ok(fired3 >= 1, "WatchFont polls and fires FONT_READY when initial probeWidth() returned nil")

	T.clean(w2)
	T.clean(w3)
end)

test("login card words (2.9.1): T.SetFont GameFontNormal fallback preserves MainButton ink colour without poisoning ownColour", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		saved = { Wuber = { coach = true, newsSeen = "2.9.0", theme = "arcane_plasma", glass = 20 } },
	})
	local W = r.W
	local Th = W.Theme

	local rawCreate = r.env.CreateFrame
	r.env.CreateFrame = function(...)
		local f = rawCreate(...)
		local origCFS = f.CreateFontString
		f.CreateFontString = function(self, ...)
			local fs = origCFS(self, ...)
			local origSetFont, origSetFO = fs.SetFont, fs.SetFontObject
			fs.SetFont = function(s, path, ...)
				if path == Th.FONT then return false end
				return origSetFont(s, path, ...)
			end
			fs.SetFontObject = function(s, obj)
				origSetFO(s, obj)
				if obj == r.env.GameFontNormal or obj == "GameFontNormal" then
					S[s].textColor = { 1, 0.82, 0, 1 }
				end
			end
			return fs
		end
		return f
	end

	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(300, 200)
	local btn = Th.MainButton(host, "Read more")
	local bad = {}
	checkButton(W, btn, pillFillRGB(btn, { Th.RGB("panel") }), "MainButton after GameFontNormal fallback", bad, "Read more")
	eq(#bad, 0, table.concat(bad, "; "))
	eq(btn.ownColour, nil, "SetFont fallback did not lock pill ownColour")

	T.clean(w)
end)
