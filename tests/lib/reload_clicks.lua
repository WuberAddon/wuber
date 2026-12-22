-- tests/lib/reload_clicks.lua: every button of every screen, clicked in a Wuber that a /reload loaded without its new files.
--
-- local Clicks = dofile(T.dir .. "/lib/reload_clicks.lua")(T)
--   Clicks.walk(version, group, dir)    this tree (or a changed copy of it in dir) as a game started with that release loads it, then the
--                                       walk of the "every button works" suite (tests/buttons/lib.lua) over that group of screens;
--                                       returns what went wrong, as a list of lines, and the walk
--   Clicks.tests(group, ...)            one test per group and packed release; "rider3 1/8" is the first eighth of a big group's screens
--
-- What this finds: an old file that needs something from a new file only when its button is clicked. Whether a button does the right
-- thing is the business of tests/buttons/; here a click may do nothing, but it may not raise a Lua error.
return function(T)
local H = T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local Clicks = { Old = Old }

-- the walk over one part of a group's screens in windows made with these options; its errors as lines, by "raised" and "caught"
local function pass(part, defaults)
	local group, k, of = part:match("^(%w+) (%d+)/(%d+)$")
	group, k, of = group or part, tonumber(k or 1), tonumber(of or 1)
	local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)
	local ctx
	local newWorld, screens = Lib.newWorld, Lib.screens
	function Lib.newWorld() ctx = newWorld() return ctx end
	function Lib.screens(c)
		local out, all = {}, {}
		for _, s in ipairs(screens(c)) do if Lib.groupOf(s.id) == group then all[#all + 1] = s end end
		for i, s in ipairs(all) do if math.ceil(i * of / #all) == k then out[#out + 1] = s end end
		return out
	end
	H.clientDefaults = defaults
	local good, r = pcall(Lib.pass, group)
	H.clientDefaults = nil
	local errors = {}
	local function add(e) errors[#errors + 1] = "a Lua error: " .. (tostring(e):match("[^\n]*"):gsub("%S*/Wuber/", "")) end
	if good then
		for _, c in ipairs(ctx.w.clients) do
			for _, e in ipairs(c.W.errorLog or {}) do add(tostring(e.where) .. ": " .. tostring(e.text)) end
		end
		for _, e in ipairs(ctx.w.errors) do add(e) end
	end
	return { good = good, r = r, ctx = ctx, group = group, errors = errors, Lib = Lib, newWorld = newWorld, screens = screens }
end

function Clicks.walk(version, part, dir)
	local p = pass(part, { knownFiles = { Wuber = Old.get(version).known }, addonDirs = dir and { Wuber = dir } or nil })
	if not p.good then return { "the walk stopped: " .. tostring(p.r) } end
	local r, ctx, group, bad = p.r, p.ctx, p.group, {}
	local want, got = table.concat(Old.missing(version, dir), ", "), table.concat(ctx.c.notLoaded, ", ")
	if want ~= got then bad[#bad + 1] = "control: not loaded are [" .. got .. "], and it should be [" .. want .. "]" end
	if r.screens == 0 and not next(r.skippedScreens) then bad[#bad + 1] = "no screen of " .. part .. " came up" end
	-- (some screens of the tour need more than this world has: they must fail to come up in a whole Wuber as well)
	if next(r.skippedScreens) then
		local whole = p.newWorld()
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
	if n == 0 and r.screens > 0 and group ~= "floats" then -- (the pop-ups' own buttons are in the walk's list of other groups)
		bad[#bad + 1] = "nothing was clicked"
	end
	if #p.errors > 0 then
		-- (the tour's made-up riders and drivers can raise an error of their own: one that a whole Wuber raises on the same walk too
		-- is not the /reload's, and tests/buttons/ is where it belongs)
		local too = {}
		for _, e in ipairs(pass(part, dir and { addonDirs = { Wuber = dir } } or nil).errors) do too[e] = true end
		for _, e in ipairs(p.errors) do if not too[e] then bad[#bad + 1] = e end end
	end
	return bad, r, n
end

-- (a release that lacks nothing gives the Wuber tests/buttons/ walks; one that lacks what an older one lacks gives the same
-- half-loaded Wuber: its test says so and checks it)
function Clicks.tests(...)
	local done = {}
	for _, version in ipairs(Old.versions) do
		local missing = table.concat(Old.missing(version), ", ")
		local same = done[missing]
		for _, group in ipairs({ ... }) do
			if missing == "" or same then
				local why = missing == "" and "nothing is missing, tests/buttons/ walks this Wuber" or "the same files are missing as from " .. same
				T.test("reload " .. version .. ", clicks on the " .. group .. " screens: " .. why, function()
					T.eq(table.concat(Old.missing(version), ", "), missing, "the missing files")
				end)
			else
				T.test("reload " .. version .. ", clicks on the " .. group .. " screens: no button needs a file that is missing", function()
					local bad = Clicks.walk(version, group)
					if #bad > 0 then error(#bad .. " problem(s) with " .. missing .. " not loaded:\n  " .. table.concat(bad, "\n  "), 0) end
				end)
			end
		end
		done[missing] = done[missing] or version
	end
end

return Clicks
end
