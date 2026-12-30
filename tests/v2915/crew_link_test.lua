-- 2.9.15: one player with several Warlocks makes them one crew, whatever their windows remember from earlier evenings.
-- What must hold: the crew question is never lost in silence; only a window that said yes counts as linked; nobody who was ever in
-- this player's crew lands on the blocked list by itself; a refusal the game does not name switches nothing off for good.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local A, B, C, RIDER = "Ana Smith", "Bea Jones", "Cal Brown", "Fay Miller"
local PAT = { "Pat One", "Pat Two" }

local function has(s, part) ok(tostring(s):find(part, 1, true), "'" .. part .. "' in: " .. tostring(s):sub(1, 1500)) end
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local function lock(n) return { name = n, role = "lock", app = true } end
local function build() return H.NewWorld({ latency = 0.1 }):addClient("Zed Low", { class = "MAGE" }).W.Build() end
local function card(c)
	local f = rawget(c.env, "WuberCrewOffer")
	return f and f:IsVisible() and (f:GetAlpha() or 1) > 0.5 and f or nil
end
local function captain(c) return c.W.Drive.char().captain end
local function crewOf(c)
	local t = {}
	for _, m in ipairs(c.W.Drive.char().crew) do t[#t + 1] = m.name .. (m.app == false and "-" or "") end
	table.sort(t)
	return table.concat(t, ", ")
end
local function said(a, n) return (a.W.Drive.offers[key(n)] or {}).state end
local function blocked(c, n) return c.W.Drive.db.blocklist[key(n)] end

-- The windows of one player (o.names, the first is the one who asks), two clickers without Wuber and a rider in one group. o.chars[n],
-- o.db[n]: what a window saved before
local function windows(o)
	o = o or {}
	local w = H.NewWorld({ latency = 0.1 })
	w.helperEvents = false
	local cs, group = {}, {}
	for i, n in ipairs(o.names or { A, B, C }) do
		local s = { coach = true }
		for k, v in pairs(o.db and o.db[n] or {}) do s[k] = v end
		s.chars = { [key(n)] = o.chars and o.chars[n] or { wizard = true, price = 10000 } }
		cs[i] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 20, crewRule = true, youDecide = true, saved = { Wuber = s } })
		group[i] = n
	end
	for _, n in ipairs(PAT) do w:addBot(n, { spot = "Undercity", class = "ROGUE" }) group[#group + 1] = n end
	w:addBot(RIDER, { spot = "Orgrimmar", class = "PRIEST", money = 500000 })
	w:group(group)
	w:advance(8)
	return w, cs[1], cs[2], cs[3], cs
end
local function ask(w, a, ...)
	for _, n in ipairs({ ... }) do a.W.Drive.OfferCrew(n) end
	w:advance(5)
end
local function yes(w, ...)
	for _, c in ipairs({ ... }) do
		local f = card(c)
		ok(f, "a card at " .. c.player.name)
		c:clickOn(f.yes)
		w:advance(2)
	end
	w:advance(5)
end
local function linked(a, ...)
	local names = {}
	for _, c in ipairs({ ... }) do
		names[#names + 1] = c.player.name
		eq(captain(c), a.player.name, c.player.name .. "'s window is in the crew")
		ok(not a.W.Drive.NotLinked or not a.W.Drive.NotLinked(key(c.player.name)), c.player.name .. " counts as linked")
	end
	table.sort(names)
	eq(captain(a), "", "the one who asked drives")
	eq(crewOf(a), table.concat(names, ", "), "the crew list of the one who asked")
	for _, c in ipairs({ ... }) do
		local all = { a.player.name }
		for _, n in ipairs(names) do if n ~= c.player.name then all[#all + 1] = n end end
		table.sort(all)
		eq(crewOf(c), table.concat(all, ", "), c.player.name .. "'s crew list")
	end
end
-- the words on the screen of the Crew page
local function crewPage(w, c)
	c.W.UI.Toggle(true)
	w:advance(2)
	c.W.UI.ShowDrive("crew")
	w:advance(2)
	local out = {}
	for _, s in ipairs(c:visibleTexts()) do out[#out + 1] = type(s) == "table" and s:GetText() or tostring(s) end
	return "|" .. table.concat(out, "|") .. "|"
end

---------------------------------------------------------------------------
-- A refusal that is not named
---------------------------------------------------------------------------

for _, who in ipairs({ "the one who asks", "those who are asked" }) do
	test("crew link 2915: the crew's messages were switched off by an older version at " .. who .. ": forgotten, and all link", function()
		local db, mark = {}, { blockedBuild = { [build()] = { comm = true } } }
		for i, n in ipairs({ A, B, C }) do if (i == 1) == (who == "the one who asks") then db[n] = mark end end
		local w, a, b, c = windows({ db = db })
		ask(w, a, B, C)
		yes(w, b, c)
		linked(a, b, c)
		T.clean(w)
	end)
end

test("crew link 2915: the marks an older version saved are forgotten once, all but the one known to be right; a certain refusal stays saved", function()
	local w = H.NewWorld({ latency = 0.1 })
	local a = w:addClient(A, { class = "WARLOCK", saved = { Wuber = { blockedBuild = { [build()] = { invite = true, chat = true, trade = true } } } } })
	w:advance(3)
	eq(a.W.IsBlocked("invite"), false) eq(a.W.IsBlocked("chat"), false)
	eq(a.W.IsBlocked("trade"), true, "the game forbids it")
	a:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()")
	a.W.Try("chat", function() a:fire("ADDON_ACTION_FORBIDDEN", "Wuber", "UNKNOWN()") end)
	a = w:reload(a) w:advance(3)
	for _, cap in ipairs({ "invite", "chat", "trade" }) do eq(a.W.IsBlocked(cap), true, cap .. " is still off after a /reload") end
	T.clean(w)
end)

for _, cap in ipairs({ "invite", "chat", "comm" }) do
	-- (the crew's messages: a refusal while the call runs; the others: one that comes a moment later and may be about anything)
	test("crew link 2915: a refusal that may be wrong (" .. cap .. ") is over after a while and after a /reload, nothing is saved", function()
		local w = H.NewWorld({ latency = 0.1 })
		local a = w:addClient(A, { class = "WARLOCK" })
		w:advance(3)
		local function refused()
			a.W.Try(cap, function() if cap == "comm" then a:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end end)
			w:advance(0.1)
			if cap ~= "comm" then a:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end
		end
		refused()
		eq(a.W.IsBlocked(cap), true, "it rests")
		w:advance(11)
		eq(a.W.IsBlocked(cap), false, "tried again after that")
		refused()
		eq(a.W.IsBlocked(cap), true, "it rests again")
		a = w:reload(a) w:advance(3)
		eq(a.W.IsBlocked(cap), false, "and after a /reload")
		eq(next(a.env.WuberDB.blockedBuild[a.W.Build()] or {}), nil, "nothing saved")
		T.clean(w)
	end)
end

test("crew link 2915: a mark for crew messages from an older version the player went back to for an evening means nothing", function()
	local w, a, b, c = windows({ db = { [B] = { blockedSure = true, blockedBuild = { [build()] = { comm = true, trade = true } } } } })
	eq(b.W.IsBlocked("comm"), false) eq(b.W.IsBlocked("trade"), true)
	eq((b.W.db.blockedBuild[b.W.Build()] or {}).comm, nil, "and is gone")
	ask(w, a, B, C)
	yes(w, b, c)
	linked(a, b, c)
	T.clean(w)
end)

test("crew link 2915: a call the game really forbids is not tried over and over", function()
	local w = H.NewWorld({ latency = 0.1 })
	local a = w:addClient(A, { class = "WARLOCK" })
	w:advance(3)
	local tries = {}
	for _ = 1, 3600 do -- (an hour, asked every second)
		for _, cap in ipairs({ "chat", "comm" }) do
			a.W.Try(cap, function() tries[cap] = (tries[cap] or 0) + 1 a:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end)
		end
		w:advance(0.6)
		local late
		a.W.Try("invite", function() tries.invite, late = (tries.invite or 0) + 1, true end)
		w:advance(0.1)
		if late then a:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") end
		w:advance(0.3)
	end
	eq(tries.chat, 1, "whispers in an hour")
	ok(tries.invite <= 3, "invites in an hour: " .. tries.invite)
	ok(tries.comm <= 15, "crew messages in an hour: " .. tries.comm)
	T.clean(w)
end)

test("crew link 2915: crew messages refused for a while (a battleground): what waits is bounded, and all link afterwards", function()
	local w, a, b, c = windows()
	local api, refuse = a.env.C_ChatInfo, true
	local send, calls = api.SendAddonMessage, 0
	api.SendAddonMessage = function(prefix, ...)
		if refuse and prefix == "WUBERT" then calls = calls + 1 a:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") return end
		return send(prefix, ...)
	end
	ask(w, a, B)
	for i = 1, 40 do a.W.Drive.Send("HI", tostring(i)) w:advance(15) end
	ok(calls <= 6, "refused calls in ten minutes: " .. calls)
	local out, bulk = a.W.Drive.CommBacklog()
	ok(out + bulk <= 10, "waiting: " .. out + bulk)
	eq(said(a, B), nil, "the offer that never went does not wait for ever")
	refuse = false
	ask(w, a, B, C)
	yes(w, b, c)
	linked(a, b, c)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The blocked list
---------------------------------------------------------------------------

test("crew link 2915: an own Warlock who was summoned, paid nothing and left is not blocked, and is asked the next evening", function()
	local D = "Dee Hart"
	local w, a, b, c, cs = windows({ names = { A, B, C, D }, chars = {
		[A] = { wizard = true, price = 10000, crew = { lock(B) } }, -- (once drove with one of them)
		[B] = { wizard = true, price = 10000, crew = { lock(A), lock(C), lock(D) } },
		[C] = { wizard = true, price = 10000, captain = B, crew = { lock(B), lock(D) } },
		[D] = { wizard = true, price = 10000, captain = B, crew = { lock(B), lock(C) } } } })
	b.W.Drive.RemoveCrew(A)
	w:advance(2)
	-- (A came as a rider, was summoned and stands there without having paid: what the queue hands to the block list)
	local rider = { key = key(A), name = A, state = "arrived", tries = 1, price = 10000, caster = key(B), at = b.env.GetTime() }
	local heard = {}
	b.W.Listen("DRIVE_ALERT", function(t) heard[#heard + 1] = tostring(t) end)
	b.W.Drive.NonPayer(rider)
	w:advance(5)
	eq(blocked(b, A), nil, "not blocked at the driver")
	eq(#b.W.Drive.LeftUnpaidList(), 1, "the unpaid row: the driver decides")
	has(table.concat(heard, "|"), "left without paying 1g")
	-- (the driver's own click on Block there counts, and holds against an offer)
	b.W.Drive.BlockLeftUnpaid(key(A))
	ok(blocked(b, A), "the driver's own click")
	eq(b.W.Drive.BlockedMayAsk(key(A)), false, "blocked by hand: not heard")
	b.W.Drive.Unblacklist(A)
	w:advance(3)
	eq(blocked(c, A), nil, "nor at the crew")
	-- (a word from an older window of the crew blocks nobody who was in this player's crew)
	local why = b.W.Drive.NONPAY_REASON .. " (1g)"
	b.W.Drive.Blacklist(A, why, true)
	eq(blocked(b, A), nil, "nor by an older window's word")
	local stranger = { key = key("Sam Stone"), name = "Sam Stone", state = "arrived", tries = 1, price = 10000, caster = key(B), at = b.env.GetTime() }
	b.W.Drive.NonPayer(stranger)
	ok(blocked(b, "Sam Stone"), "a stranger who does the same is blocked, as before")
	for _, x in ipairs(cs) do x.env.SlashCmdList.WUBER("drive team leave") w:advance(1) end
	ask(w, a, B, C)
	yes(w, b, c)
	linked(a, b, c)
	T.clean(w)
end)

test("crew link 2915: blocked by Wuber itself in an older version: the card comes, says so, and Yes takes them off the list", function()
	local drive = function() return { drive = { blocklist = { [key(A)] = { reason = "you left without paying last time (1g)", at = os.time(), name = A } } } } end
	local w, a, b, c = windows({ db = { [B] = drive(), [C] = drive() } })
	ask(w, a, B, C)
	for _, x in ipairs({ b, c }) do
		local f = card(x)
		ok(f, "a card at " .. x.player.name)
		has(f.text:GetText(), "Yes unblocks them.")
		has(f.text:GetText(), "invites are accepted for you")
	end
	yes(w, b, c)
	linked(a, b, c)
	eq(blocked(b, A), nil) eq(blocked(c, A), nil)
	b = w:reload(b) w:advance(8)
	eq(blocked(b, A), nil, "and stays off it")
	linked(a, b, c)
	T.clean(w)
end)

test("crew link 2915: No on that card leaves the block, and a player blocked by hand stays unheard", function()
	local w, a, b, c = windows({ db = {
		[B] = { drive = { blocklist = { [key(A)] = { reason = "you left without paying last time", at = os.time(), name = A } } } },
		[C] = { drive = { blocklist = { [key(A)] = { reason = "rude", at = os.time(), name = A } } } } } })
	ask(w, a, B, C)
	eq(card(c), nil, "blocked by hand, never in a crew: no card")
	ok(blocked(c, A), "and the block stands")
	ok(card(b), "blocked by Wuber: a card")
	b:clickOn(card(b).no)
	w:advance(3)
	ok(blocked(b, A), "No changes nothing")
	eq(captain(b), "")
	eq(said(a, B), "no")
	-- (somebody who is no old crew member is not heard again after the No)
	for _ = 1, 4 do a.W.Drive.OfferCrew(B) w:advance(61) eq(card(b), nil, "one No is enough") end
	T.clean(w)
end)

test("crew link 2915: an old crew member blocked by hand stays unheard, also after a /reload", function()
	local w, a, b = windows({ names = { A, B }, db = { [B] = { drive = { mates = { [key(A)] = "out" },
		blocklist = { [key(A)] = { reason = "rude", at = os.time(), name = A } } } } } })
	for i = 1, 6 do
		if i == 4 then b = w:reload(b) w:advance(8) end
		a.W.Drive.OfferCrew(B)
		w:advance(61)
		eq(card(b), nil, "no card, " .. i)
	end
	ok(blocked(b, A), "and the block stands")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The question is never lost
---------------------------------------------------------------------------

test("crew link 2915: the question stands until it is answered, for as long as the offer lasts", function()
	local w, a, b, c = windows()
	ask(w, a, B)
	w:advance(200)
	ok(card(b), "after more than three minutes")
	yes(w, b)
	eq(captain(b), A) eq(crewOf(a), B)
	ask(w, a, C)
	w:advance(330)
	eq(card(c), nil, "gone once the offer is over")
	eq(next(c.W.Drive.pendingOffers), nil)
	T.clean(w)
end)

test("crew link 2915: a /reload in the asked window, or in the asking one, loses neither the question nor the Yes", function()
	local w, a, b, c = windows()
	ask(w, a, B, C)
	b = w:reload(b, { gap = 6 })
	w:advance(8)
	ok(card(b), "the card is back at the window that did a /reload")
	a = w:reload(a, { gap = 6 })
	w:advance(8)
	yes(w, b, c)
	linked(a, b, c)
	T.clean(w)
end)

for _, up in ipairs({ "WuberTipCard" }) do
	test("crew link 2915: another card of ours that is left open does not hold the question back (" .. up .. ")", function()
		local w, a, b = windows()
		local f = b.env.CreateFrame("Frame", up, b.env.UIParent)
		f:SetSize(200, 90) f:SetPoint("TOP", b.env.UIParent, "TOP", 0, -130) f:Show()
		ask(w, a, B)
		local k = card(b)
		ok(k, "the card is there")
		local x, y = H.rect(k), H.rect(f)
		ok(x.l >= y.l + y.w or y.l >= x.l + x.w or x.b >= y.b + y.h or y.b >= x.b + x.h, "and beside it, not on it")
		yes(w, b)
		eq(captain(b), A)
		T.clean(w)
	end)
end

test("crew link 2915: asked again within the minute the same card stays; after a No the new one waits out the minute", function()
	local w, a, b = windows()
	ask(w, a, B)
	w:advance(20)
	ask(w, a, B)
	ok(card(b), "still there")
	b:clickOn(card(b).no)
	w:advance(3)
	eq(said(a, B), "no")
	ask(w, a, B)
	eq(card(b), nil, "not at once: one new card a minute")
	w:advance(60)
	ok(card(b), "but it comes")
	yes(w, b)
	eq(captain(b), A)
	T.clean(w)
end)

test("crew link 2915: two of them ask the third: after a No to the one the other's card comes", function()
	local w, a, b, c = windows()
	ask(w, a, C)
	ask(w, b, C)
	eq(card(c).from, B)
	c:clickOn(card(c).no)
	w:advance(4)
	ok(card(c), "the other question")
	eq(card(c).from, A)
	yes(w, c)
	eq(captain(c), A)
	T.clean(w)
end)

test("crew link 2915: an offer the game did not send is sent again; one that never goes is said, not waited for", function()
	local w, a, b = windows()
	local api = a.env.C_ChatInfo
	local send, left, seen = api.SendAddonMessage, 1, 0
	api.SendAddonMessage = function(prefix, text, how, target)
		if prefix == "WUBERT" and how == "WHISPER" and left > 0 then left, seen = left - 1, seen + 1 return H.SEND_RESULT.GeneralError or 9 end
		return send(prefix, text, how, target)
	end
	ask(w, a, B)
	eq(seen, 1)
	ok(card(b), "the second try got there")
	left = 99
	ask(w, a, C)
	eq(said(a, C), "waiting")
	local n = #a.chatLines
	w:advance(15)
	eq(said(a, C), nil, "no longer waited for")
	local line = ""
	for i = n + 1, #a.chatLines do line = line .. a.chatLines[i] end
	has(line, "Couldn't send the offer to " .. C)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Only a window that said yes counts
---------------------------------------------------------------------------

test("crew link 2915: somebody on the list whose own window is in no crew, or another one, is 'not linked yet' and asked again with one click", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000, crew = { lock(B), lock(C) }, summoners = { A, B, C } },
		[B] = { wizard = true, price = 10000, crew = { { name = PAT[1], role = "helper", app = false } } },
		[C] = { wizard = true, price = 10000, captain = "Old Captain", crew = { lock("Old Captain") } } } })
	w:advance(30)
	local DR = a.W.Drive
	eq(DR.NotLinked(key(B)), true) eq(DR.NotLinked(key(C)), true)
	eq(DR.CanCast(key(B)), false, "the turn never goes to a window that does not hear")
	local page = crewPage(w, a)
	has(page, "not linked yet")
	has(page, "|Ask again|")
	a:clickText("Ask again") w:advance(2)
	a:clickText("Ask again") w:advance(3)
	yes(w, b, c)
	linked(a, b, c)
	ok(not crewPage(w, a):find("not linked yet", 1, true), "all said yes")
	eq(DR.CanCast(key(B)), true)
	T.clean(w)
end)

test("crew link 2915: the setup's one button asks them too", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000, crew = { lock(B), lock(C) }, summoners = { A, B, C } } } })
	w:advance(30)
	a.W.UI.Toggle(true) w:advance(2)
	a:clickText("Drive") w:advance(1)
	a.W.Driver.ShowScreen("wizard") w:advance(2)
	a:clickText("Start") w:advance(4)
	yes(w, b, c)
	for _, x in ipairs({ b, c }) do -- (the two who click are on the list too: the same click took them)
		eq(captain(x), A)
		eq(a.W.Drive.NotLinked(key(x.player.name)), false)
	end
	T.clean(w)
end)

test("crew link 2915: my crew list was lost, their windows are still in my crew: back on the list by themselves", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000 },
		[B] = { wizard = true, price = 10000, captain = A, crew = { lock(A), lock(C) } },
		[C] = { wizard = true, price = 10000, captain = A, crew = { lock(A), lock(B) } } },
		db = { [A] = { drive = { mates = { [key(B)] = "mine", [key(C)] = "mine" } } } } })
	w:advance(35)
	linked(a, b, c)
	eq(card(b), nil, "no question") eq(card(c), nil)
	T.clean(w)
end)

test("crew link 2915: a window that says it is in my crew and never was, or that I took off my list, does not get into it by its word", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000 },
		[B] = { wizard = true, price = 10000, captain = A, crew = {} },
		[C] = { wizard = true, price = 10000, captain = A, crew = {} } },
		db = { [A] = { drive = { mates = { [key(C)] = "out" } } } } })
	w:advance(35)
	eq(crewOf(a), "", "nobody gets in")
	eq(captain(b), A, "and nobody is put out")
	eq(captain(c), "", "but the one taken off the list, who is told (3.0.0)")
	ask(w, a, B, C)
	eq(card(b), nil, "their window has said yes already")
	yes(w, c)
	linked(a, b, c)
	-- (taken off the list while their window could not hear it)
	b.W.Drive.LeaveCrew()
	w:advance(5)
	a.W.Drive.RemoveCrew(C)
	w:advance(5)
	c.W.Drive.char().captain = A
	c.W.Drive.Hello(true)
	w:advance(35)
	eq(crewOf(a):find(C, 1, true), nil, "stays off the list")
	-- (another character of this account still has them on its list)
	a.W.db.chars["old alt"] = { wizard = true, captain = "", crew = { lock(C) } }
	a = w:reload(a)
	w:advance(35)
	eq(crewOf(a):find(C, 1, true), nil, "also after a /reload")
	T.clean(w)
