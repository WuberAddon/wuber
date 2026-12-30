-- tests/lib/reload_clicks.lua: the buttons of every screen, clicked in a Wuber that a /reload loaded without its new files.
--
-- local Clicks = dofile(T.dir .. "/lib/reload_clicks.lua")(T)
--   Clicks.walk(version, part, dir)     this tree (or a changed copy of it in dir) as a game started with that release loads it, then the
--                                       walk of the "every button works" suite (tests/buttons/lib.lua) over that part of the screens;
--                                       returns what went wrong, as a list of lines, and the walk
--   Clicks.tests(part, ...)             one test per part and packed release that lacks files; "rider3 1/8" is the first eighth of a
--                                       big group's screens
--
-- What this finds: an old file that needs something from a new file when its screen is drawn, when the mouse is over a control and when it
-- is clicked (a Lua error), and a control that is gone or whose click no longer does what tests/buttons/effects.lua says of it. Every
-- finding is looked at in a whole Wuber too: what is the same there is not the /reload's.
-- What it does not: a protected button is never clicked here (the ride tests do that), a control that no screen of the tour shows is not
-- there to click, and a screen of the tour that is not in tests/buttons/ has no row in effects.lua, so on it only errors count.
-- tests/reload/needs_test.lua reads the code of all of those.
return function(T)
local H = T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local Eff = dofile(T.dir .. "/buttons/effects.lua")
local Clicks = { Old = Old }
local TRACE = os.getenv("WUBER_RELOAD_TRACE") == "1"

-- Many screens of the tour change one of Wuber's answers for their shot and take it back after it (L.PhotoKit's stub). That needs a tour
-- under way, and starting the real one would quiet Wuber's senders: so the kit is given an empty tour to note its changes in.
local function startTour(L)
	local get = L.PhotoKit.tour
	local name = debug.getupvalue(get, 1)
	assert(name == "tour", "lab/WuberLab/Photo.lua: L.PhotoKit.tour no longer reads the tour: " .. tostring(name))
	local tour = { gen = 0, saved = {}, seen = {}, list = {}, plan = {}, shots = 0, visited = {}, shot = {}, skipped = {}, missed = {},
		rides = {}, failed = {} }
	-- (the kit holds it too: Lua 5.1's debug.setupvalue does not tell the garbage collector about a value it puts into an upvalue that
	-- was already marked through another function. Without a second holder the tour is now and then freed while the kit uses it.)
	L.PhotoKit.reloadTour = tour
	debug.setupvalue(get, 1, tour)
end

-- (3.0.0) Shots of a page that a new file makes, or of the button to it: while a release lacks that file they are in neither window, before
-- the parts are counted out. The button is absent then (Needs.KNOWN), and the other shots of the crew and the setup draw those pages
-- without it here; tests/buttons/ clicks these ones in a whole Wuber.
local PAGE_OF = { find_clickers = "UI/Driver/FindClickers.lua", crew_find = "UI/Driver/FindClickers.lua", wizard_find_clickers = "UI/Driver/FindClickers.lua",
	wizard_canclick = "UI/Driver/ICanClick.lua", wizard_canclick_first = "UI/Driver/ICanClick.lua", wizard_canclick_off = "UI/Driver/ICanClick.lua" }
local lacks = {} -- the files the release of this walk has not

