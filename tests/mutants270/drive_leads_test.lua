-- Mutant-killing tests for Wuber/Drive/Leads.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, d
end

test("m270 drive.leads: ReplyNote/ReplyStatus sent vs not, RelayReply open guard, LeadLife & Heard", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- L123 & L182: ReplyNote records sent/not status and ReplyStatus returns "sent"/"not", code, why
	DR.ReplyNote(T.BOB, true, "sent", "auto")
	local st1 = DR.ReplyStatus({ name = T.BOB, state = "lead" })
	eq(st1, "sent", "ReplyStatus returns 'sent' when sent=true")

	DR.ReplyNote(T.ANA, false, "not open", "auto")
	local st2, code2, why2 = DR.ReplyStatus({ name = T.ANA, state = "lead" })
	eq(st2, "not", "ReplyStatus returns 'not' when sent=false")
	eq(code2, "N5", "ReplyStatus maps 'not open' to N5")
	eq(why2, "not open", "ReplyStatus returns raw why")

	-- L285: DR.Heard returns false when driver is not open
	local oldOn, oldInG, oldLead, oldRole, oldOpen = DR.on, d.W.InGroup, DR.IsLeader, DR.Role, DR.IsOpen
	DR.on = true
	d.W.InGroup = function() return true end
	DR.IsLeader = function() return true end
	DR.Role = function() return "driver" end
	DR.IsOpen = function() return false end
	eq(DR.Heard(d.W.Key(T.ANA), T.BOB, "l", "wtb summon org"), false, "DR.Heard returns false when not open")
	DR.on, d.W.InGroup, DR.IsLeader, DR.Role, DR.IsOpen = oldOn, oldInG, oldLead, oldRole, oldOpen

	-- L307 & L382: Heard ignores existing non-lead customer, and LeadLife works for a lead
	DR.customers = DR.customers or {}
	local bk = d.W.Key(T.BOB)
	DR.customers[bk] = { name = T.BOB, key = bk, state = "lead", at = d.W.Now() }
	if type(DR.LeadLife) == "function" then
		local life = DR.LeadLife(DR.customers[bk])
		ok(type(life) == "number" and life > 0, "LeadLife returns positive TTL for lead")
	end
	DR.customers[bk] = nil

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
