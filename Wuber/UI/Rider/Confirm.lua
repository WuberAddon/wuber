-- Module: UI.Rider.Confirm
-- Purpose: Confirm screen (book a driver, request via the secure button), and the side pane the Finding screen shares
--   (Mod.side; the Finding screen itself is in UI.Rider.Ride). Also here, as they ask for a summon too: today's bounty
--   (the wish pinned from Ride home) and Ride home's "Where to?". Home shows them and keeps their fields (home.where,
--   home.empty.bounty, where.go).
-- API: UI.RaincheckCover, UI.BountyMine, UI.BountyPlace, UI.PinBounty, UI.CancelBounty, UI.BOUNTY_PICKS, UI.BOUNTY_NOTE
-- Internals: buildConfirm, Mod.rankOnCard, Mod.glowOnCard (2.9.0 GLOW UP badge; UI.Rider.Pay's helpers at run time), buildFinding (hands on to UI.Rider.Ride), leaveGroup and tierChip (UI.Rider.Booking's), stackCard, raincheckFor, side, aboutLines,
--   widenDial, foldedAbout, foldBuild, foldLayout, sideUpdate, ridesWith, againLine, againChip, aboutBuild, wideBlocks, ROW_AGAIN,
--   minutesLeft, buildBounty, buildBountyChip, pickWhereTiles, whereText, buildWhere, updateWhere, Acts (raidAsk, pinFor)
-- Uses: UI.Kit, UI.Secure, UI.Rider.HomeMap, UI.Rider.Cards, UI.Rider.Home (usualPlace, the capitals), UI.Rider.Booking
-- Sets: HomeMap's m.avoid and m.visBottom on its strip
-- Later: UI.Fold (Register: the unfolded "confirm" page, Confirm and Finding), UI.Rider.WorldMap
--   (Build, Show, Wanted: the side pane's Here/World control, the route and the destination's ring), UI.Rider.Ride (buildFinding)
-- Unfolded: booking on the left as folded (the dial 324 x 96 plus the
-- savings pill when they fit), the trip on the map on the right (Confirm's map docked; the World
-- view first, else the rider's last pick on Here/World: round 12). Finding keeps the map on the right. The secure
-- Request pill never leaves the left pane. (2.3.2, I29) "About this driver" sits in the booking column under the
-- driver card when it fits (before the bigger dial), never over the map, and (2.3.2) folded too when the sheet has
-- the room; standing in the driver's place there is no route header and no portal pin; a returning rider's driver card says
-- "10th ride with Mia" folded and unfolded. (FEAT-01 b) The grey driver line ends "· usually about 45 sec" for an open
-- driver with nobody waiting whose advert carries their average summon (Cards' usualSummon); it wraps when long.
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/rider/confirm_test.lua
-- From: UI.lua 2471-2903 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Rider.Confirm", { "UI.Kit", "UI.Secure", "UI.Rider.HomeMap", "UI.Rider.Cards", "UI.Rider.Home", "UI.Rider.Booking" })
local KitMod = W.Mod("UI.Kit")
local SecureMod = W.Mod("UI.Secure")
local HomeMapMod = W.Mod("UI.Rider.HomeMap")
local CardsMod = W.Mod("UI.Rider.Cards")
local HomeMod = W.Mod("UI.Rider.Home")
local Booking = W.Mod("UI.Rider.Booking")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local inCombat = KitMod.inCombat
local money = KitMod.money
local ordinal = KitMod.ordinal
local now = KitMod.now
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local ui = KitMod.ui
local BLOCK_TEXT = SecureMod.BLOCK_TEXT
local placeBlock = SecureMod.placeBlock
local blockToast = SecureMod.blockToast
local clickBlock = SecureMod.clickBlock
local placeMaxCopper = SecureMod.placeMaxCopper
local requestBlock = SecureMod.requestBlock
local requestMacro = SecureMod.requestMacro
local buildMapPanel = HomeMapMod.buildMapPanel
local updateMap = HomeMapMod.updateMap
local chipFor = CardsMod.chipFor
local usualSummon = CardsMod.usualSummon
local heartButton = CardsMod.heartButton
local isFav = CardsMod.isFav
local paintVigSurface = CardsMod.paintVigSurface
local HORDE_CAPITALS, ALLIANCE_CAPITALS = HomeMod.HORDE_CAPITALS, HomeMod.ALLIANCE_CAPITALS
local usualPlace = HomeMod.usualPlace
local leaveGroup = Booking.leaveGroup
local toggleWatch = Booking.toggleWatch
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

---------------------------------------------------------------------------
-- Screen: Confirm
---------------------------------------------------------------------------

local function backHeader(s, title)
	s.back = T.RoundButton(s.frame, "back", 36, "card")
	s.back:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 16, -10)
	safeScript(s.back, "OnClick", function() UI.Show("home") end)
	s.title = T.Text(s.frame, "heading", "white", "LEFT", "bold")
	s.title:SetPoint("LEFT", s.back, "RIGHT", 12, 0)
	s.title:SetText(title)
end

-- A held raincheck this driver would take: id, cover (copper), or nil. The rider's
-- copy grants nothing; the driver's book decides when the request comes (R field 7).
-- (2.7.0) In a driver's group without having ridden with them: most likely there to click. The Request button's
-- tooltip says so before asking (the request still goes: a driver serves anyone in the group who is not clicking).
function UI.HelpingTip(key)
	if not key or not W.InGroupWith(key) then return nil end
	local r = W.ride
	if r and r.driverKey == key and (r.state == "arrived" or r.state == "paid" or r.state == "done") then return nil end
	local d = UI.Driver(key)
	return W.Lf("You're helping %s right now", d and d.short or W.ShowName(key, "driver")) .. "\n"
		.. W.L["Leave their group first, then ask for a ride."]
end

local function raincheckFor(d)
	local R = W.Raincheck
	if not d or type(R) ~= "table" or type(R.ForDriver) ~= "function" then return nil end
	local id, cover = call(R.ForDriver, d)
	id, cover = S(id), N(cover)
	if not id or not cover or cover <= 0 then return nil end
	return id, cover
end

-- The rider's choice for the "Use raincheck" toggle (on by default): Net's W.Raincheck.Use, so
-- the request names the raincheck (R field 7) only while it is on.
local function raincheckWanted()
	local R = W.Raincheck
	if type(R) == "table" and type(R.Using) == "function" then return call(R.Using) ~= false end
	return true
end
local function setRaincheckWanted(on)
	local R = W.Raincheck
	if type(R) == "table" and type(R.Use) == "function" then call(R.Use, on and true or false) end
end

-- Lays the sheet's blocks top to bottom (the dial or the savings pill, the driver, the PvP card,
-- the raincheck toggle, how you pay, the group warning) over the Request pill, and moves the sheet
-- up over the map strip when they need the room (never above 100: the route header sits there).
local GAP = 10
local WIDE_TOP = 62 -- unfolded: the sheet's top, under the back + route header row
local function stackCard(s, blocks)
	local card = s.card
	local hx = s.headExtra or 0 -- (r46, REV-r46-1) the headline wrapped to two lines: everything under it moves down
	-- (text fit) the first block (the dial sits 4 higher) starts under the headline's and the fare's real bottoms: the
	-- client's own font (Chinese, Russian) draws them taller than the typed 58 allows for; English keeps 58
	local function low(fs, top)
		if not (fs and fs:IsShown() and (fs.wuberText or "") ~= "") then return 0 end
		return top + math.ceil(N(fs:GetStringHeight()) or 0)
	end
	if T.poppins == false then hx = math.max(hx, math.max(low(card.headline, 28), low(card.price, 24)) + 6 - 58) end
	local need = 58 + hx
	for _, b in ipairs(blocks) do need = need + b.h + GAP end
	local bottom = 54 + PAD + 8
	-- (round 9, S9) unfolded the map is in the side pane: the back button and the route share one
	-- header row and the sheet starts right under it
	local top = s.wide and WIDE_TOP or math.max(100, math.min(168, KitMod.BodyH() - need - bottom))
	-- still too tall: how-you-pay steps aside (the raincheck row says what to pay)
	if KitMod.BodyH() - top - bottom < need then
		for i, b in ipairs(blocks) do
			if b.frame == s.pay then
				table.remove(blocks, i)
				need = need - b.h - GAP
				s.pay:Hide()
				break
			end
		end
	end
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -top)
	card:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 0)
	s.cardTop = top
	local y = 58 + hx
	for _, b in ipairs(blocks) do
		local fr = b.frame
		fr:ClearAllPoints()
		fr:SetPoint(b.point or "TOPLEFT", card, b.point or "TOPLEFT", b.x or PAD, -(y + (b.dy or 0)))
		if b.also then
			b.also:ClearAllPoints()
			b.also:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
		end
		y = y + b.h + GAP
	end
	s.stackEnd = y
end

