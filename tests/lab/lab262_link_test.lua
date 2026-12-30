-- Tests for 2.6.2 Link test in lab/WuberLab/GameFacts6.lua:
--   1. Panel row ("Link test") before "Show the answers", LINK in G.IDS, nothing made at load
--   2. Clicking "Link test" prints local line(s) to DEFAULT_CHAT_FRAME (never SendChatMessage), hooks SetItemRef / EventRegistry / ChatFrame_OnHyperlinkShow,
--      registers a CHAT_MSG_CHANNEL filter for 5 minutes that adds [Book] to lines containing [Wuber], counts total & combat fires
--   3. Fired 0 times = NOT RUN (never PROVEN); clicked + fired in combat + 0 blocked/errors = PROVEN
--   4. ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN / Lua error -> REFUSED, never PROVEN
--   5. Missing, erroring, and secret values handled safely
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup()
	local w = newWorld({})
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK", level = 60, money = 100000, addons = { "Wuber", "WuberLab" } })
	settle(w)
	return w, c, function() clean(w) end
end

local function facts(c, id)
	local f = c.env.WuberLabDB and c.env.WuberLabDB.facts or {}
	return f[id] or {}
end

local function findButtonIn(frame, label)
	if not frame or type(frame.GetChildren) ~= "function" then return nil end
	for _, child in ipairs({ frame:GetChildren() }) do
		if (not child.GetObjectType or child:GetObjectType() == "Button") and type(child.GetRegions) == "function" then
			for _, reg in ipairs({ child:GetRegions() }) do
				if reg.GetText and reg:GetText() == label then return child end
			end
		end
		local found = findButtonIn(child, label)
		if found then return found end
	end
	return nil
end

local function findPanelButton(c, label)
	c.ns.WuberLab.GameFacts.Open()
	local b = findButtonIn(c.env.WuberLabFactsPanel, label)
	if b then c:scrollIntoView(b) end -- the list is longer than its window: the player turns the wheel before the click
	return b
end

local function makeEventRegistry()
	local reg = { cbs = {} }
	function reg:RegisterCallback(event, fn, owner)
		self.cbs[event] = self.cbs[event] or {}
		table.insert(self.cbs[event], { fn = fn, owner = owner })
	end
	function reg:TriggerEvent(event, ...)
		for _, item in ipairs(self.cbs[event] or {}) do
			item.fn(item.owner, ...)
		end
	end
	return reg
end

test("lab 262 link: panel row before Show the answers, LINK in G.IDS, nothing made at load", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	ok(type(G.LinkTest) == "table" and G.LinkTest.wired == false, "nothing wired at load")
	eq(G.LinkTest.filterFn, nil, "no Link test channel filter registered at load")

	local names = {}
	for i, row in ipairs(G.PANEL) do names[row[1]] = i end
	ok(names["Link test"], "Link test button in the panel")
	ok(names["Link test"] < names["Show the answers"], "Link test before Show the answers")

	local ids = {}
	for _, row in ipairs(G.IDS) do ids[row[1]] = row[3] end
	eq(ids.LINK, "moment", "LINK is moment")
	done()
end)

