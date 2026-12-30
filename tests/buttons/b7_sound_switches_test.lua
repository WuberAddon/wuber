-- Tests: 2.6.3 step 17g sound switches ("Zensunim ping" and "Play Wuber sounds on the Master channel").
-- Clicks each real switch via Client:clickOn(ctl) and verifies defaults, effects, reload persistence,
-- external refresh (UI.UpdateSettings), row order, and hover tooltips.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function openSound(ctx, adv)
	local W = ctx.W
	if adv ~= nil then W.SetAdvanced(adv and true or false) end
	if not W.UI.state or not W.UI.state.win or not W.UI.state.win:IsShown() then
		W.UI.Toggle(true)
		ctx.w:advance(1)
	end
	W.UI.OpenSettings("sound")
	ctx.w:advance(1)
	return W.UI.settings
end

test("sound switches: fresh Sound page shows Master channel off and Zensunim ping on, in order, with hovers", function()
	local ctx = Lib.newWorld()
	local w, c = ctx.w, ctx.c
	local st = openSound(ctx, false)

	local sCtl = st.controls.sound
	local mCtl = st.controls.soundMaster
	local dCtl = st.controls.driverSounds
	local lCtl = st.controls.leadSound
	local fCtl = st.controls.fx

	ok(sCtl ~= nil, "Sounds switch exists")
	ok(mCtl ~= nil, "Master channel switch exists")
	ok(dCtl ~= nil, "Driver sounds control exists")
	ok(lCtl ~= nil, "Zensunim ping switch exists")
	ok(fCtl ~= nil, "Effects control exists")

	eq(mCtl.on, false, "Play Wuber sounds on the Master channel starts OFF")
	eq(lCtl.on, true, "Zensunim ping starts ON")

	eq(mCtl.row.title:GetText(), "Play Wuber sounds on the Master channel", "Master switch title matches approved words")
	eq(mCtl.row.sub:GetText(), "Heard with the game's Sound Effects off.", "Master switch subline matches approved words")
	eq(lCtl.row.title:GetText(), "Zensunim ping", "Zensunim ping title matches approved words")
	eq(lCtl.row.sub:GetText(), "A sound for each new chat request.", "Zensunim ping subline matches approved words")

	-- Row order on Sound page: sound -> clickSound -> soundMaster -> driverSounds -> leadSound -> fx
	local sTop = sCtl.row:GetTop()
	local mTop = mCtl.row:GetTop()
	local dTop = dCtl:GetParent():GetTop()
	local lTop = lCtl.row:GetTop()
	local fTop = fCtl:GetParent():GetTop()
	local cTop = st.controls.clickSound.row:GetTop()
	ok(sTop > cTop and cTop > mTop and mTop > dTop, "Button sounds sits directly under Sounds, then the Master channel, then Driver sounds")
	ok(dTop > lTop and lTop > fTop, "Zensunim ping row sits directly under Driver sounds and above Effects")

	-- Hovers (both row and switch carry the tooltip)
	local function tipStr(v) return type(v) == "function" and v() or v end
	ok(type(mCtl.row.wuberTip) == "table", "Master row has hover tooltip")
	eq(tipStr(mCtl.row.wuberTip.title), "Play Wuber sounds on the Master channel", "Master hover has title")
	eq(tipStr(mCtl.row.wuberTip.text), "Wuber's sounds then follow the game's Master volume.", "Master hover has approved body")
	ok(type(mCtl.wuberTip) == "table" and tipStr(mCtl.wuberTip.text) == "Wuber's sounds then follow the game's Master volume.", "Master switch carries hover too")

	ok(type(lCtl.row.wuberTip) == "table", "Zensunim ping row has hover tooltip")
	eq(tipStr(lCtl.row.wuberTip.title), "Zensunim ping", "Zensunim ping hover has title")
	eq(tipStr(lCtl.row.wuberTip.text), "Plays again when that player asks again. Needs Driver sounds on All.", "Zensunim ping hover has approved body")
	ok(type(lCtl.wuberTip) == "table" and tipStr(lCtl.wuberTip.text) == "Plays again when that player asks again. Needs Driver sounds on All.", "Zensunim ping switch carries hover too")

	eq(#w.errors, 0, "no Lua errors")
end)

test("sound switches: clicking Master channel switch toggles W.db.soundMaster and PlaySound channel", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSound(ctx, false)
	local ctl = st.controls.soundMaster
	ok(ctl ~= nil, "soundMaster control exists")
	eq(ctl.on, false, "soundMaster starts off")

	local n0 = #c.sounds
	W.Sound("click")
	eq(#c.sounds, n0 + 1, "initial click sound played")
	eq(c.soundChannels and c.soundChannels[n0 + 1], "SFX", "soundMaster off: the sound effects channel")

	-- Click ON
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, true, "soundMaster toggled on")
	eq(W.db.soundMaster, true, "W.db.soundMaster saved as true")

	local n1 = #c.sounds
	W.Sound("click")
	eq(#c.sounds, n1 + 1, "click sound played with Master on")
	eq(c.soundChannels and c.soundChannels[n1 + 1], "Master", "soundMaster on: Master channel passed")

	-- Click OFF
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "soundMaster toggled off")
	eq(W.db.soundMaster, false, "W.db.soundMaster saved as false")

	local n2 = #c.sounds
	W.Sound("click")
	eq(#c.sounds, n2 + 1, "click sound played with Master off again")
	eq(c.soundChannels and c.soundChannels[n2 + 1], "SFX", "soundMaster off again: the sound effects channel")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound switches: clicking Zensunim ping switch toggles W.db.leadSound, fires SETTINGS, and gates public lead sound", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local fired = {}
	W.Listen("SETTINGS", function(k) fired[#fired + 1] = k end)

	local function leadSoundCount()
		local n = 0
		local leadId = W.SOUND and W.SOUND.lead
		for _, id in ipairs(c.sounds or {}) do
			if id == leadId then n = n + 1 end
		end
		return n
	end

	-- Open as a driver watching public chat (without auto-inviting public askers)
	W.Drive.opts().watchPublic = true
	W.Drive.opts().autoPublic = false
	ok(W.Drive.SetOpen(true), "driver open")
	w:advance(3)
	local faction = (c.player and c.player.faction) or "Horde"
	local dest = W.Drive.Dest() or "Orgrimmar"

	local st = openSound(ctx, false)
	local ctl = st.controls.leadSound
	ok(ctl ~= nil, "leadSound control exists")
	eq(ctl.on, true, "leadSound starts on")
	eq(W.db.leadSound, true, "W.db.leadSound starts true")

	-- Click OFF: new public lead makes no lead sound
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(0.4)
	eq(ctl.on, false, "leadSound toggled off")
	eq(W.db.leadSound, false, "W.db.leadSound saved as false")
	eq(fired[#fired], "leadSound", "SETTINGS fired with leadSound on off")

	local beforeOff = leadSoundCount()
	w:addBot("Cal Seeker", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom("Cal Seeker", "wtb summon to " .. dest, "CHANNEL", "Trade", faction)
	w:advance(1)
	ok(W.Drive.customers["cal seeker"] ~= nil, "Cal Seeker landed as a lead")
	eq(leadSoundCount(), beforeOff, "Zensunim ping off: new public lead makes no lead sound")

	-- Click ON: new public lead makes one lead sound
	c:scrollIntoView(ctl)
	c:clickOn(ctl)
	w:advance(5)
	eq(ctl.on, true, "leadSound toggled on")
	eq(W.db.leadSound, true, "W.db.leadSound saved as true")
	eq(fired[#fired], "leadSound", "SETTINGS fired with leadSound on on")

	local beforeOn = leadSoundCount()
	w:addBot("Bea Seeker", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom("Bea Seeker", "wtb summon to " .. dest, "CHANNEL", "Trade", faction)
	w:advance(1)
	ok(W.Drive.customers["bea seeker"] ~= nil, "Bea Seeker landed as a lead")
	eq(leadSoundCount(), beforeOn + 1, "Zensunim ping on: new public lead makes one lead sound")
	eq(#w.errors, 0, "no Lua errors")
end)

test("sound switches: both switches persist over reload and follow external changes on UI.UpdateSettings", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	local st = openSound(ctx, false)

	local mCtl = st.controls.soundMaster
	local lCtl = st.controls.leadSound
	ok(mCtl ~= nil and lCtl ~= nil, "both controls exist")

	-- Flip both from defaults: soundMaster -> true, leadSound -> false
	c:scrollIntoView(mCtl)
	c:clickOn(mCtl)
	w:advance(0.3)
	c:scrollIntoView(lCtl)
	c:clickOn(lCtl)
	w:advance(0.3)
	eq(W.db.soundMaster, true, "soundMaster true before reload")
	eq(W.db.leadSound, false, "leadSound false before reload")

	-- Reload
	c = w:reload(c)
	ctx.c, ctx.W = c, c.W
	W = c.W
	st = openSound(ctx, false)
	mCtl = st.controls.soundMaster
	lCtl = st.controls.leadSound
	eq(W.db.soundMaster, true, "soundMaster kept true after reload")
	eq(W.db.leadSound, false, "leadSound kept false after reload")
	eq(mCtl.on, true, "soundMaster switch shows ON after reload")
	eq(lCtl.on, false, "leadSound switch shows OFF after reload")

	-- External change + UI.UpdateSettings()
	W.db.soundMaster = false
	W.db.leadSound = true
	W.UI.UpdateSettings()
	eq(mCtl.on, false, "soundMaster switch follows external false after UpdateSettings")
	eq(lCtl.on, true, "leadSound switch follows external true after UpdateSettings")

	-- External change the other way too
	W.db.soundMaster = true
	W.db.leadSound = false
	W.UI.UpdateSettings()
	eq(mCtl.on, true, "soundMaster switch follows external true after UpdateSettings")
	eq(lCtl.on, false, "leadSound switch follows external false after UpdateSettings")
	eq(#w.errors, 0, "no Lua errors")
end)
