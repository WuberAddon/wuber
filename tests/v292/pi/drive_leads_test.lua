local T = ...
local test, eq = T.test, T.eq

test("pi292 Drive.Leads: DR.Heard ignores unrelated non-lead customer", function()
	local w = T.newWorld()
	local d = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = d.W.Drive
	local fromKey = d.W.Key("Clickone")
	local name = "Testchar"
	local k = d.W.Key(name)

	local old = {
		on = DR.on,
		inGroup = d.W.InGroup,
		isLeader = DR.IsLeader,
		role = DR.Role,
		isOpen = DR.IsOpen,
		autoPause = DR.AutoPauseReason,
		trust = DR.TrustKey,
		shareOn = DR.BookShareOn,
		own = DR.BookOwn,
		changed = DR.Changed,
		replyAsked = DR.ReplyAsked,
		customers = DR.customers,
	}

	local changedCalls = 0
	local askedCalls = 0
	DR.on = true
	d.W.InGroup = function() return true end
	DR.IsLeader = function() return true end
	DR.Role = function() return "driver" end
	DR.IsOpen = function() return true end
	DR.AutoPauseReason = function() return nil end
	DR.TrustKey = function() return true end
	DR.BookShareOn = function() return true end
	DR.BookOwn = function() return true end
	DR.Changed = function() changedCalls = changedCalls + 1 end
	DR.ReplyAsked = function() askedCalls = askedCalls + 1 end
	DR.customers = DR.customers or {}

	local rec = { name = name, key = k, state = "done", at = d.W.Now() }
	DR.customers[k] = rec

	local got = DR.Heard(fromKey, name, "l", "wtb summon org")

	DR.customers[k] = nil
	DR.on = old.on
	d.W.InGroup = old.inGroup
	DR.IsLeader = old.isLeader
	DR.Role = old.role
	DR.IsOpen = old.isOpen
	DR.AutoPauseReason = old.autoPause
	DR.TrustKey = old.trust
	DR.BookShareOn = old.shareOn
	DR.BookOwn = old.own
	DR.Changed = old.changed
	DR.ReplyAsked = old.replyAsked
	DR.customers = old.customers

	eq(got, false, "DR.Heard returns false for non-lead customer")
	eq(rec.heardVia, nil, "heardVia unchanged on non-lead customer")
	eq(rec.heardKind, nil, "heardKind unchanged on non-lead customer")
	eq(changedCalls, 0, "DR.Changed not called")
	eq(askedCalls, 0, "DR.ReplyAsked not called")
	T.clean(w)
end)