end)

test("crew link 2915: two captains, only one lists the other: one window has the button for the rider", function()
	local pat = {}
	for i, n in ipairs(PAT) do pat[i] = { name = n, role = "helper", app = false } end
	local both = { lock(B), pat[1], pat[2] }
	for _, mine in ipairs({ { pat[1], pat[2] }, both, { { name = B, role = "lock", app = false }, pat[1], pat[2] } }) do
		local w, a, b = windows({ names = { A, B }, chars = {
			[A] = { wizard = true, price = 10000, crew = mine, summoners = { A, B } },
			[B] = { wizard = true, price = 10000, crew = { lock(A), pat[1], pat[2] }, summoners = { A, B } } } })
		ok(a.W.Drive.SetOpen(true), "opens")
		w:advance(15)
		w:join(w:player(A), w:player(RIDER))
		w:advance(4)
		-- (3.0.0) both may; whoever casts first has the rider, also where the other one does not list them
		eq(a.W.Drive.Plan().title, "Summon Fay", "the leader's button")
		eq(b.W.Drive.Plan().title, "Summon Fay", "the other one's")
		b.W.Drive.Button.Refresh()
		b:clickOn(b.env.WuberDriveButton)
		w:advance(2)
		ok(a.W.Drive.Plan().title ~= "Summon Fay", "not the same rider twice: " .. tostring(a.W.Drive.Plan().title))
		T.clean(w)
	end
end)

