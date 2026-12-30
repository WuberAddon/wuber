-- tests/v3_slots_console/contrast_test.lua: every word of the driver's own part of the page reads at 4.5 to 1 or better, in every look and every
-- theme, over night and over snow: the state line, the switch, the big button on its place and alone in the world, the row under it, Kick & Block
-- and the cards of a scroll warning. The small words on the violet were 3.1 to 3.9 to 1 in Daylight. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
local RIDER, warning = X.scene.rider, X.scene.warning

-- measures the words of each part -> the weak ones as lines
local function measured(s, parts)
	local bad = {}
	for _, p in ipairs(parts) do
		ok(p[2] and H.visible(p[2]), p[1] .. ": it is on the screen")
		ok(Drawn.everywhere(s.d, p[2], p[1], bad) > 0, p[1] .. ": words were measured")
	end
	return table.concat(bad, "\n")
end

test("slots-console: every word round the big button reads at 4.5 to 1 in every look and theme", function() X.real(function()
	local s = X.drawn({}, { hd = true })
	local v = s.D.ui.console
	for _, st in ipairs({ { "open", {} }, { "closed", { closed = true } }, { "a rider is due", { next = RIDER("Dan Miller", "joined"),
		plan = { title = "Summon %s", who = { "Dan" }, sub = "click: tells the price, targets and casts", color = "go" } } } }) do
		s:draw(st[2])
		eq(measured(s, { { st[1] .. ", the line", v.status }, { st[1] .. ", the big button", s:big() }, { st[1] .. ", Open or Close", v.open }, { st[1] .. ", Pause", v.pause },
			{ st[1] .. ", Advertise", v.advert } }), "", "weak words")
	end
	eq(measured(s, { { "the switch", v.modeBar } }), "", "weak words")
	s:done()
end) end)

test("slots-console: the big button alone in the world reads at 4.5 to 1 in every look and theme", function() X.real(function()
	local s = X.drawn({ next = RIDER("Dan Miller", "joined"), plan = { title = "Summon %s", who = { "Dan" }, sub = "click: tells the price, targets and casts", color = "go" } }, { hd = true })
	s.UI.Toggle(false)
	s.w:advance(2)
	ok(not H.visible(s.D.ui.console), "control: the page is closed")
	eq(measured(s, { { "alone", s:big() } }), "", "weak words")
	s:done()
end) end)

test("slots-console: the words of a scroll warning and of Kick & Block read at 4.5 to 1 in every look and theme", function() X.real(function()
	local s = X.drawn({ warn = { warning("casting", "Cora Frost"), warning("early", "Dora Vale"), warning("hopped", "Fay Winter") } }, { hd = true })
	local v = s.D.ui.console
	local parts = { { "Kick & Block", v.kickBar } }
	for i, card in ipairs(v.scrollCards) do
		if H.visible(card) then parts[#parts + 1] = { "card " .. i, card } end
	end
	eq(#parts, 4, "control: Kick & Block and three warnings are on the page")
	local bad = {}
	for _, p in ipairs(parts) do
		if p[2] ~= v.kickBar then ok(s.d:scrollIntoView(p[2]), p[1] .. " can be reached") s.w:advance(0.6) end
		ok(Drawn.everywhere(s.d, p[2], p[1], bad) > 0, p[1] .. ": words were measured")
	end
	eq(table.concat(bad, "\n"), "", "weak words")
	s:done()
end) end)
