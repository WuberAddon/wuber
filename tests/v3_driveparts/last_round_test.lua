-- Version 3, the Drive tab: what is no longer offered or said where it cannot be true. Data only, unless a test says so. Loaded by
-- tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o and o.simple })
	w:advance(5)
	local W, DR = a.W, a.W.Drive
	DR.IsOpen = function() return true end -- stub: what opening takes is tests/drive's
	DR.IsPaused = function() return false end
	DR.AutoPauseReason = function() return nil end
	DR.CrewOnCall = function() return false end
	DR.CanInvite = function() return true end
	return w, a, W, DR, W.Driver
end
local function rider(o)
	local c = { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 953, price = 5000, paid = 0, order = 1 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

test("v3 drive last: the waiting room tells nobody to wait while no rider can come", function()
	local w, _, _, DR, D = driver()
	ok(D.StayLine(false), "open, nobody there: it stands")
	DR.AutoPauseReason = function() return "away" end
	eq(D.StayLine(false), nil, "paused by itself")
	DR.AutoPauseReason = function() return nil end
	DR.CanInvite = function() return false end
	eq(D.StayLine(false), nil, "somebody else leads the group")
	T.clean(w)
end)

test("v3 drive last: the line under the buttons has no clock, in Simple and in Advanced", function()
	local w, _, W = driver({ simple = true })
	local Mod = W.Mod("UI.Driver.State")
	local function clock() return (Mod.Data({ view = "row" }) or {}).clock end
	W.SetAdvanced(false)
	ok((Mod.Data({ view = "row" }) or {}).advert, "control: the row's other buttons are read")
	eq(clock(), nil, "Simple")
	W.Char().shiftMinutes = 30 -- (3.0.2: the shift timer is gone; an earlier version's choice brings it back in neither)
	eq(clock(), nil, "Simple, thirty minutes saved")
	W.SetAdvanced(true)
	eq(clock(), nil, "Advanced")
	T.clean(w)
end)

test("v3 drive last: a rider in my group who is offline: the row says so, as the big button passes them over", function()
	local w, _, W, DR = driver()
	local Rows = W.Mod("UI.Driver.Rows")
	local c = rider()
	DR.customers = { [c.key] = c }
	DR.units[c.key] = "party1"
	local on = true
	DR.Online = function(unit) if unit == "party1" then return on end return nil end
	DR.Dead = function() return false end
	local function words() return (Rows.Data({ view = "row", key = c.key, at = 1000 }).words:match("^[^\n]*")) end
	eq(words(), "ready to summon")
	on = false
	eq(words(), "offline")
	T.clean(w)
end)

test("v3 drive last: an advert offers no words about a rider, whoever writes it; every other message has them", function()
	local w, _, W = driver()
	local Mod = W.Mod("UI.Driver.Messages")
	for _, advanced in ipairs({ true, false }) do
		W.db.advanced = advanced
		for _, kind in ipairs({ "advert", "thanks" }) do
			Mod.Acts.open({ kind = kind })
			w:advance(1)
			local e, seen = Mod.Data({ view = "messages", page = Mod.page }).editor, {}
			for _, chip in ipairs(e.chips) do seen[chip.code] = true end
			for _, id in ipairs({ "{name}", "{paid}", "{due}", "{reason}" }) do
				if kind == "advert" then ok(not seen[id], "advert: no " .. id) end
			end
			if kind == "advert" then ok(seen["{price}"], "but its price") else ok(seen["{name}"], "thanks: the name") end
		end
	end
	T.clean(w)
end)

test("v3 drive last: dead: Can riders see you? and the test of a chat line both say that, not something else", function()
	local w, _, W, DR = driver()
	local D, Reach = W.Driver, W.Mod("UI.Driver.Reach")
	DR.AutoPauseLine = function() return "You are dead." end
	DR.Sorted = function() return {} end
	D.ReachFacts = function() return { open = true, listed = true, bstate = "paused", auto = "dead", seats = 3, price = 10000, maxGroup = 5, groupSize = 2, canInvite = true, age = 600 } end
	eq(Reach.Data({ view = "row" }).sub, "You are dead.")
	D.ReachFacts = function() return { open = true, listed = true, bstate = "paused", canInvite = false, leads = "Eve leads.", seats = 3, price = 10000, maxGroup = 5, groupSize = 2, age = 600 } end
	eq(Reach.Data({ view = "row" }).sub, "Eve leads.", "who leads the group is named")
	T.clean(w)
end)

test("v3 drive last: the small console keeps no row for a ride that is over", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(5)
	local W, DR = a.W, a.W.Drive
	DR.SetOpen(true)
	w:advance(3)
	local list = { rider({ name = "Dan Rider", key = "dan rider" }), rider({ name = "Eve Night", key = "eve night", state = "done", paid = 5000 }), rider({ name = "Cal Brown", key = "cal brown", state = "arrived" }) }
	DR.Sorted = function() return list end
	local m = a.env.WuberDriveMini
	ok(m, "control: the small console")
	m.dirty = true
	W.Driver.UpdateMini()
	local seen = {}
	for _, r in ipairs(m.rows) do if r:IsShown() then seen[#seen + 1] = r.c and r.c.name or "?" end end
	eq(table.concat(seen, ", "), "Dan Rider, Cal Brown")
	T.clean(w)
end)

test("v3 drive last: Don't serve again is not offered for somebody who is blocked for good", function()
	local w, _, W, DR = driver()
	W.SetAdvanced(true)
	DR.MailOwes({ name = "Dan Rider", key = "dan rider" }, 50000)
	local Mod = W.Mod("UI.Driver.Customers")
	ok(Mod.Data({ view = "note", name = "Dan Rider" }).serve, "control: offered while they owe")
	DR.Blacklist("Dan Rider", "didn't pay")
	eq(Mod.Data({ view = "note", name = "Dan Rider" }).serve, nil)
	T.clean(w)
end)
