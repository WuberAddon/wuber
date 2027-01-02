-- 3.0.0 (Net.Call): calls passed on under a rider's name use up nothing of that rider's own, and only drivers this player is offered count
-- in the order of who answers.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local NAME = "Bella Lock"

local function driver()
	local w = T.newWorld()
	w.channelCycle, w.channelSlots = true, true
	local d = T.driver(w, NAME, { netOnly = true })
	d.W.VERSION = "3.0.0"
	T.settle(w)
	d.W.SetLocalDriver(function()
		if d.W.Char().drive ~= true then return nil end
		return { dest = "Ratchet", price = 20000, state = "open", team = 3, seats = 4, queue = 0, service = "Bella" }
	end)
	d.W.SetDriving(true)
	w:advance(8)
	return w, d
end
local function call(w, d, from, place, id, ten)
	if not w:player(from) then w:addBot(from) end
	w:inject(from, table.concat({ "Q", "1", "", "", "", place, "w", "1", "3.0.0", id, "", ten or "", "" }, "~"), ten and "WHISPER" or "CHANNEL", ten and d or nil, nil, not ten and d.W.CHANNEL or nil)
	w:advance(0.5)
end
local function offers(w, name)
	local n = 0
	for _, e in ipairs(T.msgs(w, "D", NAME, "WHISPER")) do if tostring(e.target):find(name, 1, true) then n = n + 1 end end
	return n
end

test("v300 call: a rider's own call is answered, however many were passed on under that name", function()
	local w, d = driver()
	w:addBot("Ann Rider")
	for i = 1, 6 do call(w, d, "Pat Driver", "Gadgetzan", "aa0" .. i, "Ann Rider") end
	eq(offers(w, "Ann Rider"), 0, "control: I do not drive there")
	call(w, d, "Ann Rider", "Ratchet", "bb01")
	eq(offers(w, "Ann Rider"), 1)
	for i = 1, 6 do call(w, d, "Pau Driver", "Gadgetzan", "cc0" .. i, "Ann Rider") end
	eq(d.W.Mod("Net.Call").stats.heard, 7, "and of those passed on no more than six a minute are read")
	T.clean(w)
end)

test("v300 call: drivers who are offered to nobody here, or are of another realm type, take no place in the order", function()
	for _, how in ipairs({ "listed", "left out", "other realm type" }) do
		local w, d = driver()
		local W = d.W
		ok(W.SetRuleset("EU-PvE"), "control: my realm type")
		for i = 1, 5 do
			local key = "lock" .. string.char(96 + i) .. " driver"
			W.drivers[key] = { key = key, name = key, addr = key, dest = "Ratchet", price = 5000 + i * 2000, state = "open", team = 3, crew = 3, seats = 4, queue = 0, ahead = 0,
				ver = "3.0.0", heard = d.env.GetTime(), chanAt = d.env.GetTime(), ruleset = how == "other realm type" and "EU-PvP" or "EU-PvE" }
		end
		if how == "left out" then
			local real = W.IsHidden
			W.IsHidden = function(k) return k ~= nil and k:find("^lock%a driver$") ~= nil or real(k) end -- stub: Net.Update leaves them out
		end
		call(w, d, "Ann Rider", "Ratchet", "bb01")
		eq(offers(w, "Ann Rider"), how == "listed" and 0 or 1, how .. (how == "listed" and ": five are cheaper, control: I am silent" or ": I am the first"))
		T.clean(w)
	end
end)
