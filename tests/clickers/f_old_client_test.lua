-- Clickers wanted (2.5.0): a client without the kind (the build switch off, as 2.4.9) drops an H silently: no error,
-- nothing kept, no event, and its own sends are as before. Loaded by tests/run.lua with its helper table T.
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

test("clickers old client: an H heard by a client without the kind is dropped with no error, no table write and no event", function()
	local w, a, d = setup({ danOff = true })
	local fired = 0
	d.W.Listen("CLICKERS", function() fired = fired + 1 end)
	eq(d.W.Clickers.Built(), false, "the build switch is off on DAN")
	eq(d.W.Decode("H~1~A~Stratholme~0~1~H~30"), nil, "the kind is unknown there")
	local heardBefore = d.W.net.heard
	a.W.Clickers.Ask(true)
	w:advance(3)
	eq(#hs(w, ANA), 1, "ANA's ask went out")
	eq(#d.W.Clickers.List(), 0, "nothing kept")
	eq(fired, 0, "no event")
	eq(d.W.net.heard, heardBefore, "not even counted as heard")
	eq(#w.errors, 0, "no error: " .. tostring(w.errors[1]))
	eq(d.W.Clickers.Ask(true), false, "no ask from a build without it")
	T.clean(w)
end)
