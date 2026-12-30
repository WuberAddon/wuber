-- Find clickers (3.0.0; 2.5.0 "Clickers wanted"), isolation: the rider's driver list, the counts, the ride record and every message that is
-- not an H are the same with the board off, on with nobody asking, and on with 20 asks heard and one Warlock asking.
-- Modelled on tests/heard/b_list_test.lua. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- the build switch off in a client's copy of Net/Clickers.lua (the hotfix line)
local function buildOff(addon, file, text)
	if addon == "Wuber" and file:gsub("\\", "/") == "Net/Clickers.lua" then
		local out, n = text:gsub("local BUILD_ON = true", "local BUILD_ON = false")
		assert(n == 1, "the build switch line is in Net/Clickers.lua")
		return out
	end
	return text
end

-- A Warlock driver ANA whose crew is short (BEA and CAL on the list, only BEA in the group: 2 of 3) and a Wuber
-- player DAN (a Mage) elsewhere. opts.anaOff / opts.danOff: that client's build switch is off.
local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } }, rewrite = opts.anaOff and buildOff or nil })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", rewrite = opts.danOff and buildOff or nil })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	return w, a, d
end

-- the H messages a player sent over the channel (the community copy aside), as field lists
local function hs(w, from, chat)
	local out = {}
	for _, e in ipairs(T.msgs(w, "H", from, chat or "CHANNEL")) do
		if e.target == nil or type(e.target) == "number" or chat == "WHISPER" then out[#out + 1] = T.fields(e) end
	end
	return out
end

local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- One scene: a listed driver (ANITA) opens, a rider (DAN) hears her, books her; ANA (short crew) maybe asks.
-- mode: "off" (build switch off everywhere), "quiet" (board on, nobody asks), "busy" (board on, 20 asks heard, ANA asks)
local function scene(mode)
	local off = mode == "off" and buildOff or nil
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } }, rewrite = off })
	a.crewRule = true
	local dr = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", rewrite = off })
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", money = 100000, rewrite = off })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	dr.W.Drive.SetOpen(true)
	w:advance(5)
	if mode == "busy" then
		local Mod = d.W.Mod("Net.Clickers")
		for i = 1, 20 do
			local n = "Lock" .. string.char(64 + i)
			Mod.heard(n .. "-Realm", n, key(n), { "A", "Stratholme", "0", "2", "H", "30" }, "CHANNEL")
		end
		a.W.Clickers.Ask(true)
	end
	w:advance(90)
	local W = d.W
	local out = {}
	local keys = {}
	for k in pairs(W.drivers) do keys[#keys + 1] = k end
	table.sort(keys)
	out.drivers = table.concat(keys, ",")
	local sorted = {}
	for _, x in ipairs(W.DriversSorted()) do sorted[#sorted + 1] = tostring(x.key or x.name) end
	out.sorted = table.concat(sorted, ",")
	out.ui = #W.UI.Drivers()
	out.ride = tostring(W.ride and W.ride.state)
	-- every message that is not an H, in order, with its time
	local log = {}
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBER" and not e.text:match("^H~") then
			log[#log + 1] = tostring(e.from) .. ">" .. tostring(e.chatType) .. ">" .. tostring(e.target) .. ">" .. e.text .. "@" .. tostring(e.at or e.time)
		end
	end
	out.log = log
	out.listed = mode == "busy" and #W.Clickers.List() or 0
	T.clean(w)
	return out
end

test("v3 find clickers, isolation: the driver list, the counts, the ride record and every non-H message are the same in all three runs", function()
	local off, quiet, busy = scene("off"), scene("quiet"), scene("busy")
	ok(busy.listed >= 20, "the busy run heard the asks: " .. busy.listed)
	ok(off.drivers ~= "", "control: the rider hears the open driver")
	for _, k in ipairs({ "drivers", "sorted", "ui", "ride" }) do
		eq(quiet[k], off[k], k .. " (board on, nobody asks)")
		eq(busy[k], off[k], k .. " (board on, 21 asks)")
	end
	eq(#quiet.log, #off.log, "the same number of other messages (quiet)")
	eq(#busy.log, #off.log, "the same number of other messages (busy)")
	for i = 1, math.max(#off.log, #busy.log) do
		if busy.log[i] ~= off.log[i] or quiet.log[i] ~= off.log[i] then
			eq(busy.log[i], off.log[i], "message " .. i)
			eq(quiet.log[i], off.log[i], "message " .. i)
			break
		end
	end
end)
