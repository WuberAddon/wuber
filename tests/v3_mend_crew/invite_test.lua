-- 3.0.0: one click on "Invite my crew" invites them, when no more are missing than the portal still needs. With more of them, and where
-- Wuber may not invite, the chat box shows the driver whom it is for.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BOB, CAM, DEE = "Ana Smith", "Bob Helper", "Cam Helper", "Dee Helper"

local function setup(names, group)
	local crew = {}
	for i, n in ipairs(names) do crew[i] = { name = n, role = "helper", app = false } end
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 20,
		saved = { Wuber = { chars = { ["ana smith"] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	for _, n in ipairs({ BOB, CAM, DEE }) do w:addBot(n, { spot = "Orgrimmar", class = "MAGE" }) end
	T.settle(w)
	if group then w:group(group) w:advance(2) end
	return w, a, a.W.Drive
end
local function invited(w)
	local out = {}
	for _, i in ipairs(w.invites) do out[#out + 1] = i.to end
	return table.concat(out, ", ")
end

test("mend crew: alone with two of the crew missing, one click invites both, and the crew is complete", function()
	local w, a, DR = setup({ BOB, CAM })
	for _, n in ipairs({ BOB, CAM }) do w:player(n).acceptsInvites = true end
	a.W.UI.Show("drive")
	w:advance(1)
	a:clickText("Invite my crew")
	eq(invited(w), BOB .. ", " .. CAM, "both, inside the click")
	w:advance(3)
	eq(a.chatBox, nil, "nothing to type")
	eq(DR.CrewHere(), 3, "they are here")
	eq(#w.violations, 0, "the game refused nothing")
	T.clean(w)
end)

test("mend crew: with more missing than the portal needs nobody is invited unseen: one name a click in the chat box", function()
	local w, a, DR = setup({ BOB, CAM, DEE })
	for _, n in ipairs({ BOB, CAM, DEE }) do w:player(n).acceptsInvites = true end
	for _, n in ipairs({ BOB, CAM, DEE, BOB }) do
		eq(DR.InviteMissingCrew(), true)
		w:advance(0.1)
		eq(a.chatBox, "/invite " .. n)
	end
	eq(invited(w), "", "the driver has not said whom")
	T.clean(w)
	-- one is here already: one more is needed, and two could be it
	w, a, DR = setup({ BOB, CAM, DEE }, { ANA, CAM })
	DR.InviteMissingCrew()
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. BOB)
	eq(invited(w), "")
	T.clean(w)
end)

test("mend crew: clickers of an earlier evening are not pulled into the group, though they once said Yes", function()
	local S = dofile(T.dir .. "/v3_mend_crew/scene.lua")(T)
	local w, a, d, e = S.crew()
	w:leave(S.DAN) w:leave(S.EVE)
	local crew = a.W.Drive.char().crew
	crew[#crew + 1] = { name = "Bob Helper", role = "helper", app = false }
	w:addBot("Bob Helper", { spot = "Orgrimmar", class = "MAGE" })
	w:advance(5)
	a.W.Drive.InviteMissingCrew()
	w:advance(6)
	eq(invited(w), "")
	ok(not d.player.group and not e.player.group, "both are where they were")
	ok(a.chatBox and a.chatBox:find("^/invite "), "the driver reads the name first")
	T.clean(w)
end)

test("mend crew: a second click while they have not answered invites the same two, after a moment", function()
	local w, a, DR = setup({ BOB, CAM })
	for _, n in ipairs({ BOB, CAM }) do w:player(n).acceptsInvites = false end
	DR.InviteMissingCrew()
	eq(DR.InviteMissingCrew(), true, "the second press of a double click")
	eq(invited(w), BOB .. ", " .. CAM)
	w:advance(3)
	DR.InviteMissingCrew()
	eq(invited(w), table.concat({ BOB, CAM, BOB, CAM }, ", "))
	T.clean(w)
	w, a, DR = setup({ BOB, CAM }, { ANA, CAM })
	DR.InviteMissingCrew()
	eq(invited(w), BOB, "one is here already: the other one")
	T.clean(w)
end)

test("mend crew: who is known to be offline is named only when nobody else is missing", function()
	local w, a, DR = setup({ BOB, CAM, DEE })
	DR.KnownOffline = function(name) return name == BOB end
	for _, n in ipairs({ CAM, DEE, CAM }) do
		DR.InviteMissingCrew()
		w:advance(0.1)
		eq(a.chatBox, "/invite " .. n)
	end
	eq(invited(w), "")
	T.clean(w)
end)

test("mend crew: a waiting rider's own invite keeps its distance from the crew's", function()
	local w, a, DR = setup({ BOB, CAM })
	DR.InviteMissingCrew()
	eq(DR.lastInviteAt, a.env.GetTime(), "Drive.Queue counts 1.5 s from here")
	T.clean(w)
end)

test("mend crew: where Wuber may not invite, the chat box has the /invite, one name a click", function()
	-- somebody else leads the group
	local w, a, DR = setup({ BOB, CAM }, { DEE, ANA })
	eq(DR.InviteMissingCrew(), true)
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. BOB)
	DR.InviteMissingCrew()
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. CAM, "the next click, the next name")
	eq(invited(w), "", "nobody was invited by Wuber")
	T.clean(w)
	-- the game refused addon invites on this build
	w, a, DR = setup({ BOB, CAM })
	a.W.db.blockedBuild[a.W.Build()] = { invite = true }
	eq(DR.InviteMissingCrew(), true)
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. BOB)
	eq(invited(w), "")
	T.clean(w)
	-- in a fight a refused call would switch the riders' invites off as well: not tried
	w, a, DR = setup({ BOB, CAM })
	w:enterCombat(a)
	DR.InviteMissingCrew()
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. BOB)
	eq(a.W.IsBlocked("invite"), false)
	eq(invited(w), "")
	w:leaveCombat(a)
	T.clean(w)
	-- nor inside an instance
	w, a, DR = setup({ BOB, CAM })
	a.env.IsInInstance = function() return true, "party" end
	DR.InviteMissingCrew()
	w:advance(0.1)
	eq(a.chatBox, "/invite " .. BOB)
	eq(invited(w), "")
	T.clean(w)
end)
