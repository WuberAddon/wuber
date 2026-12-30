-- Proof test for gifted summons (#792 / PR #842): an arrived gifted rider owes 0 and never trades, so their state
-- stays "arrived" while in the party. UnfinishedCount, CheckLastRide, FinishedInGroup, FreeSeats and Plan must treat
-- a summoned arrived gifted rider as finished, while an unpaid non-gifted arrived rider stays unfinished.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"
local DAN = "Dan Rider"
local EVE = "Eve Waiter"

test("carbon270 gifted: arrived gifted rider closes Last ride, frees a full-party seat, and uninvites to make room", function()
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10 })
	w:addBot(DAN, { spot = "Thunder Bluff", acceptsInvites = true })
	w:addBot(EVE, { spot = "Undercity", acceptsInvites = true })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().kickAfter = true
	ok(DR.SetOpen(true), "driver open")
	w:advance(2)

	-- 1. Non-gifted arrived rider is unfinished: Last ride stays open and FinishedInGroup is empty
	w:botWhisper(DAN, a, "summon pls")
	w:advance(3)
	local dan = DR.Find(DAN)
	ok(dan and dan.state == "joined", "Dan joined")
	dan.tries = 1
	w:move(DAN, "Orgrimmar")
	w:advance(3)
	eq(dan.state, "arrived", "Dan arrived")
	eq(DR.UnfinishedCount(), 1, "unpaid non-gifted rider is unfinished")
	eq(#DR.FinishedInGroup(), 0, "unpaid non-gifted rider is not finished in group")
	DR.SetLastRide(true)
	eq(DR.CheckLastRide(), false, "Last ride does not close while unpaid non-gifted rider owes fare")
	eq(DR.Selling(), true, "driver still open")
	DR.SetLastRide(false)

	-- 2. Giving Dan the ride makes him finished in group: full 5/5 party frees 1 seat and Plan uninvites Dan for Eve
	if DR.trade then a.env.CloseTrade() w:advance(0.5) end -- (Wuber opened it a second after the landing; with a trade open a gift stands at once)
	ok(DR.GiftRide(dan, true), "Dan's ride is given")
	eq(#DR.FinishedInGroup(), 0, "not taken out of the group while Undo is there")
	DR.GiftSettle(dan) -- (its seconds are over)
	eq(dan.gifted, true, "gifted flag set")
	eq(DR.UnfinishedCount(), 0, "arrived gifted rider counts as finished")
	eq(#DR.FinishedInGroup(), 1, "arrived gifted rider is in FinishedInGroup")

	-- Simulate 3 crew members in the 5-person party alongside Ana + Dan (5/5 full)
	DR.char().crew = {
		{ name = "Crew One", role = "helper" },
		{ name = "Crew Two", role = "helper" },
		{ name = "Crew Three", role = "helper" },
	}
	for i, m in ipairs(DR.char().crew) do
		local k = a.W.Key(m.name)
		DR.units[k] = "party" .. (i + 1)
	end
	DR.opts().maxGroup = 5
	local origGroupSize = DR.GroupSize
	DR.GroupSize = function() return 5 end
	eq(DR.FreeSeats(), 1, "arrived gifted rider counts as 1 freeable seat in a 5/5 party")

	-- Queue Eve while party is 5/5: big button macro uninvites Dan to make room
	DR.Request(EVE, "whisper", "summon pls")
	local eve = DR.Find(EVE)
	ok(eve and eve.state == "queued", "Eve queued waiting for room")
	local plan = DR.Plan()
	ok((plan.macrotext or ""):find("/uninvite " .. DAN, 1, true) ~= nil,
		"full party with waiting rider uninvites finished gifted rider: " .. tostring(plan.macrotext))

	-- Also under kickNow = true ("remove right after thank you"), finished gifted rider is removed
	DR.Remove(eve, "drop")
	DR.opts().kickNow = true
	local planNow = DR.Plan()
	ok((planNow.macrotext or ""):find("/uninvite " .. DAN, 1, true) ~= nil,
		"kickNow removes finished gifted rider: " .. tostring(planNow.macrotext))
	DR.opts().kickNow = false
	DR.GroupSize = origGroupSize

	-- 3. Last ride closes the shift once the only remaining rider in group is an arrived gifted rider
	DR.SetLastRide(true)
	w:advance(2)
	eq(DR.Selling(), false, "Last ride closes shift when arrived rider is gifted")
	T.clean(w)
end)
