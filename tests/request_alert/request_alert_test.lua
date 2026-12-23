-- 2.6.2 step 09b: sound, toast, and taskbar flash when a rider asks while the queue is empty
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function addDriver(w, name)
	local c = w:addClient(name or "Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60 })
	w:advance(15)
	c.W.Drive.SetOpen(true)
	w:advance(1)
	return c
end

local function hasToast(c, namePart, placePart, pricePart)
	for _, txt in ipairs(c:visibleTexts()) do
		if txt:find(namePart, 1, true)
			and (not placePart or txt:find(placePart, 1, true))
			and (not pricePart or txt:find(pricePart, 1, true)) then
			return txt
		end
	end
	return nil
end

test("request alert: empty queue plays one non-alert sound, shows toast, flashes; 60s cooldown and busy/summon guards hold", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W, DR = c.W, c.W.Drive
	DR.char().price = 5000 -- 50s

	local s0, f0 = #c.sounds, c.flashes
	local r1 = DR.Request("Dan", "whisper", "summon pls")
	w:advance(0.1)

	ok(r1 ~= nil, "first rider row created")
	eq(#c.sounds, s0 + 1, "one sound played for first request")
	ok(c.sounds[s0 + 1] ~= W.SOUND.alert, "request sound is not alert")
	eq(c.flashes, f0 + 1, "FlashClientIcon called once")
	local txt = hasToast(c, "Dan", "Orgrimmar", "50s")
	ok(txt ~= nil, "toast shows rider name, place, and price")

	-- Remove first rider so queue is empty again, then second request within 60s
	DR.Remove(r1, "done")
	w:advance(30)
	local s1, f1 = #c.sounds, c.flashes
	local r2 = DR.Request("Eve", "whisper", "summon pls")
	w:advance(0.1)
	ok(r2 ~= nil, "second rider row created")
	eq(#c.sounds, s1, "within 60s: no second sound")
	eq(c.flashes, f1, "within 60s: no second flash")
	eq(hasToast(c, "Eve", "Orgrimmar"), nil, "within 60s: no second toast")

	-- After 60s, while another rider is waiting (queued): no alert
	DR.Remove(r2, "done")
	w:advance(65)
	r2 = DR.Create("Eve", "queued", "whisper")
	local s2, f2 = #c.sounds, c.flashes
	local r3 = DR.Request("Bob", "whisper", "summon pls")
	w:advance(0.1)
	ok(r3 ~= nil, "third rider row created while r2 waits")
	eq(#c.sounds, s2, "rider waiting: no sound")
	eq(c.flashes, f2, "rider waiting: no flash")
	eq(hasToast(c, "Bob", "Orgrimmar"), nil, "rider waiting: no toast")

	-- While a summon is in progress: no alert
	DR.Remove(r3, "done")
	DR.Remove(r2, "done")
	w:advance(65)
	r2 = DR.Create("Eve", "summoning", "whisper")
	local s3, f3 = #c.sounds, c.flashes
	local r4 = DR.Request("Sam", "whisper", "summon pls")
	w:advance(0.1)
	ok(r4 ~= nil, "fourth rider row created during summon")
	eq(#c.sounds, s3, "summon in progress: no sound")
	eq(c.flashes, f3, "summon in progress: no flash")
	eq(hasToast(c, "Sam", "Orgrimmar"), nil, "summon in progress: no toast")

	T.clean(w)
end)

test("request alert: Fares only and Off stop sound and flash; a fight does not hold the toast back", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W, DR = c.W, c.W.Drive
	DR.char().price = 5000

	-- Fares only: no sound, no flash, toast still shows
	W.db.driverSounds = "fares"
	local s0, f0 = #c.sounds, c.flashes
	local r1 = DR.Request("Dan", "whisper", "summon pls")
	w:advance(0.1)
	ok(r1 ~= nil, "rider row created under Fares only")
	eq(#c.sounds, s0, "Fares only: no request sound")
	eq(c.flashes, f0, "Fares only: no flash")
	ok(hasToast(c, "Dan", "Orgrimmar", "50s") ~= nil, "Fares only: toast still shows")

	-- Off: no sound, no flash, toast still shows
	DR.Remove(r1, "done")
	w:advance(65)
	W.db.driverSounds = "off"
	local s1, f1 = #c.sounds, c.flashes
	local r2 = DR.Request("Eve", "whisper", "summon pls")
	w:advance(0.1)
	ok(r2 ~= nil, "rider row created under Off")
	eq(#c.sounds, s1, "Off: no request sound")
	eq(c.flashes, f1, "Off: no flash")
	ok(hasToast(c, "Eve", "Orgrimmar", "50s") ~= nil, "Off: toast still shows")

	-- Combat: a rider is waiting, so the toast comes at once (the quiet rules hold back news only)
	DR.Remove(r2, "done")
	w:advance(65)
	W.db.driverSounds = "all"
	w:enterCombat(c)
	local r3 = DR.Request("Bob", "whisper", "summon pls")
	w:advance(0.1)
	ok(r3 ~= nil, "rider row created in combat")
	ok(hasToast(c, "Bob", "Orgrimmar", "50s") ~= nil, "in combat: toast shows at once")

	w:leaveCombat(c)
	w:advance(1.5)

	-- Lead and done rows do not block, and manual add does not alert
	DR.Remove(r3, "done")
	w:advance(65)
	DR.Create("OldLead", "lead", "public")
	DR.Create("OldDone", "done", "whisper")
	local s2, f2 = #c.sounds, c.flashes
	local rm = DR.Request("ManAdd", "manual")
	w:advance(0.1)
	ok(rm ~= nil, "manual rider row created")
	eq(#c.sounds, s2, "manual add: no request sound")
	eq(c.flashes, f2, "manual add: no flash")
	eq(hasToast(c, "ManAdd", "Orgrimmar"), nil, "manual add: no toast")

	DR.Remove(rm, "done")
	local r4 = DR.Request("Zoe", "whisper", "summon pls")
	w:advance(0.1)
	ok(r4 ~= nil, "rider row created with only lead/done in queue")
	eq(#c.sounds, s2 + 1, "lead/done do not block request sound")
	eq(c.flashes, f2 + 1, "lead/done do not block flash")
	ok(hasToast(c, "Zoe", "Orgrimmar", "50s") ~= nil, "lead/done do not block toast")

	T.clean(w)
end)

test("request alert: relayed ASK with lower fare shows relayed fare in toast, not leader default", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, shards = 10,
		saved = { Wuber = { chars = { ["anita lift"] = {
			crew = { { name = "Bea Lock", role = "lock", app = true } },
			captain = "", wizard = true, price = 10000, autoPublic = true,
		} } } } })
	local b = w:addClient("Bea Lock", { spot = "Orgrimmar", class = "WARLOCK", level = 60, shards = 10,
		saved = { Wuber = { chars = { ["bea lock"] = {
			crew = { { name = "Anita Lift", role = "lock", app = true } },
			captain = "Anita Lift", wizard = true, price = 10000,
		} } } } })
	w:group({ "Anita Lift", "Bea Lock" })
	w:advance(15)
	local DA, DB = a.W.Drive, b.W.Drive
	DA.opts().autoPublic = true
	DA.SetOpen(true)
	DB.SetOpen(true)
	w:advance(3)

	local firedPrice
	a.W.Listen("DRIVE_REQUEST", function(c) firedPrice = c and c.price end)

	DA.SetBookOwn("bea lock", true) -- (2.9.6: the player's own window)
	-- Relay via normal ASK (Queue.lua:1618-1620)
	DB.Send("ASK", "Dan", "", "Orgrimmar", 5000)
	w:advance(1)
	eq(firedPrice, 5000, "relayed ASK fires DRIVE_REQUEST with relayed 50s fare")
	ok(hasToast(a, "Dan", "Orgrimmar", "50s") ~= nil, "relayed ASK toast shows 50s fare, not 1g")

	-- Relay via pub ASK (Queue.lua:1598-1603) after 60s cooldown
	DA.Remove(DA.Find("Dan"), "done")
	w:advance(65)
	firedPrice = nil
	DB.Send("ASK", "Eve", "pub", "Orgrimmar", 6000)
	w:advance(1)
	eq(firedPrice, 6000, "relayed pub ASK fires DRIVE_REQUEST with relayed 60s fare")
	ok(hasToast(a, "Eve", "Orgrimmar", "60s") ~= nil, "relayed pub ASK toast shows 60s fare, not 1g")

	T.clean(w)
end)
