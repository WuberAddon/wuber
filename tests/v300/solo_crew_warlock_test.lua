-- 3.0.0: a Warlock who is in somebody's crew and clicks Open while alone, in no group, is refused like every driver whose crew is not
-- complete: the same card, with the button that brings the crew. They stay closed. Who can summon opens as before. The fake game
-- leaves the crew rule out unless a test asks for it, so every window here asks for it (crewRule).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local A, B, C = P.DRIVER, P.THIRD, "Cee Lock"
local LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."

-- B's window; the captain A and the other Warlock C are in the game without a window here
local function alone(extra)
	local w = T.newWorld({ seed = 3 })
	for _, n in ipairs({ A, C }) do w:addBot(n, { spot = P.SPOT, class = "WARLOCK" }) end
	local b = w:addClient(B, { spot = P.SPOT, class = "WARLOCK", shards = 20, saved = P.crewSaved(B, { A, B, C }, {}, extra) })
	b.crewRule = true
	P.idle(w, 20)
	eq(b.W.Drive.IsCaptain(), false, "control: in A's crew")
	return w, b, b.W.Drive
end
local function card(b)
	for _, f in ipairs(b.W.UI.ToastFrames()) do
		if T.H.visible(f) and f.message == LINE then return f end
	end
end

test("a crew's Warlock who clicks Open alone gets the card that brings the crew, and stays closed", function()
	local w, b, DR = alone()
	b.W.UI.Show("drive") P.idle(w, 3)
	local before = #w.whispers
	b:clickText("Open") w:advance(1)
	eq(DR.IsOpen(), false, "closed")
	eq(DR.char().drive == true, false, "and nothing is saved as open")
	ok(card(b), "the card says why")
	for _, n in ipairs({ A, C }) do w:player(n).acceptsInvites = false end
	b:clickText("Invite my crew") w:advance(0.5)
	eq(#w.invites, 2, "its button brings the crew")
	ok(w.invites[1].to == A and w.invites[2].to == C, "the captain and the other Warlock")
	P.idle(w, 250)
	eq(DR.IsOpen(), false, "still closed")
	for i = before + 1, #w.whispers do ok(w.whispers[i].from ~= B, "the crew is not asked again and again") end
	-- the crew comes: the same click opens
	w:group({ A, B, C }) P.idle(w, 3)
	eq(DR.SetOpen(true), true, "with the crew in the group")
	eq(DR.AutoPauseReason(), nil, "and not paused")
	T.clean(w)
end)

test("in a group a crew's Warlock opens as before, whoever is in it", function()
	local w, _, DR = alone()
	w:group({ B, C }) P.idle(w, 3)
	eq(DR.CrewStops(), true, "control: one clicker is missing")
	eq(DR.SetOpen(true), true, "opens")
	T.clean(w)
end)

test("a crew's Warlock whose crew is on call opens alone as before", function()
	local w, _, DR = alone({ crewOnCallFrom = { [P.key(A)] = true } })
	eq(DR.CrewShort(), true, "control: nobody is here")
	eq(DR.SetOpen(true), true, "opens")
	P.idle(w, 20)
	ok(DR.NetBeacon() ~= nil, "and riders see them")
	T.clean(w)
end)

test("a crew's Warlock who closed with a rider under way opens again alone as before", function()
	local w, _, DR = alone()
	DR.Create("Dan Rider", "invited", "whisper")
	eq(DR.SetOpen(true), true, "opens")
	ok(DR.customers[P.key("Dan Rider")], "and the ride goes on")
	T.clean(w)
end)

test("raid summons never ask a crew's Warlock for the crew", function()
	local w, _, DR = alone()
	DR.crewMode = "raid"
	local _, why = DR.SetOpen(true)
	ok(why ~= "crew", "another reason or none: " .. tostring(why))
	T.clean(w)
end)
