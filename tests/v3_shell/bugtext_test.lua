-- 3.0.0, UI.BugText and the one way to it: "Bug report". The text's head has the form the page wuber.io/bug reads; it is never too long and its
-- first part is useful by itself; no name, no word of the chat, no code is in it; every call the game refuses is told in plain words first of all;
-- one row in Settings opens it and nothing else that a player can see. Loaded by tests/run.lua with its helper table T.
-- (Which faults it tells: log_faults_test.lua. The log itself: log_test.lua.)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DEE = "Ana Smith", "Bea Jones", "Dee Ward"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function rider(name, opts, world)
	local w = T.newWorld(world)
	local c = T.rider(w, name or ANA, opts)
	T.settle(w)
	return w, c, c.W, c.W.UI
end
local function driver(name, opts)
	local w = T.newWorld()
	local c = T.driver(w, name or ANA, opts)
	T.settle(w)
	return w, c, c.W, c.W.UI
end

---------------------------------------------------------------------------
-- The head, as the page reads it
---------------------------------------------------------------------------

-- What wuber.io/bug does with a text (its service, bugs.js): the title and the version among the first lines, the lines under "Verdict:" up to an
-- empty one. Returns version, verdict lines; nil when it would not take the text.
local function page(text)
	local lines = {}
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
	if lines[1] ~= "Wuber bug report" then return nil, "title: " .. tostring(lines[1]) end
	local version = lines[2]:match("^Wuber v?(%d+%.%d+[%w%.%-]*)$")
	if not version then return nil, "version: " .. lines[2] end
	if lines[3] ~= "Verdict:" then return nil, "verdict: " .. lines[3] end
	local out = {}
	for i = 4, #lines do
		if lines[i] == "" then break end
		out[#out + 1] = lines[i]
	end
	return version, out
end
local function headIs(W, text, what)
	local version, v = page(text)
	ok(version, what .. ": " .. tostring(v))
	eq(version, W.VERSION, what)
	ok(#v >= 1 and #v <= 13, what .. ": verdict lines: " .. #v)
	-- one main cause, at most one thing to do right under it, the further ones after "Also:"
	local also
	for i, line in ipairs(v) do
		ok(#line <= 400, what .. ": " .. line)
		if i == 1 then ok(line:find("^%- %S"), what .. ": the main cause: " .. line)
		elseif line:find("^Do this: %S") then eq(i, 2, what .. ": what to do is the second line")
		elseif line == "Also:" then ok(not also and i <= 3 and v[i + 1], what .. ": " .. line) also = true
		else ok(also and line:find("^%- %S"), what .. ": " .. line) end
	end
	ok(#text < 150000, what .. ": " .. #text .. " characters")
	ok(not text:find("[\128-\255]") and not text:find("[%z\1-\9\11-\31]"), what .. ": plain letters only")
	return v
end

test("bug text: contract (registered, deps, header)", function()
	local W, w = T.contract("UI.BugText", "tests/v3_shell/bugtext_test.lua", {})
	ok(W, "loaded")
	ok(type(W.Mod("UI.BugText").text) == "function" and W.Mod("UI.BugText").TEXT_MAX <= 150000 - 5000, "under what the page takes")
	T.clean(w)
end)

test("bug text: the head has the page's form: a rider, a driver, before the window was ever open, with a full log, with every part broken", function()
	local w, _, W, UI = rider()
	local v = headIs(W, UI.Bug.Report(), "a rider")
	eq(v[1], "- no cause found; read the log below")
	-- as long as it can get: the log full, long words
	for i = 1, 4000 do W.Log("full.row-" .. i % 200, string.rep("word-", 17) .. i % 9, "Somebody Number" .. i % 400, i) if i % 10 == 0 then w:advance(6) end end
	for i = 1, 60 do W.Error("part " .. i, string.rep("a long message ", 40) .. i) end
	headIs(W, UI.Bug.Report(), "a full log")
	W.lastError = nil
	T.clean(w)
	local d
	w, d, W, UI = driver()
	headIs(W, UI.Bug.Report(), "a driver")
	W.Drive.SetOpen(true) w:advance(20)
	headIs(W, UI.Bug.Report(), "an open driver")
	T.clean(w)
	-- a part that breaks leaves its line out; when all of it breaks, the head is still there with the reason
	w, d, W, UI = driver()
	local real = W.Drive.Role
	W.Drive.Role = function() error("no role for Bea-Argent") end
	headIs(W, UI.Bug.Report(), "a broken part")
	W.Drive.Role = real
	local rows = W.Mod("Core.Log").rows
	W.Mod("Core.Log").rows = function() error("no rows at all") end
	local text = UI.Bug.Report()
	headIs(W, text, "no log")
	ok(text:find("(the log could not be read: ", 1, true) and text:find("no rows at all", 1, true) and text:find("\nRole: driver", 1, true), "the rest still stands: " .. text:sub(1, 2000))
	W.Mod("Core.Log").rows = rows
	-- without the part that hides names nothing is told but that
	local hide = W.NameScrubber
	W.NameScrubber = function() error("no names of Bea Jones") end
	text = UI.Bug.Report()
	v = headIs(W, text, "no way to hide names")
	ok(v[1]:find("the report itself could not be made", 1, true) and not text:find("Jones", 1, true), v[1])
	W.NameScrubber = hide
	-- an update without a restart: the new file is not known to the game
	W.modules["UI.BugText"] = nil
	v = headIs(W, UI.Bug.Report(), "half an update")
	eq(v[1], "- an update is only half there, the game must be restarted")
	W.lastError = nil
	T.clean(w)
end)

test("bug text: the first 1,900 characters are enough by themselves: verdicts, role, crew, messages, channel, the last error", function()
	local w = T.newWorld()
	local crew = {}
	for _, n in ipairs({ BEA, DEE, "Fay Storm", "Gus Hill" }) do crew[#crew + 1] = { name = n, role = "lock", app = true } end
	local c = T.driver(w, ANA, { saved = { Wuber = { chars = { [key(ANA)] = { crew = crew, captain = BEA, wizard = true } } } } })
	T.settle(w)
	local W = c.W
	W.db.blockedBuild = { [W.Build()] = { chat = true, invite = true } }
	W.Error("test", "what went wrong")
	local text = W.UI.Bug.Report()
	local first = text:sub(1, 1900)
	for _, part in ipairs({ "\n- chat lines and whispers by itself are switched off", "\n- invites are switched off", "\nRole: ", "\nMessages since login: " }) do
		ok(first:find(part, 1, true), "in the first 1,900: " .. part .. "\n" .. text:sub(1, 3000))
	end
	-- and the order: verdicts, what is so now, the newest of the log, the figures
	local at = 0
	for _, part in ipairs({ "\nVerdict:\n", "\nRole: ", "\nMessages since login: ", "\nChannel: ", "\nError ", "\nMe: ", "\nGame: ", "\nSettings that differ: ", "\nLog (", "\nNetwork figures:" }) do
		local p = text:find(part, 1, true)
		ok(p and p > at, "in order: " .. part)
		at = p
	end
	W.lastError = nil
	T.clean(w)
end)

---------------------------------------------------------------------------
-- What the game refused
---------------------------------------------------------------------------

-- each kind: what the game calls the function; "comm", "bell" and "promote" only while the call runs (it has no name of its own there)
local CALLS = { accept = "AcceptGroup()", decline = "DeclineGroup()", invite = "InviteUnit()", chat = "SendChatMessage()", leave = "LeaveParty()", ["trade-open"] = "InitiateTrade()",
	["trade-close"] = "CloseTrade()", trade = "SetTradeMoney()", promote = "UNKNOWN()", bell = "UNKNOWN()", comm = "UNKNOWN()" }

-- (3.0.0) "dead" had no words of its own: the report said "because dead"
test("bug text: every reason for which driving pauses by itself is said in words, with what to do", function()
	local w, c, W, UI = driver()
	T.goOnline(c)
	for _, why in ipairs({ "crew", "instance", "shards", "flight", "dead", "away" }) do
		W.Drive.AutoPauseReason = function() return why end
		local _, v = page(UI.Bug.Report())
		local line, at
		for i, one in ipairs(v) do if one:find("this window is paused by itself, because", 1, true) then line, at = one, i end end
		ok(line, why .. ": said among the verdicts: " .. table.concat(v, " | "))
		ok(line:find("because %l+ %a+ %a+"), why .. ": a sentence: " .. line)
		if at == 1 then ok(v[2]:find("^Do this: %S"), why .. ": and what to do: " .. tostring(v[2])) end
	end
	T.clean(w)
end)

test("bug text: every kind of call the game refuses: named, while it ran, or a guess; saved or resting; what was skipped since: the first verdict says so", function()
	local seen = 0
	for cap, words in pairs((function() local w, _, W = rider() local t = W.Mod("UI.BugText").REFUSED T.clean(w) return t end)()) do
		seen = seen + 1
		local func = CALLS[cap]
		ok(func, "a kind this test does not know: " .. cap)
		-- the game says no while the call runs
		local w, c, W, UI = rider()
		if cap == "comm" then -- (never saved: from the third refusal on the crew's messages rest for five minutes)
			for _, secs in ipairs({ 6, 31 }) do W.Try(cap, function() c:fire("ADDON_ACTION_BLOCKED", "Wuber", func) end) w:advance(secs) end
		end
		W.Try(cap, function() c:fire("ADDON_ACTION_BLOCKED", "Wuber", func) end)
		ok(W.IsBlocked(cap), "control: " .. cap)
		w:advance(30)
		for _ = 1, 3 do eq(W.Try(cap, function() end), false, "not called any more") end
		w:advance(5)
		local text = UI.Bug.Report()
		local v = headIs(W, text, cap)[1]
		ok(v:find("- " .. words[1] .. " are ", 1, true) == 1 and v:find("refus", 1, true) and v:find("35 s ago", 1, true) and v:find(func, 1, true), v)
		ok(v:find("skipped 3x since", 1, true) and v:find(words[2], 1, true), "what does not happen: " .. v)
		ok(text:find("refused.now " .. cap .. " while-it-ran " .. func, 1, true), "the log has the call: " .. text)
		ok(text:find("refused.skipped " .. cap .. " x3", 1, true), "and what was not done")
		-- the same, but it only rests (another build of Core.Runtime: true and the seconds left)
		local real = W.IsBlocked
		W.IsBlocked = function(k) if k == cap then return true, 100 end return real(k) end
		v = headIs(W, UI.Bug.Report(), cap .. " resting")[1]
		ok(v:find("- " .. words[1] .. " are paused: the game refused one 35 s ago", 1, true) == 1 and v:find("tried again in 100 s", 1, true), v)
		W.IsBlocked = real
		T.clean(w)
		-- named by itself, after the call
		if func ~= "UNKNOWN()" then
			w, c, W, UI = rider()
			c:fire("ADDON_ACTION_FORBIDDEN", "Wuber", func)
			ok(UI.Bug.Report():find("refused.now " .. cap .. " named " .. func, 1, true), cap .. ": named")
			T.clean(w)
		end
	end
	eq(seen, 11, "kinds")
end)

test("bug text: a refusal that names nothing is said to be a guess; one of another addon is none of ours; one that is cleared is gone", function()
	local w, c, W, UI = rider()
	W.Try("chat", function() end)
	c:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()")
	local v = headIs(W, UI.Bug.Report(), "a guess")[1]
	ok(v:find("chat lines and whispers by itself are ", 1, true) and v:find("it is a guess that it was these: the game did not name what it refused", 1, true), v)
	W.RetryBlocked()
	w:advance(1)
	local text = UI.Bug.Report()
	eq(headIs(W, text, "cleared")[1], "- no cause found; read the log below")
	ok(text:find("refused.cleared try-again", 1, true), "the log has that too")
	c:fire("ADDON_ACTION_BLOCKED", "SomeOtherAddon", "InviteUnit()")
	eq(headIs(W, UI.Bug.Report(), "another addon's")[1], "- no cause found; read the log below")
	W.lastError = nil
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Safe to paste anywhere
---------------------------------------------------------------------------

test("bug text: no player's name, no word anybody wrote, no guild, no code: with special letters, two-word names and names that are words", function()
	local others = { "\195\137lan M\195\188ller", "\195\152rjan Dahl", "Z\195\182 Wei\195\159", "Bea Jones", "Rider Open", "Mc'Tavish Oru", "Xu Li" }
	local w = T.newWorld()
	local d = T.driver(w, "J\195\182rg \195\133kesson", { spot = "Ratchet" })
	d.env.GetGuildInfo = function() return "Knights Of Zebrafish", "Officer", 1 end
	local peers = {}
	for i, n in ipairs(others) do
		peers[i] = i <= 3 and T.rider(w, n) or T.driver(w, n, { spot = "Ratchet" })
	end
	T.settle(w)
	local W, DR = d.W, d.W.Drive
	local words = { "zebrafish", "aardvark", "tangerine", "marmalade", "platypus", "kumquat", "quokka" }
	-- everything a player can write or be written
	DR.SetOpen(true)
	DR.SetDest("the aardvark tree")
	pcall(DR.SetService, "Tangerine Taxi")
	pcall(DR.SetOpt, "keywords", "marmalade please")
	pcall(DR.SetText, "invite", "platypus %s")
	w:chatFrom(others[1], "WTB summon to Ratchet kumquat", "CHANNEL", "Trade")
	w:chatFrom(others[5], "summon Ratchet quokka pls", "CHANNEL", "Services")
	w:advance(2)
	peers[2].env.SendChatMessage("inv kumquat summon", "WHISPER", nil, d.player.name)
	peers[4].env.SendChatMessage("quokka", "WHISPER", nil, d.player.name)
	w:advance(5)
	DR.Blacklist(others[3], "aardvark reason", true, "2026-12-01")
	W.HideDriver(key(others[4]))
	DR.OfferCrew(others[4])
	DR.OfferCrew(others[6])
	peers[1].W.RequestRide(W.myKey)
	w:advance(20)
	DR.Request(others[2], "whisper", "inv kumquat summon")
	for _, n in ipairs(others) do
		W.Error("ride", "no answer from " .. n .. " (" .. n .. "-Argentdawn): marmelade")
		W.Log("test.who", "why", n, n) -- (a careless caller: the value is no place for a name)
	end
	w:advance(30)
	for i, c in ipairs({ d, unpack(peers) }) do
		local text = c.W.UI.Bug.Report()
		headIs(c.W, text, "window " .. i)
		local low = " " .. text:lower():gsub("[^%w]+", " ") .. " "
		for _, word in ipairs(words) do ok(not text:lower():find(word, 1, true), "window " .. i .. " has the word " .. word .. "\n" .. text) end
		for _, n in ipairs({ "J\195\182rg \195\133kesson", unpack(others) }) do
			for part in n:gmatch("%S+") do
				-- (Rider, Open: words the text has anyway; both together would be the name. Xu, Li: too short to look for alone.)
				if part ~= "Rider" and part ~= "Open" and #part > 2 then
					ok(not text:find(part, 1, true), "window " .. i .. " has " .. part .. "\n" .. text)
					local plain = part:gsub("[\128-\255]+", "?")
					ok(not text:find(plain, 1, true), "window " .. i .. " has " .. plain .. " (its letters taken off)\n" .. text)
				end
			end
			ok(not low:find(" " .. n:lower():gsub("[^%w]+", " ") .. " ", 1, true), "window " .. i .. " has " .. n)
		end
		ok(not text:find("Argentdawn", 1, true), "no realm")
		ok(not text:find("|c", 1, true) and not text:find("|H", 1, true), "none of the game's codes")
		c.W.lastError = nil
	end
	T.clean(w, { violations = true })
end)

test("bug text: what Wuber thinks of a player is never said: a driver it does not show is \"not-shown-here\", without a name or a reason", function()
	local w, _, W, UI = rider()
	local real = W.IsHidden
	W.IsHidden = function(k) return k == "gus hill" or real(k) end
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "H", W.VERSION, "", "0", "0", "", "1" }
	w:inject("Gus Hill", "D~1~" .. table.concat(f, "~"), "CHANNEL", nil, "WUBER", W.CHANNEL)
	w:advance(3)
	W.IsHidden = real
	local text = UI.Bug.Report()
	local line = text:match("[^\n]*driver%.left%-out[^\n]*")
	ok(line, "control: it is told that one is left out:\n" .. text)
	eq(line:match("driver%.left%-out (.*)$"), "not-shown-here")
	for _, word in ipairs({ "suspect", "trust", "fake", "cheat", "proof", "badge", "rank", "VIG", "VIP" }) do ok(not text:lower():find(word:lower(), 1, true), "no word of " .. word .. "\n" .. text) end
	T.clean(w)
end)

test("bug text: the windows of one crew give the crew the same numbers, whoever makes the report", function()
	local w = T.newWorld()
	local names, cl = { ANA, BEA, DEE }, {}
	for _, n in ipairs(names) do
		local mates = {}
		for _, m in ipairs(names) do if m ~= n then mates[#mates + 1] = { name = m, role = "lock", app = true } end end
		cl[n] = T.driver(w, n, { saved = { Wuber = { chars = { [key(n)] = { crew = mates, captain = n ~= BEA and BEA or "", wizard = true } } } } })
	end
	w:group({ BEA, ANA, DEE })
	w:advance(30)
	local want = { [BEA] = "crew1", [ANA] = "crew2", [DEE] = "crew3" } -- (the captain, then by name)
	for _, n in ipairs(names) do
		cl[n].W.Log("test.all", "one", ANA) cl[n].W.Log("test.all", "two", BEA) cl[n].W.Log("test.all", "three", DEE)
		local text = cl[n].W.UI.Bug.Report()
		ok(text:find("I am " .. want[n], 1, true), n .. " says which one they are:\n" .. text)
		for why, m in pairs({ one = ANA, two = BEA, three = DEE }) do
			ok(text:find("test.all " .. why .. " " .. (m == n and "me" or want[m]) .. "\n", 1, true), n .. "'s window: " .. m .. " is " .. want[m])
		end
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- One place, one button
---------------------------------------------------------------------------

-- every text of the window that can be seen after a scroll too
local function countAll(c, words)
	local n = 0
	for _, obj in ipairs(c:findText(words, true, true)) do
		local p, up = obj, true
		while p do
			if p.IsShown and not p:IsShown() then up = false break end
			p = p.GetParent and p:GetParent()
		end
		if up then n = n + 1 end
	end
	return n
end

test("bug text: one way in: the first row of Settings, in sight without a scroll, for a rider and a driver, simple and advanced, on the smallest window; no other page has one", function()
	for _, who in ipairs({ { rider, "rider" }, { driver, "driver" } }) do
		for _, advanced in ipairs({ false, true }) do
			local what = who[2] .. (advanced and ", advanced" or ", simple")
			local w, c, W, UI = who[1](ANA, { screenW = 1024, screenH = 600 })
			W.db.coach = true
			W.SetAdvanced(advanced)
			UI.Toggle(true)
			w:advance(8)
			UI.OpenSettings()
			w:advance(1)
			local find = UI.settings.find
			local bug, first = find.bug, nil
			ok(H.visible(bug), what .. ": the row shows")
			-- nothing that can be clicked on the home stands above it, but for the search box
			for _, b in ipairs(c.widgets) do
				if b ~= bug and b.GetObjectType and b:GetObjectType() == "Button" and H.visible(b) and b:GetParent() and b:GetParent():GetParent() == bug:GetParent():GetParent() then
					first = math.max(first or -math.huge, H.rect(b).b + H.rect(b).h)
				end
			end
			ok(first and H.rect(bug).b + H.rect(bug).h > first, what .. ": the first of all rows")
			eq(countAll(c, "Bug report"), 1, what .. ": one row of that name")
			c:clickOn(bug)
			w:advance(2)
			ok(UI.Bug.Shown(), what .. ": a click where it stands opens the sheet")
			UI.Bug.Close(true)
			-- the other pages: Help, every page of Settings, Drive, Trips, Eats, Ride
			local pages = { function() UI.OpenHelp("settings") end }
			for _, s in ipairs({ "window", "riding", "driving", "crew", "messages", "clicks" }) do pages[#pages + 1] = function() pcall(UI.OpenSettings, s) end end
			for _, t in ipairs({ "Ride", "Trips", "Drive", "Eats" }) do pages[#pages + 1] = function() UI.CloseSettings() UI.SelectTab(t) end end
			for i, open in ipairs(pages) do
				open()
				w:advance(1)
				if not H.visible(bug) then
					for _, words in ipairs({ "ug report", "Report a bug", "netreport", "etwork report", "Copy the log", "/wuber improve" }) do
						for _, obj in ipairs(c:findText(words, false, true)) do ok(false, what .. ": page " .. i .. " says: " .. obj:GetText()) end
					end
				end
				if UI.CloseHelp then UI.CloseHelp(true) end
			end
			T.clean(w)
		end
	end
end)

test("bug text: the row and the sheet in all nine languages: the row first and whole, the steps whole, the addresses the same", function()
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local w, c, W, UI = rider(ANA, { locale = loc, languageOn = true, screenW = 1024, screenH = 600 })
		W.db.coach = true
		UI.Toggle(true)
		w:advance(8)
		UI.OpenSettings()
		w:advance(1)
		local bug = UI.settings.find.bug
		ok(H.visible(bug), loc .. ": the row shows without a scroll")
		ok(W.L["Bug report"] ~= "Bug report", loc .. ": translated")
		c:clickOn(bug)
		w:advance(2)
		local f = UI.Bug.frame
		ok(UI.Bug.Shown(), loc .. ": it opens")
		ok(f.step1:GetText():find("^1%.") and f.step1:GetText():find("C", 1, true), loc .. ": " .. f.step1:GetText())
		ok(f.step2:GetText():find("^2%.") and f.step2:GetText():find("wuber.io/bug", 1, true), loc .. ": " .. f.step2:GetText())
		for _, k in ipairs({ "title", "step1", "step2" }) do ok(H.truncation(f[k], true) == nil, loc .. ": " .. k .. " is whole") end
		headIs(W, f.copy:Text(), loc .. " (fixed English)")
		T.clean(w)
	end
end)

test("bug text: the typed commands of before open the same sheet; /wuber drive log says the earnings too", function()
	for _, cmd in ipairs({ "bug", "netreport", "improve", "drive log" }) do
		local w, c, W, UI = driver()
		W.db.coach = true
		c:slash("/wuber " .. cmd)
		w:advance(2)
		ok(UI.Bug.Shown() and H.visible(UI.Bug.frame.copy), "/wuber " .. cmd)
		headIs(W, UI.Bug.frame.copy:Text(), "/wuber " .. cmd)
		T.clean(w)
	end
end)

test("bug text: Ctrl+C is seen while the box has the keyboard: a tick at the first step, gone at the next opening; on a Mac it is Cmd+C", function()
	for _, mac in ipairs({ false, true }) do
		local w, c, _, UI = rider(ANA, {})
		c.env.IsMacClient = function() return mac end
		local held = {}
		c.env.IsControlKeyDown = function() return held.ctrl == true end
		c.env.IsMetaKeyDown = function() return held.cmd == true end
		UI.Bug.Open()
		w:advance(2)
		local f = UI.Bug.frame
		eq(f.step1:GetText(), mac and "1. Press Cmd+C" or "1. Press Ctrl+C")
		local eb = f.copy.edit
		local function press(k) local fn = eb:GetScript("OnKeyDown") if fn then fn(eb, k) end return fn ~= nil end
		ok(press("C"), "it listens")
		ok(not f.tick:IsShown(), "C alone copies nothing")
		held[mac and "ctrl" or "cmd"] = true
		press("C")
		ok(not f.tick:IsShown(), "nor with the other computer's key")
		held[mac and "cmd" or "ctrl"] = true
		press("V")
		ok(not f.tick:IsShown(), "nor another key with it")
		press("C")
		ok(f.tick:IsShown() and H.visible(f.tick), "copied: the tick")
		ok(eb:HasFocus(), "and the box keeps the keyboard")
		UI.Bug.Close(true)
		w:advance(1)
		ok(not press("C"), "closed: it listens no more")
		UI.Bug.Open()
		w:advance(1)
		ok(not f.tick:IsShown(), "a new report: no tick")
		T.clean(w)
	end
end)

test("bug text: a damaged saved entry never kills the report: each of the lists it reads, broken in every way, and the rest still stands", function()
	local w, c, W, UI = driver()
	W.Drive.SetOpen(true) w:advance(10)
	local D, log = W.Drive, W.db.log
	local me = log.chars[W.myKey]
	local build = W.Build()
	local spots = {
		{ log.marks, "invite" }, { log, "marks" }, { log.chars, key("My Other") }, { me, "old" }, { W.db, "findLog" }, { D.db, "paidEarly" }, { D.db, "blocklist" }, { W.db, "hidden" },
		{ W, "errorLog" }, { W, "blockedAt" }, { W, "crumbs" }, { D, "peers" }, { D, "offers" }, { D, "pendingOffers" }, { D, "follows" }, { W, "drivers" }, { W, "ride" }, { W.net, "minutes" }, { W.net, "results" },
	}
	W.db.blockedBuild, W.db.blockedSure = { [build] = { invite = true } }, true
	for i, spot in ipairs(spots) do
		local at, name = spot[1], spot[2]
		local was = at[name]
		for j, junk in ipairs({ "x", 7, true, { true }, { "x" }, { { at = "never", func = {}, n = {} } }, { [key(BEA)] = true }, { [key(BEA)] = { at = {}, state = {}, name = {} } }, { at = "never", n = "x" } }) do
			at[name] = junk
			local good, text = pcall(UI.Bug.Report)
			at[name] = was
			local what = ("%s (%d), damage %d"):format(name, i, j)
			ok(good, what .. ": " .. tostring(text))
			local v = headIs(W, text, what)
			ok(not v[1]:find("could not be made", 1, true), what .. ": " .. v[1])
			for _, part in ipairs({ "\nRole: driver", "\nGame: ", "\nLog (UTC", "\nNetwork figures:" }) do ok(text:find(part, 1, true), what .. ": still there: " .. part) end
			ok(text:find("invites are switched off", 1, true), what .. ": and the verdict: " .. v[1])
		end
	end
	-- a damaged mark in the saved file: the game's next refusal is taken as ever
	log.marks.invite = true
	c:fire("ADDON_ACTION_BLOCKED", "Wuber", "InviteUnit()")
	W.Fire("BLOCKED", "invite", "InviteUnit()")
	ok(type(log.marks.invite) == "table" and log.marks.invite.at, "a whole mark again")
	W.lastError = nil
	T.clean(w)
end)

test("bug text: an error's words lose names cut in two, names Wuber does not hold, folders of the PC, codes and addresses; Wuber's own line of code stays", function()
	local w, _, W, UI = rider()
	W.Log("ride.queued", "whisper", "Zandrilla Quartzworth", 5)
	local DISK = "C" .. ":" -- (made-up folders and ids, in pieces: the check of the public files looks for whole ones)
	-- wherever the cut of a long text falls
	for n = 40, 92 do W.Error("part " .. n, string.rep("y", n) .. (n % 2 == 0 and " Zandrilla Quartzworth said no" or " zandrilla quartzworth said no")) if n % 8 == 0 then w:advance(61) end end
	for _, e in ipairs({ "no answer from Zed Quartz", "x Zed-Quartz y", "name=zed quartz", "attempt to index field 'zed quartz' (a nil value)",
		'Interface/AddOns/Wuber/Net/Rides.lua:12: attempt to index field "Zed Quartz" (a nil value)', "Interface\\AddOns\\Wuber\\Net\\Rides.lua:13: attempt to call a nil value",
		DISK .. "\\Use" .. "rs\\zedq\\Desktop\\x.lua:3: boom", DISK .. "\\Games of Zedq\\World of Warcraft\\Interface\\AddOns\\Wuber\\Drive\\Cast.lua:44: bad argument", "/Use" .. "rs/zedq/Library/x.lua:9: boom",
		-- (folders with a space in them, with either stroke, and codes in small letters)
		DISK .. "/Use" .. "rs/Zedq Bramblewick/Desktop/y.lua:4: boom", DISK .. "\\Use" .. "rs\\zedq van bramblewick\\y.lua:5: boom", "can't open " .. DISK .. "/Games/Zedq Bramblewick/x y/save.lua", "/Use" .. "rs/zedq bramblewick/Library/x.lua:9: boom",
		"code abcd-1234-efgh is wrong", "code abcd-efgh-ijkl", "code abcd-1234", "/wuber vig wxyz-1234-abcd",
		"|cff00ff00/wuber vig ABCD-1234-EFGH|r", "the code ABCD-1234-EFGH is wrong", "key 8f3a99c04be17d2265aa was not taken", "see https://example.com/zedq now", "mail zedq@example.com", "unit Player" .. "-5807-0A1B2C3D is gone",
		"Interface/AddOns/Wuber/Net/Reach.lua:7: no way to Thunder Bluff" }) do
		W.Error("test", e) w:advance(61)
	end
	local text = UI.Bug.Report()
	local low = text:lower()
	for _, word in ipairs({ "zandrilla", "quartz", "zed", "abcd", "efgh", "8f3a99", "example.com", "0a1b2c3d", "desktop", "games of", "bramblewick", "wxyz", "save.lua" }) do
		local at = low:find(word, 1, true)
		ok(not at, word .. " is in it: " .. text:sub(math.max(1, (at or 1) - 80), (at or 1) + 80))
	end
	for _, word in ipairs({ "error Net/Rides.lua:12", "error Net/Rides.lua:13", "error Drive/Cast.lua:44", "attempt to call a nil value", "error Net/Reach.lua:7", "no way to Thunder Bluff", "can't open <path>", "error y.lua:4", "error y.lua:5" }) do
		ok(text:find(word, 1, true), "still told: " .. word)
	end
	W.lastError = nil
	T.clean(w)
end)
