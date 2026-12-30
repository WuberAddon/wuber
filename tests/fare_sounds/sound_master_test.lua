-- 2.6.3 step 17b: lead sound, Master channel option, lead fallback to ping, and Lab Lead sound button
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")

local function newClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", opts or { spot = "Orgrimmar", class = "WARLOCK", level = 60 })
	w:advance(1)
	return w, c
end

test("sound master: fresh saved data defaults soundMaster=false and leadSound=true", function()
	local w, c = newClient()
	local W = c.W
	eq(W.DEFAULTS.soundMaster, false, "W.DEFAULTS.soundMaster is false")
	eq(W.DEFAULTS.leadSound, true, "W.DEFAULTS.leadSound is true")
	eq(W.db.soundMaster, false, "fresh W.db.soundMaster is false")
	eq(W.db.leadSound, true, "fresh W.db.leadSound is true")
	ok(W.SOUND.lead:find("chat_lead.ogg", 1, true), "the ping is Wuber's own sound (3.0.0)")
	eq(W.SOUND_ELSE.lead[1], 278769, "and the game's 278769 where the file will not play")
	T.clean(w)
end)

test("sound master: soundMaster true sends Master channel for names and bare ids; false or missing sends no channel", function()
	local w, c = newClient()
	local W = c.W

	-- Guard: soundMaster false -> no channel argument
	W.db.sound = true
	W.db.soundMaster = false
	for _, which in ipairs({ "alert", "click", "fare3", 888 }) do
		local n0 = #c.sounds
		W.Sound(which)
		eq(#c.sounds, n0 + 1, "soundMaster=false plays " .. tostring(which))
		eq(c.sounds[n0 + 1], W.SOUND[which] or which, "recorded id matches " .. tostring(which))
		eq(c.soundChannels[n0 + 1], type(W.SOUND[which]) == "string" and "SFX" or nil, "soundMaster=false: the effects' channel for " .. tostring(which))
	end

	-- Guard: soundMaster missing (nil) -> no channel argument
	W.db.soundMaster = nil
	for _, which in ipairs({ "alert", "click", "fare3", 888 }) do
		local n0 = #c.sounds
		W.Sound(which)
		eq(#c.sounds, n0 + 1, "soundMaster=nil plays " .. tostring(which))
		eq(c.soundChannels[n0 + 1], type(W.SOUND[which]) == "string" and "SFX" or nil, "soundMaster=nil: the effects' channel for " .. tostring(which))
	end

	-- soundMaster true -> every call passes "Master"
	W.db.soundMaster = true
	for _, which in ipairs({ "alert", "click", "fare3", 888 }) do
		local n0 = #c.sounds
		W.Sound(which)
		eq(#c.sounds, n0 + 1, "soundMaster=true plays " .. tostring(which))
		eq(c.sounds[n0 + 1], W.SOUND[which] or which, "recorded id matches " .. tostring(which))
		eq(c.soundChannels and c.soundChannels[n0 + 1], "Master", "soundMaster=true passes Master for " .. tostring(which))
	end

	T.clean(w)
end)

test("sound master: Sounds switch off plays nothing even with soundMaster on", function()
	local w, c = newClient()
	local W = c.W
	W.db.sound = false
	W.db.soundMaster = true
	local n0 = #c.sounds
	W.Sound("alert")
	W.Sound("lead")
	W.Sound(888)
	eq(#c.sounds, n0, "W.db.sound=false plays nothing when soundMaster=true")
	T.clean(w)
end)

test("sound master: lead plays 278769 when playable and falls back to ping when refused or erroring (both soundMaster states)", function()
	local w, c = newClient()
	local W = c.W
	W.db.sound = true
	local playFile = c.env.PlaySoundFile

	for _, master in ipairs({ false, true }) do
		local wantChan = master and "Master" or nil
		local tag = master and "master=true" or "master=false"
		W.db.soundMaster = master

		-- Wuber's own file plays: nothing else
		c.noSound = {}
		local own = #c.sounds
		W.Sound("lead")
		eq(#c.sounds, own + 1, tag .. " the file plays once")
		eq(c.sounds[own + 1], W.SOUND.lead, tag .. " it is the file")
		eq(c.soundChannels[own + 1], master and "Master" or "SFX", tag .. " its channel")

		-- (from here on the game refuses the file)
		c.env.PlaySoundFile = function() return false end
		local n0 = #c.sounds
		W.Sound("lead")
		eq(#c.sounds, n0 + 1, tag .. " playable lead plays once")
		eq(c.sounds[n0 + 1], 278769, tag .. " playable lead plays 278769")
		eq(c.soundChannels and c.soundChannels[n0 + 1], wantChan, tag .. " playable lead channel")

		-- Marked "will not play": 278769 then W.SOUND.ping on same channel
		c.noSound[278769] = true
		local n1 = #c.sounds
		W.Sound("lead")
		eq(#c.sounds, n1 + 2, tag .. " refused lead falls back to ping")
		eq(c.sounds[n1 + 1], 278769, tag .. " first attempt is 278769")
		eq(c.soundChannels and c.soundChannels[n1 + 1], wantChan, tag .. " first attempt channel")
		eq(c.sounds[n1 + 2], W.SOUND.ping, tag .. " fallback is W.SOUND.ping")
		eq(c.soundChannels and c.soundChannels[n1 + 2], wantChan, tag .. " fallback channel matches")

		-- Non-lead sound refused: no fallback to ping
		c.noSound[W.SOUND.alert] = true
		local n2 = #c.sounds
		W.Sound("alert")
		eq(#c.sounds, n2 + 1, tag .. " refused non-lead does not fall back")
		eq(c.sounds[n2 + 1], W.SOUND.alert, tag .. " refused non-lead records only alert")

		-- PlaySound errors on lead: falls back to ping on same channel
		c.noSound = {}
		local origPlay = c.env.PlaySound
		c.env.PlaySound = function(id, ch)
			if id == 278769 then error("boom") end
			return origPlay(id, ch)
		end
		local n3 = #c.sounds
		W.Sound("lead")
		c.env.PlaySound = origPlay
		eq(#c.sounds, n3 + 1, tag .. " erroring lead falls back to ping")
		eq(c.sounds[n3 + 1], W.SOUND.ping, tag .. " erroring lead fallback is ping")
		eq(c.soundChannels and c.soundChannels[n3 + 1], wantChan, tag .. " erroring lead fallback channel")
		c.env.PlaySoundFile = playFile
	end

	T.clean(w)
end)

test("sound master: Lab Lead sound button calls PlaySound(278769, Master) and saves LEADSOUND fact", function()
	local prevLab = H.ADDONS.WuberLab
	H.ADDONS.WuberLab = LAB_DIR
	local w, c = newClient({ spot = "Orgrimmar", class = "WARLOCK", level = 60, addons = { "Wuber", "WuberLab" } })
	local G = c.ns.WuberLab.GameFacts

	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Lead sound"], "Lead sound button in Game facts panel")
	ok(names["Lead sound"] < names["Show the answers"], "Lead sound before Show the answers")

	local idKind
	for _, row in ipairs(G.IDS) do
		if row[1] == "LEADSOUND" then idKind = row[3] end
	end
	eq(idKind, "moment", "LEADSOUND registered in G.IDS")

	-- Playable case
	local n0 = #c.sounds
	G.LeadSoundPress()
	eq(#c.sounds, n0 + 1, "LeadSoundPress calls PlaySound once")
	eq(c.sounds[n0 + 1], 278769, "LeadSoundPress plays 278769")
	eq(c.soundChannels and c.soundChannels[n0 + 1], "Master", "LeadSoundPress uses Master channel")
	local list = c.env.WuberLabDB.facts.LEADSOUND
	ok(list and #list == 1, "LEADSOUND fact saved")
	eq(list[1].line, "id=278769 will=yes handle=1", "LEADSOUND line for playable sound")

	-- Refused case
	c.noSound[278769] = true
	G.LeadSoundPress()
	eq(list[2].line, "id=278769 will=no handle=none", "LEADSOUND line for refused sound")

	-- Error case
	c.noSound = {}
	local origPlay = c.env.PlaySound
	c.env.PlaySound = function() error("sound fail") end
	G.LeadSoundPress()
	c.env.PlaySound = origPlay
	eq(list[3].line, "id=278769 will=error handle=none", "LEADSOUND line for erroring sound")

	T.clean(w)
	H.ADDONS.WuberLab = prevLab
end)
