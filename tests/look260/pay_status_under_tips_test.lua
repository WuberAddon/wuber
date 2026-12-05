-- (2.6.0 look) The pay card: the status bar ("Waiting for Mia to trade", the trade's "Type 60s, click Trade") sits in the
-- card right under the tip row, and the card ends just under it; End ride follows under the card. Before this change the
-- status stood at the window's foot, an empty area between the tip row and it: tests 1 to 4 failed (a gap of about 200 px).
-- Covers arrived and paying (trade open), the Custom stops open, a free ride (no tip row: the status under the band), and the
-- window's wide choice (the Found page keeps one width: the same card). The Custom key is clicked where it is drawn (topmost).
-- Loaded by tests/run.lua with its helper table T (tests/look260/ is found by the folder sweep).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA = "Mia Runner"
local GAP_MAX, FOOT_MAX = 12, 16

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

-- the promise on whatever pay card is showing now
local function checkCard(r, s, what, needRow)
	local pc, a = s.pay, s.action
	ok(pc:IsVisible(), what .. ": the pay card shows")
	ok(a:IsVisible(), what .. ": the status bar shows")
	local cb, ab = box(pc), box(a)
	ok(cb and ab, what .. ": card and status have a place")
	local low, rowName = rowBottom(s)
	if needRow then ok(low ~= nil, what .. ": " .. rowName .. " shows") end
	local over = low or box(pc.band).b
	local gap = over - ab.t
	ok(gap >= 0 and gap <= GAP_MAX, ("%s: the status is right under %s (gap %.1f, at most %d)"):format(what, low and rowName or "the band", gap, GAP_MAX))
	local foot = ab.b - cb.b
	ok(foot >= 0 and foot <= FOOT_MAX, ("%s: the card ends just under the status (%.1f px, at most %d)"):format(what, foot, FOOT_MAX))
	ok(ab.l >= cb.l and ab.r <= cb.r and ab.t <= cb.t, what .. ": the status lies inside the card")
	-- nothing on the card overlaps another, and End ride is clear of the card
	local parts = { { "kicker", pc.kicker }, { "amount", pc.big }, { "fare line", pc.sub }, { "flying line", pc.flight }, { "status", a } }
	if s.pick:IsVisible() then parts[#parts + 1] = { "Custom stops", s.pick }
	else for i, k in ipairs(s.tipKeys) do parts[#parts + 1] = { "tip key " .. i, k } end end
	local shown = {}
	for _, p in ipairs(parts) do
		if p[2]:IsVisible() then
			local b = box(p[2])
			if p[2].GetStringHeight and b then b.t, b.b = b.t, b.t - (tonumber(p[2]:GetStringHeight()) or 0) end -- a text: its lines
			shown[#shown + 1] = { p[1], b }
		end
	end
	for i = 1, #shown do
		for j = i + 1, #shown do
			local ki, kj = shown[i][1], shown[j][1]
			local both = ki:find("^tip key") and kj:find("^tip key")
			ok(both or not overlap(shown[i][2], shown[j][2]), what .. ": " .. ki .. " and " .. kj .. " do not overlap")
		end
	end
	if s.endRide:IsVisible() then
		local eb = box(s.endRide)
		ok(not overlap(eb, cb), what .. ": End ride is clear of the card")
		ok(cb.b - eb.t >= 0 and cb.b - eb.t <= GAP_MAX, what .. ": End ride follows just under the card")
	end
	-- the status keeps its words whole
	ok(not (a.label.IsTruncated and a.label:IsTruncated()), what .. ": the status words are whole: " .. tostring(a.label:GetText()))
end

test("look pay status 1: arrived, the status bar sits right under the tip row and the card ends under it", function()
	local w, r, s = found("arrived")
	ok(s.frame:IsVisible(), "the Found screen shows")
	ok(r:findText("Waiting for Mia to trade")[1] ~= nil, "the status says who opens the trade: " .. table.concat(r:visibleTexts(), " | "))
	checkCard(r, s, "arrived", true)
	T.clean(w)
end)

test("look pay status 2: paying with the trade open, the status still sits under the tip row", function()
	local w, r, s = found("paying")
	r.W.tradeOpen = true
	r.W.UI.Refresh(true)
	w:advance(1)
	ok(r:findText("click Trade")[1] ~= nil, "the status says what to type: " .. table.concat(r:visibleTexts(), " | "))
	checkCard(r, s, "trade open", true)
	r.W.tradeOpen = nil
	T.clean(w)
end)

test("look pay status 3: the Custom stops open (clicked where Custom is drawn), the status moves under them", function()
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

test("look pay status 4: a free ride has no tip row: the status sits under the band, the card fits it", function()
	local w, r, s = found("arrived", { price = 0 })
	local low = rowBottom(s)
	eq(low, nil, "no tip row on a free ride")
	checkCard(r, s, "free ride", false)
	T.clean(w)
end)

test("look pay status 5: with the window's wide choice the pay card keeps the status under the tip row", function()
	local w, r, s = found("arrived")
	local Fold = r.W.UI.Fold
	if Fold and Fold.Toggle and not Fold.IsUnfolded() then Fold.Toggle() w:advance(2) end
	r.W.UI.Refresh(true)
	w:advance(1)
	checkCard(r, s, "wide choice", true)
	T.clean(w)
end)
