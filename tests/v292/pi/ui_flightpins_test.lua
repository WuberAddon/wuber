local T = ...
local test, ok, H = T.test, T.ok, T.H

test("pitrickle FlightPins windowRects skips ui.phone when ui.win is nil", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, heard = r.env.GetTime() }
	local Mod = r.W.Mod("UI.FlightPins")
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(1.2)
	local pin = Mod.Pins()[1]
	ok(pin and pin.tag and H.visible(pin.tag), "control: a price tag shows")
	local tr = H.rect(pin.tag)

	local env = r.env
	local ui = r.W.Mod("UI.Kit").ui
	ok(type(ui) == "table", "KitMod.ui exists")
	local savedWin, savedPhone = ui.win, ui.phone
	local phone = env.CreateFrame("Frame", nil, env.UIParent)
	phone:SetSize(200, 150)
	phone:ClearAllPoints()
	phone:SetPoint("LEFT", env.UIParent, "BOTTOMLEFT", tr.l + 2, tr.b + tr.h / 2)
	phone:Show()
	ui.win = nil
	ui.phone = phone

	Mod.Refresh()
	pin = Mod.Pins()[1]
	local under = false
	if pin and pin.tag and H.visible(pin.tag) then
		local t, p = H.rect(pin.tag), H.rect(phone)
		under = t.l + 0.5 < p.l + p.w and p.l + 0.5 < t.l + t.w and t.b + 0.5 < p.b + p.h and p.b + 0.5 < t.b + t.h
	end
	ui.win, ui.phone = savedWin, savedPhone
	ok(not under, "price tag must not draw over ui.phone when ui.win is nil")
	T.clean(w)
end)

test("pitrickle FlightPins windowRects skips ui.top when ui.phone is nil", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768 })
	T.settle(w)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, heard = r.env.GetTime() }
	local Mod = r.W.Mod("UI.FlightPins")
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = { "Orgrimmar" } }))
	w:advance(1.2)
	local pin = Mod.Pins()[1]
	ok(pin and pin.tag and H.visible(pin.tag), "control: a price tag shows")
	local tr = H.rect(pin.tag)

	local env = r.env
	local ui = r.W.Mod("UI.Kit").ui
	ok(type(ui) == "table", "KitMod.ui exists")
	local savedPhone, savedTop = ui.phone, ui.top
	local topBar = env.CreateFrame("Frame", nil, env.UIParent)
	topBar:SetSize(200, 150)
	topBar:ClearAllPoints()
	topBar:SetPoint("LEFT", env.UIParent, "BOTTOMLEFT", tr.l + 2, tr.b + tr.h / 2)
	topBar:Show()
	ui.phone = nil
	ui.top = topBar

	Mod.Refresh()
	pin = Mod.Pins()[1]
	local under = false
	if pin and pin.tag and H.visible(pin.tag) then
		local t, p = H.rect(pin.tag), H.rect(topBar)
		under = t.l + 0.5 < p.l + p.w and p.l + 0.5 < t.l + t.w and t.b + 0.5 < p.b + p.h and p.b + 0.5 < t.b + t.h
	end
	ui.phone, ui.top = savedPhone, savedTop
	ok(not under, "price tag must not draw over ui.top when ui.phone is nil")
	T.clean(w)
end)
