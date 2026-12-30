-- lua tests/run.lua --files=v3_home/behind_test
-- A portal that is a page's background lies behind everything a player reads or presses (the owner on the first pictures of the new Home:
-- "the portal in the top right corner is in front of the boxes and things. It needs to be sort of behind the controls."). The rule is
-- tests/v3_home/behind.lua; tests/v3_home/behind_run.lua puts every page that uses a portal in front of it.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local root = (H.root or T.root or "."):gsub("\\", "/")
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Behind = dofile(root .. "/tests/v3_home/behind.lua")
E.tag({ Wuber = H.ADDONS.Wuber })

local function told(hits)
	local out = {}
	for _, h in ipairs(hits) do out[#out + 1] = h.what .. ": " .. h.detail end
	return table.concat(out, "\n      ")
end

-- one portal, and a button over it that a case changes: the rule itself
test("v3 behind: a portal over a control, at its level, or shining through it is told; one behind a solid control is not", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(5)
	local W, env = r.W, r.env
	local page = env.CreateFrame("Frame", nil, env.UIParent)
	page:SetSize(300, 300)
	page:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	page:SetFrameLevel(10)
	local portal = W.FX.Portal(page, 140, {})
	portal:SetPoint("CENTER", page, "CENTER", 0, 0)
	local b = env.CreateFrame("Button", nil, page)
	b:SetSize(80, 32)
	b:SetPoint("CENTER", page, "CENTER", 10, 0)
	b.fill = b:CreateTexture(nil, "BACKGROUND")
	b.fill:SetAllPoints(b)
	b.fill:SetColorTexture(0.1, 0.1, 0.2, 1)
	b.label = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetText("Ride")
	w:advance(1)
	-- (nothing here is made by Wuber's own files, so it is marked by hand: the engine looks at Wuber's frames only)
	for _, f in ipairs({ page, b, b.fill, b.label }) do H.state[f].lcTag, H.state[f].lcSrc = "Wuber", "case" end
	local function finds(level, solid)
		b:SetFrameLevel(level)
		b.fill:SetColorTexture(0.1, 0.1, 0.2, solid)
		return Behind.hits(H, E, r)
	end
	portal:SetFrameLevel(20)
	local seen
	for _, p in ipairs(Behind.portals(H, E, r)) do if p.frame == portal then seen = p end end -- (the minimap button may have one of its own)
	ok(seen, "the portal is seen")
	ok(math.abs(seen.radius * 2 - H.rect(portal).w * 0.9) < 0.5, "as wide as it is drawn, not as wide as its picture files: " .. seen.radius * 2)
	eq(told(finds(21, 1)), "", "a solid button one level over it")
	local over = finds(19, 1)
	eq(#over, 2, "the portal over a button: its box and its words\n      " .. told(over))
	ok(over[1].detail:find("drawn over it", 1, true), told(over))
	local level = finds(20, 1)
	eq(#level, 2, "the same level: the game promises no order there\n      " .. told(level))
	ok(level[1].detail:find("same level", 1, true), told(level))
	local through = finds(21, 0.4)
	eq(#through, 2, "a see-through button over it\n      " .. told(through))
	ok(through[1].detail:find("shines through", 1, true), told(through))
	-- a bare dot, as a flight point on the world map, gives way to a portal that is a sign there; a thing of 12 units does not
	b.label:SetText("")
	b.fill:ClearAllPoints()
	b.fill:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.fill:SetSize(4, 4)
	eq(told(finds(19, 1)), "", "a dot")
	b.fill:SetSize(12, 12)
	eq(#finds(19, 1), 1, "a small button is no dot")
	b.fill:SetAllPoints(b)
	b.label:SetText("Ride")
	-- a picture layer higher than the button's does not count: the frame's level decides
	b:SetFrameLevel(21)
	b.fill:SetColorTexture(0.1, 0.1, 0.2, 1)
	for _, t in ipairs({ portal:GetRegions() }) do t:SetDrawLayer("OVERLAY", 7) end
	eq(told(Behind.hits(H, E, r)), "", "a high draw layer in a lower frame stays below")
	b:ClearAllPoints()
	b:SetPoint("LEFT", page, "CENTER", 90, 0)
	eq(told(finds(5, 0.2)), "", "beside it nothing is to be said")
	-- a card between the two: the portal belongs to a sheet that lies over the page
	b:ClearAllPoints()
	b:SetPoint("CENTER", page, "CENTER", 10, 0)
	local card = env.CreateFrame("Frame", nil, page)
	card:SetAllPoints(page)
	card:SetFrameLevel(12)
	card.fill = card:CreateTexture(nil, "BACKGROUND")
	card.fill:SetAllPoints(card)
	card.fill:SetColorTexture(0, 0, 0, 1)
	eq(told(finds(5, 1)), "", "the card hides the button, not the portal on it")
	T.clean(w)
end)

-- (3.0.0) A dim portal lay behind the cross and the cog. It is gone; one put there again is told.
test("v3 behind: nothing lies behind Home's round buttons and search field, and a light put there again is told", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { advanced = true, coach = true, sizeAsked = true } } })
	w:advance(15)
	local W = r.W
	for i, place in ipairs({ "Undercity", "Ratchet", "Booty Bay", "Everlook", "Kargath", "Gadgetzan" }) do
		local key = "driver" .. i .. " test"
		W.drivers[key] = { name = "Driver" .. i .. " Test", key = key, dest = place, price = 5000 + i, state = "open", team = 3, queue = 0,
			service = "Driver" .. i .. "'s Rides", heard = r.env.GetTime(), ver = "3.0.0" }
	end
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	W.UI.RefreshNow()
	w:advance(1)
	local s, ui = W.UI.state.screens.home, W.UI.state
	eq(told(Behind.hits(H, E, r)), "", "nothing is under a portal, nothing lets one through")
	local function crosses(a, b) return a.l < b.l + b.w and b.l < a.r and a.b < b.b + b.h and b.b < a.t end -- (a: a portal's, with its edges)
	for name, over in pairs({ search = s.search, gear = ui.gear, close = ui.close }) do
		ok(over:IsVisible(), "control: " .. name)
		for _, p in ipairs(Behind.portals(H, E, r)) do ok(not crosses(p.seen, H.rect(over)), name .. ": a portal behind it") end
	end
	local light = W.FX.Portal(ui.win, 70, {})
	light:SetPoint("CENTER", ui.win, "TOPRIGHT", -58, -49)
	light:Set({ open = 1, dim = 1 })
	light:SetFrameLevel(ui.gear:GetFrameLevel() + 1)
	local hits
	hits = Behind.hits(H, E, r)
	local over, search = {}, false
	for _, h in ipairs(hits) do
		if h.detail:find("drawn over it", 1, true) then
			over[#over + 1] = h.what
			search = search or h.frame == s.search or E.isAncestor(s.search, h.frame)
		end
	end
	eq(#over, 3, "over the page it is told for the cross, the cog and the search: " .. told(hits))
	ok(search, "the search is one of them: " .. told(hits))
	T.clean(w)
end)

-- every page that uses a portal, as the gallery opens it. A page's caller without a declared screen is named: nobody looks at it.
test("v3 behind: on no declared page does a portal lie over, or shine through, what a player reads or presses", function()
	local exe = os.getenv("LUA") or arg and arg[-1] or "lua5.1"
	local function run(args)
		local cmd = '"' .. exe .. '" "' .. root .. '/tests/v3_home/behind_run.lua" ' .. args .. " 2>&1"
		if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
		local p = assert(io.popen(cmd))
		local text = p:read("*a")
		p:close()
		return text, tonumber(text:match("(%d+) with a portal")), tonumber(text:match("(%d+) finds")), tonumber(text:match("(%d+) broken"))
	end
	local text, with, finds, broken = run("--few 3") -- (three states of each; the whole list: behind_run.lua by itself)
	ok(with and with > 0, "there are portals to look at:\n" .. text)
	eq(finds, 0, text)
	eq(broken, 0, text)
end)
