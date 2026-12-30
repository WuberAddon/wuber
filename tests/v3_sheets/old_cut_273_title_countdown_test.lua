-- Cases taken out of tests/r56/cut_273_title_countdown_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function driver(adv)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	if W.SetAdvanced then W.SetAdvanced(adv and true or false) end
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	return w, a, W
end

test("05b: shift card counts down to the next title for 0, 49, 50 and hides at top title", function()
	local w, a, W = driver(true)
	local D = W.Driver
	D.lastShift = { rides = 3, copper = 15000, tips = 0, open = 3600, crewRides = 0, crewCopper = 0, at = 1 }

	-- Top title (Literally Uber, 99999): no countdown line, baseline height 352
	W.Char().rank = { n = W.RANKS[#W.RANKS].at, seen = {} }
	ok(D.ShowSheet("shift"), "the card opens at top title")
	w:advance(1)
	local s = W.UI.drive.screens.shift
	ok(s.rank ~= nil, "s.rank exists")
	ok(not s.rank:IsShown(), "top title hides the countdown line")
	local topH = s.frame.sheetH
	-- (2.9.1, the compact card) the Drive row sits higher: a 352 sheet's top would land inside it, so the sheet grows to cover
	-- the whole row (Sheets.lua coverPills), never by more than the row
	local St = W.Mod("UI.Driver.State")
	ok(topH == 352 or (topH > 352 and topH <= 352 + St.PILL_H + 12), "top title keeps the 352 height, or covers the Drive row: " .. tostring(topH))

	-- Count 0 -> 10 more verified summons to Cabbie
	W.Char().rank = { n = 0, seen = {} }
	s.update()
	ok(s.rank:IsShown(), "count 0 shows countdown")
	eq(plain(s.rank.wuberText), "10 more verified summons to Cabbie", "count 0 text")
	-- (2.9.5) with the slimmer big button the sheet is already taller, to cover the Drive row: it only has to hold the line
	ok(s.frame.sheetH > topH or topH > 352, "the sheet grows by one line, or was already tall enough: " .. tostring(topH) .. " to " .. tostring(s.frame.sheetH))
	ok(s.frame.sheetH >= topH, "and never shrinks")
	ok(s.rank:GetTop() <= s.tiles[3]:GetBottom() - 2, "countdown sits under the tiles")
	ok(s.rank:GetBottom() >= s.done:GetTop() + 2, "countdown clears the Nice pill")

	-- Count 49 -> 1 more verified summon to Black Cab (singular)
	W.Char().rank = { n = 49, seen = {} }
	s.update()
	ok(s.rank:IsShown(), "count 49 shows countdown")
	eq(plain(s.rank.wuberText), "1 more verified summon to Black Cab", "count 49 singular text")

	-- Count 50 -> 200 more verified summons to Chauffeur
	W.Char().rank = { n = 50, seen = {} }
	s.update()
	ok(s.rank:IsShown(), "count 50 shows countdown")
	eq(plain(s.rank.wuberText), "200 more verified summons to Chauffeur", "count 50 text")

	T.clean(w)
end)

test("05b: shift card countdown clears tiles and Nice in simple mode and clears Fair split in advanced mode", function()
	-- Simple mode (not advanced)
	local w, a, W = driver(false)
	local D = W.Driver
	D.lastShift = { rides = 2, copper = 10000, tips = 0, open = 1800, crewRides = 0, crewCopper = 0, at = 1 }
	W.Char().rank = { n = W.RANKS[#W.RANKS].at, seen = {} }
	ok(D.ShowSheet("shift"), "simple mode opens")
	w:advance(1)
	local s = W.UI.drive.screens.shift
	ok(not s.rank:IsShown(), "simple mode top title hides countdown")
	local simpleTopH = s.frame.sheetH
	ok(simpleTopH >= 278, "simple mode top title is at least 278 (" .. tostring(simpleTopH) .. ")")

	W.Char().rank = { n = 43, seen = {} }
	s.update()
	ok(s.rank:IsShown(), "simple mode count 43 shows countdown")
	eq(plain(s.rank.wuberText), "7 more verified summons to Black Cab", "simple mode count 43 text")
	ok(s.frame.sheetH >= 302, "simple mode sheet is at least 302 (" .. tostring(s.frame.sheetH) .. ")")
	ok(s.rank:GetTop() <= s.tiles[1]:GetBottom() - 2, "simple mode countdown sits under row 1 tiles")
	ok(s.rank:GetBottom() >= s.done:GetTop() + 2, "simple mode countdown clears Nice")
	T.clean(w)

	-- Advanced mode with Fair split rows
	local w2, a2, W2 = driver(true)
	local D2 = W2.Driver
	local rows = {
		{ key = W2.myKey, name = T.ANITA, casts = 5, clicks = 0, share = 21000 },
		{ key = "vex shade", name = "Vex Shade", casts = 2, clicks = 1, share = 12000 },
	}
	D2.lastShift = { rides = 7, copper = 31000, tips = 0, open = 7200, crewRides = 2, crewCopper = 10000, at = 1,
		cut = { rows = rows, rule = "clicks", pct = 40 } }
	W2.Char().rank = { n = W.RANKS[#W2.RANKS].at, seen = {} }
	ok(D2.ShowSheet("shift"), "split card opens at top title")
	w2:advance(1)
	local s2 = W2.UI.drive.screens.shift
	local splitTopH = s2.frame.sheetH
	ok(not s2.rank:IsShown(), "split card top title hides countdown")

	W2.Char().rank = { n = 43, seen = {} }
	s2.update()
	ok(s2.rank:IsShown(), "split card count 43 shows countdown")
	ok(s2.frame.sheetH > splitTopH or s2.stats.small == true, "split card grows or compacts tiles when countdown shows")
	ok(s2.rank:GetTop() <= s2.tiles[3]:GetBottom() - 2, "split card countdown sits under tiles")
	ok(s2.rank:GetBottom() >= s2.split.head:GetTop() + 2, "split card countdown clears Fair split head")

	-- Folded phone (444 room) with 3 Fair split rows drops countdown so all 3 rows stay visible
	local sb, root = D2.ui.console.statusBox, D2.ui.root
	sb.GetBottom = function() return 454 end
	root.GetBottom = function() return 0 end
	D2.lastShift.cut.rows = {
		{ key = W2.myKey, name = T.ANITA, casts = 5, clicks = 0, share = 21000 },
		{ key = "vex shade", name = "Vex Shade", casts = 2, clicks = 1, share = 12000 },
		{ key = "nyla", name = "Nyla", casts = 0, clicks = 3, share = 9000 },
	}
	s2.update()
	ok(s2.stats.small == true, "folded 3-row split card compacts tiles")
	ok(not s2.rank:IsShown(), "folded 3-row split card drops countdown to keep Fair split rows")
	local shown = 0
	for _, l in ipairs(s2.split.lines) do if l.name:IsShown() then shown = shown + 1 end end
	eq(shown, 3, "folded 3-row split card keeps all 3 Fair split rows")
	ok(s2.frame.sheetH <= 444, "folded 3-row split card fits within 444 room")
	T.clean(w2)
end)
