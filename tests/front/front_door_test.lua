-- 2.6.2 step 10a1: front-door cards for Warlocks and other classes, Simple-mode welcome, "What you need", and minimap hover.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local WARLOCK_TEXT = "Riders pay for summons. Wuber finds them for you: in the app, in whispers and in public chat. You press one big button."
local OTHER_TEXT = "Have a Warlock friend? You can run the service together"
local MINIMAP_LINE = "Right-click: sell summons with Wuber"

-- (3.0.0) the words on the card: the first sentence stands large, without its full stop, and the rest under it
local function said(card)
	local one, two = card.text:GetText() or "", card.line:GetText() or ""
	if two == "" then return one end
	return one .. (one:find("[%?!]$") and " " or ". ") .. two
end

local function openFresh(w, env, W, isWarlock)
	W.db.coach = true
	if W.SetAdvanced then W.SetAdvanced(false) end
	local c = W.Char()
	c.frontDoor = nil
	c.welcomed = nil
	c.wizard = nil
	c.driveTab = nil
	W.UI.Toggle(true)
	for _ = 1, 80 do
		local card = env.WuberFrontDoorCard
		if card and card:IsShown() then
			w:advance(0.4)
			return card
		end
		w:advance(0.1)
	end
	return env.WuberFrontDoorCard
end

local function minimapLines(env)
	local b = env.WuberMinimapButton
	ok(b, "minimap button exists")
	local enter = b:GetScript("OnEnter")
	ok(type(enter) == "function", "minimap has OnEnter")
	enter(b)
	local lines = {}
	local tip = env.WuberTip
	if tip and tip.lines then
		for _, row in ipairs(tip.lines) do
			if row and row.GetText then
				local txt = row:GetText()
				if txt and txt ~= "" then lines[#lines + 1] = txt end
			end
		end
	end
	local leave = b:GetScript("OnLeave")
	if type(leave) == "function" then leave(b) end
	return lines
end

local function hasLine(lines, target)
	for _, s in ipairs(lines) do
		if s:find(target, 1, true) then return true end
	end
	return false
end

test("front door: Simple-mode Warlock sees the Warlock card once, See what it takes opens welcome with What you need", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W

	local card = openFresh(w, r.env, W, true)
	ok(card and card:IsShown(), "Warlock front-door card is shown on first open")
	eq(said(card), WARLOCK_TEXT, "Warlock card shows the approved text")
	eq(card.go.label:GetText(), "See what it takes", "primary button is See what it takes")
	eq(card.skip.label:GetText(), "Later", "secondary button is Later")

	r:clickOn(card.go)
	w:advance(0.2)
	ok(not card:IsShown(), "Warlock card hides after See what it takes")
	eq(W.UI.state.tab, "Drive", "See what it takes opens the Drive tab")
	local D = W.Driver
	eq(D.Mode(), "welcome", "Simple-mode Warlock with no crew sees welcome, not console")
	ok(D.ui.welcome and D.ui.welcome:IsShown(), "welcome card is visible")
	ok(D.ui.welcome.need and D.ui.welcome.need:IsShown(), "What you need box is shown on welcome")
	eq(D.ui.welcome.need.title:GetText(), "What you need", "What you need box has title")

	-- Second open does not show the card again
	W.UI.Toggle(false)
	w:advance(0.2)
	W.UI.SelectTab("Ride")
	W.UI.Toggle(true)
	w:advance(0.5)
	ok(not card:IsShown(), "second open does not show the Warlock card again")
	T.clean(w)
end)

test("front door: Warlock clicking Later never asks again and keeps the Drive tab", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W

	local card = openFresh(w, r.env, W, true)
	ok(card and card:IsShown(), "Warlock front-door card is shown")
	r:clickOn(card.skip)
	w:advance(0.2)
	ok(not card:IsShown(), "card hides on Later")
	eq(W.Char().frontDoor, true, "frontDoor is saved on character")

	local wm = W.Mod("UI.Window")
	eq(wm.tabShown("Drive"), true, "Drive tab stays shown for Warlock")

	W.UI.Toggle(false)
	w:advance(0.2)
	W.UI.Toggle(true)
	w:advance(0.5)
	ok(not card:IsShown(), "card does not return on second open")
	T.clean(w)
end)

test("front door: Priest in Simple mode sees other-class card once, Show me enables and opens Drive tab", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { class = "PRIEST", simple = true })
	T.settle(w)
	local W = r.W
	local wm = W.Mod("UI.Window")
	if W.SetAdvanced then W.SetAdvanced(false) end

	eq(wm.tabShown("Drive"), false, "Drive tab is hidden for Priest in Simple mode before Show me")
	local beforeLines = minimapLines(r.env)
	eq(hasLine(beforeLines, MINIMAP_LINE), false, "minimap hover has no Right-click line when right-click does nothing")

	local card = openFresh(w, r.env, W, false)
	ok(card and card:IsShown(), "other-class front-door card is shown on first open")
	eq(said(card), OTHER_TEXT, "other-class card shows the approved text")
	eq(card.go.label:GetText(), "Show me", "primary button is Show me")
	eq(card.skip.label:GetText(), "No thanks", "secondary button is No thanks")

	r:clickOn(card.go)
	w:advance(0.2)
	ok(not card:IsShown(), "other-class card hides after Show me")
	eq(wm.tabShown("Drive"), true, "Drive tab is now shown in Simple mode for this character")
	eq(W.UI.state.tab, "Drive", "Show me opens the Drive tab")

	local afterLines = minimapLines(r.env)
	eq(hasLine(afterLines, MINIMAP_LINE), true, "minimap hover gains Right-click line once Drive tab is available")

	W.UI.Toggle(false)
	w:advance(0.2)
	W.UI.SelectTab("Ride")
	W.UI.Toggle(true)
	w:advance(0.5)
	ok(not card:IsShown(), "second open does not show the other-class card again")
	T.clean(w)
end)

