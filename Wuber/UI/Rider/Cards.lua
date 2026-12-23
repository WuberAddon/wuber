-- Module: UI.Rider.Cards
-- Purpose: one driver in the rider's list: what a row says (Mod.RowInto), what a click does (Mod.Acts), and the row itself; the
--   favourite and its heart, the right-click menu, the danger words, the search and its box, "For you".
-- API: UI.IsFav, UI.ToggleFav, UI.HideDriver, UI.HeartButton, UI.DangerOf, UI.DangerLine, Mod.RowInto, Mod.Acts, Mod.BuildRow,
--   Mod.PaintRow, Mod.ROW_FIELDS, Mod.ForYou (its data), Mod.buildForYou, Mod.buildSearch, Mod.applySearch, Mod.matches, Mod.chipFor,
--   Mod.usualSummon, Mod.updatedText, Mod.heardText, Mod.heartButton, Mod.isFav, Mod.forYouVisible, Mod.forYouTileTitle, Mod.layoutForYou,
--   Mod.paintVigSurface (UI.Rider.Confirm and UI.Rider.Ride, until they draw their cards by kind)
-- Internals: styleOf, saysInto, tipOf, showMenu, layRow
-- Uses: UI.Kit
-- Later: UI.Rider.Pay (UI.GlowBadgeTier, UI.GlowBadgeFrame), UI.Rider.ListBar (NoteOf; it makes the list of these rows), UI.Secure (UI.Picked): at run time
-- Events: listens Listen SETTINGS, On PLAYER_REGEN_DISABLED, On PLAYER_REGEN_ENABLED, On GLOBAL_MOUSE_DOWN; fires SETTINGS
-- Standalone: no
-- Test: tests/v3_drivers/data_test.lua
-- Also tested in: tests/v3_drivers/screen_test.lua (the rows as drawn and clicked), tests/ui/rider/cards_test.lua
-- From: UI.lua 1407-1858 (Wuber 2.2.1); drawn anew in 3.0.0
--
-- A row (the drivers' list, UI.state.cards[key]) is as short as two small lines allow: as many drivers as possible stand in view. Its
-- picture, the name with its signs, the place and what matters most about this driver, the fare, and a small Ride button. The row and
-- the button do the same: they open the driver's page. Nothing is asked from the list.
-- A special row lies on a card of the look's own (it.kind, STYLES below). A quiet one (it.quiet: a very low fare) is one small line.
-- row: .key .view (the driver) .title .sub .more .price .heart .ride .avatar .medal .glow .shield .tag, .says (what stands under the
-- name, in pieces), .fare .dest .house (what its click carries), .newAt (when that, or its place in the list, last changed).

local _, W = ...
local Mod = W.Module("UI.Rider.Cards", { "UI.Kit" })

local KitMod = W.Mod("UI.Kit")
local FlowMod = W.Mod("Theme.Flow")
local INNER, PAD = KitMod.INNER, KitMod.PAD
local N, S, call = KitMod.N, KitMod.S, KitMod.call
local now, safeScript, setShown, ui = KitMod.now, KitMod.safeScript, KitMod.setShown, KitMod.ui
local T = W.Theme
local UI = W.UI
local A = T.Animate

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
		if self.still and not self.still() or not self.key then return end -- (still: on a row, Mod.PressOf)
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
Mod.heartButton, Mod.isFav = heartButton, isFav

-- For the pages that still paint the gold card by hand (UI.Rider.Confirm, UI.Rider.Ride). The rows of the list do not use it.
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
Mod.paintVigSurface = applyVigSurface

-- the suggestions follow what the player is heading for (a waypoint, a quest): asked once, when they are first shown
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

local function helpersText(d)
	if not d.team then return nil end -- (crew unknown: say nothing)
	if d.team >= 3 then return W.L["No helpers needed"] end
	if d.onCall then return nil end
	local n = 3 - d.team
	return W.Plural(n, "Bring %d helper", "Bring %d helpers")
end

-- riders ahead at an open driver, or nil (a screen's driver keeps the number in its .raw)
local function aheadOf(d)
	local n = N(d.ahead) or (type(d.raw) == "table" and N(d.raw.ahead)) or 0
	return n >= 1 and n or nil
end
local function chipFor(d)
	if d.state == "open" then
		if aheadOf(d) then return W.Lf("%d ahead of you", aheadOf(d)), "muted" end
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
	if type(d) ~= "table" or d.state ~= "open" or N(d.queue) ~= 0 or aheadOf(d) then return nil end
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
Mod.helpersText, Mod.chipFor, Mod.usualSummon = helpersText, chipFor, usualSummon
Mod.updatedText, Mod.heardText = updatedText, heardText

-- "Pioneer: one of Wuber's first riders", or nil: from the shipped list only
local function pioneerLine(key)
	local look = T.PioneerLook(key)
	return look and T.PioneerTip(key, look) or nil
end
-- the driver's note, as far as the rider may see it (UI.Rider.ListBar, loaded after this file)
local function noteOf(d)
	local LB = W.Mod("UI.Rider.ListBar")
	return LB and LB.NoteOf and LB.NoteOf(d) or nil
end

-- [data]
function Mod.matches(d, filter)
	if not filter then return true end
	if filter.place then
		if W.SamePlace then
			local same = call(W.SamePlace, d.dest, filter.place)
			if same == true then return true end
			if same == nil and d.dest:lower() == filter.place:lower() then return true end
			-- a zone searched: the drivers to its towns and dungeons too
			if call(W.InZone, d.dest, filter.place) == true then return true end
		elseif d.dest:lower() == filter.place:lower() then
			return true
		end
		-- a driver whose name or service holds the typed text is shown too ("Gadget" vs Gadgetzan)
		local pt = filter.text and filter.text:lower()
		return pt ~= nil and (d.service:lower():find(pt, 1, true) ~= nil or d.name:lower():find(pt, 1, true) ~= nil)
	end
	local t = filter.text:lower()
	return d.dest:lower():find(t, 1, true) ~= nil or d.service:lower():find(t, 1, true) ~= nil
		or d.name:lower():find(t, 1, true) ~= nil
end

-- The special rows: kind (the look's card under the row), tag (the word after the name) and its colour, what the tooltip adds, and the
-- picture of a driver who has not picked one. A driver's own style is d.mark (its name here); another one is another line, no more.
local function founder(kind)
	return { kind = kind, tag = W.L["Founder"], tone = "gold", tip = W.L[" A Wuber founder. Wuber was made by this driver's team."], picture = "crown" }
end
local STYLES = W.LWords(function() return {
	vig = { kind = "vig", tag = W.L["VIG"], tone = "gold", tip = W.L["Very Important Geezer"], picture = "gold" },
	founder = founder(nil),
	founderHour = founder("gold"),
	hour = { kind = "gold" },
} end)
local function styleOf(d, low)
	if low then return nil end -- (a very cheap driver has a plain row: no card and no word)
	if d.creator then return d.wuberHour == true and STYLES.founderHour or STYLES.founder end
	local mark = S(d.mark) or (d.vig and "vig") or nil
	if mark then return STYLES[mark] or STYLES.vig end
	return d.wuberHour == true and STYLES.hour or nil
end

-- the first letter of a name (whole, also when it is more than one byte), in capitals when plain
local function initialOf(name)
	local one = tostring(name or ""):match("^[%z\1-\127\194-\244][\128-\191]*") or ""
	if one == "" then return "?" end
	return #one == 1 and one:upper() or one
end

-- What stands under the name, the most important first. tones: each one's colour. Up to it.must every one is said, on another line when
-- there is no room beside the others; of those after it the row takes what fits whole, the tooltip has them all. it.brief: a shorter
-- way to say number it.briefAt, for a row that would need another line for it.
local function saysInto(it, d, place)
	local says, tones, n = it.says or {}, it.tones or {}, 0
	it.must, it.brief, it.briefAt, it.noteAt = 0, nil, nil, nil
	local function say(words, tone, must)
		if not words or words == "" then return end
		n = n + 1
		says[n], tones[n] = words, tone or "quiet"
		if must then it.must = n end
	end
	local dest = W.PlaceLabel(d.dest)
	it.place, it.dest = dest, d.dest
	if not (place and (d.dest == place or call(W.SamePlace, d.dest, place) == true)) then say(dest, nil, true) end -- (everybody in the list goes there)
	if it.level >= 1 then say(W.L["Danger"], it.level >= 2 and "danger2" or "danger1", true) end
	local ahead = aheadOf(d)
	if d.state ~= "open" or ahead then
		say((Mod.chipFor(d)), "waiting", true)
		if d.state == "busy" and says[n] ~= W.L["Busy"] then it.brief, it.briefAt = W.L["Busy"], n end
	end
	if d.seats == 0 then say(W.L["Group full"], "waiting", true) end
	local heard = Mod.heardText(d)
	it.stale = heard ~= nil
	say(heard, "off", true)
	local GF = W.GroupFinder
	local zone = type(GF) == "table" and call(GF.ListedZone, d.key) or nil
	if zone then say(string.format(GF.DRAFT_WORDS.card, zone), nil, true) end -- (the answer to the rider's own search there)
	if d.wuberHour == true then say(W.L["WUBER HOUR"], "gold", not it.quiet) end
	if d.summoner then say(W.Lf("Summoned by %s", d.summoner), nil, not it.quiet) end
	local bring = not d.summoner and Mod.helpersText(d) or nil
	local alone = d.team and d.team >= 3
	if not alone then say(bring, nil, true) end -- (the rider has something to do)
	if it.note then
		say(it.note) -- (only where it costs no line: else in the tooltip and on the driver's page, so that as many drivers as possible are in view)
		it.noteAt = n
	end
	local usual = d.state == "open" and not ahead and d.seats ~= 0 and Mod.usualSummon(d)
	if usual then say(W.Lf("Usually %s", usual)) end
	if alone then say(bring) end
	for i = #says, n + 1, -1 do says[i], tones[i] = nil, nil end
	it.says, it.tones = says, tones
	it.saysKey = table.concat(says, "\n") .. "\n" .. table.concat(tones, " ") .. it.must
end

-- the tooltip, asked when it opens
local function tipOf(it)
	local d = it.view
	local lines = W.Lf("%s summons you to %s for %s.", d.who or d.name, it.place, W.Money(d.price))
	if d.summoner then lines = W.Lf("%s runs it; %s (a Warlock) summons you to %s for %s. You pay %s.", d.who or d.name, d.summoner, it.place, W.Money(d.price), d.summoner) end
	if it.house then lines = lines .. " " .. W.L["On the house (guild)"] .. "." end
	-- (what found no room on the row is here; the note has its own words below)
	local more
	for i, words in ipairs(it.says) do
		if i ~= it.noteAt and words ~= it.place then more = more and more .. " \194\183 " .. words or words end
	end
	if more then lines = lines .. " " .. more .. "." end
	if it.styleTip then lines = lines .. " " .. it.styleTip:gsub("^%s+", ""):gsub("%.$", "") .. "." end
	local pioneer = pioneerLine(d.key)
	if pioneer then lines = lines .. " " .. pioneer .. "." end
	if it.rankName then
		lines = lines .. " " .. it.rankName .. ": " .. W.Plural(math.floor(d.rank), "%d verified summon. A summon is verified when a rider who asked through Wuber arrives by it.",
			"%d verified summons. A summon is verified when a rider who asked through Wuber arrives by it.")
	end
	if it.note then lines = lines .. W.Lf(" Note: %s", it.note) end
	if d.heard then lines = lines .. " " .. Mod.updatedText(d) .. "." end
	if it.off then return lines .. W.L[" Paused for now."] end
	return lines .. (W.Advanced() and W.L[" Click to book. Right-click to favourite or hide."] or W.L[" Click to book."])
end

-- Mod.RowInto(it, d, place): fills the item of a list (UI.ItemAt) with what the row of this driver (UI.Drivers) shows. place: the one
-- searched for, which the rows then do not repeat.
function Mod.RowInto(it, d, place)
	local DL = W.DriverList
	it.view, it.key, it.name, it.short = d, d.key, tostring(d.service or ""), d.short
	it.letter = initialOf(d.who or d.name)
	it.quiet = type(DL) == "table" and type(DL.Quiet) == "function" and call(DL.Quiet, d) == true or false
	it.off, it.menu = d.state == "paused", W.Advanced() and true or false
	it.dot = it.off and "muted" or (d.state == "open" and not aheadOf(d) and d.seats ~= 0) and "glow" or "amber" -- (filled: the older names)
	local style = styleOf(d, it.quiet)
	it.kind = style and style.kind or nil
	it.tag, it.tagTone, it.styleTip = style and style.tag or nil, style and style.tone or nil, style and style.tip or nil
	it.badge, it.goldBadge = d.badge, style ~= nil and style.kind ~= nil and style.tag ~= nil and not d.creator
	it.picture = not d.badge and style and style.picture or nil
	it.founder, it.fav = d.creator and true or false, Mod.isFav(d.key)
	local rank = N(d.rank)
	rank = rank and rank >= 1 and math.floor(rank) or nil
	local rung, title
	if rank then rung, title = call(W.RankOf, rank) end
	it.rung, it.rankName = rung, title and W.L[title] or nil
	it.top = rung ~= nil and rung >= (W.TOP_RANK_RUNG or 9)
	it.glow = type(UI.GlowBadgeTier) == "function" and UI.GlowBadgeTier(d.key) or nil
	it.level, it.dangerSecs = UI.DangerOf(d)
	it.note = noteOf(d)
	-- (a driver whose guild rides are on the house, and we are in that guild: those words, never the gold)
	it.house = call(W.GuildRideWith, d) == true
	it.fare, it.price = d.price, it.house and W.L["On the house"] or W.Money(d.price)
	saysInto(it, d, place)
	it.tip = it.tip or function() return tipOf(it) end
	return it
end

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

function Mod.forYouVisible()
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
function Mod.forYouTileTitle(it) return W.PlaceLabel(it.place) end

-- The one suggestion the rider sees, or nil: { label, place, tipTitle, tip, item }
function Mod.ForYou(out)
	local it = Mod.forYouVisible()[1]
	if not it then return nil end
	out = out or {}
	out.item, out.place = it, it.place
	out.label = W.Lf("Summon me to %s", W.PlaceLabel(it.place))
	out.title, out.tip = W.PlaceLabel(it.place), W.L["Click to open this place and request a summon."]
	return out
end

-- why the page has to be read before its button counts (Mod.ReadFirst)
local WHY = W.LWords(function() return { price = W.L["Their price has just changed."], place = W.L["They have just moved to another place."],
	moved = W.L["One moment - click again"] } end)

-- [acts]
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
Mod.applySearch = applySearch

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

-- What the row said against what is true now: nil when it still holds, else why the player has to read the page first: "price", "place",
-- or "moved" (the row had only just come there, or had only just said it)
local function outdated(shown, d)
	if not d then return nil end -- (gone: his page says so, and asks nobody)
	if d.dest ~= shown.place and call(W.SamePlace, d.dest, shown.place) ~= true then return "place" end
	local house = call(W.GuildRideWith, d) == true
	if house ~= (shown.house == true) or not house and d.price ~= shown.price then return "price" end
	return shown.fresh and "moved" or nil
end

Mod.Acts = {
	-- a driver's row, or its Ride button: his page. shown: { key, price, place, house, fresh } as the row had them. The rider's own click,
	-- so the button there counts from the first one, unless it now says something that he has not read.
	open = function(shown)
		local key = type(shown) == "table" and shown.key
		if not key then return false, "gone" end
		local d = UI.Driver(key)
		if d and d.state == "paused" then
			UI.Toast(W.Lf("%s has paused for now", d.short or W.L["This driver"]), "info")
			return false, "paused"
		end
		local why = outdated(shown, d)
		if not why then UI.Picked("request") end
		UI.Show("confirm", key)
		Mod.ReadFirst(why)
		return true
	end,
	fav = function(d) return toggleFav(d.key, d.name) ~= nil end,
	hide = function(d)
		hideDriver(d.key, d.name)
		return true
	end,
	-- the suggestion, and its cross
	suggested = function(place)
		if not S(place) then return false, "gone" end
		UI.Picked("request")
		UI.Show("place", place)
		return true
	end,
	dismiss = function(item)
		dismissForYou(item)
		return true
	end,
	-- the search box: as it is typed, and with Enter
	typed = function(text)
		applySearch(text, false)
		return true
	end,
	search = function(text)
		ui.searchPlain = nil -- the player's own Enter: read it as a place again
		applySearch(text, true)
		local f = ui.filter
		if not f then return true end
		for _, d in ipairs(UI.Drivers()) do
			if Mod.matches(d, f) then return true end
		end
		if f.place then
			UI.Toast(W.Lf("No drivers to %s right now", W.PlaceLabel(f.place)), "info")
		else
			UI.Toast(W.Lf("No place called %s", f.text), "warn")
		end
		return false, "none"
	end,
	clear = function()
		applySearch("", false)
		return true
	end,
}

-- [draw]
-- disc: the picture; h, low: how tall a row is with two lines and a quiet one with one; sign: the pictures after the name; side: how
-- far a special row's card and the light under the mouse reach past the words, so that every row's words stand in one line; air: over,
-- between and under the lines, the same everywhere; rim: over and under the lines of a special row, whose card has an edge (38 high)
local ROW = { disc = 28, lowDisc = 18, gap = 9, h = 34, low = 22, air = 3, rim = 5, sign = 15, between = 4, side = 8, right = 6, ride = 52, rideH = 22, heart = 13, dot = 8 }
local SEP = " · "

-- A click counts only for what the button stood for when the mouse went down on it: down for OnMouseDown, still for OnClick. what() says
-- what it stands for now. (A click without a press, from a key, counts.)
function Mod.PressOf(what)
	local held, at = false, nil
	return function() held, at = true, what() end, function()
		local same = not held or at == what()
		held, at = false, nil
		return same
	end
end

-- What the row says, or where it stands, is newer than anybody can have read: Mod.Watch(frame) notes when a frame was moved (the row's own,
-- its list's), PaintRow when the words of its click changed.
local UNREAD = 0.5
function Mod.Watch(frame)
	hooksecurefunc(frame, "SetPoint", function(self) self.newAt = now() end)
end
local function isFresh(row)
	local at = row
	for _ = 1, 4 do -- (the row, the list's inside, the list, what holds the list)
		if not at then break end
		if at.newAt and now() - at.newAt < UNREAD then return true end
		at = at:GetParent()
	end
	return false
end

-- Request on the page that has just opened says something the row did not (why): for half a second nobody can have read it, so a pane lies
-- over the button (UI.Cover: also over an invisible one stuck in a fight), takes the click and says so. why nil: no pane.
local pane
function Mod.ReadFirst(why)
	if pane then pane:Hide() end
	if not why then return end
	UI.RefreshNow() -- (the page as it is now, so that its button is there)
	local button = UI.SlotButtons().request
	if not button then return end -- (it asks nobody)
	if not pane then
		pane = CreateFrame("Button", nil, button:GetParent())
		pane:RegisterForClicks("AnyUp")
		pane:SetScript("OnClick", function(self) UI.Toast(WHY[self.why], "info") end)
		pane.leaving = true -- (UI.Secure: it goes by itself)
	end
	pane:SetParent(button:GetParent())
	pane:SetFrameStrata(button:GetFrameStrata())
	pane:SetFrameLevel(math.min(10000, button:GetFrameLevel() + 20))
	pane:SetAllPoints(button)
	pane.why = why
	UI.Cover(pane, true)
	pane:Show()
	if why ~= "moved" then UI.Toast(WHY[why], "info") end
	-- (from the first frame that shows the page, however long the game stood still)
	local turn = {}
	pane.turn = turn
	W.After(0, function()
		W.After(UNREAD, function() if pane.turn == turn then pane:Hide() end end)
	end)
end

-- The right-click menu of a row (Advanced): Favourite, Hide this driver.
local menu
function Mod.Menu() return menu end -- (nil until the first right click)
function Mod.closeMenu(ifOutside)
	if menu and menu:IsShown() and not (ifOutside and menu:IsMouseOver()) then menu:Hide() end
end
local function buildMenu()
	menu = CreateFrame("Frame", nil, UIParent)
	menu:SetSize(190, 92)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:EnableMouse(true)
	T.Surface(menu, "float")
	menu.fav = T.Pill(menu, W.L["Favourite"], "ghost", 178, 38)
	menu.fav:SetPoint("TOP", menu, "TOP", 0, -6)
	menu.hide = T.Pill(menu, W.L["Hide this driver"], "danger", 178, 38)
	menu.hide:SetPoint("TOP", menu.fav, "BOTTOM", 0, -4)
	for _, one in ipairs({ { menu.fav, "fav" }, { menu.hide, "hide" } }) do
		one[1]:SetScript("OnClick", function()
			menu:Hide()
			UI.Act(Mod, one[2], menu.driver)
		end)
	end
	T.Tip(menu.fav, W.L["Favourite"], W.L["Favourites get a heart, and a note when they come online."])
	T.Tip(menu.hide, W.L["Hide this driver"], W.L["You won't see this driver anywhere in Wuber. Settings can show them again."])
	menu:Hide()
	menu.hooked = {}
end
local function showMenu(row)
	if not menu then buildMenu() end
	-- whatever takes the row off the screen (Escape, another page, the driver goes) takes the menu with it
	local at = row
	while at and at ~= UIParent do
		if not menu.hooked[at] then
			menu.hooked[at] = true
			at:HookScript("OnHide", function() menu:Hide() end)
		end
		at = at:GetParent()
	end
	menu.driver = row.view
	menu.fav:SetLabel(row.heart.on and W.L["Remove favourite"] or W.L["Favourite"])
	local scale = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if math.abs(menu:GetScale() - scale) > 0.0001 then
		menu:SetScale(scale)
		T.Resized(menu)
	end
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", 0, -2)
	A.Pop(menu, 0.2)
end

-- A sign on the row takes the mouse for its own tooltip; the row still shows it is under the mouse, and a click is the row's.
local function overRow(f, row)
	f:EnableMouse(true)
	f:HookScript("OnEnter", function() row:Over(true) end)
	f:HookScript("OnLeave", function()
		row:Over(false)
		T.PressUp(row)
	end)
	f:SetScript("OnMouseDown", function()
		row.Down()
		T.PressDown(row)
	end)
	f:SetScript("OnMouseUp", function(_, button)
		T.PressUp(row)
		if (button == "LeftButton" or button == "RightButton") and row:IsMouseOver() then row:Click(button) end
	end)
end

-- the card under a row: a special row's own, else the light under the mouse. Made when it is first needed.
local function paintCard(row)
	local lit = (row.over or row.wuberPressed) and not row.off
	local kind = row.kind or lit and (row.wuberPressed and "picked" or "plain") or nil
	if not kind then
		if row.card then row.card:Hide() end
		return
	end
	if not row.card then
		local card = CreateFrame("Frame", nil, row)
		card:SetFrameLevel(row:GetFrameLevel() + 1)
		card:SetPoint("TOPLEFT", row, "TOPLEFT", -ROW.side, 0)
		card:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", ROW.side, 0)
		row.card = card
	end
	if row.cardKind ~= kind then
		row.cardKind = kind
		T.Surface(row.card, kind)
	end
	row.card:Show()
end

local function width(fs, text) return text and text ~= "" and math.ceil(T.FitWidth(fs, text)) or 0 end
-- words wrapped into this width -> how tall they are. One line is as tall as its letters: what a font adds over and under them (much, in
-- some languages) would make those rows taller.
local function tall(fs, wide)
	local h = T.FitPart(fs, wide)
	return (N(fs:GetNumLines()) or 1) <= 1 and T.TextHeight(fs, 1) or h
end
-- The words under the name. They end where the fare begins (room). What must be said and finds no place there goes on a line of its own
-- under the fare, as wide as the row has room (whole). signs: the signs stand in the second line. -> the words of the two lines as drawn,
-- and as plain text
local function wordAt(row, i, brief) return brief and i == row.briefAt and row.brief or row.says[i] end
-- all that must be said fits on one line of this width: whole, else with the short form -> fits, short
local function onOne(row, room)
	for try = 1, row.brief and 2 or 1 do
		local plain = ""
		for i = 1, row.must do plain = plain .. (i > 1 and SEP or "") .. wordAt(row, i, try == 2) end
		if width(row.sub, plain) <= room then return true, try == 2 end
	end
	return false, false
end
local function wordsOf(row, room, whole, signs)
	local one, brief = onOne(row, room)
	local at, drawn, plain, sep = 1, { "", "" }, { "", "" }, T.Code("quiet") .. SEP .. "|r"
	for i = 1, #row.says do
		local words, must = wordAt(row, i, brief), i <= row.must
		local try = plain[at] == "" and words or plain[at] .. SEP .. words
		local fits = width(row.sub, try) <= (at == 1 and room or whole)
		if must and not fits and not one and at == 1 and (plain[1] ~= "" or signs) then at, try, fits = 2, words, true end
		if fits or must then
			drawn[at] = drawn[at] .. (plain[at] == "" and "" or sep) .. T.Code(row.tones[i]) .. words .. "|r"
			plain[at] = try
		end
	end
	return drawn, plain
end

-- where everything on the row stands at this width -> how tall it is
local function layRow(row, wide)
	local low, air = row.low, ROW.air
	local left = ROW.disc + ROW.gap -- (a quiet row's words stand under the others')
	local ride = row.ride:IsShown() and math.max(ROW.ride, math.ceil(N(row.ride:GetWidth()) or 0)) + ROW.right or 0
	-- the fare: a place of its own before Ride, where no words go. A very long one is one size smaller.
	T.SetFont(row.price, (low or row.house) and "sub" or "body", low and "medium" or "bold")
	local price = width(row.price, row.priceText)
	if price > 72 then
		T.SetFont(row.price, "sub", "bold")
		price = width(row.price, row.priceText)
	end
	row.price:SetWidth(price)
	local whole = math.max(80, wide - left - ride) -- what the words have, up to Ride
	local room = math.max(40, whole - price - ROW.right)
	-- the signs after the name, and the heart's room behind them
	local signs = 0
	for _, sign in ipairs(row.signs) do
		if sign:IsShown() then signs = signs + ROW.between + sign.wide end
	end
	local after = signs + ROW.between + ROW.heart
	T.SetFont(row.title, low and "sub" or "body", low and "medium" or "bold")
	local name = width(row.title, row.titleText)
	if name + after > room and not low then
		T.SetFont(row.title, "sub", "bold")
		name = width(row.title, row.titleText)
	end
	-- (a word too long to stand beside the signs: they go down to the second line, in front of its words; the fare goes there too when
	-- the word needs its room as well)
	local word = 0
	if name + after > room then
		for one in row.titleText:gmatch("%S+") do word = math.max(word, width(row.title, one)) end
	end
	local down, under = word + after > room, word > room
	local nameRoom = under and whole or down and room or math.max(40, room - after)
	local titleH = tall(row.title, math.min(nameRoom, name + 1))
	-- (they also go down where the name then needs fewer lines: the row stays short)
	if signs > 0 and not down and not low and name > nameRoom then
		local shorter = tall(row.title, math.min(room, name + 1))
		if shorter < titleH then
			down, nameRoom, titleH = true, room, shorter
		else
			titleH = tall(row.title, math.min(nameRoom, name + 1))
		end
	end
	name = math.min(name, nameRoom)
	if titleH > T.TextHeight(row.title, 1) then name = math.min(name, math.ceil(N(row.title:GetStringWidth()) or name)) end -- (wrapped: the signs stand close to it)
	-- the words under the name; a quiet row has them beside it while all that must be said fits there
	local x = down and after + ROW.between or 0
	local rest = room - name - after - ROW.gap
	local beside = low and not down and titleH <= T.TextHeight(row.title, 1) and onOne(row, rest)
	if beside then x = name + after + ROW.gap end
	local drawn, plain = wordsOf(row, room - x, beside and room - x or whole, down)
	if plain[2] ~= "" and not row.more then row.more = T.Text(row.face, "caption", "quiet", "LEFT", "regular") end
	row.sub:SetText(drawn[1])
	row.sub:SetShown(plain[1] ~= "")
	if row.more then
		row.more:SetText(drawn[2])
		row.more:SetShown(plain[2] ~= "")
	end
	row.subText = plain[1] .. (plain[1] ~= "" and plain[2] ~= "" and SEP or "") .. plain[2]
	local subH = plain[1] ~= "" and tall(row.sub, beside and width(row.sub, plain[1]) + 1 or room - x) or 0
	local moreH = plain[2] ~= "" and tall(row.more, whole) or 0
	-- (signs or a fare in the second line are taller than its words)
	local secondH = beside and 0 or subH
	if down then secondH = math.max(secondH, signs > 0 and ROW.sign or ROW.heart, under and T.TextHeight(row.price, 1) or 0) end
	local block = titleH + (secondH > 0 and air + secondH or 0) -- the name and the words under it: the picture, the fare and Ride stand at their middle
	local edge = row.kind and ROW.rim or air
	local h = math.max(low and ROW.low or ROW.h + 2 * (edge - air), math.ceil(block) + 2 * edge)
	local top = math.floor((h - block) / 2)
	if moreH > 0 then h = math.ceil(top + block + air + moreH + edge) end
	local mid = -(top + block / 2)
	T.PlaceOnce(row.title, "LEFT", row.face, "TOPLEFT", left, -(top + titleH / 2))
	local line1 = -(top + math.min(titleH, T.TextHeight(row.title, 1)) / 2) -- the middle of the name's first line, and of the second line
	local line2 = -(top + titleH + air + secondH / 2)
	local at, signsAt = left + (down and -ROW.between or name), down and line2 or line1
	for _, sign in ipairs(row.signs) do
		if sign:IsShown() then
			T.PlaceOnce(sign, "LEFT", row.face, "TOPLEFT", at + ROW.between, signsAt)
			at = at + ROW.between + sign.wide
		end
	end
	-- (the heart's own button is larger than its picture, for the mouse)
	T.PlaceOnce(row.heart, "CENTER", row.face, "TOPLEFT", at + ROW.between + ROW.heart / 2, signsAt)
	T.PlaceOnce(row.sub, "LEFT", row.face, "TOPLEFT", left + x, beside and line1 or line2)
	if moreH > 0 then T.PlaceOnce(row.more, "LEFT", row.face, "TOPLEFT", left, -(top + block + air + moreH / 2)) end
	T.PlaceOnce(row.avatar, "CENTER", row.face, "TOPLEFT", ROW.disc / 2, mid)
	T.PlaceOnce(row.ride, "RIGHT", row.face, "TOPRIGHT", 0, mid)
	row.priceAt = under and line2 or mid
	T.PlaceOnce(row.price, "RIGHT", row.face, "TOPRIGHT", -ride, row.priceAt)
	return h
end
local function fitRow(row, wide)
	if row.laidWide ~= wide or row.laidMark ~= FlowMod.mark or row.stale then
		row.laidHigh = layRow(row, wide)
		row.laidWide, row.laidMark, row.stale = wide, FlowMod.mark, nil
	end
	row:SetSize(wide, row.laidHigh)
	return row.laidHigh
end

-- all that a row shows or its click carries (T.Changed)
Mod.ROW_FIELDS = { "key", "dest", "name", "letter", "badge", "goldBadge", "picture", "dot", "kind", "quiet", "off", "price", "fare", "house", "top",
	"rung", "founder", "glow", "level", "tag", "tagTone", "fav", "saysKey", "line", "menu" }
function Mod.BuildRow(host)
	local row = CreateFrame("Button", nil, host)
	row:SetSize(INNER, ROW.h)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.line = T.Line(row, "hair")
	row.line:SetPoint("BOTTOMLEFT", row, "TOPLEFT", ROW.disc + ROW.gap, 1) -- (in the middle of the list's gap)
	row.line:SetPoint("BOTTOMRIGHT", row, "TOPRIGHT", 0, 1)
	local face = CreateFrame("Frame", nil, row) -- (over the card)
	face:SetFrameLevel(row:GetFrameLevel() + 2)
	face:SetAllPoints(row)
	row.face = face
	local av = CreateFrame("Frame", nil, face)
	av:SetSize(ROW.disc, ROW.disc)
	av.disc = T.Circle(av, ROW.disc, "accent", "ARTWORK")
	av.disc:SetPoint("CENTER", av, "CENTER")
	av.initial = T.Text(av, "body", "white", "CENTER", "bold")
	av.initial:SetPoint("CENTER", av, "CENTER")
	av.badges = {}
	-- how the driver is doing now, in one dot: takes riders, has people waiting, paused
	av.on = CreateFrame("Frame", nil, av)
	av.on:SetSize(ROW.dot, ROW.dot)
	av.on:SetFrameLevel(av:GetFrameLevel() + 3)
	av.on:SetPoint("BOTTOMRIGHT", av, "BOTTOMRIGHT", 1, 0)
	av.dot = T.Circle(av.on, ROW.dot, "glow", "OVERLAY")
	av.dot:SetPoint("CENTER", av.on, "CENTER")
	row.avatar = av
	row.title, row.sub = T.Text(face, "body", "white", "LEFT", "bold"), T.Text(face, "caption", "quiet", "LEFT", "regular")
	row.price = T.Text(face, "body", "fare", "RIGHT", "bold")
	row.ride = T.Pill(face, W.L["Ride"], "dark", ROW.ride, ROW.rideH)
	row.ride:SetFrameLevel(face:GetFrameLevel() + 2)
	row.heart = heartButton(face, ROW.heart)
	row.heart:SetFrameLevel(face:GetFrameLevel() + 2)
	row.signs = {}

	-- A click is for the driver the mouse went down on, and carries what the row said about them.
	local still
	row.Down, still = Mod.PressOf(function() return row.key end)
	local function go(_, button)
		if not still() or not row.key then return end
		if button == "RightButton" then
			if row.menu then showMenu(row) end
			return
		end
		UI.Act(Mod, "open", { key = row.key, price = row.fare, place = row.dest, house = row.house, fresh = isFresh(row) })
	end
	Mod.Watch(row)
	row:SetScript("OnClick", go)
	row.heart.still = still
	for _, part in ipairs({ row, row.ride, row.heart }) do part:HookScript("OnMouseDown", row.Down) end
	row.ride:SetScript("OnClick", function() go(row, "LeftButton") end)
	-- (its button grows with its word, in another language or font: the fare moves along at once, the words when the row is next laid)
	row.ride:HookScript("OnSizeChanged", function(_, w)
		if not row.priceAt or not row.ride:IsShown() then return end
		row.stale = true
		T.PlaceOnce(row.price, "RIGHT", row.face, "TOPRIGHT", -(math.max(ROW.ride, math.ceil(N(w) or 0)) + ROW.right), row.priceAt)
	end)
	-- under the mouse: the light, and an empty heart to press
	function row.Over(self, on)
		self.over = (on or self:IsMouseOver()) and true or nil
		self.heart:SetShown(self.over or self.heart.on or false)
		paintCard(self)
	end
	row:SetScript("OnEnter", function(self) self:Over(true) end)
	row:SetScript("OnLeave", function(self) self:Over(false) end)
	row:SetScript("OnHide", function(self) if self.over then self:Over(false) end end) -- (forty rows hide with the page: only the lit one has something to put out)
	for _, part in ipairs({ row.ride, row.heart }) do
		part:HookScript("OnEnter", function() row:Over(true) end)
		part:HookScript("OnLeave", function() row:Over(false) end)
	end
	T.Press(row, { paint = paintCard })
	local function title() return row.view and row.view.service end
	local function text() return row.tip and row.tip() end
	T.Tip(row, title, text)
	T.Tip(row.ride, title, text)
	row.Fit = fitRow
	function row.Clean(self)
		if ui.cards[self.key] == self then ui.cards[self.key] = nil end
		self.key, self.view, self.tip = nil, nil, nil
	end
	return row
end

-- the driver's picture: their own badge, a crown, or their letter on a disc
local function softDisc(disc) disc:SetVertexColor(T.RGB(disc.tone, 0.20)) end
local function paintAvatar(row, it)
	local av, size = row.avatar, it.quiet and ROW.lowDisc or ROW.disc
	local want = it.badge and it.badge .. (it.goldBadge and "_gold" or "") or nil
	for id, mark in pairs(av.badges) do mark:SetShown(id == want) end
	if want and not av.badges[want] then
		local mark = T.DriverBadge(av, it.badge, ROW.disc, true, it.goldBadge)
		mark:SetPoint("CENTER", av, "CENTER")
		av.badges[want] = mark
	end
	row.mark = want and av.badges[want] or nil
	if row.mark then row.mark:SetScale(size / ROW.disc) end
	if it.picture and not av.crown then
		av.crown = av:CreateTexture(nil, "OVERLAY")
		av.crown:SetPoint("CENTER", av, "CENTER")
	end
	if av.crown then av.crown:SetShown(it.picture ~= nil) end
	if it.picture == "gold" then
		av.crown:SetTexture(T.MEDIA .. "fx\\crown_gold")
		av.crown:SetTexCoord(2 / 512, 62 / 512, 2 / 256, 62 / 256)
		av.crown:SetVertexColor(1, 1, 1)
		av.crown:SetSize(ROW.disc - 6, ROW.disc - 6)
	elseif it.picture then
		av.crown:SetTexCoord(0, 1, 0, 1)
		T.SetIcon(av.crown, "crown")
		av.crown:SetVertexColor(T.RGB("gold"))
		av.crown:SetSize(ROW.disc - 10, ROW.disc - 10)
	end
	av.disc:SetShown(want == nil)
	av.disc:SetSize(size, size)
	av.disc.tone = (it.quiet or it.off) and "quiet" or it.picture and "gold" or "accent"
	softDisc(av.disc)
	if T.Fades(av) then T.AfterFade(av, av.disc, softDisc) end -- (painted while the window fades in it would stay solid)
	av.initial:SetShown(want == nil and it.picture == nil)
	T.SetFont(av.initial, it.quiet and "caption" or "body", "bold")
	av.initial:SetText(it.letter)
	av.initial:SetTextColor(T.RGB((it.quiet or it.off) and "quiet" or "white"))
	av.on:SetShown(not it.quiet or it.dot ~= "glow")
	av.dot:SetVertexColor(T.RGB(it.dot))
end

-- the signs after the name, in this order: the driver's title medal, the GLOW UP badge, the danger shield, the word of a special row
local function paintSigns(row, it)
	local signs, face, FX = row.signs, row.face, W.FX
	local title = it.rung and FX.TitleForRung(it.rung, it.founder) or nil
	if title and not row.medal then row.medal = FX.TitleEmblem(face, ROW.sign, ROW.sign) end
	if row.medal then
		if title then row.medal:SetTitle(title, it.goldBadge) else row.medal:Hide() end
	end
	if it.glow and not row.glow then
		row.glow = UI.GlowBadgeFrame(face, ROW.sign)
		overRow(row.glow, row)
	end
	if row.glow then row.glow:SetTier(it.glow) end
	if it.level >= 1 and not row.shield then
		local shield = CreateFrame("Frame", nil, face)
		shield:SetSize(ROW.sign, ROW.sign)
		shield.icon = T.Icon(shield, "shield", ROW.sign, "danger2", "ARTWORK")
		shield.icon:SetPoint("CENTER", shield, "CENTER")
		overRow(shield, row)
		T.Tip(shield, W.L["Danger at the landing spot"], function()
			return (select(2, UI.DangerLine(row.level, row.dangerSecs, row.short)))
		end)
		row.shield = shield
	end
	if row.shield then
		row.shield:SetShown(it.level >= 1)
		row.shield.icon:SetVertexColor(T.RGB(it.level >= 2 and "danger2" or "danger1"))
	end
	if it.tag and not row.tag then
		row.tag = T.Text(face, "caption", "gold", "LEFT", "bold")
	end
	if row.tag then
		row.tag:SetShown(it.tag ~= nil)
		if it.tag then
			row.tag:SetText(it.tag)
			row.tag:SetTextColor(T.RGB(it.tagTone))
			row.tag.wide = width(row.tag, it.tag)
		end
	end
	for i = #signs, 1, -1 do signs[i] = nil end
	for _, name in ipairs({ "medal", "glow", "shield", "tag" }) do
		local sign = row[name]
		if sign then
			if name ~= "tag" then sign.wide = ROW.sign end
			signs[#signs + 1] = sign
		end
	end
end

function Mod.PaintRow(row, it)
	if row.key ~= it.key or row.fare ~= it.fare or row.dest ~= it.dest or row.house ~= it.house then row.newAt = now() end
	row.fare, row.dest = it.fare, it.dest
	row.key, row.short, row.level, row.dangerSecs = it.key, it.short, it.level, it.dangerSecs
	row.view, row.tip = it.view, it.tip
	row.low, row.off, row.disabled, row.house = it.quiet, it.off, it.off, it.house
	row.menu = it.menu
	row.kind = it.kind and (T.IsKind(it.kind) and it.kind or "vig") or nil
	row.titleText, row.priceText = it.name, it.price
	row.says, row.tones, row.must = row.says or {}, row.tones or {}, it.must
	row.brief, row.briefAt = it.brief, it.briefAt
	for i = 1, math.max(#row.says, #it.says) do row.says[i], row.tones[i] = it.says[i], it.tones[i] end
	row.title:SetText(it.name)
	row.title:SetTextColor(T.RGB((it.quiet or it.off) and "quiet" or (it.top or row.kind and it.tag) and "gold" or "white"))
	row.price:SetText(it.price)
	row.price:SetTextColor(T.RGB((it.quiet or it.off) and "quiet" or it.house and "good" or "fare"))
	row.line:SetShown(it.line)
	row.ride:SetShown(not it.off)
	row.ride:SetStyle(it.quiet and "ghost" or "dark")
	paintAvatar(row, it)
	paintSigns(row, it)
	row.heart.key, row.heart.name = it.key, it.view.name
	row.heart:SetFav(it.fav)
	row:Over(false)
	row.stale = true
end

-- "For you": one slim line with a cross. The page opens with the suggested place; the cross hides it until tomorrow.
local FOR = { h = 34, cross = 22 }
local FOR_FIELDS = { "label", "place", "title" }
function Mod.buildForYou(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(INNER, FOR.h)
	T.Surface(f, "raised")
	f:SetFrameLevel(parent:GetFrameLevel() + 3)
	local r = CreateFrame("Button", nil, f)
	r:SetAllPoints(f)
	r:RegisterForClicks("LeftButtonUp")
	r.icon = T.Icon(r, "star", 14, "accent", "ARTWORK")
	r.icon:SetPoint("LEFT", r, "LEFT", 12, 0)
	r.title = T.Text(r, "body", "white", "LEFT", "medium")
	r.title:SetPoint("LEFT", r, "LEFT", 34, 0)
	r:SetScript("OnEnter", function() f.wuberSurface:SetKind("picked") end)
	r:SetScript("OnLeave", function() f.wuberSurface:SetKind("raised") end)
	local down, still = Mod.PressOf(function() return r.item and forYouKey(r.item) end)
	r:SetScript("OnClick", function(self) if still() then UI.Act(Mod, "suggested", self.item and self.item.place) end end)
	r:HookScript("OnMouseDown", down)
	T.Press(r)
	T.Tip(r, function(self) return self.item and f.wuberShown.title end, function() return f.data.tip end)
	local x = T.RoundButton(r, "close", FOR.cross, "card")
	x:SetFrameLevel(r:GetFrameLevel() + 2)
	x:SetPoint("RIGHT", r, "RIGHT", -8, 0)
	x:SetScript("OnClick", function() if still() and r.item then UI.Act(Mod, "dismiss", r.item) end end)
	x:HookScript("OnMouseDown", down)
	T.Tip(x, W.L["Hide for today"], W.L["Hides this suggestion until tomorrow's server reset."])
	r.close, f.chips = x, { r }
	function f.Fit(self, wide)
		local h = math.max(FOR.h, T.FitPart(r.title, wide - 34 - FOR.cross - 14) + 12)
		self:SetSize(wide, h)
		return h
	end
	return f
end
function Mod.paintForYou(f, d)
	f.data, f.chips[1].item = d, d.item
	if T.Changed(f, d, FOR_FIELDS) then f.chips[1].title:SetText(d.label) end
end
UI.Block("home", "foryou", { Data = function(arg, out)
	if arg and (arg.place or arg.text) then return nil end
	return Mod.ForYou(out)
end, Build = Mod.buildForYou, Paint = Mod.paintForYou })
-- (for UI.Rider.Home until its page is made of blocks: placed at top in its content -> the room it takes)
function Mod.layoutForYou(s, top)
	local f = s.forYou
	local d = f and Mod.ForYou(f.data)
	if not d then
		if f then
			f.chips[1].item = nil
			f:Hide()
		end
		return 0
	end
	Mod.paintForYou(f, d)
	local h = f:Fit(INNER)
	T.PlaceOnce(f, "TOPLEFT", s.content, "TOPLEFT", PAD, -top)
	f:Show()
	return h + 8
end

-- The search: a box with its sign, and a cross while there is something in it.
-- box: .edit .hint .icon .clear, box.Hint() after somebody else wrote in it
local FIND = { h = 36, icon = 34, cross = 24 }
function Mod.buildSearch(parent)
	local box
	local function act(name, text) UI.Act(Mod, name, text) end
	box = T.Field(parent, INNER, FIND.h, { placeholder = W.L["Where to?"], max = 40,
		onChange = function(text)
			box.Hint()
			act("typed", text)
		end,
		onEnter = function(text) act("search", text) end })
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -20)
	box.fill = box.bg
	if type(T.Glass) == "function" then T.Glass(box.fill) end
	box.icon = T.Icon(box.inner, "search", 16, "quiet", "ARTWORK")
	box.icon:SetPoint("LEFT", box, "LEFT", 12, 0)
	box.clear = T.RoundButton(box, "close", FIND.cross, "card")
	box.clear:SetFrameLevel(box.edit:GetFrameLevel() + 3)
	box.clear:SetPoint("RIGHT", box, "RIGHT", -6, 0)
	box.clear:Hide()
	function box.Hint()
		-- (the box lays its words anew for each look)
		box.edit:SetPoint("TOPLEFT", box, "TOPLEFT", FIND.icon, 0)
		box.edit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -FIND.icon, 0)
		box:Sync()
		setShown(box.clear, box:Text() ~= "")
	end
	box.Hint()
	box.edit:HookScript("OnEditFocusGained", function() ui.searchFocus = true end)
	box.edit:HookScript("OnEditFocusLost", function() ui.searchFocus = false end)
	box.clear:SetScript("OnClick", function()
		box.edit:SetText("")
		box.edit:ClearFocus()
		box.Hint()
		act("clear")
	end)
	T.Tip(box.edit, W.L["Where to?"], W.L["Type a place, like Undercity or Booty Bay. Only drivers who match are listed."])
	T.Tip(box.clear, W.L["Clear"], W.L["Clear the search and show every driver."])
	return box
end

-- [end]
W.Listen("SETTINGS", function(key)
	if key == "advanced" and not W.Advanced() then Mod.closeMenu() end
	if key == "suggestions" or key == "nextStop" then UI.Refresh(true) end
end)
W.On("GLOBAL_MOUSE_DOWN", function() Mod.closeMenu(true) end)
W.On("PLAYER_REGEN_DISABLED", function() refreshIfHome(true) end)
W.On("PLAYER_REGEN_ENABLED", function() refreshIfHome(true) end)
