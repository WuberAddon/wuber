-- p242 group H (H24-14): folded Home, empty state (no driver listed), with your bounty's row above it: the stack (the
-- round icon, the title, the line, the bell, "Ask for a summon", "Why?", the OpenMap line) never reaches "Ping drivers".
-- Cause (proven with and without the hunt's bounty step, J2-F122/F123): the bounty row takes 82 of the list's 238, so
-- the empty state has 152; only the OpenMap line checked the room, so the icon stayed and "Why?" sat inside Ping drivers.
-- Promise swept: no usual place, the usual place the same as the bounty's, another usual place (the bell stays: the
-- state scrolls), a searched zone, folded and unfolded; the words are never shortened (the title and line read the same).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: Home's parts by their old names)

-- the layout checker's engine (tools/layout-check.lua) on each state: no problem in Home's own words
local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

local STACK = { "title", "line", "more" } -- (3.0.0: the portal is as large as the words leave it room; the main button stands in the foot)

-- a rider on Home with nobody online; opts.usual: W.Usual's place; opts.pin: a bounty pinned for it; opts.search after
local function setup(opts)
	opts = opts or {}
	local untag = E.tag({ Wuber = H.ADDONS.Wuber })
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = opts.sw or 1920, screenH = opts.sh or 1080,
		saved = { Wuber = { coach = true, tipsOn = false, newsSeen = "9.9.9" } } }) -- (the first-open tips read: they are not the
		-- question, and a card over the page hides it from the layout checker)
	w:advance(15)
	local W, UI = c.W, c.W.UI
	if opts.usual then W.Usual = function() return { dest = opts.usual } end end
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = (not opts.wide) and { v = 1, pages = {}, narrow = true } or nil
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	if opts.pin then
		UI.SetSearch(opts.pin)
		w:advance(1)
		ok(UI.PinBounty(opts.pin, 5000), "the bounty for " .. opts.pin .. " is pinned")
		UI.SetSearch("")
		w:advance(1)
	end
	if opts.search then
		UI.SetSearch(opts.search)
		w:advance(1)
	end
	UI.Refresh(true)
	w:advance(1)
	untag()
	return w, c, W, UI
end

local function rect(f)
	local l, b, wd, ht = f:GetRect()
	return { l = l or 0, b = b or 0, w = wd or 0, h = ht or 0, t = (b or 0) + (ht or 0) }
end

