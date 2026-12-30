-- #87: the flight map's price tags dodge Wuber's window where it stands now: half a second after the window moves over a tag, no
-- tag sits under it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function crosses(a, b)
	return a.l + 0.5 < b.l + b.w and b.l + 0.5 < a.l + a.w and a.b + 0.5 < b.b + b.h and b.b + 0.5 < a.b + a.h
end

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1365, screenH = 768, saved = { Wuber = { coach = true } } })
	T.settle(w)
	local names = { "Orgrimmar", "Crossroads", "Ratchet" }
	r.W.drivers = r.W.drivers or {}
	for i, n in ipairs(names) do
		r.W.drivers["drv" .. i] = { name = "Drv" .. i, key = "drv" .. i, dest = n, price = 5000, state = "open", team = 3, heard = r.env.GetTime() }
	end
	-- the flight points are lifted to the top of the map, clear of the window
	local real = r.env.TaxiNodePosition
	r.env.TaxiNodePosition = function(i)
		local x, y = real(i)
		if not x then return x, y end
		return x, y * 0.01
	end
	w:advance(5)
	local Pins = r.W.Mod("UI.FlightPins")
	local K = r.W.Mod("UI.Kit")
	r.W.UI.Toggle(true)
	w:advance(1)
	w:openTaxiMap(r, H.realTaxi("Kalimdor", "Thunder Bluff", { known = names }))
	w:advance(1.5)
	return w, r, Pins, K
end

local function moveWinTo(r, win, l, b)
	win:ClearAllPoints()
	win:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", l, b)
end

test("i87: after the window moves over a price tag, half a second later no tag is under the window", function()
	local w, r, Pins, K = setup()
	local win = K.ui.win
	ok(win and H.visible(win), "control: Wuber shows")
	local tag
	for _, p in ipairs(Pins.Pins()) do if p.tag and H.visible(p.tag) then tag = p.tag break end end
	ok(tag, "control: a tag shows")
	if win and tag then
		local tr, wr = H.rect(tag), H.rect(win)
		moveWinTo(r, win, tr.l + 2 - 0, tr.b + tr.h / 2 - wr.h / 2)
		-- half a second later, and again later
		for _, t in ipairs({ 0.5, 1.5 }) do
			w:advance(t)
			for _, p in ipairs(Pins.Pins()) do
				if p.tag and H.visible(p.tag) then
					ok(not crosses(H.rect(p.tag), H.rect(win)), "after " .. t .. " s a tag for " .. tostring(p.node) .. " is not under the window")
				end
			end
		end
	end
	T.clean(w)
end)

