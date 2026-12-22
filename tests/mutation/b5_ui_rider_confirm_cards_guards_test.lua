-- Mutation run guards for Wuber/UI/Rider/Confirm.lua and Wuber/UI/Rider/Cards.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

local function setupRiderAndDriver(opts)
	opts = opts or {}
	local w = T.newWorld({ clubs = true })
	local d = T.driver(w, T.ANITA, {
		spot = opts.spot or "Orgrimmar",
		price = opts.price or 50000,
		seats = opts.seats,
		busy = opts.busy,
	})
	local r = T.rider(w, T.DAN, { spot = "Durotar", money = 200000, screenW = opts.screenW, screenH = opts.screenH })
	w:advance(15)
	if not r.W.drivers[d.W.myKey] then
		r.W.drivers[d.W.myKey] = {
			name = d.W.myName,
			key = d.W.myKey,
			dest = opts.spot or "Orgrimmar",
			price = opts.price or 50000,
			state = opts.busy and "busy" or "open",
			seats = opts.seats ~= nil and opts.seats or 4,
			team = 1,
			service = opts.service or "Anita's Rides",
			creator = opts.creator,
			rank = opts.rank,
			heard = r.env.GetTime(),
		}
	end
	r.W.UI.Toggle(true)
	w:advance(2.5)
	r.W.UI.Refresh(true)
	return w, d, r
end

local function openConfirm(w, r, driverKey)
	local UI = r.W.UI
	UI.Show("confirm", driverKey)
	w:advance(0.5)
end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Confirm.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Confirm.lua:78 (if cond negated: leaveGroup skips W.LeaveGroup when it is a function)
-- guards Wuber/UI/Rider/Confirm.lua:81 (local value -> nil: leaveGroup skips C_PartyInfo.LeaveParty fallback)
-- guards Wuber/UI/Rider/Confirm.lua:82 (cmp ~=->==: leaveGroup skips LeaveParty global fallback)
test("mutation b5 ui rider confirm: Leave group button uses W.LeaveGroup, then C_PartyInfo.LeaveParty, then LeaveParty", function()
	local w, d, r = setupRiderAndDriver()
	local origInGroup = r.W.InGroup
	r.W.InGroup = function() return true end
	openConfirm(w, r, d.W.myKey)
	-- 1) W.LeaveGroup path
	local origWLeave = r.W.LeaveGroup
	local called = 0
	r.W.LeaveGroup = function()
		called = called + 1
		return true
	end
	r:clickOn(P.button(r, "Leave group"))
	eq(called, 1, "W.LeaveGroup called when present")

	-- 2) C_PartyInfo.LeaveParty fallback
	w:advance(1)
	r.W.LeaveGroup = nil
	local origCPI = r.env.C_PartyInfo
	local cpiCalled = 0
	r.env.C_PartyInfo = {
		LeaveParty = function()
			cpiCalled = cpiCalled + 1
		end,
	}
	r:clickOn(P.button(r, "Leave group"))
	eq(cpiCalled, 1, "C_PartyInfo.LeaveParty called when W.LeaveGroup is absent")

	-- 3) Global LeaveParty fallback
	w:advance(1)
	r.env.C_PartyInfo = {}
	local origGlobalLeave = r.env.LeaveParty
	local globalCalled = 0
	r.env.LeaveParty = function()
		globalCalled = globalCalled + 1
	end
	r:clickOn(P.button(r, "Leave group"))
	eq(globalCalled, 1, "global LeaveParty called when C_PartyInfo.LeaveParty is absent")

	r.env.LeaveParty = origGlobalLeave
	r.env.C_PartyInfo = origCPI
	r.W.LeaveGroup = origWLeave
	r.W.InGroup = origInGroup
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Confirm.lua:368 (local value -> nil: Request OnClick ignores requestBlock reason)
-- guards Wuber/UI/Rider/Confirm.lua:382 (drop statement: Request OnClick skips warning toast when blocked)
-- guards Wuber/UI/Rider/Confirm.lua:386 (drop statement: Request OnClick skips UI.SyncSecure when not blocked)
test("mutation b5 ui rider confirm: Request button fallback toasts block reason and syncs secure when unblocked", function()
	local w, d, r = setupRiderAndDriver()
	openConfirm(w, r, d.W.myKey)
	-- Hide secure overlay so the click lands on the drawn button itself
	if r.env.WuberRequestButton then r.env.WuberRequestButton:Hide() end
	local toasts = {}
	local origToast = r.W.UI.Toast
	r.W.UI.Toast = function(msg, kind)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		return origToast(msg, kind)
	end

	-- Blocked case: rider becomes in_group after button was rendered active
	local origInGroup = r.W.InGroup
	r.W.InGroup = function() return true end
	r:clickOn(P.request(r))
	ok(#toasts >= 1 and toasts[#toasts].kind == "warn", "warning toast shown when blocked")
	ok(toasts[#toasts].msg:find("group", 1, true) ~= nil, "in_group toast message shown: " .. tostring(toasts[#toasts].msg))
	r.W.InGroup = origInGroup

	-- Unblocked fallback case: click the drawn button when SyncSecure hasn't placed overlay
	local syncCalls = 0
	local origSync = r.W.UI.SyncSecure
	r.W.UI.SyncSecure = function()
		syncCalls = syncCalls + 1
		return origSync()
	end
	toasts = {}
	r:clickOn(P.request(r))
	eq(syncCalls, 1, "UI.SyncSecure called when unblocked fallback is clicked")
	ok(#toasts >= 1 and toasts[#toasts].msg == "One moment - click Request again", "re-click toast shown")

	r.W.UI.SyncSecure = origSync
	r.W.UI.Toast = origToast
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Confirm.lua:377 (swap or->and: in-combat Request failure loses BLOCK_TEXT[no] message)
test("mutation b5 ui rider confirm: in-combat Request failure shows specific BLOCK_TEXT[no] toast", function()
	local w, d, r = setupRiderAndDriver()
	openConfirm(w, r, d.W.myKey)
	if r.env.WuberRequestButton then r.env.WuberRequestButton:Hide() end
	local toasts = {}
	local origToast = r.W.UI.Toast
	r.W.UI.Toast = function(msg, kind)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		return origToast(msg, kind)
	end
	local origCombat = r.env.InCombatLockdown
	local origReq = r.W.RequestRide
	r.env.InCombatLockdown = function() return true end
	r.W.RequestRide = function() return nil, "paused" end
	r:clickOn(P.request(r))
	r.env.InCombatLockdown = origCombat
	r.W.RequestRide = origReq
	r.W.UI.Toast = origToast

	ok(#toasts >= 1, "toast emitted on in-combat RequestRide failure")
	ok(toasts[#toasts].msg ~= "Couldn't send the request", "specific BLOCK_TEXT['paused'] used instead of generic fallback")
	ok(toasts[#toasts].msg:find("paused", 1, true) ~= nil, "paused reason text shown: " .. tostring(toasts[#toasts].msg))
	T.clean(w)
end)
