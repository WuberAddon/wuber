-- Localisation of the driver's and the network's words (Wuber/Drive/*.lua, Wuber/Net/*.lua): with a German
-- language pack the driving commands, the big button's plan, the Ready checklist, the pay answers and the network status read the
-- German, and switching back to English gives the English byte for byte. Loaded by tests/run.lua (tests/locale
-- is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a pack that marks every given English key: "DE:" .. English (a real pack's words are not needed to prove the code
-- asks the pack)
local function pack(keys)
	return function(L) for _, k in ipairs(keys) do L[k] = "DE:" .. k end end
end

local function printed(W) local out = {} W.Print = function(t) out[#out + 1] = tostring(t) end return out end

local DRIVE_KEYS = {
	"Driving commands (everything is also in the Drive tab and Settings):", "The big button is shown.",
	"Closed", "Raid summons stopped", "Click here to start taking riders",
	"Click here to start raid summons", "Click here to take riders again", "Click here to summon again", "You need a Soul Shard",
	"Open · waiting for riders", "Paused", "the group leader invites",
	"the invite goes out as soon as there is room", "click a name in the list to invite", "nobody new is invited until you are back",
}

test("locale drive: the driving commands and the big button's plan read the language pack, English unchanged", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR = W.Drive
	local out = printed(W)
	DR.Command("help")
	DR.Command("show")
	eq(out[1], "Driving commands (everything is also in the Drive tab and Settings):", "English help line")
	ok(table.concat(out, "|"):find("The big button is shown.", 1, true), "English show line: " .. table.concat(out, "|"))
	local en = DR.Plan()
	local enTitle, enSub = en.title, en.sub
	W.Locale.Use("deDE", pack(DRIVE_KEYS))
	out = printed(W)
	DR.Command("help")
	DR.Command("show")
	eq(out[1], "DE:Driving commands (everything is also in the Drive tab and Settings):", "German help line")
	ok(table.concat(out, "|"):find("DE:The big button is shown.", 1, true), "German show line: " .. table.concat(out, "|"))
	local de = DR.Plan()
	eq(de.title, "DE:" .. tostring(enTitle), "the big button's title in the pack's words")
	if enSub and enSub ~= "" then eq(de.sub, "DE:" .. enSub, "the big button's line in the pack's words") end
	W.Locale.Use("enUS")
	out = printed(W)
	DR.Command("help")
	eq(out[1], "Driving commands (everything is also in the Drive tab and Settings):", "back to English")
	eq(DR.Plan().title, enTitle, "the English title again")
	T.clean(w)
end)

-- The Ready checklist (Drive/Ready.lua, DR.Readiness): every sentence and fix label it shows through W.L. Each state
-- below is forced through the DR functions the checklist reads, so a line that is plain English again (not through
-- W.L) shows as English on the German client and fails here.
local READY = {
	{ name = "a Warlock runner whose old addon is on", choose = true, lock = "rr", warlock = true, role = "driver", crew = true, short = true,
		known = true, shards = false, leader = true, chat = "macro", keys = {
			"Your old summoning addon is still on: it drives until you switch it off.", "Hearing Wuber from all of them.", "Invite my crew",
			"Knows the summoning spell.", "The Soul Shard count can't be read.", "Whoever clicks first summons.", "I summon",
			"You lead the group: this window invites riders.", "Whispers go out when you click the big button." } },
	{ name = "a Warlock runner with no crew, another addon driving", lock = "provider", warlock = true, role = "driver",
		known = false, shards = 0, leader = false, chat = "box", keys = {
			"Another addon drives for Wuber now.", "Crew not set up yet: who summons with you?", "Set up my crew",
			"The summoning spell isn't known yet: a Warlock trainer teaches it at level 20.",
			"No Soul Shards: Drain Soul a mob as it dies to make one.", "Another window leads and invites; this one helps.",
			"Whispers go in the chat box: Enter sends each one." } },
	{ name = "a runner who is no Warlock", choose = true, warlock = false, role = "driver", chat = "off", keys = {
			"Choose who summons", "Choose", "Whispers are off: riders are told nothing." } },
	{ name = "a runner who is no Warlock and chooses nobody", warlock = false, role = "driver", chat = "off", keys = { "You need a Warlock", "Add" } },
	{ name = "a helper who leads the group", warlock = false, role = "helper", keys = {
			"Set up driving to run a summoning service with a Warlock friend.", "Make %s the leader: only the leader can invite." } },
}

-- the checklist's texts and fix labels in state s: { [text or label] = true }
local function readiness(a, s)
	local W, DR = a.W, a.W.Drive
	local stubs = {
		Lock = function() return s.lock end,
		IsWarlock = function() return s.warlock end,
		Role = function() return s.role end,
		LeadTarget = function() return nil, "Bob" end,
		Summoners = function() return {} end,
		Mode = function() return "sell" end,
		ChoosesCaster = function() return s.choose == true end,
		Crew = function() return s.crew and { {}, { key = "bea jones", app = true, here = true } } or { {} } end,
		CrewOffline = function() return false end,
		CrewShort = function() return s.short end,
		Ritual = function() return "Ritual of Summoning", s.known, false end,
		Shards = function() return s.shards or nil end,
		Stations = function() return {} end,
		CastOrder = function() return { "a", "b" } end,
		MainCaster = function() return nil end,
		CanInvite = function() return true end,
		IsLeader = function() return s.leader end,
		ChatMode = function() return s.chat end,
	}
	local kept = {}
	for k, f in pairs(stubs) do kept[k] = DR[k] DR[k] = f end
	local ch, opts = DR.char(), DR.opts()
	local inGroup, captain, wizard, need, peer = W.InGroup, ch.captain, ch.wizard, opts.needShards, DR.peers["bea jones"]
	W.InGroup = function() return true end
	ch.captain, ch.wizard, opts.needShards = "", false, true
	DR.peers["bea jones"] = { at = a.env.GetTime() }
	local good, lines = pcall(DR.Readiness)
	for k in pairs(stubs) do DR[k] = kept[k] end
	W.InGroup, ch.captain, ch.wizard, opts.needShards, DR.peers["bea jones"] = inGroup, captain, wizard, need, peer
	if not good then error(lines, 0) end
	local seen = {}
	for _, l in ipairs(lines) do
		seen[tostring(l.text)] = true
		if l.fix then seen[tostring(l.fix[1])] = true end
	end
	return seen
end

local function shown(seen)
	local out = {}
	for k in pairs(seen) do out[#out + 1] = k end
	table.sort(out)
	return table.concat(out, " | ")
end

test("locale drive: the Ready checklist's sentences and fix labels read the language pack, English unchanged", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local all = {}
	for _, s in ipairs(READY) do
		local en = readiness(a, s)
		for _, k in ipairs(s.keys) do
			ok(en[(k:gsub("%%s", "Bob"))], s.name .. ": English '" .. k .. "' (" .. shown(en) .. ")")
			all[#all + 1] = k
		end
	end
	eq(#all, 23, "every text the checklist shows through W.L")
	W.Locale.Use("deDE", pack(all))
	for _, s in ipairs(READY) do
		local de = readiness(a, s)
		for _, k in ipairs(s.keys) do
			local said = k:gsub("%%s", "Bob")
			ok(de["DE:" .. said], s.name .. ": German '" .. k .. "' through W.L (" .. shown(de) .. ")")
			ok(not de[said], s.name .. ": '" .. k .. "' is not left in English")
		end
	end
	W.Locale.Use("enUS")
	local back = readiness(a, READY[1])
	ok(back["Knows the summoning spell."] and back["I summon"], "back to English (" .. shown(back) .. ")")
	T.clean(w)
end)

test("locale drive: the line that says another addon took over the driving reads the language pack", function()
	local KEY = "Another addon now drives for Wuber: your driving is closed."
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	local DR = W.Drive
	local said = {}
	local alert, role, send = DR.Alert, DR.Role, DR.SendConfig
	DR.Alert = function(text) said[#said + 1] = tostring(text) end
	DR.Role = function() return "driver" end
	DR.SendConfig = function() end
	local function handOff()
		said = {}
		DR.char().drive, DR.on, DR.providerTold = true, true, nil
		W.Fire("PROVIDER", { name = "Other Driver" })
		return table.concat(said, "|")
	end
	local en = handOff()
	ok(en:find(KEY, 1, true) and not en:find("DE:", 1, true), "English: " .. en)
	W.Locale.Use("deDE", pack({ KEY }))
	local de = handOff()
	ok(de:find("DE:" .. KEY, 1, true), "German, through W.L: " .. de)
	W.Locale.Use("enUS")
	DR.Alert, DR.Role, DR.SendConfig = alert, role, send
	T.clean(w)
end)

local NET_KEYS = {
	"There's no ride to pay for.", "Network: not joined. Requests still work by whisper.",
}

test("locale net: the pay answers and the network status read the language pack, English unchanged", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	local W = c.W
	local okP, whyEn = W.PayFare()
	eq(okP, false, "no ride: nothing to pay")
	eq(whyEn, "There's no ride to pay for.", "English answer")
	local netEn = W.NetStatus()
	W.Locale.Use("deDE", pack(NET_KEYS))
	local _, whyDe = W.PayFare()
	eq(whyDe, "DE:There's no ride to pay for.", "German answer")
	eq(netEn, "Network: not joined. Requests still work by whisper.", "English network status")
	eq(W.NetStatus(), "DE:" .. netEn, "the network status in the pack's words")
	W.Locale.Use("enUS")
	local _, whyBack = W.PayFare()
	eq(whyBack, "There's no ride to pay for.", "back to English")
	T.clean(w)
end)
