local T = ...
local test, ok = T.test, T.ok

-- Crew page, a member's news line (Wuber/UI/Driver/Crew.lua fitSub): "not heard lately · not in your group" is wider
-- than its 190 px at some game windows and Wuber sizes (drawn 191.25 at 3840x2160, Wuber size 2.2) while the
-- estimate said it fits, so the game cut it ("not heard lately · not in y..."). Found by the bug hunt
-- (universal.layout, Wizard.lua:123 sub). The line wraps (the card grows), it is never cut.
-- The cause: the row was fitted (fitSub) before it was placed, so its line had no width yet and was never wrapped. The
-- same order cut 2.4.8's longer "Just you" line for a Warlock with no crew ("You need two others in your group to click
-- the portal before you can open.").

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
		test("crew news line: a member's 'not heard lately · not in your group' is never cut (" .. id .. ")", function()
			local w, a = crewPage(win[1], win[2], win[3], sc)
			local lines = newsLines(a)
			ok(#lines >= 1, "control: the member's news line shows on the Crew page")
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

local JUSTYOU = "You need two others in your group"
for _, win in ipairs(WINDOWS) do
	for _, sc in ipairs(SCALES) do
		local id = ("%dx%d@%s"):format(win[1], win[2], tostring(sc))
		test("crew news line: a Warlock with no crew sees the whole 'Just you' line (" .. id .. ")", function()
			local w, a = crewPage(win[1], win[2], win[3], sc, {})
			local lines = newsLines(a, JUSTYOU)
			ok(#lines >= 1, "control: the Just you card shows on the Crew page")
			for _, l in ipairs(lines) do
				local fs, row = l.fs, l.row
				ok(fs:IsTruncated() ~= true, "the Just you line is not cut: " .. tostring(fs:GetText()) .. " (drawn " .. tostring(fs:GetStringWidth()) .. " in " .. tostring(fs:GetWidth()) .. ")")
				local top, h = fs:GetTop(), fs:GetStringHeight()
				ok(top and h and top - h >= row:GetBottom() - 0.5, "the Just you line sits inside its card")
			end
			T.clean(w)
		end)
	end
end
