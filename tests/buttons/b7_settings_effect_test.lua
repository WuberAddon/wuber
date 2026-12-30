-- Tests: settings rows that have an observable offline effect (not just saved value).
-- Clicks each control via Client:clickOn(region) and verifies the feature's observable behaviour changes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function openSection(ctx, sec, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then
		W.UI.Toggle(true)
		ctx.w:advance(1)
	end
	W.UI.OpenSettings(sec)
	ctx.w:advance(1)
	return W.UI.settings
end

local function closeTo(a, b, tol)
	return math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) <= (tol or 0.01)
end

local function clickSeg(c, ctl, val)
	for _, b in ipairs(ctl.buttons) do
		if b.value == val then
			c:scrollIntoView(b)
			c:clickOn(b)
			return true
		end
	end
	return false
end

test("settings effect: sound toggles W.Sound PlaySound calls", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "sound", false)
	local ctl = st.controls.sound
	ok(ctl and ctl.on == true, "sound starts on")

	local n0 = #c.sounds
	W.Sound("open")
	ok(#c.sounds > n0, "sound on: W.Sound increments c.sounds")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "sound toggled off")

	local n1 = #c.sounds
	W.Sound("open")
	eq(#c.sounds, n1, "sound off: W.Sound does not call PlaySound")

	c:clickOn(ctl)
	w:advance(0.4)
	local n2 = #c.sounds
	W.Sound("open")
	ok(#c.sounds > n2, "sound restored on: W.Sound calls PlaySound again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: minimap toggles minimap button visibility", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "map", false)
	local ctl = st.controls.minimap
	local mm = W.UI.state.minimap
	ok(mm and mm:IsShown(), "minimap button starts shown")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	ok(not mm:IsShown(), "minimap off: minimap button is hidden")

	c:clickOn(ctl)
	w:advance(0.4)
	ok(mm:IsShown(), "minimap on: minimap button is shown again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: theme changes window art", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "window", false)
	local ctl = st.controls.theme
	-- (3.0.0) the window's art is its glass: the colour it has at the top (the 2.9 handset's pictures: themeswitcher)
	local base = W.UI.state.phone.glass.base[5]
	local function glass()
		local at = T.H.state[base].gradient[3]
		return ("%.2f %.2f %.2f"):format(at.r, at.g, at.b)
	end
	local classic = glass()

	ok(clickSeg(c, ctl, "daylight"), "clicked daylight segment")
	w:advance(0.4)
	ok(glass() ~= classic, "daylight theme: another glass: " .. glass())

	ok(clickSeg(c, ctl, "classic"), "clicked classic segment")
	w:advance(0.4)
	eq(glass(), classic, "classic theme restored: its own glass again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: Size changes the window's scale", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "window", false)
	local ctl = st.controls.sizeChoice
	local win = W.UI.state.win
	local function pick(value)
		for _, b in ipairs(ctl.buttons) do
			if b.value == value then c:scrollIntoView(b) c:clickOn(b) end
		end
		w:advance(0.4)
	end
	pick("small")
	ok(closeTo(win:GetScale(), W.UI.SIZES.small), "Small (got " .. tostring(win:GetScale()) .. ")")
	pick("medium")
	ok(closeTo(win:GetScale(), W.UI.SIZES.medium), "Medium (got " .. tostring(win:GetScale()) .. ")")
	pick("fit")
	eq(W.db.scale, nil, "Fit my screen: no size of its own")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: advanced shows and hides advanced settings rows", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "window", false)
	local ctl = st.controls.advanced
	ok(not st.controls.foldWide:IsVisible(), "simple mode: advanced row foldWide is hidden")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	ok(st.controls.foldWide:IsVisible(), "advanced mode: advanced row foldWide is visible")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	ok(not st.controls.foldWide:IsVisible(), "simple mode restored: foldWide is hidden")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: reduceMotion stops minimap pulse animation", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "sound", false)
	local ctl = st.controls.reduceMotion
	local mm = W.UI.state.minimap
	W.UI.FlashMinimap(true)
	ok(mm.pulse.running == true, "reduceMotion off: minimap pulse runs")

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	ok(not mm.pulse.running, "reduceMotion on: running minimap pulse stopped")

	W.UI.FlashMinimap(true)
	ok(not mm.pulse.running, "reduceMotion on: FlashMinimap does not start pulse")

	c:clickOn(ctl)
	w:advance(0.4)
	W.UI.FlashMinimap(true)
	ok(mm.pulse.running == true, "reduceMotion off restored: minimap pulse runs again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: fx changes W.Theme.FxLevel and suppresses W.FX.Play when off", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSection(ctx, "sound", false)
	local ctl = st.controls.fx
	eq(W.Theme.FxLevel(), "full", "fx starts full")
	local h1 = W.FX.Play("milestone", W.UI.state.win, { size = 72 })
	ok(h1 ~= nil, "fx full: W.FX.Play returns a handle")
	if h1 and h1.Stop then h1:Stop() end

	ok(clickSeg(c, ctl, "off"), "clicked fx off")
	w:advance(0.4)
	eq(W.Theme.FxLevel(), "off", "fx off: W.Theme.FxLevel() is off")
	local h2 = W.FX.Play("milestone", W.UI.state.win, { size = 72 })
	eq(h2, nil, "fx off: W.FX.Play returns nil")

	ok(clickSeg(c, ctl, "full"), "clicked fx full")
	w:advance(0.4)
	eq(W.Theme.FxLevel(), "full", "fx full: W.Theme.FxLevel() restored to full")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: mapPins shows and hides driver pins on WorldMapFrame", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local mapID = c.env.C_Map.GetBestMapForUnit("player")
	W.drivers["mia runner"] = { key = "mia runner", name = "Mia Runner", spot = "Undercity", state = "open", seen = W.Now(), adAt = W.Now(), online = true, mapID = mapID, x = 0.5, y = 0.5 }
	W.Map.Open(mapID)
	w:advance(0.4)
	local function countShownPins()
		local n = 0
		local sc = c.env.WorldMapFrame and c.env.WorldMapFrame.ScrollContainer
		local roots = { c.env.WorldMapFrame, sc, sc and sc.Child }
		for _, root in ipairs(roots) do
			if root and root.GetChildren then
				for _, ch in ipairs({ root:GetChildren() }) do
					if ch:IsShown() and (ch.key or ch.driver or ch.driverKey or ch.spot) then n = n + 1 end
				end
			end
		end
		return n
	end
	ok(countShownPins() > 0, "mapPins on: driver pin shown on WorldMapFrame")

	local st = openSection(ctx, "map", false)
	local ctl = st.controls.mapPins
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(countShownPins(), 0, "mapPins off: driver pins hidden on WorldMapFrame")

	c:clickOn(ctl)
	w:advance(0.4)
	ok(countShownPins() > 0, "mapPins on restored: driver pin shown again")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: drive.onScreen shows and hides WuberDriveButton", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.4)
	local st = openSection(ctx, "driving", true)
	local ctl = st.controls["drive.onScreen"]
	local btn = c.env.WuberDriveButton
	ok(btn ~= nil, "WuberDriveButton exists")

	ok(clickSeg(c, ctl, "always"), "clicked drive.onScreen always")
	w:advance(0.4)
	ok(btn:IsShown(), "drive.onScreen always: WuberDriveButton is shown")

	ok(clickSeg(c, ctl, "wuber"), "clicked drive.onScreen wuber")
	w:advance(0.4)
	ok(not btn:IsShown(), "drive.onScreen wuber: WuberDriveButton is hidden")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: drive.scale changes WuberDriveButton scale", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.4)
	local st = openSection(ctx, "driving", true)
	ok(clickSeg(c, st.controls["drive.onScreen"], "always"), "set drive.onScreen always")
	w:advance(0.2)
	local ctl = st.controls["drive.scale"]
	local btn = c.env.WuberDriveButton

	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	ctl:SetValue(1.5)
	w:advance(0.4)
	ok(btn:GetScale() > 1.2, "drive.scale 1.5: WuberDriveButton GetScale() increased (got " .. tostring(btn:GetScale()) .. ")")

	ctl:SetValue(1.0)
	w:advance(0.4)
	ok(closeTo(btn:GetScale(), 1.0), "drive.scale 1.0: WuberDriveButton GetScale() restored to 1.0")
	eq(#w.errors, 0, "no Lua errors")
end)

test("settings effect: autoAccept controls automatic group invite acceptance", function()
	local function runAutoAccept(wantOn)
		local ctx = Lib.newWorld()
		local w, c, W = ctx.w, ctx.c, ctx.W
		local d = w:addClient("Dan Driver", { spot = "Orgrimmar", class = "WARLOCK", addons = { "Wuber" }, allowMissing = true })
		w:advance(2)
		d.W.Drive.SetOpen(true)
		w:advance(3)

		local st = openSection(ctx, "riding", true)
		local ctl = st.controls.autoAccept
		ok(ctl.on == true, "autoAccept starts on")
		if not wantOn then
			c:scrollIntoView(ctl)
			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, false, "autoAccept toggled off")
		else
			c:scrollIntoView(ctl)
			c:clickOn(ctl)
			w:advance(0.2)
			c:clickOn(ctl)
			w:advance(0.4)
			eq(ctl.on, true, "autoAccept toggled on")
		end

		ok(W.RequestRide("dan driver") ~= nil, "ride requested from Dan Driver")
		w:advance(0.5)
		d.env.C_PartyInfo.InviteUnit("Anita Lift")
		w:advance(2)
		local inGroup = W.InGroup()
		eq(#w.errors, 0, "no Lua errors")
		return inGroup
	end

	ok(not runAutoAccept(false), "autoAccept off: rider did not auto-accept invite")
	ok(runAutoAccept(true), "autoAccept on: rider auto-accepted invite")
end)

test("settings effect: drive.autoInvite controls automatic party invite on rider request", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Drive.SetOpen(true)
	w:advance(0.4)
	local st = openSection(ctx, "driving", false)
	local ctl = st.controls["drive.autoInvite"]
	ok(ctl.on == true, "drive.autoInvite starts on")

	-- Turn drive.autoInvite OFF
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "drive.autoInvite toggled off")

	w:addBot("Dan Moss", { spot = "Ratchet", acceptsInvites = true })
	w:advance(0.5)
	w:botWhisper("Dan Moss", c, "summ to Undercity pls")
	w:advance(1.5)
	local dan1 = W.Drive.customers["dan moss"]
	ok(dan1 == nil or dan1.state ~= "joined", "drive.autoInvite off: Dan Moss was not auto-invited")

	-- Turn drive.autoInvite ON
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "drive.autoInvite toggled on")
	w:botWhisper("Dan Moss", c, "summ to Undercity pls")
	w:advance(1.5)
	local dan2 = W.Drive.customers["dan moss"]
	ok(dan2 ~= nil and (dan2.state == "invited" or dan2.state == "joined"), "drive.autoInvite on: Dan Moss was auto-invited (state=" .. tostring(dan2 and dan2.state) .. ")")
	eq(#w.errors, 0, "no Lua errors")
end)