test("lab 262 link: real button click prints local link(s), hooks click, filters 5 min, PROVEN vs NOT RUN", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	local sent0, wh0, mac0, inv0 = c.sent or 0, #(w.whispers or {}), #(w.macros or {}), #(w.invites or {})

	local sendChatCalled = false
	c.env.SendChatMessage = function() sendChatCalled = true end

	local chatLines = {}
	c.env.DEFAULT_CHAT_FRAME = {
		AddMessage = function(_, msg) chatLines[#chatLines + 1] = msg end,
	}
	c.api.SetItemRef = function() end
	c.api.ChatFrame_OnHyperlinkShow = function() end
	local er = makeEventRegistry()
	c.env.EventRegistry = er

	local nFilters0 = #(c.chatFilters.CHAT_MSG_CHANNEL or {})
	local btn = findPanelButton(c, "Link test")
	ok(btn ~= nil, "Link test button found on WuberLabFactsPanel")
	c:clickOn(btn)
	ok(G.LinkTest.hookSetItemRef, "hookSetItemRef wired")
	ok(G.LinkTest.hookHyperlink, "hookHyperlink wired")
	ok(G.LinkTest.hookEventReg, "hookEventReg wired")

	eq(sendChatCalled, false, "never calls SendChatMessage")
	eq(c.sent or 0, sent0, "no addon message sent")
	eq(#(w.whispers or {}), wh0, "no whisper sent")
	eq(#(w.macros or {}), mac0, "no macro touched")
	eq(#(w.invites or {}), inv0, "no invite sent")

	ok(chatLines[1] and chatLines[1]:find("|Hwuberlab:book|h[Book]|h", 1, true), "first line has |Hwuberlab:book|h[Book]|h")
	ok(chatLines[2] and chatLines[2]:find("|Haddon:wuberlab:book|h[Book]|h", 1, true), "second line has |Haddon:wuberlab:book|h[Book]|h")

	-- Fired 0 times -> NOT RUN, never PROVEN
	local list = facts(c, "LINK")
	local last = list[#list]
	eq(last.a.status, "NOT RUN", "fired 0 times is NOT RUN")
	eq(last.a.proven, false, "fired 0 times is never PROVEN")
	eq(last.a.firedTotal, 0)
	eq(last.a.firedCombat, 0)

	-- Simulate clicking [Book] via all three hook paths
	c.env.ChatFrame_OnHyperlinkShow(c.env.DEFAULT_CHAT_FRAME, "wuberlab:book", "[Book]", "LeftButton")
	c.env.SetItemRef("wuberlab:book", "[Book]", "LeftButton", c.env.DEFAULT_CHAT_FRAME)
	er:TriggerEvent("SetItemRef", "addon:wuberlab:book", "[Book]", "LeftButton", c.env.DEFAULT_CHAT_FRAME)

	list = facts(c, "LINK")
	last = list[#list]
	eq(last.a.clicked, true, "click recorded")
	eq(last.a.hooks.onHyperlinkShow, true, "ChatFrame_OnHyperlinkShow hook received click")
	eq(last.a.hooks.setItemRef, true, "SetItemRef hook received click")
	eq(last.a.hooks.eventRegistry, true, "EventRegistry SetItemRef callback received click")
	-- Still 0 filter fires -> NOT RUN
	eq(last.a.status, "NOT RUN", "clicked without filter fire is still NOT RUN")
	eq(last.a.proven, false)

	-- Channel filter: line without [Wuber] is untouched, line with [Wuber] gets [Book]
	local filters = c.chatFilters.CHAT_MSG_CHANNEL or {}
	eq(#filters, nFilters0 + 1, "one CHAT_MSG_CHANNEL filter registered")
	local fn = filters[#filters]

	c.player.combat = false
	local block1, out1 = fn(nil, "CHAT_MSG_CHANNEL", "Looking for tank")
	eq(block1, false)
	eq(out1, "Looking for tank", "non-Wuber line untouched")
	eq(facts(c, "LINK")[#facts(c, "LINK")].a.firedTotal, 0)

	local block2, out2 = fn(nil, "CHAT_MSG_CHANNEL", "[Wuber] Summoning at Orgrimmar")
	eq(block2, false)
	ok(out2:find("[Book]", 1, true), "Wuber line gets [Book]")
	last = facts(c, "LINK")[#facts(c, "LINK")]
	eq(last.a.firedTotal, 1)
	eq(last.a.firedCombat, 0)
	eq(last.a.status, "NOT RUN", "out of combat only is still NOT RUN")
	eq(last.a.proven, false)

	-- In combat: filter fires -> PROVEN
	c.player.combat = true
	local block3, out3 = fn(nil, "CHAT_MSG_CHANNEL", "[Wuber] Summoning at Crossroads")
	eq(block3, false)
	ok(out3:find("[Book]", 1, true), "Wuber line gets [Book] in combat")
	last = facts(c, "LINK")[#facts(c, "LINK")]
	eq(last.a.firedTotal, 2)
	eq(last.a.firedCombat, 1)
	eq(last.a.status, "PROVEN", "clicked + fired in combat + 0 blocked/err -> PROVEN")
	eq(last.a.proven, true)

	-- After 5 minutes (300 s), filter is removed
	settle(w, 305)
	eq(#(c.chatFilters.CHAT_MSG_CHANNEL or {}), nFilters0, "filter removed after 5 minutes")
	last = facts(c, "LINK")[#facts(c, "LINK")]
	eq(last.a.filterRemoved, true, "filterRemoved recorded as true")
	done()
end)

test("lab 262 link: blocked action or Lua error makes status REFUSED, never PROVEN", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	c.env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
	c.env.SetItemRef = function() error("game link handler boom") end
	c.env.ChatFrame_OnHyperlinkShow = function() end
	c.env.EventRegistry = false

	G.LinkTestPress()
	-- Only 1 line printed when EventRegistry is absent
	local last = facts(c, "LINK")[#facts(c, "LINK")]
	eq(last.a.addonLinkPrinted, false, "no addon: line when EventRegistry absent")

	-- Simulate a Lua error from link handler + ADDON_ACTION_BLOCKED + combat filter fire
	pcall(c.env.SetItemRef, "wuberlab:book", "[Book]", "LeftButton")
	c.ns.WuberLab.LuaError("SetItemRef failed", "test")
	c:fire("ADDON_ACTION_BLOCKED", "WuberLab", "ChatFilter()")

	local filters = c.chatFilters.CHAT_MSG_CHANNEL or {}
	local fn = filters[#filters]
	c.player.combat = true
	fn(nil, "CHAT_MSG_CHANNEL", "[Wuber] Summoning")

	last = facts(c, "LINK")[#facts(c, "LINK")]
	eq(last.a.status, "REFUSED", "blocked/error forces REFUSED")
	eq(last.a.proven, false, "blocked/error never PROVEN")
	ok(#last.a.blocked >= 1, "blocked event recorded")
	ok(#last.a.linkErrors >= 1, "lua error recorded")
	done()
end)

test("lab 262 link: missing, erroring, and secret values handled safely", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts

	c.env.DEFAULT_CHAT_FRAME = { AddMessage = function() error("chat frame boom") end }
	c.env.ChatFrame_AddMessageEventFilter = function() error("filter boom") end
	c.env.ChatFrameUtil = false
	c.env.hooksecurefunc = false
	c.env.EventRegistry = false

	local rec = G.LinkTestPress()
	eq(rec.printed, false, "AddMessage error recorded safely")
	ok(type(rec.printError) == "string" and rec.printError:find("error:", 1, true))
	eq(rec.filterRegistered, false, "filter error recorded safely")
	ok(type(rec.filterError) == "string" and rec.filterError:find("error:", 1, true))

	-- Secret text in filter and secret link in hook
	c.env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
	local filters = {}
	c.env.ChatFrame_AddMessageEventFilter = function(_, fn) filters[#filters + 1] = fn end
	c.env.ChatFrame_RemoveMessageEventFilter = function() end
	c.env.SetItemRef = function() end
	c.env.hooksecurefunc = function(name, fn)
		if name == "SetItemRef" then
			local orig = c.env.SetItemRef
			c.env.SetItemRef = function(...) orig(...) fn(...) end
		end
	end

	local rec2 = G.LinkTestPress()
	eq(rec2.filterRegistered, true)
	local sBlock, sOut = filters[1](nil, "CHAT_MSG_CHANNEL", H.SECRET)
	eq(sBlock, false)
	eq(sOut, H.SECRET, "secret chat line passed through untouched")
	eq(rec2.firedTotal, 0)

	c.env.SetItemRef(H.SECRET, H.SECRET, "LeftButton")
	eq(rec2.clicked, false, "secret link ignored safely")
	done()
end)

test("lab 262 link: ADDON_ACTION_BLOCKED/FORBIDDEN with nil or secret addonName records event name and REFUSED", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	c.env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
	c.env.SetItemRef = function() end
	c.env.ChatFrame_OnHyperlinkShow = function() end
	c.env.EventRegistry = false

	local rec = G.LinkTestPress()
	c:fire("ADDON_ACTION_BLOCKED", nil, "ChatFilter()")
	c:fire("ADDON_ACTION_BLOCKED", H.SECRET, "SetItemRef()")
	c:fire("ADDON_ACTION_FORBIDDEN", H.SECRET, H.SECRET)

	eq(#rec.blocked, 3, "all three blocked/forbidden events recorded")
	ok(rec.blocked[1]:find("^ADDON_ACTION_BLOCKED"), "nil addonName still records ADDON_ACTION_BLOCKED")
	ok(rec.blocked[2]:find("^ADDON_ACTION_BLOCKED"), "secret addonName still records ADDON_ACTION_BLOCKED")
	ok(rec.blocked[3]:find("^ADDON_ACTION_FORBIDDEN"), "secret args still record ADDON_ACTION_FORBIDDEN")
	eq(rec.status, "REFUSED", "status marked REFUSED")
	eq(rec.proven, false, "never PROVEN")
	done()
end)

test("lab 262 link: failed filter registration still resets LT.active after 300s", function()
	local w, c, done = setup()
	local G = c.ns.WuberLab.GameFacts
	c.env.DEFAULT_CHAT_FRAME = { AddMessage = function() end }
	c.env.ChatFrame_AddMessageEventFilter = function() error("filter boom") end
	c.env.ChatFrameUtil = false
	c.env.hooksecurefunc = false
	c.env.EventRegistry = false

	local rec = G.LinkTestPress()
	eq(rec.filterRegistered, false, "filter registration failed")
	eq(G.LinkTest.active, true, "active during 300s window")

	settle(w, 305)
	eq(G.LinkTest.active, false, "LT.active reset to false after 300s even when filter registration failed")
	eq(rec.filterRemoved, false, "filterRemoved stays false when filter was never registered")
	done()
end)
