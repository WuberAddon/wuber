-- The same messages as main: raid summons. A raid of 20 with two Warlocks and a raider who has Wuber: asked in raid chat
-- and by the click, moved to the top (RT), claimed, channelled (CH), arrived, cancelled, paused, back to selling.
-- Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local SPOT = "Blackrock Mountain"
local LEAD, DRUID, RAY = "Lea Dorn", "Dru Moss", "Ray Ash"

local function raid(w)
	w:addBot(LEAD, { spot = SPOT, class = "WARRIOR" })
	local dru = w:addClient(DRUID, { spot = SPOT, class = "DRUID" })
	local cal = w:addClient(T.CAL, { spot = SPOT, class = "WARLOCK", shards = 20 })
	local bea = w:addClient(T.BEA, { spot = SPOT, class = "WARLOCK", shards = 20 })
	local ray = w:addClient(RAY, { spot = "Orgrimmar", class = "ROGUE" })
	local names = { LEAD, DRUID, T.CAL, T.BEA, RAY }
	for i = 1, 15 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = i <= 6 and "Orgrimmar" or SPOT, class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(DRUID, true)
	for _, c in ipairs({ dru, cal, bea, ray }) do c.W.Char().price = 10000 end -- (the settings carry it: main starts at 50s, 3.0.0 at 1g)
	T.settle(w)
	return dru, cal, bea, ray
end

local function queue(c)
	local out = {}
	for _, x in ipairs(c.W.Drive.RaidQueue()) do out[#out + 1] = x.name end
	return table.concat(out, ", ")
end

X.same("raid summons: asked in chat and by the click, moved to the top, two Warlocks cast, cancelled, paused, ended", function(w)
	local dru, cal, bea, ray = raid(w)
	local DD = dru.W.Drive
	ok(DD.SetMode("raid"), "raid summons")
	w:advance(3) -- (a yes within 2 s of a hello is answered with another one since 3.0.0: tests/v300/crew_link_test.lua)
	for _, c in ipairs({ cal, bea }) do
		ok(DD.RaidPick(c.player.name, true), "picked")
		w:advance(1)
		ok(c.W.Drive.AnswerOffer(DRUID, true) ~= false, c.player.name .. " says yes")
		w:advance(3)
	end
	ok(DD.SetOpen(true), "started")
	P.idle(w, 20)
	w:groupSay("Raider Ra", "123")
	w:groupSay("Raider Rb", "summ pls")
	w:groupSay("Raider Rc", "123")
	w:advance(3)
	ok(ray.W.Drive.RaidAsk(), "the raider's own click")
	w:advance(3)
	eq(queue(dru), "Raider Ra, Raider Rb, Raider Rc, Ray Ash", "four asked")
	ok(DD.RaidTop(RAY) ~= false, "moved to the top")
	w:advance(2)
	for _, c in ipairs({ dru, cal, bea }) do eq(queue(c):match("^[^,]+"), RAY, c.player.name .. ": first now") end
	w:groupSay("Raider Rb", "nvm")
	w:advance(2)
	-- both Warlocks press
	local function castAny(c)
		P.wait(w, 30, c.player.name .. " casts", function()
			if w.rituals and w.rituals[c.player.name] then return true end
			P.press(c)
			w:advance(0.5)
			return w.rituals and w.rituals[c.player.name]
		end)
		return w.rituals[c.player.name].target.name
	end
	eq(castAny(cal), RAY, "the first in line")
	w:advance(3)
	P.portal(w, "Raider Rj", "Raider Rk")
	-- the second Warlock reloads now: the list is told again, with who is being summoned
	local told = #X.sent(w, DRUID, "WUBERT", "RA") + #X.sent(w, T.CAL, "WUBERT", "RA")
	w:reload(bea)
	bea = w:player(T.BEA).client
	w:advance(6)
	ok(#X.sent(w, DRUID, "WUBERT", "RA") + #X.sent(w, T.CAL, "WUBERT", "RA") > told, "the list again")
	eq(queue(bea), queue(cal), "the same list in both windows")
	local other = castAny(bea)
	ok(other ~= RAY and other ~= "Raider Rb", "somebody else: " .. other)
	w:advance(3)
	P.portal(w, "Raider Rl", "Raider Rm")
	P.takeSummon(w, ray)
	w:advance(10)
	ok(not queue(dru):find(RAY, 1, true), "arrived: off the list")
	-- a raider asks and thinks better of it, by the click
	w:move(RAY, "Orgrimmar")
	P.idle(w, 30)
	ok(ray.W.Drive.RaidAsk(), "asks again")
	w:advance(3)
	ray.W.Drive.RaidCancel()
	w:advance(3)
	ok(not queue(dru):find(RAY, 1, true), "cancelled: off the list")
	DD.SetPaused(true)
	w:advance(5)
	eq(cal.W.Drive.IsPaused(), true, "paused in the crew too")
	DD.SetPaused(false)
	w:advance(5)
	ok(DD.SetMode("sell"), "back to selling")
	P.idle(w, 20)
end, "WUBERT.HI, WUBERT.CFG 2, WUBERT.RA 3, WUBERT.RT, WUBERT.RQ, WUBERT.CAST 2, WUBERT.CH 2, WUBERT.END 2, WUBERT.RD, WUBERT.PAU 2")
