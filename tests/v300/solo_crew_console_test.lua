-- 3.0.0: a Warlock who is in somebody's crew and stands alone, closed, in no group: Open would be refused (solo_crew_warlock_test), so
-- their small console shows what a captain's shows there, the button that brings the crew. Wherever Open opens it says Open. And whoever
-- is open when their group ends, captain or crew's Warlock, stays open and goes live again by themselves when the crew is back.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local A, B, C = P.DRIVER, P.THIRD, "Cee Lock"
local LINE = "Open needs 2 others in your group to click the portal: invite them from Crew."

-- the window of me, in A's crew (or A's own); the others are in the game without a window here
local function window(me, extra)
	local w = T.newWorld({ seed = 3 })
	for _, n in ipairs({ A, B, C }) do if n ~= me then w:addBot(n, { spot = P.SPOT, class = "WARLOCK" }) end end
	local b = w:addClient(me, { spot = P.SPOT, class = "WARLOCK", shards = 20, saved = P.crewSaved(me, { A, B, C }, {}, extra) })
	b.crewRule = true
	P.idle(w, 20)
	local DR = b.W.Drive
	eq(DR.IsCaptain(), me == A, "control: whose crew it is")
	DR.Button.Floating = function() return true end
	DR.Button.KeepClosed(true)
	w:advance(1)
	return w, b, DR
end
local function pill(b)
	local m = b.W.UI.drive.mini
	if m then m.dirty = true end
	b.W.Driver.UpdateMini()
	m = b.W.UI.drive.mini
	ok(m and m:IsShown(), "control: the small console shows")
	return m.close
end
-- the pill says Open, and Open opens
local function opens(b, DR, what)
	eq(pill(b).label:GetText(), "Open", what .. ": the console says Open")
	eq(DR.SetOpen(true), true, what .. ": and it opens")
end

test("a crew's Warlock alone and closed has the button that brings the crew on the small console, not Open", function()
	local w, b, DR = window(B)
	local p = pill(b)
	eq(p.label:GetText(), "Invite my crew", "in place of Open")
	eq(p.wuberTip.text(), LINE, "its tip says why")
	for _, n in ipairs({ A, C }) do w:player(n).acceptsInvites = false end
	b:clickOn(p) w:advance(0.5)
	eq(#w.invites, 2, "a click invites the crew")
	ok(w.invites[1].to == A and w.invites[2].to == C, "the captain and the other Warlock")
	eq(DR.IsOpen(), false, "and nothing opens")
	-- somebody of the crew comes: Open would open now
	w:group({ B, C }) P.idle(w, 3)
	eq(DR.CrewStops(), true, "control: one clicker is missing")
	opens(b, DR, "in a group")
	T.clean(w)
end)

test("with a rider on the list a crew's Warlock alone keeps Open on the small console", function()
	local w, b, DR = window(B)
	DR.Create("Dan Rider", "invited", "whisper")
	opens(b, DR, "a rider under way")
	T.clean(w)
end)

test("with the crew on call a crew's Warlock alone keeps Open on the small console", function()
	local w, b, DR = window(B, { crewOnCallFrom = { [P.key(A)] = true } })
	eq(DR.CrewShort(), true, "control: nobody is here")
	opens(b, DR, "crew on call")
	T.clean(w)
end)

test("in raid mode a crew's Warlock alone is never asked for the crew on the small console", function()
	local w, b, DR = window(B)
	DR.crewMode = "raid"
	eq(pill(b).label:GetText(), "Start", "the raid's own word")
	T.clean(w)
end)

for _, me in ipairs({ A, B }) do
	test((me == A and "a captain" or "a crew's Warlock") .. " who is open when the group ends goes live again when the crew is back", function()
		local w, _, DR = window(me)
		local others = me == A and { B, C } or { A, C }
		w:group({ me, others[1], others[2] }) P.idle(w, 3)
		eq(DR.SetOpen(true), true, "opens by their own click")
		P.idle(w, 10)
		ok(DR.NetBeacon(), "control: riders see them")
		for _, n in ipairs(others) do w:leave(n) end
		P.idle(w, 250)
		eq(DR.InGroup(), false, "control: the group is over")
		eq(DR.IsOpen(), true, "still open")
		eq(DR.AutoPauseReason(), "crew", "paused for the crew")
		eq(DR.NetBeacon(), nil, "riders do not see them")
		w:group({ me, others[1], others[2] }) P.idle(w, 10)
		eq(DR.AutoPauseReason(), nil, "the crew is back: not paused")
		ok(DR.NetBeacon(), "and riders see them, without a click")
		T.clean(w)
	end)
end
