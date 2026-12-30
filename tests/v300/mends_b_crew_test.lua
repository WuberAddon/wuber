-- 3.0.0: a Warlock who is in a friend's crew. Riders see them when they drive alone, never two windows of one crew at once; a
-- window that was only open with the crew closes when it leaves; one idle window does not pause a crew that is there.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local A, B, C = P.DRIVER, P.THIRD, "Cee Lock"

local function sees(r, name)
	local d = r.W.drivers[P.key(name)]
	return d and d.state or nil
end
local function page(c) return c.W.Driver.ReachState(c.W.Now()) end

-- yesterday's crew: everybody left the group and logged out
local function nextDay(seed)
	local w = T.newWorld({ seed = seed or 3 })
	local cs = P.crew(w, { A, B, C }, {})
	cs[1].W.Drive.SetOpen(false) w:advance(3)
	w:leave(B) w:advance(2) w:leave(C) w:advance(5)
	for _, c in ipairs(cs) do w:logout(c) end
	P.idle(w, 30)
	w:skipRealClock(20 * 3600)
	return w
end
local function back(w, name)
	return w:addClient(name, { spot = P.SPOT, class = "WARLOCK", shards = 20, saved = w.savedOf[name] })
end
local function open(w, c)
	c.W.UI.Show("drive") P.idle(w, 3)
	c:clickText("Open") P.idle(w, 2)
	ok(c.W.Drive.IsOpen(), c.player.name .. " is open")
end

test("a crew's Warlock who drives alone is found by riders and summons them", function()
	local w = nextDay()
	local b = back(w, B)
	P.idle(w, 60)
	local r = P.rider(w, P.RIDER) P.look(r)
	open(w, b)
	P.idle(w, 60)
	eq(sees(r, B), "open", "riders see them")
	P.request(w, r, B)
	P.reach(w, r, "ingroup")
	eq(b.W.Drive.char().captain, A, "still in the crew")
	P.idle(w, 20)
	eq(sees(r, B), "open", "with the rider in the group too")
	b = w:reload(b)
	P.idle(w, 40)
	ok(b.W.Drive.IsOpen() and P.row(b, P.RIDER), "after a /reload the ride goes on")
	T.clean(w)
end)

test("riders see one window of a crew: the captain's, and the other one when the captain closes or is gone", function()
	local w = nextDay()
	local a, b = back(w, A), back(w, B)
	P.idle(w, 60)
	local r = P.rider(w, P.RIDER) P.look(r)
	open(w, a)
	P.idle(w, 60)
	eq(sees(r, A), "open", "control: the captain")
	open(w, b)
	for i = 1, 120 do
		w:advance(1)
		ok(not sees(r, B), "never both (" .. i .. " s)")
	end
	local s = page(b)
	eq(s.line, b.W.L["Riders can't see you"], "the page says so")
	eq(s.todo, b.W.Lf("You're in %s's crew", b.W.ShowName(A, "driver", "full")) .. " \194\183 " .. b.W.L["Leave this crew"], "and what to do")
	eq(b.W.Mod("UI.Driver.State").Data({ view = "state" }, {}).key, "paused", "and the status word does not say Open")
	a.W.Drive.SetOpen(false)
	P.idle(w, 60)
	eq(sees(r, A), nil, "the captain closed")
	eq(sees(r, B), "open", "now the other one")
	a.W.Drive.SetOpen(true)
	P.idle(w, 20)
	eq(sees(r, A), "open", "the captain again")
	eq(sees(r, B), nil, "and the other one no longer")
	-- the captain's game stops without a word
	w:closeClient(a, true)
	a.player.online = false
	P.idle(w, 240)
	eq(sees(r, B), "open", "nobody answers there any more")
	T.clean(w)
end)

test("two of a crew who open alone at the same moment: one stays", function()
	local w = nextDay()
	local b, c = back(w, B), back(w, C)
	P.idle(w, 60)
	local r = P.rider(w, P.RIDER) P.look(r)
	P.idle(w, 5)
	b.W.Drive.SetOpen(true) c.W.Drive.SetOpen(true)
	P.idle(w, 60)
	for i = 1, 60 do
		P.idle(w, 5)
		eq((sees(r, B) and 1 or 0) + (sees(r, C) and 1 or 0), 1, "one of them, all the time (" .. i * 5 .. " s)")
	end
	T.clean(w)
end)

