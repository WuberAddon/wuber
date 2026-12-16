-- Proof tests for 2.6.5 step 09c: six driver bug fixes (#749, #750, #751, #752, #753, #754).
-- Loaded automatically by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function key(name) return (tostring(name or ""):lower():gsub("[%s%-]+", " ")) end

local function invitesTo(w, name)
	local n, k = 0, key(name)
	for _, inv in ipairs(w.invites) do
		if key(inv.to) == k then n = n + 1 end
	end
	return n
end

local function openDriver(spot, who)
	local w = T.newWorld()
	local a = T.driver(w, who or T.ANITA, { spot = spot or "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open in " .. (spot or "Undercity"))
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function openCrew(leaderSpot, helperSpot, helperClass)
	local w = T.newWorld()
	local helperName = "Mia Helper"
	local hRole = (helperClass == "WARLOCK") and "lock" or "clicker"
	local leader = T.driver(w, T.ANITA, { spot = leaderSpot or "Orgrimmar", saved = { Wuber = { chars = {
		[key(T.ANITA)] = { crew = { { name = helperName, role = hRole, app = true } }, captain = "", wizard = true },
	} } } })
	local helper = w:addClient(helperName, {
		spot = helperSpot or "Orgrimmar",
		class = helperClass or "WARLOCK",
		shards = 10,
		faction = "Horde",
		allowMissing = not T.HAVE_UI,
		saved = { Wuber = { chars = {
			[key(helperName)] = { crew = { { name = T.ANITA, role = "lock", app = true } }, captain = T.ANITA, wizard = true },
		} } },
	})
	if helper.W and helper.W.Char then helper.W.Char().frontDoor = true end
	w:group({ T.ANITA, helperName })
	T.settle(w)
	local LDR, HDR = leader.W.Drive, helper.W.Drive
	LDR.opts().autoInvite = true
	LDR.opts().watchPublic = true
	LDR.SetDest(leaderSpot or "Orgrimmar")
	HDR.opts().autoInvite = true
	HDR.opts().watchPublic = true
	ok(LDR.SetOpen(true), "leader open")
	if helperClass == "WARLOCK" then ok(HDR.SetOpen(true), "helper lock open") end
	T.settle(w)
	w:advance(4)
	leader.W.VERSION = "2.6.4"
	helper.W.VERSION = "2.6.4"
	LDR.apps[helper.W.myKey] = LDR.apps[helper.W.myKey] or {}
	LDR.apps[helper.W.myKey].version = "2.6.4"
	HDR.apps[leader.W.myKey] = HDR.apps[leader.W.myKey] or {}
	HDR.apps[leader.W.myKey].version = "2.6.4"
	LDR.SetBookOwn(helper.W.myKey, true)
	HDR.SetBookOwn(leader.W.myKey, true)
	return w, leader, helper, LDR, HDR
end

local function hasBusyPending(DR, name)
	local k = key(name)
	for _, p in ipairs(DR.Pending()) do
		if p.kind == "busy" and p.c and key(p.c.name) == k then return true end
	end
	return false
end

test("driver fixes 265 (#754): relayed public leads and portal asks never queue the busy whisper, while relayed direct whispers still do", function()
	local w, leader, helper, LDR, HDR = openCrew("Orgrimmar", "Orgrimmar", "WARLOCK")
	LDR.opts().autoPublic = true
	HDR.opts().autoPublic = false

	-- 1. Public portal ask relayed by helper via ASK ("port"), sniped before invite lands -> busy lead, NO busy whisper
	w:addBot("Pub Port", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Pub Port", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0101")
	w:advance(2)
	local cp = LDR.customers[key("Pub Port")]
	ok(cp ~= nil and cp.state == "invited", "relayed public portal ask was invited")
	local groupedFmt = leader.env.ERR_ALREADY_IN_GROUP_S or "%s is already in a group."
	leader:fire("CHAT_MSG_SYSTEM", groupedFmt:format("Pub Port"))
	eq(cp.state, "lead", "sniped portal ask moved back to lead")
	eq(cp.busy, true, "sniped portal ask marked busy")
	eq(LDR.BusyTells(cp), false, "relayed public portal ask does not get busy whisper")
	eq(hasBusyPending(LDR, "Pub Port"), false, "DR.Pending queues no busy whisper for relayed public portal ask")

	-- 2. Public unclear lead forwarded via HRD (DR.Heard) and marked busy -> NO busy whisper
	LDR.opts().autoPublic = false
	w:advance(6)
	helper:fire("CHAT_MSG_CHANNEL", "anyone doing summons today? need to get to Orgrimmar soon pls", "Pub Heard", "", "Trade - City", "", "", 0, 2, "Trade", 0, 2, "Player-1-0102")
	w:advance(2)
	local ch = LDR.customers[key("Pub Heard")]
	ok(ch ~= nil and ch.state == "lead" and ch.heardVia == helper.W.myKey, "HRD relayed public lead created")
	ch.busy = true
	eq(LDR.BusyTells(ch), false, "HRD relayed public lead does not get busy whisper")
	eq(hasBusyPending(LDR, "Pub Heard"), false, "DR.Pending queues no busy whisper for HRD public lead")

	-- 3. Direct whisper to helper relayed via ASK ("") and sniped -> DOES queue busy whisper (even if heardVia was set earlier)
	w:addBot("Dir Whisp", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	LDR.Heard(helper.W.myKey, "Dir Whisp", "l", "anyone summoning to Orgrimmar?")
	w:advance(2)
	w:botWhisper("Dir Whisp", helper, "summon to org pls")
	w:advance(3)
	local cw = LDR.customers[key("Dir Whisp")]
	ok(cw ~= nil and cw.state == "invited", "relayed direct whisper was invited by leader")
	leader:fire("CHAT_MSG_SYSTEM", groupedFmt:format("Dir Whisp"))
	eq(cw.state, "lead", "grouped direct whisper moved back to lead")
	eq(cw.busy, true, "grouped direct whisper marked busy")
	eq(LDR.BusyTells(cw), true, "relayed direct whisper DOES get busy whisper")
	eq(hasBusyPending(LDR, "Dir Whisp"), true, "DR.Pending queues busy whisper for relayed direct whisper")

	-- 4. Player first asks for a portal in public chat (setting c.portalAsk), then later directly whispers
	--    a crew helper while already in a group -> stale portalAsk cleared, BusyTells MUST return true and queue busy whisper
	w:addBot("Port Helper", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Port Helper", "", "Trade - City", "", "", 0, 2, "Trade", 0, 3, "Player-1-0103")
	w:advance(3)
	local cph = LDR.customers[key("Port Helper")]
	ok(cph ~= nil and cph.state == "lead" and cph.portalAsk == "Orgrimmar", "public portalAsk lead recorded before helper whisper")
	w:botWhisper("Port Helper", helper, "summon to org pls")
	w:advance(3)
	ok(cph.state == "invited", "later direct whisper to helper was invited by leader")
	leader:fire("CHAT_MSG_SYSTEM", groupedFmt:format("Port Helper"))
	eq(cph.state, "lead", "grouped rider after helper whisper moved back to lead")
	eq(cph.busy, true, "grouped rider after helper whisper marked busy")
	eq(LDR.BusyTells(cph), true, "later direct whisper to helper after portalAsk DOES get busy whisper")
	eq(hasBusyPending(LDR, "Port Helper"), true, "DR.Pending queues busy whisper for helper whisper after portalAsk")
	eq(cph.portalAsk, nil, "later non-portal relayRequest cleared stale portalAsk")

	-- 5. Player first asks for a portal in public chat (setting c.portalAsk), then later directly whispers
	--    the driver while already in a group -> stale portalAsk cleared, BusyTells MUST return true and queue busy whisper
	w:addBot("Port Driver", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	leader:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Port Driver", "", "Trade - City", "", "", 0, 2, "Trade", 0, 4, "Player-1-0104")
	w:advance(2)
	local cpd = LDR.customers[key("Port Driver")]
	ok(cpd ~= nil and cpd.state == "lead" and cpd.portalAsk == "Orgrimmar", "public portalAsk lead recorded before driver whisper")
	w:botWhisper("Port Driver", leader, "summon to org pls")
	w:advance(2)
	ok(cpd.state == "invited", "later direct whisper to driver was invited")
	leader:fire("CHAT_MSG_SYSTEM", groupedFmt:format("Port Driver"))
	eq(cpd.state, "lead", "grouped rider after driver whisper moved back to lead")
	eq(cpd.busy, true, "grouped rider after driver whisper marked busy")
	eq(LDR.BusyTells(cpd), true, "later direct whisper to driver after portalAsk DOES get busy whisper")
	eq(hasBusyPending(LDR, "Port Driver"), true, "DR.Pending queues busy whisper for driver whisper after portalAsk")
	eq(cpd.portalAsk, nil, "later direct whisper resetRide cleared stale portalAsk")

	-- 6. Both sides of fallback when relayFrom is nil: portalAsk suppresses, bare relay allows
	eq(LDR.BusyTells({ state = "lead", busy = true, source = "relay", portalAsk = "Orgrimmar" }), false, "legacy relay with portalAsk does not get busy whisper")
	eq(LDR.BusyTells({ state = "lead", busy = true, source = "relay" }), true, "legacy direct relay gets busy whisper")

	T.clean(w)
end)

test("driver fixes 265 (#753): clicker attribution stays on the row after invite through payment and clears when done", function()
	local w, leader, helper, LDR = openCrew("Orgrimmar", "Undercity", "WARRIOR")
	local D = leader.W.Driver
	local parent = leader.env.CreateFrame("Frame", nil, leader.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()
	local row = D.Row(parent, 340)
	row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

	ok(LDR.Heard(helper.W.myKey, "Dan Rider", "i", "WTB summon to Orgrimmar"), "clicker lead heard")
	local c = LDR.customers[key("Dan Rider")]
	ok(c ~= nil and c.heardVia == helper.W.myKey, "c.heardVia set on lead")

	-- Transition lead -> queued via DR.Request: heardVia is preserved and shown across every active ride state
	local r = LDR.Request("Dan Rider", "manual", c.msg)
	ok(r == c, "same customer record promoted from lead")
	eq(c.heardVia, helper.W.myKey, "heardVia survives lead -> queued resetRide")

	for _, st in ipairs({ "queued", "invited", "joined", "summoning", "waiting", "arrived", "paid" }) do
		c.state = st
		if st == "summoning" then c.caster = leader.W.myKey end
		if st == "paid" then c.paid = 5000 end
		for _, wdt in ipairs({ 340, 284 }) do
			row:SetWidth(wdt)
			D.PaintRow(row, c, 1000)
			local txt = row.what:GetText() or ""
			local chip = (row.heard and row.heard:IsShown() and row.heard.label and row.heard.label:GetText()) or ""
			ok(txt:find("heard by Mia Helper", 1, true) ~= nil or chip == "heard by Mia Helper", "state " .. st .. " wdt=" .. wdt .. " keeps clicker attribution: " .. txt .. " / " .. chip)
			if wdt == 340 then
				ok(H.truncation(row.what) == nil and not row.what:IsTruncated(), "state " .. st .. " wdt=340 not truncated")
			elseif row.heard and row.heard:IsShown() then
				ok(H.truncation(row.heard.label) == nil and not row.heard.label:IsTruncated(), "state " .. st .. " wdt=284 heard chip not truncated")
			end
		end
	end
	row:SetWidth(340)

	-- Control: a non-forwarded customer in invited/paid does NOT show "heard by"
	local plain = { name = "Plain Rider", key = "plain rider", state = "invited", source = "whisper", price = 5000, paid = 0, at = 1000 }
	D.PaintRow(row, plain, 1000)
	ok(not (row.what:GetText() or ""):find("heard by", 1, true), "plain rider has no heard by text")
	ok(not (row.heard and row.heard:IsShown()), "plain rider has no heard chip")

	-- Once the ride ends ("done"), row says "done" without "heard by", and a subsequent new ride clears old heardVia
	c.state = "done"
	D.PaintRow(row, c, 1000)
	eq(row.what:GetText(), " · done", "done state drops clicker attribution")
	ok(not (row.heard and row.heard:IsShown()), "done state hides heard chip")
	LDR.Request("Dan Rider", "whisper", "summon to org pls")
	eq(c.heardVia, nil, "new ride after done clears previous ride's heardVia")

	T.clean(w)
end)

test("driver fixes 265 (#752): forwarded lead rows keep clicker attribution across row widths instead of dropping it for a bare quote", function()
	local w, leader, helper = openCrew("Orgrimmar", "Undercity", "WARRIOR")
	local D = leader.W.Driver
	local parent = leader.env.CreateFrame("Frame", nil, leader.env.UIParent)
	parent:SetSize(400, 200)
	parent:SetPoint("CENTER")
	parent:Show()

	local msg = "Any summons to loch modan?"
	for _, wdt in ipairs({ 340, 284, 260, 240 }) do
		local r = D.Row(parent, wdt)
		r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
		local c = { name = "Zep Ashrender", state = "lead", source = "relay", heardVia = helper.W.myKey, msg = msg, at = 955 }
		D.PaintRow(r, c, 1000)
		local txt = r.what:GetText() or ""
		local chip = (r.heard and r.heard:IsShown() and r.heard.label and r.heard.label:GetText()) or ""
		ok(txt:find("heard by Mia Helper", 1, true) ~= nil or chip == "heard by Mia Helper", "width " .. wdt .. " keeps 'heard by Mia Helper': " .. txt .. " / " .. chip)
		ok(H.truncation(r.what) == nil and not r.what:IsTruncated(), "width " .. wdt .. " not truncated")
		if r.heard and r.heard:IsShown() then
			ok(H.truncation(r.heard.label) == nil and not r.heard.label:IsTruncated(), "width " .. wdt .. " heard chip not truncated")
		end
		r:Hide()
	end

	-- Control: non-forwarded public lead at width 340 still prefers the full quote over "asked for Loch Modan"
	local rPlain = D.Row(parent, 340)
	rPlain:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	D.PaintRow(rPlain, { name = "Zep Ashrender", state = "lead", source = "public", msg = msg, at = 955 }, 1000)
	eq(rPlain.what:GetText(), ' · "Any summons to loch modan?"', "non-forwarded lead at 340 still shows full quote")

	T.clean(w)
end)

test("driver fixes 265 (#751): Shift-click in Clickers opens the name copy box without sending an offer; plain click sends the offer", function()
	local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker", "Eve Offer"
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local e = w:addClient(EVE, { spot = "Undercity", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)

	-- DAN marks "I can click"; ANA asks for clickers; EVE sends an "Offer to click"
	d.W.UI.Toggle(true)
	ok(d.W.UI.SelectTab("Clickers"), "DAN opens Clickers tab")
	w:advance(1)
	d:clickOn(d.W.UI.ClickersBoard.Board().can.btn)
	w:advance(2)

	a.W.Clickers.Ask(true)
	w:advance(2)

	e.W.UI.Toggle(true)
	ok(e.W.UI.SelectTab("Clickers"), "EVE opens Clickers tab")
	w:advance(1)
	local eb = e.W.UI.ClickersBoard.Board()
	ok(eb and eb.rows[1] and eb.rows[1].button:IsVisible(), "EVE sees ANA on Clickers wanted")

	-- 1. EVE Shift-clicks "Offer to click" -> copies ANA's name, sends NO offer
	local origShiftE = e.env.IsShiftKeyDown
	e.env.IsShiftKeyDown = function() return true end
	e:clickOn(eb.rows[1].button)
	e.env.IsShiftKeyDown = origShiftE
	w:advance(1)
	eq(#a.W.Clickers.Offers(), 0, "Shift-click on Offer to click sent no offer")
	local copyE = e.env.WuberCopyName
	ok(copyE and copyE:IsShown() and copyE.copyText == ANA, "Shift-click on Offer to click opened copy box with ANA")
	copyE:Hide()

	-- Plain click by EVE -> sends the offer
	e:clickOn(eb.rows[1].button)
	w:advance(2)
	eq(#a.W.Clickers.Offers(), 1, "plain click on Offer to click sent the offer")

	-- 2. ANA opens Clickers tab: sees EVE under "Offers to click" and DAN under "Clickers available"
	a.W.UI.Toggle(true)
	ok(a.W.UI.SelectTab("Clickers"), "ANA opens Clickers tab")
	w:advance(1)
	local ab = a.W.UI.ClickersBoard.Board()
	local availRow = ab and ab.avail and ab.avail.rows[1]
	ok(availRow and availRow.button and availRow.button:IsVisible(), "DAN shows in Clickers available")
	local offerCardRow = ab and ab.need and ab.need.rows[1]
	ok(offerCardRow and offerCardRow.btn and offerCardRow.btn:IsVisible(), "EVE shows in Offers to click")

	-- ANA Shift-clicks "Add to crew" on Clickers available (DAN) -> copies DAN, sends NO crew offer
	local origShiftA = a.env.IsShiftKeyDown
	a.env.IsShiftKeyDown = function() return true end
	a:clickOn(availRow.button)
	w:advance(1)
	eq(a.W.Drive.offers[key(DAN)], nil, "Shift-click on Clickers available sent no crew offer")
	local copyA = a.env.WuberCopyName
	ok(copyA and copyA:IsShown() and copyA.copyText == DAN, "Shift-click on Clickers available opened copy box with DAN")
	copyA:Hide()

	-- ANA Shift-clicks "Add to crew" on Offers to click (EVE) -> copies EVE, sends NO crew offer, keeps offer
	a:clickOn(offerCardRow.btn)
	a.env.IsShiftKeyDown = origShiftA
	w:advance(1)
	eq(a.W.Drive.offers[key(EVE)], nil, "Shift-click on Offers to click sent no crew offer")
	eq(#a.W.Clickers.Offers(), 1, "Shift-click on Offers to click kept EVE's offer")
	ok(copyA and copyA:IsShown() and copyA.copyText == EVE, "Shift-click on Offers to click opened copy box with EVE")
	copyA:Hide()

	-- Plain click by ANA on Clickers available (DAN) -> sends crew offer as usual (button becomes Offered / inactive)
	a:clickOn(availRow.button)
	w:advance(1)
	ok(a.W.Drive.offers[key(DAN)] ~= nil, "plain click on Clickers available sent crew offer to DAN")
	ok(not copyA:IsShown(), "plain click did not open copy box")
	eq(availRow.button.inactive, true, "button is now Offered (inactive)")

	-- Shift-clicking the inactive Offered button still opens the copy box
	a.env.IsShiftKeyDown = function() return true end
	a:clickOn(availRow.button)
	a.env.IsShiftKeyDown = origShiftA
	ok(copyA:IsShown() and copyA.copyText == DAN, "Shift-click on inactive Offered button still opens copy box")
	copyA:Hide()

	T.clean(w)
end)

test("driver fixes 265 (#750): portal requests still auto-invite (direct, relayed, and WouldDo) when autoReply is off and answerPortals is on, with no whisper", function()
	local w, leader, helper, LDR, HDR = openCrew("Orgrimmar", "Orgrimmar", "WARLOCK")
	LDR.opts().answerPortals = true
	LDR.opts().autoReply = false
	LDR.opts().autoPublic = true
	HDR.opts().answerPortals = true
	HDR.opts().autoReply = false
	HDR.opts().autoPublic = false

	-- 1. Direct portal request with autoReply OFF, answerPortals ON, autoPublic ON -> invited, 0 whispers, WouldDo == "invite"
	eq(LDR.WouldDo("WTB portal to Org", "public").action, "invite", "WouldDo invites portal ask when autoReply is off")
	w:addBot("Ora Direct", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	leader:fire("CHAT_MSG_CHANNEL", "WTB portal to Org", "Ora Direct", "", "Trade - City", "", "", 0, 2, "Trade", 0, 1, "Player-1-0201")
	w:advance(2)
	eq(invitesTo(w, "Ora Direct"), 1, "direct portal ask invited with autoReply off")
	eq(#w:whispersTo("Ora Direct", "reply"), 0, "direct portal ask gets no whisper when autoReply is off")
	LDR.Remove(LDR.customers[key("Ora Direct")])

	-- 2. Relayed portal request from helper with autoReply OFF, answerPortals ON, leader autoPublic ON -> invited, 0 whispers
	w:addBot("Ora Relay", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Ora Relay", "", "Trade - City", "", "", 0, 2, "Trade", 0, 2, "Player-1-0202")
	w:advance(3)
	eq(invitesTo(w, "Ora Relay"), 1, "relayed portal ask invited with autoReply off")
	eq(#w:whispersTo("Ora Relay", "reply"), 0, "relayed portal ask gets no whisper when autoReply is off")
	LDR.Remove(LDR.customers[key("Ora Relay")])

	-- 3. Negative side A: answerPortals OFF -> neither invited nor whispered, WouldDo ~= "invite"
	LDR.opts().answerPortals = false
	ok(LDR.WouldDo("WTB portal to Org", "public").action ~= "invite", "WouldDo does not invite when answerPortals is off")
	w:addBot("Ora NoPort", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	leader:fire("CHAT_MSG_CHANNEL", "WTB portal to Org", "Ora NoPort", "", "Trade - City", "", "", 0, 2, "Trade", 0, 3, "Player-1-0203")
	helper:fire("CHAT_MSG_CHANNEL", "WTB portal UC to OG", "Ora NoPort", "", "Trade - City", "", "", 0, 2, "Trade", 0, 4, "Player-1-0203")
	w:advance(2)
	eq(invitesTo(w, "Ora NoPort"), 0, "no invite when answerPortals is off")

	-- 4. Negative side B: answerPortals ON, autoReply OFF, autoPublic OFF -> listed as lead, 0 invites, 0 whispers
	LDR.opts().answerPortals = true
	LDR.opts().autoPublic = false
	eq(LDR.WouldDo("WTB portal to Org", "public").action, "lead", "WouldDo says lead when autoPublic is off")
	w:addBot("Ora Lead", { spot = "Ratchet", acceptsInvites = false, faction = "Horde" })
	leader:fire("CHAT_MSG_CHANNEL", "WTB portal to Org", "Ora Lead", "", "Trade - City", "", "", 0, 2, "Trade", 0, 5, "Player-1-0205")
	w:advance(2)
	eq(invitesTo(w, "Ora Lead"), 0, "no invite when autoPublic is off")
	eq(#w:whispersTo("Ora Lead", "reply"), 0, "no whisper when autoReply is off")
	ok(LDR.customers[key("Ora Lead")] and LDR.customers[key("Ora Lead")].state == "lead", "portal ask listed as lead")

	T.clean(w)
end)

test("driver fixes 265 (#749): training questions in public chat are ignored even with place keywords, while real summon requests still work", function()
	local w, a, DR, faction = openDriver("Undercity")
	-- Driver added place names ("org", "uc") to whisper request words, plus default keywords
	DR.opts().keywords = { "summon", "summ", "sum", "inv", "invite", "ride", "taxi", "org", "uc" }

	local notSummons = {
		"can i train dagggers in org? or UC",
		"can i train warlock in org? or UC",
		"can i train portals in org? or UC",
		"where can i train portal to uc?",
		"where is the warlock trainer in uc?",
	}
	for i, line in ipairs(notSummons) do
		local who = "Train Ask" .. string.char(64 + i)
		w:addBot(who, { spot = "Orgrimmar", acceptsInvites = false, faction = faction })
		eq(DR.Careful(line, "public", who), "ignore", "Careful ignores training question: " .. line)
		eq(DR.PortalAsk(line), nil, "PortalAsk ignores training question: " .. line)
		DR.PublicLine(line, who, true)
		eq(DR.customers[key(who)], nil, "no lead created for training question: " .. line)
		eq(invitesTo(w, who), 0, "no invite sent for training question: " .. line)
	end

	-- Positive side: real summon requests (including ones mentioning training, and whisper keyword "uc") still work
	eq(DR.Classify("uc"), "request", "whisper keyword 'uc' still classifies as a whisper request")
	eq(DR.Careful("WTB summon to UC", "public"), "invite", "plain summon request for UC still invites")
	eq(DR.Careful("can i get a summon to UC to train daggers?", "public"), "lead", "real summon question mentioning train still becomes a lead")
	eq(DR.Careful("wtb summon to uc need trainer", "public"), "lead", "buyer summon request mentioning trainer still becomes a lead")
	eq(DR.AskedFor("summon to org to learn portal"), "elsewhere", "summon whisper mentioning learn portal keeps Orgrimmar destination")
	eq(DR.DestIn("summon to org to learn portal"), "Orgrimmar", "DestIn keeps Orgrimmar on summon request mentioning learn portal")
	eq(DR.PortalAsk("where can i train portal to uc?"), nil, "PortalAsk still ignores portal training question")

	T.clean(w)
end)
