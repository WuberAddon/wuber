-- Version 3, the driver's page (UI/Rider/Confirm.lua) as it is drawn: the signs under the driver, the gold under a row, words that take two
-- lines, a long place, and the page that has everything to say at once. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local States = dofile(T.dir .. "/v3_slots_request/states.lua")
local METRICS = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' own widths: words wrap as in the game)

-- the driver's page (or this view) in the state states.lua calls id (or with this data): check(s, S)
local function page(id, check, more, view)
	view = view or "driver"
	local data
	for _, st in ipairs(States[view]) do
		if st.id == id then
			data = {}
			for k, v in pairs(st.data) do data[k] = v end
			for k, v in pairs(more or {}) do data[k] = v end
		end
	end
	H.textMetrics = METRICS
	local S, g = X.made(data)
	States.setUp(g)
	S.UI.Toggle(true)
	S.w:advance(3)
	States.open(g, view)
	S.w:advance(1)
	local ran, why = pcall(check, S.UI.state.screens[view == "where" and "home" or "confirm"], S)
	H.textMetrics = nil
	if not ran then error(why, 0) end
	eq(#S.w.errors, 0, table.concat(S.w.errors, "\n"))
	T.clean(S.w)
end
-- what the player sees of a sign: the heart without the air round it
local function seen(s, part)
	if part == s.fav then return s.fav.heart.outline:GetLeft(), s.fav.word:IsShown() and s.fav.word:GetLeft() + s.fav.word:GetStringWidth() or s.fav.heart.outline:GetRight() end
	return part:GetLeft(), part:GetRight()
end
local function middle(f) return (f:GetTop() + f:GetBottom()) / 2 end
local function lineOf(s)
	local parts = {}
	for _, part in ipairs({ s.fav, s.medal, s.rank, s.glow, s.again, s.block }) do if part:IsShown() then parts[#parts + 1] = part end end
	return parts
end

test("v3 the driver's page: the signs and Block driver stand on one line, as far from each other", function()
	for _, id in ipairs({ "open", "again", "founder_rank", "rank", "all" }) do
		page(id, function(s)
			local parts = lineOf(s)
			ok(#parts >= 2, id .. ": there are signs")
			for i = 2, #parts do
				ok(math.abs(middle(parts[i]) - middle(parts[1])) < 1.5, ("%s: sign %d stands on another line"):format(id, i))
				local _, right = seen(s, parts[i - 1])
				local gap = seen(s, parts[i]) - right
				ok(math.abs(gap - 8) <= 3, ("%s: %.1f before sign %d, the usual gap is 8"):format(id, gap, i))
			end
		end)
	end
end)

test("v3 the driver's page: beside a rank the rides together are said under About this driver", function()
	page("all", function(s)
		ok(not s.again:IsShown(), "no sign of its own")
		ok(s.data.about.sub:find("10th ride with Mia", 1, true), s.data.about.sub)
	end)
	page("again", function(s) ok(s.again:IsShown(), "without a rank it has its sign") end)
end)

test("v3 the driver's page: nothing touches the gold under the founder's row", function()
	for _, id in ipairs({ "founder", "founder_rank" }) do
		page(id, function(s)
			ok(s.card.ground:IsShown(), id .. ": the row lies on gold")
			local top = -math.huge
			for _, part in ipairs(lineOf(s)) do top = math.max(top, part:GetTop()) end
			ok(s.card.ground:GetBottom() - top >= 7.5, ("%s: %.1f under the gold"):format(id, s.card.ground:GetBottom() - top))
		end)
	end
	page("open", function(s) ok(not s.air:IsShown(), "a plain row has no more room under it than before") end)
end)

test("v3 the driver's page: no word stands alone on the last line", function()
	-- (words that wrap are drawn narrower than the page, so that their lines are about as long as each other)
	page("group", function(s) ok(s.stop.text:GetNumLines() == 2 and s.stop.text:GetWidth() < 310, "in a group: " .. s.stop.text:GetWidth()) end)
	page("here", function(s) ok(s.stop.text:GetNumLines() > 1 and s.stop.text:GetWidth() < 318, "there already: " .. s.stop.text:GetWidth()) end)
	page("long", function(s) ok(s.note.text:GetNumLines() == 2 and s.note.text:GetWidth() < 310, "the driver's note: " .. s.note.text:GetWidth()) end)
	page("gold", function(s)
		ok(s.dial:IsShown() and not s.gold:IsShown(), "(3.0.0) the comparison alone, no card about what time is worth")
	end)
	page("fight", function(s)
		local words = s.request.label:GetText()
		ok(words:find("50s\n(", 1, true), "the button in a fight: " .. words)
		eq(s.request.label:GetNumLines(), 2, "its lines")
	end)
end)

test("v3 the driver's page: a long place takes two lines, and the header row stays one row", function()
	page("long", function(s)
		ok(s.title:GetNumLines() <= 2, "lines of the title: " .. s.title:GetNumLines())
		ok(not s.route:IsShown() or s.route:GetHeight() < 40, "the route: " .. s.route:GetHeight())
	end)
	page("open", function(s)
		ok(s.route:IsShown(), "names that fit are there")
		eq(s.title:GetNumLines(), 1, "a short place")
	end)
end)

test("v3 the driver's page: with everything to say the comparison steps aside whole, and nothing fades away at the edge", function()
	page("all", function(s)
		ok(not s.dial:IsShown() and not s.gold:IsShown(), "it has stepped aside")
		ok(s.spot:IsShown(), "the portal has its room")
		for _, part in ipairs({ s.card, s.danger, s.signs, s.note }) do eq((part.parts and s.block or part):GetAlpha(), 1, "in sight, whole") end
		ok(s.note:GetBottom() - s.stop:GetTop() < 40, "no hole over the foot: " .. (s.note:GetBottom() - s.stop:GetTop()))
		ok(s.note.text:GetBottom() - s.note:GetBottom() >= 2.5, "the tails of the last line's letters have room over the page's edge")
		local tip = s.card.wuberTip.text(s.card)
		ok(tip:find("Summon wins by about 9 min", 1, true), "the row's tooltip says it: " .. tip)
		local high = s.spot:GetHeight()
		s.Lay()
		ok(not s.dial:IsShown() and math.abs(s.spot:GetHeight() - high) < 0.5, "and laid out again it is the same page")
	end, { place = "Ratchet", driver = { rank = 420, note = "Two clickers, a mage for water and a warm welcome at the bank, by the fountain, and a third clicker on the way who brings a hat for everybody", danger = 2, dangerSecs = 130, wuberHour = true, avgSummon = 45 } })
	-- (3.0.0: no card about what time is worth any more, so with a short note the comparison has its room, without its scale)
	page("all", function(s)
		ok(s.dial:IsShown() and not s.dial.scale:IsShown(), "the comparison is there, in its short form")
		for _, part in ipairs({ s.card, s.danger, s.signs, s.note, s.dial }) do eq((part.parts and s.block or part):GetAlpha(), 1, "in sight, whole") end
		ok(s.dial:GetBottom() >= s.stop:GetTop(), "clear of the foot")
	end)
	page("gold", function(s) ok(s.dial:IsShown(), "a page with room for it has it") end)
end)

test("v3 the driver's page: a crew on call is nothing to bring", function()
	page("oncall", function(s)
		ok(s.data.about.sub:find("No clickers needed", 1, true), s.data.about.sub)
		ok(not s.data.about.sub:find("Bring", 1, true), s.data.about.sub)
	end)
end)

test("v3 a place's page: a sum too long for its row stands under the drivers, whole and on one line", function()
	for _, id in ipairs({ "housefirst", "range" }) do
		page(id, function(s)
			local card = s.card
			eq(card.name:GetNumLines(), 1, id .. ": " .. card.name:GetText())
			local sum = card.price:GetText()
			if sum ~= "" then eq(card.price:GetNumLines(), 1, id .. ": " .. sum) end
			local under = card.service:GetText() or ""
			if id == "housefirst" then ok(under:find("Free, or up to 9g 34s 56c", 1, true), under) end
			if under ~= "" then eq(card.service:GetNumLines(), 1, id .. ": " .. under) end
		end, nil, "place")
	end
	page("fight", function(s) eq(s.card.name:GetNumLines(), 1, s.card.name:GetText()) end, nil, "place")
end)

test("v3 a place's page: words too long for the button's line go on where they pause, never in the middle of a sum", function()
	page("housefirst", function(s)
		local words = s.request.label:GetText()
		ok(words:find("Summon me ·\nFree, or up to 9g 34s 56c", 1, true), words)
		eq(s.request.label:GetNumLines(), 2, "its lines")
	end, nil, "place")
	page("housefirst", function(s)
		local words = s.where.go.sub:GetText()
		ok(words:find("Chapel ·\nFree, or up to 9g 34s 56c", 1, true), words)
		eq(s.where.go.sub:GetNumLines(), 2, "its lines")
	end, nil, "where")
end)

test("v3 a place's page: who is there already is told so, and no drivers are counted", function()
	page("here", function(s)
		ok(not s.card:IsShown(), "no row for a driver")
		ok(s.request.label:GetText():find("You're already in", 1, true), s.request.label:GetText())
	end, nil, "place")
end)
