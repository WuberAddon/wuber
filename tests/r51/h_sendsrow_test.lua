-- r51 h: R50-04, the row "What Wuber sends" says never in combat, in an instance or during a ride in its tooltip (2.9.15: in
-- a raid group outside one it whispers back as in a party); here each is proved true. Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function openOrgDriver()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open in Orgrimmar")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local n = 0
local function ask(w, faction, DR)
	n = n + 1
	local name = "Hunt Asker" .. string.char(64 + n)
	w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", faction)
	w:advance(1)
	return name
end

local function sent(w, name) return #w:whispersTo(name, "reply") end

-- guard: the base already holds these limits (tests/v24/autoreply_test.lua); this ties them to the row's tooltip words
test("r51 h: the tooltip's never-situations each send nothing, and the open case and a raid group in the open do send", function()
	local w, a, DR, faction = openOrgDriver()
	local tip = w and a.W.Mod("UI.Settings.Rows").SENDING.tip
	ok(tip:find("each person; never in combat, in an instance or during a ride)", 1, true), "the tooltip says when never")
	-- the unchanged neighbouring path: with none of them, the one whisper back does go
	local open = ask(w, faction, DR)
	eq(sent(w, open), 1, "outside those situations the one whisper back is sent")
	-- combat
	w:enterCombat(a)
	eq(sent(w, ask(w, faction, DR)), 0, "nothing in combat")
	w:advance(5)
	w:leaveCombat(a)
	-- instance
	a.player.instance = true
	eq(sent(w, ask(w, faction, DR)), 0, "nothing in an instance")
	w:advance(5)
	a.player.instance = false
	-- raid
	w:addBot("Ora Dunn", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	DR.helpers[key("Ora Dunn")] = true -- (a friend who clicks, no rider)
	w:group({ T.ANITA, "Ora Dunn" })
	w:advance(1)
	a.player.group.raid = true
	eq(sent(w, ask(w, faction, DR)), 1, "the one whisper back in a raid group in the open")
	w:advance(5)
	a.player.group.raid = false
	w:advance(1)
	-- ride in progress
	w:addBot("Leo Marsh", { spot = "Ratchet", acceptsInvites = false, faction = faction })
	w:botWhisper("Leo Marsh", a, "summ to org pls")
	w:advance(3)
	ok(DR.Busy(), "a ride is in progress")
	eq(sent(w, ask(w, faction, DR)), 0, "nothing during a ride")
	w:advance(5)
	T.clean(w)
end)

-- F004 (issue 17): the short line a player reads says "never in combat"; the maintainer approved these exact words.
-- (4.2.1) It names the whisper about a gift ride too: those words are new.
test("r51 h: the short line of 'What Wuber sends' says never in combat, in the approved words", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local text = a.W.Mod("UI.Settings.Rows").SENDING.text
	ok(text:find("never in combat", 1, true), "the short line says never in combat: " .. text)
	eq(text, "Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), one thank-you whisper to your driver after you pay (change or switch off in Settings), and one whisper to a rider when you gift their ride. Every other line waits for your click, unless you switched it on in Messages.")
end)

-- (4.2.1) The tooltip names a third line that goes by itself: the whisper about a gift ride (Drive.AutoLines, DR.TellGift).
-- Here each of its words is proved true. The rest of that whisper: tests/v304/gift_told_test.lua.
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local GIFT_WORDS = "This trip is on me, Dan - nothing to pay. Enjoy!"

-- a driver, and a rider without Wuber who whispered for a ride and is in the group. opts: the driver's settings
local function giftScene(opts)
	local s = G.scene({ guild = false, set = false, opts = opts })
	G.join(s)
	s.w:advance(5)
	return s
end
-- how many whispers about the gift the rider got, and how the last one went ("auto": by itself)
local function gifts(s)
	local count, how = 0, nil
	for _, x in ipairs(s.w:whispersTo(G.DAN)) do if x.text == GIFT_WORDS then count, how = count + 1, x.how end end
	return count, how
end
local function give(s) ok(s.d.W.Driver.GiveRide(G.row(s)), "the driver's click on Gift ride") end
local function done(s)
	eq(#(s.w.violations or {}), 0, "no rule of the game or of Wuber's own is broken: " .. tostring((s.w.violations or {})[1]))
	T.clean(s.w)
end

test("r51 h: the tooltip's gift whisper: one, after the click on Gift ride, and only with whispers on Button", function()
	local s = giftScene()
	local tip = s.d.W.Mod("UI.Settings.Rows").SENDING.tip
	ok(tip:find("one whisper that tells a rider who whispered you that their ride is a gift (after your click on \"Gift ride\", and only with \"How whispers leave\" on Button; never in combat, in a raid or in an instance)", 1, true),
		"the tooltip names the gift whisper")
	eq(s.DR.ChatMode(), "macro", "control: whispers leave by Button, as installed")
	s.w:advance(60)
	eq(gifts(s), 0, "none before the click")
	give(s)
	s.w:advance(6)
	local count, how = gifts(s)
	eq(count, 1, "one whisper after the click") eq(how, "auto", "by itself")
	s.w:advance(120)
	eq(gifts(s), 1, "and no second one")
	done(s)
	for _, mode in ipairs({ "box", "off" }) do
		s = giftScene({ whisperMode = mode })
		give(s)
		s.w:advance(60)
		eq(gifts(s), 0, "nothing by itself with whispers on " .. mode)
		done(s)
	end
end)

test("r51 h: the tooltip's gift whisper: never in combat, in a raid or in an instance", function()
	for _, where in ipairs({ "combat", "raid", "instance" }) do
		local s = giftScene()
		give(s)
		if where == "combat" then s.w:enterCombat(s.d)
		elseif where == "raid" then s.d.player.group.raid = true
		else s.d.player.instance = true end
		s.w:advance(30)
		eq(G.row(s) and G.row(s).gifted, true, "control: the gift stands (" .. where .. ")")
		eq(gifts(s), 0, "nothing by itself: " .. where)
		-- in a raid and in an instance it waits for the driver's click on the big button
		eq(G.owed(s), where == "combat" and "" or "gift", "what the big button has: " .. where)
		if where == "combat" then s.w:leaveCombat(s.d)
		elseif where == "raid" then s.d.player.group.raid = false
		else s.d.player.instance = false end
		s.w:advance(30)
		eq(gifts(s), 1, "control: only that held it back (" .. where .. ")")
		done(s)
	end
end)