-- (2.7.0 time is gold) Puts the card in the stack at `at` with the room the sheet has left beside the other
-- blocks, or hides it. How-you-pay stays as its own row when the card fits beside it whole (but for the last
-- line); else its words move into the card and its row's room is the card's, so nothing is lost.
local function placeGold(s, blocks, model, at)
	local need, pay = 58 + (s.headExtra or 0), 0
	for _, b in ipairs(blocks) do
		need = need + b.h + GAP
		if b.frame == s.pay then pay = b.h + GAP end
	end
	local room = KitMod.BodyH() - (s.wide and WIDE_TOP or 100) - (54 + PAD + 8) - need - GAP
	local h, lost = s.gold:Set(model, room)
	local words = s.note and s.note.wuberText
	if model and pay > 0 and (not h or (lost and lost <= 3)) then
		local rows = {}
		for i, r in ipairs(model.rows) do rows[i] = r end
		if words then rows[#rows + 1] = { text = words, style = "muted" } end
		local bigger = s.gold:Set({ rows = rows, rate = model.rate, tip = model.tip }, room + pay)
		-- (nothing at all would show: the card without them; the price stays on the Request button)
		if not bigger and not h then bigger = s.gold:Set(model, room + pay) end
		if bigger then
			h = bigger
			for i = #blocks, 1, -1 do
				if blocks[i].frame == s.pay then table.remove(blocks, i) end
			end
			s.pay:Hide()
		else
			h = s.gold:Set(model, room)
		end
	end
	if h then table.insert(blocks, math.min(at, #blocks + 1), { frame = s.gold, h = h }) end
end

-- Confirm (the author's pick, 02 v3): the route on a map strip up to a glowing portal pin, then one
-- sheet: "Summon to Undercity" with the fare big on the right, a violet pill with what the
-- summon saves ("Net 27s vs flying", only what we know), the driver card
-- (avatar, name, place · crew · state, the heart), "Pay 50s by trade when you land. Nothing up front."
-- (or "Trade 50s after you arrive" in Advanced), and one big "Request summon · 50s" button (the
-- secure WuberRequestButton lies over it as before). The whisper it sends is in the button's tooltip.

-- (2.9.2) Driver rank medal, rank chip and gold driver name on the Confirm driver card.
-- (2.9.0) GLOW UP on the request card: the driver's tier badge (card.glow, 18 px, UI.GlowBadgeFrame) right after the
-- name (and rank medal, when both show), one tooltip line, no word.
Mod.GLOW_BADGE = 18
Mod.RANK_MEDAL = 18
function Mod.rankOnCard(card, d)
	local n = d and N(d.rank) or nil
	n = (n and n >= 1) and math.floor(n) or nil
	local rung, title
	if n and type(W.RankOf) == "function" then rung, title = W.RankOf(n) end
	local topRank = rung ~= nil and rung >= (W.TOP_RANK_RUNG or 9)
	local tone = topRank and "gold" or "white"
	if card.serviceTone ~= tone then
		card.serviceTone = tone
		card.service:SetTextColor(T.RGB(tone))
	end
	local FXm = W.FX
	local medalId = (rung and type(FXm) == "table" and type(FXm.TitleForRung) == "function")
		and FXm.TitleForRung(rung, d and d.creator and true or false) or nil
	if medalId and not card.medal and type(FXm.TitleEmblem) == "function" then
		card.medal = FXm.TitleEmblem(card.row, Mod.RANK_MEDAL, Mod.RANK_MEDAL)
	end
	if card.medal then
		if medalId then
			local gold = d and d.vig and not d.creator and true or false
			if card.medalId ~= medalId or card.medalGold ~= gold then
				card.medalId, card.medalGold = medalId, gold
				card.medal:SetTitle(medalId, gold)
			end
		else
			card.medalId, card.medalGold = nil, nil
			card.medal:Hide()
		end
	end
	if n and title then
		local label = W.L[title]
		local text = label .. " · " .. n
		local vigGold = d and d.vig == true and not d.creator
		local chipTone = topRank and "gold" or (vigGold and "white" or "muted")
		if not card.rankChip then
			local chip = T.Badge(card.row, text, chipTone)
			chip:EnableMouse(true)
			T.Tip(chip, function() return card.rankTitle end, function() return card.rankTipBody end)
			card.rankChip = chip
		elseif card.rankText ~= text or card.rankChipTone ~= chipTone then
			card.rankChip:SetBadge(text, chipTone)
		end
		card.rankText, card.rankChipTone, card.rankTitle = text, chipTone, label
		card.rankTipBody = W.Plural(n, "%d verified summon. A summon is verified when a rider who asked through Wuber arrives by it.", "%d verified summons. A summon is verified when a rider who asked through Wuber arrives by it.")
		card.rankChip:SetShown(true)
	elseif card.rankChip then
		card.rankChip:SetShown(false)
	end
	return topRank
end

function Mod.glowOnCard(card, d)
	local tier = type(UI.GlowBadgeTier) == "function" and d and UI.GlowBadgeTier(d.key) or nil
	if tier and not card.glow and type(UI.GlowBadgeFrame) == "function" then card.glow = UI.GlowBadgeFrame(card.row, Mod.GLOW_BADGE) end
	local on = card.glow ~= nil and card.glow:SetTier(tier) == true
	local medalOn = card.medal ~= nil and card.medal:IsShown() == true
	local full = INNER - 74 - (card.favRoom or 0) - 2
	local extraW = (medalOn and (Mod.RANK_MEDAL + 4) or 0) + (on and (Mod.GLOW_BADGE + 6) or 0)
	local want = math.max(40, full - extraW)
	if N(card.service:GetWidth()) ~= want then
		card.service:SetWidth(want)
		card.service:SetText(d and d.service or "")
	end
	if not medalOn and not on then return end
	local textW = N(Try(card.service, "GetStringWidth")) or N(T.MeasureText(S(card.service.wuberText) or "", "body", "bold")) or 0
	local x = math.min(want, math.ceil(textW)) + 4
	local lvl = (N(card.row:GetFrameLevel()) or 0) + 3
	if medalOn then
		card.medal:ClearAllPoints()
		card.medal:SetPoint("LEFT", card.service, "LEFT", x, 0)
		card.medal:SetFrameLevel(lvl)
		x = x + Mod.RANK_MEDAL + 4
	end
	if on then
		card.glow:ClearAllPoints()
		card.glow:SetPoint("LEFT", card.service, "LEFT", x, 0)
		card.glow:SetFrameLevel(lvl)
	end
end

local function buildConfirm(body)
	local s = { frame = CreateFrame("Frame", nil, body) }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	-- (design 2) a pushed page: the back chevron, its own top row and the window's x; the cog steps aside while it shows
	if UI.HeadPush then
		UI.HeadPush(f)
		f:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		f:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	s.map = buildMapPanel(f, 196, 182)
	s.map.strip = true
	-- (2.3.2, S3) the back button: no pin over it; (round 37, REV-r37-1) nor over the route header, which sits on
	-- the strip just above the sheet (higher when the dial moves the sheet up), its box worked out when a pin is placed
	s.map.avoid = { { l = 10, r = 58, t = 8, b = 56 }, function()
		local h = s.route
		if s.wide or not (h and h:IsShown()) then return nil end
		local bottom = (N(s.cardTop) or 168) - 8
		return { l = PAD, r = PAD + (N(h:GetWidth()) or INNER), t = bottom - (N(h:GetHeight()) or 32), b = bottom }
	end }
	-- (round 37, REV-r37-2) the strip's visible bottom is where the sheet really begins (higher when the dial lifts it),
	-- and the route header's top over it (the rider is kept above that); unfolded (docked) the map shows all
	s.map.visBottom = function()
		if s.wide then return nil end
		local top = N(s.cardTop) or 168
		local h = s.route
		if not (h and h:IsShown()) then return top end
		return top, top - 8 - (N(h:GetHeight()) or 32)
	end
	s.map.net:Hide()
	s.map.zone:Hide()
	-- the destination pin (placed by UI.RouteOnMap at the route's end)
	local pin = CreateFrame("Frame", nil, s.map.dots)
	pin:SetSize(46, 54)
	pin.halo = T.Tex(pin, "glow", "BACKGROUND")
	pin.halo:SetSize(96, 96)
	pin.halo:SetPoint("CENTER", pin, "TOP", 0, -23)
	pin.halo:SetVertexColor(T.RGB("accent", 0.9))
	Try(pin.halo, "SetBlendMode", "ADD")
	pin.tail = T.Circle(pin, 10, "glow", "ARTWORK")
	pin.tail:SetPoint("BOTTOM", pin, "BOTTOM", 0, 0)
	pin.disc = T.Circle(pin, 46, "glow", "ARTWORK", 1)
	pin.disc:SetPoint("TOP", pin, "TOP", 0, 0)
	pin.art = T.Tex(pin, "portal", "OVERLAY")
	pin.art:SetSize(40, 40)
	pin.art:SetPoint("CENTER", pin.disc, "CENTER")
	pin:Hide()
	s.map.destPin = pin
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints(f)
	top:SetFrameLevel(s.map:GetFrameLevel() + 12)
	s.back = T.RoundButton(top, "back", 36, "card")
	s.back:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -14)
	safeScript(s.back, "OnClick", function() UI.Show("home") end)

	-- the one sheet
	local card = T.Card(top, nil, nil, { colour = "panel", radius = 18, solid = true })
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -168)
	card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	s.card = card
	-- (2.9.1 RC) with Glass, the living skin's drifting layers lie on the sheet, under its cards (FX.Living.Motion GlassBed)
	local FXM = W.FX and W.FX.Motion
	if FXM and type(FXM.GlassBed) == "function" then FXM.GlassBed("confirm_sheet", card) end
	local grab = CreateFrame("Frame", nil, card)
	grab:SetSize(36, 5)
	grab:SetPoint("TOP", card, "TOP", 0, -9)
	T.PillFill(grab, "raised", 5, "ARTWORK")
	card.grab = grab -- (round 9, S9: hidden in two-pane)
	card.headline = T.Text(card, "title", "white", "LEFT", "bold")
	card.headline:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -28)
	card.headline:SetWidth(INNER - 92)
	T.FitOrWrap(card.headline) -- (r46, REV-r46-1) shrink first; a place still too long wraps to a second line, never cut
	card.price = T.Text(card, "display", "gold", "RIGHT", "bold")
	card.price:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -24)
	-- what the summon saves: one violet pill (hidden when we know nothing)
	s.saved = T.Tag(card, "", { fill = { 0.36, 0.2, 0.62, 0.95 }, text = "white", h = 28, size = "sub", pad = 14 })
	s.saved:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -62)
	s.saved:EnableMouse(true)
	T.Tip(s.saved, W.L["Against flying"], function() return s.savedTip end)
	s.saved:Hide()
	-- the dial: Fly <-> Summon, in place of the pill when flying is known
	s.dial = Booking.Dial(card, INNER, 88)
	s.gold = Booking.GoldCard(card, INNER) -- (2.7.0 time is gold) under the driver card, never above it
	-- (Simple mode) one wrapped text line in place of the dial
	local ds = T.Card(card, INNER, 36, { colour = "card", radius = 14, shadow = false })
	ds.text = T.Text(ds, "sub", "white", "LEFT", "medium")
	ds.text:SetPoint("TOPLEFT", ds, "TOPLEFT", 14, -10)
	ds.text:SetWidth(INNER - 28)
	Try(ds.text, "SetWordWrap", true)
	Try(ds.text, "SetMaxLines", 0)
	ds:EnableMouse(true)
	T.Tip(ds, W.L["Against flying"], function() return s.savedTip or W.L["How long the summon takes compared with flying there."] end)
	ds:Hide()
	s.dialSimple = ds
	-- the route header (5.2) on the map strip, just above the sheet
	s.route = Booking.RouteHeader(top, INNER)
	s.route:SetPoint("BOTTOMLEFT", card, "TOPLEFT", PAD, 8)

	-- the driver card
	local row = T.Card(card, INNER, 70, { colour = "card", radius = 16, shadow = false })
	row:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -102)
	card.row = row
	card.avatar = T.Circle(row, 46, "accent", "ARTWORK")
	card.avatar:SetPoint("LEFT", row, "LEFT", 14, 0)
	card.glyph = T.Icon(row, "summon", 24, "ink", "OVERLAY")
	card.glyph:SetPoint("CENTER", card.avatar, "CENTER")
	-- (2.6.0) the soul shard picture (Media/soulshard, still at every effects setting) on the driver's disc in place of the
	-- summon glyph: a plain texture on the card, nowhere near the secure Request button. No texture: the glyph stays.
	local okS, shard = pcall(T.Tex, row, "soulshard", "OVERLAY", 1)
	if okS and shard then
		pcall(shard.SetSize, shard, 40, 40)
		pcall(shard.SetPoint, shard, "CENTER", card.avatar, "CENTER", 0, 0)
		card.shard = shard
		card.glyph:Hide()
	end
	-- (decisions H) "Favourite" is written with the heart, under it (beside it, it took a fifth of the grey line's
	-- room and ordinary lines wrapped). (decisions X4) The pair sits so the WORD, wider than the heart, keeps the
	-- card's 12 px margin; favRoom is how far the word's left end is from the card's right edge, off both text lines.
	card.heart = heartButton(row, 18)
	local favW = math.ceil(N(T.MeasureText(W.L["Favourite"], "caption", "regular")) or 42)
	local heartW = N(card.heart:GetWidth()) or 18
	local favRoom = 12 + math.max(0, math.ceil((favW - heartW) / 2)) + math.ceil((heartW + favW) / 2)
	card.favRoom = favRoom -- (2.7.1) the "10th ride with ..." chip keeps out of the Favourite word's room
	card.service = T.Text(row, "body", "white", "LEFT", "bold")
	card.service:SetPoint("TOPLEFT", row, "TOPLEFT", 74, -17)
	card.service.wuberMin = T.SIZE.caption
	card.service:SetWidth(INNER - 74 - favRoom - 2)
	card.driver = T.Text(row, "caption", "muted", "LEFT", "regular")
	card.driver:SetPoint("TOPLEFT", row, "TOPLEFT", 74, -40)
	card.driver:SetWidth(INNER - 74 - favRoom - 2)
	T.FitOrWrap(card.driver) -- (HUNT-118) shrink first; a line still too long wraps to a second, never cut
	-- (driver list) the driver's note, under the grey line (wraps; the card grows)
	card.note = T.Text(row, "caption", "muted", "LEFT", "regular")
	card.note:SetPoint("TOPLEFT", row, "TOPLEFT", 74, -58)
	card.note:SetWidth(INNER - 74 - favRoom - 2)
	T.FitOrWrap(card.note)
	card.note:Hide()
	card.heart:SetPoint("RIGHT", row, "RIGHT", -(12 + math.max(0, math.ceil((favW - heartW) / 2))), 6)
	card.heart.word = T.Text(card.heart, "caption", "muted", "CENTER", "regular")
	card.heart.word:SetPoint("TOP", card.heart, "BOTTOM", 0, 2)
	card.heart.word:SetText(W.L["Favourite"])
	local hitX = math.max(8, math.ceil((favW - heartW) / 2))
	Try(card.heart, "SetHitRectInsets", -hitX, -hitX, 0, -10) -- a click on the word is a click on the heart
	row:EnableMouse(true)
	T.Tip(row, function() return card.service.wuberText end, function()
		local d = s.last
		if not d then return nil end
		local line = W.Lf("%s summons you to %s.", d.who or d.name, W.PlaceLabel(d.dest))
		if not d.team then
			return line -- (crew unknown: say nothing)
		elseif d.team >= 3 then
			return line .. " " .. W.L["Their crew clicks the portal: nobody else needed."]
		elseif not d.onCall then
			return line .. " " .. W.Plural(3 - d.team, "Bring %d friend to click the portal.", "Bring %d friends to click the portal.")
		end
		return line
	end)
	-- how you pay: one quiet row
	local pay = CreateFrame("Frame", nil, card)
	pay:SetSize(INNER, 40)
	pay:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -182)
	pay.bg = T.Rounded(pay, "hover", 12, "BACKGROUND", 0)
	pay.icon = T.Icon(pay, "coin", 16, "muted", "ARTWORK")
	pay.icon:SetPoint("LEFT", pay, "LEFT", 16, 0)
	s.note = T.Text(pay, "sub", "white", "LEFT", "medium")
	s.note:SetPoint("LEFT", pay, "LEFT", 44, 0)
	s.note:SetWidth(INNER - 56)
	T.FitOrWrap(s.note)
	pay:EnableMouse(true)
	T.Tip(pay, W.L["How you pay"], W.L["Nothing now. After the summon your driver opens a trade: you type the gold yourself and click Trade."])
	s.pay = pay

	-- danger at the summon spot (5.6): a warning, never a block
	s.pvp = T.AlertCard(card, INNER, 64)
	s.pvp:EnableMouse(true)
	T.Tip(s.pvp, W.L["Danger at the landing spot"], W.L["Wuber saw a fight or enemy players near where you'll land. You can still book; be ready."])
	s.pvp:Hide()
	-- "Use raincheck (covers 50s)" (5.8), on by default
	local rc = CreateFrame("Frame", nil, card)
	rc:SetSize(INNER, 44)
	rc.bg = T.Rounded(rc, { 0.17, 0.12, 0.27, 1 }, 12, "BACKGROUND", 0)
	rc.icon = T.Icon(rc, "ride", 14, "glow", "ARTWORK")
	rc.icon:SetPoint("LEFT", rc, "LEFT", 14, 0)
	rc.label = T.Text(rc, "sub", "white", "LEFT", "bold")
	rc.label:SetPoint("TOPLEFT", rc, "TOPLEFT", 36, -7)
	rc.label:SetWidth(INNER - 100)
	-- what you'll pay (how-you-pay steps aside while this row shows)
	rc.sub = T.Text(rc, "caption", "muted", "LEFT", "regular")
	rc.sub:SetPoint("TOPLEFT", rc.label, "BOTTOMLEFT", 0, -3)
	rc.sub:SetWidth(INNER - 100)
	rc.toggle = T.Toggle(rc, true, function(on)
		setRaincheckWanted(on)
		UI.Refresh(true)
	end)
	rc.toggle:SetPoint("RIGHT", rc, "RIGHT", -10, 0)
	rc:EnableMouse(true)
	local rcTip = W.L["A raincheck is one summon at no charge from this crew after a paid ride that failed. The driver's Wuber checks it when you request."]
	T.Tip(rc, W.L["Use raincheck"], rcTip)
	T.Tip(rc.toggle, W.L["Use raincheck"], rcTip)
	rc:Hide()
	s.rc = rc

	s.warn = T.Text(card, "sub", "red", "LEFT", "medium")
	s.warn:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -236)
	s.warn:SetWidth(180)
	Try(s.warn, "SetWordWrap", true)
	s.leave = T.Pill(card, W.L["Leave group"], "dark", 130, 34)
	s.leave:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -232)
	safeScript(s.leave, "OnClick", leaveGroup)
	T.Tip(s.leave, W.L["Leave group"], W.L["Leave your group so the driver can invite you to theirs."])

	s.limitLink = T.Pill(card, W.L["Change price limit"], "dark", 150, 34)
	s.limitLink:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -232)
	safeScript(s.limitLink, "OnClick", function()
		if UI.OpenSettings then UI.OpenSettings("riding") end
	end)
	T.Tip(s.limitLink, W.L["Price limit"], W.L["Open Riding settings to change the most you'll pay for a one-tap ride."])
	s.limitLink:Hide()

	s.request = T.MainButton(card, W.L["Request summon"]) -- (Design 2) the one main button's place; the secure overlay follows its rect
	safeScript(s.request, "OnClick", function(self)
		-- only reached when the secure button isn't over it
		if self.inactive then return end
		if ui.placeName and not ui.confirmKey then
			local why, _, limit = clickBlock(self, ui.placeName)
			if inCombat() and not why then
				local ride, no = call(W.Booking.Start, ui.placeName, limit)
				if ride then
					UI.Toast(W.L["Request sent. No whisper in combat."], "info")
					ui.manual = "home"
					UI.Refresh(true)
				else
					UI.Toast(BLOCK_TEXT[no or ""] or W.L["Couldn't send the request"], "warn")
				end
				return
			end
			if why then
				blockToast(why, W.L["Can't request right now"])
				return
			end
			UI.RequestMissed() -- (2.9.1) UI.Secure: let go of what kept the overlay off, lay it again, keep why
			UI.Toast(W.L["One moment - click Request again"], "info")
			return
		end
		local why = requestBlock(ui.confirmKey)
		if inCombat() and not why then
			-- book while busy: the request goes out, the chat whisper (protected) doesn't
			local ride, no = call(W.RequestRide, ui.confirmKey)
			if ride then
				UI.Toast(W.L["Request sent. No whisper in combat."], "info")
				ui.manual = "home"
				UI.Refresh(true)
			else
				UI.Toast(BLOCK_TEXT[no or ""] or W.L["Couldn't send the request"], "warn")
			end
			return
		end
		if why then
			UI.Toast(BLOCK_TEXT[why] or W.L["Can't request right now"], "warn")
			return
		end
		UI.RequestMissed() -- (2.9.1) UI.Secure: let go of what kept the overlay off, lay it again, keep why
		UI.Toast(W.L["One moment - click Request again"], "info")
	end)
	T.Tip(s.request, W.L["Request summon"], function()
		local helping = UI.HelpingTip(ui.confirmKey)
		if helping then return helping end
		if inCombat() then return W.L["Sends your request now. The chat whisper can't be sent in combat; the driver still gets it."] end
		return W.L["Whispers the driver and sends your request. You pay after you arrive."]
			.. (s.whisper and ("\n\n" .. W.Lf("Whispers: \"%s\"", s.whisper)) or "")
	end, "ANCHOR_TOP")
	T.Tip(s.back, W.L["Back"], W.L["Back to the list of drivers."])

	function s.enter(key)
		ui.manual = "confirm"
		if not ui.placeName then ui.confirmKey = key or ui.confirmKey end
		-- what flying there costs, if we don't know: ask the driver (shared flight prices, 2.2.1)
		if ui.confirmKey and type(W.AskFlight) == "function" then call(W.AskFlight, ui.confirmKey) end
		-- (AUD-134) a driver who is gone: nothing of the earlier driver's card is kept
		if ui.confirmKey and not UI.Driver(ui.confirmKey) then s.last = nil end
		A.SlideUp(card, 30, 0.3)
		-- (AUD-115) unfolded, the side pane's Here/World control owns the map
		if not s.wide then A.FadeIn(s.map, 0.3) end
	end

	-- "5 min faster · Net 27s vs flying" (or "· worth about 2g of your time"); nil: nothing known
	function s.savings(d, total)
		-- (round 9, S1) the same time as the dial's verdict: the flying saved less the wait for
		-- the summon (Booking.DialInfo's timeSaved), so "wins by about 3 min" and "3 min faster" agree
		local info = Booking.DialInfo(d, total)
		-- (2.7.0) no flight path there: the dial and the card below say it, never a flight price or "faster"
		if info and info.own and info.own.state == "walk" then return nil end
		local sec = info and N(info.flySecs) and N(info.timeSaved) or nil
		-- (round 12, item 5) under "Flying wins" / "About the same" a bare "3 min faster" read as if
		-- flying were the faster one: the line names the summon then ("worth about" still only
		-- when it beats the fare, 02 v3)
		local _, benefit = Booking.Score(info)
		local summonWins = (N(benefit) or 0) >= 1000
		-- (round 13, I14) by boat or zeppelin from here: no flight price to set against the fare
		local free = info and info.crossing and (N(info.flightCost) or 0) <= 0
		local parts, tips = {}, {}
		if sec and sec > 0 and not summonWins then
			-- (AU24-18) a worked-out time says about; when summon wins, the verdict already states the time saved
			parts[1] = info.flyAbout and W.Lf("Summon is about %s faster", duration(sec)) or W.Lf("Summon is %s faster", duration(sec))
			if free then
				-- the crossing's word ("zeppelin" / "boat") is the booking's identity; translated only where shown
				tips[1] = info.crossing == "zeppelin" and W.Lf("Saves about %s against the zeppelin from where you stand (the wait for the summon taken off).", duration(sec)) or W.Lf("Saves about %s against the boat from where you stand (the wait for the summon taken off).", duration(sec))
			else
				tips[1] = W.Lf("Saves about %s against flying from where you stand (getting to a flight master included, the wait for the summon taken off).", duration(sec))
			end
		end
		local fl, cost = UI.FlightLine(d.dest, false, total)
		if free then fl, cost = nil, nil end
		if fl and cost then
			local net = total - cost
			-- (design 1 H) next to "3 min faster": the amount in letters
			local function coins(c) return T.Code("gold") .. money(c) .. "|r" end -- (design 1 P)
			parts[#parts + 1] = net > 0 and W.Lf("Net %s vs flying", coins(net)) or W.Lf("Saves %s vs flying", coins(-net))
			tips[#tips + 1] = fl .. "."
		end
		-- what the time is worth, when it beats the fare: in the pill without a flight cost
		-- (two parts at most), else in its tooltip
		local value = sec and sec > 0 and type(W.TimeValue) == "function" and N(call(W.TimeValue, sec)) or nil
		if value and value > (N(d.price) or 0) and value > 0 then
			if fl and cost then
				tips[#tips + 1] = W.Lf("That time is worth about %s to you (Settings).", money(value))
			else
				parts[#parts + 1] = W.Lf("worth about %s of your time", T.Code("gold") .. money(value) .. "|r") -- (S18: by a time)
				tips[#tips + 1] = W.L["Change what your time is worth in Settings."]
			end
		end
		if #parts == 0 then return nil end
		return table.concat(parts, " · "), table.concat(tips, " ")
	end

	local function updatePlace(place)
		local maxCopper = placeMaxCopper()
		local why, plan = placeBlock(place)
		local drivers = plan and plan.drivers or {}
		local count = plan and plan.count or 0
		local lo, hi
		for _, entry in ipairs(drivers) do
			local p = N(entry.price) or 0
			if not lo or p < lo then lo = p end
			if not hi or p > hi then hi = p end
		end
		local atDest = why == "here"
		s.map.routeDest = (not atDest) and place or nil
		local label = W.PlaceLabel(place)
		card.price:SetText(hi and (lo == hi and money(hi) or (money(lo) .. " - " .. money(hi))) or "")
		local pw = N(card.price:GetStringWidth()) or 0
		card.headline:SetWidth(math.max(120, INNER - math.max(92, math.ceil(pw) + 12)))
		card.headline:SetText(W.Lf("Summon to %s", label))
		if T.LineExtra then
			s.headExtra = math.ceil(T.LineExtra(card.headline))
		else
			local px = card.headline.wuberPx or "title"
			s.headExtra = card.headline.wuberWrapped and math.ceil(T.DrawnSize(px) + T.Spacing(px)) or 0
		end
		card.service:SetText(label)
		Mod.rankOnCard(card, nil)
		Mod.glowOnCard(card, nil)
		if count > 0 then
			card.driver:SetText(W.Plural(count, "%d open driver", "%d open drivers"))
		else
			card.driver:SetText(W.L["No open drivers under limit"])
		end
		card.heart:Hide()
		card.note:Hide()
		if card.again then card.again:Hide() end
		if card.crown then card.crown:Hide() end
		if card.vigCrown then card.vigCrown:Hide() end
		T.ShowPioneer(card, "pioneer", nil, 16, card.row, true)
		card.avatar:SetVertexColor(T.RGB("accent"))
		if type(paintVigSurface) == "function" then
			row.vigOpts = row.vigOpts or { base = "card", fillSub = -2, title = card.service, subs = { card.driver, card.note } }
			paintVigSurface(row, false, row.vigOpts)
		end
		row:SetHeight(70)
		setShown(row, true)
		for _, h in ipairs({ s.dial, s.dialSimple, s.saved, s.pvp, s.rc, s.gold }) do h:Hide() end
		if Mod.side and Mod.side.about then Mod.side.about:Hide() end
		s.route:SetMaxWidth(s.wide and (INNER - 46) or INNER)
		setShown(s.route, not atDest)
		if not atDest then s.route:Update(place) end
		local showPay = (why ~= "nobody" and why ~= "here")
		local blocks = { { frame = row, h = 70 } }
		setShown(pay, showPay)
		if showPay then
			s.note:SetText(W.L["Pay by trade after you arrive"])
			blocks[#blocks + 1] = { frame = pay, h = 40 }
		end
		s.leave:Hide()
		s.limitLink:Hide()
		s.warn:Hide()
		if why == "group" then
			local lw = N(s.leave:GetWidth()) or 130
			s.warn:SetWidth(math.max(140, INNER - lw - 14))
			s.warn:SetText(W.L["You're in a group. Leave it so the driver can invite you."])
			setShown(s.warn, true)
			setShown(s.leave, true)
			blocks[#blocks + 1] = { frame = s.warn, h = 36, dy = 4, also = s.leave }
		elseif atDest then
			local at = type(W.AlreadyAt) == "function" and call(W.AlreadyAt, place) or place
			s.warn:SetWidth(math.max(180, (N(card:GetWidth()) or 0) - 2 * PAD))
			s.warn:SetText(W.Lf("You're already in %s.", tostring(at)))
			setShown(s.warn, true)
			blocks[#blocks + 1] = { frame = s.warn, h = 36, dy = 4 }
		elseif why == "nobody" then
			local lw = N(s.limitLink:GetWidth()) or 150
			s.warn:SetWidth(math.max(140, INNER - lw - 14))
			s.warn:SetText(W.Lf("No open driver for %s at or under %s.", label, money(maxCopper)))
			setShown(s.warn, true)
			setShown(s.limitLink, true)
			blocks[#blocks + 1] = { frame = s.warn, h = 44, dy = 4, also = s.limitLink }
		end
		s.whisper = nil
		-- (2.7.0 time is gold) the trip against this character's own way there, at the price and the slowest
		-- summon of the drivers listed
		if not atDest and W.TIMEGOLD_ON then
			local slow
			for _, entry in ipairs(drivers) do
				local w = UI.SummonWait(entry)
				if not slow or w > slow then slow = w end
			end
			local info = hi and Booking.DialInfo({ dest = place, price = hi }, hi, { wait = slow }) or nil
			if not info then
				local own = W.OwnWay(place)
				if own and own.state == "unchecked" then info = { own = own } end
			end
			placeGold(s, blocks, Booking.Gold(info, { place = true }), 2)
		end
		stackCard(s, blocks)
		if s.map:IsVisible() then updateMap(s.map, UI.Drivers()) end
		s.request.shownMax = not why and hi or nil -- (UI.Secure clickBlock) the price it says is the booking's limit
		if why then
			s.request:SetLabel(BLOCK_TEXT[why] or W.L["Can't request"])
			s.request:SetActive(false)
		else
			local btnLabel = W.Lf("Request summon · up to %s", money(hi))
			local small = inCombat()
			if s.request.small ~= small then
				s.request.small = small
				T.SetFont(s.request.label, small and "body" or "heading", "bold")
			end
			s.request:SetLabel(btnLabel)
			s.request:SetActive(true)
		end
		Mod.sideUpdate()
	end

	function s.update()
		if not ui.confirmKey and ui.placeName then
			updatePlace(ui.placeName)
			return
		end
		s.limitLink:Hide()
		s.request.shownMax = nil -- (one driver's card: not a place booking)
		setShown(card.heart, true)
		card.headline:SetWidth(INNER - 92)
		local d = UI.Driver(ui.confirmKey)
		if d then s.last = d end
		d = d or s.last
		if not d then
			card.service:SetText(W.L["Driver gone"])
			Mod.rankOnCard(card, nil)
			Mod.glowOnCard(card, nil)
			card.headline:SetText(W.L["This driver went offline"])
			s.request:SetLabel(W.L["Driver went offline"])
			s.request:SetActive(false)
			-- (AUD-134) the earlier driver's price, route, dial and rows go
			card.price:SetText("")
			for _, f in ipairs({ s.route, s.dial, s.dialSimple, s.saved, s.pvp, s.rc, s.gold, pay, s.warn, s.leave, row }) do f:Hide() end
			if s.whBanner then s.whBanner:Hide() end
			if Mod.side and Mod.side.about then Mod.side.about:Hide() end
			if s.map then s.map.routeDest = nil end
			return
		end
		local adv = W.Advanced()
		-- (2.3.2, S3) standing in the driver's place: no "Undercity > Undercity" route, no portal pin
		local atDest = requestBlock(d.key) == "here"
		s.map.routeDest = (not atDest) and d.dest or nil
		card.service:SetText(d.service)
		Mod.rankOnCard(card, d) -- (2.9.2) top-tier gold name, rank medal and rank chip
		Mod.glowOnCard(card, d) -- (2.9.0) GLOW UP: the tier badge after the name (and medal)
		local crew = nil
		if not d.team then
			crew = nil -- (crew unknown: say nothing)
		elseif d.team >= 3 then
			crew = W.L["Crew ready"]
		elseif not d.onCall then
			crew = W.Plural(3 - d.team, "Bring %d friend", "Bring %d friends")
		end
		local state = (chipFor(d))
		local who = d.summoner and W.Format(W.LC("driver name", "%s summons"), d.summoner) or (d.creator and W.L["Founder"] or nil)
		-- (FEAT-01 b) an open driver with nobody waiting who sends their average: "· usually about 45 sec" at the end
		local usual = usualSummon(d)
		card.driver:SetText(W.PlaceLabel(d.dest) .. (crew and (" · " .. crew) or "") .. " · " .. state .. (who and (" · " .. who) or "") .. (usual and (" · " .. W.Lf("usually %s", usual)) or ""))
		card.heart.key, card.heart.name = d.key, d.name
		card.heart:SetFav(isFav(d.key))
		-- (2.3.2, I29) a returning rider: "10th ride with Mia" in the driver card, folded too (none
		-- for a first ride; the chip is made the first time it is wanted)
		local again = adv and Mod.againLine(d) or nil
		local drop = 0
		if again then
			local chip = Mod.againChip(card)
			chip:SetChip(again, "muted")
			-- (2.7.1) a longer name than "Mia" ("Driver 1", a long real name): a chip that reaches under the Favourite word goes a little lower
			if chip:GetWidth() > INNER - 74 - (card.favRoom or 0) - 2 then drop = 6 end
		end
		if card.again then setShown(card.again, again ~= nil) end
		-- (HUNT-118) the grey line wrapped: the card grows a line and the chip goes down with it
		-- (design 1) by the line's real height: wrapped lines have room between them now, and a third line counts too
		local extra = 0
		if card.driver.wuberWrapped then
			local one = T.DrawnSize(card.driver.wuberPx or "caption")
			extra = math.max(13, math.ceil((N(card.driver:GetStringHeight()) or one) - one))
		end
		-- (driver list) the note under the grey line, when notes are on and the driver sent one
		local LB = W.Mod("UI.Rider.ListBar")
		local noteOf = LB and LB.NoteOf
		local note = noteOf and noteOf(d)
		local noteH = 0
		if note then
			card.note:SetText(note)
			card.note:ClearAllPoints()
			card.note:SetPoint("TOPLEFT", row, "TOPLEFT", 74, -(58 + extra))
			local one = T.DrawnSize(card.note.wuberPx or "caption")
			noteH = math.max(13, math.ceil(N(card.note:GetStringHeight()) or one))
			card.note:Show()
		else
			card.note:SetText("")
			card.note:Hide()
		end
		local rankH, rankDrop = 0, 0
		if card.rankChip and card.rankChip:IsShown() then
			if (N(card.rankChip:GetWidth()) or 0) > INNER - 74 - (card.favRoom or 0) - 2 then rankDrop = 6 end
			card.rankChip:ClearAllPoints()
			card.rankChip:SetPoint("TOPLEFT", card.row, "TOPLEFT", 74, -(58 + extra + noteH + rankDrop))
			rankH = (N(card.rankChip:GetHeight()) or 18) + 6 + rankDrop
		end
		local rowH = (again and Mod.ROW_AGAIN or 70) + extra + noteH + rankH + drop
		if card.again then
			card.again:ClearAllPoints()
			card.again:SetPoint("TOPLEFT", card.row, "TOPLEFT", 74, -58 - extra - noteH - rankH - drop)
		end
		row:SetHeight(rowH)
		local vigGold = d.vig == true and not d.creator
		card.avatar:SetVertexColor(T.RGB((d.creator or vigGold) and "goldDeep" or "accent"))
		if type(paintVigSurface) == "function" then
			row.vigOpts = row.vigOpts or { base = "card", fillSub = -2, title = card.service, subs = { card.driver, card.note } }
			paintVigSurface(row, vigGold, row.vigOpts)
		end
		if d.creator then
			if not card.crown then card.crown = T.Crown(card.row, 22, d.key) end
			card.crown:ClearAllPoints()
			card.crown:SetPoint("CENTER", card.avatar, "TOP", 0, 2)
			card.crown:Show()
			if card.vigCrown then card.vigCrown:Hide() end
		elseif d.vig then
			if not card.vigCrown then card.vigCrown = T.Crown(card.row, 22, d.key, "gold") end
			card.vigCrown:ClearAllPoints()
			card.vigCrown:SetPoint("CENTER", card.avatar, "TOP", 0, 2)
			card.vigCrown:Show()
			if card.crown then card.crown:Hide() end
		else
			if card.crown then card.crown:Hide() end
			if card.vigCrown then card.vigCrown:Hide() end
		end
		-- a Pioneer Driver's badge on the avatar's corner (the shipped list only; a founder: none)
		local pb = T.ShowPioneer(card, "pioneer", T.PioneerLook(d.key), 16, card.row, true, d.key)
		if pb then
			pb:ClearAllPoints()
			pb:SetPoint("CENTER", card.avatar, "BOTTOMRIGHT", -2, 2)
		end
		-- (2.8.2) a driver whose guild rides are on the house, and we are in that guild: no fare in the price's place (the
		-- big gold slot is a fare's size); the pay line under the driver says "On the house (guild)" and wraps. The price
		-- first, so the headline leaves it room
		local guildRide = type(W.GuildRideWith) == "function" and W.GuildRideWith(d) == true
		card.price:SetText(guildRide and "" or money(d.price))
		local pw = N(card.price:GetStringWidth()) or 0
		card.headline:SetWidth(math.max(120, INNER - math.max(92, math.ceil(pw) + 12)))
		card.headline:SetText(W.Lf("Summon to %s", W.PlaceLabel(d.dest)))
		-- (language rounds) by the second line's real height (its size plus the gap between lines): a fixed 14 left the
		-- second line of "Nach Undercity beschwören" under the card below
		-- (2.6.0, text fit F5) by its real lines at its drawn size (T.LineExtra), with no typed floor: what lies below starts at the
		-- headline's real bottom
		if T.LineExtra then
			s.headExtra = math.ceil(T.LineExtra(card.headline))
		else -- (a /reload with an older file list has no Theme/Stack.lua: one line's step when it wrapped)
			local px = card.headline.wuberPx or "title"
			s.headExtra = card.headline.wuberWrapped and math.ceil(T.DrawnSize(px) + T.Spacing(px)) or 0
		end
		-- (2.8.2) a driver whose guild rides are on the house, and we are in that guild: no fare shown, none to tip on
		local total = guildRide and 0 or ((N(d.price) or 0) + UI.TipFor(N(d.price) or 0, UI.TipPct()))
		local line, tip
		if adv then line, tip = s.savings(d, total) end
		s.savedTip = tip
		s.route:SetMaxWidth(s.wide and (INNER - 46) or INNER)
		if atDest then
			s.route:Hide()
		else
			s.route:Show()
			s.route:Update(d.dest)
		end
		-- the dial when flying is known (the pill's words go under its verdict), else the pill; Simple mode omits both
		local info = adv and Booking.DialInfo(d, total, { line = line }) or nil
		if adv and info then
			s.dial:SetSize(INNER, 88)
			s.dial:Set(info)
		end
		local blocks = {}
		-- (AUD-134 follow-up) the gone card hid the dial and the row: each block is shown or hidden here
		setShown(s.dial, adv and info ~= nil)
		s.dialSimple:Hide()
		row:Show()
		if adv and info then
			s.saved:Hide()
			blocks[#blocks + 1] = { frame = s.dial, h = 88 + (s.dial.extra or 0), dy = -4 }
		elseif adv and line then
			s.saved:SetTag(line)
			if not s.saved:IsShown() then A.FadeIn(s.saved, 0.25) end
			blocks[#blocks + 1] = { frame = s.saved, h = 28, dy = 4 }
		else
			s.saved:Hide()
		end
		-- (2.9.1) WUBER HOUR banner on Confirm card
		if d.wuberHour == true then
			if not s.whBanner then
				local wb = T.Card(card, INNER, 28, { colour = "card", radius = 10, border = "gold" })
				wb.badge = T.Badge(wb, W.L["WUBER HOUR"], "gold")
				wb.badge:SetPoint("LEFT", wb, "LEFT", 8, 0)
				wb.text = T.Text(wb, "caption", "gold", "LEFT")
				wb.text:SetPoint("LEFT", wb.badge, "RIGHT", 8, 0)
				wb.text:SetPoint("RIGHT", wb, "RIGHT", -8, 0)
				wb.text:SetWordWrap(false)
				T.Tip(wb, W.L["WUBER HOUR"], W.L["67s cap and half-price BALLER MODE (2g 50s) locked in when your ride is accepted."])
				s.whBanner = wb
			end
			s.whBanner.badge:SetBadge(W.L["WUBER HOUR"], "gold")
			s.whBanner.text:SetText(W.L["67s cap · 2g 50s BALLER"])
			s.whBanner:Show()
			blocks[#blocks + 1] = { frame = s.whBanner, h = 28 }
		elseif s.whBanner then
			s.whBanner:Hide()
		end
		blocks[#blocks + 1] = { frame = row, h = rowH }
		-- PvP near the summon spot
		local level, secs = UI.DangerOf(d)
		local head, body = UI.DangerLine(level, secs, d.short)
		if head then
			s.pvp:SetCompact(false)
			s.pvp:SetAlert(head, body)
			-- amber for enemies seen, red for a fight
			local tone = level >= 2 and "red" or "amber"
			s.pvp.edge:SetColor(tone)
			s.pvp.ring:SetVertexColor(T.RGB(tone))
			s.pvp.mark:SetTextColor(T.RGB(tone))
			s.pvp.head:SetTextColor(T.RGB(tone))
			if not s.pvp:IsShown() then A.FadeIn(s.pvp, 0.2) end
			blocks[#blocks + 1] = { frame = s.pvp, h = 64 }
		else
			s.pvp:Hide()
		end
		-- a held raincheck for this crew
		local rcId, cover = raincheckFor(d)
		-- (2.8.2) a guild ride on the house takes no raincheck (the driver's book skips it): none offered
		if type(W.GuildRideWith) == "function" and W.GuildRideWith(d) == true then rcId, cover = nil, nil end
		s.rcId, s.rcCover = rcId, cover
		local useRc = rcId and raincheckWanted()
		if rcId then
			s.rc.label:SetText(W.Lf("Use raincheck (covers %s)", money(cover)))
			if s.rc.toggle.on ~= (useRc and true or false) then s.rc.toggle:SetOn(useRc and true or false) end
			s.rc:Show()
			blocks[#blocks + 1] = { frame = s.rc, h = 44 }
			pay:Hide()
		else
			s.rc:Hide()
			pay:Show()
			blocks[#blocks + 1] = { frame = pay, h = 40 }
		end
		local _, wline = requestMacro(d.key, d)
		s.whisper = wline or ("WTB summon to " .. d.dest .. " for " .. money(d.price))
		local why = requestBlock(d.key)
		if not UI.Driver(ui.confirmKey) then why = "gone" end
		local grouped = why == "group"
		setShown(s.warn, grouped)
		setShown(s.leave, grouped)
		if grouped then
			s.warn:SetWidth(180)
			s.warn:SetText(W.L["You're in a group. Leave it so the driver can invite you."])
			blocks[#blocks + 1] = { frame = s.warn, h = 36, dy = 4, also = s.leave }
		elseif why == "here" then
			-- (r53 B) blocked because the rider already stands in the driver's place: say what to do, in the card's width
			local place = type(W.AlreadyAt) == "function" and call(W.AlreadyAt, d.dest) or d.dest
			local cw = N(s.card:GetWidth()) or 0
			s.warn:SetWidth(math.max(180, cw - 2 * PAD))
			s.warn:SetText(W.Lf("This driver summons to %s, where you are now. Go back and pick a driver going somewhere else.", tostring(place)))
			setShown(s.warn, true)
			blocks[#blocks + 1] = { frame = s.warn, h = 4 * (T.DrawnSize("sub") + T.Spacing("sub")), dy = 4 }
		end
		local inside = type(W.InInstance) == "function" and call(W.InInstance) == true
		local due = N(d.price) or 0
		if useRc then due = math.max(0, due - cover) end
		local payText = adv and W.Lf("Trade %s after you arrive", money(d.price))
			or W.Lf("Pay %s by trade when you land. Nothing up front.", money(d.price))
		if guildRide then
			payText = W.L["On the house (guild): nothing to pay, no trade."]
		elseif useRc then
			if due > 0 then
				payText = W.Lf("Raincheck covers %s · trade %s after", money(math.min(cover, N(d.price) or 0)), money(due))
			else
				payText = W.Lf("Raincheck covers %s · nothing to pay", money(math.min(cover, N(d.price) or 0)))
			end
		end
		s.note:SetText(inside and W.L["You're inside: your driver waits until you're out"]
			or (payText .. (d.seats == 0 and W.L[" · group full"] or "")))
		if rcId then s.rc.sub:SetText(s.note.wuberText or payText) end
		-- (2.7.0 time is gold) the verdict at the player's own rate, right under the driver card
		local gold = info and Booking.Gold(info) or nil
		local after
		for i, b in ipairs(blocks) do if b.frame == row then after = i + 1 end end
		placeGold(s, blocks, gold, after or (#blocks + 1))
		Mod.wideBlocks(s, blocks, d, total, line, info, again ~= nil)
		stackCard(s, blocks)
		-- (round 37, REV-r37-1) the map after the sheet and the route header are laid out: the pin keeps clear of the header
		if s.map:IsVisible() then updateMap(s.map, UI.Drivers()) end
		if why == "here" then
			local place = type(W.AlreadyAt) == "function" and call(W.AlreadyAt, d.dest) or d.dest
			s.request:SetLabel(W.Lf("You're already in %s.", tostring(place)))
			s.request:SetActive(false)
		elseif why then
			s.request:SetLabel(BLOCK_TEXT[why] or W.L["Can't request"])
			s.request:SetActive(false)
		else
			local fareWords = guildRide and W.L["On the house"] or money(d.price) -- (2.8.2: a guild ride)
			local label = W.Lf("Request summon · %s", fareWords)
			if inCombat() then
				label = W.Lf("Request summon · %s (in combat: no whisper)", fareWords)
			elseif d.state == "busy" then
				label = W.Lf("Request summon · %s (busy)", fareWords)
			end
			local small = inCombat()
			if s.request.small ~= small then
				s.request.small = small
				T.SetFont(s.request.label, small and "body" or "heading", "bold")
			end
			s.request:SetLabel(label)
			s.request:SetActive(true)
		end
		Mod.sideUpdate()
	end
	-- the unfolded page (Finding shares it)
	local F = UI.Fold
	if type(F) == "table" and type(F.Register) == "function" then
		Mod.side.conf = s
		F.Register("confirm", { build = Mod.foldBuild, layout = Mod.foldLayout })
	end
	return s
end

---------------------------------------------------------------------------
-- Unfolded (SPEC7 2.8 "confirm", also Finding): booking left, the trip on the map right
---------------------------------------------------------------------------

local side = { holder = nil, about = nil, conf = nil, mode = nil, dest = nil }
Mod.side = side
-- "About this driver" (2.3.2, I29: it covered the south of both continents in the side pane): a
-- card in the booking column under the driver card; its top, heading, each line, bottom
local ABOUT = { top = 10, head = 18, line = 16, pad = 8 }
local ABOUT_TIGHT = { top = 4, head = 14, line = 13, pad = 3 } -- folded, when the sheet is full (r19, F3)
Mod.DIAL_SHORT = 62 -- folded, squeezed: the flight card's short form (Booking's layoutDial)
Mod.PVP_COMPACT = 50 -- ... and the PvP warning's compact form (T.AlertCard:SetCompact)
Mod.ROW_AGAIN = 90 -- the driver card's height with the "10th ride with Mia" chip
local DIAL_WIDE = 96 -- the unfolded dial's height (the bigger arc), plus its line under the verdict
local DIAL_LINE = 16

-- Unfolded, when everything still fits over the Request pill: the dial at 324 x 96 and the
-- savings pill under it (the pill's words leave the dial then). blocks: Confirm's stack.
function Mod.widenDial(s, blocks, d, total, line)
	local need = 58 + (s.headExtra or 0)
	for _, b in ipairs(blocks) do need = need + b.h + GAP end
	local room = KitMod.BodyH() - WIDE_TOP - (54 + PAD + 8)
	-- (round 9, S9) the line stays under the verdict as folded (no separate pill): the bigger dial
	-- grows by the line's height
	local h = DIAL_WIDE + (line and DIAL_LINE or 0)
	local rest = need - blocks[1].h
	s.dial:SetSize(INNER, h)
	h = h + (s.dial.extra or 0) -- (round 22, C1) a verdict wrapped onto two lines
	if rest + h > room then
		s.dial:SetSize(INNER, 88)
		blocks[1].h = 88 + (s.dial.extra or 0)
		return false
	end
	blocks[1].h = h
	return true
end

-- the rides with this driver in the trips kept
local function ridesWith(d)
	local n = 0
	local trips = (W.db and type(W.db.rides) == "table") and W.db.rides or {}
	for _, t in ipairs(trips) do
		if type(t) == "table" and (S(t.driverKey) == d.key or (S(t.driver) and W.Key(S(t.driver)) == d.key)) then n = n + 1 end
	end
	return n
end

-- (I29) "10th ride with Mia" for a returning rider, else nil
function Mod.againLine(d)
	if type(d) ~= "table" or not d.key then return nil end
	local n = ridesWith(d)
	if n < 1 then return nil end
	return W.Lf("%s ride with %s", ordinal(n + 1), tostring(d.short or d.who or ""))
end

-- "About this driver": rides with you (the trips kept), the fare against the usual one to that
-- place (3 or more drivers go there), who clicks the portal. Unknown lines are left out.
local function aboutLines(d)
	local lines = {}
	local n = ridesWith(d)
	lines[1] = n == 0 and W.Lf("Your first ride with %s", d.short) or W.Lf("%s ride with %s", ordinal(n + 1), d.short)
	local prices = {}
	for _, o in ipairs(UI.Drivers()) do
		local p = N(o.price)
		if p and o.dest and (o.dest == d.dest or (type(W.SamePlace) == "function" and call(W.SamePlace, o.dest, d.dest) == true)) then
			prices[#prices + 1] = p
		end
	end
	local price = N(d.price)
	if price and #prices >= 3 then
		table.sort(prices)
		local usual = prices[math.floor((#prices + 1) / 2)]
		local diff = price - usual
		if math.abs(diff) < 100 then
			lines[#lines + 1] = W.Lf("The usual fare to %s (%s)", W.PlaceLabel(d.dest), money(usual))
		elseif diff < 0 then
			lines[#lines + 1] = W.Lf("%s under the usual %s to %s", money(-diff), money(usual), W.PlaceLabel(d.dest))
		else
			lines[#lines + 1] = W.Lf("%s over the usual %s to %s", money(diff), money(usual), W.PlaceLabel(d.dest))
		end
	end
	local team = N(d.team) -- (nil: crew unknown, a told row: no line)
	if team then lines[#lines + 1] = team >= 3 and W.L["Their crew clicks the portal"] or W.L["Bring friends to click the portal"] end
	return lines
end
Mod.aboutLines = aboutLines

-- (I29) the "10th ride with Mia" chip under the driver line (made the first time it is wanted)
function Mod.againChip(card)
	if card.again then return card.again end
	local c = T.Chip(card.row, "", "muted")
	c:SetPoint("TOPLEFT", card.row, "TOPLEFT", 74, -58)
	c:EnableMouse(true)
	T.Tip(c, W.L["Rides with this driver"], W.L["Counted from the trips Wuber keeps on this account."])
	c:Hide()
	card.again = c
	return c
end

-- the card (made on the first unfold, in Confirm's sheet; placed by Confirm's stack, unfolded only)
function Mod.aboutBuild(card)
	local a = T.Card(card, INNER, 60, { colour = "card", radius = 16, shadow = false })
	a.head = T.Text(a, "sub", "white", "LEFT", "bold")
	a.head:SetPoint("TOPLEFT", a, "TOPLEFT", 16, -ABOUT.top)
	a.head:SetText(W.L["About this driver"])
	a.lines = {}
	for i = 1, 3 do
		local fs = T.Text(a, "caption", "muted", "LEFT", "regular")
		fs:SetPoint("TOPLEFT", a, "TOPLEFT", 16, -(ABOUT.top + ABOUT.head + (i - 1) * ABOUT.line))
		fs:SetWidth(INNER - 32)
		a.lines[i] = fs
	end
	a:EnableMouse(true)
	T.Tip(a, W.L["About this driver"], W.L["Your rides with this driver (the trips Wuber keeps) and their fare against other drivers to the same place."])
	a:Hide()
	side.about = a
end

-- the heading and lines at one of the spacings (ABOUT, or ABOUT_TIGHT folded when the sheet is full);
-- both paths call it so a tight folded layout never leaves the unfolded card's lines too close
local function placeAbout(a, m)
	a.head:ClearAllPoints()
	a.head:SetPoint("TOPLEFT", a, "TOPLEFT", 16, -m.top)
	for i, fs in ipairs(a.lines) do
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", a, "TOPLEFT", 16, -(m.top + m.head + (i - 1) * m.line))
	end
end

-- (2.3.2, S3) folded, "About this driver" shows too when the sheet has the room (the card is made the first time it
-- is wanted). Every line stays while a tighter card or the short flight card makes the room; only then the fare
-- line, then the crew line, leave. Nothing is made when it can't fit.
function Mod.foldedAbout(s, blocks, d, again)
	local a = side.about
	if not W.Advanced() then
		if a then a:Hide() end
		return
	end
	local lines = aboutLines(d)
	if again then table.remove(lines, 1) end
	local room = KitMod.BodyH() - 100 - (54 + PAD + 8)
	local need = 58 + (s.headExtra or 0)
	for _, b in ipairs(blocks) do need = need + b.h + GAP end
	local at = #blocks
	for i, b in ipairs(blocks) do
		if b.frame == s.card.row then at = i end
	end
	-- (r19, F3) with the flight card and a PvP warning both up the card was dropped (a reviewer's
	-- shot 8). Tiers: as is; then a tighter card, one line only. The
	-- "how you pay" row always stays (what you trade matters more); if neither fits, About is hidden.
	local tight = false
	local h
	local function sized(m, n) return m.top + m.head + n * m.line + m.pad end
	local function find(n0, base)
		local n = n0
		while n >= 1 do
			if base + sized(tight and ABOUT_TIGHT or ABOUT, n) + GAP <= room then return n end
			n = n - 1
		end
		return 0
	end
	-- the fare line, then the crew line, leave first (the trimmed set keeps the last)
	local function trim(n)
		while #lines > n do table.remove(lines, #lines > 2 and 2 or #lines) end
	end
	local n = find(#lines, need)
	-- what the short flight card (62) and the compact PvP warning (50) give back, same words
	-- (r46, REV-r46-1) a wrapped headline takes that room: About steps aside rather than the flight card going short
	local save = 0
	if (s.headExtra or 0) == 0 then
		for _, b in ipairs(blocks) do
			-- b.h already includes the wrapped verdict line (dial.extra), which the short card keeps
			local short = Mod.DIAL_SHORT + (s.dial and s.dial.extra or 0)
			if b.frame == s.dial and b.h > short then save = save + b.h - short end
			if b.frame == s.pvp and b.h > Mod.PVP_COMPACT then save = save + b.h - Mod.PVP_COMPACT end
		end
	end
	local squeezed = false
	-- (decisions X3) no line leaves while the sheet can still make the room: first the tighter card with every
	-- line, then the short flight card too (a driver line that wrapped took 13 off the sheet and the crew line went)
	if n < #lines then
		tight = true
		if find(#lines, need) == #lines then
			n = #lines
		elseif save > 0 and find(#lines, need - save) == #lines then
			n = #lines
			squeezed = true
		else
			tight = false
		end
	end
	if n < 1 then
		tight = true
		n = find(#lines, need)
	end
	-- last tier: the flight card goes short and the PvP warning compact for the lines that still fit
	if n < 1 and save > 0 then
		n = find(#lines, need - save)
		squeezed = n >= 1
	end
	if n < 1 then
		tight = false
		if a then a:Hide() end
		return
	end
	if squeezed then
		for _, b in ipairs(blocks) do
			if b.frame == s.dial and b.h > Mod.DIAL_SHORT then
				s.dial:SetSize(INNER, Mod.DIAL_SHORT)
				b.h = Mod.DIAL_SHORT + (s.dial.extra or 0)
			elseif b.frame == s.pvp and b.h > Mod.PVP_COMPACT then
				b.h = Mod.PVP_COMPACT
				s.pvp:SetCompact(true)
			end
		end
	end
	trim(n)
	if not a then
		Mod.aboutBuild(s.card)
		a = side.about
	end
	local m = tight and ABOUT_TIGHT or ABOUT
	h = sized(m, #lines)
	table.insert(blocks, at + 1, { frame = a, h = h })
	a:SetHeight(h)
	placeAbout(a, m)
	for i, fs in ipairs(a.lines) do
		fs:SetText(lines[i] or "")
		setShown(fs, lines[i] ~= nil)
	end
	if not a:IsShown() then A.FadeIn(a, 0.2) end
end

-- (I29) unfolded, "About this driver" goes under the driver card when the column has room; it
-- comes before the bigger dial (the dial stays 88 when both don't fit). Folded it shows when it fits (foldedAbout).
-- again: the driver card already says "10th ride with Mia" (the card leaves that line out).
function Mod.wideBlocks(s, blocks, d, total, line, info, again)
	local a = side.about
	if not W.Advanced() then
		if a then a:Hide() end
		return
	end
	if not s.wide then
		Mod.foldedAbout(s, blocks, d, again)
		return
	end
	if not a then
		if info then Mod.widenDial(s, blocks, d, total, line) end
		return
	end
	local lines = aboutLines(d)
	if again then table.remove(lines, 1) end
	local h = ABOUT.top + ABOUT.head + #lines * ABOUT.line + ABOUT.pad
	local at = #blocks
	for i, b in ipairs(blocks) do
		if b.frame == s.card.row then at = i end
	end
	table.insert(blocks, at + 1, { frame = a, h = h })
	local need = 58 + (s.headExtra or 0)
	for _, b in ipairs(blocks) do need = need + b.h + GAP end
	local room = KitMod.BodyH() - WIDE_TOP - (54 + PAD + 8)
	local fits = (info and Mod.widenDial(s, blocks, d, total, line)) or need <= room
	if not fits then
		table.remove(blocks, at + 1)
		a:Hide()
		if info then Mod.widenDial(s, blocks, d, total, line) end
		return
	end
	a:SetHeight(h)
	placeAbout(a, ABOUT)
	for i, fs in ipairs(a.lines) do
		fs:SetText(lines[i] or "")
		setShown(fs, lines[i] ~= nil)
	end
	if not a:IsShown() then A.FadeIn(a, 0.2) end
end

-- the side pane's holder (made on the first unfold): the map docks there; About this driver is
-- made now too (in the booking column)
function Mod.foldBuild(holder)
	side.holder = holder
	if side.conf and not side.about then Mod.aboutBuild(side.conf.card) end
end

-- the side pane for the page's driver: the route on the map, Here or World, the card
function Mod.sideUpdate()
	local s = side.conf
	if not (s and s.wide and side.holder) then return end
	local d, dest, atDest
	if ui.screen == "finding" then
		local rv = rideView()
		d = rv and UI.Driver(rv.driverKey) or nil
		dest = rv and rv.dest or nil
		atDest = d and dest and requestBlock(d.key) == "here"
	elseif ui.placeName and not ui.confirmKey then
		dest = ui.placeName
		atDest = dest and placeBlock(dest) == "here"
	else
		d = UI.Driver(ui.confirmKey) or s.last
		dest = d and d.dest or nil
		atDest = d and dest and requestBlock(d.key) == "here"
	end
	s.map.routeDest = (not atDest) and dest or nil
	if s.map:IsVisible() then updateMap(s.map, UI.Drivers()) end
	-- (round 12, item 9) World first, else the rider's last pick on Here/World (WorldMap.Wanted)
	local WorldMod = W.Mod("UI.Rider.WorldMap")
	if side.dest ~= (dest or false) and type(WorldMod) == "table" and type(WorldMod.Show) == "function" then
		side.dest = dest or false
		local mode = type(WorldMod.Wanted) == "function" and WorldMod.Wanted() or "world"
		WorldMod.Show(mode, { holder = side.holder, route = dest and { to = dest } or false, focus = dest or false })
	end
end

-- folded: Confirm's map back on its strip; unfolded: docked in the side pane under Here/World
function Mod.foldLayout(unfolded, holder)
	local s = side.conf
	if not s then return end
	s.wide = unfolded and true or false
	local WorldMod = W.Mod("UI.Rider.WorldMap")
	-- (round 9, S9) unfolded: the route beside the back button, one header row; no grab handle
	s.route:ClearAllPoints()
	if s.wide then
		s.route:SetPoint("LEFT", s.back, "RIGHT", 10, 0)
	else
		s.route:SetPoint("BOTTOMLEFT", s.card, "TOPLEFT", PAD, 8)
	end
	setShown(s.card.grab, not s.wide)
	if s.wide then
		HomeMapMod.Dock(s.map, holder)
		if type(WorldMod) == "table" and type(WorldMod.Build) == "function" then WorldMod.Build(holder, { here = s.map }) end
	else
		HomeMapMod.Undock(s.map)
		s.dial:SetSize(INNER, 88)
	end
	side.dest = nil
	updateMap(s.map, UI.Drivers())
	Mod.sideUpdate()
	UI.Refresh(true)
end

---------------------------------------------------------------------------
-- Want-to-go bounties (SPEC7 5.3, rider side): when nobody summons to a searched place, pin a
-- bounty (a wish, never a payment) so drivers see it; a chip on Home while it lasts. The wire
-- and the rules (one active, 30 min, ends when you book or a driver starts serving it) are
-- W.Bounty's (Net.Bounty); Home only asks and shows.
---------------------------------------------------------------------------

UI.BOUNTY_PICKS = { 5000, 7500, 10000 }
W.LWords(function() UI.BOUNTY_NOTE = W.L["A bounty is a wish, not a payment. You still pay the driver's fare."] end)
local BOUNTY_TTL = 30 * 60

-- the rider's active bounty: { place, copper, at, sends } or nil
function UI.BountyMine()
	local B = W.Bounty
	if type(B) ~= "table" or type(B.Mine) ~= "function" then return nil end
	local b = call(B.Mine)
	if type(b) ~= "table" or not S(b.place) then return nil end
	return b
end

-- A searched place a bounty can be pinned for: a known place (not a zone) no open driver serves.
function UI.BountyPlace(place, all)
	place = S(place)
	if not place then return nil end
	local B = W.Bounty
	if type(B) == "table" and type(B.Place) == "function" then
		place = S(call(B.Place, place))
		if not place then return nil end
	end
	if type(W.ExactPlace) ~= "function" then return nil end
	local p = call(W.ExactPlace, place)
	if type(p) ~= "table" or p.kind == "zone" or not S(p.name) then return nil end
	for _, d in ipairs(all or UI.Drivers()) do
		if d.state == "open" then
			local same = type(W.SamePlace) == "function" and call(W.SamePlace, d.dest, p.name)
			if same == true or d.dest:lower() == p.name:lower() then return nil end
		end
	end
	return p.name
end

function UI.PinBounty(place, copper)
	local B = W.Bounty
	copper = N(copper)
	if not (place and copper and copper > 0) or type(B) ~= "table" or type(B.Pin) ~= "function" then return false end
	-- (Net.Bounty also watches the place: the "now summons" toast tells you when someone serves it)
	local ok, why = call(B.Pin, place, copper)
	if ok then
		ui.bountyPlace = place
		UI.Toast(W.Lf("Bounty pinned: drivers see you want %s", W.PlaceLabel(place)), "watch", nil, true) -- (the answer to the click: never held back)
	else
		local WHY = { served = W.L["Someone summons there now: book them"], ride = W.L["Not during a ride"], place = W.L["Pick a town or city"] }
		UI.Toast(WHY[S(why) or ""] or W.L["Couldn't pin a bounty right now"], "warn")
	end
	UI.Refresh(true)
	return ok and true or false
end

function UI.CancelBounty()
	local B = W.Bounty
	local ok = type(B) == "table" and type(B.Cancel) == "function" and call(B.Cancel)
	ui.bountyPlace = nil
	if ok then UI.Toast(W.L["Bounty taken down"], "info") end
	UI.Refresh(true)
	return ok and true or false
end

local function minutesLeft(b)
	local t = type(time) == "function" and time() or 0
	local left = N(b.left) or ((N(b.at) or t) + BOUNTY_TTL - t)
	return math.max(1, math.ceil(left / 60))
end

-- the quick picks and Pin, inside the empty state
local function buildBounty(e)
	local bb = CreateFrame("Frame", nil, e)
	bb:SetSize(INNER, 120)
	bb:SetPoint("TOPLEFT", e, "TOPLEFT", PAD, -74)
	bb.picks = {}
	local labels = { "50s", "75s", "1g", "Custom" }
	-- (#268) each pick as wide as its words as the game draws them (about 6% over the font table) plus the pill's two ends, the
	-- spare shared evenly: "Custom" is cut in four equal parts at the maintainer's size
	local need, sum = {}, 0
	for i, label in ipairs(labels) do
		need[i] = math.ceil((tonumber(T.MeasureText(label == "Custom" and W.L["Custom"] or label, "sub", "medium")) or 40) * 1.07) + 30 + 2
		sum = sum + need[i]
	end
	local spare = (INNER - 3 * 8 - sum) / #labels
	local px = 0
	for i, label in ipairs(labels) do
		local PW = spare >= 0 and need[i] + spare or need[i] * (INNER - 3 * 8) / sum
		local b = T.Pill(bb, label == "Custom" and W.L["Custom"] or label, "dark", PW, 30) -- "Custom" is also the identity compared below
		b:SetPoint("TOPLEFT", bb, "TOPLEFT", px, 0)
		px = px + PW + 8
		b.copper = UI.BOUNTY_PICKS[i]
		safeScript(b, "OnClick", function(self)
			-- (round 13, I23) while the bounty is up its lit price is only a mark
			local up = UI.BountyMine()
			if up and bb.place and W.SamePlace and call(W.SamePlace, up.place, bb.place) == true then return end
			if self.copper then
				bb.copper = self.copper
				bb.custom:Hide()
			else
				-- (2.3.2) the box keeps its text: the state follows it (Enter on unchanged text commits nothing)
				bb.copper = bb.custom:Text() ~= "" and W.ParseMoney(S(bb.custom:Text()) or "") or nil
				bb.custom:Show()
				Try(bb.custom.edit, "SetFocus")
			end
			bb.Paint()
		end)
		T.Tip(b, label == "Custom" and W.L["Your own amount"] or W.Lf("Pledge %s", label), W.L["What you'd like to pay for a summon there. Drivers see it; nothing is paid now."])
		bb.picks[i] = b
	end
	bb.custom = T.Field(bb, 120, 30, { max = 12, placeholder = "e.g. 60s", size = "caption", onCommit = function(text)
		bb.copper = W.ParseMoney(S(text) or "")
		bb.Paint()
	end })
	bb.custom:SetPoint("TOPLEFT", bb, "TOPLEFT", 0, -38)
	T.Tip(bb.custom.edit, W.L["Your own amount"], W.L["Type an amount like 60s or 1g 20s, then press Enter."])
	bb.custom:Hide()
	-- (design 2) "Pin <price>" is Home's main button while a bounty is being set: at the foot of the empty state
	-- (which ends 8 above the page's bottom), not beside the amounts. It hides while your bounty for this place is
	-- up: "Take down" is then the link on your bounty's row.
	bb.pin = T.MainButton(bb, W.L["Pin"])
	bb.pin:ClearAllPoints()
	bb.pin:SetPoint("BOTTOMLEFT", e, "BOTTOMLEFT", T.MAIN.side, T.MAIN.foot - 8)
	bb.pin:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -T.MAIN.side, T.MAIN.foot - 8)
	safeScript(bb.pin, "OnClick", function(self)
		if self.inactive then return end
		local mine = UI.BountyMine()
		if mine and bb.place and W.SamePlace and call(W.SamePlace, mine.place, bb.place) then
			UI.CancelBounty()
		else
			UI.PinBounty(bb.place, bb.copper)
		end
	end)
	T.Tip(bb.pin, W.L["Pin a bounty"], function()
		return W.Lf("Drivers nearby see that you want %s for about %s for 30 minutes. %s", W.PlaceLabel(bb.place) or W.L["this place"], money(bb.copper or 0), UI.BOUNTY_NOTE)
	end)
	bb.note = T.Text(bb, "caption", "muted", "LEFT", "regular")
	bb.note:SetPoint("TOPLEFT", bb, "TOPLEFT", 0, -40)
	bb.note:SetWidth(INNER)
	Try(bb.note, "SetWordWrap", true)
	bb.note:SetText(UI.BOUNTY_NOTE)
	function bb.Paint()
		local mine = UI.BountyMine()
		local pinned = mine and bb.place and W.SamePlace and call(W.SamePlace, mine.place, bb.place) == true
		-- (round 13, I23) a bounty up: its price lit (Custom for an amount of your own), the others
		-- quiet; Take down is a quiet button (gold is for pinning)
		local live = pinned and N(mine.copper) or nil
		local pick
		for _, b in ipairs(bb.picks) do if live and b.copper == live then pick = b end end
		for _, b in ipairs(bb.picks) do
			local on
			if live then
				on = b == pick or (not pick and not b.copper)
			else
				on = (b.copper and b.copper == bb.copper) or (not b.copper and bb.custom:IsShown())
			end
			b:SetStyle(on and "violet" or "ghost")
			b:SetActive(not pinned or on)
		end
		setShown(bb.pin, not pinned)
		if not pinned then
			bb.pin:SetLabel(bb.copper and W.Lf("Pin %s", money(bb.copper)) or W.L["Pin"])
			bb.pin:SetActive(bb.copper ~= nil and bb.copper > 0)
		end
		-- the note sits under the amounts, or under the box for an amount of your own
		bb.note:ClearAllPoints()
		bb.note:SetPoint("TOPLEFT", bb, "TOPLEFT", 0, bb.custom:IsShown() and -78 or -40)
	end
	bb.copper = UI.BOUNTY_PICKS[1]
	bb:Hide()
	return bb
end

-- (design 2) Your bounty, at the top of the list: a plain row of a card of its own: coin, "Your bounty: 50s for
-- Gadgetzan", the minutes left under it, and "Take down" as a link (c.close; no x). c.text is the row's title.
local function buildBountyChip(content)
	local c = T.FlatCard(T.RowGroup(content, INNER)) -- (2.6.0 look) flat on the sheet, a line edge
	c:SetFrameLevel(content:GetFrameLevel() + 3)
	local tipBody = function()
		return W.Lf("Drivers see that you want this place. It ends when you book a ride, a driver starts serving it, you take it down, or after 30 minutes. %s", UI.BOUNTY_NOTE)
	end
	c.row = c:Row({ icon = "coin", title = "", sub = "", right = "button", value = W.L["Take down"],
		onClick = function() UI.CancelBounty() end, tip = { title = W.L["Your bounty"], body = tipBody } })
	c.text, c.close = c.row.title, c.row.button
	c.close:SetStyle("ghost")
	T.Tip(c.close, W.L["Take the bounty down"], W.L["Drivers stop seeing it."])
	c:Hide()
	return c
end

---------------------------------------------------------------------------
-- "Where to?" (Ride home's first view): four places, Summon me and the way to the whole list. s: Home's screen table
---------------------------------------------------------------------------

local function samePlace(a, b) return a and b and (type(W.SamePlace) == "function" and call(W.SamePlace, a, b) == true or a:lower() == b:lower()) or false end
local function whereMaxCopper()
	local g = tonumber(W.db and W.db.bookMaxGold)
	return math.max(1, math.min(20, math.floor(((g and g == g) and g or 10) + 0.5))) * 10000
end
local function isOpenBookable(d) return type(d) == "table" and d.state == "open" and (not W.myKey or d.key ~= W.myKey) and not (type(W.IsHidden) == "function" and call(W.IsHidden, d.key)) end
local function pickWhereTiles(all)
	local maxC, counts, uCounts, minPrice, order, openTotal = whereMaxCopper(), {}, {}, {}, {}, 0
	for _, d in ipairs(all or {}) do
		if isOpenBookable(d) then
			local dest = S(d.dest)
			local price = N(d.price) or 0
			if price <= maxC then openTotal = openTotal + 1 end
			if dest and dest ~= "" and dest ~= "Unknown" then
				local p = type(W.FindPlace) == "function" and call(W.FindPlace, dest) or nil
				local name = type(p) == "table" and S(p.name) or dest
				if not counts[name] then counts[name], uCounts[name], order[#order + 1] = 0, 0, name end
				counts[name] = counts[name] + 1
				if price <= maxC then uCounts[name] = uCounts[name] + 1; if not minPrice[name] or price < minPrice[name] then minPrice[name] = price end end
			end
		end
	end
	table.sort(order, function(a, b)
		if (uCounts[a] > 0) ~= (uCounts[b] > 0) then return uCounts[a] > 0 end
		if counts[a] ~= counts[b] then return counts[a] > counts[b] end
		return a < b
	end)
	local picks, seen = {}, {}
	local function addPlace(place, title)
		if not place or #picks >= 3 or call(W.PlaceUsable, place) == false then return end -- (2.7.0: never another faction's own town)
		for _, k in ipairs(seen) do if samePlace(k, place) then return end end
		seen[#seen + 1] = place
		local lp = minPrice[place]
		if not lp then for name, p in pairs(minPrice) do if samePlace(name, place) then lp = p break end end end
		picks[#picks + 1] = { place = place, minPrice = lp, title = title }
	end
	if type(CardsMod.forYouVisible) == "function" then
		for _, it in ipairs(CardsMod.forYouVisible()) do addPlace(it.place) end
	end
	addPlace(usualPlace())
	for _, name in ipairs(order) do addPlace(name) end
	local caps = (type(W.Faction) == "function" and call(W.Faction) or "") == "A" and ALLIANCE_CAPITALS or HORDE_CAPITALS
	for _, cap in ipairs(caps) do addPlace(cap) end
	return picks, openTotal, maxC
end

local function whereText(parent, size, colour, justify, weight, w)
	local fs = T.Text(parent, size, colour, justify, weight); fs:SetWidth(w); Try(fs, "SetWordWrap", true); Try(fs, "SetMaxLines", 0); return fs
end

local function buildWhere(s, sheet)
	local w = CreateFrame("Frame", nil, sheet)
	w:SetPoint("TOPLEFT", sheet, "TOPLEFT", 0, -14); w:SetPoint("BOTTOMRIGHT", sheet, "BOTTOMRIGHT", 0, 0)
	safeScript(w, "OnHide", function() if ui.armedPlace and ui.armedPlace.button == w.go and type(UI.ArmPlaceRequest) == "function" then UI.ArmPlaceRequest(nil) end end)
	w.heading = T.Text(w, "heading", "white", "LEFT", "bold")
	w.heading:SetPoint("TOPLEFT", w, "TOPLEFT", PAD, -8); w.heading:SetWidth(INNER); w.heading:SetText(W.L["Where to?"]); T.FitOrWrap(w.heading)
	w.count = whereText(w, "sub", "muted", "LEFT", "regular", INNER); w.count:SetPoint("TOPLEFT", w.heading, "BOTTOMLEFT", 0, -2)
	local grid = CreateFrame("Frame", nil, w)
	grid:SetSize(INNER, 120); grid:SetPoint("TOPLEFT", w.count, "BOTTOMLEFT", 0, -6)
	w.grid, w.tiles = grid, {}
	local tileW = math.floor((INNER - 8) / 2)
	for i = 1, 4 do
		local t = CreateFrame("Button", nil, grid)
		t:SetSize(tileW, 54); t:RegisterForClicks("LeftButtonUp")
		t.bg, t.edge = T.Rounded(t, "card", 14, "BACKGROUND", 0), T.Rounded(t, "line", 15, "BACKGROUND", -1, 1)
		if type(T.Glass) == "function" then T.Glass(t.bg) end
		t.title = whereText(t, "body", "white", "LEFT", "bold", tileW - 24); t.title:SetPoint("TOPLEFT", t, "TOPLEFT", 12, -10)
		t.sub = whereText(t, "sub", "muted", "LEFT", "regular", tileW - 24); t.sub:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -3)
		T.Press(t, { fill = t.bg })
		safeScript(t, "OnClick", function(self)
			if self.somewhere then ui.homeList = true; if type(UI.RefreshNow) == "function" then UI.RefreshNow() else UI.Refresh(true) end; if s.search and s.search.edit then s.search.edit:SetFocus() end
			elseif self.place then ui.wherePlace = self.place; UI.Refresh(true) end
		end)
		w.tiles[i] = t
	end
	w.tiles[4].somewhere = true
	local go = T.Pill(w, "", "primary", INNER, 52)
	go:ClearAllPoints(); go:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -6); go.label:Hide()
	go.title = whereText(go, "body", "ink", "CENTER", "bold", INNER - 24); go.title:SetPoint("TOP", go, "TOP", 0, -8)
	go.sub = whereText(go, "sub", "ink", "CENTER", "regular", INNER - 24); go.sub:SetPoint("TOP", go.title, "BOTTOM", 0, -2)
	safeScript(go, "OnClick", function(self)
		if not self.place then return end
		if self.grey then toggleWatch(self.place) return end
		if W.net and W.net.cantSend then ui.homeList = true; UI.SetSearch(self.place) end
	end)
	w.go = go
	w.pay1 = whereText(w, "sub", "muted", "CENTER", "regular", INNER); w.pay1:SetPoint("TOP", go, "BOTTOM", 0, -4)
	w.pay2 = whereText(w, "sub", "muted", "CENTER", "regular", INNER); w.pay2:SetPoint("TOP", w.pay1, "BOTTOM", 0, -2)
	local allBtn = T.Pill(w, W.L["See all drivers"], "ghost", 220, 24)
	allBtn:ClearAllPoints(); allBtn:SetPoint("BOTTOM", w, "BOTTOM", 0, 4); allBtn.label:SetTextColor(T.RGB("glow"))
	safeScript(allBtn, "OnClick", function() ui.homeList = true; UI.Refresh(true) end)
	w.allBtn = allBtn; setShown(w, false)
	return w
end

local function updateWhere(s, all)
	if W.RINGS_ON then local kept = {} for _, d in ipairs(all or {}) do if not W.Mod("Net.RingRider").isTold(W.drivers[d.key]) then kept[#kept + 1] = d end end all = kept end -- rings
	local w = s.where
	local picks, openTotal, maxC = pickWhereTiles(all)
	if W.RINGS_ON then ui.whereTiles, ui.whereOpen = {}, openTotal for i = 1, 3 do if picks[i] then ui.whereTiles[i] = { place = picks[i].place, served = picks[i].minPrice ~= nil } end end end -- rings
	local chanText = W.ChannelNote and W.ChannelNote() or nil -- (2.8: off Wuber's own channel; gold, and clear of the chip beside the heading)
	w.count:SetTextColor(T.RGB(chanText and "gold" or "muted"))
	w.countGap = chanText and 8 or 2 -- (UI.FlightMap.WhereChip places the line under the heading)
	if not UI.FlightMap then w.count:ClearAllPoints(); w.count:SetPoint("TOPLEFT", w.heading, "BOTTOMLEFT", 0, -w.countGap) end
	w.count:SetText(chanText or openTotal == 0 and W.L["No driver is open right now."] or W.Plural(openTotal, "%d driver open right now", "%d drivers open right now"))
	local selected, found = ui.wherePlace, false
	for _, pk in ipairs(picks) do if samePlace(pk.place, selected) then selected, found = pk.place, true break end end
	if not found then selected = picks[1] and picks[1].place or nil end
	ui.wherePlace, w.selectedPlace = selected, selected
	local tileW = math.floor((INNER - 8) / 2)
	local function tileHeight(t)
		return math.max(54, 23 + math.max(T.DrawnSize("body"), math.ceil(N(t.title:GetStringHeight()) or 0)) + math.max(T.DrawnSize("sub"), math.ceil(N(t.sub:GetStringHeight()) or 0)))
	end
	for i = 1, 3 do
		local t, pk = w.tiles[i], picks[i]
		if pk then
			t.place, t.grey, t.selected = pk.place, pk.minPrice == nil, samePlace(pk.place, selected)
			t.title:SetText(pk.title or W.PlaceLabel(pk.place)); t.title:SetTextColor(T.RGB(t.grey and "muted" or "white"))
			t.sub:SetText(t.grey and W.L["no driver yet"] or W.Lf("from %s", money(pk.minPrice)))
			t.sub:SetTextColor(T.RGB("muted")); t.edge:SetColor(t.selected and "accent" or "line"); t.bg:SetColor(t.selected and "hover" or "card"); setShown(t, true)
		else t.place = nil; setShown(t, false) end
	end
	local t4 = w.tiles[4]
	t4.title:SetText(W.L["Somewhere else"]); t4.sub:SetText(W.L["search"]); t4.edge:SetColor("line"); t4.bg:SetColor("card")
	local h1 = math.max(tileHeight(w.tiles[1]), w.tiles[2]:IsShown() and tileHeight(w.tiles[2]) or 54)
	local h2 = math.max(w.tiles[3]:IsShown() and tileHeight(w.tiles[3]) or 54, tileHeight(t4))
	for i = 1, 4 do
		local t, row, col = w.tiles[i], i <= 2 and 1 or 2, (i == 1 or i == 3) and 1 or 2
		t:SetSize(tileW, row == 1 and h1 or h2); t:ClearAllPoints()
		t:SetPoint("TOPLEFT", w.grid, "TOPLEFT", (col - 1) * (tileW + 8), row == 1 and 0 or -(h1 + 8))
	end
	w.grid:SetHeight(h1 + 8 + h2)
	local selGrey = true
	for i = 1, 3 do if w.tiles[i]:IsShown() and samePlace(w.tiles[i].place, selected) then selGrey = w.tiles[i].grey break end end
	local go, placeLabel = w.go, selected and W.PlaceLabel(selected) or ""
	go.place, go.grey = selected, selGrey
	if selGrey or not selected then
		if type(UI.ArmPlaceRequest) == "function" then UI.ArmPlaceRequest(nil) end
		go.title:ClearAllPoints(); go.title:SetPoint("CENTER", go, "CENTER", 0, 0); go.title:SetText(W.L["Tell me when a driver opens"]); setShown(go.sub, false)
		go:SetHeight(math.max(46, (N(go.title:GetStringHeight()) or 16) + 20)); setShown(w.pay1, false); setShown(w.pay2, false)
	else
		local plan = type(W.Booking) == "table" and type(W.Booking.Plan) == "function" and call(W.Booking.Plan, selected, maxC) or nil
		local lo, hi
		for _, entry in ipairs(plan and plan.drivers or {}) do local p = N(entry.price) or 0; if not lo or p < lo then lo = p end; if not hi or p > hi then hi = p end end
		if not lo then
			for _, d in ipairs(all or {}) do
				local p = isOpenBookable(d) and samePlace(d.dest, selected) and (N(d.price) or 0) or nil
				if p and p <= maxC then if not lo or p < lo then lo = p end; if not hi or p > hi then hi = p end end
			end
		end
		local priceText = (lo and hi) and (lo == hi and money(hi) or W.Lf("up to %s", money(hi))) or ""
		go.title:ClearAllPoints(); go.title:SetPoint("TOP", go, "TOP", 0, -8)
		go.title:SetText(W.L["Summon me"]); go.sub:SetText(W.Lf("to %s · %s", placeLabel, priceText)); setShown(go.sub, true)
		go:SetHeight(math.max(52, 18 + math.max(T.DrawnSize("body"), math.ceil(N(go.title:GetStringHeight()) or 0)) + math.max(T.DrawnSize("sub"), math.ceil(N(go.sub:GetStringHeight()) or 0))))
		w.pay1:SetText(W.L["Wuber picks the best open driver."]); w.pay2:SetText(W.Lf("Pay %s by trade when you land. Nothing up front.", priceText))
		setShown(w.pay1, true); setShown(w.pay2, true)
		if type(UI.ArmPlaceRequest) == "function" then UI.ArmPlaceRequest((not (W.net and W.net.cantSend)) and go or nil, selected, hi) end
	end
	if UI.FlightMap then UI.FlightMap.WhereSlot(w, w.allBtn, w.pay2:IsShown() and w.pay2 or go) UI.FlightMap.WhereChip(w) end
end

---------------------------------------------------------------------------
-- Named acts: two more ways to ask for a summon. Home's main button and raid card call Acts.raidAsk; Done pins the wish by
-- itself when nobody could take the ride (Acts.pinFor: true when it is pinned now)
---------------------------------------------------------------------------

local function raidAction()
	local DRr = W.Drive
	local info = UI.RaidHere()
	if not info then return end
	if info.queued then
		call(DRr.RaidCancel)
		UI.Toast(W.L["You're off the summon list"], "info")
	else
		local ok, why = call(DRr.RaidAsk)
		if ok == false then UI.Toast(S(why) or W.L["Couldn't ask right now"], "warn") else UI.Toast(W.Lf("Asked %s's Warlocks for a summon", W.ShowName(info.runner, "driver")), "found") end
	end
	UI.Refresh(true)
end

local SELF_PIN_GAP = 30 * 60

local function nowSec()
	return type(time) == "function" and time() or 0
end

local function placeKey(place)
	if not place then return nil end
	if type(W.PlaceKey) == "function" then
		local k = call(W.PlaceKey, place)
		if type(k) == "string" and k ~= "" then return k end
	end
	return place:lower()
end

local function selfPinStore()
	local holder = type(W.db) == "table" and W.db or ui
	if type(holder.selfPinAt) ~= "table" then holder.selfPinAt = {} end
	return holder.selfPinAt
end

local function tryAutoPin(place)
	if not S(place) or inCombat() then return false end
	if type(W.InInstance) == "function" and call(W.InInstance) == true then return false end
	local k = placeKey(place)
	local store = selfPinStore()
	local t = nowSec()
	if k and store[k] and t - (N(store[k]) or 0) < SELF_PIN_GAP then return false end
	if UI.BountyMine and UI.BountyMine() then return false end
	local B = W.Bounty
	local copper = UI.BOUNTY_PICKS and UI.BOUNTY_PICKS[1] or 5000
	if type(B) ~= "table" or type(B.Pin) ~= "function" then return false end
	local ok = call(B.Pin, place, copper)
	if ok then
		ui.bountyPlace = place
		if k then store[k] = t end
		return true
	end
	return false
end

Mod.Acts = { raidAsk = raidAction, pinFor = tryAutoPin }

-- internals other modules use (bound at load by later modules, or called late)
Mod.buildConfirm = buildConfirm
Mod.minutesLeft, Mod.buildBounty, Mod.buildBountyChip = minutesLeft, buildBounty, buildBountyChip -- (Home)
Mod.pickWhereTiles, Mod.whereText, Mod.buildWhere, Mod.updateWhere = pickWhereTiles, whereText, buildWhere, updateWhere -- (Home)
function Mod.buildFinding(body) return W.Mod("UI.Rider.Ride").buildFinding(body) end -- (its code is in UI/Rider/Ride.lua, loaded later)
Mod.leaveGroup = leaveGroup -- (these two are UI.Rider.Booking's: Ride and Done ask for them here)
Mod.tierChip = Booking.tierChip
