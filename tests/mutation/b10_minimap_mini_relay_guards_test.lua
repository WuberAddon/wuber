-- Mutation run guards for newest features since v2.4.3:
-- Wuber/UI/Minimap.lua (#215), Wuber/UI/Driver/Mini.lua (#227), Wuber/Drive/Queue.lua (#208).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function overlapArea(a, b)
	if not (a and b) then return 0, 0 end
	local ow = math.min(a.l + a.w, b.l + b.w) - math.max(a.l, b.l)
	local oh = math.min(a.b + a.h, b.b + b.h) - math.max(a.b, b.b)
	if ow > 0 and oh > 0 then return ow, oh end
	return 0, 0
end

local function setupDriver(w)
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	d.W.Drive.SetOpen(true)
	w:advance(1)
	return d, d.W, d.W.Drive
end

-- Verifies Wuber/UI/Minimap.lua combat lockdown guard and PLAYER_REGEN_ENABLED reposition
test("mutation b10 minimap: skips dodging in combat and repositions on PLAYER_REGEN_ENABLED", function()
	local w = T.newWorld()
	local d, W = setupDriver(w)
	local mm = d.env.WuberMinimapButton
	local db = d.env.WuberDriveButton
	ok(mm and mm:IsVisible(), "WuberMinimapButton is visible")
	ok(db and db:IsVisible(), "WuberDriveButton is visible")

	-- Place WuberMinimapButton at baseAngle first, then move WuberDriveButton right on top of it while in combat
	local baseDeg = W.db.minimapAngle or 215
	local r = ((d.env.Minimap:GetWidth() or 140) / 2) + 10
	local rad = math.rad(baseDeg)
	mm:ClearAllPoints()
	mm:SetPoint("CENTER", d.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
	local rmBefore = H.rect(mm)

	-- Move WuberDriveButton onto the minimap button's rect before entering combat
	db:ClearAllPoints()
	db:SetPoint("CENTER", d.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
	d.player.combat = true
	W.Fire("DRIVE")
	w:advance(0.1)

	local rmCombat = H.rect(mm)
	eq(math.floor(rmCombat.l + 0.5), math.floor(rmBefore.l + 0.5), "minimap button stays put during combat")
	eq(math.floor(rmCombat.b + 0.5), math.floor(rmBefore.b + 0.5), "minimap button y stays put during combat")

	-- Leave combat: PLAYER_REGEN_ENABLED should reposition mm clear of db
	d.player.combat = false
	d:fire("PLAYER_REGEN_ENABLED")
	local rmAfter = H.rect(mm)
	local rdAfter = H.rect(db)
	local ow, oh = overlapArea(rmAfter, rdAfter)
	ok(ow == 0 or oh == 0, "minimap button dodges WuberDriveButton after PLAYER_REGEN_ENABLED")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:52 (avoid WuberDriveMini as well as WuberDriveButton)
-- guards Wuber/UI/Minimap.lua:67 (checkScreen keeps button inside screen bounds)
-- guards Wuber/UI/Minimap.lua:76 (swap and->or: negative step baseDeg - step used when +step is blocked)
test("mutation b10 minimap: dodges WuberDriveMini and picks negative step when positive step is off-screen", function()
	local w = T.newWorld()
	local d, W = setupDriver(w)
	local mm = d.env.WuberMinimapButton
	local mini = d.env.WuberDriveMini
	ok(mm and mm:IsVisible(), "WuberMinimapButton is visible")
	ok(mini ~= nil, "WuberDriveMini exists")

	-- Put Minimap near the top-right corner so +step goes off-screen (> sw or > sh)
	-- and put WuberDriveMini over baseDeg = 0 (right side of Minimap)
	local sw = d.env.UIParent:GetWidth()
	local sh = d.env.UIParent:GetHeight()
	d.env.Minimap:ClearAllPoints()
	d.env.Minimap:SetPoint("CENTER", d.env.UIParent, "BOTTOMLEFT", sw - 70, sh - 80)
	W.db.minimapAngle = 0

	local r = ((d.env.Minimap:GetWidth() or 140) / 2) + 10
	mini:Show()
	mini:ClearAllPoints()
	mini:SetSize(60, 60)
	mini:SetPoint("CENTER", d.env.Minimap, "CENTER", r, 0)

	W.Fire("FOLD")
	local rm = H.rect(mm)
	local rmini = H.rect(mini)
	local ow, oh = overlapArea(rm, rmini)
	ok(ow == 0 or oh == 0, "minimap button dodges WuberDriveMini")
	ok(rm.l >= 0 and (rm.l + rm.w) <= sw and rm.b >= 0 and (rm.b + rm.h) <= sh, "minimap button stays on screen")
	-- Since 0 + 15 moves toward top-right (above/near edge) or let's verify it's below center (negative step)
	local _, my = d.env.Minimap:GetCenter()
	ok(rm.b < my, "negative step chosen below minimap center when positive step is constrained")
	T.clean(w)
end)

-- guards Wuber/UI/Minimap.lua:90 (swap and->or: dragging uses baseDeg instead of dodgeAngle)
-- guards Wuber/UI/Minimap.lua:146 (drop statement: OnDragStart sets self.dragging = true)
-- guards Wuber/UI/Minimap.lua:164 (drop statement: OnDragStop clears self.dragging = nil)
-- guards Wuber/UI/Minimap.lua:166 (drop statement: OnDragStop calls placeMinimap)
test("mutation b10 minimap: drag ignores dodge while dragging and dodges on drop", function()
	local w = T.newWorld()
	local d, W = setupDriver(w)
	local mm = d.env.WuberMinimapButton
	local db = d.env.WuberDriveButton
	ok(mm and db, "buttons exist")

	-- Place WuberDriveButton over angle 215
	local baseDeg = W.db.minimapAngle or 215
	local r = ((d.env.Minimap:GetWidth() or 140) / 2) + 10
	local rad = math.rad(baseDeg)
	db:ClearAllPoints()
	db:SetPoint("CENTER", d.env.Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)

	-- Start dragging: placeMinimap should place at baseDeg (overlapping db) because dragging=true
	local onDragStart = mm:GetScript("OnDragStart")
	local onDragStop = mm:GetScript("OnDragStop")
	ok(type(onDragStart) == "function" and type(onDragStop) == "function", "drag scripts present")
	onDragStart(mm)
	ok(mm.dragging == true, "dragging flag set on OnDragStart")
	W.Mod("UI.Minimap").placeMinimap(mm)
	local owDrag, ohDrag = overlapArea(H.rect(mm), H.rect(db))
	ok(owDrag > 0 and ohDrag > 0, "while dragging, button stays at baseDeg without dodging")

	-- Stop dragging: dragging cleared and placeMinimap dodges db again
	onDragStop(mm)
	ok(mm.dragging == nil, "dragging flag cleared on OnDragStop")
	local owDrop, ohDrop = overlapArea(H.rect(mm), H.rect(db))
	ok(owDrop == 0 or ohDrop == 0, "after OnDragStop, button dodges WuberDriveButton")

	-- Test 0.6s settle: fire DRIVE, then move db onto mm's new spot at t+0.2s, advance to t+0.7s
	W.Fire("DRIVE")
	w:advance(0.2)
	local rmMid = H.rect(mm)
	db:ClearAllPoints()
	db:SetPoint("BOTTOMLEFT", d.env.UIParent, "BOTTOMLEFT", rmMid.l, rmMid.b)
	w:advance(0.6)
	local owSettle, ohSettle = overlapArea(H.rect(mm), H.rect(db))
	ok(owSettle == 0 or ohSettle == 0, "0.6s settle timer repositions minimap button clear of moved WuberDriveButton")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Mini.lua:302 (return -> nil: mapShown returns nil when WorldMapFrame shown)
-- guards Wuber/UI/Driver/Mini.lua:307 (if mapShown() then return nil end)
-- guards Wuber/UI/Driver/Mini.lua:634 (cmp ==->~=: WorldMapFrame OnShow/OnHide hooks not attached)
-- guards Wuber/UI/Driver/Mini.lua:635 (drop statement: hookedMap = true)
test("mutation b10 mini: WuberDriveMini hides on WorldMapFrame Show and returns on Hide", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(lead)
	lead.W.Drive.OfferCrew(T.ANITA)
	w:advance(2)
	d.W.Drive.AnswerOffer(lead.W.myKey, true)
	w:group({ T.BOB, T.ANITA })
	w:advance(2)
	d.W.UI.Toggle(false)
	w:advance(2)

	local mini = d.env.WuberDriveMini
	local wm = d.env.WorldMapFrame
	ok(mini and mini:IsShown(), "WuberDriveMini shown before WorldMapFrame opens")
	ok(wm ~= nil, "WorldMapFrame exists")

	wm:Show()
	ok(not mini:IsShown(), "WuberDriveMini hides immediately when WorldMapFrame:Show() runs")
	wm:Hide()
	ok(mini:IsShown(), "WuberDriveMini returns immediately when WorldMapFrame:Hide() runs")
	T.clean(w)
end)

-- guards Wuber/Drive/Queue.lua:596 (swap and->or: helper check in publicLine)
-- guards Wuber/Drive/Queue.lua:597 (swap and->or: helper role allowed in publicLine)
-- guards Wuber/Drive/Queue.lua:472 (cmp ==->~=: helper tags public relay ASK with 'public')
test("mutation b10 relay: crew helper relays public summon ask to leader tagged public", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local helper = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(lead)

	-- Solo driver with autoPublic = false must not treat self as a crew helper
	lead.W.Drive.SetOpt("autoPublic", false)
	w:addBot("Solo Public", { spot = "Orgrimmar" })
	lead:chatEvent("CHAT_MSG_CHANNEL", "need summon to orgrimmar", "Solo Public", "", "1. Trade - City")
	w:advance(1)
	local soloC = lead.W.Drive.Find("Solo Public")
	eq(soloC and soloC.state, "lead", "solo driver with autoPublic off only records a lead, not queued/invited")

	lead.W.Drive.OfferCrew(T.ANITA)
	w:advance(2)
	helper.W.Drive.AnswerOffer(lead.W.myKey, true)
	w:group({ T.BOB, T.ANITA })
	w:advance(2)

	-- Spy on helper's DR.Send to verify ASK is sent with "public" tag
	local sentPublic = false
	local origSend = helper.W.Drive.Send
	helper.W.Drive.Send = function(kind, a, b, c3, d4, ...)
		if kind == "ASK" and b == "public" then
			sentPublic = true
		end
		return origSend(kind, a, b, c3, d4, ...)
	end

	w:addBot("Public Rider", { spot = "Orgrimmar" })
	helper:chatEvent("CHAT_MSG_CHANNEL", "need summon to orgrimmar", "Public Rider", "", "1. Trade - City")
	w:advance(1)
	ok(sentPublic, "helper relays public summon ask with 'public' tag")
	T.clean(w)
end)
