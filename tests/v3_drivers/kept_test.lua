-- Version 3, the driver list: two promises of the old rows, kept by the new ones. Loaded by tests/run.lua.
--   1. The founder's sign says what it is when the mouse stands on it, and a click on it is a click on the row
--      (r34/r34_m2_founderchip_test, retired: the sign was a chip of its own that took the mouse; it is a word on the row now).
--   2. A row that is used again shows the right sign after the theme was changed: by night, in Daylight and with colours for the colour-blind,
--      in Chinese and in a small window (v291/vig_zhcn_test, retired: its signs stood under the words, on the next row's name).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Row = dofile(T.dir .. "/v3_drivers/row.lua")

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 drivers kept: the mouse on the founder's sign says what it is, and a click there is the row's", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach, W.db.suggestions, W.db.openMapHint = true, false, true
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Ratchet", price = 5000, state = "open", team = 3, crew = 3, queue = 0,
		service = "Mia's Rides", heard = r.env.GetTime() }
	W.IsCreator = function(key) return W.Key(key) == "mia runner" end -- stub: the list of founders holds real names
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.Show("home")
	W.UI.HomeView("list")
	W.Fire("DRIVERS")
	W.UI.Refresh(true)
	w:advance(1)
	local row = W.UI.state.cards["mia runner"]
	ok(row and H.visible(row), "her row is there")
	ok(row.tag and row.tag:IsVisible() and r:onScreen(row.tag), "with the sign")
	eq(row.tag:GetText(), "Founder")
	r:hoverOn(row.tag)
	w:advance(0.6)
	local tip = r.env.GameTooltip
	ok(tip:IsShown(), "the mouse on the sign opens a tooltip")
	local says = table.concat(T.S[tip].tipLines or {}, "\n")
	ok(says:find("A Wuber founder", 1, true), "which says what the sign means: " .. says)
	local did = {}
	W.UI.Act = function(_, what) did[#did + 1] = tostring(what) return true end -- stub: only what is asked for counts here, not the page behind it
	eq(r:clickOn(row.tag), row, "the row itself is under the sign")
	eq(#did, 1, "a click on the sign is one click on the row: " .. table.concat(did, ","))
	r:clickOn(row.tag, "MiddleButton")
	eq(#did, 1, "and the middle button does nothing")
	done(w)
end)

-- the real letters, as wide as the game draws them in that window
local function measured(scale, fn)
	local TL = dofile((T.root or H.root or T.dir .. "/..") .. "/tools/preview/textlayout.lua")
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, scale, "round", "round"
	local ran, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = was[1], was[2], was[3], was[4]
	if not ran then error(err, 0) end
end

local PLAIN = { name = "Mia Runner", service = "Mia's Rides", badge = "bolt" }
local SPECIAL = { name = "Nia Walker", service = "Gold Express", badge = "star", rank = 35, creator = true }
local HOUR = { name = "Bob Stone", service = "Golden Hour", dest = "Booty Bay", price = 6700, badge = "flame", creator = true, wuberHour = true } -- (the one with a card)
local LONG = { name = "Nia Walker", service = "A Very Long Service Name That Wraps Onto Multiple Lines", rank = 35, creator = true }
local PARTS = { "avatar", "title", "medal", "glow", "shield", "tag", "price", "ride", "sub" }

local function inside(row, where)
	local R, seen = H.rect(row), {}
	for _, part in ipairs(PARTS) do
		local f = row[part]
		if f and f:IsShown() then
			local b = H.rect(f)
			local wide = b.w
			if f.GetStringWidth and part ~= "price" then wide = math.min(b.w, f:GetStringWidth()) end
			ok(b.b >= R.b - 1 and b.b + b.h <= R.b + R.h + 1, where .. part .. " stands on its own row, not on the next one")
			ok(b.l >= R.l - 1 and b.l + wide <= R.l + R.w + 1, where .. part .. " stays inside sideways")
			for _, o in ipairs(seen) do
				ok(math.min(b.l + wide, o.r) - math.max(b.l, o.l) <= 0.6 or math.min(b.b + b.h, o.t) - math.max(b.b, o.b) <= 2.1, where .. part .. " lies on the " .. o.part)
			end
			seen[#seen + 1] = { part = part, l = b.l, r = b.l + wide, b = b.b, t = b.b + b.h }
		end
	end
	return #seen
end

-- the lines of how a row looks that the other one does not have
local function only(a, b)
	local has, out = {}, {}
	for line in b:gmatch("[^\n]+") do has[line] = true end
	for line in a:gmatch("[^\n]+") do if not has[line] then out[#out + 1] = line end end
	return table.concat(out, "\n  ")
end
local function same(a, b, where)
	a, b = CC.look(CC.collect(a)), CC.look(CC.collect(b))
	ok(a == b, where .. "it looks like a row painted for the first time. Only the used one has:\n  " .. only(a, b) .. "\nonly the fresh one:\n  " .. only(b, a))
end

for _, one in ipairs({ { "zhCN", 0.6 }, { "zhCN", 1 }, { "enUS", 0.6 } }) do
	test(("v3 drivers kept: a row used again has the right sign after every change of the theme (%s, window %s)"):format(one[1], one[2]), function()
		measured(one[2], function()
			local w = T.newWorld()
			local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = one[1], languageOn = one[1] ~= "enUS" or nil })
			w:advance(15)
			local W, Th = r.W, r.W.Theme
			W.db.scale = one[2]
			local colours = {}
			local used
			-- (every road the old faults took: a tall row before, a plain one painted while the theme changed, a special one before and after)
			for _, before in ipairs({ LONG, PLAIN, SPECIAL }) do
				for _, theme in ipairs({ "arcane_plasma", "daylight_deluxe", "colorblind_safe", "arcane_plasma" }) do
					used = Row(r, before, used)
					Th.Skins.SetColorblind(theme == "colorblind_safe")
					Th.SetTheme(theme)
					w:advance(0.3)
					for _, d in ipairs({ SPECIAL, HOUR, SPECIAL }) do
						local where = theme .. ", " .. d.service .. " after " .. before.service .. ": "
						used = Row(r, d, used)
						local fresh = Row(r, d)
						w:advance(0.1) -- (a new text's first width is a narrower font's, for a blink)
						used, fresh = Row(r, d, used), Row(r, d, fresh)
						same(used, fresh, where)
						fresh:Hide()
						ok(used.tag and used.tag:IsShown(), where .. "the sign is there")
						eq(used.tag:GetText(), W.L["Founder"], where .. "and says the word")
						ok(inside(used, where) >= 5, where .. "the parts were measured")
						local c = { used.tag:GetTextColor() }
						colours[theme] = ("%.2f %.2f %.2f"):format(c[1], c[2], c[3])
					end
				end
			end
			ok(colours.arcane_plasma ~= colours.daylight_deluxe, "setup: the sign's colour by night (" .. colours.arcane_plasma .. ") is another one in Daylight")
			Th.Skins.SetColorblind(false)
			done(w)
		end)
	end)
end
