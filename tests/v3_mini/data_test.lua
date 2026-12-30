-- Version 3, UI.Driver.Mini: what the small console and the crew offer say (Mod.Data), and that a click about a rider who has gone does
-- nothing (Mod.Acts). The small bar itself is never drawn here. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o and o.simple, locale = o and o.locale })
	w:advance(5)
	local W = a.W
	return w, a, W, W.Mod("UI.Driver.Mini"), W.Driver, W.Drive
end
-- one rider in front (stub: how a rider gets there is tests/drive's)
local function front(DR, c, under, canSkip)
	DR.SkipTarget = function() return c, c and c.state, under end
	DR.CanSkip = function() return c ~= nil and canSkip ~= false end
	DR.CanGift = function(x) return x == c and not c.gifted and not c.prepaid and c.state ~= "lead" and c.state ~= "paid" end
	DR.Due = function(x) return x.gifted and 0 or (x.price or 0) - (x.paid or 0) end
end
local function rider(o)
	local c = { key = "dan rider", name = "Dan Rider", state = "joined", price = 10000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

for _, simple in ipairs({ true, false }) do
	test("mini data: Skip and Gift ride are always there, off with the reason, " .. (simple and "Simple" or "Advanced"), function()
		local w, a, W, Mod, D, DR = driver({ simple = simple })
		local L = W.L
		local cases = {
			{ nil, nil, nil, L["Nobody waiting"], L["Nobody waiting"] },
			{ rider(), nil, true, nil, nil },
			{ rider({ state = "queued" }), nil, true, nil, nil },
			{ rider({ state = "lead" }), nil, true, nil, "Dan · asked in chat" },
			{ rider({ state = "summoning" }), true, false, L["Skip works again when this ride is done."], nil },
			{ rider({ state = "waiting" }), true, false, "Dan · has the summon window", nil },
			{ rider({ state = "arrived" }), true, false, "Dan · owes 1g", nil },
			{ rider({ state = "arrived", gifted = true }), true, true, nil, "Dan's ride is a gift" },
			{ rider({ state = "joined", crewRide = true }), nil, true, nil, "Dan · Crew ride" },
			{ rider({ state = "joined", prepaid = true }), nil, true, nil, "Dan · paid" },
		}
		for _, open in ipairs({ true, false }) do
			DR.IsOpen = function() return open end
			for i, c in ipairs(cases) do
				c = cases[i]
				front(DR, c[1], c[2], c[3])
				local d = Mod.Data({ view = "mini" })
				local what = (open and "open" or "closed") .. ", case " .. i
				eq(d.skip.label, "Skip", what)
				eq(d.gift.label, "Gift ride", what)
				eq(d.skip.off, c[4], what .. ": Skip")
				eq(d.gift.off, c[5], what .. ": Gift ride")
				eq(d.skip.arg and d.skip.arg.key, c[1] and c[1].key, what .. ": whose")
				eq(d.pause ~= nil, open, what .. ": Pause only while open")
				eq(d.toggle.act, open and "close" or "open", what)
			end
		end
		T.clean(w)
	end)
end
test("mini data: the button that ends the shift says so, never Close; raid summons say Stop", function()
	local w, a, W, Mod, D, DR = driver()
	local open, raid = true, false
	DR.IsOpen, D.kit.RaidMode = function() return open end, function() return raid end
	local function word() return Mod.Data({ view = "mini" }).toggle.label end
	eq(word(), "Stop driving", "open")
	open = false
	eq(word(), "Open", "closed")
	raid = true
	eq(word(), "Start", "raid summons stopped")
	open = true
	eq(word(), "Stop", "raid summons run")
	T.clean(w)
end)
test("mini data: that word in every language, and its tooltip starts with it", function()
	for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w, a, W, Mod, D, DR = driver({ locale = loc })
		DR.IsOpen = function() return true end
		local word = Mod.Data({ view = "mini" }).toggle.label
		local tip = W.L["Stop driving: take no more riders. Open: take riders again. The full console is in Wuber's Drive tab."]
		eq(tip:sub(1, #word), word, loc .. ": the tooltip names the button as it is")
		eq(word == "Stop driving", loc == "enUS", loc .. ": translated")
		T.clean(w)
	end
end)
test("mini data: a table is filled again, no new one; every button's act exists", function()
	local w, a, W, Mod, D, DR = driver()
	DR.IsOpen = function() return true end
	front(DR, rider(), nil, true)
	local kept = {}
	local d = Mod.Data({ view = "mini" }, kept)
	eq(d, kept, "the same table")
	local skip, arg, toggle = d.skip, d.skip.arg, d.toggle
	Mod.Data({ view = "mini" }, kept)
	ok(d.skip == skip and d.skip.arg == arg and d.toggle == toggle, "its tables too")
	for _, k in ipairs({ "pause", "main", "skip", "gift", "toggle" }) do eq(type(Mod.Acts[d[k].act]), "function", k) end
	eq(pcall(Mod.Data, { view = "nothing" }), false, "a view nobody made")
	T.clean(w)
end)

test("mini data: the group is full, or riders see the driver as paused: said in the place of YOU ARE OPEN", function()
	local w, a, W, Mod, D, DR = driver()
	local facts = { open = true, listed = true, bstate = "open", seats = 3, groupSize = 2, maxGroup = 5, live = "WuberA", joinedLive = true, echoLive = true, rider = 10, age = 600 }
	local asked = 0
	D.ReachFacts = function() asked = asked + 1 return facts end
	DR.IsOpen, DR.Mode = function() return true end, function() return "sell" end
	local size = 2
	DR.GroupSize = function() return size end
	eq(Mod.Data({ view = "mini" }).note, nil, "all is well: no note")
	facts.seats, facts.groupSize = 0, 5
	eq(Mod.Data({ view = "mini" }).note, nil, "nothing it goes by has changed: not asked again")
	eq(asked, 1, "asked once")
	size = 5
	local n = Mod.Data({ view = "mini" }).note
	eq(n and n.title, 'Riders see "Group full"', "someone came in: at once")
	eq(n.level, "bad", "a warning")
	ok(n.tip:find("5 of 5", 1, true), "what to do: " .. tostring(n.tip))
	facts.seats, facts.bstate = 3, "paused"
	w:advance(6)
	eq(Mod.Data({ view = "mini" }).note.title, "Riders see you as paused", "5 seconds later it is asked anyway")
	DR.IsOpen = function() return false end
	eq(Mod.Data({ view = "mini" }).note, nil, "closed: nothing")
	T.clean(w)
end)

test("mini acts: Skip, Gift ride, Pause and Close do what they said, or nothing", function()
	local w, a, W, Mod, D, DR = driver()
	local done = {}
	D.SkipClick = function(k) done[#done + 1] = "skip " .. tostring(k) return {} end
	D.GiftClick = function(k) done[#done + 1] = "gift " .. tostring(k) return true end
	D.SetPaused = function(on) done[#done + 1] = "pause " .. tostring(on) return true end
	D.SetOnline = function(on) done[#done + 1] = "open " .. tostring(on) end
	D.DelistOnOffline = function() end
	local open, paused = true, false
	DR.IsOpen, DR.IsPaused = function() return open end, function() return paused end
	front(DR, rider(), nil, true)
	local function act(name, arg) W.UI.Act(Mod, name, arg) end
	act("skip", { key = "eve night" })
	act("gift", { key = "eve night" })
	act("skip")
	act("resume")
	act("open")
	eq(table.concat(done, ","), "", "too late, for someone else, or done already")
	front(DR, rider({ state = "arrived" }), true, false)
	act("skip", { key = "dan rider" })
	eq(#done, 0, "a fare is owed: Skip does nothing")
	front(DR, rider(), nil, true)
	act("skip", { key = "dan rider" })
	act("gift", { key = "dan rider" })
	act("pause")
	act("close")
	eq(table.concat(done, ","), "skip dan rider,gift dan rider,pause true,open false", "what each one says")
	T.clean(w)
end)

test("mini data: the crew offer's words", function()
	local w, a, W, Mod = driver()
	local d = Mod.Data({ view = "offer", from = "Mia Runner", service = "Mia's Taxi" })
	eq(d.title, "Join Mia Runner's summoning crew?", "who asks")
	ok(d.text:find("Mia's Taxi", 1, true) == 1, "for what: " .. d.text)
	ok(not Mod.Data({ view = "offer", from = "Mia Runner", service = "Mia Runner" }).text:find("Mia Runner. ", 1, true), "a service with the same name is not said twice")
	eq(Mod.Data({ view = "offer", from = "Mia Runner", service = "raid" }).title, "Summon for Mia Runner's raid?", "a raid")
	eq(Mod.Data({ view = "offer" }), nil, "nobody")
	T.clean(w)
end)
