-- Cases taken out of tests/look260/pay_status_under_tips_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA = "Mia Runner"
-- (3.0.0) there is no pay card any more: the status is the sentence in the page's pinned foot, where the big button is until the landing,
-- and End ride is over it. The promises are the same: it is under what you choose, it is whole, and nothing lies on anything.
local FOOT_MAX = 24

-- a ride in W.ride in the given state, the phone open on it; returns world, rider and the Found screen
local function found(state, extra, advanced)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	if advanced ~= nil then r.W.SetAdvanced(advanced) end
	local ride = { id = "r7", driver = MIA, driverKey = "mia runner", short = "Mia", dest = "Undercity", price = 5000, state = state, at = r.env.GetTime() }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(1)
	return w, r, r.W.UI.state.screens.found
end

local function box(f)
	local l, rr, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
	if not (l and rr and t and b) then return nil end
	return { l = l, r = rr, t = t, b = b }
end
local function overlap(a, b)
	return math.min(a.r, b.r) - math.max(a.l, b.l) > 0.5 and math.min(a.t, b.t) - math.max(a.b, b.b) > 0.5
end

-- the lowest shown row over the status: the tip keys, or the Custom stops when open; nil: no row
local function rowBottom(s)
	if s.pick:IsVisible() then return box(s.pick).b, "the Custom stops" end
	local low
	for _, k in ipairs(s.tipKeys) do
		if k:IsVisible() then low = math.min(low or 1e9, box(k).b) end
	end
	return low, "the tip row"
end

-- the promise on whatever the page asks for now
local function checkCard(r, s, what, needRow)
	local a, win = s.action, box(r.W.UI.state.win)
	ok(s.card:IsVisible() and s.data.pay ~= nil, what .. ": the page says what to pay")
	ok(a:IsVisible(), what .. ": the status bar shows")
	local ab = box(a)
	local low, rowName = rowBottom(s)
	if needRow then ok(low ~= nil, what .. ": " .. rowName .. " shows") end
	ok((low or box(s.card).b) >= ab.t, ("%s: the status is under %s"):format(what, low and rowName or "the fare"))
	-- (3.0.0: BALLER MODE, or its empty place, is under the big button since the big button pays; the page ends under that)
	local foot = box(s.ballerBtn:IsVisible() and s.ballerBtn or s.under).b - win.b
	ok(foot >= 0 and foot <= FOOT_MAX, ("%s: the page ends just under the status (%.1f units, at most %d)"):format(what, foot, FOOT_MAX))
	ok(ab.l >= win.l and ab.r <= win.r, what .. ": the status lies inside the window")
	-- nothing on the page overlaps another
	local parts = { { "title", s.title }, { "line", s.sub }, { "name", s.card.name }, { "service", s.card.service }, { "what to do", s.card.note },
		{ "amount", s.card.big }, { "fare line", s.payLine }, { "flying line", s.flight }, { "BALLER MODE", s.ballerBtn }, { "End ride", s.endRide }, { "status", a } }
	if s.pick:IsVisible() then parts[#parts + 1] = { "Custom stops", s.pick }
	else for i, k in ipairs(s.tipKeys) do parts[#parts + 1] = { "tip key " .. i, k } end end
	local shown = {}
	for _, p in ipairs(parts) do
		if p[2]:IsVisible() and box(p[2]) then -- (a line with no words has no place)
			local b = box(p[2])
			if p[2].GetStringHeight and b then b.t, b.b = b.t, b.t - (tonumber(p[2]:GetStringHeight()) or 0) end -- a text: its lines
			shown[#shown + 1] = { p[1], b }
		end
	end
	ok(#shown >= 7, what .. ": control: the page's parts were looked at (" .. #shown .. ")")
	for i = 1, #shown do
		for j = i + 1, #shown do
			ok(not overlap(shown[i][2], shown[j][2]), what .. ": " .. shown[i][1] .. " and " .. shown[j][1] .. " do not overlap")
		end
	end
	ok(s.endRide:IsVisible() and box(s.endRide).b >= ab.t, what .. ": End ride shows over the status")
	-- the status keeps its words whole
	ok(not (a.label.IsTruncated and a.label:IsTruncated()), what .. ": the status words are whole: " .. tostring(a.label:GetText()))
end

test("look pay status 1: arrived, the status bar sits under the tip row and the page ends under it", function()
	local w, r, s = found("arrived")
	ok(s.frame:IsVisible(), "the Found screen shows")
	ok(r:findText("Waiting for Mia to trade")[1] ~= nil, "the status says who opens the trade: " .. table.concat(r:visibleTexts(), " | "))
	checkCard(r, s, "arrived", true)
	T.clean(w)
end)

test("look pay status 2: paying with the trade open, the status still sits under the tip row", function()
	local w, r, s = found("paying")
	do local real, who = r.env.UnitName, r.W.ride.payee or r.W.ride.driver -- (the game knows who the trade is with)
		r.env.UnitName = function(u, ...) if tostring(u):lower() == "npc" then return who end return real(u, ...) end end
	r.W.tradeOpen = true
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(r:findText("click Trade")[1] ~= nil, "the status says what to type: " .. table.concat(r:visibleTexts(), " | "))
	checkCard(r, s, "trade open", true)
	r.W.tradeOpen = nil
	T.clean(w)
end)

test("look pay status 3: the Custom stops open (clicked where Custom is drawn), the status stays under them", function()
	local w, r, s = found("arrived", nil, true)
	local custom = s.tipKeys[4]
	ok(custom:IsVisible(), "Advanced shows the Custom key")
	local top = r:clickOn(custom)
	eq(top, custom, "the click at Custom's centre lands on Custom")
	w:advance(1)
	ok(s.pick:IsVisible(), "the Custom stops open")
	checkCard(r, s, "Custom open", true)
	T.clean(w)
end)

test("look pay status 4: a free ride has no tip row: the status is still there, whole, and nothing overlaps", function()
	local w, r, s = found("arrived", { price = 0 })
	local low = rowBottom(s)
	eq(low, nil, "no tip row on a free ride")
	checkCard(r, s, "free ride", false)
	T.clean(w)
end)

test("look pay status 5: with the window's wide choice the page keeps the status under the tip row", function()
	local w, r, s = found("arrived")
	local Fold = r.W.UI.Fold
	if Fold and Fold.Toggle and not Fold.IsUnfolded() then Fold.Toggle() w:advance(2) end
	r.W.UI.Refresh(true)
	w:advance(1)
	checkCard(r, s, "wide choice", true)
	T.clean(w)
end)
