-- Tests for 2.6.3 step 08c: Earnings "All time" and "Best shift: %s on %s", and weekly card gold.
-- All computed from the driver's log: no new saved field, nothing sent.
-- Loaded by tests/run.lua with its helper table T (tests/earnings_records/ is auto-discovered).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function at(y, m, d, h, mi)
	return os.time({ year = y, month = m, day = d, hour = h or 12, min = mi or 0, sec = 0 })
end

local function driverWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	if opts.advanced ~= nil then
		W.db.advanced = opts.advanced
		W.Fire("SETTINGS", "advanced")
	end
	if opts.prepare then opts.prepare(W, a, w) end
	if opts.openEarnings then
		T.openDrive(a)
		W.UI.ShowDrive("earnings")
		w:advance(1)
	end
	return w, a, W, W.UI.drive and W.UI.drive.screens and W.UI.drive.screens.earnings
end

local function has(list, s)
	for _, v in ipairs(list) do
		if v == s then return true end
	end
	return false
end

local function hasPrefix(list, prefix)
	for _, v in ipairs(list) do
		if type(v) == "string" and v:sub(1, #prefix) == prefix then return true end
	end
	return false
end

test("earnings records 1: DR.EarningsRecords computes all-time totals and best shift from the log (me and crew)", function()
	local w, a, W = driverWorld()
	local DR = W.Drive
	ok(type(DR.EarningsRecords) == "function", "DR.EarningsRecords exists")

	-- Empty log
	local empty = DR.EarningsRecords("me")
	eq(empty.copper, 0, "empty log: 0 copper")
	eq(empty.rides, 0, "empty log: 0 rides")
	eq(empty.bestCopper, 0, "empty log: 0 bestCopper")
	eq(empty.bestAt, nil, "empty log: nil bestAt")

	-- Zero-copper ride only: counts ride, no best shift
	local l = DR.Log()
	local d0 = at(2026, 9, 10, 18, 0)
	l.rides = { d0 .. ",0,Free Rider,Undercity,m,0" }
	local zero = DR.EarningsRecords("me")
	eq(zero.rides, 1, "zero-copper ride counted")
	eq(zero.copper, 0, "zero-copper total is 0")
	eq(zero.bestCopper, 0, "zero-copper ride does not set bestCopper")
	eq(zero.bestAt, nil, "zero-copper ride does not set bestAt")

	-- Paid rides across multiple days, including > 30 days ago (Sept 15) and best day (Nov 3: 14g across 2 rides)
	local dOld = at(2026, 9, 15, 20, 0)
	local dBest1 = at(2026, 11, 3, 19, 0)
	local dBest2 = at(2026, 11, 3, 21, 0)
	local dOther = at(2026, 11, 10, 18, 0)
	local dCrew = at(2026, 11, 12, 20, 0)
	l.rides = {
		dOld .. ",50000,Old Rider,Undercity,t,50000",
		dBest1 .. ",80000,Rider One,Undercity,t,80000",
		dBest2 .. ",60000,Rider Two,Undercity,t,60000",
		dOther .. ",100000,Rider Three,Undercity,t,100000",
	}
	l.team = {
		dCrew .. ",200000,Crew Rider,Undercity,vex shade,vex shade",
	}

	local me = DR.EarningsRecords("me")
	eq(me.rides, 4, "me: all 4 rides including >30 days ago")
	eq(me.copper, 290000, "me: 29g all time")
	eq(me.bestCopper, 140000, "me: 14g best shift (sum of two rides on Nov 3)")
	eq(me.bestAt, dBest2, "me: bestAt is on Nov 3")

	-- Crew scope includes team rides
	local crew = DR.EarningsRecords("crew")
	eq(crew.rides, 5, "crew: 5 rides including team")
	eq(crew.copper, 490000, "crew: 49g all time")
	eq(crew.bestCopper, 200000, "crew: 20g best shift from team day")
	eq(crew.bestAt, dCrew, "crew: bestAt is on Nov 12")

	-- Tie-breaking: two days with identical 14g -> picks the newer day deterministically
	local dTie = at(2026, 11, 14, 22, 0)
	l.rides[#l.rides + 1] = dTie .. ",140000,Tie Rider,Undercity,t,140000"
	local tied = DR.EarningsRecords("me")
	eq(tied.bestCopper, 140000, "tie: bestCopper still 14g")
	eq(tied.bestAt, dTie, "tie: newer day wins deterministically")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("earnings records 2: Earnings screen shows All time and Best shift (and hides them when empty)", function()
	-- Empty log: both lines hidden
	local w0, a0, W0, e0 = driverWorld({ openEarnings = true, advanced = true })
	ok(e0.allTime ~= nil and e0.bestShift ~= nil, "Earnings screen builds allTime and bestShift fontstrings")
	ok(not e0.allTime:IsShown(), "empty log: allTime hidden")
	ok(not e0.bestShift:IsShown(), "empty log: bestShift hidden")
	eq(#w0.errors, 0, "no Lua errors on empty earnings")
	T.clean(w0)

	-- Zero-copper ride only: allTime shown, bestShift hidden
	local wZ, aZ, WZ, eZ = driverWorld({
		openEarnings = true,
		advanced = false,
		prepare = function(W)
			local l = W.Drive.Log()
			l.rides = { at(2026, 11, 3, 19, 0) .. ",0,Free Rider,Undercity,m,0" }
		end,
	})
	ok(eZ.allTime:IsShown(), "zero-copper ride: allTime shown")
	eq(eZ.allTime:GetText(), "All time: 0g · 1 ride", "zero-copper ride: allTime shows 0g and 1 ride")
	ok(not eZ.bestShift:IsShown(), "zero-copper ride: bestShift stays hidden")
	eq(#wZ.errors, 0, "no Lua errors on zero-copper earnings")
	T.clean(wZ)

	-- Paid rides on multiple days, including > 30 days ago and a 14g shift on 3 Dec
	local w, a, W, e = driverWorld({
		openEarnings = true,
		advanced = true,
		prepare = function(W)
			local me = W.myKey
			W.Drive.Crew = function()
				return {
					{ name = T.ANITA, key = me, role = "lock", app = true, here = true, shards = 12, me = true },
					{ name = "Vex Shade", key = "vex shade", role = "lock", app = true, here = true, shards = 9 },
				}
			end
			local l = W.Drive.Log()
			l.rides = {
				at(2026, 9, 10, 19, 0) .. ",50000,Old Rider,Undercity,t,50000",
				at(2026, 12, 3, 19, 0) .. ",80000,Rider One,Undercity,t,80000",
				at(2026, 12, 3, 21, 0) .. ",60000,Rider Two,Undercity,t,60000",
				at(2026, 11, 10, 18, 0) .. ",100000,Rider Three,Undercity,t,100000",
			}
			l.team = {
				at(2026, 12, 5, 20, 0) .. ",200000,Crew Rider,Undercity,vex shade,vex shade",
			}
		end,
	})
	ok(e.allTime:IsShown(), "paid rides: allTime shown")
	ok(e.bestShift:IsShown(), "paid rides: bestShift shown")
	eq(e.allTime:GetText(), "All time: 29g · 4 rides", "me: all-time totals include rides > 30 days ago")
	eq(e.bestShift:GetText(), "Best shift: 14g on 3 Dec", "me: best shift formats gold and day/month without leading zero")

	-- Switch to Crew scope: both lines reflect crew totals
	a:clickOn(e.who.buttons[2])
	w:advance(1)
	eq(e.allTime:GetText(), "All time: 49g · 5 rides", "crew: all-time totals include team rides")
	eq(e.bestShift:GetText(), "Best shift: 20g on 5 Dec", "crew: best shift includes team day")

	-- Simple mode also shows both lines
	W.db.advanced = false
	W.Fire("SETTINGS", "advanced")
	w:advance(1)
	ok(e.allTime:IsShown(), "simple mode: allTime shown")
	ok(e.bestShift:IsShown(), "simple mode: bestShift shown")

	-- Localized date: deDE uses W.Locale.ShortDate ("3. Dez." or "5. Dez.")
	local packFn = W.LocalePacks and W.LocalePacks.deDE
	if type(packFn) == "function" then
		W.Locale.Use("deDE", packFn)
		e.update()
		local bt = e.bestShift:GetText() or ""
		ok(bt:find("Dez.", 1, true) ~= nil, "deDE: bestShift uses W.Locale.ShortDate (got: " .. bt .. ")")
		W.Locale.Use("enUS")
	end

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("earnings records 3: Core.Wrapped.Week exposes gold and weekly card shows the week's gold", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {
		saved = {
			Wuber = {
				coach = true,
				newsSeen = "9.9.9",
				weeklyRecap = false,
				drive = {
					log = {
						v = 1,
						rides = {
							at(2026, 11, 8, 20) .. ",50000,Old Rider,Ratchet,t,50000",
							at(2026, 11, 10, 20) .. ",80000,Kim Lee,Ratchet,t,80000",
							at(2026, 11, 11, 20) .. ",60000,Kim Lee,Ratchet,t,60000",
							at(2026, 11, 16, 1) .. ",90000,New Week,Ratchet,t,90000",
						},
					},
				},
			},
		},
	})
	T.settle(w)

	local CW = r.W.Mod("Core.Wrapped")
	local Weekly = r.W.Mod("UI.Weekly")

	-- Last week (Monday 9 Nov .. Sunday 15 Nov): 2 summons, 14g
	local wk = CW.Week(at(2026, 11, 12))
	eq(wk.summons, 2, "two summons last week")
	eq(wk.gold, 140000, "Core.Wrapped.Week exposes week's gold in copper (14g)")

	local lines = Weekly.Lines(wk, nil)
	local texts = {}
	for _, l in ipairs(lines) do texts[#texts + 1] = l.text end
	ok(has(texts, "Gold earned: 14g"), "Weekly.Lines shows Gold earned: 14g (got: " .. table.concat(texts, " | ") .. ")")

	-- Showing the weekly card puts the gold line on screen
	ok(Weekly.Show("last", nil, true), "weekly card opens for last week")
	w:advance(1)
	-- (3.0.0) in a row of its own: the words at the left, how much at the right
	local label, value = r:findText("Gold earned")[1], r:findText("14g")[1]
	ok(label and value, "Gold earned and 14g are drawn on the weekly card")
	ok(math.abs(label:GetTop() - value:GetTop()) < 8 and label:GetRight() < value:GetLeft(), "in one row")
	Weekly.Hide()

	-- Zero gold week (e.g. 0-copper summons): no "Gold earned:" line (never "free" or "0c")
	local zeroLines = Weekly.Lines({ rides = 0, saved = 0, medals = {}, summons = 2, riders = 2, gold = 0 }, nil)
	local zeroTexts = {}
	for _, l in ipairs(zeroLines) do zeroTexts[#zeroTexts + 1] = l.text end
	ok(not hasPrefix(zeroTexts, "Gold earned:"), "zero gold omits Gold earned line")

	-- Quiet week with no summons: gold is 0
	local quiet = CW.Week(at(2026, 10, 20))
	eq(quiet.gold, 0, "quiet week has 0 gold")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("earnings records: scrolling to bottom never slices a heatmap day label at the view top", function()
	local w, a, W, s = driverWorld({
		advanced = true,
		openEarnings = true,
		prepare = function(W)
			local t = os.time() - 3600
			local l = W.Drive.Log()
			l.rides = {
				(t - 86400) .. ",70000,Ben Rider,Ratchet,t,70000",
				t .. ",50000,Kim Lee,Ratchet,t,50000",
			}
		end,
	})
	ok(s and s.scroll and s.heat, "earnings screen and heatmap built")
	s.range = "week"
	s.update()

	local function slicedAtTop()
		local vt = s.scroll:GetTop()
		if not vt then return nil end
		local hit
		local function walk(f)
			if hit then return end
			for _, r in ipairs({ f:GetRegions() }) do
				if r:GetObjectType() == "FontString" and r:IsShown() then
					local tx = r:GetText()
					local rt, rb = r:GetTop(), r:GetBottom()
					if type(tx) == "string" and tx:match("%S") and rt and rb and rt > vt + 1.5 and rb < vt - 1.5 then
						hit = tx .. (" (top=%.1f bot=%.1f vs viewTop=%.1f)"):format(rt, rb, vt)
						return
					end
				end
			end
			for _, ch in ipairs({ f:GetChildren() }) do if ch:IsShown() then walk(ch) end end
		end
		walk(s.content)
		return hit
	end

	local origY = s.scrollY
	ok(origY and origY > 0, "earnings scrollY is set")
	for dy = -12, 12, 3 do
		s.scrollY = origY + dy
		s.scroll:ClearAllPoints()
		s.scroll:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -s.scrollY)
		s.scroll:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 6 + (s.strip or 0))
		s.update()
		ok((s.scroll.max or 0) > 0, "earnings scrolls at dy=" .. dy)
		s.scroll:ScrollTo(s.scroll.max, true)
		local bad = slicedAtTop()
		ok(bad == nil, "no text sliced at scroll top (dy=" .. dy .. "): " .. tostring(bad))
	end
	s.scrollY = origY
	s.scroll:ClearAllPoints()
	s.scroll:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -s.scrollY)
	s.scroll:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 0, 6 + (s.strip or 0))
	s.update()

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
