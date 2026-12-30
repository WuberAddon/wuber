-- From the efficiency search (2.8.1): the driver console's side pane keeps a crew chip as it is when nothing about that
-- crew member changed (Wuber/UI/Driver/Draw.lua, PaintSideChip and LaySideChips). What must not change: a chip painted
-- through many states looks exactly like a fresh chip painted once (position, size, shown state, words, colours). What
-- must change: a refresh of an unchanged crew of twenty makes far fewer widget and measure calls.
-- Daylight UI is on (its fake is loaded as tests/bs/bs2_daylight_test.lua loads it).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local CALLS = { "SetText", "SetTextColor", "SetWidth", "SetHeight", "SetVertexColor", "SetTexture", "SetAtlas", "SetPoint",
	"ClearAllPoints", "Show", "Hide", "SetShown", "SetAlpha", "SetColorTexture", "GetWidth", "GetHeight", "IsShown", "GetStringWidth" }

local function open(wide)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	Daylight.attach(H, w, a, { flightTimer = true, unitFrames = true })
	a.wide = true
	W.db.coach = true
	W.UI.WindowWide(true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, W.Driver
end

local function crewOf(n, W)
	local list = {}
	for i = 1, n do
		list[i] = { key = "crew" .. i, name = "Crew Mate " .. i, role = i % 4 == 0 and "helper" or "lock", shards = (i * 3) % 11,
			app = i % 7 ~= 0, here = true, silent = i % 5 == 0 or nil }
	end
	return list
end

local PARTS = { "icon", "disc", "name", "count", "star" }
local function look(b)
	local out = {}
	local function one(key, x)
		if not x then return end
		local l, t = x:GetLeft(), x:GetTop()
		local text = x.GetText and x:GetText() or ""
		local r, g, bl
		if x.GetTextColor then r, g, bl = x:GetTextColor() end
		local vr, vg, vb
		if x.GetVertexColor then vr, vg, vb = x:GetVertexColor() end
		out[#out + 1] = ("%s shown=%s %s %s %s %s text=%s col=%s,%s,%s vcol=%s,%s,%s tex=%s"):format(key, tostring(x:IsShown()),
			tostring(l and l - (b:GetLeft() or 0)), tostring(t and (b:GetTop() or 0) - t), tostring(x:GetWidth()), tostring(x:GetHeight()),
			tostring(text), tostring(r), tostring(g), tostring(bl), tostring(vr), tostring(vg), tostring(vb),
			tostring(x.GetTexture and x:GetTexture() or x.GetAtlas and x:GetAtlas() or ""))
	end
	out[1] = ("chip shown=%s %s %s %s"):format(tostring(b:IsShown()), tostring(b:GetWidth()), tostring(b:GetHeight()), tostring(b:GetNumPoints()))
	local _, _, _, px, py = b:GetPoint(1)
	out[#out + 1] = tostring(px) .. "," .. tostring(py)
	for _, k in ipairs(PARTS) do one(k, b[k] or b.lead[k]) end
	return table.concat(out, "\n")
end

local function counter(pool, T_)
	local n = { all = 0, fit = 0 }
	local seen = {}
	local function wrap(x)
		if type(x) ~= "table" or seen[x] then return end
		seen[x] = true
		for _, m in ipairs(CALLS) do
			local f = x[m]
			if type(f) == "function" then
				x[m] = function(...) n[m] = (n[m] or 0) + 1 n.all = n.all + 1 return f(...) end
			end
		end
	end
	for _, b in ipairs(pool) do
		wrap(b)
		for _, k in ipairs(PARTS) do wrap(b[k] or b.lead[k]) end
	end
	local fit = T_.FitWidth
	T_.FitWidth = function(...) n.fit = n.fit + 1 n.all = n.all + 1 return fit(...) end
	return n, function() T_.FitWidth = fit end
end

test("perf side chips: twenty chips refreshed through several states look as fresh chips do", function()
	local w, a, W, D = open()
	local parent = D.ui.root
	local pool = {}
	local list = crewOf(20, W)
	local steps = {
		function() end,
		function() list[3].shards = 0 end,
		function() list[3].name = "Someone With A Rather Long Name" end,
		function() list[5].silent = nil list[6].silent = true end,
		function() list[7].app = false end,
		function() list[8].role = "helper" end,
		function() list[9].key = W.myKey end,
		function() end,
	}
	for i, step in ipairs(steps) do
		step()
		for turn = 1, 2 do
			local turnKey = turn == 2 and list[2].key or nil
			D.LaySideChips(pool, parent, list, 10, turnKey)
			for j, m in ipairs(list) do
				local fresh = D.SideChip(parent)
				D.PaintSideChip(fresh, m, turnKey)
				fresh:ClearAllPoints()
				fresh:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -(10 + (j - 1) * (pool[1]:GetHeight() + 6))) -- (one row under the other)
				W.Theme.FitPart(fresh, 324)
				fresh:Show()
				local used = look(pool[j])
				local want = look(fresh)
				used = used:gsub("^[^\n]*\n", "") want = want:gsub("^[^\n]*\n", "")
				eq(used, want, ("step %d turn %d chip %d"):format(i, turn, j))
				fresh:Hide()
			end
		end
	end
	-- shorter crew: the extras hide
	D.LaySideChips(pool, parent, { list[1], list[2] }, 10, nil)
	for j = 3, 20 do ok(not pool[j]:IsShown(), "extra chip hidden " .. j) end
	D.LaySideChips(pool, parent, list, 10, nil)
	for j = 1, 20 do ok(pool[j]:IsShown(), "chip back " .. j) end
	T.clean(w)
end)

test("perf side chips: an unchanged crew of twenty is refreshed with far fewer calls", function()
	local w, a, W, D = open()
	local parent = D.ui.root
	local pool = {}
	local list = crewOf(20, W)
	D.LaySideChips(pool, parent, list, 10, nil)
	local n, undo = counter(pool, W.Theme or T.Theme or W.T)
	D.LaySideChips(pool, parent, list, 10, nil)
	undo()
	print(("perf side chips: unchanged refresh of 20: %d calls (FitWidth %d, SetText %d, SetPoint %d, Show %d)"):format(n.all, n.fit, n.SetText or 0, n.SetPoint or 0, n.Show or 0))
	-- before this change: 280 calls for the twenty chips (FitWidth 20, SetText 60, SetPoint 20, ClearAllPoints 20, Show 20, colours and
	-- widths the rest); after: 20 (one IsShown each)
	ok(n.all <= 20, "calls: " .. n.all)
	eq(n.fit, 0, "no text is measured again")
	eq((n.SetText or 0) + (n.SetPoint or 0) + (n.Show or 0), 0, "nothing is set, placed or shown again")
	T.clean(w)
end)
