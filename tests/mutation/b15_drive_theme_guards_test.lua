-- Guard tests for Drive.Chat, Drive.Plan, Drive.Ready, Drive.Mail,
-- UI.InFlight, FX.Nameplates, and Theme.Anim.
-- Each test targets a specific line (limits, ordering, polite-sending timing, saved-data).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeDriver()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.driver(w, "Anita Lift", { class = "WARLOCK", zone = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	return w, c, c.W, c.W.Drive
end

---------------------------------------------------------------------------
-- Wuber/Drive/Chat.lua
---------------------------------------------------------------------------

-- guards Wuber/Drive/Chat.lua:375 (cmp >-> <=: SetTemplate allows whisper longer than DR.TEXT_MAX)
test("mutation b15 chat SetTemplate refuses whisper exceeding TEXT_MAX", function()
	local w, c, W, DR = makeDriver()
	local long = string.rep("a", DR.TEXT_MAX + 10)
	local okSet, why = DR.SetTemplate("greet", long)
	eq(okSet, false, "overlong whisper template refused")
	ok(type(why) == "string" and why:find(tostring(DR.TEXT_MAX), 1, true) ~= nil, "reason mentions limit")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:471 (cmp >=-> <: Pending queues pay reminder before 25s after arrival)
test("mutation b15 chat Pending waits 25s after arrival before pay reminder", function()
	local w, c, W, DR = makeDriver()
	local now = W.Now()
	local cust = {
		name = "Dan Miller",
		key = "dan miller",
		state = "arrived",
		price = 5000,
		paid = 0,
		tries = 1,
		arrivedAt = now - 10,
		caster = W.myKey,
	}
	DR.customers[cust.key] = cust
	local early = DR.Pending()
	local hasPayEarly = false
	for _, item in ipairs(early) do
		if item.kind == "pay" and item.c == cust then hasPayEarly = true end
	end
	eq(hasPayEarly, false, "no pay reminder at 10s")

	cust.arrivedAt = now - 30
	local late = DR.Pending()
	local hasPayLate = false
	for _, item in ipairs(late) do
		if item.kind == "pay" and item.c == cust then hasPayLate = true end
	end
	eq(hasPayLate, true, "pay reminder queued after 25s")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:493 (cmp <-> >=: Pending reverses moved whispers order)
test("mutation b15 chat Pending orders moved whispers oldest first", function()
	local w, c, W, DR = makeDriver()
	DR.moved = {
		b = { name = "Bob Rider", key = "bob rider", at = 200 },
		a = { name = "Ada Rider", key = "ada rider", at = 100 },
	}
	local pend = DR.Pending()
	local names = {}
	for _, item in ipairs(pend) do
		if item.kind == "moved" then names[#names + 1] = item.c.name end
	end
	eq(#names, 2, "two moved whispers")
	eq(names[1], "Ada Rider", "oldest moved whisper first")
	eq(names[2], "Bob Rider", "newer moved whisper second")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:505 (cmp <-> >=: Pending reverses refusal whispers order)
test("mutation b15 chat Pending orders refusal whispers oldest first", function()
	local w, c, W, DR = makeDriver()
	DR.refusals = {
		b = { name = "Bob Blocked", key = "bob blocked", at = 200, reason = "no pay" },
		a = { name = "Ada Blocked", key = "ada blocked", at = 100, reason = "no pay" },
	}
	local pend = DR.Pending()
	local names = {}
	for _, item in ipairs(pend) do
		if item.kind == "refuse" then names[#names + 1] = item.c.name end
	end
	eq(#names, 2, "two refusal whispers")
	eq(names[1], "Ada Blocked", "oldest refusal first")
	eq(names[2], "Bob Blocked", "newer refusal second")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:567 (cmp >=-> <: WatchEcho falls back to box before 3 misses)
test("mutation b15 chat WatchEcho falls back to chat box after 3 missed echoes", function()
	local w, c, W, DR = makeDriver()
	DR.ResetChat()
	eq(DR.ChatMode(), "macro", "starts in macro mode")
	for i = 1, 2 do
		DR.WatchEcho({ { key = "dan miller" } })
		w:advance(7)
	end
	eq(DR.chat.failed, false, "still macro after 2 misses")
	eq(DR.ChatMode(), "macro", "auto mode stays macro after 2 misses")
	DR.WatchEcho({ { key = "dan miller" } })
	w:advance(7)
	eq(DR.chat.failed, true, "chat marked failed after 3 misses")
	eq(DR.ChatMode(), "box", "auto mode falls back to chat box")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:594 (cmp <-> >=: late echo after 10s wrongly confirms macro whisper)
test("mutation b15 chat whisper echo older than 10s does not confirm attempt", function()
	local w, c, W, DR = makeDriver()
	DR.ResetChat()
	DR.attempts["dan miller"] = { at = W.Now() - 15, confirmed = false }
	c:fire("CHAT_MSG_WHISPER_INFORM", "hello", "Dan Miller")
	eq(DR.chat.confirms, 0, "stale echo not counted as confirmation")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:602 (cmp ==-> ~=: unrelated whisper marks boxed reminder sent)
test("mutation b15 chat boxed whisper only marked sent when exact text matches", function()
	local w, c, W, DR = makeDriver()
	local cust = { name = "Dan Miller", key = "dan miller", price = 5000, paid = 0 }
	DR.OpenBox(cust, "pay")
	ok(DR.boxed ~= nil, "boxed whisper queued")
	c:fire("CHAT_MSG_WHISPER_INFORM", "some other chat line", "Dan Miller")
	ok(DR.boxed ~= nil, "unrelated whisper leaves boxed reminder pending")
	ok(not cust.reminded, "not marked reminded yet")
	c:fire("CHAT_MSG_WHISPER_INFORM", DR.boxed.text, "Dan Miller")
	eq(DR.boxed, nil, "exact whisper clears boxed reminder")
	eq(cust.reminded, true, "exact whisper marks reminded")
	T.clean(w)
end)

-- guards Wuber/Drive/Chat.lua:628 (cmp >=-> <: OpenBox keeps re-opening past 2 attempts)
test("mutation b15 chat OpenBox gives up and marks sent after 2 attempts", function()
	local w, c, W, DR = makeDriver()
	local cust = { name = "Dan Miller", key = "dan miller", price = 5000, paid = 0 }
	eq(DR.OpenBox(cust, "pay"), true, "first attempt opens box")
	eq(DR.OpenBox(cust, "pay"), true, "second attempt opens box")
	eq(DR.OpenBox(cust, "pay"), false, "third attempt gives up")
	eq(cust.reminded, true, "marked sent after giving up")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Drive/Plan.lua
---------------------------------------------------------------------------

-- guards Wuber/Drive/Plan.lua:114 (cmp <-> >=: StrayIgnored stops kicking after 3 kicks)
test("mutation b15 plan StrayIgnored stops offering kick after 3 kicks", function()
	local w, c, W, DR = makeDriver()
	local key = W.Key("Dan Miller")
	DR.units[key] = "party1"
	local origUnitName = W.UnitName
	W.UnitName = function(u) return u == "party1" and "Dan Miller" or origUnitName(u) end
	DR.ignored[key] = true
	DR.customers[key] = nil
	local s = DR.StrayIgnored(true)
	ok(s ~= nil, "stray found before 3 kicks")
	s.kicks = 3
	s.kickedAt = W.Now() - 20
	eq(DR.StrayIgnored(true), nil, "stray not offered for kick after 3 kicks")
	W.UnitName = origUnitName
	T.clean(w)
end)

-- guards Wuber/Drive/Plan.lua:139 (swap and->or: blocked trade still wires clickbutton)
test("mutation b15 plan tradeStep does not wire clickbutton when trade is blocked", function()
	local w, c, W, DR = makeDriver()
	DR.char().drive = true
	local cust = { name = "Dan Miller", key = "dan miller", state = "arrived", price = 5000, paid = 0 }
	DR.customers[cust.key] = cust
	DR.trade = { key = cust.key, ready = true, mine = 0, money = 5000, due = 5000 }
	local origBlocked = W.IsBlocked
	W.IsBlocked = function(cap) return cap == "trade" end
	local plan = DR.Plan()
	W.IsBlocked = origBlocked
	eq(plan.clickbutton, nil, "no clickbutton when trade capability is blocked")
	ok(plan.sub and plan.sub:find("trade window", 1, true) ~= nil, "tells driver to click Trade in trade window")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Drive/Ready.lua
---------------------------------------------------------------------------

-- guards Wuber/Drive/Ready.lua:98 (cmp <-> >=: BlockedList reverses alphabetical order)
test("mutation b15 ready BlockedList sorts blocked players alphabetically", function()
	local w, c, W, DR = makeDriver()
	DR.Blacklist("Zoe Rider", "no pay", true)
	DR.Blacklist("Ada Rider", "no pay", true)
	local list = DR.BlockedList()
	eq(#list, 2, "two blocked players")
	eq(list[1].key, "ada rider", "alphabetically first")
	eq(list[2].key, "zoe rider", "alphabetically second")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:126 (cmp <-> >=: Refuse ignores 600s throttle)
test("mutation b15 ready Refuse throttles repeat refusal whispers for 600s", function()
	local w, c, W, DR = makeDriver()
	DR.Blacklist("Dan Miller", "no pay", true)
	DR.Refuse("Dan Miller", "summon")
	local first = DR.refusals["dan miller"]
	ok(first ~= nil, "first refusal queued")
	local firstAt = first.at
	w:advance(100)
	DR.Refuse("Dan Miller", "summon")
	eq(DR.refusals["dan miller"].at, firstAt, "refusal not refreshed within 600s")
	w:advance(550)
	DR.Refuse("Dan Miller", "summon")
	ok(DR.refusals["dan miller"].at > firstAt, "refusal refreshed after 600s")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:139 (cmp <-> >=: BlockedAskToast ignores 60s throttle)
test("mutation b15 ready BlockedAskToast throttles repeat toasts for 60s", function()
	local w, c, W, DR = makeDriver()
	DR.Blacklist("Dan Miller", DR.NONPAY_REASON, true)
	eq(DR.BlockedAskToast("Dan Miller"), true, "first toast fires")
	w:advance(30)
	eq(DR.BlockedAskToast("Dan Miller"), false, "suppressed within 60s")
	w:advance(35)
	eq(DR.BlockedAskToast("Dan Miller"), true, "fires again after 60s")
	T.clean(w)
end)

-- guards Wuber/Drive/Ready.lua:344 (cmp >=-> <: Tick uses wrong HI interval for 5+ crew windows)
test("mutation b15 ready Tick uses 20s HI interval when crew has 5+ windows", function()
	local w, c, W, DR = makeDriver()
	DR.char().drive = true
	local origInGroup = W.InGroup
	W.InGroup = function() return true end
	local ch = DR.char()
	ch.crew = {
		{ key = "c1", name = "C1" },
		{ key = "c2", name = "C2" },
		{ key = "c3", name = "C3" },
		{ key = "c4", name = "C4" },
	}
	local hiCount = 0
	local origHello = DR.Hello
	DR.Hello = function(...)
		hiCount = hiCount + 1
		DR.lastHi = c.env.GetTime()
		return origHello(...)
	end
	DR.lastHi = c.env.GetTime() - 16
	DR.Tick()
	eq(hiCount, 0, "no HI at 16s when crew has 5 windows")
	DR.lastHi = c.env.GetTime() - 21
	DR.Tick()
	eq(hiCount, 1, "HI sent at 21s when crew has 5 windows")
	DR.Hello = origHello
	W.InGroup = origInGroup
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Drive/Mail.lua
---------------------------------------------------------------------------

-- guards Wuber/Drive/Mail.lua:115 (cmp <-> >=: MailLine accepts zero copper)
test("mutation b15 mail MailLine returns nil for zero copper", function()
	local w, c, W, DR = makeDriver()
	eq(DR.MailLine(0, "Anita Lift"), nil, "zero copper returns nil")
	ok(DR.MailLine(5000, "Anita Lift") ~= nil, "positive copper returns sentence")
	T.clean(w)
end)

-- guards Wuber/Drive/Mail.lua:217 (drop statement: MailScan guesses between two riders with same first name)
test("mutation b15 mail MailScan does not guess between two riders with same first name", function()
	local w, c, W, DR = makeDriver()
	DR.MailOwes({ name = "Dan Miller", key = "dan miller" }, 5000)
	DR.MailOwes({ name = "Dan Smith", key = "dan smith" }, 5000)
	w:mail(c, { sender = "Dan", money = 5000, subject = "Wuber" })
	w:openMailbox(c)
	w:advance(1)
	eq(DR.MailNote("Dan Miller"), nil, "ambiguous first name not attributed to Dan Miller")
	eq(DR.MailNote("Dan Smith"), nil, "ambiguous first name not attributed to Dan Smith")
	T.clean(w)
end)

-- guards Wuber/Drive/Mail.lua:238 (cmp <=-> >: MailScan counts COD mail as payment)
test("mutation b15 mail MailScan ignores COD mail", function()
	local w, c, W, DR = makeDriver()
	DR.MailOwes({ name = "Dan Miller", key = "dan miller" }, 5000)
	w:mail(c, { sender = "Dan Miller", money = 5000, cod = 5000, subject = "Wuber" })
	w:openMailbox(c)
	w:advance(1)
	eq(DR.MailNote("Dan Miller"), nil, "COD mail ignored")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/InFlight.lua
---------------------------------------------------------------------------

-- guards Wuber/UI/InFlight.lua:89 (cmp <-> >=: InFlight picks pricier driver on equal prominence)
test("mutation b15 inflight picks cheaper open driver on equal prominence", function()
	local w = T.newWorld({ clubs = true })
	local r = T.rider(w, T.DAN, { spot = "Durotar", screenW = 1024, screenH = 768 })
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local mod = W.Mod("UI.InFlight")
	r.env.UnitOnTaxi = function() return true end
	W.FlightLeft = function() return 180, "Orgrimmar" end
	UI.Drivers = function()
		return {
			{ key = "expensive", name = "Expensive Driver", state = "open", dest = "Orgrimmar", price = 9000 },
			{ key = "cheap", name = "Cheap Driver", state = "open", dest = "Orgrimmar", price = 4000 },
		}
	end
	UI.Prominence = function() return 1 end
	UI.SummonWait = function() return 30 end
	local shown = mod.Check()
	eq(shown, true, "in-flight card shown")
	local card = r.env.WuberInFlight
	ok(card ~= nil, "card frame exists")
	eq(card.key, "cheap", "cheaper driver selected on equal prominence")
	T.clean(w)
end)

-- guards Wuber/UI/InFlight.lua:125 (drop statement: clicking Don't show fails to save midFlight=false)
test("mutation b15 inflight clicking Dont show saves midFlight false", function()
	local w = T.newWorld({ clubs = true })
	local r = T.rider(w, T.DAN, { spot = "Durotar", screenW = 1024, screenH = 768 })
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local mod = W.Mod("UI.InFlight")
	r.env.UnitOnTaxi = function() return true end
	W.FlightLeft = function() return 180, "Orgrimmar" end
	UI.Drivers = function()
		return {
			{ key = "cheap", name = "Cheap Driver", state = "open", dest = "Orgrimmar", price = 4000 },
		}
	end
	UI.Prominence = function() return 1 end
	UI.SummonWait = function() return 30 end
	eq(mod.Check(), true, "in-flight card shown")
	local card = r.env.WuberInFlight
	ok(card and card.never, "Dont show link exists")
	r:clickOn(card.never)
	eq(W.db.midFlight, false, "midFlight saved as false")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Nameplates.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Nameplates.lua:75 (cmp ==-> ~=: db.plates=false fails to disable nameplate overlays)
test("mutation b15 nameplates db.plates false disables nameplate overlays", function()
	local w = T.newWorld()
	local r = T.rider(w, "Dan Miller", { zone = "Undercity" })
	local W = r.W
	local P = W.Plates
	local plate = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	r.env.C_NamePlate = { GetNamePlateForUnit = function() return plate end }
	r.env.UnitIsPlayer = function() return true end
	r.env.UnitIsUnit = function() return false end
	W.UnitName = function() return "Anita Lift" end
	W.IsCreator = function() return true end

	W.db.plates = false
	P.OnPlateAdded("nameplate1")
	eq(P.Count(), 0, "no overlay when db.plates is false")

	W.db.plates = true
	P.OnPlateAdded("nameplate1")
	eq(P.Count(), 1, "overlay attached when db.plates is true")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:223 (cmp >=-> <: Plates exceeds MAX_FRAMES cap of 10)
test("mutation b15 nameplates caps active overlays at MAX_FRAMES", function()
	local w = T.newWorld()
	local r = T.rider(w, "Dan Miller", { zone = "Undercity" })
	local W = r.W
	local P = W.Plates
	r.env.C_NamePlate = {
		GetNamePlateForUnit = function()
			return r.env.CreateFrame("Frame", nil, r.env.UIParent)
		end,
	}
	r.env.UnitIsPlayer = function() return true end
	r.env.UnitIsUnit = function() return false end
	W.UnitName = function(u) return "Creator " .. tostring(u) end
	W.IsCreator = function() return true end
	W.db.plates = true

	for i = 1, 12 do
		P.OnPlateAdded("nameplate" .. i)
	end
	eq(P.Count(), 10, "active overlays capped at 10")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Theme/Anim.lua
---------------------------------------------------------------------------

-- guards Wuber/Theme/Anim.lua:107 (if cond negated: scaleAnim scales frames containing text)
test("mutation b15 anim scaleAnim forces 1 to 1 scale on frames with text", function()
	local w = T.newWorld()
	local r = T.rider(w, "Dan Miller", { zone = "Undercity" })
	local W = r.W
	local Th = W.Theme
	local f = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local fs = Th.Text(f, "sub", "white")
	fs:SetText("Hello")
	local seen = {}
	local origCreate = f.CreateAnimationGroup
	f.CreateAnimationGroup = function(self, ...)
		local ag = origCreate(self, ...)
		local origCA = ag.CreateAnimation
		ag.CreateAnimation = function(s, kind, ...)
			local a = origCA(s, kind, ...)
			if kind == "Scale" then
				local origFrom = a.SetScaleFrom
				a.SetScaleFrom = function(selfA, fx, fy)
					seen.fromX, seen.fromY = fx, fy
					if origFrom then return origFrom(selfA, fx, fy) end
				end
				local origTo = a.SetScaleTo
				a.SetScaleTo = function(selfA, tx, ty)
					seen.toX, seen.toY = tx, ty
					if origTo then return origTo(selfA, tx, ty) end
				end
			end
			return a
		end
		return ag
	end
	Th.Animate.Pop(f, 0.2)
	eq(seen.fromX, 1, "text frame scale fromX forced to 1")
	eq(seen.toX, 1, "text frame scale toX forced to 1")
	T.clean(w)
end)
