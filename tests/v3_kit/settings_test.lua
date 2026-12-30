-- An update to version 3 keeps what a player had set: the settings are made by the released copy itself (2.8.2, 2.9.0, 2.9.9), through its
-- own functions, saved as the game saves them at a logout, and read by this tree at the next login. Nothing is typed in by hand here.
-- Every saved value is compared, not only the ones named: what this tree may change is in CHANGED, with its reason.
-- Loaded by tests/run.lua with its helper table T. Without the release tags: SKIP.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
if not T.HAVE_UI then return end
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local ME, FRIEND, LOCK, CLICK, RUDE = "Ana Smith", "Ben Stone", "Cal Brown", "Dee Helper", "Rude Person"
local PRICE = 23500

-- what the game's saved file keeps: tables, numbers, words, true and false; a function or a frame would be lost
local function disk(v, at)
	local kind = type(v)
	if kind == "table" then
		local out = {}
		for k, x in pairs(v) do out[disk(k, at)] = disk(x, tostring(at) .. "." .. tostring(k)) end
		return out
	end
	ok(kind == "nil" or kind == "number" or kind == "string" or kind == "boolean", "saved as a " .. kind .. ": " .. tostring(at))
	return v
end

local function login(w, saved, dir)
	if dir and not H.ADDONS["Wuber (" .. dir .. ")"] then H.ADDONS["Wuber (" .. dir .. ")"] = dir end
	local c = T.driver(w, ME, { addonDirs = dir and { Wuber = dir } or nil, saved = saved and { Wuber = saved } or nil, shards = 20, simple = true })
	w:advance(20)
	eq(#w.errors, 0, "no Lua error: " .. tostring(w.errors[1]))
	return c
end
local function world() return T.newWorld({ seed = 5 }) end

-- the part of the window that a player drags it by, and where the window stands on the screen: its left and its upper edge, in pixels
local function bar(c)
	local win = c.env.WuberFrame
	for _, f in ipairs(c.frames) do
		if f:GetScript("OnDragStart") and H.visible(f) then
			local p = f
			while p and p ~= win do p = p:GetParent() end
			if p then return f end
		end
	end
	error("nothing to drag the window by", 2)
end
local function stands(c)
	local win = c.env.WuberFrame
	local s = win:GetEffectiveScale()
	return math.floor(win:GetLeft() * s + 0.5), math.floor(win:GetTop() * s + 0.5)
end

-- the player sets everything the way that version lets them
local PLACES = { "Ratchet", "Undercity" }
local function setUp(w, c, price)
	local W, DR, T3 = c.W, c.W.Drive, c.W.Theme
	local ch = W.Char()
	ch.wizard = true
	W.db.coach, W.db.sizeAsked = true, true
	DR.SetPrice(price)
	ch.service = "Ana Rides"
	DR.SetDest("Ratchet", "the harbour")
	W.ToggleFav(W.Key(FRIEND))
	for _, p in ipairs(PLACES) do W.ToggleWatch(p) end
	DR.SetCrewMember(LOCK, "lock", true)
	DR.SetCrewMember(CLICK, "helper", true)
	DR.Blacklist(RUDE, "rude")
	DR.SetOpt("autoTrade", false)
	T3.SetTheme("fel")
	if T3.SetGlass then T3.SetGlass(35) end
	W.db.sound, W.db.tipPct, W.db.minimapAngle, W.db.bookMaxGold, W.db.autoLeave, W.db.thankText = false, 20, 140, 7, false, "Cheers, {driver}!"
	W.SetAdvanced(true)
	if W.UI.SetSize then ok(W.UI.SetSize("small"), "a small window") end
	W.UI.Toggle(true)
	w:advance(3)
	c:drag(bar(c), 180, -70) -- (with the mouse, by its upper edge)
	w:advance(2)
	c.stood = { stands(c) }
	W.UI.Toggle(false)
	w:advance(2)
	return c
end

-- [path] = why this tree may change it; one with from and to: only that very change, and only while the file has not had it (once says so)
local CHANGED = {
	["drive.opts.kickNow"] = { from = false, to = true, once = "removeV" }, -- "Remove riders": the old default, "When full", is "At once"
	["drive.opts.inviteCap"] = true, -- twelve invites a minute: 8 was the default before, and no page ever offered another number
	keepFreeSince = "a clock of the session that ended (Net/Base.lua): no setting, every login takes it out",
}

-- every saved value of old that new does not have the same
local function mayChange(path, was, now, old)
	if now == nil and path:find("^chars%.[^%.]+%.shiftMinutes$") then return true end -- (3.0.2: the shift timer is gone, its minutes are cleared)
	local rule = CHANGED[path]
	if type(rule) ~= "table" then return rule ~= nil end
	return was == rule.from and now == rule.to and old.drive[rule.once] == nil
end
local function differ(old, new, at, out, top)
	top = top or old
	for k, v in pairs(old) do
		local path = at == "" and tostring(k) or at .. "." .. tostring(k)
		local x = type(new) == "table" and new[k]
		if type(v) == "table" then differ(v, x, path, out, top)
		elseif x ~= v and not mayChange(path, v, x, top) then out[#out + 1] = path .. ": " .. tostring(v) .. " -> " .. tostring(x) end
	end
	return out
end

-- what the player set, asked the way the screens ask
local function holds(w, c, who)
	local W, DR = c.W, c.W.Drive
	local ch = W.Char()
	eq(ch.price, PRICE, who .. ": the price")
	eq(ch.service, "Ana Rides", who .. ": the name riders see")
	eq(ch.dest, "Ratchet", who .. ": where the driver summons to")
	eq(ch.destWords, "the harbour", who .. ": its other name")
	eq(W.IsFav(W.Key(FRIEND)), true, who .. ": the favourite driver")
	for _, p in ipairs(PLACES) do eq(W.IsWatched(p), true, who .. ": the place " .. p) end
	local crew = {}
	for _, m in ipairs(ch.crew) do crew[#crew + 1] = m.name .. " " .. m.role end
	eq(table.concat(crew, ", "), LOCK .. " lock, " .. CLICK .. " helper", who .. ": the crew, in its order")
	eq(DR.Opt("autoTrade"), false, who .. ": a switch of the Drive page")
	eq(W.Theme.ThemeId(), "fel", who .. ": the colours")
	eq(W.Advanced(), true, who .. ": Advanced")
	eq(W.db.tipPct, 20, who .. ": the tip")
	eq(W.db.thankText, "Cheers, {driver}!", who .. ": the thank-you")
	eq(#w.errors, 0, who .. ": no Lua error: " .. tostring(w.errors[1]))
end
local function pages(w, c)
	local UI = c.W.UI
	if not UI.IsShown() then UI.Toggle(true) end
	w:advance(3)
	for _, tab in ipairs({ "Ride", "Trips", "Drive" }) do UI.SelectTab(tab) w:advance(1) end
	UI.Show("settings") w:advance(1)
	UI.SelectTab("Ride") w:advance(1)
end

for _, ver in ipairs({ "2.8.2", "2.9.0", "2.9.9" }) do
	test("v3 kit settings: what a player set in " .. ver .. " is there after the update", function()
		local dir, why = release("v" .. ver)
		if not dir then print("SKIP v3 kit settings " .. ver .. ": " .. tostring(why)) return end
		local w = world()
		local c = setUp(w, login(w, nil, dir), PRICE)
		eq(c.W.VERSION, ver, "setup: the released copy runs")
		holds(w, c, ver)
		local saved = disk(w:logout(c).Wuber, "WuberDB")
		ok(type(saved.pos) == "table", "setup: the window's place is saved")
		-- (a window of before 2.9.0 was drawn 15% larger unless a size was picked: where 2.9.9 puts it is right)
		local stood = c.stood
		if ver == "2.8.2" then
			local w9 = world()
			local c9 = login(w9, disk(saved), (assert(release("v2.9.9"))))
			c9.W.UI.Toggle(true) w9:advance(3)
			stood = { stands(c9) }
		end
		local w3 = world()
		local n = login(w3, disk(saved))
		eq(T.list(differ(saved, n.W.db, "", {}), "\n"), "", "every saved value is the same")
		holds(w3, n, "now")
		n.W.UI.Toggle(true) w3:advance(3)
		eq(T.list({ stands(n) }), T.list(stood), "the window stands where it stood")
		pages(w3, n)
		holds(w3, n, "after the pages")
		n = w3:reload(n) w3:advance(20)
		holds(w3, n, "after a /reload")
		-- (the one value that moves over: what the player picks from now on stays, at the next login too)
		eq(saved.drive.opts.kickNow, false, "setup: " .. ver .. " saved the old default")
		eq(n.W.Drive.opts().kickNow, true, "a thanked rider leaves at once now")
		ok(n.W.UI.Act(n.W.Mod("UI.Settings.Pages"), "set", { id = "drive.kickAfter", value = "full" }) ~= false, "the player picks When full")
		local picked = disk(w3:logout(n).Wuber, "WuberDB")
		w3 = world()
		n = login(w3, picked)
		eq(n.W.Drive.opts().kickNow, false, "and has it at the next login")
		eq(n.W.Drive.opts().kickAfter, true, "not Off")
		holds(w3, n, "at the next login")
		-- and back again: the release reads what version 3 saved
		if ver == "2.9.9" then
			n.W.Theme.SetLook("slab")
			local kept = disk(w3:logout(n).Wuber, "WuberDB")
			local w2 = world()
			local back = login(w2, disk(kept), dir)
			eq(back.W.VERSION, ver, "the released copy runs again")
			eq(T.list(differ(kept, back.W.db, "", {}), "\n"), "", "going back loses nothing")
			holds(w2, back, "back in " .. ver)
			pages(w2, back)
			eq(#w2.errors, 0, "no Lua error: " .. tostring(w2.errors[1]))
		end

	end)
end
