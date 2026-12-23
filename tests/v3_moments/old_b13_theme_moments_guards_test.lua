-- Cases taken out of tests/mutation/b13_theme_moments_guards_test.lua when version 3 was split up: they look at the screens of the part "moments" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/FX/Moments.lua guards
---------------------------------------------------------------------------

-- guards Wuber/FX/Moments.lua:101 (cmp ~=->==: OnDriveRitual only triggers on phase 'c')
-- guards Wuber/FX/Moments.lua:107 (swap or->and: OnDriveRitual requires FounderSummon == true)
-- guards Wuber/FX/Moments.lua:111 (drop statement: OnDriveRitual records castSeen so same ride plays once)
-- guards Wuber/FX/Moments.lua:113 (return -> nil: OnDriveRitual returns Fullscreen handle)
test("mutation b13 moments OnDriveRitual plays gold portal once per ride for founder phase c only", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local FX = W.FX

	local played = {}
	local origFull = FX.Fullscreen
	FX.Fullscreen = function(name, opts)
		played[#played + 1] = { name = name, opts = opts }
		return { Stop = function() end }
	end
	local origFounder = W.FounderSummon

	W.FounderSummon = function() return false end
	eq(FX.OnDriveRitual("RiderOne", "c", { ride = "r1" }), nil, "non-founder gets nil")
	eq(#played, 0, "non-founder does not play portal")

	W.FounderSummon = function() return true end
	eq(FX.OnDriveRitual("RiderOne", "start", { ride = "r1" }), nil, "non-'c' phase ignored")
	eq(#played, 0, "non-'c' phase does not play portal")

	local h = FX.OnDriveRitual("RiderOne", "c", { ride = "r1" })
	ok(h ~= nil, "founder phase 'c' returns handle")
	eq(#played, 1, "founder phase 'c' plays once")
	eq(played[1].name, "portal_open", "plays portal_open")
	eq(played[1].opts and played[1].opts.gold, true, "gold option set")

	eq(FX.OnDriveRitual("RiderOne", "c", { ride = "r1" }), nil, "second cast for same ride ignored")
	eq(#played, 1, "castSeen prevents duplicate portal")

	FX.Fullscreen = origFull
	W.FounderSummon = origFounder
	T.clean(w)
end)

-- guards Wuber/FX/Moments.lua:135 (drop statement: OnPaid marks paidSeen so same ride id plays once)
-- guards Wuber/FX/Moments.lua:149 (swap or->and: OnDrivePaid ignores manual mark or non-mine or zero copper)
-- guards Wuber/FX/Moments.lua:152 (cmp <->>=: OnDrivePaid deduplicates same payer within 5s)
-- guards Wuber/FX/Moments.lua:154 (local value -> nil: OnDrivePaid chooses coins for tip > 0 and paid otherwise)
-- guards Wuber/FX/Moments.lua:161 (cmp ==->~=: OnRating plays coins only for 5 stars)
test("mutation b13 moments OnDrivePaid, OnPaid, and OnRating burst rules and deduplication", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local FX = W.FX

	local bursts = {}
	local origFull = FX.Fullscreen
	FX.Fullscreen = function(name) bursts[#bursts + 1] = name end
	FX.paidAt, FX.paidWho = nil, nil

	eq(FX.OnDrivePaid("Ed", 5000, 0, nil, true, "m"), nil, "manual mark does not burst")
	eq(FX.OnDrivePaid("Ed", 0, 0, nil, true, "t"), nil, "zero copper does not burst")
	eq(FX.OnDrivePaid("Ed", 5000, 0, nil, false, "t"), nil, "not mine does not burst")
	eq(#bursts, 0, "ignored payments do not burst")

	eq(FX.OnDrivePaid("Ed-Realm", 5000, 0, nil, true, "t"), "paid", "traded without tip plays paid")
	eq(FX.OnDrivePaid("Ed-Realm", 5000, 0, nil, true, "t"), nil, "second OnDrivePaid for same payer within 5s deduplicated")
	FX.OnPaid("ride-ed", "Ed") -- within 5s, short name matches Ed-Realm
	eq(#bursts, 1, "OnPaid within 5s for same short name deduplicated")

	FX.OnPaid("ride-ed", "OtherBuyer") -- same ride id as already paidSeen
	eq(#bursts, 1, "OnPaid ignores duplicate ride id")

	eq(FX.OnDrivePaid("Alice", 5000, 1000, nil, true, "t"), "coins", "different buyer with tip plays coins")
	eq(#bursts, 2, "different buyer within 5s still bursts")

	FX.OnRating("r-rate", "Alice", 4)
	eq(#bursts, 2, "4-star rating does not burst")
	FX.OnRating("r-rate", "Alice", 5)
	eq(#bursts, 3, "5-star rating plays its moment")
	eq(bursts[3], "fivestar", "5-star burst is the five-star moment (2.6.5)")

	FX.Fullscreen = origFull
	T.clean(w)
end)

-- guards Wuber/FX/Moments.lua:84 (drop statement: OnRide marks arrived seen so arrival plays once)
-- guards Wuber/FX/Moments.lua:89 (drop statement: OnRide stops portalHandle when ride leaves portal/arrived)
-- guards Wuber/FX/Moments.lua:175 (drop statement: PLAYER_ENTERING_WORLD clears loading)
-- guards Wuber/FX/Moments.lua:207 (swap or->and: markRestored marks portal seen for restored arrived ride)
test("mutation b13 moments OnRide defers arrival across loading, stops portal on fail, and skips restored", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local FX = W.FX

	local stopped = 0
	local played = {}
	local origFull = FX.Fullscreen
	FX.Fullscreen = function(name)
		played[#played + 1] = name
		return { Stop = function() stopped = stopped + 1 end }
	end

	-- Portal then failed stops portalHandle
	FX.OnRide({ id = "fx1", state = "portal" })
	eq(played[1], "portal_open", "portal_open plays")
	FX.OnRide({ id = "fx1", state = "failed" })
	eq(stopped, 1, "portalHandle stopped when ride fails")

	-- Loading screen defers arrival until PLAYER_ENTERING_WORLD
	r:fire("PLAYER_LEAVING_WORLD")
	FX.OnRide({ id = "fx2", state = "arrived" })
	w:advance(0.2)
	eq(#played, 1, "arrival deferred while loading")
	r:fire("PLAYER_ENTERING_WORLD")
	w:advance(0.5)
	eq(played[2], "arrival", "arrival plays after PLAYER_ENTERING_WORLD")

	-- Same ride id does not replay arrival
	FX.OnRide({ id = "fx2", state = "paying" })
	w:advance(0.2)
	eq(#played, 2, "arrival plays only once per ride id")

	-- Restored ride from W.db.ride does not replay portal
	W.db.ride = { id = "fx3", state = "arrived" }
	W.Mod("FX.Moments").markRestored()
	FX.OnRide({ id = "fx3", state = "portal" })
	eq(#played, 2, "restored ride skips portal_open")

	FX.Fullscreen = origFull
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Moments.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Moments.lua:105 (swap and->or: MilestoneIcon uses m.icon only when in MEDIA_OK)
-- guards Wuber/UI/Moments.lua:106 (return -> nil: MilestoneIcon falls back to star)
-- guards Wuber/UI/Moments.lua:116 (cmp ==->~=: MilestoneInfo falls back to W.MILESTONES lookup)
test("mutation b13 moments MilestoneIcon and MilestoneInfo resolve icons and fallback milestones", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	eq(UI.MilestoneIcon("tier2"), "tier_silver", "tier id gets its level's medal (2.6.0)")
	eq(UI.MilestoneIcon("rides10"), "ms_10", "rides id gets its number (2.6.0)")
	eq(UI.MilestoneIcon("custom1", { icon = "heart" }), "heart", "valid MEDIA_OK icon kept")
	eq(UI.MilestoneIcon("custom2", { icon = "not_in_media" }), "star", "invalid icon falls back to star")

	local origInfo, origList = W.MilestoneInfo, W.MILESTONES
	W.MilestoneInfo = nil
	W.MILESTONES = { { id = "alpha", name = "Alpha" }, { id = "beta", name = "Beta" } }
	local m = UI.MilestoneInfo("beta")
	ok(type(m) == "table" and m.name == "Beta", "MilestoneInfo finds matching entry in W.MILESTONES")
	eq(UI.MilestoneInfo("missing"), nil, "MilestoneInfo returns nil for unknown id")
	W.MilestoneInfo, W.MILESTONES = origInfo, origList
	T.clean(w)
end)

-- guards Wuber/UI/Moments.lua:236 (cmp ~=->==: MAYOPEN_CLOSED only re-queues on cinematic)
-- guards Wuber/UI/Moments.lua:240 (drop statement: MAYOPEN_CLOSED re-inserts pop data at front)
-- guards Wuber/UI/Moments.lua:241 (drop statement: MAYOPEN_CLOSED hides active pop card)
-- guards Wuber/UI/Moments.lua:257 (cmp ~=->==: Celebrate counts non-tier additional milestones)
-- guards Wuber/UI/Moments.lua:271 (swap and->or: Celebrate formats singular vs plural extra milestones)
test("mutation b13 moments Celebrate formats extra milestones and cinematic re-queues pop card", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	local origInfo = W.MilestoneInfo
	W.MilestoneInfo = function(id) return { id = id, name = "First Ride", desc = "Took your first ride." } end

	UI.Celebrate("first", { "first", "tier1", "loyal" })
	local pop = UI.state.pop
	ok(pop and pop:IsShown(), "pop card shown")
	ok(has(pop.sub:GetText(), "Plus 1 more milestone."), "singular extra milestone excludes mainId and tier")

	pop:Hide()
	UI.Celebrate("first", { "first", "loyal", "nightowl" })
	ok(has(pop.sub:GetText(), "Plus 2 more milestones."), "plural extra milestones formatted")

	-- (3.0.0) A fight's start puts it away too, and it comes again (UI.GameClosed's promise): until 2.9 it stayed up through the fight
	W.Fire("MAYOPEN_CLOSED", "combat")
	w:advance(0.25)
	ok(not pop:IsShown(), "a fight hides pop card")
	w:advance(1.2)
	ok(pop:IsShown(), "pop card re-shown after it")

	-- Cinematic hides pop and re-queues it to show after 1s
	W.Fire("MAYOPEN_CLOSED", "cinematic")
	ok(not pop:IsShown(), "cinematic hides pop card")
	w:advance(1.2)
	ok(pop:IsShown(), "pop card re-shown after cinematic")

	W.MilestoneInfo = origInfo
	T.clean(w)
end)