-- the walk over one part of a group's screens in windows made with these options; its errors as lines with their screen.
-- only = { screens = { [id] = true } or nil, ids = { [control] = true } or nil }: just these screens of the part, and just these controls clicked
local function pass(part, defaults, only)
	local group, k, of = part:match("^(%w+) (%d+)/(%d+)$")
	group, k, of = group or part, tonumber(k or 1), tonumber(of or 1)
	local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
	local ctx
	local p = { group = group, errors = {}, on = {}, up = {}, said = {}, Lib = Lib, hovered = 0 } -- (up: the words of the toasts seen; said: control -> its toast's)
	local newWorld, screens, show, click = Lib.newWorld, Lib.screens, Lib.show, Lib.click
	function p.newWorld()
		local c = newWorld()
		startTour(c.L)
		return c
	end
	function p.screens(c)
		local out, all = {}, {}
		for _, s in ipairs(screens(c)) do if Lib.groupOf(s.id) == group and not lacks[PAGE_OF[s.id] or ""] then all[#all + 1] = s end end
		for i, s in ipairs(all) do if math.ceil(i * of / #all) == k and (not only or only.screens == nil or only.screens[s.id]) then out[#out + 1] = s end end
		return out
	end
	local was, at, on = {}, "the login", nil
	-- what has gone wrong since the last look, under the screen it happened on
	local function look()
		local function add(e)
			e = "a Lua error: " .. (tostring(e):match("[^\n]*"):gsub("%S*/Wuber/", ""))
			p.errors[#p.errors + 1] = { screen = at, id = on, text = e }
		end
		for _, c in ipairs(ctx.w.clients) do
			local log = c.W.errorLog or {}
			for i = (was[c] or 0) + 1, #log do add(tostring(log[i].where) .. ": " .. tostring(log[i].text)) end
			was[c] = #log
			-- (a text that could not be filled: tests/run.lua fails a test for one, and a made-up rider of the tour has some)
			local fell = c.W.Locale and c.W.Locale.fallbacks or {}
			for i = #fell, 1, -1 do add("a text could not be filled: " .. tostring(table.remove(fell, i))) end
		end
		for i = (was.world or 0) + 1, #ctx.w.errors do add(ctx.w.errors[i]) end
		was.world = #ctx.w.errors
	end
	function Lib.newWorld() ctx = p.newWorld() p.ctx = ctx look() return ctx end
	function Lib.screens(c) return p.screens(c) end
	local over = {}
	-- (what a toast said, also one that came with a click)
	local function toasts() for _, t in ipairs(ctx.c.W.UI.ToastFrames()) do p.up[tostring(t.message)] = true end end
	function Lib.show(c, s, view)
		at = s.id
		local good, why = show(c, s, view)
		if good and not p.on[s.id] then
			p.on[s.id] = true
			for _, ctl in ipairs(Lib.controls(c)) do -- the mouse over every control, once
				if not over[ctl.id] and Lib.judgeTaker(c, ctl) then
					over[ctl.id], p.hovered = true, p.hovered + 1
					c.c:moveMouse(ctl.cx, ctl.cy)
				end
			end
			c.c:moveMouse(1, 1)
		end
		look()
		toasts()
		return good, why
	end
	function Lib.click(c, ctl)
		on = ctl.id
		-- (3.0.0) the page after a ride takes no click in its first 0.45 s (UI.Still: it comes by itself), and the tour is there 0.4 s after it opens
		if on:find("@Done.lua", 1, true) then ctx.w:advance(0.1) end
		for _, t in ipairs(c.c.W.UI.ToastFrames()) do
			local f = ctl.f
			while f and f ~= t do f = f:GetParent() end
			if f then p.said[ctl.id] = tostring(t.message) end
		end
		if ctl.id:find("@Toasts.lua", 1, true) and type(ctl.f.message) == "string" then p.said[ctl.id] = ctl.f.message end -- (one that is fading away is on no list)
		local r = click(c, ctl)
		look()
		toasts()
		on = nil
		return r
	end
	H.clientDefaults = defaults
	local good, r = pcall(Lib.pass, group, only and only.ids and setmetatable({}, { __index = function(_, id) return not only.ids[id] end }) or nil)
	H.clientDefaults = nil
	p.good, p.r = good, r
	return p
end

-- what a walk's clicks did that the effects table (made on a whole Wuber) does not say: control -> words, and its screen. A control
-- without a row there is in it with whatever its click did (new = true): only a whole Wuber can say whether that is right.
-- (3.0.0) A field without words is named after its shape, and without Theme/Pictures.lua a pill stands where a whole Wuber has a rounded
-- one: the same control.
local function pillOf(id) return (id:gsub("^%[rounded%]", "[pill]")) end
local function roundedOf(id) return (id:gsub("^%[pill%]", "[rounded]")) end
-- (3.0.0) A look can be chosen only when the window can be glass: without Theme/Pictures.lua, until the restart, Quick setup begins with the
-- themes (UI/QuickSetup.lua) and Settings > This window leaves the looks and "My look" out (UI/Settings/ThemePicker.lua, lookRows). So these
-- are not there then, on these screens only; in a whole Wuber tests/buttons/ clicks them.
-- AFTER_RESTART[file][control] = { [screen] = true }: that control waits for that one file, and only while the release lacks it.
local PICTURES = {}
local AFTER_RESTART = {
	["Theme/Pictures.lua"] = PICTURES,
	-- (UI/Driver/Wizard.lua, offered: the quiet button under the setup's big one; the page is the same without it)
	["UI/Driver/ICanClick.lua"] = { ["I can click <Button> @Wizard.lua"] = { welcome_notlock = true } },
}
for _, look in ipairs({ "The Mix", "Phone", "Glass", "One Piece" }) do
	PICTURES[look .. " <Button> @ThemePicker.lua"] = { living_quick_setup = true, settings_undo_card = true }
end
for _, id in ipairs({ "My look <Button>", "My look <Frame>", "(no label) ThemePicker.lua <EditBox>", "Save <Button>" }) do
	PICTURES[id .. " @ThemePicker.lua"] = { settings_living_glass = true }
end
local function waitsForRestart(p, id, row)
	for _, file in ipairs(p.ctx.c.notLoaded) do
		local on = AFTER_RESTART[file] and AFTER_RESTART[file][id]
		if on and on[row.on] then return true end
	end
	return false
end
local function strange(p)
	local rows, out = Eff.rowsFor(p.group), {}
	for id, c in pairs(p.r.clicks) do
		local row = rows[id] or rows[roundedOf(id)]
		local did = c.changed and "changed something" or "did nothing the player can see"
		if not (row and row.expect) and not c.error then
			out[id] = { screen = c.screen, what = did .. (#c.sends > 0 and " and sent " .. table.concat(c.sends, ", ") or ""), new = true }
		elseif not c.error then
			if (row.expect == "changed") ~= (c.changed == true) then out[id] = { screen = c.screen, what = did }
			elseif (row.sends ~= nil) ~= (#c.sends > 0) then out[id] = { screen = c.screen, what = #c.sends > 0 and "sent " .. table.concat(c.sends, ", ") or "sent nothing" } end
		end
	end
	for id, row in pairs(rows) do
		if row.on and p.on[row.on] and not p.r.seen[id] and not p.r.seen[pillOf(id)] then
			if not waitsForRestart(p, id, row) then out[id] = { screen = row.on, what = "is not there" } end
		elseif row.expect and not row.elsewhere and p.r.seen[id] and not p.r.clicks[id] then
			for _, list in ipairs({ p.r.misses, p.r.covered }) do
				for _, text in ipairs(list) do if text:find(id, 1, true) then out[id] = { screen = p.r.seen[id], what = "could not be clicked: " .. text } end end
			end
		end
	end
	return out
end

function Clicks.walk(version, part, dir)
	local dirs = dir and { Wuber = dir } or nil
	lacks = {}
	for _, file in ipairs(Old.missing(version, dir)) do lacks[file] = true end
	local p = pass(part, { knownFiles = { Wuber = Old.get(version).known }, addonDirs = dirs })
	if not p.good then return { "the walk stopped: " .. tostring(p.r) } end
	local r, bad = p.r, {}
	local want, got = table.concat(Old.missing(version, dir), ", "), table.concat(p.ctx.c.notLoaded, ", ")
	if want ~= got then bad[#bad + 1] = "control: not loaded are [" .. got .. "], and it should be [" .. want .. "]" end
	if r.screens == 0 then bad[#bad + 1] = "no screen of " .. part .. " came up" end
	-- (some screens of the tour need more than this world has, or are not shown again after an earlier screen's click: tried again on their
	-- own, and what does not come up then must fail to come up in a whole Wuber as well)
	if next(r.skippedScreens) then
		local alone = pass(part, { knownFiles = { Wuber = Old.get(version).known }, addonDirs = dirs }, { screens = r.skippedScreens })
		if not alone.good then return { "the walk stopped: " .. tostring(alone.r) } end
		r.skippedScreens, r.screens = alone.r.skippedScreens, r.screens + alone.r.screens
		for _, e in ipairs(alone.errors) do p.errors[#p.errors + 1] = e end
		for id, c in pairs(alone.r.clicks) do r.clicks[id] = r.clicks[id] or c end
	end
	if next(r.skippedScreens) then
		H.clientDefaults = dirs and { addonDirs = dirs } or nil
		local whole = p.newWorld()
		H.clientDefaults = nil
		for _, s in ipairs(p.screens(whole)) do
			if r.skippedScreens[s.id] and p.Lib.show(whole, s) then
				bad[#bad + 1] = "screen " .. s.id .. " came up in a whole Wuber and not here: " .. r.skippedScreens[s.id]
			end
		end
	end
	for _, e in ipairs(r.errors) do bad[#bad + 1] = e end
	local n = 0
	for id, c in pairs(r.clicks) do
		n = n + 1
		if (c.errors or 0) > 0 then bad[#bad + 1] = c.screen .. ": the click on " .. id .. " raised an error" end
	end
	if n == 0 then bad[#bad + 1] = "nothing was clicked" end
	-- Errors, and clicks that did something else than their row says or have none. An error stands unless a whole Wuber raises it too. A
	-- click is played in a whole Wuber, on its own screen without the other clicks. What a click does can hang on the screens and clicks
	-- before it, so one that differs is played again in both windows, once like that and once with every click of these screens, and then
	-- the whole part is: it stands only if the half-new Wuber and the whole one never did the same under the same conditions.
	local half, full = { knownFiles = { Wuber = Old.get(version).known }, addonDirs = dirs }, dirs and { addonDirs = dirs } or nil
	local odd = strange(p)
	for step = 1, 4 do
		if #p.errors == 0 and not next(odd) then break end
		local only = { screens = {}, ids = step < 3 and {} or nil }
		for _, e in ipairs(p.errors) do only.screens[e.screen] = true if only.ids then only.ids[e.id or ""] = true end end
		for id, x in pairs(odd) do only.screens[x.screen or ""] = true if only.ids then only.ids[id] = true end end
		local here = odd
		if next(odd) and step > 1 and step < 4 then
			local again = pass(part, half, only)
			if not again.good then return { "the walk stopped: " .. tostring(again.r) } end
			here = strange(again)
			for id, x in pairs(odd) do
				if x.gone then if again.r.seen[id] then odd[id] = nil else here[id] = x end
				elseif not x.new and not here[id] and (again.r.seen[id] or again.r.clicks[id]) then odd[id] = nil end -- (it does what its row says)
			end
			for _, e in ipairs(again.errors) do p.errors[#p.errors + 1] = e end
		end
		local whole = pass(part, full, step < 4 and only or nil)
		if not whole.good then return { "the walk of a whole Wuber stopped: " .. tostring(whole.r) } end
		local too, same, left = {}, strange(whole), {}
		for _, e in ipairs(whole.errors) do too[e.text] = true end
		for _, e in ipairs(p.errors) do if not too[e.text] then left[#left + 1] = e end end
		p.errors = left
		for id, x in pairs(odd) do
			if x.gone then if not whole.r.seen[id] then odd[id] = nil end
			-- (a toast goes by the clock, so in one of the two windows it may have gone before its turn to be clicked. The same words up in
			-- a whole Wuber, and a click that did no more than take them away: the same toast.)
			elseif x.new and x.what == "changed something" and p.said[id] and whole.up[p.said[id]] then odd[id] = nil
			else
				local twin = same[id] or same[roundedOf(id)] -- (a pill here, a rounded one in a whole Wuber: pillOf above)
				if twin and here[id] and twin.what == here[id].what then odd[id] = nil end
			end
		end
		if step == 1 then -- (a control without a row that a whole Wuber has on these screens and this one has not)
			for id, screen in pairs(whole.r.seen) do
				if p.on[screen] and not p.r.seen[id] and not odd[id] and not Eff.rowsFor(p.group)[id] and not waitsForRestart(p, id, { on = screen }) then odd[id] = { screen = screen, what = "is not there", gone = true } end
			end
		end
		if TRACE then for id, x in pairs(odd) do print(("odd after look %d: %s, %s %s"):format(step, tostring(x.screen), id, x.what)) end end
	end
	for _, e in ipairs(p.errors) do bad[#bad + 1] = e.screen .. ": " .. e.text end
	for id, x in pairs(odd) do bad[#bad + 1] = ("%s: %s %s; in a whole Wuber it is otherwise"):format(tostring(x.screen), id, x.what) end
	table.sort(bad)
	return bad, r, n, p
end

-- (a release that lacks nothing gives the Wuber tests/buttons/ walks, and one that lacks what an older one lacks gives that one's
-- half-loaded Wuber: neither makes a test. Clicks.releases() are those that do.)
function Clicks.releases()
	local out, done = {}, {}
	for _, version in ipairs(Old.versions) do
		local missing = table.concat(Old.missing(version), ", ")
		if missing ~= "" and not done[missing] then done[missing], out[#out + 1] = true, version end
	end
	return out
end
function Clicks.name(version, part)
	return "reload " .. version .. ", the " .. part .. " screens: drawn and clicked without the files that are missing"
end
function Clicks.tests(...)
	for _, version in ipairs(Clicks.releases()) do
		for _, part in ipairs({ ... }) do
			T.test(Clicks.name(version, part), function()
				local cpu = os.clock()
				local bad, r, n, p = Clicks.walk(version, part)
				T.checked() -- (a walk that shows no screen or clicks nothing is a problem in the list)
				if TRACE and r then
					local skipped = 0
					for _ in pairs(r.skippedScreens) do skipped = skipped + 1 end
					print(("%s: %d screens, %d not shown, %d controls clicked, %d under the mouse, %.0f s"):format(part, r.screens, skipped, n, p.hovered, os.clock() - cpu))
				end
				if #bad > 0 then error(#bad .. " problem(s) with " .. table.concat(Old.missing(version), ", ") .. " not loaded:\n  " .. table.concat(bad, "\n  "), 0) end
			end)
		end
	end
end

return Clicks
end
