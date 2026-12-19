-- Mutation run guards for Wuber/UI/{Bird,Bug,Coach,Fold,Phone,Share,WhatsNew}.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Undercity", class = "WARLOCK" })
	w:advance(2)
	return w, c
end

---------------------------------------------------------------------------
-- Wuber/UI/Bird.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Bird.lua:310 (swap and->or: Mod.Show blocks when no ride is active)
test("mutation b6 ui: Bird.Show does not block on ride when no ride is active", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	c.W.db.birdTip = true
	c.W.UI.MayOpen = function() return true end
	c.W.Mod("UI.Kit").rideView = function() return nil end
	c.env.TaxiFrame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	c.env.TaxiFrame:Show()
	Bird.Pick = function() return nil end
	local shown = Bird.Show()
	c.env.TaxiFrame:Hide()
	c.env.TaxiFrame = nil
	eq(shown, false, "returns false only because Pick is nil, not ride-blocked")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:292 (local value -> nil: Bird.Message errors or miscalculates diff)
-- guards Wuber/UI/Bird.lua:294 (drop statement: Bird.Message omits extra cost breakdown when summon > flight)
test("mutation b6 ui: Bird.Message reports extra cost when summon costs more than flying", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	local msg = Bird.Message(
		{ short = "Bea", dest = "Orgrimmar", price = 5000 },
		{ cost = 2000, secs = 180, back = 150, about = false }
	)
	ok(msg:find("= really ", 1, true) ~= nil, "includes net extra cost breakdown")
	ok(msg:find("Skip the bird: Bea summons to Orgrimmar", 1, true) ~= nil, "includes driver and destination")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:356 (if cond negated: Bird.Why claims no room when Pick is nil)
test("mutation b6 ui: Bird.Why reports no driver open when map is open and Pick is nil", function()
	local w, c = setupClient()
	local Bird = c.W.Mod("UI.Bird")
	c.W.db.birdTip = true
	c.W.UI.MayOpen = function() return true end
	c.W.UI.Drivers = function() return {} end
	c.env.TaxiFrame = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	c.env.TaxiFrame:Show()
	local why = Bird.Why()
	c.env.TaxiFrame:Hide()
	c.env.TaxiFrame = nil
	eq(why, "Skip the bird: no driver is open.", "reports no driver is open")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Bug.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Bug.lua:171 (swap or->and: two-letter capitalised name not anonymised)
test("mutation b6 ui: Bug.Report anonymises capitalised two-letter player names only", function()
	local w, c = setupClient()
	c.W.drivers["al"] = { name = "Al", dest = "Orgrimmar", state = "open", price = 1000 }
	local report = c.W.UI.Bug.Report("Al saw al in chat")
	ok(report:find("player 1 saw al in chat", 1, true) ~= nil, "capitalised Al anonymised, lowercase al kept")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:153 (swap or->and: realmWord accepts empty tail)
-- guards Wuber/UI/Bug.lua:155 (return -> nil: Name-Realm in note not anonymised)
test("mutation b6 ui: Bug.Report anonymises Name-Realm but keeps short hyphenated tags", function()
	local w, c = setupClient()
	local report = c.W.UI.Bug.Report("Zed-Argent saw Alt-1")
	ok(report:find("Zed-Argent", 1, true) == nil, "Name-Realm was anonymised")
	ok(report:find("Alt-1", 1, true) ~= nil, "short numeric tag Alt-1 was preserved")
	T.clean(w)
end)

-- guards Wuber/UI/Bug.lua:180 (cmp ==->~=: own name in report replaced with player N instead of me)
test("mutation b6 ui: Bug.Report replaces player own name with me", function()
	local w, c = setupClient()
	local report = c.W.UI.Bug.Report("Ana Smith clicked summon")
	ok(report:find("me clicked summon", 1, true) ~= nil, "own name replaced with me")
	ok(report:find("Ana Smith", 1, true) == nil, "own name removed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Coach.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Coach.lua:220 (cmp ==->~=: MaybeCoach starts even when W.db.coach is true)
test("mutation b6 ui: MaybeCoach does not start when coach is already completed", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = true
	c.W.Mod("UI.Kit").ui.coaching = false
	c.W.Mod("UI.Kit").ui.coachTried = false
	c.W.UI.MaybeCoach()
	eq(c.W.Mod("UI.Kit").ui.coaching, false, "coaching stays false when db.coach is true")
	T.clean(w)
end)

-- guards Wuber/UI/Coach.lua:275 (cmp ~=->==: Coach.Why gives wrong reason on non-home screen)
test("mutation b6 ui: Coach.Why explains Ride home requirement when on another screen", function()
	local w, c = setupClient()
	local Coach = c.W.Mod("UI.Coach")
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	ui.tab = "Trips"
	ui.screen = "home"
	eq(Coach.Why(), "First-open guide: it shows on the Ride tab's first screen.", "reports Ride home screen requirement")
	T.clean(w)
end)

-- guards Wuber/UI/Coach.lua:88 (cmp >-><=: Next on last coach step loops instead of ending coach)
test("mutation b6 ui: Coach Next button on final step marks coach done", function()
	local w, c = setupClient()
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	w:advance(10)
	c.W.UI.MaybeCoach()
	w:advance(1)
	ok(ui.coach ~= nil, "coach frame built")
	c.W.UI.CoachStep(#c.W.UI.COACH)
	c:clickOn(ui.coach.next)
	eq(c.W.db.coach, true, "clicking Next on final step marks coach done")
	T.clean(w)
end)

-- guards Wuber/UI/Coach.lua:162 (cmp <->>=: CoachStep skips hidden target to next step)
test("mutation b6 ui: CoachStep skips step whose target is hidden", function()
	local w, c = setupClient()
	local ui = c.W.Mod("UI.Kit").ui
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.db.coach = false
	ui.coaching = false
	ui.coachTried = false
	w:advance(10)
	c.W.UI.MaybeCoach()
	w:advance(1)
	local origTarget = c.W.UI.COACH[1].target
	c.W.UI.COACH[1].target = function() return nil end
	c.W.UI.CoachStep(1)
	c.W.UI.COACH[1].target = origTarget
	eq(ui.coachStep, 2, "skipped step 1 with nil target and landed on step 2")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Fold.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Fold.lua:119 (cmp ==->~=: Fold stays narrow even in advanced mode)
test("mutation b6 ui: Fold stays narrow when Advanced is false and unfolds when true", function()
	local w, c = setupClient()
	c.wide = true
	c.W.db.coach = true
	local origAdv = c.W.Advanced
	c.W.Advanced = function() return false end
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.UI.Fold.Apply(true)
	eq(c.W.UI.Fold.IsUnfolded(), false, "does not unfold when Advanced is false")
	c.W.Advanced = function() return true end
	c.W.UI.Fold.Apply(true)
	eq(c.W.UI.Fold.IsUnfolded(), true, "unfolds when Advanced is true")
	c.W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:144 (cmp ==->~=: Fold.Page fails to return ride on home screen)
-- guards Wuber/UI/Fold.lua:148 (cmp ==->~=: Fold.Page fails to return trips on Trips tab)
test("mutation b6 ui: Fold.Page maps Ride home and Trips tab to fold page keys", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.UI.SelectTab("Ride")
	c.W.UI.Show("home")
	eq(c.W.UI.Fold.Page(), "ride", "Ride/home maps to ride")
	c.W.UI.SelectTab("Trips")
	eq(c.W.UI.Fold.Page(), "trips", "Trips tab maps to trips")
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:182 (cmp >-><=: Fold.Fits rejects normal wide screen)
test("mutation b6 ui: Fold.Fits returns true on wide screen and false small when narrow", function()
	local w, c = setupClient()
	c.wide = true
	c.W.UI.Toggle(true)
	T.H.state[c.env.UIParent].w = 1920
	local okFits = c.W.UI.Fold.Fits()
	eq(okFits, true, "fits on 1920px wide screen")
	T.H.state[c.env.UIParent].w = 400
	local fits, why = c.W.UI.Fold.Fits()
	eq(fits, false, "does not fit on 400px screen")
	eq(why, "small", "reason is small")
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:129 (swap and->or: closed page choice ignored and unfolds anyway)
test("mutation b6 ui: Fold.Toggle closes page and saves closed choice", function()
	local w, c = setupClient()
	local origAdv = c.W.Advanced
	c.W.Advanced = function() return true end
	c.W.UI.Toggle(true)
	c.W.UI.EndSplash()
	c.W.UI.SelectTab("Ride")
	c.W.UI.Show("home")
	c.W.UI.Fold.Apply(true)
	if c.W.UI.Fold.IsUnfolded() then
		c.W.UI.Fold.Toggle()
		eq(c.W.db.fold.pages.ride, "closed", "Toggle saved closed choice for ride")
		eq(c.W.UI.Fold.IsUnfolded(), false, "window folded after Toggle")
	end
	c.W.Advanced = origAdv
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Phone.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Phone.lua:213 (cmp >-><=: SignalBars returns 4 with zero drivers)
-- guards Wuber/UI/Phone.lua:215 (cmp >-><=: SignalBars returns 3 with zero heard)
test("mutation b6 ui: SignalBars distinguishes 2, 3, and 4 bars by heard count and drivers", function()
	local w, c = setupClient()
	c.W.UI.Drivers = function() return {} end
	local origOnNet = c.W.OnNetwork
	c.W.OnNetwork = function() return true end
	c.W.net.heard = 0
	eq(c.W.UI.SignalBars(), 2, "2 bars when on network with 0 heard and 0 drivers")
	c.W.net.heard = 3
	eq(c.W.UI.SignalBars(), 3, "3 bars when on network with heard > 0 and 0 drivers")
	c.W.UI.Drivers = function() return { { key = "d1" } } end
	eq(c.W.UI.SignalBars(), 4, "4 bars when drivers > 0")
	c.W.OnNetwork = origOnNet
	T.clean(w)
end)

-- guards Wuber/UI/Phone.lua:159 (swap and->or: EndSplash runs again when already not splashing)
test("mutation b6 ui: EndSplash clears splashing state and is a no-op when already ended", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	local ui = c.W.Mod("UI.Kit").ui
	ok(ui.splashing == true, "splash starts on first open")
	c.W.UI.EndSplash()
	eq(ui.splashing, false, "EndSplash clears splashing")
	ui.animUntil = 12345
	c.W.UI.EndSplash()
	eq(ui.animUntil, 12345, "second EndSplash is a no-op")
	T.clean(w)
end)

-- guards Wuber/UI/Phone.lua:303 (swap and->or: fold button stays opaque when disabled with why)
test("mutation b6 ui: fold button dims alpha when Paint receives a why reason", function()
	local w, c = setupClient()
	c.W.UI.Toggle(true)
	local b = c.W.Mod("UI.Kit").ui.phone.fold
	b:Paint(false, "combat")
	eq(b:GetAlpha(), 0.7, "dimmed to 0.7 when why is set (2.9.0: the dimmed word stays readable)")
	b:Paint(false, nil)
	eq(b:GetAlpha(), 1, "restored to 1 when why is nil")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Share.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Share.lua:76 (cmp ~=->==: Share.Register rejects valid pill or accepts invalid)
test("mutation b6 ui: Share.Register validates pill and textFn arguments", function()
	local w, c = setupClient()
	local Share = c.W.UI.Share
	eq(Share.Register({}, function() return "hi" end), false, "rejects table without IsVisible")
	local p = c.env.CreateFrame("Button", nil, c.env.UIParent)
	eq(Share.Register(p, function() return "hi" end), true, "accepts valid button and function")
	T.clean(w)
end)

-- guards Wuber/UI/Share.lua:101 (cmp ==->~=: SentenceSpam check inverted in Share.Macro)
test("mutation b6 ui: Share.Macro filters gold word and SentenceSpam lines", function()
	local w, c = setupClient()
	local Share = c.W.UI.Share
	local p = c.env.CreateFrame("Button", nil, c.env.UIParent)
	p:Show()
	local line = "Summon to Goldshire"
	Share.Register(p, function() return line end)
	local origSpam = c.W.SentenceSpam
	c.W.SentenceSpam = function(s) return s:find("SPAM", 1, true) ~= nil end
	local origInGroup = c.W.InGroup
	c.W.InGroup = function() return true end
	local macro = Share.Macro(p)
	ok(macro ~= nil and macro:find("Goldshire", 1, true) ~= nil, "allows Goldshire")
	line = "Pay 5 gold now"
	eq(Share.Macro(p), nil, "rejects whole word gold")
	line = "SPAM line"
	eq(Share.Macro(p), nil, "rejects SentenceSpam line")
	c.W.SentenceSpam = origSpam
	c.W.InGroup = origInGroup
	T.clean(w)
end)

-- guards Wuber/UI/Share.lua:147 (cmp ==->~=: Share.Target picks non-ok or dockHold pill)
test("mutation b6 ui: Share.Target skips dockHold pills and picks next ok pill", function()
	local w, c = setupClient()
	local Share = c.W.UI.Share
	local origInGroup = c.W.InGroup
	c.W.InGroup = function() return true end
	local p1 = c.env.CreateFrame("Button", nil, c.env.UIParent)
	p1:Show()
	p1.dockHold = true
	local p2 = c.env.CreateFrame("Button", nil, c.env.UIParent)
	p2:Show()
	Share.Register(p1, function() return "One" end)
	Share.Register(p2, function() return "Two" end)
	eq(Share.Target(), p2, "skips dockHold p1 and returns p2")
	c.W.InGroup = origInGroup
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/WhatsNew.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/WhatsNew.lua:354 (if cond negated: WhatsNew.Show returns false when screen has no room)
test("mutation b6 ui: WhatsNew.Show returns false when screen is too small for the card", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local v = WN.Version()
	local origGetWidth = c.env.UIParent.GetWidth
	c.env.UIParent.GetWidth = function() return 100 end
	local shown = WN.Show(v)
	c.env.UIParent.GetWidth = origGetWidth
	eq(shown, false, "Show returns false when screen is 100px wide")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:102 (cmp ==->~=: WhatsNew.Block misclassifies incoming summons)
test("mutation b6 ui: WhatsNew.Block returns summoning when incoming summons exist", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	c.W.UI.MayOpen = function() return true end
	c.W.incoming = { { name = "Dan Miller" } }
	eq(WN.Block(), "summoning", "blocks with summoning when incoming is non-empty")
	c.W.incoming = {}
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:275 (drop statement: closing WhatsNew leaves Pending set)
-- guards Wuber/UI/WhatsNew.lua:298 (drop statement: close button OnClick not wired)
test("mutation b6 ui: WhatsNew close button records newsSeen and clears Pending", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local v = WN.Version()
	ok(WN.Show(v), "WhatsNew.Show succeeded for current version")
	eq(WN.Pending(), v, "Pending is set while shown")
	local card = WN.Card()
	c:clickOn(card.close)
	eq(WN.Pending(), nil, "Pending cleared after clicking close")
	eq(c.W.db.newsSeen, v, "newsSeen recorded after clicking close")
	T.clean(w)
end)

-- guards Wuber/UI/WhatsNew.lua:134 (cmp >-><=: WhatsNew.Longest picks shortest entry instead of longest)
test("mutation b6 ui: WhatsNew.Longest returns the entry with the most text", function()
	local w, c = setupClient()
	local WN = c.W.Mod("UI.WhatsNew")
	local orig = WN.NOTES
	WN.NOTES = {
		["1.0.0"] = { title = "Short", "Hi." },
		["2.0.0"] = { title = "Long", "This is a much longer release note entry for testing." },
	}
	local v = WN.Longest()
	WN.NOTES = orig
	eq(v, "2.0.0", "picked the longest NOTES entry")
	T.clean(w)
end)