-- what the layout checker says about Home's own pieces: Home.lua's, and your bounty's row, which Confirm.lua draws
local function homeProblems(c)
	local bad = {}
	for _, p2 in ipairs(E.check(c) or {}) do
		local key = tostring(p2.key or "") .. " " .. tostring(p2.what or "") .. " " .. tostring(p2.detail or "")
		-- (the sheet lies over the map by design: allowed in tests/layout/allow.lua)
		if (key:find("Home.lua", 1, true) or key:find("Confirm.lua", 1, true)) and not key:find("HomeMap.lua:%d+ canvas") and not key:find("(Effects.lua) light", 1, true) then bad[#bad + 1] = tostring(p2.kind) .. ": " .. key end
	end
	return bad
end

-- every shown part of the stack starts inside the list, nothing overlaps, and Tell me when a driver opens + More are reachable
local function stackClear(c, label)
	local UI = c.W.UI
	local s = UI.state.screens.home
	local e = parts(c.env)(s)
	ok(H.visible(e.page), label .. ": the empty state shows")
	ok(H.visible(e.watch), label .. ": Tell me when a driver opens shows")
	ok(H.visible(e.more), label .. ": More shows")
	local wRect = rect(e.watch)
	local clip = rect(s.clip)
	local maxS = tonumber(UI.state.scrollMax) or 0
	local seen = 0
	for _, k in ipairs(STACK) do
		local f = e[k]
		if f and f:IsVisible() then
			seen = seen + 1
			local r = rect(f)
			ok(r.t <= clip.t + 0.5, ("%s: %s starts inside the list (%.1f over its top)"):format(label, k, r.t - clip.t))
		end
	end
	-- the layout checker: nothing of Home's overlaps, lies under a box or is cut
	local bad = homeProblems(c)
	eq(#bad, 0, label .. ": layout problems in Home: " .. table.concat(bad, " | "))
	ok(seen >= 3, label .. ": the title, main button and More are there (" .. seen .. ")")
	-- Tell me when a driver opens is always there, under the list, and the list's end is reachable
	ok(wRect.t <= clip.b + 0.5 and wRect.b >= rect(s.frame:GetParent()).b - 0.5, label .. ": the main button stands between the list and the page's end")
	local low = rect(e.more)
	ok(low.b >= clip.b - maxS - 0.5, ("%s: More is reachable (%.1f below the view, scroll %.1f)"):format(label, clip.b - low.b, maxS))
	return s, e
end

test("p242 H: H24-14: folded Home, nobody online, your bounty's row up: the stack ends above Ping drivers (J2-F122/F123)", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar" })
	local s, e = stackClear(c, "bounty up")
	ok(H.visible(s.parts.bounty), "the bounty row shows")
	eq(e.title:GetText(), "No drivers online", "the title reads the same")
	local portal = s.parts.empty.portal
	ok(not portal:IsVisible() or portal:GetHeight() <= s.parts.empty.spot:GetHeight(), "the portal keeps to the room the words leave it")
	T.clean(w)
end)

test("p242 H: H24-14: the same at a smaller screen and a large UI scale", function()
	local w, c = setup({ pin = "Orgrimmar", sw = 1365, sh = 768 })
	stackClear(c, "1365x768")
	T.clean(w)
end)

test("p242 H: H24-14: unfolded Home with your bounty's row up: the stack ends above Ping drivers", function()
	local w, c = setup({ pin = "Orgrimmar", wide = true })
	stackClear(c, "unfolded")
	T.clean(w)
end)

test("p242 H: H24-14: your usual place is the bounty's place: main button stays and stack stays clean", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar", usual = "Orgrimmar" })
	local s, e = stackClear(c, "usual = bounty")
	ok(e.watch:IsVisible(), "main Tell me when a driver opens button stays visible")
	T.clean(w)
end)

test("p242 H: H24-14: your usual place is another place: the main button is for any driver, there too, and the empty state scrolls cleanly", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar", usual = "Thunder Bluff" })
	local s, e = stackClear(c, "usual elsewhere")
	ok(e.watch:IsVisible(), "the main bell shows")
	-- (3.0.0) for any driver, one to the usual place among them
	eq(s.data.main.arg, W.WATCH_ANY, "the bell watches for any driver")
	ok(W.WatchFits({ dest = "Thunder Bluff" }, W.WATCH_ANY), "and so for one to the usual place")
	T.clean(w)
end)

test("p242 H: H24-14: a searched place with your bounty up elsewhere: the stack stays clean", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar", search = "Durotar" })
	stackClear(c, "search Durotar")
	T.clean(w)
end)

-- the same empty state reached without the bounty step, as before: the words stay clean
test("p242 H: H24-14 guard: nobody online and no bounty: the stack stays clean", function()
	local w, c, W, UI = setup({})
	local s, e = stackClear(c, "no bounty")
	eq(e.title:GetText(), "No drivers online", "the title reads the same")
	T.clean(w)
end)

-- the bounty taken down (the hunt's last step): back to the whole list's room
test("p242 H: H24-14 guard: after the bounty is taken down the stack stays clean", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar", usual = "Thunder Bluff" })
	UI.CancelBounty()
	w:advance(1)
	local s, e = stackClear(c, "taken down")
	ok(not H.visible(s.parts.bounty), "the bounty row is gone")
	T.clean(w)
end)

test("p242 H: H24-14 guard: the check sees your bounty's row: its words over its button are a problem", function()
	local w, c, W, UI = setup({ pin = "Orgrimmar" })
	eq(#homeProblems(c), 0, "the row as it is")
	local row = UI.state.screens.home.parts.bounty
	row.title:ClearAllPoints()
	row.title:SetPoint("LEFT", row.controls[1].frame, "LEFT", 0, 0)
	ok(table.concat(homeProblems(c), " | "):find('under: [^|]* title "You asked for[^|]* under [^|]*"Remove"'), "words over the button: " .. table.concat(homeProblems(c), " | "))
	T.clean(w)
end)
