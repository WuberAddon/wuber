-- 3.0.0: the big button and a trade: a click that was meant for other words accepts nothing, a click on the full fare is taken at once.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local ANA, BOB, CAM, DAN, EVE = "Ana Smith", "Bob Helper", "Cam Helper", "Dan Miller", "Eve Moss"

-- Ana drives with two clickers; Dan has landed and his trade window is open, with nothing in it yet
local function scene()
	local w = H.NewWorld({})
	w.helperEvents = false
	local ana = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } }, captain = "", wizard = true } } } } })
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "ROGUE", money = 500000 }) end
	w:group({ ANA, BOB, CAM, DAN, EVE })
	w:advance(1)
	local DR = ana.W.Drive
	DR.SetOpen(true)
	w:advance(3)
	DR.Do("ADD", DAN)
	w:advance(1)
	DR.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	w:clickPortal(BOB) w:clickPortal(CAM)
	ana:fire("BAG_UPDATE_DELAYED")
	local c = DR.customers[key(DAN)]
	for _ = 1, 40 do if c.state == "arrived" then break end w:advance(0.25) end
	eq(c.state, "arrived", "setup: Dan is here")
	for _ = 1, 40 do if w:player(DAN).trade then break end w:advance(0.25) end
	local n = 0
	ana.env.TradeFrameTradeButton:HookScript("OnClick", function() n = n + 1 end)
	local function gold(g, s, copper) w:typeTradeMoney(w:player(DAN), g, s, copper) w:advance(0.1) end
	return w, ana, DR, gold, function() ana:clickOn(ana.env.WuberDriveButton) return n end
end

test("v300 trade click: the gold was taken out and less is put in: the click of that moment accepts nothing, the next does", function()
	local w, ana, DR, gold, press = scene()
	DR.SetOpt("acceptUnder", true)
	gold(2, 0, 0)
	w:advance(2)
	eq(DR.Plan().title, "Accept 2g from Dan", "control")
	gold(0, 0, 0)
	gold(1, 0, 0)
	eq(DR.Plan().title, "Accept 1g from Dan", "control")
	eq(press(), 0, "meant for 2g")
	w:advance(0.5)
	eq(press(), 1, "the words have stood")
	T.clean(w)
end)

test("v300 trade click: less than the fare, with smaller payments allowed: the first click is taken once the words have stood", function()
	local w, ana, DR, gold, press = scene()
	DR.SetOpt("acceptUnder", true)
	gold(0, 0, 1)
	eq(press(), 0, "it has only just come")
	w:advance(0.5)
	eq(press(), 1, "read, and wanted")
	T.clean(w)
end)

for _, under in ipairs({ false, true }) do
	test("v300 trade click: the full fare is accepted at once, smaller payments " .. (under and "allowed" or "not allowed"), function()
		local w, ana, DR, gold, press = scene()
		DR.SetOpt("acceptUnder", under)
		gold(1, 0, 0)
		eq(press(), 1, "no wait")
		T.clean(w)
	end)
end

test("v300 trade click: the gold went down just before a double click: neither click accepts it; a double click on what stood there does", function()
	local w, ana, DR, gold, press = scene()
	DR.SetOpt("acceptUnder", true)
	gold(1, 0, 0)
	w:advance(2)
	gold(0, 1, 0)
	eq(press(), 0, "the first click was meant for 1g")
	w:advance(0.2)
	eq(press(), 0, "and so was its second half")
	w:advance(1)
	eq(press(), 1, "a new click takes what is read now")
	T.clean(w)
	w, ana, DR, gold, press = scene()
	gold(1, 0, 0)
	w:advance(2)
	eq(press(), 1, "the full fare, long on show: accepted")
	w:advance(0.2)
	eq(press(), 2, "the second click closes the game's wait")
	T.clean(w)
end)
