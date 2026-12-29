-- Module: UI.Rider.Cards
-- Purpose: Driver cards: favourite/hide, heart button, the card menu, the creator look, buildCard/fillCard,
--   search box and filtering. (Design 2, item 10) A driver "card" is a ROW of one card (T.RowGroup of Theme.Forms):
--   the driver's picture at the left (c.avatar: their own badge c.mark, else their initial on a violet-soft disc), the
--   name (c.title) with the Founder badge after it (c.royal.chip, thin gold outline), the second line (c.sub:
--   "To Undercity · No clickers needed", then the state words "Busy · 3 waiting", "Group full", "Usually about 45 sec";
--   it wraps, the row grows), and at the right the PvP shield when hot, the price in gold (c.price), the heart
--   (c.heart) and a chevron (c.chevron); the price and the heart stand on the name's line when the name leaves room. A name whose longest word is too wide for the price's column: the price and the heart go under the words (c.priceBox). No crown, badge or Pioneer emblem after the name: their words are in the
--   row's tooltip. (2.6.0 look) A driver with a verified rank has their title medal (c.medal, FX.TitleEmblem, 18 px,
--   the founder's crest for a founder) right after the name, before the Founder and rank badges (the grey rank chip
--   c.rankChip stays); cardMarks counts its width on the name's line. buildCard(group) makes the row in that group (a plain frame: in a one-row card of its own, flat: T.FlatCard);
--   fillCard(c, d, glow, hold) lays the group out again unless hold is true (the caller then calls group:Layout()).
-- API: UI.IsFav, UI.ToggleFav, UI.HideDriver, UI.HeartButton, UI.DangerOf, UI.DangerLine
-- Internals: applySearch, buildCard, buildForYou, buildSearch, chipFor, fillCard, flip, forYouTileTitle, forYouVisible, heartButton, isFav, layoutForYou, matches, medalLook, glowLook, paintVigSurface, put,
--   updatedText, heardText (driver list: "heard 2 min ago" after 130 s), shieldChip, usualSummon (FEAT-01 b: "about 45 sec" for an open driver with nobody waiting who sends
--   their average summon; the list card's right-hand line says "Usually about 45 sec", Confirm's grey line ends with it)
-- Uses: UI.Kit
-- Later: UI.Rider.Pay (UI.GlowBadgeTier, UI.GlowBadgeFrame: the 2.9.0 GLOW UP badge, at run time)
-- Events: listens Listen SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, On QUEST_LOG_UPDATE, On BAG_UPDATE_COOLDOWN, login; fires SETTINGS
-- Standalone: no
-- Test: tests/ui/rider/cards_test.lua
-- From: UI.lua 1407-1858 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Rider.Cards", { "UI.Kit" })

local KitMod = W.Mod("UI.Kit")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local S = KitMod.S
local call = KitMod.call
local money = KitMod.money
local now = KitMod.now
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
-- (design 2) the right end of a driver row: the heart's box, the chevron, the gap between them, the shield's room
-- medal: the title medal after the name (2.6.0 look)
local ROWK = { heart = 21, chev = 12, gap = 4, price = 2, lead = 4, shield = 6, paused = 0.55, initial = "body", medal = 18 }
local Try = T.Try
local UI = W.UI

-- (2.8.2) shown or hidden once: Show or Hide only when the last ask was the other way. Only fillCard shows or hides the parts
-- it uses this on (a card hidden or shown takes them with it, and that does not change their own state).
local function flip(o, want)
	want = want and true or false
	if o.cardUp == want then return end
	o.cardUp = want
	if want then o:Show() else o:Hide() end
end

