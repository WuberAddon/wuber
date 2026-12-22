-- Mutation run guards for newest features since v2.4.3:
-- Wuber/UI/Minimap.lua (#215), Wuber/UI/Driver/Mini.lua (#227), Wuber/Drive/Queue.lua (#208).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- guards Wuber/Drive/Queue.lua:596 (swap and->or: helper check in publicLine)
-- guards Wuber/Drive/Queue.lua:597 (swap and->or: helper role allowed in publicLine)
-- guards Wuber/Drive/Queue.lua:472 (cmp ==->~=: helper tags public relay ASK with 'public')
test("mutation b10 relay: crew helper relays public summon ask to leader tagged public", function()
	local w = T.newWorld()
	local lead = T.driver(w, T.BOB, { spot = "Orgrimmar" })
	local helper = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(lead)

	-- Solo driver with autoPublic = false must not treat self as a crew helper
	lead.W.Drive.SetOpt("autoPublic", false)
	w:addBot("Solo Public", { spot = "Orgrimmar" })
	lead:chatEvent("CHAT_MSG_CHANNEL", "need summon to orgrimmar", "Solo Public", "", "1. Trade - City")
	w:advance(1)
	local soloC = lead.W.Drive.Find("Solo Public")
	eq(soloC and soloC.state, "lead", "solo driver with autoPublic off only records a lead, not queued/invited")

	lead.W.Drive.OfferCrew(T.ANITA)
	w:advance(2)
	helper.W.Drive.AnswerOffer(lead.W.myKey, true)
	w:group({ T.BOB, T.ANITA })
	w:advance(2)

	-- Spy on helper's DR.Send to verify ASK is sent with "public" tag
	local sentPublic = false
	local origSend = helper.W.Drive.Send
	helper.W.Drive.Send = function(kind, a, b, c3, d4, ...)
		if kind == "ASK" and b == "public" then
			sentPublic = true
		end
		return origSend(kind, a, b, c3, d4, ...)
	end

	w:addBot("Public Rider", { spot = "Orgrimmar" })
	helper:chatEvent("CHAT_MSG_CHANNEL", "need summon to orgrimmar", "Public Rider", "", "1. Trade - City")
	w:advance(1)
	ok(sentPublic, "helper relays public summon ask with 'public' tag")
	T.clean(w)
end)
