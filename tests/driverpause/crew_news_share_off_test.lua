local T = ...
local test, ok = T.test, T.ok

-- Crew page, a member's news line (Wuber/UI/Driver/Crew.lua fitSub) with Settings "Share notes with my own accounts"
-- off: the card then has no "my window" switch, so the line is never given the 6% spare room the switch path gives it
-- (Customers.lua CrewOwnMark, wuberSpare 1.06). Inter's measure said "not heard lately · not in your group" fits
-- (187.6 of 190) while the game drew it at 203.5, so it was cut ("not heard lately · not in y..."), at every size.
-- Found by the bug hunt (universal.layout, Wizard.lua:123 sub, opt_shareNotes=off). The line wraps, it is never cut.

local ANA, BEA = "Ana Smith", "Bea Jones"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- the nine sizes of the layout check: game window (pixels, game UI scale) x Wuber size
local WINDOWS = { { 2662, 2089, 0.7353 }, { 1920, 1080, 1.0 }, { 3840, 2160, 1.0 } }
local SCALES = { 1, 1.5, 2.2 }

local function crewPage(pw, ph, ui, sc, crew)
	local w = T.newWorld()
	local unitH = 768 / ui
	local unitW = pw / ph * unitH
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = { { name = BEA, role = "lock", app = true } } } }
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", screenW = unitW, screenH = unitH, physW = pw, physH = ph,
		saved = { Wuber = { chars = chars, scale = sc, scaleV = 2 } } })
	T.settle(w)
	local DR = a.W.Drive
	DR.SetOpt("shareNotes", false)
	-- a Warlock crew member with Wuber, not heard from lately and not in the group (the crew-ready rule shows this often)
	DR.Crew = function()
		if crew then return crew end
		return { { name = BEA, key = key(BEA), role = "lock", app = true, silent = true, here = false } }
	end
	a.W.UI.Toggle(true) w:advance(2)
	a.W.UI.ShowDrive("crew") w:advance(1)
	return w, a
end

local function newsLines(a, find)
	find = find or "not heard lately"
	local out = {}
	local function walk(f, depth)
		if depth > 16 then return end
		local okr, regs = pcall(function() return { f:GetRegions() } end)
		if okr then
			for _, r in ipairs(regs) do
				if r.GetText and r:IsVisible() and tostring(r:GetText() or ""):find(find, 1, true) then
					out[#out + 1] = { fs = r, row = f }
				end
			end
		end
		local okc, kids = pcall(function() return { f:GetChildren() } end)
		if okc then for _, c in ipairs(kids) do walk(c, depth + 1) end end
	end
	walk(a.env.UIParent, 0)
	return out
end

for _, win in ipairs(WINDOWS) do
	for _, sc in ipairs(SCALES) do
		local id = ("%dx%d@%s"):format(win[1], win[2], tostring(sc))
		test("crew news share off: a member's 'not heard lately · not in your group' is never cut (" .. id .. ")", function()
			local w, a = crewPage(win[1], win[2], win[3], sc)
			local lines = newsLines(a)
			ok(#lines >= 1, "control: the member's news line shows on the Crew page")
			ok(a.W.Drive.BookShareOn() == false, "control: Share notes with my own accounts is off")
			for _, l in ipairs(lines) do
				local fs, row = l.fs, l.row
				ok(fs:IsTruncated() ~= true, "the news line is not cut: " .. tostring(fs:GetText()) .. " (drawn " .. tostring(fs:GetStringWidth()) .. " in " .. tostring(fs:GetWidth()) .. ")")
				local top, h = fs:GetTop(), fs:GetStringHeight()
				ok(top and h and top - h >= row:GetBottom() - 0.5, "the news line sits inside its card")
			end
			T.clean(w)
		end)
	end
end