test("front door: Priest clicking No thanks keeps Drive tab hidden in Simple mode", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { class = "PRIEST", simple = true })
	T.settle(w)
	local W = r.W
	local wm = W.Mod("UI.Window")

	local card = openFresh(w, r.env, W, false)
	ok(card and card:IsShown(), "other-class card is shown")
	r:clickOn(card.skip)
	w:advance(0.2)
	ok(not card:IsShown(), "card hides on No thanks")
	eq(W.Char().frontDoor, true, "frontDoor is saved on character")
	eq(wm.tabShown("Drive"), false, "Drive tab remains hidden in Simple mode after No thanks")
	T.clean(w)
end)

test("front door: hiding window closes the front door and does not block rank >= 5 popups", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W

	local card = openFresh(w, r.env, W, true)
	ok(card and card:IsShown(), "front-door card is shown")
	eq(card.open, true, "it is open while it is shown")

	W.UI.Toggle(false)
	w:advance(0.5)
	ok(not card.open, "hiding window closes the front door")
	ok(not card:IsShown(), "hiding window hides frontDoor card")
	eq(W.UI.MayOpen("news"), true, "rank >= 5 popup (news) is not blocked after window hides")
	T.clean(w)
end)

test("front door: MAYOPEN_CLOSED (combat/cinematic) closes frontDoor", function()
	local w = T.newWorld()
	local r = T.rider(w, T.ANITA, { class = "WARLOCK", simple = true })
	T.settle(w)
	local W = r.W

	local card = openFresh(w, r.env, W, true)
	ok(card and card:IsShown(), "front-door card is shown")
	w:enterCombat(r)
	w:advance(0.1)
	ok(not card:IsShown(), "combat closes front-door card")
	ok(not card.open, "combat closes the front door")
	w:leaveCombat(r)
	w:advance(1.5)
	ok(card:IsShown(), "front-door card returns after combat")

	-- Also test cinematic
	r.env.InCinematic = function() return true end
	W.UI.GameClosed("cinematic")
	w:advance(0.1)
	ok(not card:IsShown(), "cinematic closes front-door card")
	ok(not card.open, "cinematic closes the front door")
	r.env.InCinematic = function() return false end
	T.clean(w)
end)
