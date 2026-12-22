-- Version 3, UI.Driver.Draw: what a driver tells apart at a glance, and the air between the parts of the page. With the shipped fonts'
-- own widths, in the languages whose words are the longest. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)
local rider, page, box = P.S.rider, P.page, P.box

local function same(r, g, b, W, token)
	local x, y, z = W.Theme.RGB(token)
	return math.abs(r - x) < 0.01 and math.abs(g - y) < 0.01 and math.abs(b - z) < 0.01
end
-- a region's top and foot down the list, in the page's own units
local function span(v, f)
	local top = v.scroll.content:GetTop()
	return top - f:GetTop(), top - f:GetBottom()
end
local STATIONS = { { place = "Undercity", open = true }, { place = "Orgrimmar", open = true }, { place = "Kargath", open = false } }

test("v3 looks: a place that is ready, one with too few people and a closed one differ in shape, colour and tooltip", function()
	for _, theme in ipairs({ "classic", "daylight" }) do
		local w, a, v, redraw = page({ stations = STATIONS, riders = { rider("Dan Hill", "joined", { station = "Undercity" }) } })
		local W = a.W
		W.Theme.SetTheme(theme)
		W.Driver.StationReady = function(st) return st.place == "Undercity" end
		redraw()
		local all, ready, few, shut = v.fchips[1], v.fchips[2], v.fchips[3], v.fchips[4]
		local function look(when)
			ok(not (all.sign and all.sign:IsShown()), when .. "All has no sign")
			local seen = {}
			local function apart(x, y)
				local r, g, bl = x.sign:GetVertexColor()
				local r2, g2, bl2 = y.sign:GetVertexColor()
				return math.abs(r - r2) + math.abs(g - g2) + math.abs(bl - bl2) > 0.15
			end
			for _, x in ipairs({ { ready, "check", "glow" }, { few, "clock", "amber" }, { shut, "lock", "muted" } }) do
				local b, name, tone = x[1], x[2], x[3]
				local what = theme .. ", " .. when .. b.label:GetText() .. ": "
				ok(b.sign and b.sign:IsShown(), what .. "it has a sign")
				eq(b.signName, name, what .. "of its own shape")
				local r, g, bl = b.sign:GetVertexColor()
				ok(same(r, g, bl, W, tone), what .. ("its sign is %s, not %.2f %.2f %.2f"):format(tone, r, g, bl))
				seen[b.signName] = true
			end
			ok(apart(ready, few) and apart(few, shut) and apart(ready, shut), theme .. ", " .. when .. "three colours too")
			local r, g, bl = shut.label:GetTextColor()
			ok(same(r, g, bl, W, "quiet"), when .. "a closed place has quiet words")
			r, g, bl = ready.label:GetTextColor()
			ok(not same(r, g, bl, W, "quiet"), when .. "a ready one has not")
		end
		look("")
		for _, b in ipairs({ ready, few, shut }) do
			a:scrollIntoView(b)
			a:hoverOn(b)
			w:advance(0.3)
			look("the mouse on one: ")
		end
		a:moveMouse(1, 1)
		w:advance(0.3)
		local tips = {}
		for i = 2, 4 do tips[#tips + 1] = v.fchips[i].wuberOffer.tip end
		ok(tips[1] ~= tips[2] and tips[2] ~= tips[3] and tips[1] ~= tips[3], "three tooltips: " .. table.concat(tips, " | "))
		ok(tips[3]:find("closed", 1, true) and not tips[3]:find("not enough", 1, true), "a closed place says so: " .. tips[3])
		-- the one that opens again
		STATIONS[3].open = true
		redraw()
		eq(shut.signName, "clock", "open again, nobody there yet")
		STATIONS[3].open = false
		T.clean(w)
	end
end)

test("v3 looks: a picked place keeps its sign, and its words read on the lit button", function()
	local w, a, v = page({ stations = STATIONS, riders = { rider("Dan Hill", "joined", { station = "Kargath" }) } })
	a:scrollIntoView(v.fchips[4])
	a:clickOn(v.fchips[4])
	w:advance(0.5)
	eq(v.stationFilter, "Kargath")
	eq(v.fchips[4].style, "violet")
	eq(v.fchips[4].signName, "lock")
	local r, g, b = v.fchips[4].label:GetTextColor()
	ok(not same(r, g, b, a.W, "quiet"), "the picked one's words are not quiet")
	T.clean(w)
end)

local CREW = { { name = "Mia Runner", key = "mia runner", role = "lock", app = true, here = true, shards = 9, silent = true },
	{ name = "Nia Walker", key = "nia walker", role = "lock", app = true, here = true, shards = 0 },
	{ name = "Ola Stone", key = "ola stone", role = "helper", app = true, here = true } }

test("v3 looks: a silent member's name is grey, and no shards left is red, folded and unfolded, dark and light", function()
	for _, wide in ipairs({ false, true }) do for _, theme in ipairs({ "classic", "daylight" }) do
		local w, a, v, redraw = page({ crew = CREW }, { wide = wide })
		a.W.Theme.SetTheme(theme)
		redraw()
		local chips = wide and a.W.Mod("UI.Driver.Draw").side().chips or v.chips
		local what = theme .. (wide and ", unfolded: " or ": ")
		local function tone(fs) return fs:GetTextColor() end
		local r, g, b = tone(chips[2].name)
		ok(same(r, g, b, a.W, "quiet"), what .. "the silent one's name is grey")
		for _, i in ipairs({ 1, 3, 4 }) do
			r, g, b = tone(chips[i].name)
			ok(not same(r, g, b, a.W, "quiet"), what .. "the others' names are not")
		end
		ok(chips[3].count:GetText():find("^0 shards"), what .. "control: " .. chips[3].count:GetText())
		r, g, b = tone(chips[3].count)
		ok(r > g + 0.25 and r > b + 0.2, what .. ("0 shards is red, not %.2f %.2f %.2f"):format(r, g, b))
		r, g, b = tone(chips[2].count)
		ok(same(r, g, b, a.W, "quiet"), what .. "9 shards is not")
		-- they are heard from again
		CREW[1].silent = false
		redraw()
		r, g, b = tone(chips[2].name)
		CREW[1].silent = true
		ok(not same(r, g, b, a.W, "quiet"), what .. "heard from again: white again")
		T.clean(w)
	end end
end)

test("v3 looks: the crew's helpers have a word in every language, and it is not the app's name", function()
	for _, x in ipairs({ { "deDE", "Helfer" }, { "ruRU", "помощник" }, { "frFR", "assistant" }, { "esES", "ayudante" } }) do
		local w, a, v = page({ crew = CREW }, { locale = x[1] })
		eq(v.chips[4].count:GetText(), x[2], x[1])
		T.clean(w)
	end
	local w, a, v = page({ crew = CREW })
	eq(v.chips[4].count:GetText(), "helper")
	T.clean(w)
end)

local LEFT = { { key = "cal rider", name = "Cal Rider", at = 0, why = "left" }, { key = "dan hill", name = "Dan Hill", at = 0, why = "declined" } }
local MANY = { { ok = false, text = "Your group is full", fixes = { { label = "Make room", run = function() end }, { label = "Crew", run = function() end } } },
	{ ok = false, text = "Nobody else is there to click the portal with you, so no summon can be cast yet", fix = { label = "Crew", run = function() end } },
	{ ok = false, text = "No Soul Shards", fix = { label = "Shards", run = function() end } } }

test("v3 looks: Block and Dismiss stand together at the right edge, in every language", function()
	P.realWidths(function()
		for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU", "esES", "ptBR", "koKR", "zhCN" }) do
			local w, a, v = page({ left = LEFT, owing = { { key = "tom marsh", name = "Tom Marsh", due = 20000 } } }, { locale = loc })
			for _, card in ipairs({ v.leftEarly, v.owing }) do for i, row in ipairs(card.rows) do
				local b, d, r = box(row.block), box(row.dismiss), box(row)
				local what = loc .. ", row " .. i .. ": "
				ok(math.abs(b.t - d.t) < 1, what .. "on one line")
				ok(b.r < d.l and d.l - b.r < 14, what .. "beside each other")
				ok(math.abs((r.r - d.r) - 12) < 1.5, what .. ("at the right edge (%.1f from it)"):format(r.r - d.r))
				for _, f in ipairs({ row.title, row.sub }) do
					local x = box(f)
					ok(x.r <= b.l + 0.5 or x.b >= b.t - 0.5, what .. "never on the words")
					ok(not f:IsTruncated(), what .. "no word is cut: " .. tostring(f:GetText()))
				end
				ok(b.b >= r.b + 6 and d.b >= r.b + 6, what .. "inside their card")
			end end
			T.clean(w)
		end
	end)
end)

test("v3 looks: the Ready card has air, and its buttons end on one edge", function()
	P.realWidths(function()
		for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
			local w, a, v = page({ closed = true, ready = MANY }, { locale = loc })
			local card, edge = v.ready, nil
			local under = box(card.title).b
			for i, line in ipairs(card.lines) do
				local what = loc .. ", line " .. i .. ": "
				ok(under - box(line).t >= 7.5, what .. ("%.1f over it"):format(under - box(line).t))
				under = box(line).b
				local last
				for _, pill in ipairs(line.pills) do if pill:IsShown() then last = pill end end
				edge = edge or box(last).r
				ok(math.abs(box(last).r - edge) < 1, what .. "its last button ends where the others do")
				local dot, words = box(line.dot), box(line.text)
				local first = words.t - a.W.Theme.TextHeight(line.text, 1) / 2
				ok(math.abs((dot.t + dot.b) / 2 - first) < 1.5, what .. "the dot stands at the first line")
				ok(dot.r <= words.l - 4, what .. "with air to the words")
			end
			T.clean(w)
		end
	end)
end)

test("v3 looks: the same air between any two cards, and over and under every heading", function()
	P.realWidths(function()
		for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
			local w, a, v = page({ left = LEFT, owing = { { key = "tom marsh", name = "Tom Marsh", due = 20000 } }, ready = MANY, raidCard = true, hour = true,
				join = "yes", finder = "open", turns = true, riders = { rider("Eve Night", "joined"), rider("Gus Hill", "arrived") } }, { locale = loc })
			local list = {}
			local heads = { [v.qhead] = "Riders", [v.crewHead:GetParent():GetParent()] = "Crew" }
			local function add(f, name, head) if f and f:IsShown() then
				local t, b = span(v, f)
				list[#list + 1] = { t = t, b = b, name = name, head = head }
			end end
			for name, f in pairs(v.parts) do if name ~= "crew" and name ~= "facts" then add(f, name, name == "owing" or name == "left") end end
			add(v.openHeader, "header")
			add(v.qcards[1], "riders")
			add(v.qhead, "Riders", true)
			add(v.crewHead, "Crew", true)
			add(v.businessHead, "Business", true)
			add(v.business, "business")
			add(v.chips[#v.chips]:IsShown() and v.chips[#v.chips] or v.chips[3], "crew rows")
			table.sort(list, function(x, y) return x.t < y.t end)
			ok(#list >= 11, "control: the page is full: " .. #list)
			local n = 0
			for i = 2, #list do
				local up, it = list[i - 1], list[i]
				local air = it.t - up.b
				local what = ("%s: %s, %s: %.1f"):format(loc, up.name, it.name, air)
				if it.head then
					ok(air >= 18 and air <= 23, what .. " (over a heading: about 20)")
					n = n + 1
				elseif not up.head or up.name == "owing" or up.name == "left" then
					if up.name ~= "Crew" then
						local want = up.name == "header" and 8 or 12 -- (the "open" line is words in a taller frame)
						ok(math.abs(air - want) < 1, what .. " (between two cards: " .. want .. ")")
						n = n + 1
					end
				end
			end
			ok(n >= 8, "control: enough pairs were measured: " .. n)
			-- the headings: one left edge, and what they are about begins equally far under each
			local l = box(v.qhead).l
			for _, x in ipairs({ { v.crewHead, "Crew" }, { v.businessHead, "Business" }, { v.owing.title, "owing" }, { v.leftEarly.title, "left" } }) do
				ok(math.abs(box(x[1]).l - l) < 1, loc .. ": " .. x[2] .. " begins at the edge of the others")
			end
			local function down(head, f) return (span(v, f)) - (span(v, head)) end
			local first = down(v.qhead, v.qcards[1])
			if v.replyChip and v.replyChip:IsShown() then first = math.min(first, 28) end -- (long words: the reply chip has a line of its own there)
			for _, x in ipairs({ { v.crewHead, v.chips[1], "Crew" }, { v.businessHead, v.business, "Business" } }) do
				ok(math.abs(down(x[1], x[2]) - first) < 2.5, ("%s: under %s %.1f, under Riders %.1f"):format(loc, x[3], down(x[1], x[2]), first))
			end
			T.clean(w)
		end
	end)
end)

test("v3 looks: Crew, Taking turns and the shards stand on one line", function()
	P.realWidths(function()
		local w, a, v = page({ turns = true, riders = { rider("Eve Night", "joined") } })
		local function mid(fs) local x = box(fs) return (x.t + x.b) / 2 end
		ok(math.abs(mid(v.crewTurns.text) - mid(v.shards)) < 0.6, ("Taking turns is %.1f over the shards"):format(mid(v.crewTurns.text) - mid(v.shards)))
		ok(math.abs(mid(v.crewTurns.icon) - mid(v.crewTurns.text)) < 0.6, ("its star is %.1f over its words"):format(mid(v.crewTurns.icon) - mid(v.crewTurns.text)))
		ok(math.abs(mid(v.shards) - mid(v.crewHead)) < 1.1, ("the shards are %.1f over the middle of the heading"):format(mid(v.shards) - mid(v.crewHead)))
		T.clean(w)
	end)
end)

test("v3 looks: the portal of the empty page turns at one speed, however often the page is drawn", function()
	local w, a, v, redraw = page({ stations = { { place = "Undercity", open = true }, { place = "Orgrimmar", open = true } },
		riders = { rider("Dan Hill", "joined", { station = "Undercity" }) }, filter = "Orgrimmar" }, { wide = true })
	local W, DR = a.W, a.W.Drive
	v.stationFilter = "Orgrimmar"
	redraw()
	w:advance(3)
	local p, round, n = v.empty.portal, 2 * math.pi, 0
	ok(p and p:IsVisible(), "control: the portal is up")
	local rate = p.rate
	ok(rate and rate > 0, "control: it has a speed")
	local function check(what)
		w:advance(3) -- (until it has glided open)
		ok(v.empty.portal == p, what .. ": still the one portal")
		eq(p.rate, rate, what .. ": its speed was not touched")
		local at, gone = p.swirlAt, 0
		for _ = 1, 40 do
			w:advance(0.1)
			local d = (at - p.swirlAt) % round
			if d > round / 2 then d = round - d end
			gone, at = gone + d, p.swirlAt
		end
		ok(math.abs(gone / 4 - rate) < rate * 0.15, ("%s: %.3f a second, not %.3f"):format(what, gone / 4, rate))
		n = n + 1
	end
	check("at first")
	for _ = 1, 40 do W.Driver.RefreshNow() end
	check("40 redraws")
	DR.IsOpen = function() return false end
	redraw()
	w:advance(1)
	ok(not v.empty.pulse.running, "closed: it stands")
	DR.IsOpen = function() return true end
	redraw()
	check("closed, then open")
	DR.IsPaused = function() return true end
	redraw()
	w:advance(1)
	DR.IsPaused = function() return false end
	redraw()
	check("paused, then on")
	for _ = 1, 2 do W.UI.Fold.Toggle() w:advance(1) redraw() end
	v.stationFilter = "Orgrimmar"
	redraw()
	check("folded, then unfolded")
	W.UI.ShowDrive("raid") w:advance(0.4)
	W.UI.ShowDrive("console") w:advance(0.4)
	redraw()
	check("another page and back")
	eq(n, 6)
	T.clean(w)
end)

-- What the reach card found, as the "!" in the header shows it (the words are its own: tests/drive/reach_test.lua tests the rule)
local WELL = { open = true, listed = true, bstate = "open", seats = 3, price = 5000, maxGroup = 5, groupSize = 2, canInvite = true, age = 600,
	live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true, echoLive = true, echoOn = "WuberRideH", othersLive = 60 }
local WRONG = {
	{ "full", "Riders see \"Group full\"", "bad", { seats = 0 } },
	{ "paused", "Riders see you as paused", "warn", { bstate = "paused" } },
	{ "busy", "Riders see you as busy", "warn", { bstate = "busy", parked = true } },
	{ "not listed", "Riders can't see you", "bad", { listed = false } },
	{ "resting", "Wuber's channel isn't answering", "warn", { resting = true, restLeft = 40 } },
	{ "pause", "Wuber's channel is resting here for 24 h", "warn", { paused24 = true, pauseHours = 24 } },
	{ "not joined", "You're not on the riders' channel", "bad", { joinedLive = false, echoLive = false } },
	{ "no echo", "Your messages aren't getting through", "bad", { echoLive = false, doubt = true } },
	{ "elsewhere", "Most riders listen on WuberRideHA", "warn", { most = { name = "WuberRideHA", place = 2 } } },
}
local function facts(more)
	local f = {}
	for k, v in pairs(WELL) do f[k] = v end
	for k, v in pairs(more or {}) do f[k] = v end
	return f
end

test("v3 looks: beside a red or amber mark the header says what is wrong, not that the driver is open", function()
	local riders = { riders = { rider("Dan Hill", "joined") } }
	local w, a, v, redraw = page(riders)
	local W, D, says = a.W, a.W.Driver, facts()
	D.ReachFacts = function() return says end
	redraw()
	-- what the header says: one line of the two, never both
	local function words(card, what)
		local wrong = card.wrong and card.wrong:IsVisible() and card.wrong
		ok(not (wrong and card.title:IsVisible()), what .. ": one of the two")
		return wrong or card.title
	end
	local open = words(v.openHeader, "well"):GetText()
	ok(open:find("YOU ARE OPEN", 1, true), "all is well: " .. open)
	for _, x in ipairs(WRONG) do
		says = facts(x[4])
		redraw()
		ok(v.reachMark:IsVisible(), x[1] .. ": the mark shows")
		local title = words(v.openHeader, x[1])
		eq(title:GetText(), x[2], x[1])
		ok(not title:IsTruncated(), x[1] .. ": whole")
		local r, g, b = title:GetTextColor()
		local wr, wg, wb
		if x[3] == "bad" then wr, wg, wb = W.Theme.RGB(W.Theme.Look("danger.text")) else wr, wg, wb = W.Theme.RGB("amber") end
		ok(math.abs(r - wr) + math.abs(g - wg) + math.abs(b - wb) < 0.02, x[1] .. ": in the colour of its level")
		local p, q, s = W.Theme.RGB("white")
		ok(math.abs(r - p) + math.abs(g - q) + math.abs(b - s) > 0.6, x[1] .. ": and that is not nearly white")
		eq(v.openHeader.kind, "open", x[1] .. ": still one quiet line")
	end
	says = facts({ age = 20, echoLive = false })
	redraw()
	eq(words(v.openHeader, "checks"):GetText(), open, "while Wuber only checks, nothing is wrong yet")
	says = facts()
	redraw()
	eq(words(v.openHeader, "again"):GetText(), open, "well again")
	-- the small console has no mark: the same words, in the same colour
	says = facts({ seats = 0 })
	local head = D.BuildOpenHeader(v, 300)
	ok(D.PaintOpenHeader(head, 300), "the small console's header")
	eq(words(head, "small"):GetText(), "Riders see \"Group full\"")
	local r, g, b = words(head, "small"):GetTextColor()
	local x, y, z = W.Theme.RGB(W.Theme.Look("danger.text"))
	ok(math.abs(r - x) + math.abs(g - y) + math.abs(b - z) < 0.02, "red there too")
	T.clean(w)
end)

test("v3 looks: whatever the header says is wrong, it stays as high as before, in every language", function()
	P.realWidths(function()
		local high = {}
		for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
			local w, a, v, redraw = page({ riders = { rider("Dan Hill", "joined") } }, { locale = loc })
			local says = facts()
			a.W.Driver.ReachFacts = function() return says end
			redraw()
			local before, top = v.openHeader:GetHeight(), v.rows[1]:GetTop()
			for _, x in ipairs(WRONG) do
				says = facts(x[4])
				redraw()
				local h = v.openHeader:GetHeight()
				if math.abs(h - before) > 0.5 or math.abs(v.rows[1]:GetTop() - top) > 0.5 then
					high[#high + 1] = ("%s, %s: %.0f, not %.0f"):format(loc, x[1], h, before)
				end
				local wrong = v.openHeader.wrong
				if wrong:IsTruncated() or wrong:GetNumLines() > 1 then high[#high + 1] = loc .. ", " .. x[1] .. ": cut (" .. wrong:GetText() .. ")" end
			end
			T.clean(w)
		end
		eq(table.concat(high, "; "), "", "a rider's row moves")
	end)
end)
