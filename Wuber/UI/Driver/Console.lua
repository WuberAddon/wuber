-- Module: UI.Driver.Console
-- Purpose: Screens, sheets and the big button's dock (D.ShowScreen, D.ShowSheet, D.Slot, D.SyncDock),
--   the big button's place, Skip, the Part-time clock and the controls under it, built and painted, the scroll warnings, refresh, D.Build, the Drive tab, wiring.
-- API: D.ShowScreen, D.CurrentScreen, D.ShowSheet, D.SheetOpen, D.PageOver, D.Slot, D.SlotWords, D.SyncDock, D.Refresh,
--   D.PillKind, D.PillWord, D.ActionTipTitle, D.PillTipTitle, D.ActionTip, D.SkipTip, D.GiftTip, D.PillTip, D.CanGiftTarget,
--   D.SkipClick, D.GiftClick, D.PillClick, D.DelistOnOffline, D.DecideScrollBanner, D.ScrollKickTarget, D.OnScrollKicked (the scroll
--   warnings with Kick & Block: the pill the secure WuberScrollKickButton lies over, and the name it kicks),
--   D.RefreshNow, D.Build, D.Toggle, D.WrapLines, D.WideLayout, D.FOLD.console (its side pane: UI.Driver.Draw), D.DrawReach (chained: the
--   GLOW UP chip under Reach.lua's row)
-- (design 2, N) D.ShowScreen pushes a page in from the right over the console or the page before it (A.Push) and
--   "console" pops it (A.PopPage), inside the Drive tab's body; D.pageMoving is true while one travels (D.Slot then
--   gives no slot) and the dock and the overlays are laid when it ends; in combat the swap is at once.
-- Internals: buildSlot, buildControls, drawSlot, drawControls, drawScrollBanners
-- Uses: UI.Kit, UI.Driver.State, UI.Driver.Build, UI.Driver.Draw
-- Later: the pages and sheets in D.screens and D.FOLD, run time
-- Events: listens Listen (loop: DRIVE, DRIVE_CREW, DRIVE_LOG, DRIVE_PAID, DRIVE_RANK, SETTINGS, PROVIDER,
--   COMMUNITY, ADVERT, REQUESTS), Listen WUBER_HOUR_CHANGED, On GROUP_ROSTER_UPDATE, On PLAYER_REGEN_DISABLED, On
--   PLAYER_REGEN_ENABLED, login; fires PAGE (2.3: D.ShowScreen, D.ShowSheet open/close); owns the built tab `ui` (was UI.Driver.State's line 52) and
--   sets D.ui with it
-- Standalone: no
-- Test: tests/ui/driver/console_test.lua
-- From: Driver.lua 2455-2724 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Console", { "UI.Kit", "UI.Driver.State", "UI.Driver.Build", "UI.Driver.Draw" })
local KitMod = W.Mod("UI.Kit")
local StateMod = W.Mod("UI.Driver.State")
local BuildMod = W.Mod("UI.Driver.Build")
local DrawMod = W.Mod("UI.Driver.Draw")
local N, S, call, inCombat = StateMod.N, StateMod.S, StateMod.call, StateMod.inCombat
local IsOpen, IsPaused, List, RaidMode = StateMod.IsOpen, StateMod.IsPaused, StateMod.List, StateMod.RaidMode
local CARD_GAP, HERO_H, PAD, PILL_H = StateMod.CARD_GAP, StateMod.HERO_H, StateMod.PAD, StateMod.PILL_H
local ROW_IN, SLOT_H, SLOT_W, STRIP_H = StateMod.ROW_IN, StateMod.SLOT_H, StateMod.SLOT_W, StateMod.STRIP_H
local TOP_FIXED, advertOn, dr, short, toast = StateMod.TOP_FIXED, StateMod.advertOn, StateMod.dr, StateMod.short, StateMod.toast
local Provider, money = StateMod.Provider, StateMod.money
-- (the redraw counter is StateMod.drawEpoch, read each time: it counts up)
local ensureDrawHooks, shownAt, paintAt, wordsAt = StateMod.ensureDrawHooks, StateMod.shownAt, StateMod.paintAt, StateMod.wordsAt
local now, safeScript, setShown = StateMod.now, StateMod.safeScript, StateMod.setShown
local buildConsole, buildProvider, buildWelcome, paintWelcome = BuildMod.buildConsole, BuildMod.buildProvider, BuildMod.buildWelcome, BuildMod.paintWelcome
local drawConsole, drawProvider, adv = DrawMod.drawConsole, DrawMod.drawProvider, DrawMod.adv
local HERO = BuildMod.HERO
local T = W.Theme
local A = T.Animate
local Try = T.Try

local DR = W.Drive

local D = W.Driver

-- (w4) D.WrapLines(fs, n): the label may take n lines. T.Lines does it where Inter is the font; a client whose language has none
-- (T.poppins false: Russian, Korean, Chinese) has T.Fit off, so the wrap is turned on here.
function D.WrapLines(fs, n)
	T.Lines(fs, n)
	if T.poppins == false then
		fs.wuberLines = n
		Try(fs, "SetWordWrap", true)
		fs.wuberWrapped = true
	end
end

---------------------------------------------------------------------------
-- The big button's place, the pills under it, Skip and the Part-time clock: built once (UI.Driver.Build's buildConsole), painted
-- each refresh (UI.Driver.Draw's drawConsole)
---------------------------------------------------------------------------

-- (2.7.0) The pill beside the big button, the window's: "gift" once the ride it is about
-- is under way, else "skip"; nil: no pill (Simple mode, nobody, or that ride is a gift already).
-- (2.9.2) Shared helpers (D.ActionTipTitle, D.ActionTip, D.SkipTip, D.GiftTip, D.CanGiftTarget, D.SkipClick, D.GiftClick)
-- are called by both the Drive console's pill here and the floating driving bar's Skip/Gift icon buttons (Mini.lua).
local UNDER_WAY = { summoning = true, waiting = true, arrived = true }
local function isRaid()
	return dr("Mode") == "raid" or (type(D.kit) == "table" and type(D.kit.RaidMode) == "function" and D.kit.RaidMode() == true)
end

function D.PillKind()
	if type(W.Advanced) ~= "function" or not W.Advanced() then return nil end
	local c = dr("SkipTarget")
	if type(c) ~= "table" then return nil end
	local under = not isRaid() and c.state ~= "paid" and c.state ~= "done" and c.state ~= "lead"
		and (UNDER_WAY[c.state] or (tonumber(c.tries) or 0) > 0)
	if not under or c.crewRide then return "skip" end
	if c.gifted then return nil end
	return "gift"
end

function D.PillWord()
	return D.PillKind() == "gift" and W.L["Gift ride"] or W.L["Skip"]
end

function D.ActionTipTitle(kind)
	return kind == "gift" and W.L["Gift this ride"] or W.L["Skip this rider"]
end

function D.PillTipTitle()
	return D.ActionTipTitle(D.PillKind())
end

-- The tip's lines, { words, colour }. A raid has no blocklist: no Shift-click line there.
function D.ActionTip(kind)
	local c = dr("SkipTarget")
	local who = type(c) == "table" and short(c.name) or W.L["this rider"]
	if kind == "gift" then
		return {
			{ W.Lf("%s pays no fare for this ride.", who), "white" },
			{ W.L["No pay reminder, nobody is blocked. If they use Wuber, they're told you gifted it."], "white" },
			{ W.L["Adds no earnings. If they use Wuber, it can still count toward your rank."], "muted" },
		}
	end
	local lines = {
		{ W.Lf("Takes %s off your list.", who), "white" },
		{ W.L["No whisper, no charge. If they use Wuber, they see you can't take the ride. They can ask again."], "white" },
	}
	if not isRaid() then lines[3] = { W.L["Shift-click: skip and block them."], "muted" } end
	return lines
end

function D.SkipTip()
	return D.ActionTip("skip")
end

function D.GiftTip()
	return D.ActionTip("gift")
end

function D.PillTip()
	return D.ActionTip(D.PillKind())
end

function D.CanGiftTarget(c)
	if type(c) ~= "table" then c = dr("SkipTarget") end
	if type(c) ~= "table" then return false end
	if isRaid() or c.crewRide then return false end
	return dr("CanGift", c) == true
end

function D.SkipClick()
	local target = dr("SkipTarget")
	if type(target) ~= "table" then return nil end
	local block = call(IsShiftKeyDown) == true
	-- (AUD-196) "and blocked" only when Skip really put them on the blocklist: a rider only owed a
	-- sorry (or a raider) is just skipped, so Shift-click gets the plain Skip's toast
	local list = type(DR.db) == "table" and DR.db.blocklist
	local key = block and W.Key and call(W.Key, target.name)
	local was = key and type(list) == "table" and list[key] ~= nil
	local c = call(DR.Skip, block)
	if type(c) == "table" then
		local now = key and type(list) == "table" and list[key] ~= nil
		toast((block and now and not was) and W.Lf("%s is skipped and blocked", short(c.name)) or W.Lf("%s is skipped", short(c.name)), "info")
	end
	D.Refresh()
	return c
end

function D.GiftClick(checkCan)
	local c = dr("SkipTarget")
	if type(c) ~= "table" or isRaid() or c.crewRide then return false end
	if checkCan and not D.CanGiftTarget(c) then return false end
	if call(DR.GiftRide, c) == true then
		toast(W.Lf("%s's ride is a gift", short(c.name)), "info")
		D.Refresh()
		return true
	end
	D.Refresh()
	return false
end

function D.PillClick()
	if D.PillKind() == "gift" then
		D.GiftClick(false)
		return
	end
	D.SkipClick()
end

-- The hero card: the big button's slot at its top (the secure WuberDriveButton is laid over it) and, under it, the
-- Drive row (buildControls). The card's violet fill, rim and glow are drawn here; docked, the button shows only its
-- words and its accent line on top. (2.9.1) The card has no top band any more: the Part-time clock and Skip are on the
-- status line above it.
local function buildSlot(v)
	local hero = CreateFrame("Frame", nil, v)
	hero:SetPoint("TOPLEFT", v.up, "TOPLEFT", PAD, -(STRIP_H + CARD_GAP))
	hero:SetSize(SLOT_W, HERO_H)
	hero.glow = T.StateGlow(hero, "accent", 1, 14) -- (design 1) the big button keeps its state glow until its own redesign
	hero.glow:SetAlpha(0.5) -- strength by region alpha (D.HERO_LOOK)
	hero.rim = T.Rounded(hero, "glow", 17, "BACKGROUND", -2, 1.5)
	hero.bg = T.Rounded(hero, "hover", 16, "BACKGROUND", 0)
	hero.fill = D.HeroFill(hero, SLOT_W, HERO_H, 16, 1)
	-- a light that sweeps across once when a new click becomes due (moves; never scales)
	hero.shine = T.Tex(hero, "shimmer", "ARTWORK")
	hero.shine:SetSize(90, HERO_H - 6)
	hero.shine:SetPoint("LEFT", hero, "LEFT", 0, 0)
	hero.shine:SetAlpha(0)
	hero.shine:Hide()
	hero:EnableMouse(true)
	T.Tip(hero, W.L["The big button"], function()
		local plan = DR.button and DR.button.plan or dr("Plan")
		local say = type(plan) == "table" and S(plan.say)
		return (say and (say .. "\n\n") or "") .. W.L["Its words always say what your next click does: summon, accept the gold, thank. Bind a key to it in Settings."]
	end)
	v.hero = hero

	local slot = CreateFrame("Frame", nil, v)
	slot:SetPoint("TOPLEFT", hero, "TOPLEFT", 0, 0) -- (2.9.1) the card's top: the row is under it, inside the card
	slot:SetSize(SLOT_W, SLOT_H)
	-- what the button would say (seen only while no button is docked over the slot)
	slot.bar = CreateFrame("Frame", nil, slot)
	slot.bar:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 16, 0) -- S3: the whole bottom, between the corners
	slot.bar:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -16, 0)
	slot.bar:SetHeight(3)
	slot.barFill = T.PillFill(slot.bar, "off", 3, "ARTWORK", 0)
	slot.title = T.Text(slot, "display", "white", "LEFT", "bold")
	slot.title:SetPoint("BOTTOMLEFT", slot, "LEFT", 20, 2)
	slot.title:SetPoint("BOTTOMRIGHT", slot, "RIGHT", -16, 2)
	slot.title.wuberMin = T.SIZE.heading
	slot.sub = T.Text(slot, "body", "white", "LEFT", "regular")
	slot.sub:SetPoint("TOPLEFT", slot, "LEFT", 20, -6)
	slot.sub:SetPoint("TOPRIGHT", slot, "RIGHT", -16, -6)
	T.Lines(slot.sub, 2)
	slot:EnableMouse(true)
	T.Tip(slot, W.L["The big button"], function()
		local plan = DR.button and DR.button.plan or dr("Plan")
		local say = type(plan) == "table" and S(plan.say)
		return (say and (say .. "\n\n") or "") .. W.L["Its words always say what your next click does: summon, accept the gold, thank. Bind a key to it in Settings."]
	end)
	v.slot = slot

	-- Skip: a small pill at the status line's right end, in the place of today's take while it shows (placeStatus; never
	-- over the button)
	local st = v.status
	local skip = CreateFrame("Button", nil, st)
	skip:SetSize(58, 26)
	skip:RegisterForClicks("LeftButtonUp")
	skip:SetPoint("RIGHT", st, "RIGHT", 0, 0)
	skip:SetFrameLevel(v.today:GetFrameLevel() + 3)
	skip.fill = T.PillFill(skip, "white", 26, "BACKGROUND", 0)
	skip.fill:SetColor("white", 0.12)
	skip.label = T.Text(skip, "sub", "white", "CENTER", "medium")
	skip.label:SetPoint("CENTER", skip, "CENTER", 0, 0)
	-- (text fit) the pill follows its word ("Überspringen" ran past the 58 px pill to the card's edge): its box grows it to
	-- the left (its right edge stays at the status line's end); "Skip" keeps the 58 px it always had.
	-- The word spans the pill less 10 a side, so the kit can shrink it when the card is full.
	skip.label:ClearAllPoints()
	skip.label:SetPoint("LEFT", skip, "LEFT", 10, 0)
	skip.label:SetPoint("RIGHT", skip, "RIGHT", -10, 0)
	T.Box(skip.label, skip, { min = 58, pad = 20 })
	skip.label:SetText(W.L["Skip"])
	safeScript(skip, "OnEnter", function(self) self.fill:SetColor("white", 0.2) end)
	safeScript(skip, "OnLeave", function(self) self.fill:SetColor("white", 0.12) end)
	T.Press(skip, { fill = skip.fill })
	safeScript(skip, "OnClick", function() D.PillClick() end)
	T.Tip(skip, function() return D.PillTipTitle() end, function() return D.PillTip() end)
	skip:Hide()
	v.skip = skip

	-- Part-time clock: a small pill on the status line, right after "Open" / "Closed" (the driving state it times); the
	-- shard gauge and the fare follow it (placeStatus)
	local clock = CreateFrame("Button", nil, st)
	clock:SetSize(40, 26)
	clock:RegisterForClicks("LeftButtonUp")
	clock:SetPoint("LEFT", st.word, "RIGHT", 4, 0)
	clock:SetFrameLevel(v.today:GetFrameLevel() + 3)
	clock.fill = T.PillFill(clock, "white", 26, "BACKGROUND", 0)
	clock.fill:SetColor("white", 0.12)
	clock.label = T.Text(clock, "sub", "white", "CENTER", "medium")
	clock.label:SetPoint("LEFT", clock, "LEFT", 8, 0)
	clock.label:SetPoint("RIGHT", clock, "RIGHT", -8, 0)
	T.Box(clock.label, clock, { min = 40, pad = 16 }) -- (2.9.1) 40, was 48: the status line's room is the fare's too
	clock.label:SetText("--")
	safeScript(clock, "OnEnter", function(self) self.fill:SetColor("white", 0.2) end)
	safeScript(clock, "OnLeave", function(self)
		local m = D.ShiftMinutes()
		self.fill:SetColor(m > 0 and "accent" or "white", m > 0 and 0.35 or 0.12)
	end)
	T.Press(clock, { fill = clock.fill })
	safeScript(clock, "OnClick", function() D.CycleShiftMinutes() end)
	T.Tip(clock, W.L["Part-time clock"], function()
		local m = D.ShiftMinutes()
		local Tip = m == 0 and W.L["Open until I close"] or W.Plural(m, "Open for %d minute", "Open for %d minutes")
		return Tip .. "\n\n" .. W.L["Click to cycle 15, 30, 60 minutes, or until you close. When time is up, Wuber turns on Last ride so waiting riders are still summoned."]
	end)
	T.Reserve(clock, { "--", W.Lf("%dm", 15), W.Lf("%dm", 30), W.Lf("%dm", 60) })
	v.clock = clock
end

-- (Group Finder, B1) Called only from a button's OnClick that has just taken the driver offline, AFTER the offline call,
-- so going offline completes even when the game refuses the removal. Never from D.SetOnline (it may run without a click).
function D.DelistOnOffline()
	local GF = W.GroupFinder
	if type(GF) ~= "table" or type(GF.On) ~= "function" or not GF.On() then return end
	local ok, err = pcall(GF.Delist)
	if not ok then W.Error("GroupFinder delist", err) end
end

-- (text fit) the pieces a pill's words may break between onto its second line: words (with their space), and each
-- full-width character (Chinese, Korean) on its own
local function rowPieces(text)
	local out, cur, i = {}, "", 1
	while i <= #text do
		local c = text:byte(i)
		local n = c >= 240 and 4 or (c >= 224 and 3 or (c >= 192 and 2 or 1))
		local ch = text:sub(i, i + n - 1)
		if n >= 3 then
			if cur ~= "" then out[#out + 1] = cur end
			out[#out + 1], cur = ch, ""
		else
			cur = cur .. ch
			if ch == " " then out[#out + 1], cur = cur, "" end
		end
		i = i + n
	end
	if cur ~= "" then out[#out + 1] = cur end
	return out
end

-- (text fit) every word each pill of the Drive row can show fits it at the width it was given: the game's width of the
-- words in the label's full font, times 1.08, within the pill less its height, on one line or two (a tall pill)
local function rowFits(v, words)
	local raw = v:CreateFontString(nil, "OVERLAY")
	raw:Hide()
	pcall(raw.SetWordWrap, raw, false)
	local fits = true
	for _, row in ipairs(words) do
		local pill, fs = row[1], row[1].label
		pcall(T.SetFont, raw, fs.wuberBase, fs.wuberWeight or "medium")
		local room = (tonumber((pill:GetWidth())) or 0) - (tonumber((pill:GetHeight())) or 0)
		local lines = (tonumber((pill:GetHeight())) or 0) >= 34 and 2 or 1
		-- (2.9.1) the wider of the game's width and Inter's own measure (T.TextWidth), as the secure overlays' check reads them:
		-- the compact row is narrower, and a word the game drew 2 px narrower than Inter's measure passed here and not there
		local function wid(s)
			s = s:gsub("%s+$", "")
			raw:SetText(s)
			local got = tonumber((raw:GetStringWidth())) or 0
			if type(T.MeasureText) == "function" and fs.wuberBase then
				got = math.max(got, tonumber((T.MeasureText(s, fs.wuberBase, fs.wuberWeight or "medium"))) or 0)
			end
			return got * 1.08
		end
		for _, t in ipairs(row[2]) do
			t = tostring(t or "")
			if wid(t) > room then
				local used, line = 1, ""
				for _, p in ipairs(rowPieces(t)) do
					if wid(p) > room then used = lines + 1 break end
					if line ~= "" and wid(line .. p) > room then used, line = used + 1, p else line = line .. p end
				end
				if used > lines then fits = false end
			end
		end
	end
	raw:SetText("")
	return fits
end

-- Open / Close, Pause / Resume, Advertise: (2.9.1) the hero card's bottom row, ROW_IN inside its sides, 4 under the slot.
-- The pills are above the card (frame level), so the card's own tooltip never takes their clicks.
local function buildControls(v)
	local inner = SLOT_W - 2 * ROW_IN
	local w = math.floor((inner - 12) / 3)
	local lift = v.hero:GetFrameLevel() + 2
	v.open = T.Pill(v, W.LC("button", "Open"), "primary", w, PILL_H)
	v.open:SetPoint("TOPLEFT", v.slot, "BOTTOMLEFT", ROW_IN, -4)
	safeScript(v.open, "OnClick", function()
		if inCombat() and not IsOpen() then toast(RaidMode() and W.L["Starting works after the fight"] or W.L["Opening works after the fight"], "warn") return end
		if RaidMode() and not IsOpen() then
			local can, why = dr("CanRunRaid")
			if can == false then toast(S(why) or W.L["You need lead or assist"], "warn") return end
		end
		local wasOpen = IsOpen()
		D.SetOnline(not wasOpen)
		if wasOpen and not IsOpen() then D.DelistOnOffline() end
	end)
	T.Tip(v.open, function()
		if RaidMode() then return IsOpen() and W.L["Close"] or W.L["Start"] end
		return IsOpen() and W.L["Close"] or W.LC("button", "Open")
	end, function()
		if RaidMode() then
			if IsOpen() then return W.L["Stop raid summons. Nobody new is queued; your Warlocks' buttons go quiet."] end
			return W.L["Start raid summons: raiders who type 123 (or summ) in raid chat, or ask in Wuber, are queued and your Warlocks summon them one by one. No charge, no adverts, no invites."]
		end
		if IsOpen() then
			local busyMins = D.Role() == "driver" and N(dr("BusySoon")) or nil
			local t = W.L["Stop taking riders. If riders are still with you, Wuber asks first. You vanish from the map."]
			if busyMins then return W.Lf("Busy hour in %d min", busyMins) .. ". " .. t end
			return t
		end
		-- (2.4.8) Open is disabled until the crew is in the group: the tip says why and what to do
		if dr("IsCaptain") ~= false and dr("CrewStops") == true then return D.OPEN_WHY.crew end
		local t = W.L["Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."]
		if advertOn() then t = t .. " " .. W.L["This click also posts one advert line in public chat (Settings: Post an advert when I go online)."] end
		return t
	end)
	v.pause = T.Pill(v, W.L["Pause"], "dark", w, PILL_H)
	v.pause:SetPoint("LEFT", v.open, "RIGHT", 6, 0) -- (2.9.1) 6 apart: the compact row's room is its words'
	for _, p in ipairs({ v.open, v.pause }) do if p:GetFrameLevel() < lift then p:SetFrameLevel(lift) end end
	safeScript(v.pause, "OnClick", function()
		if not IsOpen() then return end -- dimmed while closed: a click changes nothing (AUD-195)
		D.SetPaused(not IsPaused())
	end)
	T.Tip(v.pause, function() return IsPaused() and W.L["Resume"] or W.L["Pause"] end, function()
		if RaidMode() then
			if IsPaused() then return W.L["Summon raiders again."] end
			return W.L["A short break: raiders can still ask and stay in the queue, but nobody is summoned until you resume."]
		end
		if IsPaused() then return W.L["Start inviting new riders again."] end
		return W.L["A short break: no new invites. Riders already in your group are still summoned and paid."]
	end)
	-- raid summons: who summons (in place of Advertise)
	-- (round 13, I17) "Warlocks": "Summoners" didn't fit its pill ("Summone...")
	v.pick = T.Pill(v, W.L["Warlocks"], "dark", w, PILL_H)
	v.pick:SetPoint("LEFT", v.pause, "RIGHT", 6, 0)
	safeScript(v.pick, "OnClick", function() D.ShowSheet("raidpick") end)
	T.Tip(v.pick, W.L["Warlocks"], W.L["Pick which Warlocks in your raid summon, and in what order. Each one with Wuber gets a card to say yes."])
	-- (round 13, I18) its one word has the pill's width, less a small inset (not half its height)
	v.pick.label:SetPoint("LEFT", v.pick, "LEFT", 10, 0)
	v.pick.label:SetPoint("RIGHT", v.pick, "RIGHT", -10, 0)
	v.pick:Hide()
	v.advert = T.Pill(v, W.L["Advertise"], "dark", w, PILL_H)
	v.advert:SetPoint("LEFT", v.pause, "RIGHT", 6, 0)
	for _, p in ipairs({ v.pick, v.advert }) do if p:GetFrameLevel() < lift then p:SetFrameLevel(lift) end end
	safeScript(v.advert, "OnClick", function()
		-- only reached when the secure button isn't over it: say why not
		if not IsOpen() then toast(W.L["Open first, then advertise"], "info") return end
		local _, why, wait = D.AdvertPlan()
		toast(D.AdvertWhy(why, wait), "warn")
	end)
	T.Tip(v.advert, W.L["Advertise"], function()
		local plan, why = D.AdvertPlan()
		-- paused for the crew: the pill is greyed, the tip says why
		if why == "crew" then return D.AdvertWhy(why) end
		local line = type(plan) == "table" and S(plan.text)
		return W.L["Posts one line in public chat, always starting [Wuber], so riders find you and get the addon."]
			.. (line and ("\n\n" .. line) or "")
			.. "\n\n" .. W.L["Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you."]
			.. "\n\n" .. W.L["At most once every 15 minutes, never in combat, only when you click. Change the line in Messages."]
	end)
	-- (text fit) Open and Advertise carry the secure Go and Advert overlays, so their size is decided once, here, for every
	-- word each can show, and kept (T.Reserve): in a fight the words change, never the place. The three
	-- pills share the row by those words: each gets what it needs and the rest is shared evenly; when the row is too narrow
	-- for all three, the smaller needs are met first and the widest share what is left. If a word still does not fit its
	-- pill then (the game's own width, the margin 1.08, two lines where a word breaks: rowFits), the row is laid on two
	-- lines, decided here once: Open the whole width, then Pause and Advertise (or Warlocks) half each; the card grows and
	-- the content below moves down by one row (v.rowExtra, read by drawControls). English too (2.6.0): "Advertise!" did not fit a third of the row.
	local words = {
		{ v.open, { W.LC("button", "Open"), W.L["Close"], W.L["Start"], W.L["Stop"] } }, -- (2.9.1) Stop too: raid summons' running word
		{ v.pause, { W.L["Pause"], W.L["Resume"] } },
		-- (2.8.2) Warlocks (raid summons) takes Advertise's place and width, so its word is counted here too ("Hexenmeister")
		{ v.advert, { W.L["Advertise"], W.L["Advertise!"], W.Lf("Advert %dm", 15), W.L["In combat"], W.L["No channel"], W.L["Warlocks"] } },
	}
	if type(T.FitWidth) == "function" and type(T.FlowShare) == "function" then
		local need, total = {}, inner - 12
		for i, row in ipairs(words) do
			local most = 0
			for _, t in ipairs(row[2]) do most = math.max(most, tonumber((T.FitWidth(row[1].label, t))) or 0) end
			need[i] = math.ceil(most * 1.08) + PILL_H -- (2.9.1) with the fit margin rowFits and the overlays' check read words at
		end
		-- (rows that flow) T.FlowShare: each its need and the rest evenly; too narrow, the small needs first
		local widths = T.FlowShare(need, total)
		for i = 1, 3 do words[i][1]:SetWidth(widths[i]) end
		if not rowFits(v, words) then
			local half = math.floor((inner - 8) / 2)
			v.open:SetWidth(inner)
			v.pause:ClearAllPoints()
			v.pause:SetPoint("TOPLEFT", v.open, "BOTTOMLEFT", 0, -8)
			v.pause:SetWidth(half)
			v.advert:SetWidth(inner - 8 - half)
			v.rowExtra = PILL_H + 8
			v.up:SetHeight(TOP_FIXED + v.rowExtra)
			v.hero:SetHeight(HERO_H + v.rowExtra)
		end
		v.pick:SetWidth(v.advert:GetWidth()) -- (raid summons: Warlocks stands in Advertise's place)
	end
	if type(T.Reserve) == "function" then
		for _, row in ipairs(words) do T.Reserve(row[1], row[2]) end
		T.Reserve(v.pick, { W.L["Warlocks"] })
	end
end

local function inRaid()
	if type(IsInRaid) ~= "function" then return false end
	local r = W.Plain(call(IsInRaid))
	return r == true or r == 1
end

-- one sweep of light across the card (position only, 0.65 s)
local function sweep(hero)
	if T.FxLevel and T.FxLevel() == "off" then return end
	local t0 = now()
	local travel = SLOT_W - 90
	hero.shine:SetVertexColor(T.RGB("white"))
	hero.shine:Show()
	safeScript(hero, "OnUpdate", function(self)
		local p = (now() - t0) / 0.65
		if p >= 1 then
			self.shine:SetAlpha(0)
			self.shine:Hide()
			self:SetScript("OnUpdate", nil)
			return
		end
		self.shine:SetPoint("LEFT", self, "LEFT", travel * p, 0)
		self.shine:SetAlpha(0.25 * math.sin(math.pi * p))
	end)
end

-- the slot's own words show only while no big button is docked over it (noLine: idle or closed draws no line)
local function slotWords(v, docked, noLine)
	local slot = v.slot
	shownAt(slot, "title", not docked)
	shownAt(slot, "sub", not docked)
	shownAt(slot, "bar", not docked and not noLine)
end
D.SlotWords = slotWords

local function drawSlot(v)
	ensureDrawHooks()
	local plan = dr("Plan")
	plan = type(plan) == "table" and plan or {}
	local slot, hero = v.slot, v.hero
	local titleText = S(plan.title) or (IsOpen() and W.L["Open · waiting for riders"] or W.L["Closed"])
	local titleChanged = slot.title.wuberWordsEpoch ~= StateMod.drawEpoch or slot.title.wuberText ~= titleText
	if titleChanged then
		slot.title.wuberWordsEpoch = StateMod.drawEpoch
		slot.title:SetText(titleText)
	end
	local T = W.Theme
	if T and T.SIZE and T.SetFont then
		local sizeName = (plan.titleSize and T.SIZE[plan.titleSize]) and plan.titleSize or "display"
		local px = T.SIZE[sizeName]
		if slot.title.wuberBase ~= px then
			pcall(T.SetFont, slot.title, sizeName, "bold")
			titleChanged = true
		end
		if titleChanged and T.Fit then pcall(T.Fit, slot.title) end
	end
	wordsAt(slot.sub, S(plan.here) or S(plan.sub) or "") -- (the slot is in the Drive tab)
	local pc = S(plan.color) or "off"
	local colour = ({ go = "gold", wait = "amber", alert = "red", off = "off", idle = "off" })[pc] or "accent"
	paintAt(slot.barFill, colour)
	local look = HERO[pc] or HERO.off
	-- the colours keep alpha 1; how strong each is, is the region's alpha
	paintAt(hero.glow, look[1])
	hero.glow:SetAlpha(look[2])
	paintAt(hero.rim, look[3])
	hero.rim:SetAlpha(look[4])
	hero.fill:Paint(look[5])
	local B = DR.Button
	slotWords(v, type(B) == "table" and call(B.Docked) == true and DR.button ~= nil and DR.button:IsShown(), colour == "off") -- S3: no line while idle or closed
	-- Skip on the status line (not secure: it may come and go in a fight; drawStatus showed it first, for the line's layout)
	-- (2.7.0) "Gift ride" once the ride is under way (D.PillKind)
	local skipOn = D.PillKind() ~= nil
	shownAt(v, "skip", skipOn)
	if skipOn then wordsAt(v.skip.label, D.PillWord()) end
	-- a new click is due: one sweep of light
	local due = plan.type ~= nil
	if due and not hero.wasDue and hero:IsVisible() then sweep(hero) end
	hero.wasDue = due
end

-- (2.9.1) Control-row pills (Open / Pause / Warlocks): skip redundant SetLabel / SetStyle / SetActive / SetAlpha
-- on steady refreshes when neither the pill's state nor the theme/font epoch changed.
local function paintPill(p, label, style, active, ownColour, alpha)
	active = active and true or false
	if p.wuberPillLabelEpoch ~= StateMod.drawEpoch or not p.label or p.label.wuberText ~= label then
		p.wuberPillLabelEpoch = StateMod.drawEpoch
		p:SetLabel(label)
	end
	if p.wuberPillLookEpoch ~= StateMod.drawEpoch or p.style ~= style or (p.inactive == true) ~= (not active) or p.wuberPillOwn ~= ownColour then
		p.wuberPillLookEpoch = StateMod.drawEpoch
		p.wuberPillOwn = ownColour
		p.inactive = not active -- (as p:SetActive does; set first, so that the pill is painted once, by its style)
		p:SetStyle(style)
		if ownColour and p.label then p.label:SetTextColor(T.RGB(ownColour)) end
	end
	if alpha ~= nil and (p.wuberPillAlphaEpoch ~= StateMod.drawEpoch or p.wuberPillAlpha ~= alpha) then
		p.wuberPillAlphaEpoch = StateMod.drawEpoch
		p.wuberPillAlpha = alpha
		p:SetAlpha(alpha)
	end
end

local function drawControls(v)
	ensureDrawHooks()
	local open, paused = IsOpen(), IsPaused()
	local helper = D.Role() == "helper"
	local raid = RaidMode()
	shownAt(v, "open", not helper)
	shownAt(v, "clock", not helper and not raid)
	shownAt(v, "pause", not helper)
	shownAt(v, "advert", not helper and not raid)
	shownAt(v, "pick", not helper and raid)
	-- the Sell / Raid header: for the character that runs the service
	local runs = D.Role() == "driver" and (type(DR.SetMode) == "function" or raid)
	local bar = runs and (adv() or raid or inRaid())
	shownAt(v, "modeBar", bar)
	if bar and v.modeBar.value ~= (raid and "raid" or "sell") then v.modeBar:SetValue(raid and "raid" or "sell") end
	-- (design 2, P2) the switch is in the header zone, left of the window's buttons (D.PlaceModeBar, looked at on
	-- every draw: the fold button comes and goes): it takes 2 more than the buttons do. Only when its words do not
	-- fit there is it a row of its own under them (36).
	local hdr = 0
	-- (#23) in Simple a driver keeps the 2 the switch takes in Advanced (the switch itself is only hidden there), so the
	-- Drive tab, and the big summon button docked in its slot, do not move when the mode is switched in a fight.
	-- The one case that still moves: Advanced needing the row of its own (36, its words do not fit the header zone):
	-- a switch to Simple in a fight then moves the slot, and the button follows it when the fight ends.
	if bar then hdr = D.PlaceModeBar(v) and 2 or 36 elseif runs then hdr = 2 end
	-- (design 2, C) the status strip is full width: it starts under the window's buttons (UI.HEAD_ROW)
	local head = N(W.UI.HEAD_ROW) or 44
	-- (text fit group 6) v.stripExtra: the fare's own row under the status strip (State.lua layStatus); 0 else
	local extra = N(v.stripExtra) or 0
	if v.hdr ~= hdr or v.upExtra ~= extra then
		v.hdr, v.upExtra = hdr, extra
		v.up:ClearAllPoints()
		v.up:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(hdr + head + extra))
		v.up:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -(hdr + head + extra))
	end
	-- (text fit) v.rowExtra: the Drive row laid on two lines when its words do not fit one (buildControls); nil else
	-- (2.9.1) the Drive row is the card's bottom row: a crew helper has none, so the card is just the slot there
	local heroH = helper and StateMod.SLOT_H or (StateMod.HERO_H + (v.rowExtra or 0))
	if v.heroH ~= heroH then
		v.heroH = heroH
		v.hero:SetHeight(heroH)
	end
	local top = (helper and (TOP_FIXED - (StateMod.HERO_H - StateMod.SLOT_H)) or (TOP_FIXED + (v.rowExtra or 0))) + hdr + head + extra
	if v.scrollTop ~= top then
		v.scrollTop = top
		v.scroll:ClearAllPoints()
		v.scroll:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
		v.scroll:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0)
	end
	if helper then return end
	if raid then
		paintPill(v.open, open and W.L["Close"] or W.L["Start"], open and "dark" or "primary", true, open and "white" or nil)
		paintPill(v.pause, paused and W.L["Resume"] or W.L["Pause"], paused and "violet" or "dark", open, nil, open and 1 or 0.5)
		local n = #List("Summoners")
		paintPill(v.pick, W.L["Warlocks"], n > 0 and "dark" or "violet", true)
		return
	end
	local shiftMins = D.ShiftMinutes()
	wordsAt(v.clock.label, shiftMins == 0 and "--" or W.Lf("%dm", shiftMins))
	paintAt(v.clock.fill, shiftMins > 0 and "accent" or "white", shiftMins > 0 and 0.35 or 0.12)
	paintPill(v.open, open and W.L["Close"] or W.LC("button", "Open"), open and "dark" or "primary",
		open or not (dr("IsCaptain") ~= false and dr("CrewStops") == true), open and "white" or nil)
	paintPill(v.pause, paused and W.L["Resume"] or W.L["Pause"], paused and "violet" or "dark", open, nil, open and 1 or 0.5)
	D.PaintAdvert(v, open)
	-- (round 13, I24) closed: Pause and Advertise do nothing, so they look dimmed (alpha only)
	local advertAlpha = open and 1 or 0.5
	if v.advert.wuberPillAlphaEpoch ~= StateMod.drawEpoch or v.advert.wuberPillAlpha ~= advertAlpha then
		v.advert.wuberPillAlphaEpoch = StateMod.drawEpoch
		v.advert.wuberPillAlpha = advertAlpha
		v.advert:SetAlpha(advertAlpha)
	end
end

-- (2.6.1) Scroll of Liminal Passage anti-abuse & early-arrival banners (Driver Console)
function D.DecideScrollBanner(ev)
	if type(ev) ~= "table" then return nil end
	local who = short(ev.name or ev.key or "?")
	local feeStr = money(tonumber(ev.fee) or 5000)
	if ev.seenCast == true then
		if ev.arrived == true then
			return { kind = "hopped", border = "red", feeStr = feeStr, buttons = { "ask_fee", "block", "dismiss" },
				eyebrow = W.L["Hopped with a scroll"], -- drawn by a T.Para line (wraps; the card grows)
				title = who, sub = W.Lf("Hopped with a scroll · Ask hop fee (%s) by trade", feeStr) }
		elseif ev.autoKicked == true then
			local when = ""
			if N(ev.at) then
				local ok, d = pcall(date, "%d %b", N(ev.at))
				when = (W.Locale and W.Locale.ShortDate and W.Locale.ShortDate(N(ev.at))) or (ok and d or "") or ""
			end
			local reason = W.L["Cast Scroll of Liminal Passage during a summon"] -- drawn by a T.Para line (wraps; the card grows)
			return { kind = "autokick", border = "red", buttons = { "unblock", "dismiss" },
				eyebrow = W.L["Scroll abuse blocked"], -- drawn by a T.Para line (wraps; the card grows)
				title = W.Lf("%s · Mage (Auto-kicked & blocked)", who),
				sub = when ~= "" and (reason .. " · " .. when) or reason }
		end
		return { kind = "casting", border = "red", buttons = { "kick_block", "dismiss" },
			eyebrow = W.L["Scroll cast detected"], -- drawn by a T.Para line (wraps; the card grows)
			title = W.Lf("%s · Mage is casting Scroll of Liminal Passage", who),
			sub = W.L["Booked for a summon, not a scroll hop."] } -- drawn by a T.Para line (wraps; the card grows)
	elseif ev.arrivedBeforeSummon == true then
		return { kind = "early", border = "amber", buttons = { "block", "dismiss" },
			eyebrow = W.L["Arrived early (warn only)"], -- drawn by a T.Para line (wraps; the card grows)
			title = who, sub = W.L["This Mage arrived without a summon (could be a flight or city portal)."] } -- drawn by a T.Para line (wraps; the card grows)
	end
	return nil
end

local activeScrollKickPill, activeScrollKickName

function D.ScrollKickTarget()
	local v = D.ui and D.ui.console
	if not (v and v:IsVisible()) or D.sub or D.pageMoving or D.SheetOpen() or Provider() or inCombat() then return nil end
	if not (activeScrollKickPill and activeScrollKickPill:IsVisible()) then return nil end
	local clip = v.scroll
	if clip then
		local top, bottom = N(clip:GetTop()), N(clip:GetBottom())
		local pt, pb = N(activeScrollKickPill:GetTop()), N(activeScrollKickPill:GetBottom())
		if top and bottom and pt and pb and (pt > top + 0.5 or pb < bottom - 0.5) then return nil end
	end
	return activeScrollKickPill, activeScrollKickName
end

function D.OnScrollKicked(name)
	local key = W.Key and W.Key(name)
	if not key then return end
	if DR.scrollAbuse and DR.scrollAbuse[key] then
		DR.scrollAbuse[key].kickPending = false
	end
	local c = DR.customers and DR.customers[key]
	if type(c) == "table" then
		c.scrollKickPending = false
	end
	if not (DR.BlockEntry and DR.BlockEntry(key)) then
		dr("Blacklist", name, W.Lf("abused Scroll of Liminal Passage"), false, nil, false)
	end
	D.Refresh(true)
end

local function onScrollBtnClick(self)
	local p = self:GetParent()
	if not p then return end
	local k = self._scrollKind
	if k == "kick_block" then
		-- Hardware-required /uninvite runs via WuberScrollKickButton overlay; direct pill clicks only happen in combat or without overlay.
		local combat = inCombat() or (type(InCombatLockdown) == "function" and InCombatLockdown() == true)
		if W.UI and type(W.UI.Toast) == "function" then
			W.UI.Toast(combat and W.L["Not in combat."] or W.L["not the group's leader"], "warn")
		end
	elseif k == "ask_fee" then
		if not p.itemKey then return end
		local u = DR.units and DR.units[p.itemKey]
		if u and type(InitiateTrade) == "function" and not (type(W.IsBlocked) == "function" and W.IsBlocked("trade-open")) then
			W.Try("trade-open", InitiateTrade, u)
		elseif W.UI and type(W.UI.Toast) == "function" then
			W.UI.Toast(W.Lf("Ask hop fee (%s) by trade", money(p.itemFee or 5000)), "info")
		end
	elseif k == "block" then
		if not p.itemName then return end
		dr("Blacklist", p.itemName, W.Lf("abused Scroll of Liminal Passage"), false, nil, false)
		if DR.scrollAbuse and DR.scrollAbuse[p.itemKey] then DR.scrollAbuse[p.itemKey].dismissed = true end
		local c = DR.customers and DR.customers[p.itemKey]
		if type(c) == "table" then c.arrivedWarnDismissed = true end
		D.Refresh(true)
	elseif k == "unblock" then
		if not p.itemName then return end
		if type(DR.Unblock) == "function" then dr("Unblock", p.itemName) else dr("Unblacklist", p.itemName) end
		D.Refresh(true)
	elseif k == "dismiss" then
		if not p.itemKey then return end
		if DR.scrollAbuse and DR.scrollAbuse[p.itemKey] then DR.scrollAbuse[p.itemKey].dismissed = true end
		local c = DR.customers and DR.customers[p.itemKey]
		if type(c) == "table" then c.arrivedWarnDismissed = true end
		D.Refresh(true)
	end
end

local function makeBannerBtn(card, kind, label, style, minW)
	local b = T.Pill(card, label, style, minW, 26)
	T.Box(b.label, b, { min = minW, max = 220, pad = 22, flow = true })
	b._scrollKind = kind
	safeScript(b, "OnClick", onScrollBtnClick)
	return b
end

local function ensureScrollSync(v)
	local sc = v and v.scroll
	if not sc or sc._scrollKickSyncHooked then return end
	sc._scrollKickSyncHooked = true
	sc._scrollKickSyncOff = sc.offset
	local function syncIfMoved(self)
		if self.offset ~= self._scrollKickSyncOff then
			self._scrollKickSyncOff = self.offset
			if v.scrollKickPill and not inCombat() and W.UI and type(W.UI.SyncSecure) == "function" then
				call(W.UI.SyncSecure)
			end
		end
	end
	if type(sc.ScrollTo) == "function" then
		local orig = sc.ScrollTo
		sc.ScrollTo = function(self, y, instant)
			orig(self, y, instant)
			syncIfMoved(self)
		end
	end
	if type(sc.HookScript) == "function" then
		call(sc.HookScript, sc, "OnUpdate", syncIfMoved)
		call(sc.HookScript, sc, "OnSizeChanged", function()
			if v.scrollKickPill and not inCombat() and W.UI and type(W.UI.SyncSecure) == "function" then
				call(W.UI.SyncSecure)
			end
		end)
	end
end

local function drawScrollBanners(v, y)
	ensureScrollSync(v)
	local hadKick = activeScrollKickPill ~= nil
	activeScrollKickPill = nil
	activeScrollKickName = nil
	v.scrollKickPill = nil
	v.scrollKickName = nil
	local items = {}
	if type(DR.scrollAbuse) == "table" then
		for key, a in pairs(DR.scrollAbuse) do
			if type(a) == "table" and not a.dismissed then
				local arrived = (a.status == "hopped with a scroll")
				local autoKicked = (not arrived) and (a.kickPending == false)
				local blk = type(DR.BlockEntry) == "function" and DR.BlockEntry(key) or nil
				local atEpoch = (type(blk) == "table" and N(blk.at)) or N(call(time)) or nil
				local spec = D.DecideScrollBanner({
					seenCast = true,
					autoKicked = autoKicked,
					arrived = arrived,
					name = a.name or key,
					fee = a.hopFeeDue or 5000,
					at = atEpoch,
				})
				if spec then
					items[#items + 1] = { key = key, name = a.name or key, spec = spec, fee = a.hopFeeDue or 5000 }
				end
			end
		end
	end
	if type(DR.customers) == "table" then
		for key, c in pairs(DR.customers) do
			if type(c) == "table" and c.arrivedWithoutSummon and not c.arrivedWarnDismissed and not c.scrollCastSeen
				and not (DR.scrollAbuse and DR.scrollAbuse[key]) then
				local spec = D.DecideScrollBanner({
					seenCast = false,
					arrivedBeforeSummon = true,
					name = c.name or key,
					at = c.at,
				})
				if spec then
					items[#items + 1] = { key = key, name = c.name or key, spec = spec }
				end
			end
		end
	end
	v.scrollCards = v.scrollCards or {}
	if #items == 0 then
		for _, card in ipairs(v.scrollCards) do card:Hide() end
		if hadKick and W.UI and type(W.UI.SyncSecure) == "function" then
			call(W.UI.SyncSecure)
		end
		return y
	end
	table.sort(items, function(a, b) return tostring(a.key) < tostring(b.key) end)
	local innerW = SLOT_W - 28
	for i, item in ipairs(items) do
		local card = v.scrollCards[i]
		if not card then
			card = T.Card(v.scroll.content, SLOT_W, 90, { colour = "card", radius = 14, border = "red" })
			card.eyebrow = T.Para(card, "caption", "red", innerW, "bold")
			card.eyebrow:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
			card.title = T.Para(card, "body", "white", innerW, "bold")
			card.sub = T.Para(card, "caption", "muted", innerW, "medium")
			local kb = T.Pill(card, W.L["Kick & Block"], "danger", 96, 26) -- Tip + T.Box self-sizes
			T.Box(kb.label, kb, { min = 96, max = 220, pad = 22, flow = true })
			T.Tip(kb, W.L["Kick & Block"])
			kb._scrollKind = "kick_block"
			safeScript(kb, "OnClick", onScrollBtnClick)
			card.btns = {
				kick_block = kb,
				ask_fee = makeBannerBtn(card, "ask_fee", W.Lf("Ask hop fee (%s)", money(5000)), "primary", 110),
				block = makeBannerBtn(card, "block", W.L["Block"], "danger", 76),
				unblock = makeBannerBtn(card, "unblock", W.L["Unblock"], "dark", 82),
				dismiss = makeBannerBtn(card, "dismiss", W.L["Dismiss"], "ghost", 76),
			}
			v.scrollCards[i] = card
		end
		local spec = item.spec
		card.itemKey = item.key
		card.itemName = item.name
		card.itemFee = item.fee
		if card.border and card.border.SetColor then card.border:SetColor(spec.border) end
		card.eyebrow:SetTextColor(T.RGB(spec.border))
		card.eyebrow:SetText(spec.eyebrow or "")
		card.title:SetText(spec.title or "")
		card.title:ClearAllPoints()
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -(12 + (card.eyebrow.paraH or 14) + 4))
		card.sub:SetText(spec.sub or "")
		local subY = 12 + (card.eyebrow.paraH or 14) + 4 + (card.title.paraH or 16) + 4
		card.sub:ClearAllPoints()
		card.sub:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -subY)
		if spec.feeStr then
			card.btns.ask_fee.label:SetText(W.Lf("Ask hop fee (%s)", spec.feeStr))
			T.Box(card.btns.ask_fee.label, card.btns.ask_fee, { min = 110, max = innerW, pad = 22, flow = true })
		end
		for _, b in pairs(card.btns) do b:Hide() end
		local btnY = subY + (card.sub.paraH or 14) + 10
		local bx = 14
		for _, bk in ipairs(spec.buttons) do
			local b = card.btns[bk]
			if b then
				local bw = N(b:GetWidth()) or 76
				if bx + bw > SLOT_W - 14 then
					bx = 14
					btnY = btnY + 32
				end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", card, "TOPLEFT", bx, -btnY)
				b:Show()
				bx = bx + bw + 8
				if bk == "kick_block" and not v.scrollKickPill then
					v.scrollKickPill = b
					v.scrollKickName = item.name
					activeScrollKickPill = b
					activeScrollKickName = item.name
				end
			end
		end
		local ch = btnY + 26 + 12
		card:SetHeight(ch)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
		card:Show()
		y = y + ch + 10
	end
	for i = #items + 1, #v.scrollCards do v.scrollCards[i]:Hide() end
	if (hadKick or activeScrollKickPill) and W.UI and type(W.UI.SyncSecure) == "function" then
		call(W.UI.SyncSecure)
	end
	return y
end

local ui -- the built tab (D.ui for tests)
local refreshNow -- (below)

-- (2.3) the Drive tab's page may have changed: UI.Fold works it out
local function pageChanged() W.Fire("PAGE") end

---------------------------------------------------------------------------
-- Screens (UI_Drive.lua's), the sheets, and the big button's dock
---------------------------------------------------------------------------

-- (design 2, N) the console, the welcome or the provider page: whichever shows under the pushed pages
local function baseView()
	for _, f in ipairs({ ui.console, ui.welcome, ui.provider }) do
		if f and f:IsShown() then return f end
	end
	return ui[ui.mode or "console"] -- hidden by the push before: the one the page's mode shows
end

-- (design 2, N) A pushed page comes in from the right over 'under' (push) or leaves that way while 'under' comes
-- back (pop), cut off by the Drive tab's body (360 wide in the wide window too). While it travels D.Slot gives no
-- slot; only one of the two is on screen during the move, opts.single: no frame level is touched (the big button never sits where its slot is not) and the Advertise overlays stay away (the window's
-- animUntil); both are laid again when the move ends. In combat nothing travels (opts.secure): a swap at once.
local function pageMove(page, under, push)
	local U = W.UI
	local wst = U and U.state
	if not (ui.root:IsVisible() and wst) then
		A.StopPage(ui.parent)
		if push then
			if under and under ~= page then under:Hide() end
			page:Show()
		else
			page:Hide()
			if under and under ~= page then under:Show() end
		end
		return
	end
	local opts = { clip = ui.parent, width = N(Try(ui.parent, "GetWidth")) or 360, secure = true, single = true, onDone = function()
		D.pageMoving = nil
		if wst.animUntil and wst.animUntil > now() then wst.animUntil = now() end
		D.SyncDock()
		if type(U.SyncSecure) == "function" then call(U.SyncSecure) end
	end }
	D.pageMoving = true
	local until_ = now() + T.MOTION.page + 0.02
	if (N(wst.animUntil) or 0) < until_ then wst.animUntil = until_ end
	local moves
	if push then moves = A.Push(page, under, opts) else moves = A.PopPage(page, under, opts) end
	if not moves then
		D.pageMoving = nil
		wst.animUntil = now()
	end
end

-- Shows a screen over the console ("console" goes back to it). Returns true when it shows.
function D.ShowScreen(name, arg)
	if not ui and W.UI and type(W.UI.EnsureTab) == "function" then W.UI.EnsureTab("Drive") end
	if not ui then return false end
	name = S(name) or "console"
	if name == "messages" and type(W.db) == "table" then W.db.msgSeen = true end -- the footer glow stops
	if name == "sheet" or name == "menu" then return D.ShowSheet(name, arg) end
	if name == "console" then
		local old = D.sub and ui.subs[D.sub]
		D.sub = nil
		-- (design 2, N) the back route: the page leaves to the right and the console comes back from the left
		if old then pageMove(old.frame, baseView(), false) end
		D.Refresh()
		D.SyncDock()
		-- (round 32, HUNT-110) the Advertise overlay lies over its pill again at once, not at the next tick
		if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
		pageChanged()
		return true
	end
	local maker = D.screens[name]
	if type(maker) ~= "function" then return false end
	local scr = ui.subs[name]
	if not scr then
		local ok, s = pcall(maker, ui.root)
		if not ok or type(s) ~= "table" or not s.frame then
			W.Error("drive screen " .. name, ok and W.L["no frame"] or s)
			return false
		end
		scr = s
		scr.frame:SetFrameLevel(ui.root:GetFrameLevel() + 20)
		ui.subs[name] = scr
	end
	-- (design 2, N) the page comes in from the right over what is there: the page before it, else the console
	A.StopPage(ui.parent)
	local under = D.sub and D.sub ~= name and ui.subs[D.sub] and ui.subs[D.sub].frame or nil
	if not (under and under:IsShown()) then under = baseView() end
	for n, s in pairs(ui.subs) do
		if n ~= name and s.frame ~= under and s.frame:IsShown() then s.frame:Hide() end
	end
	local was = D.sub
	D.sub = name
	if scr.enter then call(scr.enter, arg) end
	if scr.update then call(scr.update) end
	if was == name and scr.frame:IsShown() then scr.frame:Show() else pageMove(scr.frame, under, true) end
	D.SyncDock()
	-- (round 47, AUD-213) the Advertise overlay leaves its pill at once, not at the next tick (UI.SyncSecure does nothing in combat)
	if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
	pageChanged()
	return true
end

function D.CurrentScreen() return D.sub or "console" end

-- the bottom sheets (the price/place sheet "sheet", the row menu "menu"), UI_Drive.lua's
function D.ShowSheet(name, arg)
	if not ui and W.UI and type(W.UI.EnsureTab) == "function" then W.UI.EnsureTab("Drive") end
	if not ui then return false end
	local maker = D.screens[name]
	if type(maker) ~= "function" then return false end
	local sh = ui.sheets[name]
	if not sh then
		local ok, s = pcall(maker, ui.root)
		if not ok or type(s) ~= "table" or not s.frame then
			W.Error("drive sheet " .. name, ok and W.L["no frame"] or s)
			return false
		end
		sh = s
		ui.sheets[name] = sh
		-- (2.3) a sheet's page is nil (folded): closing it gives the page back
		local before = sh.frame.onClose
		sh.frame.onClose = function(self)
			if type(before) == "function" then pcall(before, self) end
			-- (round 47, AUD-213) the overlays dock back at once (UI.SyncSecure does nothing in combat)
			if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
			pageChanged()
			if ui and ui.console and (ui.console.openHeader or ui.console.qglass) then D.Refresh(true) end
		end
	end
	for n, s in pairs(ui.sheets) do
		if n ~= name and s.frame.open then s.frame:Close(true) end
	end
	if sh.enter then call(sh.enter, arg) end
	-- (round 9, C2) open, then draw: a sheet's share pill (UI.Share) only has a line while its
	-- sheet is open, so drawing first hid "Post to party" and stretched Nice under it until the
	-- next tick; then the secure overlays dock at once (no 1 s wait for the share button)
	sh.frame:Open()
	if sh.update then call(sh.update) end
	if ui.console and ui.console.openHeader then ui.console.openHeader:Hide() end
	if ui.console and ui.console.qglass then ui.console.qglass:Hide() end
	D.SyncDock() -- the button leaves its slot while the sheet is over it
	if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
	pageChanged()
	return true
end

-- (fix round j) true while Settings, a sheet or a page other than `name` (nil: the console and the raid page
-- on it) is open over that page: its list's "more below" cue and soft edges must not be drawn then, whatever
-- frame level the page above has.
function D.PageOver(name)
	if D.sub and D.sub ~= name then return true end
	if D.SheetOpen() then return true end
	local U = W.UI
	return U and type(U.SettingsShown) == "function" and U.SettingsShown() and true or false
end

function D.SheetOpen()
	if not ui then return false end
	for _, s in pairs(ui.sheets) do
		if s.frame.open then return true end
	end
	return false
end

-- The big button's slot while the console is really on screen, else nil.
function D.Slot()
	if not ui or not ui.console then return nil end
	local U = W.UI
	local st = U and U.state
	if not st or not st.win then return nil end
	if st.tab ~= "Drive" or st.settingsOpen or st.moving or st.closing or st.splashing then return nil end
	if D.sub or D.pageMoving then return nil end -- (design 2, N) nor while a page is on its way
	-- an open price / place sheet lies over the slot: the secure button must not sit above it
	if D.SheetOpen() then return nil end
	-- the game is asked last: the tests above are plain Lua and answer most calls
	if not ui.console:IsVisible() or not st.win:IsShown() then return nil end
	if type(U.Covered) == "function" and U.Covered(ui.console.slot) then return nil end -- (3.0.0) a sheet or a card lies over it
	return ui.console.slot
end

-- The button's placing tells the slot at once whether its own words should show under it
-- (docked, the button's words are the ones on the card).
local function hookPlace()
	local B = DR.Button
	if type(B) ~= "table" or B.wuberSlotHook then return end
	local before = B.onPlace
	B.onPlace = function(docked, ...)
		if type(before) == "function" then pcall(before, docked, ...) end
		if ui and ui.console then W.Safe("drive slot", slotWords, ui.console, docked == true) end
	end
	B.wuberSlotHook = true
end

-- Docks the big button over the slot, or lets it float (out of combat only; a fight freezes it).
function D.SyncDock(force)
	hookPlace()
	if inCombat() then
		-- (#204) a fight freezes the button where it was docked: when its slot is gone (or moved) the paused look is
		-- taken off (alpha only), and put back when the slot is back where it was
		local B = DR.Button
		if type(B) == "table" and type(B.CombatView) == "function" then
			local slot = D.Slot()
			local back = false
			if slot then
				local l, b = N(Try(slot, "GetLeft")), N(Try(slot, "GetBottom"))
				local w, h = N(Try(slot, "GetWidth")), N(Try(slot, "GetHeight"))
				local s = N(Try(slot, "GetEffectiveScale"))
				back = l and b and w and h and s and ("%.1f:%.1f:%.1f:%.1f:%.3f"):format(l, b, w, h, s) == D.dockSig or false
			end
			call(B.CombatView, back)
		end
		return
	end
	-- (r54 C) a drag of the window changes nothing here: D.Slot answers nil while it moves, which used to let the
	-- big button float (and its mini console open) on every tick of the drag; the drop's UI.SyncSecure docks it again
	local st = W.UI and W.UI.state
	if st and st.moving then return end
	local B = DR.Button
	if type(B) ~= "table" or type(B.Dock) ~= "function" then return end
	local slot = D.Slot()
	local sig = "float"
	if slot then
		local l, b = N(Try(slot, "GetLeft")), N(Try(slot, "GetBottom"))
		local w, h = N(Try(slot, "GetWidth")), N(Try(slot, "GetHeight"))
		local s = N(Try(slot, "GetEffectiveScale"))
		if not (l and b and w and h and s) then
			slot, sig = nil, "float"
		else
			sig = ("%.1f:%.1f:%.1f:%.1f:%.3f"):format(l, b, w, h, s)
		end
	end
	if sig == D.dockSig and not force then return end
	D.dockSig = sig
	call(B.Dock, slot)
end

---------------------------------------------------------------------------
-- (2.3) The unfolded console: UI.Driver.Draw builds and draws the side pane; its page and the hook under "Can riders see you?"
---------------------------------------------------------------------------

-- (2.9.0) GLOW UP: D.DrawGlowChip (UI.Driver.Draw) under Reach.lua's row. Chained here, because Reach.lua loads after Draw.lua
do
	local reach = D.DrawReach
	function D.DrawReach(v, y)
		if type(reach) == "function" then y = reach(v, y) or y end
		local ok, ny = pcall(D.DrawGlowChip, v, y)
		if ok and type(ny) == "number" then return ny end
		return y
	end
end

-- a page's layout: remember the state and redraw now (makes nothing after its build)
local function wideLayout(page)
	return function(unfolded)
		D.wide[page] = unfolded == true
		if ui then
			ui.dirty = true
			W.Safe("drive refresh", refreshNow)
		end
	end
end
D.WideLayout = wideLayout

D.FOLD.console = { build = DrawMod.buildConsoleSide, layout = wideLayout("console") }

-- the pages register with UI.Fold once, at login (or when the Drive tab is first built)
local function registerFold()
	local F = W.UI and W.UI.Fold
	if D.foldRegistered or type(F) ~= "table" or type(F.Register) ~= "function" then return end
	D.foldRegistered = true
	-- (design 2, C) the window's buttons are over the side pane's top right while it is wide: each driver page's
	-- side content is built in a frame that starts under them (UI.HEAD_ROW), down to the pane's bottom
	local head = N(W.UI.HEAD_ROW) or 44
	local function under(spec)
		local inner = {}
		return {
			build = function(holder)
				local f = CreateFrame("Frame", nil, holder)
				f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -head)
				f:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
				inner[holder] = f
				if spec.build then spec.build(f) end
			end,
			layout = function(unfolded, holder)
				if spec.layout then spec.layout(unfolded, inner[holder] or holder) end
			end,
		}
	end
	for _, page in ipairs({ "console", "raid", "earnings", "messages", "customers" }) do
		local spec = D.FOLD[page]
		if type(spec) == "table" then call(F.Register, page, under(spec)) end
	end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

refreshNow = function()
	if not ui or not ui.root:IsVisible() then return end
	ui.dirty = false
	ui.at = now()
	local mode = D.Mode()
	ui.mode = mode
	if not D.pageMoving then
		local sub = D.sub and ui.subs[D.sub]
		local baseShown = not (sub and sub.frame and sub.frame:IsShown())
		setShown(ui.console, baseShown and mode == "console")
		setShown(ui.welcome, baseShown and mode == "welcome")
		setShown(ui.provider, baseShown and mode == "provider")
	end
	if mode == "welcome" then paintWelcome(ui.welcome) end
	if mode == "console" then
		drawConsole(ui.console)
	elseif mode == "provider" then
		drawProvider(ui.provider)
	end
	if D.sub then
		local scr = ui.subs[D.sub]
		if scr and scr.update then call(scr.update) end
	end
	for _, sh in pairs(ui.sheets) do
		if sh.frame.open and sh.update then call(sh.update) end
	end
	D.SyncDock()
end

-- Something changed: redraws within a quarter of a second (now when `soon`).
function D.Refresh(soon)
	if not ui then return end
	ui.dirty = true
	if soon then ui.at = 0 end
end

-- (a redraw only reads the driver's settings: they are looked up once for it, DR.CharOnce)
do
	local draw = refreshNow
	refreshNow = function()
		local once = DR and DR.CharOnce
		if type(once) == "function" then return once(draw) end
		return draw()
	end
end
function D.RefreshNow() W.Safe("drive refresh", refreshNow) end

local function idleRefreshGap()
	if DR and type(DR.customers) == "table" and next(DR.customers) ~= nil then return 1 end
	return 30
end

local noteAt, lastNote = 0, nil
local function onUpdate()
	if not ui then return end
	local t = now()
	if t - noteAt >= 1 then
		noteAt = t
		local note = W.ChannelNote and W.ChannelNote() or nil
		if note ~= lastNote then
			lastNote = note
			ui.dirty = true
		end
	end
	if (ui.dirty and t - (ui.at or 0) >= 0.25) or t - (ui.at or 0) >= idleRefreshGap() then
		W.Safe("drive refresh", refreshNow)
	end
end

function D.Build(parent)
	if ui and ui.parent == parent then return ui.root end
	local root = CreateFrame("Frame", nil, parent)
	root:SetAllPoints(parent)
	ui = { parent = parent, root = root, subs = {}, sheets = {}, dirty = true, at = 0 }
	D.ui = ui
	ui.console = buildConsole(root)
	ui.welcome = buildWelcome(root)
	ui.provider = buildProvider(root)
	-- compat names for older tests and tools
	ui.drive, ui.go = ui.console, ui.console.open
	safeScript(root, "OnShow", function()
		ui.dirty = true
		refreshNow()
	end)
	safeScript(root, "OnHide", function()
		for _, sh in pairs(ui.sheets) do if sh.frame.open then sh.frame:Close(true) end end
		D.SyncDock()
	end)
	safeScript(root, "OnUpdate", onUpdate)
	W.Safe("drive fold", registerFold)
	W.Safe("drive build", refreshNow)
	return root
end

---------------------------------------------------------------------------
-- The tab, and a window of its own (only if the Wuber window offers no tabs)
---------------------------------------------------------------------------

local tabbed = false

local function AddTab()
	if tabbed then return true end
	if not (W.UI and type(W.UI.AddTab) == "function") then return false end
	local ok = W.Safe("drive tab", W.UI.AddTab, "Drive", function(parent)
		local okb, root = W.Safe("drive build", D.Build, parent)
		return okb and root or nil
	end)
	tabbed = ok and true or false
	return tabbed
end

function D.Toggle()
	if tabbed and W.UI and type(W.UI.Show) == "function" then
		W.UI.Show("drive")
		return
	end
	local f = D.window
	if not f then
		f = CreateFrame("Frame", "WuberDriveFrame", UIParent)
		f:SetSize(KitMod.WIN_W, KitMod.WinH())
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		f:SetFrameStrata("DIALOG")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetClampedToScreen(true)
		f:SetScript("OnDragStart", function(self) self:StartMoving() end)
		f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
		f.bg = T.Rounded(f, "black", 16, "BACKGROUND", 0)
		local close = T.RoundButton(f, "close", 28, "card")
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
		close:SetScript("OnClick", function() f:Hide() end)
		T.Tip(close, W.L["Close"], W.L["Hide the driver window."])
		local title = T.Text(f, "heading", "white", "LEFT", "bold")
		title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
		title:SetText(W.L["Wuber Drive"])
		local body = CreateFrame("Frame", nil, f)
		body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -56)
		body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		D.Build(body)
		if type(UISpecialFrames) == "table" and not W.GamepadUI() then table.insert(UISpecialFrames, "WuberDriveFrame") end -- (PST-01 B)
		f:Hide()
		D.window = f
	end
	if f:IsShown() then f:Hide() else f:Show() end
end

---------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------

AddTab()

-- (2.3: BOUNTY, DRIVE_CUT, DRIVE_DANGER and RAINCHECK need no listener here: the console and its
-- open screen redraw once a second anyway, and the behaviour transcript keeps its wiring)
for _, ev in ipairs({ "DRIVE", "DRIVE_CREW", "DRIVE_LOG", "DRIVE_PAID", "DRIVE_RANK", "SETTINGS", "PROVIDER", "COMMUNITY", "ADVERT", "REQUESTS" }) do
	W.Listen(ev, function() D.Refresh() end)
end
W.Listen("WUBER_HOUR_CHANGED", function()
	D.Refresh(true)
	if ui and ui.root and ui.root:IsVisible() then D.RefreshNow() end
	if D.CheckWuberHourPop then W.Safe("wuberHourPop", D.CheckWuberHourPop) end
end)
W.Listen("RESIZE", function()
	if D.window then D.window:SetHeight(KitMod.WinH()) end
	if ui then
		if ui.console and ui.console.scroll and ui.console.scroll.Refit then ui.console.scroll:Refit() end
		if ui.subs then
			for _, sub in pairs(ui.subs) do
				if sub and sub.scroll and sub.scroll.Refit then sub.scroll:Refit() end
				if sub and sub.side and sub.side.scroll and sub.side.scroll.Refit then sub.side.scroll:Refit() end
			end
		end
	end
	D.Refresh(true)
end)
W.On("GROUP_ROSTER_UPDATE", function() D.Refresh() end)
W.On("PLAYER_REGEN_DISABLED", function() D.Refresh(true) end)
W.On("PLAYER_REGEN_ENABLED", function()
	D.Refresh(true)
	W.After(0.2, function() D.SyncDock(true) end)
end)

W.OnLogin(function()
	AddTab()
	W.Safe("drive fold", registerFold)
	-- the dock follows the window even when the tab isn't redrawn (moved, opened, closed)
	W.Every(1, function() D.SyncDock() end)
end)

-- for other modules: UI.Driver.Build's buildConsole and UI.Driver.Draw's drawConsole call these at run time (both load before this file)
Mod.buildSlot, Mod.buildControls = buildSlot, buildControls
Mod.drawSlot, Mod.drawControls, Mod.drawScrollBanners = drawSlot, drawControls, drawScrollBanners
