-- GLOW UP (2.9.0), the driver's own console: the chip (tier badge, the tier's name, minutes left on the road) at the top of
-- the Drive tab's console and on the floating console, its tooltip (the whole meter), and the two Settings rows under
-- Riding. Nothing while the glow is off, while "Show my GLOW UP" is off, or in raid mode. Loaded by tests/run.lua with
-- its helper table T; lua tests/run.lua "glow driver chip"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a driver with the console up, DR.GlowInfo stubbed to what info() says now
local function console(info)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Shards = function() return 12 end
	DR.Sorted = function() return {} end
	DR.customers = {}
	local now = { info = info, open = true }
	DR.IsOpen = function() return now.open end
	DR.Selling = function() return now.open end
	DR.GlowInfo = function() return now.info end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	return w, a, W, DR, now
end

local function chip(W)
	local v = W.Driver.ui and W.Driver.ui.console
	return v and v.glowChip
end

test("glow driver chip: nothing on the console while the glow is off (tier 0), and nothing built", function()
	local w, a, W = console({ tier = 0, bars = 0, toNext = 1 })
	local c = chip(W)
	ok(c == nil or not c:IsShown(), "no chip at tier 0")
	ok(W.Driver.GlowChipInfo() == nil, "no chip state")
	T.clean(w)
end)

test("glow driver chip: GLOWING with 41 min left reads 'GLOWING · 41 min', on a solid panel, at the top of the console", function()
	local w, a, W = console({ tier = 2, bars = 4, toNext = 2, left = 41 * 60 - 5 })
	local c = chip(W)
	ok(c and c:IsShown(), "the chip shows")
	eq(plain(c.text:GetText()), W.Lf("%s · %d min", "GLOWING", 41), "the chip's words")
	ok(not c.text:IsTruncated(), "the words are whole")
	ok(c.fill ~= nil, "a solid panel under the words")
	T.clean(w)
end)