for _, how in ipairs({ "leaves the crew", "is taken out", "leaves the group" }) do
	test("a Warlock who was open with the crew is no driver any more when they " .. how, function()
		local w = T.newWorld({ seed = 3 })
		local cs = P.crew(w, { A, B, C }, {})
		local b = cs[2]
		eq(b.W.Drive.IsOpen(), true, "control: open with the crew")
		if how == "leaves the crew" then b.W.Drive.LeaveCrew() elseif how == "is taken out" then cs[1].W.Drive.RemoveCrew(B) end
		w:advance(3)
		if how ~= "leaves the group" then eq(b.W.Drive.IsOpen(), false, "closed at once") end
		w:leave(B)
		P.idle(w, 30)
		eq(b.W.Drive.IsOpen(), false, "closed")
		eq(cs[1].W.Drive.IsOpen(), true, "the captain goes on")
		eq(cs[3].W.Drive.IsOpen(), true, "and the other one")
		local r = P.rider(w, P.RIDER) P.look(r)
		P.idle(w, 60)
		eq(sees(r, B), nil, "riders do not see them")
		w:addBot("Pat Two", { spot = "Orgrimmar", class = "ROGUE" })
		w:botWhisper("Pat Two", b, "summon pls")
		w:advance(8)
		eq(w:player("Pat Two").group, nil, "nobody is invited")
		if how == "leaves the group" then
			w:group({ A, B, C })
			P.idle(w, 20)
			eq(b.W.Drive.IsOpen(), true, "back in the group: open with the crew again")
		end
		b = w:reload(b)
		P.idle(w, 20)
		eq(b.W.Drive.IsOpen(), how == "leaves the group", "a /reload changes nothing")
		T.clean(w)
	end)
end

test("a Warlock who opened by their own click stays open when they leave the crew", function()
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { A, B, C }, {})
	cs[1].W.Drive.SetOpen(false) w:advance(3)
	cs[2].W.Drive.SetOpen(true) w:advance(3)
	cs[2].W.Drive.LeaveCrew() w:advance(3)
	eq(cs[2].W.Drive.IsOpen(), true, "their own click")
	T.clean(w)
end)

-- the game marks this window's player Away; every window of the group can ask for each of them
local function away(c)
	c.player.afk = true
	local w = c.world
	for _, o in ipairs(w.clients) do
		o.env.UnitIsAFK = function(unit)
			local p = unit == "player" and o.player or w:player(o.W.UnitName(unit) or "")
			return p ~= nil and p.afk == true
		end
	end
	c:fire("PLAYER_FLAGS_CHANGED", "player")
end
test("one idle window does not pause the crew while another window that drives is there", function()
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { A, B, C }, {})
	local r = P.rider(w, P.RIDER) P.knows(w, r, A)
	away(cs[1])
	P.idle(w, 60)
	eq(cs[1].W.Drive.AutoPauseReason(), nil, "the captain's window goes on")
	eq(sees(r, A), "open", "riders see the crew open")
	away(cs[2]) away(cs[3])
	P.idle(w, 20)
	eq(cs[1].W.Drive.AutoPauseReason(), "away", "all of them away: paused")
	eq(sees(r, A), "paused", "and riders see that")
	T.clean(w)
end)

test("a driver who is away is paused as before when only friends who click are there, or the game does not say", function()
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { A }, { B, C })
	away(cs[1])
	w:advance(3)
	eq(cs[1].W.Drive.AutoPauseReason(), "away", "a clicker summons nobody")
	cs[1].W.Drive.SetBookOwn(P.key(B), true)
	eq(cs[1].W.Drive.AutoPauseReason(), nil, "a window of their own")
	local real = cs[1].env.UnitIsAFK
	cs[1].env.UnitIsAFK = function(unit) if unit == "player" then return real(unit) end end
	eq(cs[1].W.Drive.AutoPauseReason(), "away", "no answer: as before")
	T.clean(w)
end)

test("the captain drops offline while leading: the other one's page says what to do", function()
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { A, B, C }, {})
	w:logout(cs[1]) w:rosterChanged(w:player(B).group)
	P.idle(w, 120)
	local s = page(cs[2])
	eq(s and s.todo, cs[2].W.L["Nobody in your group can invite. Make yourself group leader."], "the reason")
	T.clean(w)
end)

test("a clicker is not asked whether they stay, and stays", function()
	local w = T.newWorld({ seed = 3 })
	local cs = P.crew(w, { A }, { B, C })
	local a, b = cs[1], cs[2]
	a.W.Drive.Create("Dan Rider", "joined", "whisper")
	b.W.Drive.Create("Eva Rider", "queued", "whisper")
	local key = P.key("Dan Rider")
	b.W.Fire("DRIVE_RITUAL", "Dan Rider", "h", { key = key, rider = "Dan Rider", caster = P.key(A), helper = P.key(B), tapped = 1 })
	b.W.Fire("DRIVE_RITUAL", "Dan Rider", "s", { key = key, rider = "Dan Rider", caster = P.key(A) })
	w:advance(0.5)
	for _, f in ipairs(b.W.UI.ToastFrames()) do
		ok(not (T.H.visible(f) and tostring(f.message):find("Stay a minute", 1, true)), "no question")
	end
	P.idle(w, 130)
	eq(b.W.InGroup(), true, "in the group")
	eq(b.W.Drive.char().captain, A, "in the crew")
	T.clean(w)
end)
