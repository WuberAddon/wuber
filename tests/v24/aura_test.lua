-- Wuber 2.4, part 5a: the turning ring round map pins and flight map markers (3.0.0: a fine line in the theme's colour with a light that
-- runs round it, UI.Map.Pins Mod.Ring). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state

local function hasScaleAnim(obj)
	local groups = {}
	if type(obj.GetAnimationGroups) == "function" then
		local list = { obj:GetAnimationGroups() }
		for i = 1, #list do
			if type(list[i]) == "table" then groups[#groups + 1] = list[i] end
		end
	end
	local st = S and S[obj]
	if st then
		for _, key in ipairs({ "animGroups", "animationGroups", "anims", "groups" }) do
			local t = st[key]
			if type(t) == "table" then
				for i = 1, #t do
					if type(t[i]) == "table" then groups[#groups + 1] = t[i] end
				end
			end
		end
	end
	if type(obj.wuberAnims) == "table" then
		for _, g in pairs(obj.wuberAnims) do
			if type(g) == "table" then groups[#groups + 1] = g end
		end
	end
	for i = 1, #groups do
		local ag = groups[i]
		local anims = {}
		if type(ag.GetAnimations) == "function" then
			local list = { ag:GetAnimations() }
			for j = 1, #list do
				if type(list[j]) == "table" then anims[#anims + 1] = list[j] end
			end
		end
		local agst = S and S[ag]
		if agst then
			for _, key in ipairs({ "animations", "anims" }) do
				local t = agst[key]
				if type(t) == "table" then
					for j = 1, #t do
						if type(t[j]) == "table" then anims[#anims + 1] = t[j] end
					end
				end
			end
		end
		for j = 1, #anims do
			local a = anims[j]
			local kind = type(a.GetObjectType) == "function" and a:GetObjectType() or (S and S[a] and (S[a].kind or S[a].type or S[a].objectType))
			if kind == "Scale" then return true end
		end
	end
	return false
end

local function hasFontString(frame)
	if type(frame.GetRegions) == "function" then
		local regs = { frame:GetRegions() }
		for i = 1, #regs do
			local reg = regs[i]
			local kind = type(reg) == "table" and (type(reg.GetObjectType) == "function" and reg:GetObjectType() or (S and S[reg] and S[reg].type))
			if kind == "FontString" then return true end
		end
	end
	local st = S and S[frame]
	if st and type(st.regions) == "table" then
		for i = 1, #st.regions do
			local reg = st.regions[i]
			local kind = type(reg) == "table" and (type(reg.GetObjectType) == "function" and reg:GetObjectType() or (S and S[reg] and S[reg].type))
			if kind == "FontString" then return true end
		end
	end
	if type(frame.GetChildren) == "function" then
		local kids = { frame:GetChildren() }
		for i = 1, #kids do
			if type(kids[i]) == "table" and hasFontString(kids[i]) then return true end
		end
	end
	return false
end

local function addDriver(r, key, opts)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = opts.name or key,
		key = key,
		dest = opts.dest,
		price = opts.price or 5000,
		state = opts.state or "open",
		team = opts.team or 3,
		service = opts.service,
		heard = r.env.GetTime(),
	}
end

local function rgb(tex)
	local r, g, b = tex:GetVertexColor()
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
local function onMap(r, role) return ("%.2f %.2f %.2f"):format(r.W.Mod("UI.Map.Base").OnMap(role)) end
local function open()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.fx = "full"
	return w, r, r.W.Mod("UI.Map.Pins")
end
local function ringOn(r, Pins, size)
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetPoint("CENTER")
	host:SetSize(size, size)
	return Pins.Ring(host, size), host
end
-- the turn between two moments, in (-pi, pi]: positive is anticlockwise
local function turned(a, b)
	local d = (b - a) % (2 * math.pi)
	return d > math.pi and d - 2 * math.pi or d
end

test("v24 aura: Mod.Ring is a line with a dark one under it, in the theme's colour, and has mouse off", function()
	local w, r, Pins = open()
	local ring, host = ringOn(r, Pins, 32)
	eq(ring.frame:GetParent(), host, "a child of what it stands round")
	eq(ring.frame:GetWidth(), 56, "12 wider on each side") eq(ring.frame:GetHeight(), 56)
	ok(not ring.frame:IsMouseEnabled(), "it takes no mouse")
	eq(rgb(ring.line), onMap(r, "accent"), "the theme's colour")
	eq(rgb(ring.outline), "0.00 0.00 0.00", "a dark line under it: the map may be snow")
	eq((ring.outline:GetDrawLayer()), "BACKGROUND") eq((ring.line:GetDrawLayer()), "ARTWORK")
	ok(ring.outline:GetWidth() > ring.line:GetWidth(), "it reaches past the line")
	ok(ring.line:GetWidth() > 32 and ring.outline:GetWidth() <= 56, "round the thing, inside its own frame")
	ring:SetTone("gold")
	eq(rgb(ring.line), onMap(r, "gold"), "gold for the high ranks")
	ring:SetTone("plain")
	eq(rgb(ring.line), onMap(r, "off"), "grey for a very low price")
	ring:SetTone("open")
	r.W.Theme.ApplyTheme("frost", true)
	eq(rgb(ring.line), onMap(r, "accent"), "another theme: its colour, at once")
	ring:SetSize(40)
	eq(ring.frame:GetWidth(), 64, "SetSize goes by what stands in it")
	eq(ring.light:GetWidth(), ring.line:GetWidth(), "the light runs on the line")
	T.clean(w)
end)

test("v24 aura: the light runs on fx full, anticlockwise; light and off show the ring still, and it follows SETTINGS fx", function()
	local w, r, Pins = open()
	local ring = ringOn(r, Pins, 32)
	ring:Start()
	ok(H.visible(ring.frame) and ring:Turning() and H.visible(ring.light), "full: shown, the light runs")
	w:advance(0.2)
	local a = ring.light:GetRotation()
	w:advance(1)
	ok(math.abs(turned(a, ring.light:GetRotation()) - math.pi / 2) < 0.12, "a quarter anticlockwise in 1 s")
	for _, fx in ipairs({ "light", "off" }) do
		r.W.db.fx = fx
		r.W.Fire("SETTINGS", "fx")
		ok(H.visible(ring.frame) and H.visible(ring.line), fx .. ": the ring stays")
		ok(not ring:Turning() and not H.visible(ring.light), fx .. ": no light runs")
		ring:Start()
		ok(H.visible(ring.frame) and not ring:Turning(), fx .. ": the same when it is started then")
	end
	r.W.db.fx = "full"
	r.W.Fire("SETTINGS", "fx")
	ok(ring:Turning(), "full again: it runs again")
	r.W.db.reduceMotion = true
	r.W.Fire("SETTINGS", "reduceMotion")
	ok(not ring:Turning() and H.visible(ring.line), "Reduce motion: the ring, still")
	r.W.db.reduceMotion = false
	r.W.Fire("SETTINGS", "reduceMotion")
	ok(ring:Turning(), "and back")
	ring:Stop()
	ok(not ring:Turning(), "Stop stops it")
	ring:Hide()
	ok(not H.visible(ring.frame), "Hide hides it")
	T.clean(w)
end)

test("v24 aura: open driver map pin wears a shown ring; busy or closed does not; hiding stops it", function()
	local w, r, Pins = open()
	local pin = Pins.NewPin(r.env.UIParent)
	ok(pin.auraRing, "pin builds a ring once")
	ok(not pin.auraRing.frame:IsShown(), "it starts hidden on a fresh pin")

	local function d(state) return { key = "anita lift", name = T.ANITA, dest = "Ratchet", price = 5000, state = state, team = 3 } end
	Pins.SetLevels(pin, 100)
	Pins.Paint(pin, d("open"), false, 0.8, false)
	pin:Show()
	local aura = pin.auraRing
	ok(H.visible(aura.frame), "open driver pin wears a shown ring")
	ok(aura:Turning(), "it turns on full fx")
	ok(aura.frame:GetFrameLevel() < pin.body:GetFrameLevel(), "it sits under the pin's body")

	Pins.Paint(pin, d("busy"), false, 0, false)
	eq(pin.auraRing, aura, "pin reuses the same ring")
	ok(not aura.frame:IsShown() and not aura:Turning(), "busy: no ring")
	Pins.Paint(pin, d("closed"), false, 0, false)
	ok(not aura.frame:IsShown() and not aura:Turning(), "closed: no ring")

	Pins.Paint(pin, d("open"), true, 0.8, false)
	ok(H.visible(aura.frame) and aura:Turning(), "open again: the ring again")
	ok(H.visible(pin.halo), "the chosen pin's light still shows")
	ok(H.visible(pin.tag), "the chosen pin's price still shows")
	ok(pin.pulsing, "the chosen pin's pulse still runs")

	pin:Hide()
	ok(not aura:Turning(), "hiding the pin stops the ring")
	ok(not aura.frame:IsShown(), "hiding the pin hides the ring")
	T.clean(w)
end)

test("v24 aura: no Scale animation on the ring or pin tag, no font string inside the ring's frame", function()
	local w, r, Pins = open()
	local pin = Pins.NewPin(r.env.UIParent)
	Pins.Paint(pin, { key = "anita lift", name = T.ANITA, dest = "Ratchet", price = 5000, state = "open", team = 3 }, true, 0.8, false)
	pin:Show()
	local aura = pin.auraRing
	ok(not hasScaleAnim(pin), "no Scale animation on pin itself")
	for _, part in ipairs({ "frame", "outline", "line", "light" }) do ok(not hasScaleAnim(aura[part]), "no Scale animation on the ring's " .. part) end
	ok(not hasScaleAnim(pin.tag), "no Scale animation on pin tag")
	ok(not hasFontString(aura.frame), "the ring's frame holds no font string")
	eq(pin.tag:GetParent(), pin, "pin tag is a child of pin")
	eq(pin.tagText:GetParent(), pin.tag, "its words stand on it")
	T.clean(w)
end)

test("v24 aura: flight map marker of an open driver wears the ring with mouse off and TAXIMAP_CLOSED stops it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	r.W.db.fx = "full"
	addDriver(r, "anita lift", { name = "Anita Lift", dest = "Orgrimmar", price = 5000, state = "open" })

	local FlightMod = r.W.Mod("UI.FlightPins")
	local nodes = H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } })
	w:openTaxiMap(r, nodes)
	w:advance(0.5)

	local pins = FlightMod.Pins()
	eq(#pins, 1, "one flight map pin shown")
	local m = pins[1].marker
	ok(m and H.visible(m), "flight map marker visible")
	eq(m:GetWidth(), 38, "flight map marker width matches 2 * (R + 3)")
	eq(m:GetHeight(), 38, "flight map marker height matches 2 * (R + 3)")
	ok(m.aura and H.visible(m.aura.frame), "flight map marker wears the shown aura")
	eq(m.aura.frame:GetWidth(), 38, "flight map marker aura matches marker size")
	eq(rgb(m.aura.line), onMap(r, "accent"), "in the theme's colour")
	ok(m.aura:Turning(), "flight map marker aura turns on full fx")
	ok(not m:IsMouseEnabled(), "flight map marker keeps mouse off")
	ok(not m.aura.frame:IsMouseEnabled(), "flight map marker aura frame keeps mouse off")
	ok(pins[1].tag and H.visible(pins[1].tag), "flight map price tag still shown")
	local mr = H.rect(m)
	local tr = H.rect(pins[1].tag)
	ok(tr.l + tr.w <= mr.l or mr.l + mr.w <= tr.l or tr.b + tr.h <= mr.b or mr.b + mr.h <= tr.b, "price tag sits beside the whole aura ring")

	w:closeTaxiMap(r)
	w:advance(0.2)
	ok(not m.aura:Turning(), "TAXIMAP_CLOSED stops the flight map marker aura")
	ok(not H.visible(m.aura.frame), "TAXIMAP_CLOSED hides the flight map marker aura")
	ok(not H.visible(m), "TAXIMAP_CLOSED hides the flight map marker")

	r.W.db.fx = "light"
	w:openTaxiMap(r, nodes)
	w:advance(0.5)
	ok(H.visible(m.aura.frame), "reopened on light fx: aura still shown")
	ok(not m.aura:Turning(), "reopened on light fx: aura does not turn")
	w:closeTaxiMap(r)
	T.clean(w)
end)

test("v24 aura: the ring is hollow round whatever stands in it, small or large", function()
	local w, r, Pins = open()
	local pin = Pins.NewPin(r.env.UIParent)
	eq(pin.auraRing.frame:GetWidth(), pin:GetWidth() + 24, "a pin's ring goes round the pin")
	for _, inner in ipairs({ 4, 14, 22, 40 }) do
		local ring = ringOn(r, Pins, inner)
		-- (the drawn line is brightest at 0.9 of its picture and fades out inwards by 0.7)
		ok(0.7 * ring.line:GetWidth() >= inner * 0.8, "the line leaves room for what is " .. inner .. " wide")
		ok(ring.line:GetWidth() < ring.outline:GetWidth() and ring.outline:GetWidth() <= inner + 24, "and stays in the room the tags keep free")
	end
	T.clean(w)
end)
