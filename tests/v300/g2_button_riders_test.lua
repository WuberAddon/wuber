-- 3.0.0: small things around the big button: who Skip may take off the list, whose greeting the click says, whom the scroll watch leaves
-- alone, what a rider's words mean, and which day a confirmed summon counts for.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN, MAGE = P.RIDER2, "Mira Moss"

local function open()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	return w, d, d.W.Drive
end
local function joined(name, class, before)
	local w, d, DR = open()
	if before then before(DR) end
	w:addBot(name, { spot = "Orgrimmar", class = class, acceptsInvites = true })
	w:botWhisper(name, d, "summon to Ratchet pls")
	P.wait(w, 40, name .. " joins", function() return P.rowState(d, name) == "joined" end)
	return w, d, DR, P.row(d, name)
end

test("v300 skip: nobody is skipped while their portal is up, also when a whisper to them comes next and the ride is free", function()
	local w, d, DR, dan = joined(DAN, "WARRIOR")
	ok(DR.GiftRide(dan), "a gift")
	DR.button.plan = { marks = { { c = dan, kind = "where" } } }
	eq(DR.CanSkip(), true, "control: before the summon Skip may")
	dan.state = "summoning"
	eq(DR.CanSkip(), false, "the portal is up")
	DR.Mode = function() return "raid" end
	DR.button.plan = { marks = { { c = { key = "ra raider", name = "Ra Raider", state = "summoning" }, kind = "raidsum" } } }
	eq(DR.CanSkip(), false, "nor a raider")
	T.clean(w)
end)

test("v300 greeting by itself is on, and the rider drives as well: no line goes by itself to them, so the click greets", function()
	local w, d, DR, dan = joined(DAN, "WARRIOR", function(DR) DR.SetLineOn("greet", true) end)
	eq(DR.LineTakes("greet", dan), true, "control: it goes by itself")
	local real = d.W.HeardDriver
	d.W.HeardDriver = function(k) return k == dan.key or real(k) end
	eq((DR.CanLine("greet", dan)), false, "control: here it does not")
	eq(DR.LineTakes("greet", dan), false, "so it is the click's")
	ok(DR.Plan().greets, "and the button holds it")
	T.clean(w)
end)

test("v300 scroll: a guild member who is spared is so too when they are off the list before the cast ends", function()
	local w, d, DR, c = joined(MAGE, "MAGE")
	c.spared = true
	local unit = DR.units[c.key]
	d:fire("UNIT_SPELLCAST_START", unit, "Cast-1", DR.SCROLL_SPELL_ID)
	w:advance(1)
	eq(DR.BlockEntry(c.key), nil, "control: spared")
	DR.customers[c.key] = nil
	d:fire("UNIT_SPELLCAST_SUCCEEDED", unit, "Cast-1", DR.SCROLL_SPELL_ID)
	eq(DR.scrollAbuse[c.key].status, "hopped with a scroll", "control: seen")
	eq(DR.BlockEntry(c.key), nil, "not blocked")
	T.clean(w)
end)

test("v300 scroll: no warning about a Mage of the guild whose ride is free and who walks up", function()
	local w, d, DR, c = joined(MAGE, "MAGE")
	c.guildHouse = true
	eq(DR.OnArrivalWithoutSummon(c), false, "nothing to warn of")
	c.guildHouse = nil
	eq(DR.OnArrivalWithoutSummon(c), true, "control: a ride with a fare")
	T.clean(w)
end)

test("v300 another place: words that say where they are, or are not, do not ask for ours", function()
	local w, d, DR, dan = joined(DAN, "WARRIOR")
	local function say(text) w:botWhisper(DAN, d, text) w:advance(0.5) end
	for _, text in ipairs({ "just left ratchet", "not ratchet", "omw to ratchet" }) do
		dan.wants = nil
		say("to uc")
		eq(dan.wants, "Undercity", "control: another place")
		say(text)
		eq(dan.wants, "Undercity", text)
	end
	for _, text in ipairs({ "ratchet pls", "ratchet is fine", "summon to ratchet from org", "can u do ratchet instead" }) do
		dan.wants = "Undercity"
		say(text)
		eq(dan.wants, nil, text)
	end
	T.clean(w)
end)

test("v300 false lead: a line without a Latin letter can be marked, and only that line", function()
	local w, d, DR = open()
	local a, b = "\208\191\209\128\208\184\208\183\209\139\208\178", "\208\191\209\128\208\184\208\178\208\181\209\130"
	local c = { state = "lead", name = DAN, key = P.key(DAN), msg = a }
	eq(DR.CanFalseLead(c), true, "offered")
	eq(DR.MarkFalseLead(c), true, "marked")
	eq(DR.FalseLead(DAN, a), true, "no lead again")
	eq(DR.FalseLead(DAN, b), false, "their other words are")
	T.clean(w)
end)

test("v300 rank: one summon a day for each rider, by the server's day, whatever this PC's clock says", function()
	local w = T.newWorld()
	w:skipRealClock(35 * 86400)
	local d = T.driver(w, T.ANITA)
	w:advance(3)
	local n = 0
	local function land()
		n = n + 1
		local list = d.W.Drive.customers
		list["dan miller"] = { key = "dan miller", name = DAN, wuberRide = "r" .. n, tries = 1, state = "arrived" }
		local counted = d.W.Mod("Drive.Rank").heard("Dan Miller", "Dan Miller", "dan miller", { "r" .. n })
		list["dan miller"] = nil
		return counted
	end
	ok(land(), "the first")
	local real = d.env.time
	for _, off in ipairs({ 86400, -86400, 3 * 86400, 0 }) do
		d.env.time = function(t) if t then return real(t) end return real() + off end
		eq(land(), false, "the same day, the PC's clock off by " .. off)
	end
	d.env.time = real
	w:skipRealClock(86400)
	eq(land(), true, "the next day")
	eq(d.W.Drive.RankCount(), 2)
	d.W.Char().rank.seen["dan miller"] = 9e5
	w:skipRealClock(86400)
	eq(land(), true, "a day far ahead in the saved file holds nobody back")
	T.clean(w)
end)

test("v300 alert character: the game cannot show the question now: that is no No, and it is asked again", function()
	local w = T.newWorld()
	local c = T.rider(w, "Wuber Rocks", { spot = "Orgrimmar", class = "MAGE" })
	c.answersAlert = false
	T.settle(w)
	local function hello() c:fire("CHAT_MSG_ADDON", "WUBERT", "BH~1~Taxi~ana smith~Swap Here~2.9.6", "WHISPER", T.ANA) end
	local show = c.env.StaticPopup_Show
	c.env.StaticPopup_Show = function(which, _, _, data) c.env.StaticPopupDialogs[which].OnCancel(nil, data) return nil end
	hello()
	c.env.StaticPopup_Show = show
	hello()
	ok(c.env.StaticPopup_FindVisible("WUBER_ALERT_WINDOW"), "asked again")
	c.env.StaticPopup_Hide("WUBER_ALERT_WINDOW")
	c.env.StaticPopupDialogs["WUBER_ALERT_WINDOW"].OnCancel(nil, nil, "clicked")
	hello()
	eq(c.env.StaticPopup_FindVisible("WUBER_ALERT_WINDOW"), nil, "a real No stands")
	T.clean(w)
end)
