-- Version 3, UI.Driver.Draw: a double click. A card or a row that goes lets what is under it move up, and the second click would
-- meet somebody else: another rider blocked, another answer given. So for about half a second nothing that moved takes a click. A
-- first click that is meant is never lost: what still stands where it stood takes it at once. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = assert(loadfile("tests/v3_consolebody/page.lua"))(T)
local rider, page = P.S.rider, P.page

local function middle(f)
	local r = H.rect(f)
	return r.l + r.w / 2, r.b + r.h / 2
end
-- two clicks on the same spot of the screen, gap seconds apart, as a hand makes them
local function double(a, w, f, gap)
	a:scrollIntoView(f)
	w:advance(1)
	local x, y = middle(f)
	a:clickAt(x, y)
	w:advance(gap or 0.2)
	pcall(a.clickAt, a, x, y) -- (nothing there at all is fine too)
	w:advance(1)
end
local function gone()
	return { { key = "cal rider", name = "Cal Rider", at = 0, why = "left", due = 20000 }, { key = "dan hill", name = "Dan Hill", at = 0, why = "declined", due = 20000 },
		{ key = "fay moss", name = "Fay Moss", at = 0, why = "left", due = 20000 } }
end
-- an engine that takes a rider off the list and writes down what it was asked
local function live(DR, did, list, block, dismiss)
	local function drop(what)
		return function(key)
			for i, e in ipairs(list) do
				if e.key == key then
					table.remove(list, i)
					did[#did + 1] = what .. " " .. key
					return true
				end
			end
			return false
		end
	end
	DR[block], DR[dismiss] = drop("block"), drop("dismiss")
end
local SETS = { { "left", "leftEarly", "BlockLeftEarly", "DismissLeftEarly" }, { "owing", "owing", "BlockLeftUnpaid", "DismissLeftUnpaid" } }
local function three() return { rider("Gus Hill", "lead", { wantsPrice = true }), rider("Hal Moss", "lead", { wantsPrice = true }), rider("Ivy Moss", "joined") } end
-- everything a stray click could set off, written down
local function watch(a, did)
	local D, DR = a.W.Driver, a.W.Drive
	for _, k in ipairs({ "RowAction", "OpenMenu", "ShowSheet", "ShowScreen", "SetOnline", "SetPaused" }) do
		if type(D[k]) == "function" then
			D[k] = function(x) did[#did + 1] = "STRAY " .. k .. " " .. tostring(type(x) == "table" and x.name or x) end
		end
	end
	for _, k in ipairs({ "SetOpen", "SetPaused" }) do
		if type(DR[k]) == "function" then DR[k] = function() did[#did + 1] = "STRAY " .. k end end
	end
end

test("v3 clicks: a double click on Block or Dismiss reaches one rider only", function()
	for _, set in ipairs(SETS) do for _, b in ipairs({ "block", "dismiss" }) do for _, gap in ipairs({ 0.05, 0.2, 0.5 }) do
		local list, did = gone(), {}
		local w, a, v = page({ [set[1]] = list })
		live(a.W.Drive, did, list, set[3], set[4])
		double(a, w, v[set[2]].rows[1][b], gap)
		eq(table.concat(did, ", "), b .. " cal rider", set[1] .. ", " .. b .. ", " .. gap .. " s between the clicks")
		T.clean(w)
	end end end
end)

test("v3 clicks: the second click of a double click never reaches the riders under a card that went", function()
	local function leaver() return { left = { gone()[1] } } end
	local cases = {
		{ "the last leaver, Dismiss", leaver, function(v) return v.leftEarly.rows[1].dismiss end, "dismiss cal rider" },
		{ "the last leaver, Block", leaver, function(v) return v.leftEarly.rows[1].block end, "block cal rider" },
		{ "WUBER HOUR, Not today", function() return { hour = true } end, function(v) return v.wuberHourCard.skipBtn end, "hour no" },
		{ "WUBER HOUR, Join today", function() return { hour = true } end, function(v) return v.wuberHourCard.joinBtn end, "hour yes" },
		{ "after the raid, Not now", function() return { raidCard = true } end, function(v) return v.raidCard.skipBtn end, "raid no" },
		{ "after the raid, Open for 15 minutes", function() return { raidCard = true, closed = true } end, function(v) return v.raidCard.openBtn end, "raid yes" },
		{ "the listing, Remove", function() return { finder = "listed" } end, function(v) return v.gf.remove end, "delist" },
		{ "the community, Join", function() return { join = true } end, function(v) return v.comm.join end, "join" },
	}
	for _, c in ipairs(cases) do for _, wide in ipairs({ false, true }) do
		local d, did = c[2](), {}
		d.riders = three()
		local w, a, v = page(d, { wide = wide })
		local W, DR, D = a.W, a.W.Drive, a.W.Driver
		if d.left then live(DR, did, d.left, "BlockLeftEarly", "DismissLeftEarly") end
		local function away(card, say) return function()
			D[card] = function() return false end
			did[#did + 1] = say
		end end
		DR.WuberHourSkipToday, DR.WuberHourJoinToday = away("ShowWuberHourCard", "hour no"), away("ShowWuberHourCard", "hour yes")
		watch(a, did)
		local no, yes = away("ShowRaidCard", "raid no"), away("ShowRaidCard", "raid yes")
		D.DismissRaidCard = function() no() D.Refresh() end
		D.OpenFromRaidCard = function() yes() DR.IsOpen = function() return true end D.Refresh() end
		if d.finder then
			local mine = true
			W.GroupFinder.MyListing = function() return mine end
			W.GroupFinder.Delist = function() mine = false did[#did + 1] = "delist" end
		end
		if d.join then
			W.CommunityAccept = function()
				did[#did + 1] = "join"
				W.CommunityInvite = function() return nil end
				return true
			end
		end
		double(a, w, c[3](v), 0.2)
		eq(table.concat(did, ", "), c[4], c[1] .. (wide and ", unfolded" or ""))
		T.clean(w)
	end end
end)

test("v3 clicks: a double click on what puts a missing thing right does the first one only", function()
	local lines, did = {}, {}
	for i, name in ipairs({ "one", "two" }) do
		lines[i] = { ok = false, text = "Missing: " .. name, fix = { label = "Fix " .. name, run = function()
			did[#did + 1] = name
			table.remove(lines, 1)
		end } }
	end
	local w, a, v = page({ closed = true, ready = lines })
	double(a, w, v.ready.lines[1].fix)
	eq(table.concat(did, ", "), "one")
	a:clickOn(v.ready.lines[1].fix)
	eq(table.concat(did, ", "), "one, two", "a click of its own, a second later, is taken")
	T.clean(w)
end)

test("v3 clicks: a first click is never lost", function()
	local list, did = gone(), {}
	local w, a, v = page({ left = list, riders = three() })
	live(a.W.Drive, did, list, "BlockLeftEarly", "DismissLeftEarly")
	local rows = v.leftEarly.rows
	a:scrollIntoView(rows[1])
	w:advance(1)
	-- the second rider goes: the first one still stands where they stood, and takes a click in the same moment
	a:clickOn(rows[2].dismiss)
	a:clickOn(rows[1].dismiss)
	eq(table.concat(did, ", "), "dismiss dan hill, dismiss cal rider", "what did not move takes its click at once")
	-- the third one moved up to the top: their first click counts as soon as the pause is over
	w:advance(0.65)
	a:clickOn(rows[1].block)
	eq(did[3], "block fay moss", "what moved takes it after the pause")
	T.clean(w)
end)

test("v3 clicks: the pause ends by itself, and lies over nothing but the list", function()
	local list, did = gone(), {}
	local w, a, v = page({ left = list, riders = three() })
	live(a.W.Drive, did, list, "BlockLeftEarly", "DismissLeftEarly")
	local slot = a:topAt(v.slot)
	a:scrollIntoView(v.leftEarly.rows[1])
	w:advance(1)
	local pin = v.scroll.content:GetTop()
	a:clickOn(v.leftEarly.rows[1].dismiss)
	ok(v.still and v.still:IsShown(), "control: the pause is on")
	eq(a:topAt(v.slot), slot, "the big button's place takes what it took")
	ok(P.box(v.still).t <= P.box(v.scroll).t + 0.5 and P.box(v.still).b >= P.box(v.scroll).b - 0.5, "it stays inside the list")
	eq(v.still:IsMouseWheelEnabled(), false, "the wheel goes through it")
	a:wheelOn(v.scroll, -1)
	w:advance(0.1)
	ok(v.scroll.content:GetTop() >= pin, "the list still scrolls")
	w:advance(0.6)
	ok(not v.still:IsShown(), "it is over")
	T.clean(w)
end)

test("v3 clicks: no pause when a click took nothing away, or a card went without a click", function()
	local list, did = gone(), {}
	local w, a, v, redraw = page({ left = list, riders = three() })
	local DR = a.W.Drive
	DR.BlockLeftEarly = function(key) did[#did + 1] = "no " .. key return false end -- (the engine says no)
	local rows = v.leftEarly.rows
	a:scrollIntoView(rows[1])
	w:advance(1)
	a:clickOn(rows[1].block)
	ok(not (v.still and v.still:IsShown()), "nothing went: nothing waits")
	a:clickOn(rows[2].block)
	eq(table.concat(did, ", "), "no cal rider, no dan hill", "the next click is taken at once")
	w:advance(1)
	-- the hold of the first one runs out by itself
	table.remove(list, 1)
	redraw()
	ok(not (v.still and v.still:IsShown()), "a row that goes by itself holds nothing up")
	live(DR, did, list, "BlockLeftEarly", "DismissLeftEarly")
	a:clickOn(rows[1].dismiss)
	eq(did[3], "dismiss dan hill")
	T.clean(w)
end)

test("v3 clicks: the pause works in a fight, without a protected call", function()
	local list, did = gone(), {}
	local w, a, v = page({ left = list })
	live(a.W.Drive, did, list, "BlockLeftEarly", "DismissLeftEarly")
	w:enterCombat(a)
	double(a, w, v.leftEarly.rows[1].dismiss)
	eq(table.concat(did, ", "), "dismiss cal rider")
	ok(not v.still:IsProtected(), "it is no protected frame")
	eq(#(a.blocked or {}), 0, "nothing was refused")
	T.clean(w)
end)

-- Two small buttons beside the big one, as the console's row has them: Skip, that means the next rider after each click, and Open, where Close
-- stands a moment later. say.skip, say.open: what they mean now; did: what a click did
local function small(o)
	local w, a, v = page({ riders = three() }, o)
	local W, did, say = a.W, {}, { skip = "dan hill", open = true }
	local Shows = W.Mod("UI.Driver.Draw").Shows
	local function pill(x)
		local b = W.Theme.Pill(v, "x", "dark", 60, 24)
		b:SetFrameLevel(v:GetFrameLevel() + 30)
		b:SetPoint("TOPLEFT", v, "TOPLEFT", x, 0)
		return b
	end
	local skip, open, close = pill(0), pill(80), pill(80)
	local function draw()
		open:SetShown(say.open)
		close:SetShown(not say.open)
		return Shows("skip", skip, say.skip and "skip " .. say.skip), Shows("go", say.open and open or close, say.open and "open" or "close")
	end
	local NEXT = { ["dan hill"] = "eve moss", ["eve moss"] = "fay moss" }
	skip:SetScript("OnClick", function()
		did[#did + 1] = "skip " .. say.skip
		say.skip = NEXT[say.skip]
		draw()
	end)
	open:SetScript("OnClick", function() did[#did + 1] = "open" say.open = false draw() end)
	close:SetScript("OnClick", function() did[#did + 1] = "close" say.open = true draw() end)
	return w, a, v, { skip = skip, open = open, close = close, draw = draw, say = say, did = did, Shows = Shows }
end

test("v3 clicks: a small button that comes to mean something else takes no second click", function()
	for _, gap in ipairs({ 0.05, 0.2, 0.5 }) do
		local w, a, v, s = small()
		s.draw()
		for _, x in ipairs({ { s.skip, "skip dan hill" }, { s.open, "open" } }) do
			local at, y = middle(x[1])
			a:clickAt(at, y)
			w:advance(gap)
			a:clickAt(at, y)
			eq(s.did[#s.did], x[2], x[2] .. ": twice, " .. gap .. " s apart")
			w:advance(0.7)
		end
		eq(#s.did, 2, "two clicks counted")
		a:clickOn(s.skip)
		a:clickOn(s.close)
		eq(table.concat(s.did, ", "), "skip dan hill, open, skip eve moss, close", "after the pause a click counts")
		T.clean(w)
	end
end)

test("v3 clicks: a small button's first click is never lost", function()
	local w, a, v, s = small()
	local on, go = s.draw()
	ok(not on and not go, "just drawn: nothing waits")
	for _ = 1, 3 do s.draw() end
	a:clickOn(s.open)
	eq(s.did[1], "open", "the first click")
	w:advance(1)
	-- nobody to skip, and then somebody: nothing stood there that a click could have been meant for
	s.say.skip = nil
	s.draw()
	w:advance(1)
	s.say.skip = "dan hill"
	eq(s.draw(), false, "an empty place that gets its button")
	a:clickOn(s.skip)
	eq(s.did[2], "skip dan hill")
	-- the page is shut and opened again: another rider, but no one read the old name
	a.W.UI.Toggle(false)
	w:advance(1)
	T.openDrive(a)
	w:advance(1)
	s.say.skip = "fay moss"
	eq(s.draw(), false, "a page that was just opened")
	T.clean(w)
end)

test("v3 clicks: nothing ever holds the big button back", function()
	local w, a, v, s = small()
	local big = a.W.Drive.button
	eq(s.Shows("big", big, "summon dan hill"), false)
	eq(s.Shows("big", big, "summon eve moss"), false, "it means somebody else now, and still takes its click")
	eq(big.wuberRest, nil, "no frame lies on it")
	s.draw()
	local slot = a:topAt(v.slot)
	a:clickOn(s.skip)
	ok(s.skip.wuberRest:IsShown(), "control: Skip waits")
	eq(a:topAt(v.slot), slot, "the big button's place takes what it took")
	w:enterCombat(a)
	w:advance(1)
	a:clickOn(s.skip)
	ok(s.skip.wuberRest:IsShown(), "in a fight as well")
	eq(#(a.blocked or {}), 0, "without a protected call")
	T.clean(w)
end)
