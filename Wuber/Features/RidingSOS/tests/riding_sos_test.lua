local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider(spot)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = spot or "Orgrimmar" })
	T.settle(w)
	return w, c, c.W, c.W.Mod("Features.RidingSOS.SOS")
end

local function driver(W, name, price, dest)
	local key = W.Key(name)
	local d = { key = key, name = name, addr = name, state = "open", team = 3, seats = 1, queue = 0,
		price = price, dest = dest or "Ratchet", destOk = true, heard = W.Now() }
	W.drivers[key] = d
	return d
end

local function button(c)
	for _, child in ipairs({ c.env.UIParent:GetChildren() }) do
		if child:GetObjectType() == "Button" then
			for _, region in ipairs({ child:GetRegions() }) do
				local path = region.GetTextureFilePath and region:GetTextureFilePath()
				if type(path) == "string" and path:find("RidingSOS", 1, true) then return child, path end
			end
		end
	end
end

test("Riding SOS: off by default, controls persist and reject invalid fare", function()
	local w, c, W, sos = rider()
	eq(sos.SettingsGroup("map"), nil)
	eq(#W.FeatureSettingsGroups("riding"), 0)
	eq(button(c), nil)
	W.SetFeature("ridingsos", true)
	local group = W.FeatureSettingsGroups("riding")[1]
	eq(group.title, "SOS")
	eq(#group.rows[2].choices, 3)
	eq(sos.Fare(), 20000)
	eq(button(c):IsShown(), false)
	W.UI.OpenSettings("riding")
	local page = W.Mod("UI.Settings.Rows").Shown("riding")
	page:Do("sosEnabled", "on", true)
	eq(button(c):IsShown(), true)
	for _, icon in ipairs({ "2", "3", "1" }) do
		page:Do("sosIcon", "value", icon)
		eq(sos.Icon(), icon)
		local _, path = button(c)
		ok(path:find("Icon" .. icon, 1, true))
	end
	page:Do("sosFare", "value", "50s")
	eq(sos.Fare(), 5000)
	eq(sos.SettingsGroup("riding").rows[3].value, "50s")
	eq(page:Do("sosFare", "value", "49s"), false)
	page:Do("sosFare", "value", "1g25s")
	eq(sos.SettingsGroup("riding").rows[3].value, "1g 25s")
	eq(sos.Fare(), 12500)
	eq(page:Do("sosFare", "value", "-1"), false)
	eq(sos.Fare(), 12500)
	W.SetFeature("ridingsos", false)
	eq(button(c):IsShown(), false)
	T.clean(w)
end)

test("Riding SOS: cheapest eligible fare across destinations", function()
	local w, _, W, sos = rider()
	local a = driver(W, T.ANITA, 12500)
	local b = driver(W, "Bramble", 10000, "Crossroads")
	eq(sos.Offer().key, b.key)
	for _, case in ipairs({
		{ "team", 2 }, { "seats", 0 }, { "queue", 1 }, { "ahead", 1 }, { "state", "busy" },
		{ "danger", 1 }, { "destOk", false }, { "told", true }, { "dest", "Orgrimmar" }, { "price", 20001 },
	}) do
		local field, before = case[1], b[case[1]]
		b[field] = case[2]
		eq(sos.Offer().key, a.key, field)
		b[field] = before
	end
	sos.SetFare("1")
	eq(sos.Offer().key, b.key, "cap is inclusive")
	sos.SetFare("0.99")
	eq(sos.Offer(), nil)
	b.price, b.wuberHour = 5000, true
	sos.SetFare("50s")
	eq(sos.Offer().key, b.key, "the 50s cap allows an eligible 50s offer")
	T.clean(w)
end)

test("Riding SOS: drag, restricted account, one combat request and no resend", function()
	local w, c, W, sos = rider()
	W.SetFeature("ridingsos", true)
	sos.SettingsGroup("riding").rows[1].commit(true)
	local b = button(c)
	local d = driver(W, T.ANITA, 12500)
	local sends = 0
	local send = W.SendTo
	W.SendTo = function(name, kind, ...)
		if kind == "R" then sends = sends + 1 return true end
		return send(name, kind, ...)
	end
	c:drag(b, 20, 10)
	b:GetScript("OnClick")(b) -- direct-click: exercise a release callback delivered after the drag
	eq(sends, 0)
	ok(W.db.ridingSOSPosition.x)
	W.net.cantSend = true
	c:clickOn(b)
	eq(sends, 0)
	W.net.cantSend = false
	w:enterCombat(c)
	c:clickOn(b)
	eq(sends, 0, "first combat click only shows the fare")
	c:clickOn(b)
	eq(sends, 0, "rapid double-click cannot confirm")
	w:advance(0.4)
	c:clickOn(b)
	eq(sends, 1)
	eq(W.ride.driverKey, d.key)
	eq(W.ride.fareToCome, 12500)
	c:clickOn(b)
	w:advance(10)
	eq(sends, 1)
	T.clean(w)
end)

local function feedback(c)
	local _, card = c.W.Mod("Features.RidingSOS.SOS").Views()
	if not card:IsShown() then return "" end
	local lines = {}
	for _, region in ipairs({ card:GetRegions() }) do
		local value = region.IsShown and region:IsShown() and region.GetText and region:GetText()
		if type(value) == "string" then lines[#lines + 1] = value end
	end
	return table.concat(lines, "\n")
end

local function enable(W, sos, c)
	W.SetFeature("ridingsos", true)
	sos.SettingsGroup("riding").rows[1].commit(true)
	return button(c)
end

test("Riding SOS: shows exact fare and reprompts on price, destination or driver change", function()
	local w, c, W, sos = rider()
	local b = enable(W, sos, c)
	eq(sos.Fare(), 20000, "the settings cap is higher than the quoted fare")
	local d = driver(W, T.ANITA, 12501)
	local requested
	W.SendTo = function(name, kind, id, destination, price)
		if kind == "R" then requested = { name, destination, price } end
		return true
	end
	c:clickOn(b)
	ok(feedback(c):find("Ratchet\nQuoted fare 1g 25s 1c", 1, true))
	ok(feedback(c):find("driver list may be incomplete", 1, true))
	ok(not feedback(c):find("\\n", 1, true), "no escaped line breaks appear")
	local _, _, countdown = sos.Views()
	eq(countdown:GetText(), "8")
	w:advance(1.1)
	eq(countdown:GetText(), "7")
	eq(requested, nil)
	w:advance(0.5)
	d.price = 12600
	c:clickOn(b)
	ok(feedback(c):find("Offer changed", 1, true))
	ok(feedback(c):find("Quoted fare 1g 26s", 1, true))
	eq(requested, nil, "higher fare needs a new click")
	w:advance(0.5)
	d.dest = "Crossroads"
	c:clickOn(b)
	ok(feedback(c):find("Crossroads", 1, true))
	eq(requested, nil, "destination change needs a new click")
	w:advance(0.5)
	local nextDriver = driver(W, "Bramble", 12000)
	c:clickOn(b)
	ok(feedback(c):find("Bramble → Ratchet", 1, true))
	eq(requested, nil, "cheaper newly heard driver needs a new click")
	w:advance(0.5)
	c:clickOn(b)
	eq(requested[1], nextDriver.name)
	eq(requested[2], "Ratchet")
	eq(requested[3], 12000)
	T.clean(w)
end)

test("Riding SOS: expired, stale and vanished offers cannot be confirmed", function()
	local w, c, W, sos = rider()
	local b = enable(W, sos, c)
	local d = driver(W, T.ANITA, 12500)
	local sends = 0
	W.SendTo = function(_, kind)
		if kind == "R" then sends = sends + 1 end
		return true
	end
	c:clickOn(b)
	w:advance(8.1)
	c:clickOn(b)
	ok(feedback(c):find("Confirm SOS ride", 1, true))
	eq(sends, 0)
	w:advance(0.5)
	d.heard = W.Now() - 5000
	c:clickOn(b)
	ok(feedback(c):find("No eligible summon heard", 1, true))
	eq(sends, 0)
	d = driver(W, T.ANITA, 12500)
	c:clickOn(b)
	w:advance(0.5)
	d.state = "paused"
	c:clickOn(b)
	ok(feedback(c):find("No eligible summon heard", 1, true))
	eq(sends, 0)
	T.clean(w)
end)


test("Riding SOS: Orgrimmar at 1g beats Kargath at 2g when eligible", function()
	local w, _, W, sos = rider("Ratchet")
	local org = driver(W, "Bramble", 10000, "Orgrimmar")
	local kargath = driver(W, T.ANITA, 20000, "Kargath")
	org.orderPrice = 30000
	eq(sos.Offer().key, org.key, "rank by the current fare despite the higher order price")
	eq(sos.Offer().price, 10000)
	org.queue = 1
	eq(sos.Offer().key, kargath.key, "a queued 1g driver is skipped")
	org.queue, org.seats = 0, 0
	eq(sos.Offer().key, kargath.key, "a full 1g driver is skipped")
	org.seats, org.team = 1, 2
	eq(sos.Offer().key, kargath.key, "a crew that still needs a clicker is skipped")
	T.clean(w)
end)

test("Riding SOS: an abandoned preview clears and the next click starts fresh", function()
	local w, c, W, sos = rider()
	local b = enable(W, sos, c)
	driver(W, T.ANITA, 20000, "Kargath")
	local sends, quoted = 0
	W.SendTo = function(_, kind, _, _, fare)
		if kind == "R" then sends, quoted = sends + 1, fare end
		return true
	end
	c:clickOn(b)
	eq(sends, 0)
	w:advance(8.2)
	eq(feedback(c), "")
	driver(W, "Bramble", 12500, "Crossroads")
	c:clickOn(b)
	ok(feedback(c):find("Confirm SOS ride", 1, true), "after expiry the click starts a fresh preview")
	ok(feedback(c):find("Quoted fare 1g 25s", 1, true))
	eq(sends, 0)
	c:clickOn(b)
	eq(sends, 0, "a rapid double-click still does not confirm")
	w:advance(0.5)
	c:clickOn(b)
	eq(sends, 1)
	eq(quoted, 12500)
	T.clean(w)
end)
