-- 3.0.0: one open sign and one price for a crew. Open or Close clicked in any Warlock window of the crew counts in all of them,
-- whoever leads the group and whoever is the captain, and it stays so when somebody joins or settings are said again (the newest
-- click counts, DR.HeardSign). The price is the captain's; between windows marked as my own it is the one typed last. A player's
-- window that is another crew's captain, a clicker and an older Wuber change no more than before. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DEE, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward", "Dan Miller", "Eve Moss"
local SPOT = "Undercity"
local PRICE = 50000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana is the captain, Bea and Cal are Warlocks of her crew, Dee clicks. o.lead: who leads; o.away: who is not in the group yet;
-- o.runner: Ana is a Mage; o.own: { [who] = whose window they marked as their own }; o.two: Bea is a captain of her own crew
local function crew(o)
	o = o or {}
	local s = { w = H.NewWorld({}), cl = {}, D = {}, said = {} }
	local class = { [ANA] = o.runner and "MAGE" or "WARLOCK", [BEA] = "WARLOCK", [CAL] = "WARLOCK", [DEE] = "MAGE" }
	for _, n in ipairs({ ANA, BEA, CAL, DEE }) do
		local mates = {}
		for _, m in ipairs({ ANA, BEA, CAL, DEE }) do
			if m ~= n then mates[#mates + 1] = { name = m, role = class[m] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		local own = o.own and o.own[n]
		s.cl[n] = s.w:addClient(n, { spot = SPOT, class = class[n], shards = 10, saved = { Wuber = { chars = { [key(n)] = {
			crew = mates, captain = (n == ANA or o.two and n == BEA) and "" or ANA, wizard = true, price = PRICE,
			runner = n == ANA and o.runner or nil, summoners = n == ANA and o.runner and { BEA, CAL } or nil,
			bookOwn = own and { [key(own)] = true } or nil } } } } })
		s.D[n], s.said[n] = s.cl[n].W.Drive, {}
		local print = s.cl[n].W.Print
		s.cl[n].W.Print = function(text, ...) table.insert(s.said[n], tostring(text)) return print(text, ...) end
	end
	for _, n in ipairs({ DAN, EVE }) do s.w:addBot(n, { spot = SPOT, class = "ROGUE" }) end
	function s.group(lead, more)
		local all = { lead }
		for _, n in ipairs({ ANA, BEA, CAL, DEE }) do if n ~= lead and n ~= s.away then all[#all + 1] = n end end
		for _, n in ipairs(more or {}) do all[#all + 1] = n end
		s.w:group(all)
	end
	function s.wait(t) s.w:advance(t or 3) end
	function s.lines(n, what)
		local c = 0
		for _, t in ipairs(s.said[n]) do if t:find(what, 1, true) then c = c + 1 end end
		return c
	end
	function s.all(on, tag, but)
		for _, n in ipairs({ ANA, BEA, CAL, DEE }) do if n ~= but then eq(s.D[n].IsOpen(), on, tag .. ": " .. n .. (on and " is open" or " is closed")) end end
	end
	function s.prices(copper, tag) for _, n in ipairs({ ANA, BEA, CAL }) do eq(s.D[n].char().price, copper, tag .. ": the price at " .. n) end end
	-- everything that says settings again: somebody joins, each window's settings, a hello that asks for them
	function s.again(lead)
		s.group(lead, { DAN }) s.wait(8)
		for _, n in ipairs({ ANA, BEA, CAL, DEE }) do s.D[n].SendConfig() s.wait(1) end
		s.D[CAL].Hello(true) s.wait(12)
		s.group(lead, { DAN, EVE }) s.wait(20)
	end
	s.away = o.away
	if o.lead then s.group(o.lead) end
	s.wait(20)
	return s
end

test("one sign 300: Open and Close in any Warlock window count in every window, whoever leads, and stay", function()
	for _, runner in ipairs({ false, true }) do
		for _, lead in ipairs({ ANA, BEA, CAL, DEE }) do
			for _, who in ipairs({ ANA, BEA, CAL }) do
				local tag = (runner and "a Mage runs it, " or "") .. lead .. " leads, " .. who .. " clicks"
				local s = crew({ lead = lead, runner = runner or nil })
				-- the captain opened and closed in this group: the start of the player's fault
				s.D[ANA].SetOpen(true) s.wait(6) s.D[ANA].SetOpen(false) s.wait(6)
				s.all(false, tag .. ", the captain closed")
				ok(s.D[who].SetOpen(true), tag .. ": Open")
				s.wait(6)
				s.all(true, tag .. ", Open")
				s.again(lead)
				s.all(true, tag .. ", Open and everything said again")
				s.D[who].SetOpen(false)
				s.wait(6)
				s.all(false, tag .. ", Close")
				s.again(lead)
				s.all(false, tag .. ", Close and everything said again")
				s.prices(PRICE, tag)
				T.clean(s.w)
			end
		end
	end
end)

test("one sign 300: the captain hears once who opened and who closed", function()
	local s = crew({ lead = BEA })
	for _ = 1, 3 do s.D[CAL].SetOpen(true) s.wait(6) s.D[CAL].SetOpen(false) s.wait(6) end
	eq(s.lines(ANA, "Cal Brown pressed Open, so you are open too."), 1, "opened")
	eq(s.lines(ANA, "Cal Brown stopped driving, so you are closed too."), 1, "closed")
	T.clean(s.w)
end)

-- (the maintainer, 24 Dec 2026: the main driver presses Close, the others close too and read who did it)
test("one sign 300: the captain presses Close: everybody else in the crew closes too and reads it once", function()
	local LINE = "Ana Smith stopped driving, so you are closed too."
	for _, lead in ipairs({ ANA, BEA }) do
		local s = crew({ lead = lead })
		for _, n in ipairs({ BEA, CAL, DEE }) do eq(s.lines(n, "stopped driving"), 0, lead .. " leads: nobody pressed anything yet: " .. n) end
		for _, opener in ipairs({ BEA, ANA }) do
			ok(s.D[opener].SetOpen(true), "setup: open") s.wait(6)
			s.D[ANA].SetOpen(false) s.wait(6)
			s.all(false, lead .. " leads, " .. opener .. " opened, the captain closed")
		end
		s.again(lead)
		for _, n in ipairs({ BEA, CAL, DEE }) do
			eq(s.lines(n, LINE), 1, lead .. " leads: " .. n .. " reads it once") eq(s.lines(n, "stopped driving"), 1, lead .. " leads: and no other name: " .. n)
		end
		eq(s.lines(ANA, "stopped driving"), 0, lead .. " leads: the captain knows")
		T.clean(s.w)
	end
end)

test("one sign 300: a crew mate who comes to a crew that is closed already reads nothing", function()
	local s = crew({ lead = ANA, away = BEA })
	s.D[ANA].SetOpen(true) s.wait(6) s.D[ANA].SetOpen(false) s.wait(6)
	s.away = nil
	s.group(ANA) s.wait(20)
	s.all(false, "she came")
	eq(s.lines(BEA, "stopped driving"), 0, "her window was not open")
	T.clean(s.w)
end)

test("one sign 300: a crew that opened before its captain came stays open, also when the captain had closed alone", function()
	for _, closed in ipairs({ false, true }) do
		local s = crew({ lead = BEA, away = ANA })
		if closed then s.D[ANA].SetOpen(true) s.wait() end
		ok(s.D[BEA].SetOpen(true), "setup: Bea opens")
		s.wait()
		if closed then s.D[ANA].SetOpen(false) s.wait() end
		s.away = nil
		s.group(BEA) s.wait(20)
		s.all(true, "the captain came" .. (closed and " after a Close of their own" or ""))
		s.again(BEA)
		s.all(true, "later")
		T.clean(s.w)
	end
end)

test("one sign 300: a captain who was away hears what was clicked meanwhile", function()
	for _, on in ipairs({ true, false }) do
		local s = crew({ lead = BEA })
		s.D[ANA].SetOpen(not on) s.wait(6)
		local saved, p = s.cl[ANA].env.WuberDB, s.cl[ANA]
		s.w:closeClient(p, false)
		s.wait(2)
		s.D[BEA].SetOpen(on) s.wait(6)
		s.cl[ANA] = s.w:addClient(ANA, { saved = { Wuber = saved }, class = "WARLOCK", keepChannels = true, realm = p.realm })
		s.D[ANA] = s.cl[ANA].W.Drive
		s.wait(25)
		s.all(on, on and "opened meanwhile" or "closed meanwhile")
		T.clean(s.w)
	end
end)

test("one sign 300: a /reload in any window changes nothing", function()
	for _, who in ipairs({ ANA, BEA, CAL }) do
		for _, on in ipairs({ true, false }) do
			local s = crew({ lead = BEA })
			s.D[CAL].SetOpen(not on) s.wait(6) s.D[CAL].SetOpen(on) s.wait(6)
			s.cl[who] = s.w:reload(s.cl[who])
			s.D[who] = s.cl[who].W.Drive
			s.wait(25)
			s.all(on, who .. " reloaded")
			T.clean(s.w)
		end
	end
end)

test("one sign 300: Open and Close clicked in the same moment end the same everywhere", function()
	for _, pair in ipairs({ { ANA, BEA }, { BEA, ANA }, { BEA, CAL }, { CAL, BEA } }) do
		local s = crew({ lead = BEA })
		s.D[ANA].SetOpen(true) s.wait(6)
		s.D[pair[2]].SetOpen(false) s.D[pair[2]].SetOpen(true)
		s.D[pair[1]].SetOpen(false)
		s.wait(12)
		s.all(s.D[ANA].IsOpen(), pair[1] .. " and " .. pair[2])
		T.clean(s.w)
	end
end)

test("one sign 300: a clicker, a click from the future and somebody else's crew open and close nothing", function()
	local s = crew({ lead = DEE })
	local now = s.cl[ANA].env.GetServerTime() - 1700000000 -- (as Drive.Service counts)
	local function cfg(from, open, at) s.D[from].Send("CFG", open, PRICE, 9, 0, "off", "", "", "sell", 0, 0, 0, "", "", "", "", "", "", "", at, 0) s.wait(3) end
	cfg(DEE, 1, now + 5)
	eq(s.D[ANA].IsOpen(), false, "the clicker who leads")
	cfg(BEA, 1, now + 86400)
	eq(s.D[ANA].IsOpen(), false, "a time still to come")
	T.clean(s.w)
	-- two captains, each with the other in the crew list
	s = crew({ lead = ANA, two = true })
	s.D[ANA].SetOpen(true) s.wait(2)
	s.D[BEA].SetOpen(true) s.wait(2) s.D[BEA].SetOpen(false) s.wait(6)
	eq(s.D[ANA].IsOpen(), true, "another captain's Close is theirs alone")
	s.D[ANA].SetPrice(70000) s.wait(6)
	eq(s.D[BEA].char().price, PRICE, "and so is their price")
	T.clean(s.w)
end)

test("one sign 300: saying yes to a crew offer while open does not open the captain", function()
	local s = crew()
	s.D[BEA].LeaveCrew() s.wait(3)
	ok(s.D[BEA].SetOpen(true), "setup: Bea drives alone")
	s.D[ANA].OfferCrew(BEA) s.wait(3)
	ok(s.D[BEA].AnswerOffer(ANA, true), "setup: yes")
	s.group(ANA) s.wait(20)
	eq(s.D[ANA].IsOpen(), false, "the captain did not click, nor did Bea in this crew")
	T.clean(s.w)
end)

test("one sign 300: another addon takes over in a member's window: the crew stays open", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetOpen(true) s.wait(6)
	s.D[BEA].SetOpen(false, nil, true) s.wait(6)
	eq(s.D[ANA].IsOpen(), true, "nobody clicked Close")
	T.clean(s.w)
end)

test("one sign 300: beside an older Wuber the older rules hold", function()
	-- an older captain's settings have no such fields: a member follows them
	local s = crew({ lead = BEA })
	s.D[BEA].SetOpen(true) s.wait(6)
	s.D[ANA].Send("CFG", 0, 60000, 9, 0, "off", "", "", "sell", 0, 0, 0) s.wait(2)
	eq(s.D[BEA].IsOpen(), false, "the older captain's sign")
	eq(s.D[BEA].char().price, 60000, "and price")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- The price
---------------------------------------------------------------------------

local LINE = "Follows your driver's setting."

test("one price 300: a member's typed price changes nothing in the crew, and one line says whose counts", function()
	for _, lead in ipairs({ ANA, BEA }) do
		local s = crew({ lead = lead })
		s.D[BEA].SetOpen(true) s.wait(6)
		local copper, _, why = s.D[BEA].SetPrice(30000)
		eq(copper, PRICE, "still the captain's") eq(why, "captain", "and why")
		s.wait(6)
		s.prices(PRICE, lead .. " leads")
		-- the sheet: the line stands under the box, and Save says it with the price
		local Sheets, toasts = s.cl[BEA].W.Mod("UI.Driver.Sheets"), {}
		local form = { price = "3g", mode = "here", place = "", also = "", name = s.D[BEA].char().service or "" }
		local d = Sheets.Data({ view = "price", form = form }, {})
		eq(d.priceNote, LINE, "under the box") eq(d.noteTone, "warn", "seen when another price is typed")
		local toast = s.cl[BEA].W.UI.Toast
		s.cl[BEA].W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return toast(t, ...) end
		Sheets.Acts.savePrice(form)
		s.wait(6)
		eq(#toasts, 1, "one line") ok(toasts[1]:find(LINE, 1, true), tostring(toasts[1]))
		s.prices(PRICE, "after Save")
		s.D[ANA].SetPrice(70000) s.wait(6)
		s.prices(70000, "the captain's new price")
		eq(Sheets.Data({ view = "price", form = nil }, {}).noteTone, "quiet", "nothing typed: quiet")
		T.clean(s.w)
	end
end)

test("one price 300: windows marked as my own: the price typed last in any of them counts in all, and stays", function()
	local s = crew({ lead = BEA, own = { [ANA] = BEA, [BEA] = ANA } })
	s.D[BEA].SetOpen(true) s.wait(6)
	eq(s.D[BEA].SetPrice(30000), 30000, "typed in the member's window") s.wait(8)
	s.prices(30000, "the member's")
	s.again(BEA)
	s.prices(30000, "said again")
	s.D[ANA].SetPrice(40000) s.wait(8)
	s.prices(40000, "then the captain's")
	s.again(BEA)
	s.prices(40000, "said again")
	s.group(ANA) s.wait(5)
	s.D[BEA].SetPrice(20000) s.wait(8)
	s.prices(20000, "typed by one who does not lead")
	s.all(true, "all the time")
	T.clean(s.w)
end)

test("one price 300: marked on one side only, or typed while the captain was away: the captain's comes back with one line", function()
	local s = crew({ lead = BEA, own = { [BEA] = ANA } })
	s.D[BEA].SetPrice(30000) s.wait(12)
	s.prices(PRICE, "Ana marked nobody")
	eq(s.lines(BEA, LINE), 1, "one line")
	s.again(BEA)
	s.prices(PRICE, "later") eq(s.lines(BEA, LINE), 1, "still one")
	T.clean(s.w)
	s = crew({ lead = BEA, away = ANA })
	eq(s.D[BEA].SetPrice(30000), 30000, "no captain here: it counts") s.wait(3)
	eq(s.D[CAL].char().price, 30000, "for the crew that is here")
	s.away = nil
	s.group(BEA) s.wait(20)
	s.prices(PRICE, "the captain came")
	eq(s.lines(BEA, LINE), 1, "one line again")
	T.clean(s.w)
end)

test("one price 300: leaving the crew gives the own price back", function()
	local s = crew({ lead = ANA })
	s.D[ANA].SetPrice(70000) s.wait(6)
	eq(s.D[BEA].char().price, 70000, "setup: the captain's")
	s.D[BEA].LeaveCrew() s.wait(2)
	eq(s.D[BEA].char().price, PRICE, "my own")
	eq(s.D[BEA].SetPrice(30000), 30000, "and mine to set")
	T.clean(s.w)
end)

test("one sign 300: the clicks' times are whole in the longest settings message, or not said at all", function()
	local s = crew({ lead = ANA })
	for i = 1, 14 do s.D[ANA].char().stations["Somewhere Far Away " .. i] = false end
	for _, open in ipairs({ true, false }) do
		s.D[ANA].SetOpen(open) s.wait(3)
		for i = #s.w.addonLog, 1, -1 do
			local e = s.w.addonLog[i]
			if e.from == ANA and e.text:find("^CFG~") then ok(#e.text <= 250, "at most 250 bytes: " .. #e.text) break end
		end
		eq(s.D[BEA].IsOpen(), open, "the member follows")
	end
	T.clean(s.w)
end)