-- (2.8.2) one anchor, written once: the part is cleared and anchored again only when the point, the frame it hangs on or the
-- offset differ from what this function wrote last (kept in c.anch[part]: a table of its own, so the part's fields stay plain).
-- A part some other code anchors (c.below, placed by the card's layout) has its record dropped first, so the next ask writes it.
local function put(c, o, point, rel, relPoint, x, y)
	local a = c.anch
	if not a then a = {} c.anch = a end
	local r = a[o]
	if r and r[1] == point and r[2] == rel and r[3] == relPoint and r[4] == x and r[5] == y then return end
	if not r then r = {} a[o] = r end
	r[1], r[2], r[3], r[4], r[5] = point, rel, relPoint, x, y
	o:ClearAllPoints()
	o:SetPoint(point, rel, relPoint, x, y)
end

-- Favourites (W.ToggleFav / W.IsFav from Net, else W.db.favs directly).
local function isFav(key)
	if not key then return false end
	if type(W.IsFav) == "function" then return call(W.IsFav, key) == true end
	return W.db ~= nil and type(W.db.favs) == "table" and W.db.favs[key] == true
end
UI.IsFav = isFav

local function toggleFav(key, name)
	if not key then return end
	local on
	if type(W.ToggleFav) == "function" then
		on = call(W.ToggleFav, key)
		if type(on) ~= "boolean" then on = isFav(key) end
	elseif W.db then
		if type(W.db.favs) ~= "table" then W.db.favs = {} end
		on = not W.db.favs[key]
		W.db.favs[key] = on or nil
		W.Fire("SETTINGS", "favs")
	end
	local who = name and W.ShowName(name, "driver") or W.L["This driver"]
	UI.Toast(on and W.Lf("%s is a favourite. We'll tell you when they're online.", who) or W.Lf("%s is no longer a favourite", who), on and "fav" or "info", nil, true) -- (the answer to the click: never held back)
	UI.Refresh(true)
	return on
end
UI.ToggleFav = toggleFav

local function hideDriver(key, name)
	if not key then return end
	if type(W.HideDriver) == "function" then
		call(W.HideDriver, key)
	elseif W.db then
		if type(W.db.hidden) ~= "table" then W.db.hidden = {} end
		W.db.hidden[key] = true
		W.Fire("SETTINGS", "hidden")
	end
	UI.Toast(W.Lf("%s is hidden. Show them again in Settings.", name and W.ShowName(name, "driver") or W.L["That driver"]), "info")
	UI.Refresh(true)
end
UI.HideDriver = hideDriver

-- A heart button: filled magenta when the driver is a favourite.
local function heartButton(parent, size)
	local h = CreateFrame("Button", nil, parent)
	h:SetSize(size + 8, size + 8)
	h.outline = T.Icon(h, "heart_outline", size, "muted", "ARTWORK")
	h.outline:SetPoint("CENTER", h, "CENTER")
	h.fill = T.Icon(h, "heart", size, "magenta", "ARTWORK")
	h.fill:SetPoint("CENTER", h, "CENTER")
	h.fill:Hide()
	h:RegisterForClicks("LeftButtonUp")
	function h.SetFav(self, on)
		local b = on and true or false
		if self.on == b then return end -- nothing else shows or hides the two hearts
		self.on = b
		setShown(self.fill, b)
		setShown(self.outline, not b)
	end
	safeScript(h, "OnEnter", function(self) self.outline:SetVertexColor(T.RGB("white")) end)
	safeScript(h, "OnLeave", function(self) self.outline:SetVertexColor(T.RGB("muted")) end)
	T.Press(h)
	safeScript(h, "OnClick", function(self)
		if not self.key then return end
		self:SetFav(toggleFav(self.key, self.name))
		A.Pop(self, 0.3)
	end)
	T.Tip(h, W.L["Favourite"], function(self)
		if self.on then return W.L["Remove from your favourites."] end
		return W.L["Add to your favourites: we'll tell you when they come online."]
	end)
	return h
end
UI.HeartButton = heartButton

-- The right-click menu on a driver card: Favourite, Hide this driver.
local cardMenu
local function showCardMenu(card)
	if not W.Advanced() then return end
	if not cardMenu then
		cardMenu = CreateFrame("Frame", nil, UIParent)
		cardMenu:SetSize(190, 92)
		cardMenu:SetFrameStrata("FULLSCREEN_DIALOG")
		cardMenu:EnableMouse(true)
		local host = T.Card(cardMenu, 190, 92, { colour = "panel", radius = 12, border = "line", solid = true })
		host:SetAllPoints(cardMenu)
		cardMenu.fav = T.Pill(host, W.L["Favourite"], "ghost", 178, 38)
		cardMenu.fav:SetPoint("TOP", cardMenu, "TOP", 0, -6)
		cardMenu.hide = T.Pill(host, W.L["Hide this driver"], "ghost", 178, 38)
		cardMenu.hide:SetPoint("TOP", cardMenu.fav, "BOTTOM", 0, -4)
		cardMenu.hide.label:SetTextColor(T.RGB("red"))
		safeScript(cardMenu.fav, "OnClick", function()
			cardMenu:Hide()
			toggleFav(cardMenu.key, cardMenu.name)
		end)
		safeScript(cardMenu.hide, "OnClick", function()
			cardMenu:Hide()
			hideDriver(cardMenu.key, cardMenu.name)
		end)
		T.Tip(cardMenu.fav, W.L["Favourite"], W.L["Favourites get a heart, and a note when they come online."])
		T.Tip(cardMenu.hide, W.L["Hide this driver"], W.L["You won't see this driver anywhere in Wuber. Settings can show them again."])
		cardMenu:Hide()
		W.On("GLOBAL_MOUSE_DOWN", function()
			if cardMenu:IsShown() and not cardMenu:IsMouseOver() then cardMenu:Hide() end
		end)
	end
	-- (r47, AUD-164) closing Wuber (Escape, /wuber) takes the menu with it, and so does leaving Home while the
	-- window stays open: every frame from the card up to the window is hooked once
	local p = card
	if ui.win and not (cardMenu.hooked and cardMenu.hooked[ui.win]) then
		cardMenu.hooked = cardMenu.hooked or {}
		cardMenu.hooked[ui.win] = true
		pcall(ui.win.HookScript, ui.win, "OnHide", function() cardMenu:Hide() end)
	end
	while p and p ~= UIParent do
		cardMenu.hooked = cardMenu.hooked or {}
		if not cardMenu.hooked[p] then
			cardMenu.hooked[p] = true
			pcall(p.HookScript, p, "OnHide", function() cardMenu:Hide() end)
		end
		p = p.GetParent and p:GetParent() or nil
	end
	cardMenu.key, cardMenu.name = card.key, card.view and card.view.name
	cardMenu.fav:SetLabel(isFav(card.key) and W.L["Remove favourite"] or W.L["Favourite"])
	cardMenu:ClearAllPoints()
	local we, ue = N(ui.win and ui.win:GetEffectiveScale()) or 1, N(UIParent:GetEffectiveScale()) or 1
	local ms = ue > 0 and we / ue or 1
	if math.abs((N(cardMenu:GetScale()) or 1) - ms) > 0.0001 then
		cardMenu:SetScale(ms)
		if T.Resized then T.Resized(cardMenu) end -- (2.9.0, any size) its words are fitted again at the window's size
	end
	cardMenu:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -2)
	A.Pop(cardMenu, 0.2)
end

-- A chip or crown on a card takes the mouse for its own tooltip. The card under it still shows its
-- hover and its press, and still takes the left or right click (no other button: the card's OnClick
-- reads anything but a right click as a booking).
local function overCard(f, c)
	f:EnableMouse(true) -- a frame takes no hover (so no tooltip) until it takes the mouse
	local function run(name, ...)
		local fn = c:GetScript(name)
		if fn then fn(c, ...) end
	end
	pcall(f.HookScript, f, "OnEnter", function() run("OnEnter") end)
	pcall(f.HookScript, f, "OnLeave", function()
		run("OnLeave")
		T.PressUp(c)
	end)
	-- (the card's press look and click: T.PressDown does nothing more when the card's script did them already)
	safeScript(f, "OnMouseDown", function()
		run("OnMouseDown")
		T.PressDown(c)
	end)
	safeScript(f, "OnMouseUp", function(_, button)
		T.PressUp(c)
		-- only a release that is still over the card is a click (dragging off cancels it)
		if (button == "LeftButton" or button == "RightButton") and c:IsMouseOver() then c:Click(button) end
	end)
end

-- (design 2) the Founder badge after a founder's name: gold words in a thin gold outline (T.Badge), nothing that
-- glows, sweeps or breathes. Made once per row, shown only while the row shows a founder; cardMarks places it.
local function creatorLook(c, on)
	if on and not c.royal then
		local chip = T.Badge(c, W.L["Founder"], "gold")
		overCard(chip, c)
		T.Tip(chip, W.L["Wuber founder"], W.L["The people who made Wuber. Rides with them are the real deal."])
		c.royal = { chip = chip }
	end
	if c.royal then flip(c.royal.chip, on) end
end

-- (2.9.1 Part G) VIG gold row/header styling: derived from the active theme's gold family with a WCAG luminance
-- safety floor so every skin (Classic, all 9 living skins with Glass 0/20/40, Daylight Deluxe, Colorblind safe, and
-- static themes) keeps >= 4.5:1 contrast. Fully static (no flashing, no sparkles, still in Reduce motion).
local function vigIsColorblind()
	return type(T.Skins) == "table" and type(T.Skins.IsColorblind) == "function" and T.Skins.IsColorblind() == true
end

local function vigChan(v)
	if v <= 0.03928 then return v / 12.92 end
	return ((v + 0.055) / 1.055) ^ 2.4
end
local function vigLum(rgb)
	return 0.2126 * vigChan(rgb[1]) + 0.7152 * vigChan(rgb[2]) + 0.0722 * vigChan(rgb[3])
end
local function vigContrast(a, b)
	local l1, l2 = vigLum(a), vigLum(b)
	if l1 < l2 then l1, l2 = l2, l1 end
	return (l1 + 0.05) / (l2 + 0.05)
end
local function vigMix(bg, fg, a)
	return { bg[1] + (fg[1] - bg[1]) * a, bg[2] + (fg[2] - bg[2]) * a, bg[3] + (fg[3] - bg[3]) * a }
end
local function vigEnsure(fg, bg, minRatio)
	if vigContrast(fg, bg) >= minRatio then return fg end
	local target = vigLum(bg) > 0.5 and { 0, 0, 0 } or { 1, 1, 1 }
	local lo, hi = 0, 1
	for _ = 1, 12 do
		local mid = (lo + hi) * 0.5
		if vigContrast(vigMix(fg, target, mid), bg) >= minRatio then
			hi = mid
		else
			lo = mid
		end
	end
	local out = vigMix(fg, target, hi)
	return { out[1], out[2], out[3], fg[4] or 1 }
end

local function initialToken()
	return (type(T.IsLiving) == "function" and T.IsLiving()) and "white" or "accent"
end

local function setVigTextColor(fs, r, g, b, a, fallbackToken)
	if not fs then return end
	if fs.wuberVigOrigColor == nil then
		fs.wuberVigOrigColor = fs.wuberColor or fallbackToken
	end
	fs:SetTextColor(r, g, b, a or 1)
	fs.wuberColor = nil
end

local function restoreVigTextColor(fs, fallbackToken)
	if not fs then return end
	local tok = fs.wuberVigOrigColor or fallbackToken
	fs.wuberVigOrigColor = nil
	if tok then
		fs:SetTextColor(T.RGB(tok))
		fs.wuberColor = tok
	end
end

local function vigPalette(baseTok)
	local light = type(T.IsLight) == "function" and T.IsLight() == true
	local gr, gg, gb = T.RGB("gold")
	local lr, lg, lb = T.RGB("goldLight")
	if light then
		-- Light skins (Daylight Deluxe, Daylight, Parchment, Rose): warm sunlit cream-gold paper fill
		-- (brighter than panel so gold/amber/muted chips and text keep >= 4.5:1 even at Glass 40%).
		local cr, cg, cb = T.RGB("card")
		local pr, pg, pb = T.RGB("goldPress")
		local mr, mg, mb = T.RGB("muted")
		local fill = { cr + (1.0 - cr) * 0.25, cg + (0.94 - cg) * 0.25, cb + (0.68 - cb) * 0.25, 0.96 }
		local title = vigEnsure({ pr, pg, pb, 1 }, fill, 5.0)
		local sub = vigEnsure({ pr + (mr - pr) * 0.28, pg + (mg - pg) * 0.28, pb + (mb - pb) * 0.28, 1 }, fill, 5.0)
		local price = vigEnsure({ pr, pg, pb, 1 }, fill, 5.0)
		return {
			light = true,
			fill = fill,
			frame = { gr, gg, gb, 0.90 },
			frameIn = { gr, gg, gb, 0.35 },
			title = title,
			sub = sub,
			price = price,
			disc = { gr, gg, gb, 0.20 },
			chipTok = "goldPress",
			whTok = "goldPress",
		}
	end
	-- Dark skins (Classic, all dark living skins, Colorblind safe, dark static themes):
	-- Warm dark gold-tinted fill over the dark surface, crisp Wuber gold rounded frame, and gold-on-dark text.
	local br, bg, bb = T.RGB(baseTok or "panel")
	local wr, wg, wb = T.RGB("white")
	local bLum = 0.2126 * br + 0.7152 * bg + 0.0722 * bb
	local sr, sg, sb = br * 0.55 + bLum * 0.45, bg * 0.55 + bLum * 0.45, bb * 0.55 + bLum * 0.45
	local k = 0.14
	local fill = { sr + (gr - sr) * k, sg + (gg - sg) * k, sb + (gb - sb) * k, 0.90 }
	local title = vigEnsure({ lr, lg, lb, 1 }, fill, 5.0)
	local sub = vigEnsure({ lr + (wr - lr) * 0.30, lg + (wg - lg) * 0.30, lb + (wb - lb) * 0.30, 1 }, fill, 5.0)
	local price = vigEnsure({ gr, gg, gb, 1 }, fill, 5.0)
	return {
		light = false,
		fill = fill,
		frame = { gr, gg, gb, 0.95 },
		frameIn = { gr, gg, gb, 0.42 },
		title = title,
		sub = sub,
		price = price,
		disc = { gr, gg, gb, 0.22 },
		chipTok = "amber",
		whTok = "gold",
	}
end

local function makeRoundedEdge(frame, col, layer, sub, out)
	local e = T.Rounded(frame, col, T.CORNER.radius, layer, sub, out)
	for _, t in pairs(e.parts) do t:SetTexture(T.MEDIA .. "rounded_edge") end
	return e
end

local function applyVigSurface(frame, on, opts)
	if not frame then return end
	on = on and true or false
	opts = opts or frame.vigOpts or {}
	frame.vigOpts = opts
	local theme = T.activeTheme or "classic"
	local cb = vigIsColorblind()
	if frame.vigStateOn == on and (not on or (frame.vigTheme == theme and frame.vigCB == cb)) then return end
	if not on and not frame.vigEverOn then
		frame.vigStateOn = false
		return
	end
	frame.vigStateOn, frame.vigTheme, frame.vigCB = on, theme, cb
	frame.vigOn = on
	if on then
		frame.vigEverOn = true
		local pal = vigPalette(opts.base)
		if not frame.vigFill then
			frame.vigFill = T.Rounded(frame, pal.fill, T.CORNER.radius, "BACKGROUND", opts.fillSub or 0)
			if type(T.Glass) == "function" then T.Glass(frame.vigFill) end
			frame.vigEdgeIn = makeRoundedEdge(frame, pal.frameIn, "ARTWORK", 1, -1)
			frame.vigEdge = makeRoundedEdge(frame, pal.frame, "ARTWORK", 2, 0)
			if type(T.OnTheme) == "function" then
				frame.vigThemeKey = {}
				T.OnTheme(frame.vigThemeKey, function()
					if frame.vigOn then
						frame.vigStateOn = nil
						applyVigSurface(frame, true, frame.vigOpts)
					end
				end)
			end
		end
		frame.vigFill:SetColor(pal.fill, pal.fill[4])
		frame.vigFill:SetShown(true)
		frame.vigEdgeIn:SetColor(pal.frameIn, pal.frameIn[4])
		frame.vigEdgeIn:SetShown(true)
		frame.vigEdge:SetColor(pal.frame, pal.frame[4])
		frame.vigEdge:SetShown(true)
		setVigTextColor(opts.title, pal.title[1], pal.title[2], pal.title[3], pal.title[4], "white")
		if opts.subs then
			for i = 1, #opts.subs do
				setVigTextColor(opts.subs[i], pal.sub[1], pal.sub[2], pal.sub[3], pal.sub[4], "muted")
			end
		end
		if opts.sub then setVigTextColor(opts.sub, pal.sub[1], pal.sub[2], pal.sub[3], pal.sub[4], "muted") end
		if opts.note then setVigTextColor(opts.note, pal.sub[1], pal.sub[2], pal.sub[3], pal.sub[4], "muted") end
		if opts.disc then opts.disc:SetVertexColor(pal.disc[1], pal.disc[2], pal.disc[3], pal.disc[4]) end
		if opts.avatarInitial then setVigTextColor(opts.avatarInitial, pal.title[1], pal.title[2], pal.title[3], pal.title[4], "accent") end
		if opts.price then setVigTextColor(opts.price, pal.price[1], pal.price[2], pal.price[3], pal.price[4], "gold") end
		if frame.vig and frame.vig.chip and frame.vig.chipTok ~= pal.chipTok then
			frame.vig.chip:SetBadge(W.L["VIG"], pal.chipTok)
			frame.vig.chipTok = pal.chipTok
		end
		if frame.whChip and frame.whChip.cardUp then
			local whText = W.L["WUBER HOUR"]
			if frame.whChipTok ~= pal.whTok or frame.whChipText ~= whText then
				frame.whChip:SetBadge(whText, pal.whTok)
				frame.whChipTok, frame.whChipText = pal.whTok, whText
			end
		end
	else
		if frame.vigFill then frame.vigFill:SetShown(false) end
		if frame.vigEdgeIn then frame.vigEdgeIn:SetShown(false) end
		if frame.vigEdge then frame.vigEdge:SetShown(false) end
		restoreVigTextColor(opts.title, "white")
		if opts.subs then
			for i = 1, #opts.subs do
				restoreVigTextColor(opts.subs[i], "muted")
			end
		end
		if opts.sub then restoreVigTextColor(opts.sub, "muted") end
		if opts.note then restoreVigTextColor(opts.note, "muted") end
		if opts.disc then opts.disc:SetVertexColor(T.C.accent[1], T.C.accent[2], T.C.accent[3], 0.18) end
		if opts.avatarInitial then
			opts.avatarInitial.wuberVigOrigColor = nil
			local tok = initialToken()
			opts.avatarInitial.wuberColor = tok
			opts.avatarInitial:SetTextColor(T.RGB(tok))
		end
		if opts.price then restoreVigTextColor(opts.price, "gold") end
		if frame.vig and frame.vig.chip and frame.vig.chipTok ~= "amber" then
			frame.vig.chip:SetBadge(W.L["VIG"], "amber")
			frame.vig.chipTok = "amber"
		end
		if frame.whChip and frame.whChip.cardUp and frame.whChipTok ~= "gold" then
			local whText = W.L["WUBER HOUR"]
			frame.whChip:SetBadge(whText, "gold")
			frame.whChipTok, frame.whChipText = "gold", whText
		end
	end
end

local function vigLook(c, on, vigGold)
	on = on and true or false
	local chipTok = (vigGold and type(T.IsLight) == "function" and T.IsLight() == true) and "goldPress" or "amber"
	if on and not c.vig then
		local chip = T.Badge(c, W.L["VIG"], chipTok)
		overCard(chip, c)
		T.Tip(chip, W.L["VIG"], W.L["Very Important Geezer"])
		c.vig = { chip = chip, chipTok = chipTok }
	elseif on and c.vig and c.vig.chipTok ~= chipTok then
		c.vig.chip:SetBadge(W.L["VIG"], chipTok)
		c.vig.chipTok = chipTok
	end
	if c.vig then flip(c.vig.chip, on) end
end

-- (2.4 / 2.9.2) the driver's verified summon rank chip: plain grey T.Badge for rungs 1..8, gold chip + gold name for top ranks (rung >= 9, 5,000+)
local function rankLook(c, rank)
	local n = N(rank)
	n = (n and n >= 1) and math.floor(n) or nil
	local title
	local rung
	if n and type(W.RankOf) == "function" then
		local r, t = W.RankOf(n)
		rung, title = r, t
	end
	local topRank = rung ~= nil and rung >= (W.TOP_RANK_RUNG or 9)
	local titleTone = topRank and "gold" or "white"
	if c.title and c.titleTone ~= titleTone then
		c.titleTone = titleTone
		c.title:SetTextColor(T.RGB(titleTone))
	end
	if not (n and title) then
		if c.rankChip and c.rankUp ~= false then c.rankUp = false c.rankChip:Hide() end
		c.rankTitle, c.rankTipBody, c.rankRung = nil, nil, nil
		return
	end
	c.rankRung = rung
	-- (the rank title is an English id from W.RANKS: translated only where drawn)
	title = W.L[title]
	local text = title .. " · " .. n
	local tone = topRank and "gold" or "muted"
	if not c.rankChip then
		local chip = T.Badge(c, text, tone)
		overCard(chip, c)
		T.Tip(chip, function() return c.rankTitle end, function() return c.rankTipBody end)
		c.rankChip = chip
	elseif c.rankText ~= text or c.rankTone ~= tone then
		c.rankChip:SetBadge(text, tone)
	end
	c.rankText = text
	c.rankTone = tone
	c.rankTitle = title
	c.rankTipBody = W.Plural(n, "%d verified summon. A summon is verified when a rider who asked through Wuber arrives by it.", "%d verified summons. A summon is verified when a rider who asked through Wuber arrives by it.")
	if c.rankUp ~= true then c.rankUp = true c.rankChip:Show() end -- (2.8.2) cardMarks reads c.rankUp, not IsShown
end

-- (2.6.0 look) the driver's title medal (FX.TitleEmblem, the title art of the Driver rank card) right after the name,
-- before the Founder and rank badges: only while the driver has a verified rank (rankLook's rung); a founder gets the
-- founder's crest. Made on first use per row (c.medal); it takes no mouse, so the row still takes the click.
local function medalLook(c, d)
	local FXm = W.FX
	local id = nil
	if c.rankRung and type(FXm) == "table" and type(FXm.TitleForRung) == "function" then
		id = FXm.TitleForRung(c.rankRung, d.creator and true or false)
	end
	if id and not c.medal and type(FXm.TitleEmblem) == "function" then
		c.medal = FXm.TitleEmblem(c, ROWK.medal, ROWK.medal)
	end
	if c.medal then
		-- (2.8.2) the same medal (title and gold) is not set again; c.medalUp is what the medal says after the last set
		if id then
			local gold = d.vig and not d.creator and true or false
			if c.medalId ~= id or c.medalGold ~= gold then
				c.medalId, c.medalGold = id, gold
				c.medal:SetTitle(id, gold)
				c.medalUp = c.medal:IsShown() and true or false
			end
		elseif c.medalUp ~= false then
			c.medalId, c.medalGold, c.medalUp = nil, nil, false
			c.medal:Hide()
		end
	end
end

-- (2.9.0) GLOW UP: the driver's tier badge (c.glow, 18 px, UI.GlowBadgeFrame) right after the name's medal; one tooltip
-- line, no word on the row. Made on first use per row; overCard: hover shows its tip, a click is the row's. Absent for an
-- older driver, a driver who switched it off, a hidden one or a row not heard first-hand. The list's order, "For You"
-- and every sort never read it.
local function glowLook(c, d)
	local tier = type(UI.GlowBadgeTier) == "function" and UI.GlowBadgeTier(d.key) or nil
	if tier and not c.glow and type(UI.GlowBadgeFrame) == "function" then
		c.glow = UI.GlowBadgeFrame(c, ROWK.medal)
		overCard(c.glow, c)
		-- (overCard's hover runs the row's own, which shows the row's tooltip: the badge's one line shows again after it)
		pcall(c.glow.HookScript, c.glow, "OnEnter", function(self)
			self.wuberTipShown = true
			T.RefreshTip(self)
		end)
	end
	if c.glow then c.glow:SetTier(tier) end
end

-- A driver in the list (design 2, item 10): one ROW of the drivers' card. parent: the T.RowGroup the row joins
-- (Home's s.rows); a plain frame gets a one-row card of its own at its top left.
local function buildCard(parent)
	local group = parent
	if type(parent) ~= "table" or type(parent.Row) ~= "function" then
		group = T.FlatCard(T.RowGroup(parent, INNER)) -- (2.6.0 look) flat on the sheet, a 1 px line edge
		group:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		group:SetFrameLevel(parent:GetFrameLevel() + 3)
	end
	local av = CreateFrame("Frame", nil, group)
	av:SetSize(T.ROW.disc, T.ROW.disc)
	av.disc = T.Circle(av, T.ROW.disc, { T.C.accent[1], T.C.accent[2], T.C.accent[3], 0.18 }, "ARTWORK")
	av.disc:SetPoint("CENTER", av, "CENTER")
	av.initial = T.Text(av, ROWK.initial, "accent", "CENTER", "bold")
	av.initial:SetPoint("CENTER", av, "CENTER", 0, 0)
	-- (2.9.1 RC) a living skin's accent on its own 18% disc stays under 4.5:1 (and the row's Glass shows the sheet's
	-- drifting layers through it): there the letter takes the words' own colour; the other looks keep the accent letter
	local function initialColour()
		if av.initial.wuberVigOrigColor ~= nil then return end
		local tok = initialToken()
		av.initial.wuberColor = tok
		av.initial:SetTextColor(T.RGB(tok))
	end
	initialColour()
	if type(T.OnTheme) == "function" then T.OnTheme(av.initial, initialColour) end
	local c = group:Row({ avatar = av, right = "price", value = "", onClick = function() end, tip = false })
	-- the right end: [shield] price, heart, chevron (the row's own holder, widened by fillCard)
	local holder = c.rightFrame
	c.price = c.value
	if c.valueRaw then c.price.SetText = c.valueRaw end -- (cardMarks owns rightW/rightFrame; T.RefreshOne must not clobber them via Row:SetValue)
	c.chevron = T.Icon(holder, "chevron", ROWK.chev, "offText", "OVERLAY")
	c.chevron:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	c.heart = heartButton(holder, 13)
	c.heart:SetPoint("RIGHT", holder, "RIGHT", -(ROWK.chev + ROWK.gap), 0)
	c.price:ClearAllPoints()
	c.price:SetPoint("RIGHT", c.heart, "LEFT", -ROWK.price, 0)
	c.bg = c.fill
	c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	safeScript(c, "OnClick", function(self, button)
		if not self.key then return end
		if button == "RightButton" then
			if W.Advanced() then showCardMenu(self) end
			return
		end
		if self.disabled then
			UI.Toast(W.Lf("%s has paused for now", self.short or W.L["This driver"]), "info")
			return
		end
		UI.Show("confirm", self.key)
	end)
	T.Tip(c, function(self)
		local d = self.view
		if not d then return nil end
		return d.service
	end, function(self)
		local d = self.view
		if not d then return nil end
		local lines = W.Lf("%s summons you to %s for %s.", d.who or d.name, W.PlaceLabel(d.dest), money(d.price))
		if d.summoner then lines = W.Lf("%s runs it; %s (a Warlock) summons you to %s for %s. You pay %s.", d.who or d.name, d.summoner, W.PlaceLabel(d.dest), money(d.price), d.summoner) end
		-- (design 2) the crown after the name is gone: its words are here
		if d.creator then lines = lines .. W.L[" A Wuber founder. Wuber was made by this driver's team."] end
		local look = T.PioneerLook(d.key) -- the shipped list only; a founder: none
		if look then lines = lines .. " " .. (T.PioneerTip(d.key, look) or T.PIONEER[look].tip) .. "." end
		if d.vig then lines = lines .. " " .. W.L["Very Important Geezer"] .. "." end
		local LB = W.Mod("UI.Rider.ListBar")
		local noteOf = LB and LB.NoteOf
		local note = noteOf and noteOf(d)
		if note then lines = lines .. W.Lf(" Note: %s", note) end
		if self.updated then lines = lines .. " " .. self.updated .. "." end
		if self.disabled then return lines .. W.L[" Paused for now."] end
		return lines .. (W.Advanced() and W.L[" Click to book. Right-click to favourite or hide."] or W.L[" Click to book."])
	end)
	return c
end

-- the first letter of a name (whole, also when it is more than one byte), in capitals when plain
local function initialOf(name)
	local ch = tostring(name or ""):match("^[%z\1-\127\194-\244][\128-\191]*") or ""
	if ch == "" then return "?" end
	return #ch == 1 and ch:upper() or ch
end

-- (design 2) The driver's picture and the Founder badge. The picture is the driver's own badge when they have one
-- (W.BADGES id, the still icon, made once per row and id), else their initial on the violet-soft disc. No crown and
-- no Pioneer emblem after the name any more (the row's tooltip says both). The title medal (medalLook), then the
-- Founder badge and the rank chip sit after the name when they fit on the name's line, else under the words (the row
-- grows; nothing is cut).
local function cardMarks(c, d)
	local av = c.avatar
	local id = d.badge
	local gold = d.vig and not d.creator
	local mkey = id and (id .. (gold and "_gold" or "")) or nil
	if mkey and mkey ~= c.badgeId then
		if c.mark then c.mark:Hide() end
		c.markAt = nil
		c.marks = c.marks or {}
		c.mark = c.marks[mkey] or T.DriverBadge(av, id, T.ROW.disc, true, gold)
		c.marks[mkey] = c.mark
		c.badgeId = mkey
	elseif not mkey and c.mark then
		c.mark:Hide()
		c.markAt = nil
		c.badgeId = nil
	end
	-- (r54 B) a founder with no badge picked: the crown stands in the picture, not the initial
	local crown = d.creator and id == nil
	if crown and not c.crownMark then
		c.crownMark = T.Icon(av, "crown", T.ROW.disc - 8, "gold", "OVERLAY")
		c.crownMark:SetPoint("CENTER", av, "CENTER")
	end
	if c.crownMark then flip(c.crownMark, crown) end
	-- a VIG (not founder) with no badge picked: the gold crown's rest frame stands in the disc
	local vigCrown = gold and id == nil
	if vigCrown and not c.vigCrownMark then
		local t = av:CreateTexture(nil, "OVERLAY")
		t:SetSize(T.ROW.disc - 4, T.ROW.disc - 4)
		t:SetPoint("CENTER", av, "CENTER")
		t:SetTexture(T.MEDIA .. "fx\\crown_gold")
		t:SetTexCoord(2 / 512, 62 / 512, 2 / 256, 62 / 256)
		c.vigCrownMark = t
	end
	if c.vigCrownMark then flip(c.vigCrownMark, vigCrown) end
	local has = id ~= nil and c.mark ~= nil
	if has and c.markAt ~= c.mark then -- placed and shown once per badge: the picture's centre never moves
		c.mark:ClearAllPoints()
		c.mark:SetPoint("CENTER", av, "CENTER")
		c.mark:Show()
		c.markAt = c.mark
	end
	flip(av.disc, not has)
	flip(av.initial, not has and not crown and not vigCrown)
	local initial = initialOf((S(d.name) and W.ShowName(S(d.name), "driver", "as")) or (S(d.service) and W.ShowService(S(d.service), S(d.name))) or d.who)
	if av.initialShown ~= initial then
		av.initialShown = initial
		av.initial:SetText(initial)
	end
	if c.crown then c.crown:Hide() end
	if c.pioneer then c.pioneer:Hide() end
	-- The right end. The price and the heart sit on the name's line when the name (and the Founder badge) leave them
	-- room there: the second line then runs under them, up to the chevron. A name too long for that keeps its own
	-- column: the price, the heart and the chevron stand together at the row's middle, as wide as they are.
	local chip = (d.creator and c.royal and c.royal.chip) or nil
	local vchip = (d.vig and c.vig and c.vig.chip) or nil
	local rchip = (c.rankChip and c.rankUp == true) and c.rankChip or nil
	-- (2.9.1) WUBER HOUR badge on Rider list rows
	local whchip
	if d.wuberHour == true then
		local whText = W.L["WUBER HOUR"]
		local vigGold = d.vig == true and not d.creator
		local whTok = (vigGold and type(T.IsLight) == "function" and T.IsLight() == true) and "goldPress" or "gold"
		if not c.whChip then
			c.whChip = T.Badge(c, whText, whTok)
			c.whChipTok, c.whChipText = whTok, whText
		elseif c.whChipTok ~= whTok or c.whChipText ~= whText then
			c.whChip:SetBadge(whText, whTok)
			c.whChipTok, c.whChipText = whTok, whText
		end
		flip(c.whChip, true)
		whchip = c.whChip
	elseif c.whChip then
		flip(c.whChip, false)
	end
	local medal = (c.medal and c.medalUp == true) and c.medal or nil
	local glow = (c.glow and c.glow:IsShown()) and c.glow or nil -- (2.9.0) the GLOW UP badge, after the medal
	local mw = (medal and ROWK.medal + ROWK.gap or 0) + (glow and ROWK.medal + ROWK.gap or 0)
	local block = c.blockW or 0 -- [shield] price, heart
	-- (the game's own width of the name, in the client's font: Inter's table is too narrow for non-English and stretched widths)
	local tw = math.ceil((N(T.MeasureText(c.titleText, T.ROW.title, "bold")) or 0) * 1.04)
	local fitPx = c.title and c.title.wuberPx or T.ROW.title
	if c.titleFitText ~= c.titleText or c.titleFitPx ~= fitPx or c.titleFitScale ~= T.SCALE or c.titleFitPoppins ~= T.poppins then
		c.titleFitText, c.titleFitPx, c.titleFitScale, c.titleFitPoppins = c.titleText, fitPx, T.SCALE, T.poppins
		-- (2.9.1) T.FitWidth already reflects the game's actual rendered width; only non-Inter fonts add an extra 4% pad
		local fitScale = T.poppins == false and 1.04 or 1
		c.titleFitW = math.ceil((N(T.FitWidth(c.title, c.titleText, T.ROW.title, "bold")) or 0) / T.FIT.margin * fitScale)
	end
	tw = math.max(tw, c.titleFitW or 0)
	local cw = chip and (N(chip:GetWidth()) or 60) + ROWK.gap or 0
	local vw = vchip and (N(vchip:GetWidth()) or 40) + ROWK.gap or 0
	local rw = rchip and (N(rchip:GetWidth()) or 60) + ROWK.gap or 0
	local whw = whchip and (N(whchip:GetWidth()) or 76) + ROWK.gap or 0
	local function roomFor(rightW) return math.max(40, c.group.width - c.textX - (rightW + T.ROW.gap) - T.ROW.pad) end
	local roomA = roomFor(ROWK.chev)
	local onLine = tw + mw + ROWK.lead + block <= roomA -- (the medal stays with the name)
	-- (#236) the name's longest word is one piece (the row wraps at spaces only): when the price's column would leave it
	-- less room than it needs, the price and the heart go under the words (the row grows) and the name gets the row
	local colRoom = roomFor(block + ROWK.gap + ROWK.chev)
	local longW = 0
	for word in c.titleText:gmatch("%S+") do
		local ww = N(T.MeasureText(word, T.ROW.title, "bold")) or 0
		if T.poppins == false then ww = math.max(ww, (N(T.FitWidth(c.title, word, T.ROW.title, "bold")) or 0) / T.FIT.margin) end
		longW = math.max(longW, ww)
	end
	if T.poppins == false and not onLine and c.subText and c.subText ~= "" then
		for word in c.subText:gmatch("%S+") do
			local ww = N(T.MeasureText(word, T.ROW.sub, "regular")) or 0
			ww = math.max(ww, (N(T.FitWidth(c.sub, word, T.ROW.sub, "regular")) or 0) / T.FIT.margin)
			longW = math.max(longW, ww)
		end
	end
	local stack = not onLine and math.ceil(longW * 1.07) > colRoom
	c.priceOnLine = onLine
	c.priceStacked = stack
	c.rightW = (onLine or stack) and ROWK.chev or (block + ROWK.gap + ROWK.chev)
	if c.rightWSet ~= c.rightW then -- (2.8.2) the holder's width is written when it changes (Forms writes this same width)
		c.rightWSet = c.rightW
		c.rightFrame:SetWidth(c.rightW)
	end
	local pbox = nil
	if stack then
		pbox = c.priceBox
		if not pbox then
			pbox = CreateFrame("Frame", nil, c)
			c.priceBox = pbox
		end
		if pbox.boxW ~= block then pbox.boxW = block pbox:SetSize(block, ROWK.heart) end
		flip(pbox, true)
		T.PlaceOnce(c.heart, "RIGHT", pbox, "RIGHT", 0, 0)
	elseif onLine then
		T.PlaceOnce(c.heart, "RIGHT", c.title, "LEFT", roomA, 0)
	else
		T.PlaceOnce(c.heart, "RIGHT", c.rightFrame, "RIGHT", -(ROWK.chev + ROWK.gap), 0)
	end
	if not stack and c.priceBox then flip(c.priceBox, false) end
	local prevBelow = c.below
	c.below = nil
	local avail = roomFor(c.rightW) - (onLine and (ROWK.lead + block) or 0)
	local used = tw
	local chipBelow, vchipBelow, rchipBelow, whBelow, medalBelow = false, false, false, false, false
	-- (2.8.2) a mark that stands on the name's line is anchored by put (written once); one that goes under the words is
	-- anchored in the box below (put again) or, when it is alone down there, by the card's layout
	-- (2.9.0) the medal and the GLOW UP badge go together: on the name's line, or both under the words
	if medal or glow then
		if used + mw <= avail then
			if medal then
				put(c, medal, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
				used = used + ROWK.medal + ROWK.gap
			end
			if glow then
				put(c, glow, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
				used = used + ROWK.medal + ROWK.gap
			end
		else
			medalBelow = true
		end
	end
	if chip then
		if not medalBelow and used + cw <= avail then
			put(c, chip, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
			used = used + cw
		else
			chipBelow = true
		end
	end
	if vchip then
		if not medalBelow and not chipBelow and used + vw <= avail then
			if chip then
				put(c, vchip, "LEFT", chip, "RIGHT", ROWK.gap, 0)
			else
				put(c, vchip, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
			end
			used = used + vw
		else
			vchipBelow = true
		end
	end
	if rchip then
		if not chipBelow and not vchipBelow and not medalBelow and used + rw <= avail then
			if vchip then
				put(c, rchip, "LEFT", vchip, "RIGHT", ROWK.gap, 0)
			elseif chip then
				put(c, rchip, "LEFT", chip, "RIGHT", ROWK.gap, 0)
			else
				put(c, rchip, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
			end
			used = used + rw
		else
			rchipBelow = true
		end
	end
	if whchip then
		if not chipBelow and not vchipBelow and not rchipBelow and not medalBelow and used + whw <= avail then
			if rchip then
				put(c, whchip, "LEFT", rchip, "RIGHT", ROWK.gap, 0)
			elseif vchip then
				put(c, whchip, "LEFT", vchip, "RIGHT", ROWK.gap, 0)
			elseif chip then
				put(c, whchip, "LEFT", chip, "RIGHT", ROWK.gap, 0)
			else
				put(c, whchip, "LEFT", c.title, "LEFT", used + ROWK.gap, 0)
			end
		else
			whBelow = true
		end
	end
	local items, boxOn = {}, false
	if medalBelow and medal then items[#items + 1] = medal end
	if medalBelow and glow then items[#items + 1] = glow end
	if chipBelow then items[#items + 1] = chip end
	if vchipBelow then items[#items + 1] = vchip end
	if rchipBelow then items[#items + 1] = rchip end
	if whBelow then items[#items + 1] = whchip end
	if pbox then items[#items + 1] = pbox end
	if #items >= 2 then
		local box = c.belowBox
		if not box then
			box = CreateFrame("Frame", nil, c)
			c.belowBox = box
		end
		local maxW = roomFor(c.rightW)
		-- (2.8.2) each part's width is read once (it was read twice), its height once
		local ws, total = {}, 0
		for i, it in ipairs(items) do
			ws[i] = N(it:GetWidth()) or 60
			total = total + ws[i] + (i > 1 and ROWK.gap or 0)
		end
		local side = total <= maxW
		local prev = items[1]
		put(c, prev, "TOPLEFT", box, "TOPLEFT", 0, 0)
		local bw, bh = ws[1], N(prev:GetHeight()) or 18
		for i = 2, #items do
			local it = items[i]
			local ih = N(it:GetHeight()) or 18
			if side then
				put(c, it, "LEFT", prev, "RIGHT", ROWK.gap, 0)
				bw, bh = bw + ROWK.gap + ws[i], math.max(bh, ih)
			else
				put(c, it, "TOPLEFT", prev, "BOTTOMLEFT", 0, -4)
				bw, bh = math.max(bw, ws[i]), bh + 4 + ih
			end
			prev = it
		end
		if box.boxW ~= bw or box.boxH ~= bh then box.boxW, box.boxH = bw, bh box:SetSize(bw, bh) end
		boxOn = true
		c.below = box
	elseif #items == 1 then
		-- alone under the words: the card's layout anchors it, so what put wrote is forgotten (and cleared once)
		local it = items[1]
		if c.anch and c.anch[it] then
			c.anch[it] = nil
			it:ClearAllPoints()
		elseif prevBelow ~= it then
			it:ClearAllPoints()
		end
		c.below = it
	end
	-- (2.9.1) a recycled card switching c.below between two equal-height frames (e.g. rankChip -> belowBox)
	-- must drop any stale anchor on the incoming frame so rowLayout always places it at the current row height
	if boxOn and prevBelow ~= c.below then c.below:ClearAllPoints() end
	if c.belowBox then flip(c.belowBox, boxOn) end
end

-- PvP near the summon spot: the driver's beacon (D field 18, kept by Net on the
-- driver as danger = level 0..2 and dangerAt = GetTime() of the fight; also read: dangerSecs, or
-- the raw "level:seconds") or, during a ride, the live tracker's G. Returns level (0 when unknown), seconds since (or nil).
function UI.DangerOf(d)
	local raw = type(d) == "table" and (d.raw or d) or nil
	if type(raw) ~= "table" then return 0, nil end
	local level, secs = raw.danger, N(raw.dangerSecs)
	-- the time of the fight wins over the age as sent, so the age keeps growing after the beacon came
	if N(raw.dangerAt) then secs = math.max(0, now() - N(raw.dangerAt)) end
	if type(level) == "string" then
		local l, s2 = level:match("^(%d)[:]?(%d*)")
		level, secs = tonumber(l), secs or tonumber(s2)
	end
	level = N(level) or 0
	level = math.max(0, math.min(2, math.floor(level)))
	return level, secs
end

-- The warning's words: head, body ("Danger at the landing spot", "Anita's crew fought enemy players 2 min ago. You
-- may land in a fight."); nil at level 0. Never a block, only a warning.
function UI.DangerLine(level, secs, who)
	level = N(level) or 0
	if level < 1 then return nil end
	if level >= 2 then
		local body
		if who then
			if not secs then body = W.Lf("%s's crew fought enemy players recently. You may land in a fight.", who)
			elseif secs < 60 then body = W.Lf("%s's crew fought enemy players just now. You may land in a fight.", who)
			else body = W.Lf("%s's crew fought enemy players %s ago. You may land in a fight.", who, W.UI.Duration(secs)) end
		elseif not secs then body = W.L["The crew fought enemy players recently. You may land in a fight."]
		elseif secs < 60 then body = W.L["The crew fought enemy players just now. You may land in a fight."]
		else body = W.Lf("The crew fought enemy players %s ago. You may land in a fight.", W.UI.Duration(secs)) end
		return W.L["Danger at the landing spot"], body
	end
	return W.L["Danger at the landing spot"], W.L["Enemy players were seen near the summon spot."]
end

-- the shield and the word "Danger" on a card whose summon spot is hot: amber for enemies seen, red for a fight
-- (made the first time it is needed)
local function shieldChip(c, level)
	local key = level < 1 and 0 or level
	if c.shieldLevel == key and (key == 0 or c.shield) then return end -- same look as the last paint: leave it
	c.shieldLevel = key
	if level < 1 then
		if c.shield then c.shield:Hide() end
		return
	end
	if not c.shield then
		local sh = CreateFrame("Frame", nil, c)
		sh.icon = T.Icon(sh, "shield", 16, "red", "ARTWORK")
		sh.icon:SetPoint("LEFT", sh, "LEFT", 1, 0)
		sh.word = T.Text(sh, "sub", "red", "LEFT", "bold")
		sh.word:SetPoint("LEFT", sh.icon, "RIGHT", 4, 0)
		sh.word:SetText(W.L["Danger"])
		-- the frame is as wide as the word in the client's own font
		local ww = math.ceil(math.max(N(T.MeasureText(W.L["Danger"], "sub", "bold")) or 0, N(sh.word:GetStringWidth()) or 0) * 1.04) + 2
		sh.word:SetWidth(ww)
		sh:SetSize(21 + ww, 18)
		c.shieldW = 21 + ww -- (2.8.2) the size never changes: fillCard reads this, not GetWidth
		overCard(sh, c) -- takes the mouse for its tooltip, passes hover and clicks to the card
		T.Tip(sh, W.L["Danger at the landing spot"], function()
			local _, body = UI.DangerLine(c.dangerLevel, c.dangerSecs, c.short)
			return body
		end)
		c.shield = sh
	end
	local tone = level >= 2 and "red" or "amber"
	c.shield.icon:SetVertexColor(T.RGB(tone))
	c.shield.word:SetTextColor(T.RGB(tone))
	c.shield:ClearAllPoints()
	c.shield:SetPoint("RIGHT", c.price, "LEFT", -6, 0)
	c.shield:Show()
end

local function helpersText(d)
	if not d.team then return nil end -- (crew unknown: say nothing)
	if d.team >= 3 then return W.L["No clickers needed"] end
	if d.onCall then return nil end
	local n = 3 - d.team
	return W.Plural(n, "Bring %d clicker", "Bring %d clickers")
end

local function chipFor(d)
	if d.state == "open" then
		if d.ahead and d.ahead >= 1 then return W.Lf("%d ahead of you", d.ahead), "muted" end
		return W.LC("driver state", "Open"), "glow"
	end
	if d.state == "busy" then
		if d.onCall and (tonumber(d.team) or 3) < 3 then return W.L["Busy · crew on call: a short extra wait"], "muted" end
		if d.queue and d.queue > 0 then return W.Lf("Busy · %s waiting", d.queue), "muted" end
		-- (status truth) no queue heard (a row told by another player's list): no wait is promised
		if d.queue == nil then return W.L["Busy"], "muted" end
		return W.L["Busy · about 2 min"], "muted"
	end
	return W.L["Paused"], "off"
end

-- (FEAT-01 b) A driver's usual summon, said: "about 45 sec", "about 2 min" (the Fly or summon card's words and
-- rounding: seconds under a minute, else UI.Duration), only for a driver who is open with nobody waiting (queue 0)
-- whose advert carries their average (d.avgSummon, D field 21: 3+ counted rides). nil in every other case.
local function usualSummon(d)
	if type(d) ~= "table" or d.state ~= "open" or N(d.queue) ~= 0 or (N(d.ahead) or 0) > 0 then return nil end
	local avg = N(d.avgSummon)
	if not avg or avg < 10 or avg > 900 then return nil end
	local wait = UI.SummonWait(d)
	if wait < 60 then return W.Lf("about %d sec", math.floor(wait + 0.5)) end
	return W.Lf("about %s", UI.Duration(wait))
end

local function updatedText(d)
	if not d.heard then return "" end
	return W.Lf("Updated %s", W.Ago(now() - d.heard))
end

-- (driver list) "heard 2 min ago" for a driver not heard for more than 130 s (more than one missed beacon: beacons
-- come every 60 s, give or take 10); nil while the driver is fresh
local QUIET_AFTER = 130
local function heardText(d)
	if type(d) ~= "table" or not N(d.heard) then return nil end
	local age = now() - d.heard
	if age <= QUIET_AFTER then return nil end
	return W.Lf("heard %s", W.Ago(age))
end

-- (design 2) Fills a driver row. The state words that sat beside the heart ("Busy · 3 waiting", "Group full",
-- "Usually about 45 sec", "Paused") join the second line as plain words (c.stateText keeps them alone); the row
-- wraps and grows, nothing is cut or shrunk. hold: the caller lays the group out itself (Home: once for all rows).
local function fillCard(c, d, glow, hold)
	c.key, c.short = d.key, d.short
	c.titleText = tostring(d.service or "")
	local state = nil
	if d.state ~= "open" or (d.ahead and d.ahead >= 1) then state = (chipFor(d)) end
	if d.seats == 0 then state = (state and (state .. " · ") or "") .. W.L["Group full"] end
	-- (FEAT-01 b) an open driver with nobody waiting who sends their average: "Usually about 45 sec"
	local usual = not state and usualSummon(d)
	if usual then state = W.Lf("Usually %s", usual) end
	c.stateText = state
	-- "To Undercity · No helpers"; who casts, when it isn't the driver
	-- (driver list) the driver's note follows the place (the row wraps and grows, nothing is cut); a driver not heard for
	-- 130 s says so at the end
	local LB = W.Mod("UI.Rider.ListBar")
	local noteOf = LB and LB.NoteOf
	local note = noteOf and noteOf(d)
	local quiet = heardText(d)
	c.quiet = quiet ~= nil
	local h = d.summoner and W.Lf("Summoned by %s", d.summoner) or helpersText(d)
	c.subText = W.Lf("To %s", W.PlaceLabel(d.dest)) .. (note and (" · " .. note) or "") .. (h and (" · " .. h) or "")
		.. (state and (" · " .. state) or "") .. (quiet and (" · " .. quiet) or "")
	-- (Group Finder) a driver the last search found listed there: the second line says where (it wraps, nothing is cut)
	local GF = W.GroupFinder
	local gz = GF and GF.ListedZone(d.key)
	if gz then
		c.subText = c.subText .. " · " .. string.format(GF.DRAFT_WORDS.card, W.PlaceLabel(gz))
	end
	-- (2.8.2) a driver whose guild rides are on the house, and we are in that guild: those words, never the gold
	local p = (type(W.GuildRideWith) == "function" and W.GuildRideWith(d)) and W.L["On the house (guild)"] or money(d.price)
	-- the row's own SetValue would stop at once (valueText already says p) and leave the price blank: write the words raw
	c.valueText = p
	local pw = math.ceil(N(T.MeasureText(p, T.ROW.title, "bold")) or 40) + 2
	if T.poppins == false then pw = math.max(pw, math.ceil((N(T.FitWidth(c.price, p, T.ROW.title, "bold")) or 0) / T.FIT.margin) + 2) end
	if c.priceShown ~= p or c.priceW ~= pw then -- the same price is not written again
		c.priceShown, c.priceW = p, pw
		c.valueRaw(c.price, p)
		c.price:SetWidth(pw)
	end
	c.disabled = d.state == "paused"
	c.heard = d.heard
	c.updated = d.heard and updatedText(d) or nil
	c.heart.key, c.heart.name = d.key, d.name
	c.heart:SetFav(isFav(d.key))
	c.glowLevel = glow or 0 -- (kept for callers: nothing glows)
	c.dangerLevel, c.dangerSecs = UI.DangerOf(d)
	shieldChip(c, c.dangerLevel)
	c.blockW = pw + ROWK.price + ROWK.heart + (c.dangerLevel >= 1 and c.shieldW + ROWK.shield or 0)
	local vigGold = d.vig == true and not d.creator
	creatorLook(c, d.creator)
	vigLook(c, d.vig, vigGold)
	rankLook(c, d.rank)
	medalLook(c, d)
	glowLook(c, d)
	cardMarks(c, d)
	if not c.vigOpts then
		c.vigOpts = {
			base = "panel", fillSub = 0,
			title = c.title, subs = { c.sub }, price = c.price,
			disc = c.avatar and c.avatar.disc,
			avatarInitial = c.avatar and c.avatar.initial,
		}
	end
	applyVigSurface(c, vigGold, c.vigOpts)
	local alpha = c.disabled and ROWK.paused or 1
	if c.alphaSet ~= alpha then -- (2.8.2) written when it changes; Home's fade-ins say so when they move it (c.alphaSet)
		c.alphaSet = alpha
		c:SetAlpha(alpha)
	end
	c.view = d
	if not hold then c.group:Layout() end
end

-- Whether a driver goes to that place, or to a town or dungeon of a zone searched.
local function goesTo(d, place)
	if W.SamePlace then
		local same = call(W.SamePlace, d.dest, place)
		if same == true or same == nil and d.dest:lower() == place:lower() then return true end
		return call(W.InZone, d.dest, place) == true
	end
	return d.dest:lower() == place:lower()
end

-- Whether a word of a driver's name or service begins with the typed text (4 letters or more: "tb" is only Thunder Bluff).
local function namedSo(d, text)
	local t = text and text:lower() or ""
	if #t < 4 then return false end
	return (" " .. d.name:lower()):find(" " .. t, 1, true) ~= nil or (" " .. d.service:lower()):find(" " .. t, 1, true) ~= nil
end

-- Whether a driver fits the search. A place searched: those who go there, nobody else.
local function matches(d, filter)
	if not filter then return true end
	if filter.place then return goesTo(d, filter.place) end
	local t = filter.text:lower()
	local dest, own = d.dest:lower():find(t, 1, true) ~= nil, W.PlaceBox(d.dest)
	if own ~= d.dest then -- the player's own language has a name for it: that one only, accents or not ("botin": Bahía del Botín)
		local plain = W.Mod("Core.Places").plainWords
		local typed = plain(filter.text)
		dest = typed ~= "" and plain(own):find(typed, 1, true) ~= nil
	end
	return dest or d.service:lower():find(t, 1, true) ~= nil
		or d.name:lower():find(t, 1, true) ~= nil
end

-- The drivers a search lists, and whether some are there by their name alone. The whole name of a place, or a short one ("tb"):
-- those who go there, nobody else. Text that may be either ("Gadget"): the drivers of that name too, and then the list is
-- called "Matching drivers", never "Drivers to Gadgetzan". A whole name nobody goes to lists nobody (and offers the bell).
local function found(all, filter)
	local list, byName = {}, false
	for _, d in ipairs(all) do if matches(d, filter) then list[#list + 1] = d end end
	if not (filter and filter.place) then return list, false end
	local text = filter.text or filter.place
	local whole = W.NormPlace(text) == W.NormPlace(filter.place) or text:lower() == tostring(W.PlaceLabel(filter.place)):lower()
		or W.PlaceTyped(text) == filter.place
	if whole then return list, false end
	for _, d in ipairs(all) do
		if not goesTo(d, filter.place) and namedSo(d, filter.text) then list[#list + 1] = d; byName = true end
	end
	return list, byName
end

-- The place typed into the box, on this character's side: what W.PlaceFromWords makes of the whole text (a typo too),
-- else the first of the places it could be.
local function typedPlace(text)
	if #text < 2 then return nil end
	if type(W.PlaceFromWords) ~= "function" then return call(W.FindPlace, text) end
	local place, choices = W.PlaceFromWords(text, true)
	return place or choices[1]
end

-- plain: text "/wuber <words>" could not tell a place from, searched as written until the player changes it.
local function applySearch(text, final, plain)
	text = S(text)
	if text then text = text:gsub("^%s+", ""):gsub("%s+$", "") end
	if plain then ui.searchPlain = text elseif text ~= ui.searchPlain then ui.searchPlain = nil end
	if not text or text == "" then
		ui.filter = nil
	else
		local place = ui.searchPlain == nil and typedPlace(text) or nil
		local name = type(place) == "table" and S(place.name) or nil
		ui.filter = name and { place = name, text = text } or { text = text }
		if final and name and W.db then W.db.lastDest = name end
	end
	ui.scrollTarget = 0
	UI.Refresh(true)
end

local function buildSearch(sheet)
	local box = CreateFrame("Frame", nil, sheet)
	local SEARCH_H = KitMod.SEARCH_H or 46 -- (2.8.1) 38: a bit less tall, the words and the clear button still fit
	box:SetSize(INNER, SEARCH_H)
	box:SetPoint("TOPLEFT", sheet, "TOPLEFT", PAD, -20)
	box.fill = T.PillFill(box, "card", SEARCH_H, "BACKGROUND", 1)
	if type(T.Glass) == "function" then T.Glass(box.fill) end
	box.icon = T.Icon(box, "search", 18, "white", "ARTWORK")
	box.icon:SetPoint("LEFT", box, "LEFT", 18, 0)
	local e = CreateFrame("EditBox", nil, box)
	e:SetPoint("TOPLEFT", box, "TOPLEFT", 46, 0)
	e:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -40, 0)
	e:SetAutoFocus(false)
	Try(e, "SetMaxLetters", 40)
	T.OwnFont(e)
	T.SetFont(e, "heading", "bold")
	Try(e, "SetTextColor", 1, 1, 1, 1)
	Try(e, "SetTextInsets", 0, 0, 0, 0)
	box.edit = e
	box.hint = T.Text(box, "heading", "white", "LEFT", "bold")
	box.hint:SetPoint("LEFT", box, "LEFT", 46, 0)
	box.hint:SetText(W.L["Where to?"])
	box.clear = T.RoundButton(box, "close", 26, "line")
	box.clear:SetPoint("RIGHT", box, "RIGHT", -10, 0)
	box.clear:Hide()
	local function hint()
		local t = S(e:GetText()) or ""
		setShown(box.hint, t == "" and not ui.searchFocus)
		setShown(box.clear, t ~= "")
	end
	box.Hint = hint
	safeScript(e, "OnEditFocusGained", function()
		ui.searchFocus = true
		box.fill:SetColor("hover")
		hint()
	end)
	safeScript(e, "OnEditFocusLost", function()
		ui.searchFocus = false
		box.fill:SetColor("card")
		hint()
	end)
	safeScript(e, "OnTextChanged", function(self)
		hint()
		applySearch(self:GetText(), false)
	end)
	safeScript(e, "OnEnterPressed", function(self)
		self:ClearFocus()
		ui.searchPlain = nil -- the player's own Enter: read it as a place again
		applySearch(self:GetText(), true)
		local f = ui.filter
		if f and f.place then
			if #found(UI.Drivers(), f) == 0 then UI.Toast(W.Lf("No drivers to %s right now", W.PlaceLabel(f.place)), "info") end
		elseif f then
			local any = false
			for _, d in ipairs(UI.Drivers()) do
				if matches(d, f) then any = true break end
			end
			if not any then UI.Toast(W.Lf("No place called %s", f.text), "warn") end
		end
	end)
	safeScript(e, "OnEscapePressed", function(self) self:ClearFocus() end)
	safeScript(box.clear, "OnClick", function()
		e:SetText("")
		e:ClearFocus()
		applySearch("", false)
	end)
	T.Tip(e, W.L["Where to?"], W.L["Type a place, like Undercity or Booty Bay. Only drivers who match are listed."])
	T.Tip(box.clear, W.L["Clear"], W.L["Clear the search and show every driver."])
	return box
end

-- (2.6.3 05a) "For you" suggestions on Ride home: server-day per-character dismissal (263-D10),
-- chip text formatting, Simple tile labels (263-D21), and the full-list/Advanced chip card.
local function forYouServerDay()
	local fn = rawget(_G, "GetServerTime")
	local ok, t = false, nil
	if type(fn) == "function" then ok, t = pcall(fn) end
	local sec = (ok and N(t)) or (type(time) == "function" and N(call(time)) or 0)
	return (type(date) == "function" and date("%Y%m%d", sec)) or "0"
end

local function forYouKey(it)
	return tostring(it.kind or "") .. ":" .. tostring(it.place or ""):lower()
end

local function isForYouDismissed(it, day)
	local c = type(W.Char) == "function" and call(W.Char) or nil
	local dis = type(c) == "table" and c.forYouDismissed or nil
	if type(dis) ~= "table" then return false end
	return dis[forYouKey(it)] == day
end

local function dismissForYou(it)
	if type(it) ~= "table" then return end
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) ~= "table" then return end
	local day = forYouServerDay()
	if type(c.forYouDismissed) ~= "table" then c.forYouDismissed = {} end
	for k, v in pairs(c.forYouDismissed) do
		if v ~= day then c.forYouDismissed[k] = nil end
	end
	c.forYouDismissed[forYouKey(it)] = day
	UI.Refresh(true)
end

local headingHooked = false
local function refreshIfHome(force)
	if ui.win and ui.win:IsShown() and ui.screen == "home" then UI.Refresh(force) end
end

local function ensureHeadingWatch()
	if headingHooked then return end
	if W.db and (W.db.suggestions == false or W.db.nextStop == false) then return end
	if not (ui.win and ui.win:IsShown()) then return end
	if type(W.Heading) == "table" and type(W.Heading.OnChange) == "function" then
		headingHooked = true
		W.Heading.OnChange(function() refreshIfHome(false) end)
	end
end

local function forYouMaxCopper()
	local g = tonumber(W.db and W.db.bookMaxGold)
	if not g or g ~= g then g = 10 end
	g = math.max(1, math.min(20, math.floor(g + 0.5)))
	return g * 10000
end

local function forYouBlocked()
	if W.db and (W.db.suggestions == false or W.db.nextStop == false) then return true end
	if type(W.Booking) ~= "table" or W.Booking.ON ~= true then return true end
	if W.net and W.net.cantSend then return true end
	if type(W.InCombat) == "function" and call(W.InCombat) == true then return true end
	local cl = rawget(_G, "InCombatLockdown")
	if type(cl) == "function" and W.Plain(call(cl)) == true then return true end
	if type(W.InInstance) == "function" and call(W.InInstance) == true then return true end
	local isi = rawget(_G, "IsInInstance")
	if type(isi) == "function" then
		local okI, inside, kind = pcall(isi)
		if okI then
			inside, kind = W.Plain(inside), W.Plain(kind)
			if inside == true or kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena" or kind == "scenario" then return true end
		end
	end
	local ir = rawget(_G, "IsInRaid")
	if type(ir) == "function" and W.Plain(call(ir)) == true then return true end
	local deadFn = rawget(_G, "UnitIsDeadOrGhost")
	if type(deadFn) == "function" and W.Plain(call(deadFn, "player")) == true then return true end
	local bs = type(W.Booking.State) == "function" and call(W.Booking.State) or nil
	if bs and bs.active then return true end
	if type(KitMod.rideActive) == "function" and call(KitMod.rideActive, KitMod.rideView()) == true then return true end
	local SI = rawget(_G, "C_SummonInfo")
	local stFn = type(SI) == "table" and SI.GetSummonConfirmTimeLeft or rawget(_G, "GetSummonConfirmTimeLeft")
	if (N(call(stFn)) or 0) > 0 then return true end
	if type(UI.RaidHere) == "function" and type(call(UI.RaidHere)) == "table" then return true end
	local DR = W.Drive
	if type(DR) == "table" then
		if type(DR.RaidHere) == "function" and type(call(DR.RaidHere)) == "table" then return true end
		if type(DR.IsOpen) == "function" and W.Plain(call(DR.IsOpen)) == true then return true end
		if type(DR.Selling) == "function" and W.Plain(call(DR.Selling)) == true then return true end
		if type(DR.RaidOn) == "function" and W.Plain(call(DR.RaidOn)) == true then return true end
	end
	return false
end

local function forYouVisible()
	if forYouBlocked() then return {} end
	ensureHeadingWatch()
	if type(W.ForYou) ~= "function" then return {} end
	local raw = call(W.ForYou)
	if type(raw) ~= "table" then return {} end
	local day, cap = forYouServerDay(), forYouMaxCopper()
	for i = 1, #raw do
		local it = raw[i]
		if type(it) == "table"
			and (it.kind == "next" or (it.kind == "handin" and it.next == true))
			and S(it.place)
			and type(it.driver) == "table"
			and (it.driver.state == nil or it.driver.state == "open")
			and (N(it.driver.price) or 0) <= cap
			and not (type(W.AlreadyAt) == "function" and call(W.AlreadyAt, it.place) == true)
			and not isForYouDismissed(it, day) then
			return { it }
		end
	end
	return {}
end

local function forYouTileTitle(it)
	return W.PlaceLabel(it.place)
end

local function forYouChipText(it)
	return W.Lf("Summon me to %s", W.PlaceLabel(it.place)) -- (wrapping Row)
end

local FOR_YOU_HIDE_TIP = W.LWords(function() return {
	title = W.L["Hide for today"], -- (Tip)
	body = W.L["Hides this suggestion until tomorrow's server reset."], -- (Tip)
} end)

local function buildForYou(content)
	local fy = T.FlatCard(T.RowGroup(content, INNER))
	fy:SetFrameLevel(content:GetFrameLevel() + 3)
	fy.chips = {}
	local r = fy:Row({
		title = "",
		onClick = function(self)
			local it = self.item
			if not it or not S(it.place) or type(it.driver) ~= "table" then return end
			UI.Show("place", it.place)
		end,
		tip = false,
	})
	T.Tip(r, function(self)
		local it = self.item
		return it and W.PlaceLabel(it.place) or W.L["Suggestions"] -- (Tip)
	end, function()
		return W.L["Click to open this place and request a summon."] -- (Tip)
	end)
	local cl = CreateFrame("Button", nil, r)
	cl:SetSize(22, 22)
	cl:SetFrameLevel((N(r:GetFrameLevel()) or 0) + 2)
	cl:RegisterForClicks("LeftButtonUp")
	cl.x = T.Icon(cl, "close", 9, "muted", "ARTWORK")
	cl.x:SetPoint("CENTER", cl, "CENTER")
	r.close = cl
	r.rightFrame, r.rightW = cl, 22
	safeScript(cl, "OnClick", function()
		if r.item then dismissForYou(r.item) end
	end)
	T.Press(cl)
	T.Tip(cl, function() return FOR_YOU_HIDE_TIP.title end, function() return FOR_YOU_HIDE_TIP.body end)
	r.off = true
	r:Hide()
	fy.chips[1] = r
	fy:Hide()
	return fy
end

local function layoutForYou(s, top)
	local fy = s.forYou
	if not fy then return 0 end
	local items = forYouVisible()
	local r, it = fy.chips[1], items[1]
	if not it then
		if r then
			r.item, r.off = nil, true
			r:Hide()
		end
		fy:Hide()
		return 0
	end
	r.item, r.off = it, false
	r:SetTitle(forYouChipText(it))
	r:Show()
	fy:ClearAllPoints()
	fy:SetPoint("TOPLEFT", s.content, "TOPLEFT", PAD, -top)
	fy:LayoutNow()
	local h = N(fy.height)
	if not h or h <= 0 then h = fy:Layout() end
	if not h or h <= 0 then h = 44 end
	fy:Show()
	return h + 8
end

W.Listen("SETTINGS", function(key)
	if key == "advanced" and cardMenu and cardMenu:IsShown() and not W.Advanced() then cardMenu:Hide() end
	if key == "suggestions" or key == "nextStop" then UI.Refresh(true) end
end)
W.On("PLAYER_REGEN_DISABLED", function() refreshIfHome(true) end)
W.On("PLAYER_REGEN_ENABLED", function() refreshIfHome(true) end)

-- internals other modules use (bound at load by later modules, or called late)
Mod.applySearch = applySearch
Mod.buildCard = buildCard
Mod.buildForYou = buildForYou
Mod.buildSearch = buildSearch
Mod.chipFor = chipFor
Mod.fillCard = fillCard
Mod.forYouTileTitle = forYouTileTitle
Mod.forYouVisible = forYouVisible
Mod.heartButton = heartButton
Mod.isFav = isFav
Mod.layoutForYou = layoutForYou
Mod.matches = matches
Mod.found = found
Mod.paintVigSurface = applyVigSurface
Mod.updatedText = updatedText
Mod.heardText = heardText
Mod.usualSummon = usualSummon
