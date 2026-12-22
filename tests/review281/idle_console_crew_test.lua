-- Review of 2.8.1, note 6: the closed (idle) driver console redraws only every 30 s since 2.8.1 (Wuber/Drive/Ready.lua,
-- DR.Tick). The crew's "silent" mark (a crew member not heard for 45 s, Wuber/Drive/Core.lua) and the Soul Shard
-- counts must still show on time: the console is redrawn on those changes, not on a fast full timer.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MIA = "Mia Crewmate"

local function console()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local shards = { n = 12 }
	DR.Shards = function() return shards.n end
	DR.IsOpen = function() return false end
	DR.SetCrewMember(MIA, "lock", true)
	local mk = W.Key(MIA)
	DR.peers[mk] = { name = MIA, role = "L", shards = 10, at = a.env.GetTime() }
	-- Mia stands in the group (the console draws chips for crew who are here); the roster sync would rebuild it from
	-- the fake group, so it is held as it is
	DR.SyncRoster = function() end
	DR.units[mk] = "party1"
	if W.UI and W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR, mk, shards
end

local function chipOf(W, key)
	local v = W.Driver.ui and W.Driver.ui.console
	for _, b in ipairs(v and v.chips or {}) do
		if b:IsShown() and b.item and b.item.id == key then return b end
	end
	return nil
end

-- what the chip shows (its m is a pooled table that changes without a repaint, so read the paint)
local function looksSilent(W, b)
	local orr, og, ob = W.Theme.RGB("quiet")
	local function grey(r, g, bl) return math.abs(r - orr) < 0.01 and math.abs(g - og) < 0.01 and math.abs(bl - ob) < 0.01 end
	local icon = grey(b.lead.icon:GetVertexColor())
	eq(grey(b.name:GetTextColor()), icon, "the name says the same as the picture")
	return icon
end

local function countText(b)
	return tostring(b.count:GetText() or "")
end

local function drives(W)
	local n = { v = 0 }
	W.Listen("DRIVE", function() n.v = n.v + 1 end)
	return n
end

test("review281 idle console: the console is closed and redraws slowly (the 30 s idle cadence stays)", function()
	local w, a, W, DR = console()
	eq(DR.Selling(), false, "closed: not selling")
	local n = drives(W)
	DR.lastIdleDraw = a.env.GetTime()
	w:advance(20)
	ok(n.v <= 2, "no fast full refresh while nothing changes: " .. n.v .. " redraws in 20 s")
	T.clean(w)
end)

test("review281 idle console: a crew member going silent shows the mark within its normal delay", function()
	local w, a, W, DR, mk = console()
	local chip = chipOf(W, mk)
	ok(chip ~= nil, "Mia has a chip")
	eq(chip and looksSilent(W, chip), false, "heard now: not shown silent")
	local peer = DR.peers[mk]
	peer.at = a.env.GetTime()
	w:advance(43)
	DR.peers[mk] = peer
	DR.lastIdleDraw = a.env.GetTime() -- the 30 s redraw has just run: it is not what shows the mark
	w:advance(5) -- 48 s since last heard (silent after 45 s)
	chip = chipOf(W, mk)
	ok(chip ~= nil and looksSilent(W, chip), "the silent mark shows within a few seconds of 45 s, not at the next 30 s redraw")
	-- heard again: the mark goes as quickly
	DR.lastIdleDraw = a.env.GetTime()
	peer.at = a.env.GetTime()
	w:advance(2)
	chip = chipOf(W, mk)
	ok(chip ~= nil and not looksSilent(W, chip), "heard again: the mark goes within a second or two")
	T.clean(w)
end)

test("review281 idle console: a shard count change shows within a second or two", function()
	local w, a, W, DR, mk, shards = console()
	DR.lastIdleDraw = a.env.GetTime()
	DR.peers[mk].at = a.env.GetTime()
	DR.peers[mk].shards = 7
	w:advance(2)
	local chip = chipOf(W, mk)
	ok(chip ~= nil and countText(chip):find("7", 1, true) ~= nil, "a crew member's new shard count shows: " .. (chip and countText(chip) or "no chip"))
	DR.lastIdleDraw = a.env.GetTime()
	DR.peers[mk].at = a.env.GetTime()
	shards.n = 9
	w:advance(2)
	local mine = chipOf(W, W.myKey)
	ok(mine ~= nil and countText(mine):find("9", 1, true) ~= nil, "my own new shard count shows: " .. (mine and countText(mine) or "no chip"))
	T.clean(w)
end)
