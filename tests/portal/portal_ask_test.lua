-- Portal requests (#209): public mage portal asks answered with one whisper and, with invites on, a group invite.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

local function openDriver(spot, who)
	local w = T.newWorld()
	local a = T.driver(w, who or T.ANITA, { spot = spot or "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open in " .. (spot or "Orgrimmar"))
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function sayInTrade(w, faction, name, text, wait)
	if wait then w:advance(8) end
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

test("portal 1: defaults (answerPortals true, saved false stays false, autoPublic false)", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	eq(DR.OPT_DEFAULTS.answerPortals, true, "answerPortals default is true")
	eq(DR.opts().answerPortals, true, "answerPortals is true when nothing is saved")
	eq(DR.OPT_DEFAULTS.autoPublic, false, "autoPublic default is still false")
	eq(DR.opts().autoPublic, false, "Invite public chat riders is false by default")

	a.env.WuberDB.drive.opts.answerPortals = false
	DR.InitDB()
	eq(DR.opts().answerPortals, false, "saved false stays false")
	T.clean(w)
end)

test("portal 2: Orgrimmar driver with autoPublic on invites and whispers invite text for UC to OG", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = true
	local reqCalls = 0
	local origReq = DR.Request
	DR.Request = function(...)
		reqCalls = reqCalls + 1
		return origReq(...)
	end
	sayInTrade(w, faction, "Dan Portal", "WTB portal UC to OG")
	DR.Request = origReq
	eq(reqCalls, 1, "portal invite goes through the existing DR.Request call site")
	eq(invitesTo(w, "Dan Portal"), 1, "asker invited once")
	local replies = w:whispersTo("Dan Portal", "reply")
	eq(#replies, 1, "one whisper sent")
	eq(
		replies[1] and replies[1].text,
		"No portal here, but I can summon you to Orgrimmar. I've sent you a group invite: accept it, then accept the summon.",
		"exact invite-sent portal whisper text"
	)
	local c = DR.customers[key("Dan Portal")]
	ok(c ~= nil and c.portalAsk == "Orgrimmar", "asker has portalAsk Orgrimmar")
	T.clean(w)
end)

test("portal 2b: when invite is held back by a limit, second whisper text is sent", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = true
	DR.opts().inviteCap = 1
	-- Use up the 1-invite-per-minute cap, then remove the customer so the driver is not busy
	sayInTrade(w, faction, "Cap Filler", "WTB summon to Org")
	eq(invitesTo(w, "Cap Filler"), 1, "cap filler invited")
	DR.Remove(DR.customers[key("Cap Filler")])
	w:advance(8)
	sayInTrade(w, faction, "Dan Held", "WTB portal UC to OG")
	eq(invitesTo(w, "Dan Held"), 0, "no invite when held back by inviteCap")
	local replies = w:whispersTo("Dan Held", "reply")
	eq(#replies, 1, "one whisper sent")
	eq(
		replies[1] and replies[1].text,
		"No portal here, but I can summon you to Orgrimmar. Whisper me to be invited, then accept the summon.",
		"second whisper text when invite is held back"
	)
	T.clean(w)
end)

test("portal 3: Orgrimmar driver with autoPublic off whispers second text and does not invite", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = false
	sayInTrade(w, faction, "Eve Portal", "WTB portal UC to OG")
	eq(invitesTo(w, "Eve Portal"), 0, "no invite when autoPublic is off")
	local replies = w:whispersTo("Eve Portal", "reply")
	eq(#replies, 1, "one whisper sent")
	eq(
		replies[1] and replies[1].text,
		"No portal here, but I can summon you to Orgrimmar. Whisper me to be invited, then accept the summon.",
		"exact non-invite portal whisper text"
	)
	local c = DR.customers[key("Eve Portal")]
	ok(c ~= nil and c.state == "lead" and c.portalAsk == "Orgrimmar", "asker listed as lead with portalAsk Orgrimmar")
	T.clean(w)
end)

test("portal 4: Undercity driver ignores WTB portal UC to OG", function()
	local w, a, DR, faction = openDriver("Undercity")
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Fay Portal", "WTB portal UC to OG")
	eq(#w:whispersTo("Fay Portal", "reply"), 0, "no whisper")
	eq(invitesTo(w, "Fay Portal"), 0, "no invite")
	eq(DR.customers[key("Fay Portal")], nil, "not listed")
	T.clean(w)
end)

test("portal 5: Undercity driver answers and invites portal from Org to UC", function()
	local w, a, DR, faction = openDriver("Undercity")
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Gil Portal", "portal from Org to UC")
	eq(invitesTo(w, "Gil Portal"), 1, "invited when autoPublic is on")
	local replies = w:whispersTo("Gil Portal", "reply")
	eq(#replies, 1, "one whisper sent")
	eq(
		replies[1] and replies[1].text,
		"No portal here, but I can summon you to Undercity. I've sent you a group invite: accept it, then accept the summon.",
		"exact Undercity invite whisper"
	)
	ok(DR.customers[key("Gil Portal")] ~= nil, "listed")
	T.clean(w)
end)

test("portal 6: Orgrimmar driver answers WTB tp to Org and anyone tp to org?", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Hal Tp", "WTB tp to Org")
	eq(#w:whispersTo("Hal Tp", "reply"), 1, "WTB tp to Org gets one whisper")
	eq(invitesTo(w, "Hal Tp"), 1, "WTB tp to Org invited with autoPublic on")
	DR.Remove(DR.customers[key("Hal Tp")])
	sayInTrade(w, faction, "Ida Tp", "anyone tp to org?", true)
	eq(#w:whispersTo("Ida Tp", "reply"), 1, "anyone tp to org? gets one whisper 8s later")
	eq(invitesTo(w, "Ida Tp"), 1, "anyone tp to org? invited with autoPublic on")
	T.clean(w)
end)

test("portal 7: both whisper texts are clean, <=255 bytes, and exact", function()
	local w, a, DR = openDriver("Orgrimmar")
	ok(type(DR.PortalReplyText) == "function", "DR.PortalReplyText exists")
	if type(DR.PortalReplyText) == "function" then
		for _, invited in ipairs({ true, false }) do
			local txt = DR.PortalReplyText("Orgrimmar", invited)
			ok(type(txt) == "string" and #txt <= 255, "text <= 255 bytes")
			ok(not txt:find("WTB", 1, true), "no WTB")
			ok(not txt:find("%d"), "no digit")
			ok(not txt:find("|", 1, true), "no pipe")
			ok(not txt:lower():find("mage", 1, true), "no mage")
			ok(not txt:lower():find(" %d+[gs] "), "no money token")
		end
		eq(
			DR.PortalReplyText("Orgrimmar", true),
			"No portal here, but I can summon you to Orgrimmar. I've sent you a group invite: accept it, then accept the summon."
		)
		eq(
			DR.PortalReplyText("Orgrimmar", false),
			"No portal here, but I can summon you to Orgrimmar. Whisper me to be invited, then accept the summon."
		)
	end
	T.clean(w)
end)

test("portal 8: Thunder Bluff driver does not whisper for two destinations", function()
	local w, a, DR, faction = openDriver("Thunder Bluff")
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Jon Two", "WTB portal UC or OG")
	eq(#w:whispersTo("Jon Two", "reply"), 0, "no whisper for UC or OG")
	sayInTrade(w, faction, "Kay Two", "WTB port to Thunderbluff and org")
	eq(#w:whispersTo("Kay Two", "reply"), 0, "no whisper for Thunderbluff and org")
	T.clean(w)
end)

test("portal 9: port wine, 5g price, port of booty bay get no whisper and port wine is not a lead", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Leo Wine", "WTB port wine")
	eq(#w:whispersTo("Leo Wine", "reply"), 0, "no whisper for WTB port wine")
	eq(DR.customers[key("Leo Wine")], nil, "WTB port wine is not a lead")

	sayInTrade(w, faction, "Mia Fee", "LF mage port org 5g")
	eq(#w:whispersTo("Mia Fee", "reply"), 0, "no whisper for LF mage port org 5g")

	sayInTrade(w, faction, "Ned Bay", "port of booty bay")
	eq(#w:whispersTo("Ned Bay", "reply"), 0, "no whisper for port of booty bay")
	T.clean(w)
end)

test("portal 10: answerPortals on with autoReply off sends no whisper and no invite", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().answerPortals = true
	DR.opts().autoReply = false
	DR.opts().autoPublic = true
	sayInTrade(w, faction, "Ora Off", "WTB portal to Org")
	eq(#w:whispersTo("Ora Off", "reply"), 0, "no whisper when autoReply is off")
	eq(invitesTo(w, "Ora Off"), 0, "no invite when autoReply is off")
	T.clean(w)
end)

test("portal 11: shared 1-hour per-person limit with summon and 10/hour portal cap", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	sayInTrade(w, faction, "Pat Shared", "WTB summon to Org")
	eq(#w:whispersTo("Pat Shared", "reply"), 1, "summon ask gets 1 whisper")
	w:advance(600)
	sayInTrade(w, faction, "Pat Shared", "WTB portal to Org")
	eq(#w:whispersTo("Pat Shared", "reply"), 1, "portal ask 10 min later gets no second whisper")

	local askers = {
		"Portal One", "Portal Two", "Portal Three", "Portal Four", "Portal Five",
		"Portal Six", "Portal Seven", "Portal Eight", "Portal Nine", "Portal Ten", "Portal Eleven",
	}
	local totalPortal = 0
	for _, who in ipairs(askers) do
		sayInTrade(w, faction, who, "WTB portal to Org", true)
		totalPortal = totalPortal + #w:whispersTo(who, "reply")
	end
	eq(totalPortal, 10, "at most 10 portal replies in an hour across 11 askers")
	T.clean(w)
end)

test("portal 12: Settings row Also answer portal requests is on and greyed when autoReply is off", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	local st = d.W.UI.settings
	local sw = st.controls["drive.answerPortals"]
	ok(sw ~= nil, "drive.answerPortals control exists")
	if sw then
		eq(sw.on, true, "on at first")
		local row = sw.row or sw:GetParent()
		eq(row.label:GetText(), "Also answer portal requests", "exact row label")
		local ar = st.controls["drive.autoReply"]
		ok(ar ~= nil, "drive.autoReply exists")
		if not d:onScreen(ar) then
			for y = st.scrollMin or 0, st.scrollMax or 0, 40 do
				st.scroll = y
				st.scrollTarget = y
				st.content:ClearAllPoints()
				st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, y)
				if d:onScreen(ar) then break end
			end
		end
		d:clickOn(ar)
		w:advance(0.5)
		eq(d.W.Drive.opts().autoReply, false, "autoReply toggled off by clickOn")
		ok((row:GetAlpha() or 1) < 1, "answerPortals row is greyed when autoReply is off")
	end
	T.clean(w)
end)

test("portal 13: helper window (autoPublic off) relays public portal ask via ASK and leader (autoPublic on) invites and whispers", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.ANITA, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = T.BOB, role = "lock", app = true } }, captain = "", wizard = true },
	} } } })
	local helper = T.driver(w, T.BOB, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.BOB)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	w:group({ T.ANITA, T.BOB })
	T.settle(w)
	lead.W.Drive.opts().autoInvite = true
	lead.W.Drive.opts().watchPublic = true
	lead.W.Drive.opts().autoPublic = true
	helper.W.Drive.opts().autoInvite = true
	helper.W.Drive.opts().watchPublic = true
	helper.W.Drive.opts().autoPublic = false
	ok(lead.W.Drive.SetOpen(true), "leader open")
	ok(helper.W.Drive.SetOpen(true), "helper open")
	w:advance(3)

	-- Helper hears public portal ask (leader does not)
	w:addBot("Zed Relay", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Zed Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0009")
	w:advance(3)
	eq(invitesTo(w, "Zed Relay"), 1, "leader invites rider relayed from helper window with no click")
	local replies = w:whispersTo("Zed Relay", "reply")
	eq(#replies, 1, "one portal whisper sent by leader")
	eq(replies[1] and replies[1].from, T.ANITA, "whisper sent by the leader")
	T.clean(w)
end)

test("portal 14: helper window relays public portal ask when leader has autoPublic off (no invite, leader whispers)", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.ANITA, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = T.BOB, role = "lock", app = true } }, captain = "", wizard = true },
	} } } })
	local helper = T.driver(w, T.BOB, { spot = "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.BOB)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
	} } } })
	w:group({ T.ANITA, T.BOB })
	T.settle(w)
	lead.W.Drive.opts().autoInvite = true
	lead.W.Drive.opts().watchPublic = true
	lead.W.Drive.opts().autoPublic = false
	helper.W.Drive.opts().autoInvite = true
	helper.W.Drive.opts().watchPublic = true
	helper.W.Drive.opts().autoPublic = true
	ok(lead.W.Drive.SetOpen(true), "leader open")
	ok(helper.W.Drive.SetOpen(true), "helper open")
	w:advance(3)

	w:addBot("Zed LeadOnly", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Zed LeadOnly", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0010")
	w:advance(3)
	eq(invitesTo(w, "Zed LeadOnly"), 0, "leader does not invite when leader autoPublic is off")
	local replies = w:whispersTo("Zed LeadOnly", "reply")
	eq(#replies, 1, "one portal whisper sent")
	eq(
		replies[1] and replies[1].text,
		"No portal here, but I can summon you to Orgrimmar. Whisper me to be invited, then accept the summon.",
		"leader sends non-invite portal whisper"
	)
	T.clean(w)
end)
