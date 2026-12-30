-- tests/v3_slots_console/raid_reload_test.lua: a /reload in the middle of raid summons. The list comes back, the summons go on, and the raider
-- another Warlock is bringing is not cast on again. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local LEAD, CAP, SECOND = "Lea Dorn", T.CAL, T.BEA
local SPOT = "Blackrock Mountain"

local function title(c) return P.plain(c.env.WuberDriveButton.title:GetText() or "") end
local function queue(c)
	local out = {}
	for _, x in ipairs(c.W.Drive.RaidQueue()) do out[#out + 1] = x.name end
	table.sort(out)
	return table.concat(out, ", ")
end
local function window(w, c)
	c.W.db.coach, c.W.db.sizeAsked = true, true
	T.openDrive(c)
	c.W.UI.ShowDrive("console")
	w:advance(1.5)
end
local function cast(w, c)
	for _ = 1, 60 do
		if title(c):find("^Summon ") and not title(c):find("sent to") then
			c:clickOn(c.W.UI.DriveSlot())
			w:advance(0.3)
			local r = w.rituals and w.rituals[c.player.name]
			if r then return r.target.name end
		end
		w:advance(0.5)
	end
end

for _, who in ipairs({ "the one who runs it", "the second Warlock" }) do
	test("slots-raid: " .. who .. " reloads in the middle of a raid summon: the same list, still running, nobody cast on twice", function()
		local w = T.newWorld()
		w:addBot(LEAD, { spot = SPOT, class = "WARRIOR" })
		local names = { LEAD, CAP, SECOND }
		for _, n in ipairs({ CAP, SECOND }) do w:addClient(n, { spot = SPOT, class = "WARLOCK", shards = 20 }) end
		for i = 1, 7 do
			local n = "Raider R" .. string.char(96 + i)
			w:addBot(n, { spot = i <= 3 and "Orgrimmar" or SPOT, class = "WARRIOR" })
			names[#names + 1] = n
		end
		w:group(names)
		w:setAssist(CAP, true)
		T.settle(w)
		local a, b = w:player(CAP).client, w:player(SECOND).client
		ok(a.W.Drive.SetMode("raid"), "control: raid summons")
		for _, c in ipairs({ a, b }) do
			ok(a.W.Drive.RaidPick(c.player.name, true), "control: picked")
			w:advance(1)
			if c ~= a then c.W.Drive.AnswerOffer(CAP, true) end
			w:advance(2)
		end
		ok(a.W.Drive.SetOpen(true), "control: started")
		w:advance(3)
		for i = 1, 3 do w:groupSay("Raider R" .. string.char(96 + i), "123") w:advance(1) end
		w:advance(3)
		window(w, a)
		window(w, b)
		local list = queue(a)
		local first = cast(w, a)
		ok(first, "control: the first cast")
		w:advance(2)
		local back = who == "the one who runs it" and CAP or SECOND
		w:reload(w:player(back).client)
		w:advance(8)
		a, b = w:player(CAP).client, w:player(SECOND).client
		window(w, w:player(back).client)
		eq(a.W.Drive.RaidOn(), true, "still running")
		eq(b.W.Drive.RaidOn(), true, "and the second Warlock knows")
		eq(queue(b), queue(a), "both windows list the same raiders")
		ok(#queue(a) > 0 and #queue(a) <= #list, "the list is back: " .. queue(a))
		-- (b is the window that was reloaded, or the one that saw the other one go: neither casts on a raider the other is bringing)
		local held = w.rituals and w.rituals[CAP] and w.rituals[CAP].target.name
		local got = cast(w, b)
		ok(got, "the second Warlock casts too")
		ok(got ~= held, "not on the raider who is being summoned: " .. tostring(got))
		eq(X.posts(w), 0, "public lines")
		T.clean(w)
	end)
end
