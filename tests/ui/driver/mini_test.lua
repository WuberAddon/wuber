-- Tests of the floating mini console (UI.Driver.Mini, BRIEF18 item 2, test 3b). Loaded by tests/run.lua
-- with its helper table T. The row between the rows and the foot: Pause | shard gauge | Close must never
-- overlap for any label pair, any scale, folded or docked, and each pill's label must fit (no "...").
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local PAUSE = { "Pause", "Resume", "Warlocks pause" }
local CLOSE = { "Stop driving", "Open", "Stop", "Start" }

local function rect(f)
	return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() }
end

local function apart(a, b)
	return a.r <= b.l + 0.01 or b.r <= a.l + 0.01 or a.t <= b.b + 0.01 or b.t <= a.b + 0.01
end

test("mini console: the shard gauge never overlaps Pause or Close, and both labels fit (3b)", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR, D = a.W.Drive, a.W.Driver
	DR.Button = DR.Button or {}
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	ok(DR.button, "the big button")
	H.state[DR.button].shown = true
	local st = { paused = false, open = false, can = true, raid = false }
	local realPaused, realOpen, realCan = DR.IsPaused, DR.IsOpen, D.CanPause
	local realRaid = D.kit and D.kit.RaidMode
	DR.IsPaused = function() return st.paused end
	DR.IsOpen = function() return st.open end
	D.CanPause = function() return st.can end
	if D.kit then D.kit.RaidMode = function() return st.raid end end
	local combos, bad = 0, {}
	for _, scale in ipairs({ 0.8, 1, 1.5, 2 }) do
		-- 240 is the floor; 340 is the floating button's own width (Drive.Cast WIDTH), the only one
		-- the console takes in game (120 was under the floor, so no wider bar was drawn)
		for _, width in ipairs({ 40, 340 }) do
			for _, folded in ipairs({ false, true }) do
				DR.button:SetScale(scale)
				DR.button:SetWidth(width)
				for _, p in ipairs(PAUSE) do
					for _, c in ipairs(CLOSE) do
						st.can = p ~= "Warlocks pause"
						st.paused = p == "Resume"
						st.raid = c == "Stop" or c == "Start"
						st.open = c == "Stop driving" or c == "Stop"
						DR.Button.docked = folded and nil
						-- repainted for each combination: without dirty the console keeps its last
						-- paint for a second, so this loop checked one label pair only
						local m0 = a.W.UI.drive.mini
						if m0 then m0.dirty = true end
						D.UpdateMini()
						local m = a.W.UI.drive.mini
						if m and m:IsShown() and m.fuel and not st.open then
							-- closed or stopped: no Pause pill; gauge | Open (or Start)
							combos = combos + 1
							local tag = p .. "/" .. c .. " x" .. scale .. " w" .. width .. (folded and " folded" or "")
							local fr, cr, mr = rect(m.fuel), rect(m.close), rect(m)
							if m.pause:IsShown() then bad[#bad + 1] = tag .. ": a Pause pill while closed" end
							if not apart(fr, cr) or cr.l - fr.r < 8 then bad[#bad + 1] = tag .. ": gauge on the pill (" .. (cr.l - fr.r) .. ")" end
							if not (fr.l >= mr.l and cr.r <= mr.r) then bad[#bad + 1] = tag .. ": outside" end
							if m.close.label:IsTruncated() then bad[#bad + 1] = tag .. ": Close label cut" end
						elseif m and m:IsShown() and m.fuel then
							combos = combos + 1
							local tag = p .. "/" .. c .. " x" .. scale .. " w" .. width .. (folded and " folded" or "")
							if not m.pause:IsShown() then bad[#bad + 1] = tag .. ": no Pause pill while open" end
							local pr, fr, cr, mr = rect(m.pause), rect(m.fuel), rect(m.close), rect(m)
							if not (apart(pr, fr) and apart(fr, cr) and apart(pr, cr)) then bad[#bad + 1] = tag .. ": overlap" end
							if fr.l - pr.r < 8 or cr.l - fr.r < 8 then bad[#bad + 1] = tag .. ": gap under 8 (" .. (fr.l - pr.r) .. "/" .. (cr.l - fr.r) .. ")" end
							if not (fr.l >= mr.l and fr.r <= mr.r and pr.l >= mr.l and cr.r <= mr.r) then bad[#bad + 1] = tag .. ": outside" end
							-- (the loop now repaints each pair) "Warlocks pause" needs the real width, not the floor
							if m.pause.label:IsTruncated() and (width >= 340 or p ~= "Warlocks pause") then bad[#bad + 1] = tag .. ": Pause label cut" end
							if m.close.label:IsTruncated() then bad[#bad + 1] = tag .. ": Close label cut" end
							-- (design 3, fix wave Q1) the pills are equal where both labels fit in equal pills; a label too long
							-- for that ("Warlocks pause"; "Resume" and "Stop driving" at the 240 floor) has the wider pill, so that the console
							-- keeps the button's width. The gauge is always in the middle of the room between the pills
							local long = p == "Warlocks pause" or ((p == "Resume" or c == "Stop driving") and width < 340)
							if not long and math.abs(m.pause:GetWidth() - m.close:GetWidth()) > 0.5 then bad[#bad + 1] = tag .. ": pills unequal" end
							local mid = (fr.l + fr.r) / 2
							if math.abs(mid - (pr.r + cr.l) / 2) > 1 then bad[#bad + 1] = tag .. ": gauge off centre" end
							if not long and math.abs(mid - (mr.l + mr.r) / 2) > 1 then bad[#bad + 1] = tag .. ": gauge off the console's centre" end
							if width >= 340 and math.abs((mr.r - mr.l) - 340) > 0.01 then bad[#bad + 1] = tag .. ": wider than the button (" .. (mr.r - mr.l) .. ")" end
						end
					end
				end
			end
		end
	end
	DR.IsPaused, DR.IsOpen, D.CanPause = realPaused, realOpen, realCan
	if D.kit then D.kit.RaidMode = realRaid end
	ok(combos >= 48, "the console was drawn for the combinations: " .. combos)
	eq(#bad, 0, table.concat(bad, "; ", 1, math.min(#bad, 6)))
	T.clean(w)
end)

-- Closed (or raid summons stopped) the console's Pause pill did nothing
-- but still showed, dimmed, beside Open: it is hidden (a Hide, not a faded alpha the client may not
-- draw), and back as soon as the driver opens. The Open / Start pill takes its room, gauge first.
test("mini console BRIEF20 B5: no Pause pill while Closed or Stopped, back when open", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR, D = a.W.Drive, a.W.Driver
	DR.Button = DR.Button or {}
	local realFloating = DR.Button.Floating
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	local open, raid = false, false
	local realOpen, realRaid = DR.IsOpen, D.kit and D.kit.RaidMode
	DR.IsOpen = function() return open end
	if D.kit then D.kit.RaidMode = function() return raid end end
	local function draw()
		local m = a.W.UI.drive.mini
		if m then m.dirty = true end
		D.UpdateMini()
		return a.W.UI.drive.mini
	end
	local m = draw()
	ok(m and m:IsVisible(), "the console shows")
	ok(not m.pause:IsShown(), "Closed: no Pause pill")
	ok(m.close:IsVisible(), "Closed: the Open pill")
	eq(m.close.label:GetText(), "Open", "it says Open")
	ok(m.fuel:IsVisible(), "the shard gauge stays")
	local fr, cr, mr = rect(m.fuel), rect(m.close), rect(m)
	ok(fr.l - mr.l < (mr.r - mr.l) / 4, "the gauge moves to the left, where Pause was")
	ok(cr.r - cr.l > (mr.r - mr.l) / 2, "Open takes the room")
	open = true
	m = draw()
	ok(m.pause:IsVisible(), "Open: the Pause pill is back")
	eq(m.close.label:GetText(), "Stop driving", "Stop driving")
	open, raid = false, true
	m = draw()
	ok(not m.pause:IsShown(), "raid summons stopped: no Pause pill")
	eq(m.close.label:GetText(), "Start", "Start")
	DR.IsOpen, DR.Button.Floating = realOpen, realFloating
	if D.kit then D.kit.RaidMode = realRaid end
	T.clean(w)
end)

-- (E1-11) When the floating button sits near the bottom of the screen, the mini console's
-- Pause/Close foot must stay on screen (>= 0) by showing only as many rows as fit above it.
test("mini console E1-11: Pause and Close stay on screen when room below the button is tight", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local DR, D = a.W.Drive, a.W.Driver
	DR.Button = DR.Button or {}
	local realFloating, realOpen, realMiniRows = DR.Button.Floating, DR.IsOpen, DR.Button.MiniRows
	local realSorted = DR.Sorted
	DR.Button.Floating = function() return true end
	DR.Button.MiniRows = function() return nil end
	DR.IsOpen = function() return true end
	DR.Sorted = function()
		return {
			{ key = "r1", name = "RiderOne", class = "MAGE", state = "waiting" },
			{ key = "r2", name = "RiderTwo", class = "PRIEST", state = "waiting" },
			{ key = "r3", name = "RiderThree", class = "ROGUE", state = "waiting" },
			{ key = "r4", name = "RiderFour", class = "WARRIOR", state = "waiting" },
		}
	end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	DR.button:SetScale(1)
	DR.button:SetWidth(340)
	DR.button:ClearAllPoints()
	-- 150 px from bottom: console top at 146; 4 rows + foot would be 238 (> 146),
	-- while 1 row (48) + "+3 more" (16) + foot (38) + 8 top = 110 <= 146.
	DR.button:SetPoint("BOTTOMLEFT", a.env.UIParent, "BOTTOMLEFT", 40, 150)
	local m0 = a.W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	local m = a.W.UI.drive.mini
	ok(m and m:IsShown(), "mini console is shown")
	ok(m:GetBottom() >= -0.01, "console bottom stays on screen (" .. tostring(m:GetBottom()) .. ")")
	ok(m.pause:GetBottom() >= -0.01, "Pause pill stays on screen (" .. tostring(m.pause:GetBottom()) .. ")")
	ok(m.close:GetBottom() >= -0.01, "Close pill stays on screen (" .. tostring(m.close:GetBottom()) .. ")")
	ok(m.more:IsShown(), "+N more line is shown when rows are omitted")
	DR.Button.Floating, DR.IsOpen, DR.Button.MiniRows, DR.Sorted = realFloating, realOpen, realMiniRows, realSorted
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (2.9.2) Skip and Gift icon buttons on the floating driving bar
---------------------------------------------------------------------------

local function inside(a, o)
	return a.l >= o.l - 0.5 and a.r <= o.r + 0.5 and a.t <= o.t + 0.5 and a.b >= o.b - 0.5
end

local function floatingWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = w:addClient(T.ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, locale = opts.locale, languageOn = opts.locale ~= nil })
	local r = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	w:advance(15)
	d.W.db.advanced = opts.simple ~= true
	d.W.db.dragTipSeen = true
	d.W.Fire("SETTINGS", "advanced")
	d.W.Drive.SetOpen(true)
	w:advance(5)
	if d.env.WuberFrame and d.env.WuberFrame:IsShown() then d.env.WuberFrame:Hide() end
	w:advance(1)
	local m = d.env.WuberDriveMini
	if m then m.dirty = true end
	d.W.Driver.UpdateMini()
	return w, d, r, d.env.WuberDriveMini
end

-- (3.0.0) Skip and Gift ride never leave the bar, in Simple either: where they were hidden they are off now, and a click says why
-- (the owner: "always in sight, never a dead button"; tests/v3_mini has the reasons). So "shown" below is on, "hidden" is off.
local function on(b) return b:IsShown() and not b.inactive end
local function off(b) return b:IsShown() and b.inactive == true end

local function hoverTip(w, d, btn)
	d:moveMouse(0, 0)
	w:advance(0.2)
	eq(d:hoverOn(btn), btn, "button is topmost under mouse")
	w:advance(0.2)
	local card = d.env.WuberTip
	ok(card and card:IsShown() and d.W.Theme.TipOwner() == btn, "WuberTip is shown for button")
	local out = {}
	for _, fs in ipairs(card.shown or {}) do out[#out + 1] = fs:GetText() end
	return table.concat(out, "\n")
end

test("mini skip/gift 2.9.2: off keeping their place when empty, no-op when empty, T.ATLAS icons and tooltips name rider", function()
	local w, d, r, m = floatingWorld()
	local DR, D = d.W.Drive, d.W.Driver
	ok(m and m:IsShown(), "WuberDriveMini is shown")
	ok(m.skip and m.gift, "both Skip and Gift icon buttons exist")
	ok(off(m.skip) and off(m.gift), "empty queue: both icon buttons hidden")
	ok(H.state[m.skip].secure ~= true and H.state[m.gift].secure ~= true, "both icon buttons are non-secure")
	ok(not m.skip:IsProtected() and not m.gift:IsProtected(), "neither icon button is protected/secure")

	-- The pictures are Wuber's own (3.0.0: Skip is "next track", two "chevron" and a bar, no more a cross: nothing is closed or deleted)
	local Th = d.W.Theme
	eq(m.skip.icon.parts[1]:GetTextureFilePath(), Th.MEDIA .. "chevron", "Skip: the arrow head")
	eq(m.gift.icon:GetTextureFilePath(), Th.MEDIA .. "icons", "Gift uses T.ATLAS icons sheet")

	-- Record empty-queue layout room before a rider arrives
	local emptyMainW = m.main:GetWidth()
	local emptyMiniW = m:GetWidth()
	local emptyMainR = m.main:GetRight()
	local emptyFootH = m:GetHeight()

	-- Invoking click handlers with empty queue does nothing (both via button script and direct Build.lua helpers)
	local skipCalls, giftCalls = 0, 0
	local origSkip, origGift = DR.Skip, DR.GiftRide
	DR.Skip = function(...) skipCalls = skipCalls + 1 return origSkip(...) end
	DR.GiftRide = function(...) giftCalls = giftCalls + 1 return origGift(...) end
	eq(D.SkipClick(), nil, "empty queue: D.SkipClick returns nil without calling DR.Skip")
	eq(D.GiftClick(), false, "empty queue: D.GiftClick returns false without calling DR.GiftRide")
	local skipFn = m.skip:GetScript("OnClick") -- direct-click: nobody is there, the buttons are off
	local giftFn = m.gift:GetScript("OnClick") -- direct-click: nobody is there, the buttons are off
	skipFn(m.skip)
	giftFn(m.gift)
	eq(skipCalls, 0, "empty queue: Skip click does not call DR.Skip")
	eq(giftCalls, 0, "empty queue: Gift click does not call DR.GiftRide")
	DR.Skip, DR.GiftRide = origSkip, origGift

	-- Book a rider: both icon buttons show in the reserved room without shifting Main window
	ok(r.W.RequestRide("ana smith"), "rider booked")
	w:advance(9)
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and on(m.gift), "with rider: both Skip and Gift icon buttons show")
	eq(m.main:GetWidth(), emptyMainW, "Main window width unchanged when buttons appear (room was kept)")
	eq(m:GetWidth(), emptyMiniW, "driving bar width unchanged when buttons appear")
	eq(m.main:GetRight(), emptyMainR, "Main window right edge unchanged when buttons appear")
	ok(m:GetHeight() >= emptyFootH, "bar height only grew for the rider row, not an extra foot line")
	ok(apart(rect(m.main), rect(m.skip)) and apart(rect(m.skip), rect(m.gift)) and apart(rect(m.main), rect(m.gift)),
		"Main window, Skip, and Gift never overlap")
	ok(m.main:GetRight() <= m.skip:GetLeft() + 0.01 and m.skip:GetRight() <= m.gift:GetLeft() + 0.01,
		"Main window -> Skip -> Gift laid out cleanly left to right")
	ok(inside(rect(m.skip), rect(m)) and inside(rect(m.gift), rect(m)), "both icon buttons stay inside driving bar")

	-- Same row shown, target cleared vs present: bar width AND height stay identical
	local riderH = m:GetHeight()
	local origTarget = DR.SkipTarget
	DR.SkipTarget = function() return nil end
	m.dirty = true
	D.UpdateMini()
	ok(off(m.skip) and off(m.gift), "no SkipTarget: both icons hidden")
	eq(m:GetWidth(), emptyMiniW, "bar width unchanged when icons hide with row still shown")
	eq(m:GetHeight(), riderH, "bar height unchanged when icons hide with row still shown")
	eq(m.main:GetWidth(), emptyMainW, "Main window width unchanged when icons hide with row still shown")
	DR.SkipTarget = origTarget
	m.dirty = true
	D.UpdateMini()

	-- Tooltips name the rider and the action
	local skipTip = hoverTip(w, d, m.skip)
	ok(skipTip:find("Skip this rider", 1, true) ~= nil, "Skip tip names action: " .. skipTip)
	ok(skipTip:find("Wuber", 1, true) ~= nil, "Skip tip names front-of-queue rider: " .. skipTip)
	ok(skipTip:find("Shift-click: skip and block them.", 1, true) ~= nil, "Skip tip includes Shift-click in sell mode")
	local giftTip = hoverTip(w, d, m.gift)
	ok(giftTip:find("Gift this ride", 1, true) ~= nil, "Gift tip names action: " .. giftTip)
	ok(giftTip:find("Wuber", 1, true) ~= nil, "Gift tip names front-of-queue rider: " .. giftTip)

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mini skip/gift 2.9.2: calls same console Skip/Gift functions for DR.SkipTarget, Shift-click blocks, works in combat", function()
	local w, d, r, m = floatingWorld()
	local DR, D = d.W.Drive, d.W.Driver
	ok(r.W.RequestRide("ana smith"), "rider booked")
	w:advance(9)
	local target = DR.SkipTarget()
	ok(type(target) == "table", "DR.SkipTarget returns the front rider")
	m.dirty = true
	D.UpdateMini()

	-- Wrap shared console functions to prove the bar calls the exact same code with the same rider
	local giftClickN, giftRideArg = 0, nil
	local origGiftClick, origGiftRide = D.GiftClick, DR.GiftRide
	D.GiftClick = function(...) giftClickN = giftClickN + 1 return origGiftClick(...) end
	DR.GiftRide = function(c, ...) giftRideArg = c return origGiftRide(c, ...) end

	d:clickOn(m.gift)
	w:advance(1)
	eq(giftClickN, 1, "bar Gift called shared D.GiftClick")
	eq(giftRideArg, target, "DR.GiftRide received exact DR.SkipTarget() rider")
	eq(target.gifted, true, "rider ride is now gifted")
	ok(DR.customers[target.key] == target, "Gift did not drop the rider")
	ok(off(m.gift), "Gift hides once already gifted (DR.CanGift false)")
	ok(on(m.skip), "Skip stays shown while rider is still targeted")
	D.GiftClick, DR.GiftRide = origGiftClick, origGiftRide

	-- Console D.PillClick delegates to the exact same shared D.GiftClick and D.SkipClick helpers
	local sharedHit = {}
	local origGC2, origSC2 = D.GiftClick, D.SkipClick
	D.GiftClick = function(...) sharedHit[#sharedHit + 1] = "gift" return false end
	D.SkipClick = function(...) sharedHit[#sharedHit + 1] = "skip" return nil end
	local origState = target.state
	target.state, target.gifted = "arrived", nil
	D.PillClick()
	eq(sharedHit[1], "gift", "console D.PillClick delegates to shared D.GiftClick")
	target.state = origState
	D.PillClick()
	eq(sharedHit[2], "skip", "console D.PillClick delegates to shared D.SkipClick")
	target.gifted = true
	D.GiftClick, D.SkipClick = origGC2, origSC2

	-- Plain Skip click calls shared D.SkipClick -> DR.Skip(false), drops without blocking
	local skipClickN, skipBlockArg = 0, nil
	local origSkipClick, origSkip = D.SkipClick, DR.Skip
	D.SkipClick = function(...) skipClickN = skipClickN + 1 return origSkipClick(...) end
	DR.Skip = function(blk, ...) skipBlockArg = blk return origSkip(blk, ...) end
	d:clickOn(m.skip)
	w:advance(1)
	eq(skipClickN, 1, "bar Skip called shared D.SkipClick")
	eq(skipBlockArg, false, "plain click passes block=false")
	eq(DR.customers[target.key], nil, "rider removed from queue")
	eq(DR.BlockEntry(target.key), nil, "plain Skip did not block rider")
	ok(off(m.skip) and off(m.gift), "both buttons hide when queue becomes empty")

	-- Shift-click Skip blocks the rider (matching console)
	local r2 = w:addClient("Sam Shift", { spot = "Orgrimmar", class = "ROGUE", money = 100000 })
	w:advance(15)
	ok(r2.W.RequestRide("ana smith"), "second rider booked")
	w:advance(9)
	local t2 = DR.SkipTarget()
	ok(t2 and t2.key == "sam shift", "second rider is SkipTarget")
	m.dirty = true
	D.UpdateMini()
	local origShift = d.env.IsShiftKeyDown
	d.env.IsShiftKeyDown = function() return true end
	d:clickOn(m.skip)
	d.env.IsShiftKeyDown = origShift
	w:advance(1)
	eq(skipBlockArg, true, "Shift-click passes block=true")
	eq(DR.customers["sam shift"], nil, "Shift-skipped rider removed")
	ok(DR.BlockEntry("sam shift") ~= nil, "Shift-click added rider to blocklist")
	D.SkipClick, DR.Skip = origSkipClick, origSkip

	-- Combat parity: matches console (non-secure, works in combat, never touches WuberDriveButton)
	local r3 = w:addClient("Cora Combat", { spot = "Orgrimmar", class = "PRIEST", money = 100000 })
	w:advance(15)
	ok(r3.W.RequestRide("ana smith"), "third rider booked")
	w:advance(9)
	local t3 = DR.SkipTarget()
	ok(t3 and t3.key == "cora combat", "third rider is SkipTarget")
	w:enterCombat(d)
	w:advance(0.5)
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and on(m.gift), "in combat: Skip and Gift stay shown matching console")
	d:clickOn(m.gift)
	w:advance(0.5)
	eq(t3.gifted, true, "in combat: Gift works matching console")
	d:clickOn(m.skip)
	w:advance(0.5)
	eq(DR.customers["cora combat"], nil, "in combat: Skip works matching console")
	w:leaveCombat(d)
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mini skip/gift 2.9.2: respects DR.CanGift (prepaid, gifted, crewRide, states, unlisted), raid mode, Simple & Advanced", function()
	local w, d, r, m = floatingWorld()
	local DR, D = d.W.Drive, d.W.Driver
	ok(r.W.RequestRide("ana smith"), "rider booked")
	w:advance(9)
	local c = DR.SkipTarget()
	ok(type(c) == "table", "front rider exists")

	-- Simple mode: (3.0.0) the bar has both there too, and they work; the Drive console's pill is still Advanced only
	d.W.db.advanced = false
	d.W.Fire("SETTINGS", "advanced")
	m.dirty = true
	D.UpdateMini()
	eq(D.PillKind(), nil, "Simple mode: Drive console PillKind stays nil")
	ok(on(m.skip) and on(m.gift), "Simple mode: the driving bar has Skip and Gift")
	local simpleMainW = m.main:GetWidth()
	local simpleCalls = 0
	local origS, origG = DR.Skip, DR.GiftRide
	DR.Skip = function() simpleCalls = simpleCalls + 1 end
	DR.GiftRide = function() simpleCalls = simpleCalls + 1 return true end
	d:clickOn(m.skip)
	d:clickOn(m.gift)
	eq(simpleCalls, 2, "Simple mode: a click on each reaches the engine")
	DR.Skip, DR.GiftRide = origS, origG

	-- Advanced mode: both show on driving bar, reserving their room
	d.W.db.advanced = true
	d.W.Fire("SETTINGS", "advanced")
	m.dirty = true
	D.UpdateMini()
	ok(D.PillKind() ~= nil, "Advanced mode: Drive console PillKind active")
	ok(on(m.skip) and on(m.gift), "Advanced mode: driving bar shows Skip and Gift")
	local advMainW = m.main:GetWidth()
	eq(simpleMainW, advMainW, "the bar is the same in both")

	-- Prepaid -> DR.CanGift false -> Gift hidden, Skip shown, room kept
	c.prepaid = true
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and off(m.gift), "prepaid: Skip shown, Gift hidden")
	eq(m.main:GetWidth(), advMainW, "prepaid: room kept when Gift hidden")
	c.prepaid = nil

	-- Crew ride -> Gift hidden, Skip shown
	c.crewRide = true
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and off(m.gift), "crewRide: Skip shown, Gift hidden")
	c.crewRide = nil

	-- Already gifted while still targeted -> Gift hidden, Skip stays shown; (3.0.0) not while their portal is up
	local origState = c.state
	c.state, c.gifted = "waiting", true
	local origTarget = DR.SkipTarget
	DR.SkipTarget = function() return c, c.state end
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and off(m.gift), "already gifted, the summon is sent: Skip stays shown, Gift hidden")
	c.state = "summoning"
	m.dirty = true
	D.UpdateMini()
	ok(off(m.skip) and off(m.gift), "already gifted while summoning: neither")
	c.state, c.gifted = origState, nil

	-- Lead / paid / done states -> DR.CanGift false -> Gift hidden, Skip shown
	for _, st in ipairs({ "lead", "paid", "done" }) do
		c.state = st
		c.wantsPrice = st == "lead" or nil
		m.dirty = true
		D.UpdateMini()
		ok(on(m.skip) and off(m.gift), "state " .. st .. ": Skip shown, Gift hidden")
	end
	c.state, c.wantsPrice = origState, nil

	-- Unlisted customer (not in DR.customers) -> DR.CanGift false -> Gift hidden, Skip shown
	DR.customers[c.key] = nil
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip) and off(m.gift), "unlisted customer: Skip shown, Gift hidden")
	DR.customers[c.key] = c
	DR.SkipTarget = origTarget

	-- Raid mode: Gift hidden, Skip shown, Skip tooltip omits Shift-click block line, Skip calls DR.Skip -> RaidDrop
	local origSkipTarget, origRaidDrop = DR.SkipTarget, DR.RaidDrop
	local raidDropped
	DR.SetMode("raid")
	DR.SkipTarget = function() return { key = "raidbob", name = "Raidbob" }, "cast" end
	DR.RaidDrop = function(name, why) raidDropped = name .. ":" .. tostring(why) end
	m.dirty = true
	D.UpdateMini()
	ok(on(m.skip), "raid mode: Skip shown")
	ok(off(m.gift), "raid mode: Gift hidden")
	eq(m.main:GetWidth(), advMainW, "raid mode: room kept when Gift hidden")
	local rtip = hoverTip(w, d, m.skip)
	ok(rtip:find("Raidbob", 1, true) ~= nil, "raid mode: Skip tip names raider: " .. rtip)
	ok(rtip:find("Shift-click", 1, true) == nil, "raid mode: Skip tip omits Shift-click block line")
	w:advance(0.5) -- (another rider's button takes no click for half a second)
	d:clickOn(m.skip)
	w:advance(0.5)
	eq(raidDropped, "Raidbob:skip", "raid mode: bar Skip calls DR.Skip -> DR.RaidDrop")
	DR.SkipTarget, DR.RaidDrop = origSkipTarget, origRaidDrop
	DR.SetMode("sell")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mini skip/gift 2.9.2: works across Small/Medium/Large + Reset place, skins, Daylight, Colorblind, Reduce motion", function()
	local w, d, r, m = floatingWorld()
	local DR, D, Th = d.W.Drive, d.W.Driver, d.W.Theme
	ok(r.W.RequestRide("ana smith"), "rider booked")
	w:advance(9)

	-- Every bar size (Small, Medium, Large) + Reset place
	for _, sz in ipairs({ "small", "medium", "large" }) do
		ok(d.W.UI.SetDriveSize(sz), "SetDriveSize " .. sz)
		w:advance(0.5)
		m.dirty = true
		D.UpdateMini()
		ok(m:IsShown() and on(m.skip) and on(m.gift), sz .. ": bar and icons shown")
		ok(inside(rect(m.main), rect(m)) and inside(rect(m.skip), rect(m)) and inside(rect(m.gift), rect(m)),
			sz .. ": Main, Skip, Gift inside bar")
		ok(apart(rect(m.main), rect(m.skip)) and apart(rect(m.skip), rect(m.gift)), sz .. ": no overlap")
		ok(not m.main.label:IsTruncated(), sz .. ": Main window label fits")
	end
	DR.ResetPosition()
	w:advance(0.5)
	m.dirty = true
	D.UpdateMini()
	ok(m:IsShown() and on(m.skip) and on(m.gift), "ResetPosition: bar and icons stay shown")
	ok(inside(rect(m.skip), rect(m)) and inside(rect(m.gift), rect(m)), "ResetPosition: icons inside bar")

	-- Classic, Daylight, Contrast + all living skins track tokens cleanly
	local themes = { "classic", "daylight", "contrast", "arcane_plasma", "fel_fire", "liquid_gold",
		"molten", "frost", "shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe" }
	for _, id in ipairs(themes) do
		Th.SetTheme(id)
		m.dirty = true
		D.UpdateMini()
		ok(on(m.skip) and on(m.gift), "theme " .. id .. ": icons shown")
		-- (3.0.0) a second button of the look (T.Pill "dark") with its picture in the colour of its words, in place of two typed fills
		for _, b in ipairs({ m.skip, m.gift }) do
			eq(b.style, "dark", id .. ": the look's second button")
			local r1, g1, b1 = b.label:GetTextColor()
			local part = b.signs[b.signOf]
			part = part.parts and part.parts[1] or part
			local r2, g2, b2 = part:GetVertexColor()
			ok(math.abs(r1 - r2) + math.abs(g1 - g2) + math.abs(b1 - b2) < 0.01, id .. ": the picture has the words' colour")
		end
	end
	-- Daylight uses darker glyph ink than Classic for readable light-mode contrast
	Th.SetTheme("daylight")
	local dr1, dg1, db1 = m.skip.label:GetTextColor()
	Th.SetTheme("classic")
	local cr1, cg1, cb1 = m.skip.label:GetTextColor()
	ok((dr1 + dg1 + db1) < (cr1 + cg1 + cb1), "Daylight uses darker Skip glyph ink than Classic")

	if Th.Skins and type(Th.Skins.SetColorblind) == "function" then
		Th.Skins.SetColorblind(true)
		m.dirty = true
		D.UpdateMini()
		ok(on(m.skip) and on(m.gift), "colorblind flag on: icons shown")
		Th.Skins.SetColorblind(false)
	end
	d.W.db.reduceMotion = true
	d.W.Fire("SETTINGS", "reduceMotion")
	local tip = hoverTip(w, d, m.gift)
	ok(tip:find("Gift this ride", 1, true) ~= nil, "Reduce motion: Gift tooltip shows cleanly")
	eq(d.env.WuberTip:GetAlpha(), 1, "Reduce motion: tooltip at full alpha immediately")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("mini skip/gift 2.9.2: Main window and reserved icons fit cleanly in all 9 languages at 240 floor", function()
	local locales = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	for _, loc in ipairs(locales) do
		local w, d, r, m = floatingWorld({ locale = loc })
		local DR, D = d.W.Drive, d.W.Driver
		if DR.button then DR.button:SetWidth(240) end
		ok(r.W.RequestRide("ana smith"), loc .. ": rider booked")
		w:advance(9)
		m.dirty = true
		D.UpdateMini()
		ok(m:IsShown() and on(m.skip) and on(m.gift), loc .. ": bar and icons shown")
		ok(not m.main.label:IsTruncated(), loc .. ": Main window fits at 240 floor")
		ok(apart(rect(m.main), rect(m.skip)) and apart(rect(m.skip), rect(m.gift)), loc .. ": no overlap at 240 floor")
		ok(inside(rect(m.skip), rect(m)) and inside(rect(m.gift), rect(m)), loc .. ": icons inside bar")
		local st = hoverTip(w, d, m.skip)
		local gt = hoverTip(w, d, m.gift)
		ok(st:find("Wuber", 1, true) ~= nil, loc .. ": Skip tooltip names rider")
		ok(gt:find("Wuber", 1, true) ~= nil, loc .. ": Gift tooltip names rider")
		eq(#w.errors, 0, loc .. ": no Lua errors")
		T.clean(w)
	end
end)
