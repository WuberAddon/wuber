-- tests/v3_slots_console/line_test.lua: the line over the big button: the state, the clock, the shards, the fare and the day's take (or Skip) on
-- one line, always. What gives way when room is short, in which order, and that the same words give the same line whatever stood before. It
-- never takes a second line, so nothing under it ever moves for it. (3.0.0: takes the place of tests/look260/f6_status_plan_test.lua, whose line
-- moved the fare to a row of its own.) Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P = X.P

---------------------------------------------------------------------------
-- The plan alone: typed widths
---------------------------------------------------------------------------

local function planner()
	local w = T.newWorld()
	local c = w:addClient("Pip Rider", { spot = "Undercity", class = "WARLOCK", shards = 14 })
	T.settle(w)
	return w, c.W.Mod("UI.Driver.State").planStatus
end
-- widths with the air beside them: { whole, the price with WUBER HOUR, the price alone }, each at three sizes; the take with "today" and without
local function widths(room, o)
	o = o or {}
	return { room = room, clock = o.clock or 0, fuel = 50, skip = o.skip, fare = o.fare ~= false and { { 150, 130, 118 }, o.hour and { 100, 88, 80 } or nil, { 60, 55, 50 }, o.hour and { 99, 99, 65 } or nil } or nil,
		take = { full = { 86, 86, 80 }, short = { 50, 50, 46 } } }
end
-- a plan in words
local WHICH, SIZE = { "whole", "hour", "price", "hour under it" }, { "", " small", " smaller" }
local function line(m, r)
	return table.concat({ m.fare and "fare " .. WHICH[r[1]] .. SIZE[r[2]] or "no fare", m.skip and "skip" or r[3] and "take " .. r[3] or "no take", (m.clock == 0 or r.noClock) and "no clock" or "clock",
		r.noFuel and "no shards" or "shards" }, ", ")
