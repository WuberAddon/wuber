-- tests/v3_slots_console/look_test.lua: the row over the big button is read at a glance: the state, the fare on one line, today's take smaller than
-- the fare, the switch's words clear of its ends. Measured with the shipped fonts' own letter widths. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P = X.P

-- the text on show with these words in it
local function text(s, words, part)
	for _, f in ipairs(s.d.widgets) do
		local st = H.state[f]
		if st.otype == "FontString" and st.text and H.visible(f) then
			local t = P.plain(st.text)
			if t == words or part and t:find(words, 1, true) then return f end
		end
	end
	error("\"" .. words .. "\" is not on the screen (" .. T.list(s.d:visibleTexts()) .. ")", 2)
end
local function size(f) return (select(2, f:GetFont())) end

local RIDER = X.scene.rider
local STATES = {
	{ "open", {} }, { "closed", { closed = true } }, { "after a good day", { price = 15000, today = { 16, 180000 } } }, { "paused", { paused = true } },
	{ "15 minutes after a raid", { left = 13 } }, { "Skip on the line", { next = RIDER("Dan Miller", "joined") } },
	{ "Gift ride on the line", { next = RIDER("Eve Moss", "waiting", { tries = 1 }) } }, { "a far place", { price = 125000, dest = "Light's Hope Chapel", today = { 3, 90000 } } },
}
-- the first text on show whose words match
local function like(s, pattern, what)
	for _, f in ipairs(s.d.widgets) do
		local st = H.state[f]
		if st.otype == "FontString" and st.text and H.visible(f) and P.plain(st.text):find(pattern) then return f end
	end
	error(what .. " is not on the screen (" .. T.list(s.d:visibleTexts()) .. ")", 2)
end
-- the fare as it is written there: whole
local FARE, TAKE = "^%d[%dgs ]* to %u", "%(%d+%)$"
local function fareOf(s, state) return like(s, FARE, state .. ": the fare") end

test("slots-console: the fare over the big button stands on one line in every state", function() X.real(function()
	local s = X.drawn({}, { hd = true })
	local bad = {}
	for _, st in ipairs(STATES) do
		s:draw(st[2])
		local n = fareOf(s, st[1]):GetNumLines()
		if n ~= 1 then bad[#bad + 1] = st[1] .. " " .. n end
	end
	eq(table.concat(bad, ", "), "", "lines of the fare")
	s:done()
end) end)

test("slots-console: the day's rides, \"today (0)\", are not written bigger than the fare", function() X.real(function()
	local s = X.drawn({}, { hd = true })
	local bad = {}
	-- (Skip and Gift ride stand in the take's place: Earnings and the pane say it. 3.0.2: a long place leaves it room, the clock is gone)
	local none = { ["Skip on the line"] = true, ["Gift ride on the line"] = true }
	for _, st in ipairs(STATES) do
		s:draw(st[2])
		eq(s.D.ui.console.today:IsShown(), not none[st[1]], st[1] .. ": the take is there")
		if not none[st[1]] then
			local take = size(like(s, TAKE, st[1] .. ": the take"))
			local fare = size(fareOf(s, st[1]))
			if take > fare then bad[#bad + 1] = ("%s %.1f over %.1f"):format(st[1], take, fare) end
		end
	end
	eq(table.concat(bad, ", "), "", "the take's words are no bigger than the fare")
	s:done()
end) end)

for _, lang in ipairs({ { "English" }, { "German", "deDE" } }) do
	test("slots-console: the words of the switch keep clear of its ends, " .. lang[1], function() X.real(function()
		local s = X.drawn({}, { locale = lang[2], hd = true })
		for _, key in ipairs({ "Sell summons", "Raid summons" }) do
			local fs = text(s, s.W.L[key])
			local half = H.rect(H.state[fs].parent)
			local side = (half.w - fs:GetStringWidth()) / 2
			ok(side >= 10, ("room beside the words: %.1f units beside \"%s\", 10 are wanted"):format(side, s.W.L[key]))
		end
		s:done()
	end) end)
end

-- (3.0.0) A sheet over the page takes the big button away, and the card says its words itself. That happens without a redraw: the line under
-- the words is there only where the last drawing had one.
test("slots-console: with a sheet open a closed driver's card has no grey line under its words, a paused one keeps its own", function()
	for _, st in ipairs({ { "closed", { closed = true }, false }, { "paused", { paused = true }, true } }) do
		local s = X.drawn(st[2], {})
		local slot = s.D.ui.console.slot
		eq(slot.title:IsShown(), false, st[1] .. ": the big button stands there and says it")
		s.D.ShowSheet("note", { name = "Dan Reeve" })
		s.w:advance(1)
		eq(slot.title:IsShown(), true, st[1] .. ": with the sheet the card says it")
		eq(slot.bar:IsShown(), st[3], st[1] .. ": the line")
		s:done()
	end
end)
