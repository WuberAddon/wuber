-- Issue #1131: a Mage's portal and water advert kept showing as a lead and the driver had to block the player.
-- (1) Such adverts ("pay what you feel", "also carry") are no lead at all (Drive.Careful's advert phrases).
-- (2) Any lead can be marked "Oops, false lead" (DR.CanFalseLead, DR.MarkFalseLead): the lead goes and the same words
-- from the same player are no lead again in this session (public chat and crew-relayed lines), with no hold, no sorry
-- whisper and no wrong-invite record; their other words still are. (3) The bug report lists false leads, no names.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, MAGE, OTHER = "Ana Smith", "Mira Frost", "Olly Reed"
local ADVERT = "Pay what you feel PORT TO UC AND TB! I ALSO CARRY DA GOOD GOOD WATER!"
local VAGUE = "anyone summon uc" -- a lead: not clear enough to invite by itself
local REAL = "can someone summon me to undercity" -- a clear request

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function setup()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:addBot(MAGE, { spot = "Orgrimmar", class = "MAGE", acceptsInvites = false })
	w:addBot(OTHER, { spot = "Orgrimmar", class = "ROGUE", acceptsInvites = false })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic, DR.opts().answerPortals = true, true, true, true
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	return w, a, DR
end

local seq = 0
local function say(w, a, text, name)
	seq = seq + 1
	a:fire("CHAT_MSG_CHANNEL", text, name or MAGE, "", "Trade - City", "", "", 0, 2, "Trade", 0, seq, "Player-1-" .. key(name or MAGE):gsub(" ", ""))
	w:advance(3)
end

local function invitesTo(w, name)
	local n = 0
	for _, i in ipairs(w.invites) do if key(i.to) == key(name) then n = n + 1 end end
	return n
end

local function row(DR, name) return DR.customers[key(name)] end

-- the lead is made, then marked false
local function falseLead(w, a, DR)
	say(w, a, VAGUE)
	local c = row(DR, MAGE)
	eq(c and c.state, "lead", "control: the vague line is a lead")
	eq(DR.CanOops(c), false, "a lead offers no wrong-invite Oops (nobody was invited)")
	eq(DR.CanFalseLead(c), true, "a lead offers Oops, false lead")
	eq(DR.MarkFalseLead(c), true, "marked")
	w:advance(3)
	return c
end

test("1131: a Mage's pay-what-you-feel portal and water advert is no lead", function()
	local w, a, DR = setup()
	for _, line in ipairs({ ADVERT, "port to UC and TB, pay what you feel", "Ports to UC/TB, PWYW", "portals to UC! also carry water" }) do
		eq((DR.Careful(line, "public", MAGE)), "ignore", "Careful ignores: " .. line)
		say(w, a, line)
		eq(row(DR, MAGE), nil, "not listed: " .. line)
	end
	eq(invitesTo(w, MAGE), 0, "never invited")
	eq(#w:whispersTo(MAGE), 0, "never whispered")
	T.clean(w)
end)

test("1131: real requests still become leads or invites", function()
	local w, a, DR = setup()
	for _, line in ipairs({ REAL, "LF port to UC pls", "WTB portal to UC", "port to UC pls" }) do
		say(w, a, line, OTHER)
		local c = row(DR, OTHER)
		ok(c and c.state ~= "lead", "a clear request is served: " .. line)
		if c then DR.Remove(c, "drop") end
		w:advance(200)
	end
	say(w, a, VAGUE, OTHER)
	eq(row(DR, OTHER) and row(DR, OTHER).state, "lead", "a vague ask is still a lead")
	T.clean(w)
end)

test("1131: Oops, false lead dismisses the lead and hides the same words for the session, nothing else", function()
	local w, a, DR = setup()
	local before = DR.db.oops and DR.db.oops.log and #DR.db.oops.log or 0
	falseLead(w, a, DR)
	eq(row(DR, MAGE), nil, "the lead is gone")
	eq(#w:whispersTo(MAGE), 0, "no sorry whisper")
	eq(DR.ServeHold(MAGE), nil, "no hold on the player")
	eq(DR.db.oops and DR.db.oops.log and #DR.db.oops.log or 0, before, "no wrong-invite record")
	eq(DR.db.oops and DR.db.oops.players and DR.db.oops.players[key(MAGE)], nil, "the player is not marked wrong")
	ok(DR.FalseLead(MAGE, VAGUE), "the words are a false lead")
	say(w, a, VAGUE)
	say(w, a, "Anyone summon UC")
	eq(row(DR, MAGE), nil, "the same words (any case) are no lead again")
	eq(DR.CanFalseLead({ state = "lead", msg = VAGUE, name = MAGE, oops = true }), false, "a row already marked is not offered again")
	eq(DR.MarkFalseLead({ state = "queued", msg = VAGUE, name = MAGE }), false, "a rider is no lead")
	T.clean(w)
end)

test("1131: after a false lead the player can still ask for a ride, and others' same words are still leads", function()
	local w, a, DR = setup()
	falseLead(w, a, DR)
	say(w, a, VAGUE, OTHER)
	eq(row(DR, OTHER) and row(DR, OTHER).state, "lead", "another player's same words are still a lead")
	say(w, a, REAL)
	local c = row(DR, MAGE)
	ok(c and c.state ~= "lead", "a real request from the same player is served")
	eq(invitesTo(w, MAGE), 1, "and invited")
	T.clean(w)
end)

test("1131: a false lead is never saved (session only)", function()
	local w, a, DR = setup()
	say(w, a, VAGUE)
	local c = row(DR, MAGE)
	eq(c and c.state, "lead", "control: a lead")
	local function paths()
		local out = {}
		local function find(t, seen, path)
			if type(t) ~= "table" or seen[t] then return end
			seen[t] = true
			for k, v in pairs(t) do
				if (type(k) == "string" and k:lower():find("anyone summon uc", 1, true))
					or (type(v) == "string" and v:lower():find("anyone summon uc", 1, true)) then out[#out + 1] = path .. "." .. tostring(k) end
				find(v, seen, path .. "." .. tostring(k))
			end
		end
		find(a.W.db, {}, "db")
		table.sort(out)
		return table.concat(out, " ")
	end
	local before = paths()
	eq(DR.MarkFalseLead(c), true, "marked")
	w:advance(3)
	eq(paths(), before, "marking it saves the words nowhere new (the lead log kept them before, as for any lead)")
	eq(DR.db.oops and DR.db.oops.lines and DR.db.oops.lines[DR.Norm(VAGUE)], nil, "not a wrong-invite line either")
	T.clean(w)
end)

test("1131: a crew-relayed line marked a false lead is not listed again; other words are", function()
	local w, a, DR = setup()
	falseLead(w, a, DR)
	local saved = {}
	local function stub(t, k, v) saved[#saved + 1] = { t, k, t[k] } t[k] = v end
	local yes = function() return true end
	stub(a.W, "InGroup", yes)
	for _, k in ipairs({ "IsLeader", "TrustKey", "BookShareOn", "BookOwn", "IsOpen" }) do stub(DR, k, yes) end
	stub(DR, "Role", function() return "driver" end)
	eq(DR.Heard("bob helper", MAGE, "l", VAGUE), false, "the same words relayed by a crew window: no lead")
	eq(row(DR, MAGE), nil, "not listed")
	eq(DR.Heard("bob helper", MAGE, "l", "summon to UC?"), true, "other words relayed: listed")
	eq(row(DR, MAGE) and row(DR, MAGE).state, "lead", "a lead")
	for i = #saved, 1, -1 do saved[i][1][saved[i][2]] = saved[i][3] end
	T.clean(w)
end)

test("1131: the bug report counts false leads, and has neither their words nor a name", function()
	local w, a, DR = setup()
	say(w, a, "Mira Frost summon to UC?")
	local c = row(DR, MAGE)
	eq(c and c.state, "lead", "control: a lead")
	eq(DR.MarkFalseLead(c), true, "marked")
	local text = a.W.UI.Bug.Report("x")
	ok(text:find("(words of the chat): 1 false leads", 1, true), "the report counts them")
	ok(not text:find("summon to UC?", 1, true), "(3.0.0) no words of the chat in it")
	ok(not text:find("Mira", 1, true), "and no player name")
	T.clean(w)
end)

test("1131: the row menu offers Oops, false lead on a lead, and the choice dismisses it", function()
	local w, a, DR = setup()
	say(w, a, VAGUE)
	local W = a.W
	local D = W.Driver
	W.UI.ShowDrive("console")
	w:advance(2)
	D.RefreshNow()
	local r
	for _, x in ipairs(D.ui.console.rows) do if x:IsShown() and x.c and x.c.key == key(MAGE) then r = x end end
	ok(r, "the lead has a row")
	a:clickOn(r.more)
	w:advance(1.5)
	local items = D.ui.sheets.menu.items
	ok(items.falselead:IsShown(), "Oops, false lead is offered")
	eq(items.falselead.label:GetText(), "Oops, false lead", "in these words")
	ok(not (items.oops and items.oops:IsShown()), "the wrong-invite Oops is not")
	a:clickOn(items.falselead)
	w:advance(1.5)
	eq(row(DR, MAGE), nil, "the lead is gone")
	ok(DR.FalseLead(MAGE, VAGUE), "and its words are hidden")
	T.clean(w)
end)

test("1131: with nothing marked, DR.FalseLead does no string work (no garbage per chat line); after a mark it still finds the words", function()
	local w, a, DR = setup()
	local W = a.W
	local norms, keys = 0, 0
	local norm0, key0 = DR.Norm, W.Key
	DR.Norm = function(...) norms = norms + 1 return norm0(...) end
	W.Key = function(...) keys = keys + 1 return key0(...) end
	eq(DR.FalseLead(MAGE, VAGUE), false, "nothing marked: no false lead")
	eq(norms, 0, "nothing marked: DR.Norm is not called")
	eq(keys, 0, "nothing marked: W.Key is not called")
	DR.Norm, W.Key = norm0, key0
	falseLead(w, a, DR)
	DR.Norm = function(...) norms = norms + 1 return norm0(...) end
	eq(DR.FalseLead(MAGE, VAGUE), true, "after a mark: the same words are found")
	ok(norms > 0, "after a mark: the words are read (DR.Norm called)")
	eq(DR.FalseLead(MAGE, REAL), false, "after a mark: other words are not a false lead")
	eq(DR.FalseLead(OTHER, VAGUE), false, "after a mark: another player's same words are not a false lead")
	DR.Norm = norm0
	T.clean(w)
end)

test("1131: on a German client the Oops, false lead line is never cut: its row grows and the rows under it move down", function()
	local plainText = H.textMetrics
	H.textMetrics = dofile("tools/preview/textlayout.lua") -- (the fake game wraps words and says how high they are)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, locale = "deDE", languageOn = true })
	w:addBot(MAGE, { spot = "Orgrimmar", class = "MAGE", acceptsInvites = false })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, true
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	say(w, a, VAGUE)
	local c = row(DR, MAGE)
	eq(c and c.state, "lead", "control: a lead")
	local D = a.W.Driver
	D.OpenMenu(c)
	w:advance(1.5)
	local items = D.ui.sheets.menu.items
	local fl, drop = items.falselead, items.drop
	ok(fl:IsShown() and drop:IsShown(), "both rows shown")
	local sub = fl.sub
	ok(sub:GetText():find("Neuladen", 1, true), "the German words: " .. tostring(sub:GetText()))
	eq(sub:IsTruncated() and true or false, false, "the German line is not cut short")
	local need = a.W.Theme.ParaLines(sub:GetText(), "caption", "regular", sub:GetWidth())
	ok(need >= 3, "the German line needs three lines or more here: " .. need)
	local top, foot = sub:GetTop(), fl:GetBottom()
	ok(top - foot >= a.W.Theme.TextHeight(sub, need) - 1, "the row has room for its lines: " .. (top - foot))
	ok(fl:GetHeight() > 62, "the row is taller than a two-line row: " .. fl:GetHeight())
	ok(drop:GetTop() <= fl:GetBottom(), "the next row starts under it")
	T.clean(w)
	H.textMetrics = plainText
end)
