-- Find clickers (3.0.0; 2.5.0 "Clickers wanted"): the Open gate reads the same with the ask on and off, for every crew size. Loaded by
-- tests/run.lua with its helper table T.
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

local DAV, EVE = "Dav Smith", "Eve Stone"

local function gate(DR)
	local okOpen, why = DR.SetOpen(true)
	local open = DR.IsOpen()
	if okOpen then DR.SetOpen(false) end
	return table.concat({ tostring(DR.CrewShort()), tostring(okOpen), tostring(why), tostring(open),
		tostring(DR.AutoPauseReason()), tostring(DR.NetBeacon() ~= nil) }, "|")
end

test("v3 find clickers, gate: SetOpen, CrewShort, AutoPauseReason and NetBeacon give the same answers with the ask on and off, crew 1 to 5", function()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false },
		{ name = DAV, role = "helper", app = false }, { name = EVE, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL, DAV, EVE }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	local DR, CL = a.W.Drive, a.W.Clickers
	local groups = { { ANA }, { ANA, BEA }, { ANA, BEA, CAL }, { ANA, BEA, CAL, DAV }, { ANA, BEA, CAL, DAV, EVE } }
	for n, g in ipairs(groups) do
		if #g > 1 then w:group(g) end
		w:advance(2)
		local before = gate(DR)
		local asked = CL.Ask(true)
		eq(asked, n < 3, n .. " in the group: the ask is allowed only while short")
		w:advance(2)
		eq(gate(DR), before, n .. " in the group: the gate reads the same while asking")
		CL.Ask(false)
		w:advance(2)
		eq(gate(DR), before, n .. " in the group: and after")
	end
	T.clean(w)
end)
