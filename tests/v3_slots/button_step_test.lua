-- The big button does what its words say or nothing: "Summon Dan" is on show, Dan leaves in that moment, and the click must not summon Eve.
-- Such a click does nothing, the new words are there at once, and the next click works without any wait. The same rider and the same step:
-- the first click does it, as ever. Every scene changes the game and clicks in the same moment, before the button is drawn again.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local DRIVER, DAN, EVE = "Ana Smith", "Dan Miller", "Eve Moss"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local S = {}
S.__index = S
-- a Warlock who is open, with two friends at the portal and these riders in the group
local function sells(...)
	local w = T.newWorld()
	local d = w:addClient(DRIVER, { spot = "Undercity", class = "WARLOCK", shards = 10 })
	w:advance(10)
	local s = setmetatable({ w = w, d = d, W = d.W, DR = d.W.Drive, b = d.env.WuberDriveButton }, S)
	s.DR.SetOpen(true)
	w:advance(5)
	for _, name in ipairs({ ... }) do
		w:addBot(name, { spot = "Ratchet", class = "MAGE", money = 1000000 })
		w:botWhisper(name, d, "summon pls")
		w:advance(2)
		local c = assert(s.DR.customers[key(name)], name .. " is on the list")
		if not w:player(name).group then w:join(d.player, w:player(name)) end
		w:advance(2)
		c.state, c.greeted = "joined", true
	end
	s.DR.Changed()
	w:advance(3)
	return s