test("crew link 2915: one I added without Wuber keeps the turn: asked in chat, whatever their own window says", function()
	local w, a = windows({ names = { A, B }, chars = {
		[A] = { wizard = true, price = 10000, caster = B, summoners = { B, A }, crew = { { name = B, role = "lock", app = false } } } } })
	a.W.Drive.SetOpt("chooseCaster", true) -- (3.0.0: an order counts only while the driver chooses who summons)
	w:advance(30)
	eq(a.W.Drive.CanCast(key(B)), true)
	eq(select(2, a.W.Drive.MayCast()), key(B), "the driver's order holds")
	T.clean(w)
end)

test("crew link 2915: a raid pick of another captain who lists me summons at once and keeps their own crew", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000, crew = { lock(B) } },
		[B] = { wizard = true, price = 10000, crew = { lock(A), lock(C) } },
		[C] = { wizard = true, price = 10000, captain = B, crew = { lock(B), lock(A) } } } })
	w:advance(30)
	local okO, how = a.W.Drive.OfferCrew(B, "raid")
	eq(okO, true) eq(how, "crew")
	w:advance(5)
	eq(card(b), nil, "no question")
	eq(captain(c), B, "their own crew stands")
	has(crewOf(b), C)
	T.clean(w)
end)

test("crew link 2915: '/wuber drive team leave' takes everybody off the list, not every second one", function()
	local w, a, b, c = windows({ chars = {
		[A] = { wizard = true, price = 10000, crew = { lock(B), lock(C), { name = PAT[1], role = "helper", app = false }, { name = PAT[2], role = "helper", app = false } } },
		[B] = { wizard = true, price = 10000, captain = A, crew = { lock(A), lock(C) } },
		[C] = { wizard = true, price = 10000, captain = A, crew = { lock(A), lock(B) } } } })
	eq(#a.W.Drive.char().crew, 4)
	a.env.SlashCmdList.WUBER("drive team leave")
	w:advance(4)
	eq(crewOf(a), "")
	eq(captain(b), "") eq(captain(c), "")
	T.clean(w)
end)
