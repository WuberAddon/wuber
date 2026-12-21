local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- 20261220-024113-H-Wuber-Drive-Queue-lua.lua
test("v292 pi Drive.Queue: finished rider asking again becomes a lead instead of staying done", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	local o = DR.opts()
	o.autoInvite, o.watchPublic, o.autoPublic = true, true, false
	DR.char().price = 10000
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)

	-- 1. Rider finishes a ride, then asks in public chat while autoPublic is off -> should become a fresh lead
	local c = DR.Create("Testchar", "queued", "whisper")
	c.paid = 10000
	DR.SetState(c, "done")
	eq(c.state, "done", "rider is done")

	DR.PublicLine("wtb summon to orgrimmar", "Testchar", true)
	eq(c.state, "lead", "public ask after done moves rider to lead")
	eq(c.paid, 0, "previous ride payment is cleared on new lead")

	-- 2. Finished rider asks for a place we don't serve -> DR.Request should list them as a lead with askedFor
	c.paid = 10000
	DR.SetState(c, "done")
	DR.Request("Testchar", "whisper", "wtb summon to Undercity")
	eq(c.state, "lead", "elsewhere request after done moves rider to lead")
	eq(c.paid, 0, "previous ride payment is cleared on elsewhere lead")
	eq(c.askedFor, "Undercity", "askedFor is recorded on the new lead")

	-- 3. Regression guard: DR.Lead still does not downgrade an active queued rider
	DR.SetState(c, "queued")
	DR.Lead("Testchar", "still here", "whisper")
	eq(c.state, "queued", "active queued rider stays queued")

	T.clean(w)
end)
