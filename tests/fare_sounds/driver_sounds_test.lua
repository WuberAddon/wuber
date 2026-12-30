-- 2.6.2 step 09a: driver fare sounds, rising run ladder, fare toast, and "Driver sounds" setting
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function addDriver(w, name)
	return w:addClient(name or "Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60 })
end

local function toastTexts(c)
	return c:visibleTexts()
end

local function findText(frame, pattern)
	if not frame then return nil end
	local seen = {}
	local function walk(f)
		if not f or seen[f] then return nil end
		seen[f] = true
		if f.GetText and (not f.IsShown or f:IsShown()) then
			local s = f:GetText()
			if type(s) == "string" and s:find(pattern, 1, true) then return s end
		end
		for _, ch in ipairs(f._children or {}) do
			local hit = walk(ch)
			if hit then return hit end
		end
		for _, r in ipairs(f._regions or {}) do
			if r.GetText and (not r.IsShown or r:IsShown()) then
				local s = r:GetText()
				if type(s) == "string" and s:find(pattern, 1, true) then return s end
			end
		end
		return nil
	end
	return walk(frame)
end

test("driver sounds: traded fare plays coin and rising note; tip plays brighter; 5s guard and sound toggles hold", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)

	eq(W.db.driverSounds, "all", "default driverSounds is all")
	ok(W.SOUND.coin:find("paid.ogg", 1, true), "a fare has Wuber's own sound (3.0.0)")
	eq(W.SOUND.tip, W.SOUND.coin, "with a tip it is the same one")
	ok(W.SOUND_ELSE.tip[1] ~= W.SOUND_ELSE.coin[1], "of the game's own sounds the tip has the brighter one")
	ok(type(W.SOUND.fare1) == "number" and type(W.SOUND.fare8) == "number", "fare ladder sounds defined")

	local n0 = #c.sounds
	W.Fire("DRIVE_PAID", "Dan Miller", 8000, 0, nil, true, "t", 8000)
	w:advance(0.1)
	ok(#c.sounds >= n0 + 2, "traded fare plays coin and step 1")
	eq(c.sounds[n0 + 1], W.SOUND.coin, "first sound is coin")
	eq(c.sounds[n0 + 2], W.SOUND.fare1, "second sound is fare1")

	-- 5s guard: same rider within 5s plays no sound
	local n1 = #c.sounds
	W.Fire("DRIVE_PAID", "Dan Miller", 8000, 0, nil, true, "t", 8000)
	eq(#c.sounds, n1, "5s guard blocks repeat sound")

	-- tip plays brighter sound
	w:advance(6)
	local n2 = #c.sounds
	W.Fire("DRIVE_PAID", "Eve Stone", 8000, 2000, nil, true, "t", 8000)
	ok(#c.sounds >= n2 + 2, "a fare with a tip plays its sound and the next step")
	eq(c.sounds[n2 + 1], W.SOUND.tip, "the sound of a tip")

	-- master Sounds off: no sound
	w:advance(6)
	W.db.sound = false
	local n3 = #c.sounds
	W.Fire("DRIVE_PAID", "Dan Miller", 8000, 0, nil, true, "t", 8000)
	eq(#c.sounds, n3, "master Sounds off: no sound")
	W.db.sound = true

	-- Driver sounds Off: no sound, toast still shows
	w:advance(6)
	W.db.driverSounds = "off"
	local n4 = #c.sounds
	W.Fire("DRIVE_PAID", "Bob Rider", 8000, 0, nil, true, "t", 8000)
	w:advance(0.1)
	eq(#c.sounds, n4, "driverSounds off: no sound")
	local foundToast = false
	for _, txt in ipairs(toastTexts(c)) do
		if txt:find("Bob", 1, true) and txt:find("Tonight:", 1, true) then foundToast = true break end
	end
	ok(foundToast, "driverSounds off: fare toast still shows")

	-- Driver sounds Fares only: plays sound
	w:advance(6)
	W.db.driverSounds = "fares"
	local n5 = #c.sounds
	W.Fire("DRIVE_PAID", "Cal Rider", 8000, 0, nil, true, "t", 8000)
	ok(#c.sounds >= n5 + 2, "driverSounds fares: plays coin and rising note")

	T.clean(w)
end)

test("driver sounds: three fares 4 min apart rise and show Run of 3; 11 min gap resets run", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(5)

	-- Show floating driver button so mini console is active
	local DR, D = W.Drive, W.Driver
	DR.Button = DR.Button or {}
	DR.Button.Floating = function() return true end
	DR.Button.Solo = function() return false end
	DR.Button.docked = false
	D.SetOnline(true)
	w:advance(1)
	DR.button = DR.button or c.env.WuberDriveButton
	ok(DR.button, "WuberDriveButton exists")
	if DR.button.Show then DR.button:Show() end
	if not DR.button:GetLeft() then
		DR.button:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	end
	D.UpdateMini()
	ok(c.env.WuberDriveMini and c.env.WuberDriveMini:IsShown(), "mini console is shown")

	local n0 = #c.sounds
	W.Fire("DRIVE_PAID", "Dan", 5000, 0, nil, true, "t", 5000)
	eq(c.sounds[n0 + 2], W.SOUND.fare1, "1st fare plays fare1")
	D.UpdateMini()
	eq(c.env.WuberDriveMini.run:IsShown(), false, "no Run of N on 1st fare")

	w:advance(240) -- 4 minutes
	local n1 = #c.sounds
	W.Fire("DRIVE_PAID", "Eve", 5000, 0, nil, true, "t", 5000)
	eq(c.sounds[n1 + 2], W.SOUND.fare2, "2nd fare 4 min later plays fare2")
	D.UpdateMini()
	ok(c.env.WuberDriveMini.run:IsShown(), "mini console shows run line on 2nd fare")
	eq(c.env.WuberDriveMini.run:GetText(), "Run of 2", "mini console shows Run of 2")

	w:advance(240) -- 4 minutes
	local n2 = #c.sounds
	W.Fire("DRIVE_PAID", "Bob", 5000, 0, nil, true, "t", 5000)
	eq(c.sounds[n2 + 2], W.SOUND.fare3, "3rd fare 4 min later plays fare3")
	D.UpdateMini()
	ok(c.env.WuberDriveMini.run:IsShown(), "mini console shows run line on 3rd fare")
	eq(c.env.WuberDriveMini.run:GetText(), "Run of 3", "mini console shows Run of 3")

	w:advance(660) -- 11 minutes
	local n3 = #c.sounds
	W.Fire("DRIVE_PAID", "Cal", 5000, 0, nil, true, "t", 5000)
	eq(c.sounds[n3 + 2], W.SOUND.fare1, "4th fare 11 min later resets to fare1")
	D.UpdateMini()
	eq(c.env.WuberDriveMini.run:IsShown(), false, "Run of N clears after 11 min gap")

	T.clean(w)
end)

test("driver sounds: fare toast shows tonight totals and omits 'an hour' under 20 min shift", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)

	W.Driver.SetOnline(true)
	w:advance(300) -- 5 minutes (< 20 minutes)
	W.Fire("DRIVE_PAID", "Dan", 8000, 0, nil, true, "t", 8000)
	w:advance(0.1)

	local shortToast
	for _, txt in ipairs(toastTexts(c)) do
		if txt:find("Dan", 1, true) and txt:find("Tonight:", 1, true) then shortToast = txt break end
	end
	ok(shortToast, "fare toast shown under 20 min")
	eq(shortToast:find("an hour", 1, true), nil, "no 'an hour' under 20 min shift")

	w:advance(1000) -- now 1300s (> 20 minutes)
	W.Fire("DRIVE_PAID", "Eve", 10000, 0, nil, true, "t", 10000)
	w:advance(0.1)

	local longToast
	for _, txt in ipairs(toastTexts(c)) do
		if txt:find("Eve", 1, true) and txt:find("Tonight:", 1, true) then longToast = txt break end
	end
	ok(longToast, "fare toast shown after 20 min")
	ok(longToast:find("an hour", 1, true), "includes 'an hour' after 20 min shift")

	T.clean(w)
end)

test("driver sounds: Settings has Driver sounds segmented control under Sounds", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)

	W.UI.Toggle(true)
	w:advance(1)
	W.UI.OpenSettings("sound")
	w:advance(1)

	local st = W.UI.settings
	local ctl = st.controls and st.controls.driverSounds
	ok(ctl, "driverSounds control exists on sound settings page")
	eq(W.db.driverSounds, "all", "starts on all")
	ok(ctl.buttons and #ctl.buttons == 3, "has 3 choices: All, Fares only, Off")

	c:scrollIntoView(ctl.buttons[2])
	c:clickOn(ctl.buttons[2])
	w:advance(0.2)
	eq(W.db.driverSounds, "fares", "clicking 2nd segment sets fares")

	c:clickOn(ctl.buttons[3])
	w:advance(0.2)
	eq(W.db.driverSounds, "off", "clicking 3rd segment sets off")

	T.clean(w)
end)

test("driver sounds: fares mode suppresses request and driver alerts while keeping fare chimes", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)
	W.db.sound = true

	-- Under "all": Mini alert, CrewOffer, BellAlert, and State SetOnline all play sounds
	W.db.driverSounds = "all"
	local n0 = #c.sounds
	W.Fire("DRIVE_ALERT", "Rider waiting", "info")
	ok(#c.sounds > n0, "all: DRIVE_ALERT plays alert sound")

	local n1 = #c.sounds
	W.UI.CrewOffer("Cap", "Summons")
	ok(#c.sounds > n1, "all: CrewOffer plays found sound")

	local n2 = #c.sounds
	W.Drive.BellAlert("Need summon")
	ok(#c.sounds > n2, "all: BellAlert plays alert sound")

	local n3 = #c.sounds
	W.Driver.SetOnline(true)
	ok(#c.sounds > n3, "all: SetOnline plays open sound")
	W.Driver.SetOnline(false)

	-- Under "fares": none of those alert/online sounds play, while fare chimes still play
	W.db.driverSounds = "fares"
	w:advance(6)
	local n4 = #c.sounds
	W.Fire("DRIVE_ALERT", "Rider waiting 2", "info")
	eq(#c.sounds, n4, "fares: DRIVE_ALERT is silent")

	W.UI.CrewOffer("Cap2", "Summons")
	eq(#c.sounds, n4, "fares: CrewOffer is silent")

	W.Drive.BellAlert("Need summon 2")
	eq(#c.sounds, n4, "fares: BellAlert is silent")

	W.Driver.SetOnline(true)
	eq(#c.sounds, n4, "fares: SetOnline is silent")
	W.Driver.SetOnline(false)
	eq(#c.sounds, n4, "fares: SetOnline(false) is silent")

	W.Fire("DRIVE_PAID", "Dan", 8000, 0, nil, true, "t", 8000)
	ok(#c.sounds >= n4 + 2, "fares: fare chimes still play")

	T.clean(w)
end)

test("driver sounds: off mode suppresses both driver sounds and FX.Fullscreen flashes while showing toasts", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)
	W.db.sound = true
	W.db.driverSounds = "off"

	local flashes = 0
	local origFS = W.FX.Fullscreen
	W.FX.Fullscreen = function(...)
		flashes = flashes + 1
		return origFS(...)
	end

	local n0 = #c.sounds
	W.Fire("DRIVE_PAID", "Dan", 8000, 2000, nil, true, "t", 8000)
	w:advance(0.1)

	eq(#c.sounds, n0, "off: no sound plays on fare")
	eq(flashes, 0, "off: FX.Fullscreen flash is suppressed")

	local foundToast = false
	for _, txt in ipairs(toastTexts(c)) do
		if txt:find("+80s from Dan", 1, true) then foundToast = true break end -- (3.0.0: this tip lifts the driver a tier, so GLOW UP's toast tells it)
	end
	ok(foundToast, "off: a toast still tells the fare")

	T.clean(w)
end)

test("driver sounds: second shift on same day uses shift takings for hourly rate in fareToast", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)

	-- First shift: 9g earned
	W.Driver.SetOnline(true)
	w:advance(60)
	W.Fire("DRIVE_PAID", "FirstRider", 90000, 0, nil, true, "t", 90000)
	w:advance(1)
	W.Driver.SetOnline(false)
	w:advance(60)

	-- Second shift on same day: 1800s (0.5h) open, 1g (10000c) earned -> 2g an hour (NOT 20g an hour)
	W.Driver.SetOnline(true)
	w:advance(1800)
	W.Fire("DRIVE_PAID", "SecondRider", 10000, 0, nil, true, "t", 10000)
	w:advance(0.1)

	local secondToast
	for _, txt in ipairs(toastTexts(c)) do
		if txt:find("SecondRider", 1, true) and txt:find("Tonight:", 1, true) then secondToast = txt break end
	end
	ok(secondToast, "second shift fare toast shown")
	ok(secondToast:find("2g an hour", 1, true), "hourly rate uses shift takings (2g an hour), got: " .. tostring(secondToast))

	T.clean(w)
end)

test("driver sounds: UI.UpdateSettings syncs c.driverSounds", function()
	local w = T.newWorld()
	local c = addDriver(w)
	local W = c.W
	w:advance(1)

	W.UI.Toggle(true)
	w:advance(1)
	W.UI.OpenSettings("sound")
	w:advance(1)

	local ctl = W.UI.settings.controls.driverSounds
	eq(ctl.value, "all", "initial value is all")

	W.db.driverSounds = "fares"
	W.UI.UpdateSettings()
	eq(ctl.value, "fares", "UpdateSettings syncs to fares")

	W.db.driverSounds = "off"
	W.UI.UpdateSettings()
	eq(ctl.value, "off", "UpdateSettings syncs to off")

	T.clean(w)
end)
