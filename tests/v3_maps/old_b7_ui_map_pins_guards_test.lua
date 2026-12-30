-- Cases taken out of tests/mutation/b7_ui_map_pins_guards_test.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function mapWithBob(opts)
	opts = opts or {}
	local w = T.newWorld()
	local d = T.driver(w, T.BOB, { spot = opts.spot or "Orgrimmar" })
	local r = T.rider(w, T.TESTCHAR, { spot = opts.spot or "Orgrimmar" })
	T.settle(w)
	T.goOnline(d, { price = opts.price or 15000 })
	w:advance(2)
	return w, r, d
end

local function visiblePins(r)
	local out = {}
	local base = r.W.Mod("UI.Map.Base")
	for _, p in ipairs(base and base.pins or {}) do
		if p:IsShown() then out[#out + 1] = p end
	end
	return out
end

local function collectTexts(frame)
	local out = {}
	for _, reg in ipairs({ frame:GetRegions() }) do
		if reg.GetText then
			local s = reg:GetText()
			if s then out[#out + 1] = s end
		end
	end
	for _, ch in ipairs({ frame:GetChildren() }) do
		for _, reg in ipairs({ ch:GetRegions() }) do
			if reg.GetText then
				local s = reg:GetText()
				if s then out[#out + 1] = s end
			end
		end
	end
	return table.concat(out, "\n")
end

-- guards Wuber/UI/Map/Pins.lua:59 (swap and->or: FxLevel crashes when W.db is false/nil)
-- guards Wuber/UI/Map/Pins.lua:60 (cmp ==->~=: FxLevel misreads W.db.fx == "off" or "light")
-- guards Wuber/UI/Map/Pins.lua:61 (return -> nil: FxLevel returns nil instead of "full")
-- guards Wuber/UI/Map/Pins.lua:68 (drop statement: AuraMT:Show skips self.frame:Show())
test("mutation b7 ui.map.pins: the ring turns on fx full only, and Start brings a hidden one back", function()
	local w, r = mapWithBob()
	local W = r.W
	local PinsMod = W.Mod("UI.Map.Pins")
	local d = W.drivers[next(W.drivers)]
	local function painted(fx)
		W.db.fx = fx
		local pin = PinsMod.NewPin(r.env.UIParent)
		PinsMod.Paint(pin, d, false, 0, false)
		pin:Show()
		return pin
	end
	ok(not painted("off").auraRing:Turning(), "fx=off keeps auraRing from turning")
	ok(not painted("light").auraRing:Turning(), "fx=light keeps auraRing from turning")
	local pin = painted("full")
	ok(pin.auraRing:Turning(), "fx=full turns auraRing")
	pin.auraRing:Hide()
	ok(not pin.auraRing.frame:IsShown(), "auraRing hidden")
	PinsMod.Paint(pin, d, false, 0, false)
	ok(pin.auraRing.frame:IsShown() and pin.auraRing:Turning(), "the next paint reveals it, turning")
	T.clean(w)
end)

-- guards Wuber/UI/Map/Pins.lua:247 (drop statement: tooltip omits "Busy right now" for busy driver)
-- guards Wuber/UI/Map/Pins.lua:253 (24 Dec: with team >= 3 the tooltip says nothing about clickers; until then "No clickers needed")
-- guards Wuber/UI/Map/Pins.lua:264 (drop statement: tooltip omits "This is you" for own pin)
test("mutation b7 ui.map.pins: pin tooltip shows Busy right now and This is you, and no clickers where none are needed", function()
	local w, r = mapWithBob()
	local W = r.W
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = visiblePins(r)
	ok(#pins >= 1, "visible pin found")
	local pin = pins[1]
	local d = W.drivers[pin.key]
	d.state = "busy"
	d.team = 3
	local origMyKey = W.myKey
	W.myKey = pin.key
	H.state[pin].scripts.OnEnter(pin)
	local tip = r.env.WuberTip
	ok(tip and H.visible(tip), "tooltip is shown")
	local joined = collectTexts(tip)
	ok(joined:find("helper", 1, true) == nil and joined:find("clicker", 1, true) == nil and joined:find("Bring ", 1, true) == nil, "tooltip says nothing of clickers: " .. joined)
	ok(joined:find("This is you", 1, true) ~= nil, "tooltip shows This is you")
	H.state[pin].scripts.OnLeave(pin)
	W.myKey = origMyKey
	H.state[pin].scripts.OnEnter(pin)
	ok(collectTexts(tip):find("Busy right now", 1, true) ~= nil, "tooltip shows Busy right now")
	H.state[pin].scripts.OnLeave(pin)
	T.clean(w)
end)

-- guards Wuber/UI/Map/Pins.lua:313 (swap and->or: SetLevels skips or breaks non-plain crown level)
test("mutation b7 ui.map.pins: SetLevels updates frame level of non-plain FX crown", function()
	local w, r = mapWithBob()
	local W = r.W
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = visiblePins(r)
	local pin = pins[1]
	local d = W.drivers[pin.key]
	local origCrown = W.FX.Crown
	local crownFrame = r.env.CreateFrame("Frame", nil, pin.deco)
	W.FX.Crown = function() return crownFrame end
	W.Mod("UI.Map.Pins").Paint(pin, d, false, 0, true)
	W.Mod("UI.Map.Pins").SetLevels(pin, 40)
	eq(crownFrame:GetFrameLevel(), 44, "non-plain crown frame level updated to level + 4")
	W.FX.Crown = origCrown
	T.clean(w)
end)

-- guards Wuber/UI/Map/Pins.lua:456 (drop statement: NewPin skips summon glyph texture fallback)
-- guards Wuber/UI/Map/Pins.lua:457 (drop statement: NewPin skips summon glyph size fallback)
-- guards Wuber/UI/Map/Pins.lua:558 (swap and->or: NewPin skips GameFontNormal fallback when SetFont fails)
test("mutation b7 ui.map.pins: NewPin falls back to the summon glyph when no portal can be made, and its price has a font", function()
	local w, r = mapWithBob()
	local W = r.W
	local Th = W.Theme
	local real = W.FX.Portal
	W.FX.Portal = function() return nil end
	local pin = W.Mod("UI.Map.Pins").NewPin(r.env.UIParent)
	ok(not pin.portal, "no portal")
	local sc = Th.ATLAS.summon
	local l, rr, t, b = pin.glyph:GetTexCoord()
	local isSummonCoord = math.abs(l - sc[1]) < 1e-4 and math.abs(rr - sc[2]) < 1e-4 and math.abs(t - sc[3]) < 1e-4 and math.abs(b - sc[4]) < 1e-4
	ok(H.state[pin.glyph].texture:find("icons", 1, true) and isSummonCoord, "the summon sign stands there")
	local pinSize = W.Mod("UI.Map.Base").PIN
	eq(math.floor(pin.glyph:GetWidth() + 0.5), math.floor(pinSize * 0.6 + 0.5), "summon glyph width set to 0.6 * PIN")
	W.Mod("UI.Map.Pins").Paint(pin, W.drivers[next(W.drivers)], true, 0, false)
	pin:Show()
	eq(pin.tagText:GetText(), W.Money(15000), "the price")
	ok(pin.tagText:GetFont() ~= nil, "in a font of its own")
	W.FX.Portal = real
	T.clean(w)
end)

-- guards Wuber/UI/Map/Pins.lua:606 (local value -> nil: Plain skips CreateTexture)
-- guards Wuber/UI/Map/Pins.lua:607 (drop statement: Plain skips plainIcon[t] = true)
-- guards Wuber/UI/Map/Pins.lua:608 (drop statement: Plain skips SetTexture)
-- guards Wuber/UI/Map/Pins.lua:609 (drop statement: Plain skips SetSize)
-- guards Wuber/UI/Map/Pins.lua:611 (return -> nil: Plain returns nil)
test("mutation b7 ui.map.pins: creator pin falls back to Plain star texture when W.FX.Crown is absent", function()
	local w, r = mapWithBob()
	local W = r.W
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = visiblePins(r)
	local pin = pins[1]
	local d = W.drivers[pin.key]
	local origCrown = W.FX.Crown
	W.FX.Crown = nil
	W.Mod("UI.Map.Pins").Paint(pin, d, false, 0, true)
	ok(pin.crown ~= nil, "plain crown texture created and assigned")
	eq(pin.crown:GetWidth(), 14, "plain crown width is 14")
	local sc = W.Theme.ATLAS.star
	local l, rr, t, b = pin.crown:GetTexCoord()
	ok(type(H.state[pin.crown].texture) == "string" and H.state[pin.crown].texture:find("icons", 1, true) ~= nil
		and math.abs(l - sc[1]) < 1e-4 and math.abs(rr - sc[2]) < 1e-4 and math.abs(t - sc[3]) < 1e-4 and math.abs(b - sc[4]) < 1e-4, "plain crown uses star texture")
	W.Mod("UI.Map.Pins").SetLevels(pin, 55)
	eq(pin.crown.GetFrameLevel, nil, "plain crown is a Texture (not a Frame)")
	W.FX.Crown = origCrown
	T.clean(w)
end)

-- guards Wuber/UI/Map/Pins.lua:659 (drop statement: ShowBadge skips CreateTexture fallback)
-- guards Wuber/UI/Map/Pins.lua:660 (drop statement: ShowBadge skips plainIcon[b] = true)
-- guards Wuber/UI/Map/Pins.lua:661 (local value -> nil: ShowBadge skips info.tex)
-- guards Wuber/UI/Map/Pins.lua:662 (swap or->and: ShowBadge skips default badge texture when info.tex missing)
-- guards Wuber/UI/Map/Pins.lua:664 (drop statement: ShowBadge skips SetSize(14, 14))
test("mutation b7 ui.map.pins: ShowBadge falls back to plain texture when W.FX.Badge is absent", function()
	local w, r = mapWithBob()
	local W = r.W
	r.env.WorldMapFrame:Show()
	w:advance(1)
	local pins = visiblePins(r)
	local pin = pins[1]
	local d = W.drivers[pin.key]
	local origBadge = W.FX.Badge
	local origBadges = W.BADGES
	W.FX.Badge = nil
	W.BADGES = {
		{ id = "b7_custom_tex", texture = "Interface\\Icons\\INV_Misc_Coin_01" },
		{ id = "b7_no_tex" },
	}

	d.badge = "b7_custom_tex"
	W.Mod("UI.Map.Pins").Paint(pin, d, false, 0, false)
	local b1 = pin.badges and pin.badges["b7_custom_tex"]
	ok(b1 ~= nil, "plain badge created for custom texture")
	eq(b1:GetWidth(), 14, "plain badge width is 14")
	eq(b1:GetTexture(), "Interface\\Icons\\INV_Misc_Coin_01", "plain badge uses info.tex")

	d.badge = "b7_no_tex"
	W.Mod("UI.Map.Pins").Paint(pin, d, false, 0, false)
	local b2 = pin.badges and pin.badges["b7_no_tex"]
	ok(b2 ~= nil, "plain badge created when info.tex is nil")
	eq(b2:GetWidth(), 14, "plain fallback badge width is 14")
	ok(type(H.state[b2].texture) == "string" and H.state[b2].texture:lower():find("badge", 1, true) ~= nil, "plain badge falls back to default badge texture")

	W.FX.Badge = origBadge
	W.BADGES = origBadges
	T.clean(w)
end)