end
function S:title() return (self.b.title:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^.*$") end
function S:cast()
	local r = self.w.rituals and self.w.rituals[self.d.player.name]
	return r and r.target and r.target.name or nil
end
function S:press() return self.d:clickOn(self.b) end
-- everything a click of the button can do, as one line
function S:done()
	local w, g = self.w, self.d.player.group
	return ("cast on %s, whispers %d, group %d, group lines %d"):format(tostring(self:cast()), #w.whispers, g and #g.members or 0, #(w.groupPosts or {}))
end
function S:clean()
	eq(#(self.w.violations or {}), 0, "nothing blocked: " .. tostring((self.w.violations or {})[1]))
	T.clean(self.w)
end
local function other(name) return name == DAN and EVE or DAN end
local function first(name) return name:match("^%S+") end
-- the rider the words name, in full
function S:named()
	local short = self:title():match("^Summon (%S+)$")
	return short and (short == "Dan" and DAN or short == "Eve" and EVE) or error("no summon on show: " .. self:title(), 2)
end

for _, how in ipairs({
	{ "leaves the group", function(s, name) s.w:leave(name) end },
	{ "is taken off the list", function(s, name) s.DR.Remove(s.DR.customers[key(name)], "skip") end },
	{ "is skipped", function(s) s.DR.Skip() end },
}) do
	test("button step: the rider on show " .. how[1] .. " and the click comes in the same moment: nobody is summoned, the next click summons the next one", function()
		local s = sells(DAN, EVE)
		local on = s:named()
		local was = s:done()
		how[2](s, on)
		if how[1] == "leaves the group" then was = s:done() end
		local words = s:title()
		s:press()
		if words == "Summon " .. first(on) then
			eq(s:done(), was, "the click does nothing")
		else
			-- (Skip draws the button again by itself: then the words are the new ones already)
			eq(words, "Summon " .. first(other(on)), "control: the words before the click")
		end
		eq(s:title(), "Summon " .. first(other(on)), "the new words, at once")
		if s:cast() == nil then s:press() end
		eq(s:cast(), other(on), "the next click, without a wait")
		s.w:advance(2)
		s:clean()
	end)
end

test("button step: the same rider and the same step: the first click casts, also when a whisper to somebody else was added in that moment", function()
	for _, added in ipairs({ false, true }) do
		local s = sells(DAN, EVE)
		local on = s:named()
		if added then
			local pending = s.DR.Pending
			s.DR.Pending = function(...)
				local list = { unpack(pending(...) or {}) }
				list[#list + 1] = { c = s.DR.customers[key(other(on))], kind = "thanks" }
				return list
			end
		end
		s:press()
		eq(s:cast(), on, "the rider on show")
		eq(s:title(), "Summon " .. first(on), "the words")
		s.w:advance(2)
		s:clean()
	end
end)

test("button step: a summon on show and a rider's gold ready in that moment: the click takes no trade and casts on nobody, the next one accepts", function()
	local s = sells(DAN, EVE)
	local on = s:named()
	local pays = other(on)
	local c = s.DR.customers[key(pays)]
	c.price, c.state, c.arrivedAt = 5000, "arrived", s.d.env.GetTime()
	s.DR.Changed()
	s.w:advance(1)
	eq(s:named(), on, "control: the summon is on show")
	s.w:move(pays, "Undercity")
	ok(s.w:openTrade(s.w:player(pays), s.d), "control: the trade opens")
	s.w:advance(1)
	eq(s:named(), on, "control: an empty trade changes nothing")
	s.w:tradeMoney(s.w:player(pays), 5000)
	eq(s:named(), on, "control: the old words are still on show")
	s:press()
	eq(s:cast(), nil, "nobody is cast on")
	eq(s.d.player.trade.accepted[DRIVER], 0, "and nothing is accepted")
	ok(s:title():find("^Accept "), "the new words: " .. s:title())
	s:press()
	eq(s.d.player.trade.accepted[DRIVER], 1, "the next click accepts")
	s.w:advance(2)
	s:clean()
end)

test("button step: a trade on show that is called off in that moment: the click does not summon the next rider instead", function()
	local s = sells(DAN, EVE)
	local on = s:named()
	local pays = other(on)
	local c = s.DR.customers[key(pays)]
	c.price, c.state, c.arrivedAt = 5000, "arrived", s.d.env.GetTime()
	s.w:move(pays, "Undercity")
	ok(s.w:openTrade(s.w:player(pays), s.d), "control: the trade opens")
	s.w:tradeMoney(s.w:player(pays), 5000)
	s.w:advance(1)
	ok(s:title():find("^Accept "), "control: the trade is on show: " .. s:title())
	s.w:tradeCancel(s.w:player(pays))
	s:press()
	eq(s:cast(), nil, "nobody is cast on")
	eq(s:title(), "Summon " .. first(on), "the new words, at once")
	s:press()
	eq(s:cast(), on, "the next click")
	s.w:advance(2)
	s:clean()
end)

test("button step: nothing to do on show and a rider is due in that moment: the first click only shows it", function()
	local s = sells(DAN)
	local c = s.DR.customers[key(DAN)]
	c.state = "waiting"
	s.DR.Changed()
	s.w:advance(1)
	ok(not s:title():find("^Summon %S+$"), "control: no summon on show: " .. s:title())
	c.state = "joined"
	s:press()
	eq(s:cast(), nil, "nobody is cast on")
	eq(s:title(), "Summon Dan", "the words, at once")
	s:press()
	eq(s:cast(), DAN, "the next click")
	s.w:advance(2)
	s:clean()
end)

test("button step: of two whispers on show one is left: the first click sends it", function()
	local s = sells(DAN, EVE)
	local DR, list = s.DR, {}
	for i, n in ipairs({ DAN, EVE }) do
		DR.customers[key(n)].state = "waiting"
		list[i] = { c = DR.customers[key(n)], kind = "short" }
	end
	DR.Pending = function() return list end
	DR.Button.Refresh()
	eq(#(s.b.plan.marks or {}), 2, "control: two on show: " .. s:title())
	table.remove(list, 1)
	local n = #s.w.whispers
	s:press()
	eq(#s.w.whispers, n + 1, "one whisper, at the first click")
	s.w:advance(1)
	s:clean()
end)

test("button step: a fight: the button is empty in it whatever its words were, and the first click after it casts on the rider on show", function()
	local s = sells(DAN, EVE)
	local on = s:named()
	s.w:enterCombat(s.d)
	s.w:leave(on)
	local was = s:done()
	for _ = 1, 3 do
		s:press()
		s.w:advance(0.3)
	end
	eq(s:done(), was, "three clicks in the fight do nothing")
	eq(H.state[s.b].attrs.type, nil, "the button holds nothing")
	s.w:leaveCombat(s.d)
	eq(s:title(), "Summon " .. first(other(on)), "the words as the fight ends")
	s:press()
	eq(s:cast(), other(on), "the first click after it")
	s.w:advance(2)
	s:clean()
end)

test("button step: a fight begins right after a click that did nothing: the button is empty in the fight and whole after it", function()
	local s = sells(DAN, EVE)
	local on = s:named()
	s.w:leave(on)
	s:press()
	eq(s:cast(), nil, "control: the click did nothing")
	eq(H.state[s.b].attrs.type, "macro", "it is loaded again at once")
	s.w:enterCombat(s.d)
	s:press()
	eq(s:cast(), nil, "nothing in the fight")
	s.w:leaveCombat(s.d)
	s:press()
	eq(s:cast(), other(on), "the first click after it")
	s.w:advance(2)
	s:clean()
end)

-- a raid: this Warlock runs it and summons
test("button step: raid summons: the raider on show is taken off the list in that moment: nobody is summoned, the next click takes the next one", function()
	for _, same in ipairs({ true, false }) do
		local w = T.newWorld()
		local d = w:addClient(DRIVER, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 10 })
		local names = { DRIVER }
		for _, n in ipairs({ "Lea Dorn", "Kim Ford" }) do
			w:addBot(n, { spot = "Blackrock Mountain", class = "WARRIOR" })
			names[#names + 1] = n
		end
		for _, n in ipairs({ DAN, EVE, "Gus Hill" }) do
			w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" })
			names[#names + 1] = n
		end
		w:group(names)
		T.settle(w)
		local s = setmetatable({ w = w, d = d, W = d.W, DR = d.W.Drive, b = d.env.WuberDriveButton }, S)
		ok(s.DR.SetMode("raid"), "control: raid summons")
		s.DR.RaidPick(DRIVER, true)
		ok(s.DR.SetOpen(true), "Start")
		w:advance(3)
		s.DR.RaidAdd(DAN)
		s.DR.RaidAdd(EVE)
		w:advance(3)
		local on = s:named()
		if not same then s.DR.RaidDrop(on, "hand") end
		local was = s:done()
		s:press()
		if same then
			eq(s:cast(), on, "the same raider: the first click")
		else
			eq(s:done(), was, "the click does nothing")
			eq(s:title(), "Summon " .. first(other(on)), "the new words, at once")
			s:press()
			eq(s:cast(), other(on), "the next click")
		end
		w:advance(2)
		s:clean()
	end
end)
