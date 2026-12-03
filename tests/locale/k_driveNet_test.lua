-- Localisation of the sentences the driver and the network show (Wuber/Drive/*.lua, Wuber/Net/*.lua): with a German
-- language pack each whole sentence is one key with its values filled in, and an English client reads the old
-- English byte for byte. Loaded by tests/run.lua (tests/locale is found by folder) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a pack that marks every given key: "DE:" .. key (the places of the key stay, so the values show filled in)
local function pack(keys)
	return function(L) for _, k in ipairs(keys) do L[k] = "DE:" .. k end end
end

local function printed(W) local out = {} W.Print = function(t) out[#out + 1] = tostring(t) end return out end

local KEYS = {
	"Type %s, then click Trade.", "%s in silver", "Send %s to %s by mail, subject %s.", "is not a Warlock", "nothing typed",
	"Network: channel not joined, %d drivers by whisper.", "Network: channel not joined, %d driver by whisper.",
	"%2$s rated the ride %1$d star.", "%2$s rated the ride %1$d stars.",
	"%d Soul Shard left.", "%d Soul Shards left.", "Drain Soul a mob as it dies to make more.",
	"Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on?",
}

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	return w, a
end

-- the sentences, in the client's language now: a list of { label, text }
local calls = 0
local function sentences(a)
	calls = calls + 1
	local W = a.W
	local DR = W.Drive
	local out = {}
	local function add(label, text) out[#out + 1] = { label, text } end
	add("fare steps", W.FareSteps(5000))
	add("mail line", DR.MailLine(5000, "Mia Runner"))
	add("public warning", DR.PublicWarning())
	add("wouldDo", DR.WouldDo("", "public").reason)
	local keep = DR.IsWarlock
	DR.IsWarlock = function() return false end
	local _, why = DR.CanCast(W.myKey)
	DR.IsWarlock = keep
	add("cancast", why)
	-- the network line, with no channel: 3 and 1 drivers heard by whisper
	local idx, by = W.ChannelIndex, W.net.byWhisper
	W.ChannelIndex = function() return nil end
	W.net.byWhisper = 3
	add("netstatus 3", W.NetStatus())
	W.net.byWhisper = 1
	add("netstatus 1", W.NetStatus())
	W.ChannelIndex, W.net.byWhisper = idx, by
	-- a rider's rating through the engine
	local pr = W.Print
	local lines = printed(W)
	DR.ENGINE.onRating("rk1-" .. calls, "Bea Jones", 3)
	DR.ENGINE.onRating("rk2-" .. calls, "Bea Jones", 1)
	W.Print = pr
	add("rating 3", lines[1])
	add("rating 1", lines[2])
	-- the low-shards alert
	local stubs = { IsWarlock = function() return true end, IsOpen = function() return true end, MainCaster = function() return nil end }
	local kept = {}
	for k, f in pairs(stubs) do kept[k] = DR[k] DR[k] = f end
	local shards, alert, inGroup = DR.Shards, DR.Alert, W.InGroup
	local got = {}
	DR.Alert = function(text) got[#got + 1] = text end
	W.InGroup = function() return false end
	DR.Shards = function() return 9 end
	DR.ShardsChanged()
	DR.Shards = function() return 1 end
	DR.ShardsChanged()
	DR.Shards = function() return 9 end
	DR.ShardsChanged()
	DR.Shards = function() return 2 end
	DR.ShardsChanged()
	DR.Shards, DR.Alert, W.InGroup = shards, alert, inGroup
	for k, f in pairs(kept) do DR[k] = f end
	add("shards 1", got[1])
	add("shards 2", got[2])
	return out
end

local EN = {
	["fare steps"] = "Type 50 in silver, then click Trade.",
	["public warning"] = "Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on?",
	["wouldDo"] = "nothing typed",
	["cancast"] = "is not a Warlock",
	["netstatus 3"] = "Network: channel not joined, 3 drivers by whisper.",
	["netstatus 1"] = "Network: channel not joined, 1 driver by whisper.",
	["rating 3"] = "Bea Jones rated the ride 3 stars.",
	["rating 1"] = "Bea Jones rated the ride 1 star.",
	["shards 1"] = "1 Soul Shard left. Drain Soul a mob as it dies to make more.",
	["shards 2"] = "2 Soul Shards left. Drain Soul a mob as it dies to make more.",
}

test("locale k driveNet: the English client reads the old sentences byte for byte", function()
	local w, a = setup()
	local list = sentences(a)
	local seenMail
	for _, e in ipairs(list) do
		if e[1] == "mail line" then
			seenMail = e[2]
			eq(e[2], "Send " .. a.W.Money(5000) .. " to Mia Runner by mail, subject Wuber.", "mail line")
		else
			eq(e[2], EN[e[1]], e[1])
		end
	end
	ok(seenMail, "the mail line came back")
	T.clean(w)
end)

test("locale k driveNet: the German pack's keys come through with the values filled in", function()
	local w, a = setup()
	local en = sentences(a)
	a.W.Locale.Use("deDE", pack(KEYS))
	local de = sentences(a)
	for i, e in ipairs(de) do
		local label = e[1]
		if label == "fare steps" then
			eq(e[2], "DE:Type DE:50 in silver, then click Trade.", label)
		elseif label == "mail line" then
			eq(e[2], "DE:Send " .. a.W.Money(5000) .. " to Mia Runner by mail, subject Wuber.", label)
		elseif label == "shards 1" or label == "shards 2" then
			eq(e[2], "DE:" .. en[i][2]:gsub(" Drain Soul.*", "") .. " DE:Drain Soul a mob as it dies to make more.", label)
		else
			eq(e[2], "DE:" .. en[i][2], label)
		end
	end
	a.W.Locale.Use("enUS")
	local back = sentences(a)
	for i, e in ipairs(back) do eq(e[2], en[i][2], "back to English: " .. e[1]) end
	T.clean(w)
end)
