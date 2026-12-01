-- Tests of the floating console's "Main window" pill (UI.Driver.Mini): it exists in every layout of the console (open or
-- closed, raid mode, no to four rows, narrow and wide, small and big scale), sits inside the console clear of the
-- other pills, the gauge and the rows, its words are whole, and a real click on it (through the topmost frame at its
-- centre, the way the game hit-tests) opens the main window, but not in a fight or a cinematic (a short refusal).
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function rect(f) return { l = f:GetLeft(), r = f:GetRight(), t = f:GetTop(), b = f:GetBottom() } end
local function apart(a, b)
	return a.r <= b.l + 0.01 or b.r <= a.l + 0.01 or a.t <= b.b + 0.01 or b.t <= a.b + 0.01
end
local function inside(a, o)
	return a.l >= o.l - 0.01 and a.r <= o.r + 0.01 and a.t <= o.t + 0.01 and a.b >= o.b - 0.01
end

-- Lib.newWorld installs the layout checker's widget tagger (E.tag) for the rest of the process and sets the Lab's folder;
-- these tests need neither, and they run in the main suite's process: a tagger left in place stacked under the layout
-- probe's own (tests/layout/probe.lua, another folder string) broke the Lab's load in later layout tests of the same
-- shard ("Wuber Lab has no photo tour"). So each world puts them back as they were.
local function world()
	local saved = { newWidget = H.newWidget, tagActive = H.tagActive, tagged = H._buttonsTagged, lab = H.ADDONS.WuberLab }
	local ctx = Lib.newWorld()
	H.newWidget, H.tagActive, H._buttonsTagged, H.ADDONS.WuberLab = saved.newWidget, saved.tagActive, saved.tagged, saved.lab
	local W = ctx.W
	W.Drive.SetOpen(true)
	ctx.w:advance(0.5)
	local mini = ctx.c.env.WuberDriveMini
	ok(mini ~= nil and mini:IsShown(), "the console is up")
	return ctx, mini
end

test("mini main button: it exists in every layout, inside the console, clear of the rest, words whole", function()
	local ctx, mini = world()
	local W = ctx.W
	local DR, D = W.Drive, W.Driver
	local saved = { sorted = DR.Sorted, queue = DR.RaidQueue, open = DR.IsOpen, pause = DR.IsPaused, row = D.PaintRow, raidRow = D.PaintRaidRow,
		can = D.CanPause, raid = D.kit and D.kit.RaidMode }
	local st = { open = true, raid = false, rows = 0 }
	local function fake(n) local l = {} for i = 1, n do l[i] = { name = "Rider" .. i } end return l end
	DR.Sorted = function() return fake(st.rows) end
	DR.RaidQueue = function() return fake(st.rows) end
	DR.IsOpen = function() return st.open end
	D.PaintRow = function(r) r:SetHeight(44) r:Show() end
	D.PaintRaidRow = function(r) r:SetHeight(44) r:Show() end
	if D.kit then D.kit.RaidMode = function() return st.raid end end
	local combos, bad = 0, {}
	for _, scale in ipairs({ 1, 2 }) do
		for _, width in ipairs({ 40, 340 }) do
			DR.button:SetScale(scale)
			DR.button:SetWidth(width)
			for _, open in ipairs({ true, false }) do
				for _, raid in ipairs({ false, true }) do
					for rows = 0, 4 do
						st.open, st.raid, st.rows = open, raid, rows
						mini.dirty = true
						D.UpdateMini()
						local tag = (open and "open" or "closed") .. (raid and " raid" or "") .. " rows=" .. rows .. " x" .. scale .. " w" .. width
						if not mini:IsShown() then
							bad[#bad + 1] = tag .. ": console hidden"
						else
							combos = combos + 1
							local m = mini.main
							if not (m and m:IsShown()) then
								bad[#bad + 1] = tag .. ": no Main window pill"
							else
								local mr, cr = rect(m), rect(mini)
								if not inside(mr, cr) then bad[#bad + 1] = tag .. ": outside the console" end
								if m.label:IsTruncated() then bad[#bad + 1] = tag .. ": label cut" end
								for _, other in ipairs({ mini.close, mini.pause, mini.fuel }) do
									if other and other:IsShown() and not apart(mr, rect(other)) then bad[#bad + 1] = tag .. ": covers a foot control" end
								end
								for i = 1, 4 do
									local r = mini.rows[i]
									if r:IsShown() and not apart(mr, rect(r)) then bad[#bad + 1] = tag .. ": covers row " .. i end
								end
								if mini.more:IsShown() and not apart(mr, rect(mini.more)) then bad[#bad + 1] = tag .. ": covers the more line" end
							end
						end
					end
				end
			end
		end
	end
	DR.Sorted, DR.RaidQueue, DR.IsOpen, D.PaintRow, D.PaintRaidRow = saved.sorted, saved.queue, saved.open, saved.row, saved.raidRow
	if D.kit then D.kit.RaidMode = saved.raid end
	ok(combos >= 60, "layouts walked: " .. combos)
	ok(#bad == 0, #bad .. " problem(s):\n  " .. table.concat(bad, "\n  "))
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("mini main button: a real click at its point opens the main window", function()
	local ctx, mini = world()
	local W = ctx.W
	ok(not W.UI.IsShown(), "the main window starts shut")
	local m = mini.main
	ok(m and m:IsVisible(), "the pill is visible")
	local top = ctx.c:topAt(m)
	ok(top ~= nil, "a frame takes the click at the pill's centre")
	ctx.c:clickOn(m)
	ctx.w:advance(0.5)
	ok(W.UI.IsShown(), "the click opened the main window")
	eq(W.UI.state.tab, "Drive", "on the Drive tab")
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)

test("mini main button: in a fight nothing opens and a short refusal shows", function()
	local ctx, mini = world()
	local W = ctx.W
	W.InCombat = function() return true end
	ctx.c:clickOn(mini.main)
	ctx.w:advance(0.3)
	ok(not W.UI.IsShown(), "no window in a fight")
	ok(table.concat(ctx.c:visibleTexts(), " | "):find("Not in combat.", 1, true) ~= nil, "the refusal shows")
	W.InCombat = function() return false end
	eq(#ctx.w.errors, ctx.errors0, "no Lua errors")
end)
