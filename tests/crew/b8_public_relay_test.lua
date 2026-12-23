-- Tests for #208: public-chat summon asks heard by a crew helper window reach the leader.
local T = ...
local H = T.H
local test, eq, ok = T.test, T.eq, T.ok

local ANA = "Ana Lock"
local BEA = "Bea Lock"
local DAN = "Dan Rider"

local function key(name) return name:lower() end

local function saved(me, captain, crew)
	return { Wuber = { chars = { [key(me)] = { crew = crew, captain = captain, wizard = true } } } }
end

local function invitesTo(w, who)
	local n, k = 0, key(who)
	for _, inv in ipairs(w.invites or {}) do
		if key(inv.to or "") == k then n = n + 1 end
	end
	return n
end

local function countCustomer(DR, who)
	local n, k = 0, key(who)
	for _, c in ipairs(DR.Sorted()) do
		if c.key == k then n = n + 1 end
	end
	return n
end

local function setupCrew(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10,
		saved = saved(ANA, "", { { name = BEA, role = opts.helperRole or "lock", app = true } }) })
	local b = w:addClient(BEA, { spot = "Orgrimmar", class = opts.helperClass or "WARLOCK", shards = opts.helperShards or 10,
		saved = saved(BEA, ANA, { { name = ANA, role = "lock", app = true } }) })
	w:group({ ANA, BEA })
	w:advance(15)
	local DA, DB = a.W.Drive, b.W.Drive
	ok(DA.SetOpen(true), "leader open")
	w:advance(3)
	DA.opts().watchPublic = true
	DA.opts().autoPublic = opts.leaderAutoPublic ~= false
	DA.opts().autoInvite = opts.leaderAutoInvite ~= false
	DB.opts().watchPublic = true
	DB.opts().autoPublic = false
	DA.SetBookOwn(key(BEA), true) -- (2.9.6: the helper is the player's own window, marked on the Crew page)
	w:addBot(DAN, { spot = "Durotar", acceptsInvites = false })
	return w, a, b, DA, DB
end

test("crew relay: helper with autoPublic OFF relays public summon ask to leader (autoPublic ON), leader invites", function()
	local w, a, b, DA, DB = setupCrew({ leaderAutoPublic = true })
	eq(DA.IsLeader(), true, "Ana is leader")
	eq(DB.IsLeader(), false, "Bea is not leader")
	eq(DA.CanInvite(), true, "leader can invite")
	eq(DB.CanInvite(), true, "crew can invite through leader")

	DB.PublicLine("WTB summon to Org", DAN, true)
	w:advance(3)

	local atLeader = DA.customers[key(DAN)]
	ok(atLeader, "Dan reached leader via ASK relay")
	ok(atLeader.state == "invited" or atLeader.state == "queued", "leader listed Dan as a rider: " .. tostring(atLeader and atLeader.state))
	eq(invitesTo(w, DAN), 1, "leader invited Dan at once")
	ok(DB.customers[key(DAN)] and (DB.customers[key(DAN)].state == "invited" or DB.customers[key(DAN)].state == "queued"),
		"helper window shows Dan as a rider")
	T.clean(w)
end)

test("crew relay: helper relays even with autoPublic OFF, but leader with autoPublic OFF does not auto-invite", function()
	local w, a, b, DA, DB = setupCrew({ leaderAutoPublic = false })

	DB.PublicLine("WTB summon to Org", DAN, true)
	w:advance(3)

	eq(invitesTo(w, DAN), 0, "leader with autoPublic OFF does not auto-invite")
	local atLeader = DA.customers[key(DAN)]
	ok(atLeader and atLeader.state == "lead", "leader keeps Dan as a lead when leader autoPublic is OFF")
	T.clean(w)
end)

test("crew relay: existing lead on leader is not duplicated or asked twice", function()
	local w, a, b, DA, DB = setupCrew({ leaderAutoPublic = true })
	DA.Lead(DAN, "maybe summon", "public")
	eq(countCustomer(DA, DAN), 1, "one lead before relay")

	DB.PublicLine("WTB summon to Org", DAN, true)
	w:advance(3)

	eq(countCustomer(DA, DAN), 1, "still only one entry on leader")
	eq(DA.customers[key(DAN)].state, "invited", "existing lead promoted and invited")
	eq(invitesTo(w, DAN), 1, "invited once")

	-- Second public ask heard by helper does not re-invite
	DB.PublicLine("WTB summon to Org", DAN, true)
	w:advance(3)
	eq(invitesTo(w, DAN), 1, "not invited twice")
	T.clean(w)
end)

test("crew relay: non-Warlock crew helper relays public summon ask to leader", function()
	local w, a, b, DA, DB = setupCrew({
		helperRole = "helper",
		helperClass = "MAGE",
		helperShards = 0,
		leaderAutoPublic = true,
	})
	eq(DB.Role(), "helper", "Bea is a non-Warlock helper")

	DB.PublicLine("WTB summon to Org", DAN, true)
	w:advance(3)

	ok(DA.customers[key(DAN)], "Dan reached leader from non-Warlock helper")
	eq(invitesTo(w, DAN), 1, "leader invited Dan")
	T.clean(w)
end)
