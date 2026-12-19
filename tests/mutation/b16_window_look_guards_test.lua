-- Guard tests for UI.Window, UI.Fold, UI.Bird, UI.TipTexts, FX.Emblem, FX.Effects, and Theme.Forms.
-- Each test targets a specific line (limits, open/close/position, ordering, animation timing).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.rider(w, "Dan Miller", { zone = "Orgrimmar" })
	T.settle(w)
	return w, c, c.W, c.W.UI
end

local function makeDriver()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.driver(w, "Anita Lift", { class = "WARLOCK", zone = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	return w, c, c.W, c.W.UI
end

---------------------------------------------------------------------------
-- Wuber/UI/Window.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Window.lua:136 (cmp >=-> <: MigrateScale does not re-migrate when scaleV >= 2)
test("mutation b16 window MigrateScale skips migration when scaleV is already 2", function()
	local w, c, W, UI = makeRider()
	W.db.scale = 1.0
	W.db.scaleV = 2
	UI.MigrateScale()
	eq(W.db.scale, 1.0, "scale 1.0 stays unchanged when scaleV is 2")
	T.clean(w)
end)

-- guards Wuber/UI/Window.lua:138 (cmp <-> >=: MigrateScale only migrates scale near 1.0)
test("mutation b16 window MigrateScale migrates 1.0 to default but keeps custom scale", function()
	local w, c, W, UI = makeRider()
	W.db.scale = 1.0
	W.db.scaleV = 1
	UI.MigrateScale()
	eq(W.db.scale, 1.0, "scale 1.0 stays 1.0 (2.9.0: the player's Medium; no saved size is changed)")
	eq(W.db.scaleV, 2, "scaleV bumped to 2")

	W.db.scale = 1.5
	W.db.scaleV = 1
	UI.MigrateScale()
	eq(W.db.scale, 1.5, "custom scale 1.5 is not overwritten")
	T.clean(w)
end)

-- guards Wuber/UI/Window.lua:196 (negate if: PlaceWindow returns false in combat)
test("mutation b16 window PlaceWindow refuses to move window during combat", function()
	local w, c, W, UI = makeRider()
	UI.Toggle(true)
	eq(UI.PlaceWindow(), true, "PlaceWindow succeeds out of combat")
	w:enterCombat(c)
	eq(UI.PlaceWindow(), false, "PlaceWindow returns false in combat")
	w:leaveCombat(c)
	T.clean(w)
end)

-- guards Wuber/UI/Window.lua:314 (cmp >-> <=: HeadRoom side returns 0 when narrow and >0 when wide)
test("mutation b16 window HeadRoom side is zero when narrow and positive when wide", function()
	local w, c, W, UI = makeRider()
	UI.Toggle(true)
	local win = UI.state.win
	win:SetWidth(360)
	eq(UI.HeadRoom("side"), 0, "side headroom is 0 when window is narrow")
	ok(UI.HeadRoom() > 0, "primary headroom is positive when window is narrow")
	win:SetWidth(720)
	ok(UI.HeadRoom("side") > 0, "side headroom is positive when window is wide")
	eq(UI.HeadRoom(), 0, "primary headroom is 0 when window is wide")
	T.clean(w)
end)

-- guards Wuber/UI/Window.lua:540 (and/or swap: TabBottom returns TABBAR_H when visible and 0 when hidden)
test("mutation b16 window TabBottom returns tab bar height when shown and 0 when hidden", function()
	local w, c, W, UI = makeRider()
	UI.Toggle(true)
	UI.state.barHidden = false
	eq(UI.TabBottom(), UI.TABBAR_H, "TabBottom equals TABBAR_H when bar is shown")
	UI.state.barHidden = true
	eq(UI.TabBottom(), 0, "TabBottom is 0 when bar is hidden")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Fold.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Fold.lua:182 (cmp >-> <=: Fits returns small when screen is too narrow)
test("mutation b16 fold Fits returns false and small on narrow screen", function()
	local w, c, W, UI = makeRider()
	c.wide = true
	W.db.pos = { "CENTER", "CENTER", 0, 0 }
	UI.Toggle(true)
	eq(UI.Fold.Fits(), true, "wide window fits on wide screen")
	T.H.state[c.env.UIParent].w = 500
	local fits, why = UI.Fold.Fits()
	eq(fits, false, "wide window does not fit on 500px screen")
	eq(why, "small", "reason is small")
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:200 (negate if: Fits returns false and combat during combat)
test("mutation b16 fold Fits returns false and combat in combat", function()
	local w, c, W, UI = makeRider()
	c.wide = true
	W.db.pos = { "CENTER", "CENTER", 0, 0 }
	UI.Toggle(true)
	eq(UI.Fold.Fits(), true, "fits out of combat on wide screen")
	w:enterCombat(c)
	local fits, why = UI.Fold.Fits()
	eq(fits, false, "cannot fold in combat")
	eq(why, "combat", "reason is combat")
	w:leaveCombat(c)
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:269 (negate if: Register rejects unknown page name and non-table spec)
test("mutation b16 fold Register rejects unknown page or non-table spec", function()
	local w, c, W, UI = makeRider()
	eq(UI.Fold.Register("not_a_real_page", { build = function() end }), false, "unknown page rejected")
	eq(UI.Fold.Register("ride", "not_a_table"), false, "non-table spec rejected")
	T.clean(w)
end)

-- guards Wuber/UI/Fold.lua:580 (negate if: Toggle returns false when WindowWide is off)
test("mutation b16 fold Toggle returns false when Always narrow is enabled", function()
	local w, c, W, UI = makeRider()
	c.wide = true
	W.db.coach = true
	W.db.pos = { "CENTER", "CENTER", 0, 0 }
	UI.Toggle(true)
	w:advance(3)
	UI.WindowWide(false)
	eq(UI.Fold.Toggle(), false, "Toggle refused while Always narrow is on")
	UI.WindowWide(true)
	eq(UI.Fold.Toggle(), true, "Toggle succeeds when Wide pages is Auto")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Bird.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/Bird.lua:86 (cmp >=-> <: Pick requires summon to save at least 60s)
test("mutation b16 bird Pick skips drivers when summon saves under 60 seconds", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local origCost, origTime = W.FlightCost, W.FlightTime
	W.drivers["warlock-one"] = {
		key = "warlock-one", name = "Warlock One", short = "Warlock",
		dest = "Thunder Bluff", price = 5000, state = "open",
	}
	W.FlightCost = function() return 1000 end
	W.FlightTime = function() return 70, "own" end -- 70 - 30 = 40 < 60
	local d = Bird.Pick()
	eq(d, nil, "driver saving only 40s is not picked")

	W.FlightTime = function() return 120, "own" end -- 120 - 30 = 90 >= 60
	local d2, info2 = Bird.Pick()
	ok(d2 ~= nil, "driver saving 90s is picked")
	eq(d2.key, "warlock-one", "picked expected driver")
	eq(info2.back, 90, "time back is 90s")
	W.FlightCost, W.FlightTime = origCost, origTime
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:89 (cmp <-> >=: Pick chooses cheaper driver when prominence is equal)
test("mutation b16 bird Pick chooses cheaper driver among equal prominence", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local origCost, origTime, origDrivers, origProm = W.FlightCost, W.FlightTime, UI.Drivers, UI.Prominence
	local list = {
		{ key = "expensive-one", name = "Expensive One", short = "Expensive", dest = "Thunder Bluff", price = 9000, state = "open" },
		{ key = "cheap-one", name = "Cheap One", short = "Cheap", dest = "Thunder Bluff", price = 3000, state = "open" },
	}
	UI.Drivers = function() return list end
	UI.Prominence = function() return 1 end
	W.FlightCost = function() return 1000 end
	W.FlightTime = function() return 180, "own" end
	local d = Bird.Pick()
	ok(d ~= nil, "a driver was picked")
	eq(d.key, "cheap-one", "cheaper driver wins tie")
	W.FlightCost, W.FlightTime, UI.Drivers, UI.Prominence = origCost, origTime, origDrivers, origProm
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:293 (cmp >-> <=: Message distinguishes price > cost, == cost, and < cost)
test("mutation b16 bird Message formats price above, equal to, and below flight cost", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	local d = { short = "Ada", dest = "Gadgetzan", price = 5000 }
	local mHigher = Bird.Message(d, { cost = 2000, secs = 180, back = 150, about = false })
	ok(mHigher:find("really ", 1, true) ~= nil, "higher price shows net cost")
	local mEqual = Bird.Message(d, { cost = 5000, secs = 180, back = 150, about = false })
	ok(mEqual:find("costs the same as flying", 1, true) ~= nil, "equal price says same as flying")
	local mCheaper = Bird.Message(d, { cost = 8000, secs = 180, back = 150, about = false })
	ok(mCheaper:find("saves ", 1, true) ~= nil, "cheaper summon says it saves gold")
	T.clean(w)
end)

-- guards Wuber/UI/Bird.lua:348 (cmp ==-> ~=: Why reports off when birdTip is false)
test("mutation b16 bird Why reports off when Flight offers setting is disabled", function()
	local w, c, W, UI = makeRider()
	local Bird = W.Mod("UI.Bird")
	W.db.birdTip = false
	local why = Bird.Why()
	ok(type(why) == "string" and why:find("off", 1, true) ~= nil, "Why explains birdTip is off")
	W.db.birdTip = true
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/TipTexts.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/TipTexts.lua:80 (cmp ==-> ~=: tipOf matches exact tip id)
test("mutation b16 tiptexts Show opens exact tip by id and rejects unknown id", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	eq(TipTexts.Show("nonexistent_tip_id"), false, "unknown tip id returns false")
	eq(TipTexts.Show("trips_wrapped"), true, "known tip id opens its screen")
	eq(UI.state.tab, "Trips", "trips_wrapped opened Trips tab")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:90 (negate if: Show returns false for tip with unknown screen)
test("mutation b16 tiptexts Show returns false when tip screen is unknown", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	eq(TipTexts.Show({ id = "custom", screen = "no_such_screen" }), false, "unknown screen returns false")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:132 (negate if: Target returns nil for unknown target)
test("mutation b16 tiptexts Target returns nil for unknown target and frame for known target", function()
	local w, c, W, UI = makeRider()
	local TipTexts = W.Mod("UI.TipTexts")
	UI.Show("home")
	eq(TipTexts.Target({ id = "custom", target = "no_such_target" }), nil, "unknown target returns nil")
	ok(TipTexts.Target("fly_or_summon") ~= nil, "fly_or_summon resolves visible search frame")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Emblem.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Emblem.lua:93 (return nil / wrap: FrameCoords wraps frame index modulo 32)
test("mutation b16 emblem FrameCoords wraps index modulo frame count", function()
	local w, c, W = makeRider()
	local l0, r0, t0, b0 = W.Emblem.FrameCoords(0)
	local l32, r32, t32, b32 = W.Emblem.FrameCoords(32)
	eq(l32, l0, "frame 32 left equals frame 0 left")
	eq(r32, r0, "frame 32 right equals frame 0 right")
	eq(t32, t0, "frame 32 top equals frame 0 top")
	eq(b32, b0, "frame 32 bottom equals frame 0 bottom")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:150 (and/or swap: Look falls back to default 2 for invalid db value)
test("mutation b16 emblem Look returns default 2 for invalid saved look and honours valid look", function()
	local w, c, W = makeRider()
	W.db.emblemLook = 99
	eq(W.Emblem.Look(), 2, "invalid look falls back to default 2")
	W.db.emblemLook = 1
	eq(W.Emblem.Look(), 1, "valid look 1 is returned")
	W.db.emblemLook = nil
	eq(W.Emblem.Look(), 2, "nil look returns default 2")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:506 (negate if: SetLook rejects out-of-range look and clears default)
test("mutation b16 emblem SetLook rejects invalid look and clears db on default look 2", function()
	local w, c, W = makeRider()
	eq(W.Emblem.SetLook(0), false, "look 0 rejected")
	eq(W.Emblem.SetLook(99), false, "look 99 rejected")
	eq(W.Emblem.SetLook(3), true, "look 3 accepted")
	eq(W.db.emblemLook, 3, "look 3 saved in db")
	eq(W.Emblem.SetLook(2), true, "default look 2 accepted")
	eq(W.db.emblemLook, nil, "default look 2 clears saved emblemLook")
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:167 (negate if: Kind returns nil for founders even if on Pioneer list)
test("mutation b16 emblem Kind returns nil for founders even when listed as Pioneer", function()
	local w, c, W = makeRider()
	local origPioneers, origCreator, origPioneerKind = W.PIONEERS, W.IsCreator, W.PioneerKind
	W.PIONEERS = { riders = { [T.H.FOUNDER_REALM] = { "Founder Name" } }, drivers = {} }
	W.PioneerKind = function(k) return k == W.Key("Founder Name") and "rider" or nil end
	W.IsCreator = function(k) return k == W.Key("Founder Name") end
	eq(W.Emblem.Kind(W.Key("Founder Name")), nil, "founder gets no Pioneer emblem")
	W.IsCreator = function() return false end
	eq(W.Emblem.Kind(W.Key("Founder Name")), "rider", "non-founder Pioneer gets rider emblem")
	W.PIONEERS, W.IsCreator, W.PioneerKind = origPioneers, origCreator, origPioneerKind
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:200 (negate if: EmblemFlag returns 0 only when Pioneer hid emblem)
test("mutation b16 emblem EmblemFlag returns 0 only when Pioneer has myEmblem false", function()
	local w, c, W = makeRider()
	local origPioneers, origPioneerKind = W.PIONEERS, W.PioneerKind
	W.PIONEERS = { riders = { [T.H.FOUNDER_REALM] = { "Dan Miller" } }, drivers = {} }
	W.PioneerKind = function() return "rider" end
	W.db.myEmblem = nil
	eq(W.EmblemFlag(), nil, "flag is nil when myEmblem is not false")
	W.db.myEmblem = false
	eq(W.EmblemFlag(), "0", "flag is 0 when Pioneer hides own emblem")
	W.db.myEmblem = nil
	W.PIONEERS, W.PioneerKind = origPioneers, origPioneerKind
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Effects.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Effects.lua:134 (cmp ==-> ~=: Mode returns off when db.fx is off)
test("mutation b16 effects Mode returns off when db.fx is off and light when light", function()
	local w, c, W = makeRider()
	W.db.fx = "off"
	eq(W.FX.Mode(), "off", "fx off returns off")
	W.db.fx = "light"
	eq(W.FX.Mode(), "light", "fx light returns light")
	W.db.fx = "full"
	eq(W.FX.Mode(), "full", "fx full returns full")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:600 (negate if: Badge returns nil for unknown badge id)
test("mutation b16 effects Badge returns nil for unknown id and frame for known id", function()
	local w, c, W = makeRider()
	eq(W.FX.Badge(c.env.UIParent, "unknown_badge", 20), nil, "unknown badge returns nil")
	local b = W.FX.Badge(c.env.UIParent, "star", 20)
	ok(b ~= nil, "star badge returns a frame")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:685 (negate if: Goldify appends _gold only for portal effects when gold is true)
test("mutation b16 effects Goldify appends _gold only for portal effects when gold is true", function()
	local w, c, W = makeRider()
	eq(W.FX.Goldify("portal_open", true), "portal_open_gold", "portal_open goldifies")
	eq(W.FX.Goldify("arrival", true), "arrival_gold", "arrival goldifies")
	eq(W.FX.Goldify("portal_open", false), "portal_open", "false gold leaves name unchanged")
	eq(W.FX.Goldify("paid", true), "paid", "non-portal effect is never goldified")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:692 (cmp ~=-> ==: Has returns false for non-string and true for known effects)
test("mutation b16 effects Has returns false for non-string and unknown, true for known", function()
	local w, c, W = makeRider()
	eq(W.FX.Has(123), false, "number returns false")
	eq(W.FX.Has("not_an_fx"), false, "unknown string returns false")
	eq(W.FX.Has("crown"), true, "crown returns true")
	eq(W.FX.Has("portal_open"), true, "portal_open returns true")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Theme/Forms.lua
---------------------------------------------------------------------------

-- guards Wuber/Theme/Forms.lua:171 (cmp ~=-> ==: Field onCommit fires only when text changed)
test("mutation b16 forms Field onCommit fires only when text actually changed", function()
	local w, c, W = makeRider()
	local TH = W.Theme
	local committed = {}
	local f = TH.Field(c.env.UIParent, 200, 32, {
		onCommit = function(txt) committed[#committed + 1] = txt end,
	})
	f:SetText("hello")
	f.edit:GetScript("OnEditFocusGained")(f.edit)
	f.edit:GetScript("OnEditFocusLost")(f.edit)
	eq(#committed, 0, "unchanged text does not fire onCommit")

	f.edit:GetScript("OnEditFocusGained")(f.edit)
	f.edit:SetText("world")
	f.edit:GetScript("OnEditFocusLost")(f.edit)
	eq(#committed, 1, "changed text fires onCommit once")
	eq(committed[1], "world", "onCommit received new text")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:210 (negate if: Field onChange ignores programmatic text changes)
test("mutation b16 forms Field onChange fires only on user input", function()
	local w, c, W = makeRider()
	local TH = W.Theme
	local changes = 0
	local f = TH.Field(c.env.UIParent, 200, 32, {
		onChange = function() changes = changes + 1 end,
	})
	f.edit:GetScript("OnTextChanged")(f.edit, false)
	eq(changes, 0, "non-user change does not fire onChange")
	f.edit:GetScript("OnTextChanged")(f.edit, true)
	eq(changes, 1, "user change fires onChange")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:426 (math.min/max clamp: ScrollTo clamps target to [0, max])
test("mutation b16 forms Scroll ScrollTo clamps target between 0 and max", function()
	local w, c, W = makeRider()
	local TH = W.Theme
	local s = TH.Scroll(c.env.UIParent)
	s:SetSize(200, 100)
	s:SetContentHeight(250)
	eq(s.max, 150, "max scroll is content minus view height")
	s:ScrollTo(-50, true)
	eq(s.target, 0, "negative scroll clamped to 0")
	s:ScrollTo(999, true)
	eq(s.target, 150, "overscroll clamped to max")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:688 (negate if: Sheet Close is a no-op when already closed)
test("mutation b16 forms Sheet Close does not fire onClose when already closed", function()
	local w, c, W = makeRider()
	local TH = W.Theme
	local host = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	host:SetSize(360, 600)
	local closed = 0
	local sh = TH.Sheet(host, 200, "Test Sheet")
	sh.onClose = function() closed = closed + 1 end
	sh:Close(true)
	eq(closed, 0, "closing unopened sheet does not fire onClose")
	sh:Open()
	sh:Close(true)
	eq(closed, 1, "closing open sheet fires onClose once")
	sh:Close(true)
	eq(closed, 1, "second Close does not fire onClose again")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:793 (cmp >-> <=: ParaLines wraps long text into multiple lines)
test("mutation b16 forms ParaLines wraps long text and keeps short text on one line", function()
	local w, c, W = makeRider()
	local TH = W.Theme
	eq(TH.ParaLines("hi there", 13, "regular", 200), 1, "short two-word text fits on 1 line")
	local long = "one two three four five six seven eight nine ten eleven twelve"
	ok(TH.ParaLines(long, 13, "regular", 80) > 1, "long text wraps in narrow room")
	T.clean(w)
end)
