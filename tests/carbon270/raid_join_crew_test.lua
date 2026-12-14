-- Proof test for raid join chime (#794 / PR #844): crew members and the driver's alert character (DR.NeverRider)
-- joining an active selling raid must not play the customer join sound or spend the 1.5 s join-sound cooldown.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

test("carbon270 raid join sound: crew and alert characters do not trigger customer chime or spend cooldown", function()
	local w = H.NewWorld({})
	local a = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK", shards = 10 })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.db.sound = true
	W.db.driverSounds = "all"
	DR.char().crew = { { name = "Crew Clicker", role = "helper" } }
	DR.db.bell.name = "Bell Watcher"
	ok(DR.NeverRider("crew clicker"), "crew member is NeverRider")
	ok(DR.NeverRider("bell watcher"), "bell character is NeverRider")

	local played = 0
	local origPlay = a.env.PlaySound
	a.env.PlaySound = function(id)
		if id == W.SOUND.invite or id == "invite" then played = played + 1 end
		return true, 1
	end
	W.InGroup = function() return true end
	DR.InRaid = function() return true end
	DR.IsLeader = function() return true end
	local roster = { { key = "existing raider", name = "Existing Raider", unit = "raid1" } }
	DR.GroupSize = function() return #roster + 1 end
	DR.Roster = function() return roster end

	ok(DR.SetOpen(true), "selling open")
	DR.SyncRoster()
	eq(played, 0, "initial roster sync plays no sound")

	-- Crew clicker and alert character join the raid: neither is a customer, so 0 chimes
	w:advance(2)
	roster[#roster + 1] = { key = "crew clicker", name = "Crew Clicker", unit = "raid2" }
	roster[#roster + 1] = { key = "bell watcher", name = "Bell Watcher", unit = "raid3" }
	DR.SyncRoster()
	eq(played, 0, "crew and alert character joins do not play customer join sound")

	-- A real customer joins 0.2 s later (within 1.5 s of the crew join): chime MUST play because cooldown was not spent
	w:advance(0.2)
	roster[#roster + 1] = { key = "real buyer", name = "Real Buyer", unit = "raid4" }
	DR.SyncRoster()
	eq(played, 1, "real customer joining right after crew plays join sound")

	a.env.PlaySound = origPlay
	T.clean(w)
end)