end
-- the lines the plan gives from much room to none, each with the least room it still has
local function sequence(plan, o)
	local out, last = {}, nil
	for room = 420, 0, -1 do
		local m = widths(room, o)
		local r, left = plan(m)
		local text = line(m, r)
		if text ~= last then
			for _, s in ipairs(out) do ok(s.text ~= text, "it never comes back to a line it gave up: " .. text) end
			out[#out + 1] = { text = text }
			last = text
		end
		out[#out].room = room
		ok(left >= 0 or #out > 1 and text:find("no shards", 1, true), "room " .. room .. ": what it keeps has room: " .. text .. ", " .. left)
	end
	return out
end
local function expect(got, want)
	local a, b = {}, {}
	for i, s in ipairs(got) do a[i] = s.room .. " " .. s.text end
	for i, s in ipairs(want) do b[i] = s end
	eq(table.concat(a, "\n"), table.concat(b, "\n"), "what gives way, and at which width")
end

test("slots-console line: what gives way when room is short, in this order and at these widths", function()
	local w, plan = planner()
	-- open, no clock
	expect(sequence(plan), {
		"286 fare whole, take full, no clock, shards",
		"250 fare whole, take short, no clock, shards",
		"230 fare whole small, take short, no clock, shards",
		"214 fare whole smaller, take short, no clock, shards",
		"200 fare whole, no take, no clock, shards",
		"180 fare whole small, no take, no clock, shards",
		"168 fare whole smaller, no take, no clock, shards",
		"160 fare price, take short, no clock, shards",
		"110 fare price, no take, no clock, shards",
		"100 fare price smaller, no take, no clock, shards",
		"0 fare price smaller, no take, no clock, no shards",
	})
	-- with the part-time clock, which goes only when the price alone has no room beside it
	expect(sequence(plan, { clock = 40 }), {
		"326 fare whole, take full, clock, shards",
		"290 fare whole, take short, clock, shards",
		"270 fare whole small, take short, clock, shards",
		"254 fare whole smaller, take short, clock, shards",
		"240 fare whole, no take, clock, shards",
		"220 fare whole small, no take, clock, shards",
		"208 fare whole smaller, no take, clock, shards",
		"200 fare price, take short, clock, shards",
		"150 fare price, no take, clock, shards",
		"140 fare price smaller, no take, clock, shards",
		"110 fare price, no take, no clock, shards",
		"100 fare price smaller, no take, no clock, shards",
		"0 fare price smaller, no take, no clock, no shards",
	})
	T.clean(w)
end)

test("slots-console line: Skip stands in the take's place and never gives way; a helper's line without a fare keeps its take", function()
	local w, plan = planner()
	for room = 0, 420, 5 do
		local m = widths(room, { skip = 70, clock = 40 })
		local text = line(m, (plan(m)))
		ok(text:find("skip", 1, true) and not text:find("take", 1, true), "room " .. room .. ": " .. text)
	end
	for room = 140, 420, 5 do
		local m = widths(room, { fare = false })
		eq(line(m, (plan(m))), "no fare, take " .. (room >= 136 and "full" or "short") .. ", no clock, shards", "no fare, room " .. room)
	end
	T.clean(w)
end)

test("slots-console line: WUBER HOUR's words outlast the place's name, and the price outlasts both", function()
	local w, plan = planner()
	local seen = {}
	for _, s in ipairs(sequence(plan, { hour = true })) do seen[#seen + 1] = s.text:match("^fare (%a+)") end
	eq(table.concat(seen, " "):gsub("(%a+) %1", "%1"):gsub("(%a+) %1", "%1"):gsub("(%a+) %1", "%1"), "whole hour price", "the fare's words from much room to none")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The line on the screen, with the shipped fonts' own letter widths
---------------------------------------------------------------------------

local function near(a, b) return math.abs(a - b) < 0.6 end
-- the parts on the line now: whole, side by side in their order, inside the line
local function whole(s, what)
	local v = s.D.ui.console
	local line_, last = H.rect(v.status), nil
	local words = { { "the state", v.status.word, v.status.word }, { "the clock", v.clock, v.clock.label }, { "the shards", v.status.fuel, v.status.fuel.num },
		{ "the fare", v.fare, v.fare.text }, { "the take's gold", v.status.gold, v.status.gold }, { "the take's rides", v.status.rides, v.status.rides }, { "Skip", v.skip, v.skip.label } }
	ok(H.visible(v.status.fuel), what .. ": the shards are always there")
	ok(what:find("999999999", 1, true) or not s.g.data.clock or H.visible(v.clock), what .. ": and the clock that runs")
	for _, p in ipairs(words) do
		local f, fs = p[2], p[3]
		if H.visible(f) and (fs:GetText() or "") ~= "" then
			local r = H.rect(f)
			ok(r.l >= line_.l - 0.6 and r.l + r.w <= line_.l + line_.w + 0.6, what .. ": " .. p[1] .. " is inside the line")
			ok(fs:IsTruncated() ~= true and fs:GetStringWidth() <= fs:GetWidth() + 0.6, ("%s: %s stands whole: \"%s\" %.1f in %.1f"):format(what, p[1], P.plain(fs:GetText()), fs:GetStringWidth(), fs:GetWidth()))
			local two = p[1] == "the state" or p[1] == "the fare" and (fs:GetText() or ""):find("\n", 1, true) ~= nil
			ok(fs:GetNumLines() == 1 or two and fs:GetNumLines() == 2, what .. ": " .. p[1] .. " is one line, a long state two, and WUBER HOUR under its price")
			if last then ok(r.l >= last.right - 0.6, ("%s: %s starts right of %s: %.1f, %.1f"):format(what, p[1], last.name, r.l, last.right)) end
			last = { name = p[1], right = r.l + r.w }
		end
	end
end
-- the line as it stands, to compare
local function look(s)
	local v, out = s.D.ui.console, {}
	for name, f in pairs({ word = v.status.word, clock = v.clock, fuel = v.status.fuel, fare = v.fare, gold = v.status.gold, rides = v.status.rides, skip = v.skip }) do
		local r = H.visible(f) and H.rect(f)
		local fs = f.text or f.label or f.num or f
		out[#out + 1] = r and ("%s %.1f %.1f %s %s"):format(name, r.l, r.w, tostring(fs.wuberPx), tostring(fs.GetText and fs:GetText())) or name .. " away"
	end
	table.sort(out)
	return table.concat(out, "; ")
end
local function stands(s)
	local v, out = s.D.ui.console, {}
	for i, f in ipairs({ v.status, v.hero, v.slot, v.open, v.scroll }) do
		local r = H.rect(f)
		out[i] = ("%.1f %.1f %.1f"):format(r.l, r.b, r.h)
	end
	return table.concat(out, "; ")
end

local RIDER = X.scene.rider
local STATES = {}
for _, place in ipairs({ "Ratchet", "Undercity", "Light's Hope Chapel" }) do
	for _, price in ipairs({ 10000, 15000, 125000, 999999999 }) do
		for _, today in ipairs({ { 0, 0 }, { 16, 1234500 }, { 9999, 999999999 } }) do
			STATES[#STATES + 1] = { ("%s, %d, %d rides"):format(place, price, today[1]), { dest = place, price = price, today = today } }
		end
	end
end
for _, st in ipairs({ { "closed", { closed = true } }, { "paused", { paused = true } }, { "last ride", { last = 3, price = 15000 } }, { "WUBER HOUR", { hour = true, price = 6700, today = { 3, 15000 } } }, { "WUBER HOUR and Skip", { hour = true, price = 6700, next = RIDER("Dan Miller", "joined") } },
	{ "last ride, with a clock", { last = 3, price = 15000, clock = 30, left = 28 } }, { "a clock", { clock = 30, left = 28 } }, { "a long clock and Skip", { clock = 60, left = 59, next = RIDER("Dan Miller", "joined") } }, { "Gift ride", { next = RIDER("Eve Moss", "waiting", { tries = 1 }) } },
	{ "two places", { places = 2, price = 15000 } }, { "a helper", { helper = true } } }) do STATES[#STATES + 1] = st end

for _, lang in ipairs({ { "English" }, { "German", "deDE" }, { "Russian", "ruRU" } }) do
	test("slots-console line: every part on it stands whole, in its order, and nothing under it ever moves, " .. lang[1], function() X.real(function()
		local s = X.drawn({}, { locale = lang[2], hd = true })
		local was = stands(s)
		local seen = {}
		for _, st in ipairs(STATES) do
			s:draw(st[2])
			whole(s, st[1])
			seen[st[1]] = look(s)
			s:redraw(0.1)
			eq(look(s), seen[st[1]], st[1] .. ": drawn again, the same line")
			if st[1] ~= "a helper" then eq(stands(s), was, st[1] .. ": nothing under it moved") end
		end
		-- backwards, so that every state has another one before it than the first time
		for i = #STATES, 1, -1 do
			s:draw(STATES[i][2])
			eq(look(s), seen[STATES[i][1]], STATES[i][1] .. ": the same line whatever stood before")
		end
		-- a fight: the words change, the line stays whole and nothing under it moves
		s:draw({})
		X.scene.fight(s.g)
		for i = 1, #STATES - 1, 5 do -- (nobody becomes a helper in a fight)
			s:draw(STATES[i][2])
			whole(s, "in a fight, " .. STATES[i][1])
			eq(stands(s), was, "in a fight, " .. STATES[i][1] .. ": nothing under it moved")
		end
		s:done()
	end) end)
end

test("slots-console line: where the place's name or the day's take has no room, a tooltip or a page still says it", function() X.real(function()
	local s = X.drawn({ price = 125000, dest = "Light's Hope Chapel", today = { 3, 90000 }, next = RIDER("Dan Miller", "joined") }, { hd = true })
	local v = s.D.ui.console
	eq(P.plain(v.fare.text:GetText()), "12g 50s", "control: the place's name had no room")
	local tip = s:toasts(function() end) -- (nothing yet)
	eq(tip, "", "control")
	local words = {}
	for _, l in ipairs(type(v.fare.tip) == "function" and v.fare.tip() or { v.fare.tip }) do words[#words + 1] = type(l) == "table" and l[1] or tostring(l) end
	words = tostring(type(v.fare.tipTitle) == "function" and v.fare.tipTitle() or v.fare.tipTitle) .. "\n" .. table.concat(words, "\n")
	ok(words:find("Light's Hope Chapel", 1, true), "the fare's tooltip names the place: " .. words)
	s:done()
end) end)

test("slots-console line: with Skip on it too the line still says that it is WUBER HOUR", function() X.real(function()
	local s = X.drawn({ hour = true, price = 6700, next = RIDER("Dan Miller", "joined") }, { hd = true })
	local v = s.D.ui.console
	ok(H.visible(v.skip) and H.visible(v.clock), "control: Skip and the clock are on it")
	eq(P.plain(v.fare.text:GetText()), "67s · WUBER HOUR", "the fare")
	whole(s, "both")
	s:done()
end) end)

test("slots-console line: another theme colours the words anew, at the next draw", function()
	local s = X.drawn({ price = 15000 })
	local v, Th = s.D.ui.console, s.W.Theme
	local before = v.fare.text:GetText()
	ok(before:find(Th.Code("fare"), 1, true), "control: the price is in the theme's gold")
	Th.SetTheme("daylight")
	s:redraw(0.3)
	ok(before ~= v.fare.text:GetText() and v.fare.text:GetText():find(Th.Code("fare"), 1, true), "in Daylight's gold: " .. v.fare.text:GetText())
	s:done()
end)
