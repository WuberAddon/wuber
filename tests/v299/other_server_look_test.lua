-- 2.9.9, looked at from outside: two drivers in two different servers can have one name, and the game gives the name alone.
-- What the one of the other server sends must not take the one of ours off a rider's list, for neither reason of the rule
-- (a D that does not fit its version, a D that names none).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "299 other server look".
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = dofile(T.dir .. "/lib/strangers.lua")
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local ANA, RIDER = "Ana Smith", "Gold Rider"
local OURS, OTHER = 7000, 9000 -- the fare tells whose row it is

local order = 7000000
local function text(f)
	local t = {}
	for i = 1, 34 do t[i] = "" end
	t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9] = "Ratchet", "1413", "627", "370", tostring(OURS), ANA, "open", "1", "4"
	t[10], t[11], t[13], t[14], t[16], t[27] = "H", "2.9.8", "0", "1", "1", "1"
	order = order + 1
	t[26] = tostring(order)
	for i, v in pairs(f) do t[i] = tostring(v) end
	local last = 16
	for i = 17, 34 do if t[i] ~= "" then last = i end end
	return "D~1~" .. table.concat(t, "~", 1, last)
end

local REASONS = { ["does not fit its version"] = { [11] = "2.9.5", [25] = "1", [34] = "1" }, ["names no version"] = { [11] = "" } }
-- how the other one's own words show that they are not of ours
local ELSEWHERE = { ["another server type"] = { [29] = "B", [32] = "B6946" }, ["the other faction"] = { [10] = "A" }, ["a fare below the lowest"] = { [5] = "50" },
	["nothing"] = {} }

-- Seconds of ten minutes in which the rider's list has the row of the driver of ours. rule: false takes the new rule away.
local function seconds(reason, elsewhere, ours, theirs, rule)
	order = 7000000
	local w = T.newWorld({ seed = 17 })
	Swarm.fastClock(w)
	local r = T.rider(w, RIDER)
	S.knows(r.W)
	T.settle(w)
	r.W.SetRuleset("EU-PvE")
	if not rule then r.W.Mod("Net.Update").fit = nil end
	S.online(w, ANA)
	local odd = { [5] = OTHER }
	for i, v in pairs(REASONS[reason]) do odd[i] = v end
	for i, v in pairs(ELSEWHERE[elsewhere]) do odd[i] = v end
	local n = 0
	for s = 1, 720 do
		if s % 100 == 20 then w:inject(ANA, text({ [29] = "A" }), ours, ours == "WHISPER" and r or nil) end
		if s % 30 == 0 then w:inject(ANA, text(odd), theirs, theirs == "WHISPER" and r or nil) end
		w:advance(1)
		if s > 120 then
			for _, d in ipairs(r.W.DriversSorted()) do if d.key == "ana smith" and d.price == OURS then n = n + 1 end end
		end
	end
	T.clean(w)
	return n
end

for reason in pairs(REASONS) do
	for elsewhere in pairs(ELSEWHERE) do
		test("299 other server look: the other one " .. reason .. ", what tells them apart: " .. elsewhere .. ": the driver of ours is listed as long as without the rule", function()
			local wrong = {}
			for _, ours in ipairs({ "WHISPER", "CHANNEL" }) do
				for _, theirs in ipairs({ "WHISPER", "CHANNEL" }) do
					local without, with = seconds(reason, elsewhere, ours, theirs, false), seconds(reason, elsewhere, ours, theirs, true)
					if os.getenv("WUBER_FIT_INFO") == "1" then print(("INFO %s, %s: ours by %s, theirs by %s: %d s without the rule, %d s with it"):format(reason, elsewhere, ours, theirs, without, with)) end
					if with < without then wrong[#wrong + 1] = ("ours by %s, theirs by %s: %d s, without the rule %d s"):format(ours, theirs, with, without) end
				end
			end
			eq(table.concat(wrong, "; "), "")
		end)
	end
end