test("glow driver chip: the tooltip is the whole meter: the tier, ten bars with four taller tier marks, progress, keep line", function()
	local w, a, W, DR = console({ tier = 2, bars = 4, toNext = 2, left = 600 })
	DR.GlowProgress = function() return "PROGRESS LINE" end
	local info = W.Driver.GlowChipInfo()
	local lines = W.Driver.GlowTipLines(info)
	local meter = lines[1][1]
	local bars, tall, lit = 0, 0, 0
	for h, r in meter:gmatch("|T[^:]+:(%d+):4:0:0:8:8:0:8:0:8:(%d+):%d+:%d+|t") do
		bars = bars + 1
		if tonumber(h) == 14 then tall = tall + 1 end
	end
	eq(bars, W.GLOW.MAX, "ten bars")
	eq(tall, #W.GLOW.TIERS, "four tier marks")
	local gr = math.floor(select(1, W.Theme.RGB("gold")) * 255 + 0.5)
	for r in meter:gmatch("|T[^|]+:(%d+):%d+:%d+|t") do if tonumber(r) == gr then lit = lit + 1 end end
	eq(lit, 4, "four bars lit")
	eq(lines[2][1], "PROGRESS LINE", "the progress line (DR.GlowProgress)")
	eq(lines[3], W.Lf("Your bars never fade. SUPERNOVA burns for %d min on the road, then you're BLAZING again.", W.GLOW.NOVA_SECS / 60), "the last line: bars never fade, from W.GLOW.NOVA_SECS")
	eq(lines[3], "Your bars never fade. SUPERNOVA burns for 60 min on the road, then you're BLAZING again.", "60 min in words")
	ok(not lines[3]:find("Fades", 1, true), "no fade line")
	-- hovered: the tip card's title is the tier's name
	local c = chip(W)
	c.wuberTipShown = true
	W.Theme.RefreshTip(c)
	eq(W.Theme.TipOwner(), c, "the tooltip shows")
	-- SUPERNOVA says its minutes left in the progress line instead: no keep line
	local nova = W.Driver.GlowTipLines({ tier = 4, bars = 10, left = 3600, nova = true })
	eq(#nova, 2, "SUPERNOVA: the meter and the progress line only")
	T.clean(w)
end)

test("glow driver chip: 'Show my GLOW UP' off or raid mode: no chip; DRIVE_GLOW repaints it at once", function()
	local w, a, W, DR, now = console({ tier = 0, bars = 0, toNext = 1 })
	now.info = { tier = 1, bars = 1, toNext = 2, left = 3600 }
	W.Fire("DRIVE_GLOW", 1, 0, "tip")
	w:advance(1)
	local c = chip(W)
	ok(c and c:IsShown(), "DRIVE_GLOW: the chip comes")
	eq(plain(c.text:GetText()), W.Lf("%s · %d min", "LIT", 60), "LIT · 60 min")
	W.db.glowMine = false
	W.Fire("SETTINGS", "glowMine")
	w:advance(1)
	ok(not c:IsShown(), "setting off: the chip goes")
	W.db.glowMine = true
	W.Driver.kit.RaidMode = function() return true end
	ok(W.Driver.GlowChipInfo() == nil, "raid mode: no chip")
	T.clean(w)
end)

test("glow driver chip: Settings, Riding has the two rows under the BALLER shades rows; each saves and fires SETTINGS", function()
	local w = T.newWorld()
	local a = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = a.W
	W.db.fold = { v = 1, pages = {}, narrow = true }
	if W.UI.Fold and W.UI.Fold.Apply then W.UI.Fold.Apply(true) end
	if not W.UI.IsShown() then
		W.UI.Toggle(true)
		W.UI.EndSplash()
		w:advance(0.5)
	end
	ok(W.db.glowMine ~= false and W.db.glowOthers ~= false, "both on by default")
	W.db.glowOthers = false -- (3.0.0) its row stands for who switched it off
	W.UI.OpenSettings("riding")
	w:advance(0.6)
	local st = W.UI.settings
	W.db.glowOthers = true
	W.UI.UpdateSettings()
	local mine, others, shades = st.controls.glowMine, st.controls.glowOthers, st.controls.ballerShades
	ok(mine and others and shades, "the rows")
	ok(mine.row:GetTop() < shades.row:GetTop(), "Show my GLOW UP under Show my BALLER shades")
	ok(others.row:GetTop() < mine.row:GetTop(), "Show GLOW UP on other players under Show my GLOW UP")
	local fired = {}
	W.Listen("SETTINGS", function(k) fired[#fired + 1] = k end)
	for _, k in ipairs({ "glowMine", "glowOthers" }) do
		local t = st.controls[k]
		a:scrollIntoView(t)
		w:advance(0.2)
		a:clickOn(t)
		w:advance(0.5)
		eq(W.db[k], false, k .. " saved off")
	end
	ok(table.concat(fired, ","):find("glowMine", 1, true) and table.concat(fired, ","):find("glowOthers", 1, true), "SETTINGS with each key: " .. table.concat(fired, ","))
	T.clean(w)
end)

test("glow driver chip: hidden when closed even if DR.GlowInfo returns a tier, and repaints immediately on open/close", function()
	local w, a, W, DR, now = console({ tier = 2, bars = 4, toNext = 2 })
	local c = chip(W)
	ok(c and c:IsShown(), "open: the chip shows")
	ok(W.Driver.GlowChipInfo() ~= nil, "open: GlowChipInfo returns info")
	-- close: immediate hide (even with DR.GlowInfo still returning tier 2)
	now.open = false
	eq(W.Driver.GlowChipInfo(), nil, "closed: GlowChipInfo is nil")
	W.Fire("DRIVE_GLOW", 0, 2, "state")
	ok(not c:IsShown(), "closed: the chip hides immediately")
	-- reopen: immediate restore
	now.open = true
	ok(W.Driver.GlowChipInfo() ~= nil, "reopened: GlowChipInfo returns info")
	W.Fire("DRIVE_GLOW", 2, 0, "state")
	ok(c:IsShown(), "reopened: the chip shows immediately")
	T.clean(w)
end)
