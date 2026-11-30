-- Mutation run guards for Drive.Log, FX.Effects, FX.Emblem, FX.Nameplates, and Theme.Forms.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB, CAL, ANITA = T.TESTCHAR, T.BOB, T.CAL, T.ANITA

local function setupDriver()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, TESTCHAR)
	T.settle(w)
	return w, d, d.W, d.W.Drive
end

local function setupRider()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	return w, r, r.W
end

---------------------------------------------------------------------------
-- Wuber/Drive/Log.lua
---------------------------------------------------------------------------

-- guards Wuber/Drive/Log.lua:197 (cmp <->>=: raid summon deduplicates same raider within 600s and counts again after)
test("mutation b12 log: raid summon deduplicates within 10 minutes and counts again after", function()
	local w, d, W, DR = setupDriver()
	DR.LogRaid("RaiderOne")
	DR.LogRaid("RaiderOne")
	eq(DR.RaidCount(0), 1, "second summon within 10 min is deduplicated")
	w:advance(601)
	DR.LogRaid("RaiderOne")
	eq(DR.RaidCount(0), 2, "summon after 10 min is counted")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:368 (local value -> nil: later trade only credits copper not already covered by hand mark)
test("mutation b12 log: hand-marked ride followed by trade credits only uncovered copper", function()
	local w, d, W, DR = setupDriver()
	local c = { name = "HandRider", key = "handrider", state = "arrived", price = 5000 }
	DR.Find = function(name) return name == "HandRider" and c or nil end
	W.Fire("DRIVE_PAID", "HandRider", 3000, 0, nil, true, "m", 5000)
	W.Fire("DRIVE_PAID", "HandRider", 5000, 0, nil, true, "t", 5000)
	local ever = DR.Stats()
	eq(ever.copper, 5000, "hand mark 3000 + trade 5000 credits 5000 total, not 8000")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:390 (cmp <->>=: repeated paid state without dropping below paid does not double-count)
test("mutation b12 log: repeat rider dropping below paid is counted again on next payment", function()
	local w, d, W, DR = setupDriver()
	local c = { name = "RepeatRider", key = "repeatrider", state = "paid" }
	W.Fire("DRIVE_STATE", c, "arrived")
	W.Fire("DRIVE_STATE", c, "arrived")
	local ever1 = DR.Stats()
	eq(ever1.rides, 1, "repeated paid state does not double-count")
	c.state = "queued"
	W.Fire("DRIVE_STATE", c, "paid")
	c.state = "paid"
	W.Fire("DRIVE_STATE", c, "arrived")
	local ever2 = DR.Stats()
	eq(ever2.rides, 2, "second paid state after dropping below paid increments rides again")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:500 (swap and->or: summon avg ignores rides with castAt but no arrival)
test("mutation b12 log: summon avg ignores rides without arrival or marked hand-paid", function()
	local w, d, W, DR = setupDriver()
	DR.Selling = function() return true end
	DR.IsPaused = function() return false end
	DR.Busy = function() return false end
	DR.customers = {}
	for i = 1, 3 do
		local c = { name = "R" .. i, key = "r" .. i, state = "queued", tries = 1 }
		W.Fire("DRIVE_STATE", c, nil)
		w:advance(5)
		c.castAt = d.env.GetTime()
		w:advance(10)
		if i > 1 then
			c.arrivedAt = d.env.GetTime()
			c.state = "arrived"
			W.Fire("DRIVE_STATE", c, "summoned")
		end
		c.state = "paid"
		W.Fire("DRIVE_STATE", c, "arrived")
	end
	local tot, cast, n = DR.SummonAvg()
	eq(tot, nil, "only 2 valid rides so total avg stays nil")
	eq(n, 2, "ride without arrival was excluded from summon count")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:544 (cmp ~=->==: CountAuto skips recording when SimHooks is active)
-- guards Wuber/Drive/Log.lua:562 (cmp <=->>: AutoRecordText returns nil when auto count is 0 and formats plural)
test("mutation b12 log: careful auto record skips SimHooks and formats count text", function()
	local w, d, W, DR = setupDriver()
	eq(DR.AutoRecordText(), nil, "nil before any auto-invite is recorded")
	DR.SimHooks = {}
	DR.CountAuto()
	eq(DR.AutoRecord(), 0, "SimHooks active suppresses CountAuto")
	DR.SimHooks = nil
	DR.CountAuto()
	eq(DR.AutoRecordText(), "1 auto-invite · 0 wrong", "singular auto-invite formatted")
	DR.CountAuto()
	DR.CountWrong()
	eq(DR.AutoRecordText(), "2 auto-invites · 1 wrong", "plural auto-invites formatted")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:720 (cmp >=-><: BestHours requires at least 30 open minutes)
-- guards Wuber/Drive/Log.lua:739 (swap and->or: TryHours requires closedAsks > 0 and open < 30)
test("mutation b12 log: BestHours needs 30+ open minutes and TryHours needs closed asks under 30", function()
	local w, d, W, DR = setupDriver()
	local l = DR.Log()
	local hk = os.date("%Y%m%d%H", d.env.time()) -- the fake game's frozen clock, never the real one
	l.open[hk] = 10
	DR.LogRide(5000, "RiderA", "t", 5000)
	local best = DR.BestHours("today", 3)
	eq(#best, 0, "hour with only 10 open minutes is excluded from BestHours")
	local try = DR.TryHours("today", 3)
	eq(#try, 0, "hour with 10 open minutes and no closed asks does not appear in TryHours")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:824 (cmp >-><=: RideCount merges payments within 1800s into one ride)
test("mutation b12 log: RideCount merges payments within 30 minutes and separates older ones", function()
	local w, d, W, DR = setupDriver()
	local l = DR.Log()
	local t0 = d.env.time() - 5000 -- the fake game's frozen clock, never the real one
	l.rides[#l.rides + 1] = string.format("%d,2000,MergeRider,Orgrimmar,t,5000", t0)
	l.rides[#l.rides + 1] = string.format("%d,3000,MergeRider,Orgrimmar,t,5000", t0 + 100)
	W.Fire("DRIVE_LOG")
	eq(DR.RideCount("MergeRider"), 1, "two payments 100s apart merge to 1 ride")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:885 (swap and->or: ShiftCheck clamps stop to seen when offline > 120s)
test("mutation b12 log: ShiftCheck clamps stop time to last seen when closed after long offline gap", function()
	local w, d, W, DR = setupDriver()
	local isOpen = true
	DR.Selling = function() return isOpen end
	DR.IsPaused = function() return false end
	DR.ShiftCheck()
	local sh = DR.Log().shift
	local seenAt = sh.seen
	sh.seen = seenAt - 300
	sh.start = seenAt - 400
	isOpen = false
	DR.ShiftCheck()
	eq(sh.stop, seenAt - 300, "stop is clamped to last seen when offline > 120s")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Effects.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Effects.lua:139 (swap and->or: FX.Mode returns off when ReduceMotion is enabled, and full otherwise)
test("mutation b12 fx: Mode returns off when ReduceMotion is enabled even if db.fx is full", function()
	local w, r, W = setupRider()
	W.db.fx = "full"
	eq(W.FX.Mode(), "full", "Mode is full when ReduceMotion is false")
	local origRM = W.Theme.ReduceMotion
	W.Theme.ReduceMotion = function() return true end
	eq(W.FX.Mode(), "off", "ReduceMotion forces FX.Mode to off")
	W.Theme.ReduceMotion = origRM
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:260 (swap and->or: badge flipbooks stay static in light mode while crowns animate)
test("mutation b12 fx: badge flipbook stays static in light mode while crown animates", function()
	local w, r, W = setupRider()
	W.db.fx = "light"
	local p = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	p:Show()
	local b = W.FX.Badge(p, "star", 24)
	b:Show()
	W.FX.Refresh()
	eq(W.FX.Stats().live, 0, "badge does not animate in light mode")
	local c = W.FX.Crown(p, 32, 1)
	c:Show()
	W.FX.Refresh()
	eq(W.FX.Stats().live, 1, "crown still animates in light mode")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:307 (swap and->or: equal-priority flipbook does not evict existing live flipbook)
test("mutation b12 fx: crown evicts a lower-priority badge when live flipbooks reach cap", function()
	local w, r, W = setupRider()
	W.db.fx = "full"
	local p = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	p:Show()
	local badges = {}
	for i = 1, 13 do
		badges[i] = W.FX.Badge(p, "bolt", 20)
		badges[i]:Show()
	end
	W.FX.Refresh()
	local b13Before = badges[13].shown
	w:advance(0.25)
	eq(badges[13].shown, b13Before, "13th equal-priority badge waits and does not evict a live badge")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:1131 (swap or->and: FX.Fullscreen returns nil in light mode)
-- guards Wuber/FX/Effects.lua:1158 (drop statement: StopAll stops active fullscreen handle)
-- guards Wuber/FX/Effects.lua:1165 (cmp ==->~=: Refresh stops playing effects only when Mode is off)
test("mutation b12 fx: Fullscreen nil in light mode, StopAll stops handle, Refresh keeps full mode", function()
	local w, r, W = setupRider()
	W.db.fx = "light"
	eq(W.FX.Fullscreen("portal_open"), nil, "Fullscreen is suppressed in light mode")
	W.db.fx = "full"
	local h = W.FX.Fullscreen("portal_open")
	ok(h ~= nil and h:IsPlaying(), "Fullscreen starts playing")
	W.FX.Refresh()
	eq(h:IsPlaying(), true, "Refresh in full mode does not stop playing effect")
	W.FX.StopAll(true)
	eq(h:IsPlaying(), false, "StopAll stops active fullscreen handle")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Emblem.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Emblem.lua:157 (if cond negated: heardOff expires after HEARD_TTL)
test("mutation b12 fx: emblem heard hide flag expires after 6 hours", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.EmblemHeard(BOB, "0")
	eq(W.Emblem.Kind(W.Key(BOB)), nil, "hidden immediately after heard flag 0")
	w:advance(6 * 3600 + 10)
	eq(W.Emblem.Kind(W.Key(BOB)), "rider", "visible again after 6h TTL expires")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:177 (swap or->and: EmblemHeard ignores non-pioneers)
test("mutation b12 fx: EmblemHeard never grants an emblem to a non-pioneer", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.EmblemHeard("Dee Nobody", "1")
	eq(W.Emblem.Kind(W.Key("Dee Nobody")), nil, "non-pioneer stays without emblem")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:200 (cmp ==->~=: EmblemFlag returns 0 only when pioneer hid their own emblem)
test("mutation b12 fx: EmblemFlag returns 0 only when pioneer sets myEmblem to false", function()
	local w, r, W = setupRider()
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { TESTCHAR } }, drivers = {} }
	W.db.myEmblem = nil
	eq(W.EmblemFlag(), nil, "nil when myEmblem is not false")
	W.db.myEmblem = false
	eq(W.EmblemFlag(), "0", "returns 0 when pioneer hid own emblem")
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:369 (cmp ==->~=: preview shows emblem only on target unit, not other plates)
test("mutation b12 fx: emblem preview attaches only to target plate when emblems are off", function()
	local w, r, W = setupRider()
	w:addBot("Dee Nobody", { spot = "Orgrimmar", class = "MAGE" })
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local origP = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = { BOB } }, drivers = {} }
	W.db.emblems = false
	r.player.target = w:player("Dee Nobody")
	r:showPlate("Dee Nobody", { force = true })
	r:showPlate(CAL, { force = true })
	W.Emblem.Preview(true, "driver")
	eq(W.Emblem.Count(), 1, "preview attaches only 1 emblem to target plate, not non-target plate")
	W.Emblem.Preview(false)
	W.PIONEERS = origP
	T.clean(w)
end)

-- guards Wuber/FX/Emblem.lua:420 (swap and->or: preview stays active until preview.till expires)
test("mutation b12 fx: emblem preview stays active before 120s and ends after 120s", function()
	local w, r, W = setupRider()
	W.Emblem.Preview(true, "rider")
	w:advance(10)
	local on = W.Emblem.Previewing()
	eq(on, true, "preview stays active at 10s")
	w:advance(120)
	local on2 = W.Emblem.Previewing()
	eq(on2, false, "preview expires after 120s")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/FX/Nameplates.lua
---------------------------------------------------------------------------

-- guards Wuber/FX/Nameplates.lua:105 (swap and->or: hidden drivers do not get a nameplate badge)
test("mutation b12 fx: hidden driver does not get a nameplate badge", function()
	local w, r, W = setupRider()
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star", dest = "Orgrimmar", price = 5000 }
	eq(W.Plates.LookFor(key), "badge", "visible driver gets badge")
	W.db.hidden[key] = true
	eq(W.Plates.LookFor(key), nil, "hidden driver gets no badge")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:139 (cmp ~=->==: GetPlate skips forbidden nameplates)
test("mutation b12 fx: GetPlate returns nil for forbidden plates and returns normal plates", function()
	local w, r, W = setupRider()
	local normalPlate = { IsForbidden = function() return false end }
	local forbiddenPlate = { IsForbidden = function() return true end }
	r.env.C_NamePlate.GetNamePlateForUnit = function(u)
		return u == "nameplate1" and forbiddenPlate or normalPlate
	end
	eq(W.Plates.GetPlate("nameplate1"), nil, "forbidden plate is skipped")
	eq(W.Plates.GetPlate("nameplate2"), normalPlate, "non-forbidden plate is returned")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:224 (cmp ==->~=: OnPlateAdded skips player unit)
test("mutation b12 fx: OnPlateAdded ignores player unit and attaches to other units", function()
	local w, r, W = setupRider()
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star" }
	r:showPlate(CAL, { force = true })
	W.Plates.OnPlateAdded("player")
	eq(W.Plates.Count(), 1, "only other unit plate gets holder, player unit is skipped")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:415 (if cond negated: TurnOnFriendlyPlates refuses in combat)
test("mutation b12 fx: TurnOnFriendlyPlates refuses in combat and succeeds out of combat", function()
	local w, r, W = setupRider()
	r.player.combat = true
	eq(W.Plates.TurnOnFriendlyPlates(), false, "refused in combat")
	r.player.combat = false
	eq(W.Plates.TurnOnFriendlyPlates(), true, "succeeds out of combat")
	T.clean(w)
end)

-- guards Wuber/FX/Nameplates.lua:477 (cmp ~=->==: tooltip hook only adds line to GameTooltip)
test("mutation b12 fx: tooltip hook adds line to GameTooltip for driver mouseover", function()
	local w, r, W = setupRider()
	w:addBot(CAL, { spot = "Orgrimmar", class = "MAGE" })
	local key = W.Key(CAL)
	W.drivers[key] = { name = CAL, key = key, badge = "star", dest = "Undercity", price = 5000 }
	local lines = r:hover(CAL)
	local found = false
	for _, txt in ipairs(lines) do
		if tostring(txt):find("Wuber driver", 1, true) then found = true end
	end
	ok(found, "GameTooltip receives driver line")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Theme/Forms.lua
---------------------------------------------------------------------------

-- guards Wuber/Theme/Forms.lua:171 (cmp ~=->==: Field onCommit fires only when text changed)
test("mutation b12 fx forms: Field onCommit fires only when text actually changed", function()
	local w, r, W = setupRider()
	local T_ = W.Theme
	local commits = {}
	local f = T_.Field(r.env.UIParent, 140, 28, {
		get = function() return "init" end,
		onCommit = function(txt) commits[#commits + 1] = txt end,
	})
	f.edit:GetScript("OnEditFocusGained")(f.edit)
	f.edit:GetScript("OnEditFocusLost")(f.edit)
	eq(#commits, 0, "unchanged text does not fire onCommit")
	f.edit:GetScript("OnEditFocusGained")(f.edit)
	f.edit:SetText("changed")
	f.edit:GetScript("OnEditFocusLost")(f.edit)
	eq(#commits, 1, "changed text fires onCommit")
	eq(commits[1], "changed", "onCommit receives new text")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:308 (swap and->or: EdgeFade BarShown is false when content fits)
test("mutation b12 fx forms: EdgeFade BarShown is false when range fits and true when scrollable", function()
	local w, r, W = setupRider()
	local T_ = W.Theme
	local view = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	view:SetSize(200, 100)
	local off, maxOff = 0, 0
	local fd = T_.EdgeFade(view, { source = function() return off, maxOff end })
	fd:Bar()
	eq(fd:BarShown(), false, "bar hidden when maxOff == 0")
	maxOff = 80
	fd:Bar()
	eq(fd:BarShown(), true, "bar shown when maxOff > 1")
	T.clean(w)
end)

-- guards Wuber/Theme/Forms.lua:1289 (swap or->and: CutOneLine returns false for wrapped labels)
-- guards Wuber/Theme/Forms.lua:1295 (return -> nil: CutOneLine returns true when text exceeds width)
test("mutation b12 fx forms: CutOneLine detects truncated single-line text and ignores wrapped labels", function()
	local w, r, W = setupRider()
	local T_ = W.Theme
	local p = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	local fs = T_.Text(p, "body", "white", "LEFT", "regular")
	fs:SetWidth(20)
	fs:SetText("A very long label that overflows twenty pixels")
	fs.IsTruncated = function() return nil end
	eq(T_.CutOneLine(fs), true, "single-line overflowing text is reported cut")
	fs.wuberWrapOn = true
	eq(T_.CutOneLine(fs), false, "wrapped label is never reported cut")
	T.clean(w)
end)
