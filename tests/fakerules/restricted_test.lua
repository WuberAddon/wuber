-- The fake game's rule for the functions the client's documentation marks HasRestrictions (tests/lib/restricted.lua,
-- tests/fixtures/restricted-api.lua): addon code may call one from a click only; anywhere else the game's event
-- ADDON_ACTION_FORBIDDEN(addon, "UNKNOWN()") comes, nothing happens, no error is raised and the test fails.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local R = H.clickOnly

-- code run as Wuber's own (the fake game knows an addon by its file)
local function asWuber(c, code)
	local chunk = assert(loadstring(code, "@" .. H.ADDONS.Wuber .. "/Drive/Probe.lua"))
	setfenv(chunk, c.env)
	return chunk
end

local function world()
	local w = T.newWorld({ clubs = true })
	local c = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	local seen = {}
	local f = c.env.CreateFrame("Frame")
	f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
	f:SetScript("OnEvent", function(_, _, addon, fn) seen[#seen + 1] = tostring(addon) .. " " .. tostring(fn) end)
	return w, c, seen
end

local function surface()
	local S = dofile(T.dir .. "/surface/apisurface.lua")
	local globals, namespaced = {}, {}
	for name, f in pairs(S.globals) do
		if f.hr and not f.so and not f.p then globals[#globals + 1] = name end
	end
	for ns, fns in pairs(S.ns) do
		for name, f in pairs(fns) do
			if type(f) == "table" and f.hr and not f.so and not f.p then namespaced[#namespaced + 1] = ns .. "." .. name end
		end
	end
	table.sort(globals)
	table.sort(namespaced)
	return globals, namespaced
end

test("restricted: the list is the client's own, name for name", function()
	local globals, namespaced = surface()
	ok(#globals > 0 and #namespaced > 0, "the surface has them")
	eq(table.concat(R.LIST.globals, "\n"), table.concat(globals, "\n"), "globals (a new client build: write the list again)")
	eq(table.concat(R.LIST.namespaced, "\n"), table.concat(namespaced, "\n"), "C_ functions")
	local known = {}
	for _, n in ipairs(namespaced) do known[n] = true end
	for n in pairs(R.LIST.own) do ok(known[n], n .. ": a rule of its own, and on the list") end
end)

test("restricted: every one of them, called by Wuber outside a click, is refused with the event and no error", function()
	local w, c, seen = world()
	local tried, not_there = 0, {}
	local function try(full, fn)
		if type(fn) ~= "function" then not_there[#not_there + 1] = full return end
		if R.LIST.own[full] then return end
		tried = tried + 1
		local okc, res = asWuber(c, "return pcall(" .. full .. ", 'player', 1)")()
		eq(okc, true, full .. ": no error, a pcall sees nothing")
		eq(res, nil, full .. ": no answer")
		eq(#seen, tried, full .. ": the game's box")
		ok(w.violations[#w.violations]:find(full .. "()", 1, true), full .. " is named: " .. tostring(w.violations[#w.violations]))
	end
	for _, name in ipairs(R.LIST.globals) do
		eq(type(c.env[name]), "function", name .. " is there")
		try(name, c.env[name])
	end
	for _, full in ipairs(R.LIST.namespaced) do
		local ns, fn = full:match("^(.-)%.(.+)$")
		try(full, type(c.env[ns]) == "table" and c.env[ns][fn] or nil)
	end
	ok(tried > #R.LIST.globals, "the C_ ones of the fake game's namespaces too: " .. tried)
	eq(seen[1], "Wuber UNKNOWN()", "the game names the addon, never the function")
	eq(#w.violations, tried, "a broken rule each")
	w.violations = {}
end)

test("restricted: a swallowed refusal still fails its test; the test's own calls and a click are fine", function()
	local inner
	local passed, why = T.runOne(function()
		local w, c = world()
		inner = w
		asWuber(c, "pcall(SetRaidTarget, 'player', 1)")()
	end)
	eq(passed, false, "the test fails although the addon swallowed it")
	ok(tostring(why):find("SetRaidTarget() outside a click", 1, true), "and says why: " .. tostring(why))
	inner.violations = {}

	local w, c, seen = world()
	c.env.SetRaidTarget("player", 1) -- the test's own call: the player, or the game's own window
	eq(#seen, 0, "a call that is not an addon's")
	local b = c.env.CreateFrame("Button", nil, c.env.UIParent)
	b:SetSize(40, 40)
	b:SetPoint("CENTER")
	b:SetScript("OnClick", asWuber(c, "SetRaidTarget('player', 1)"))
	c:clickOn(b)
	eq(#seen, 0, "from a click")
	-- an event the click brings about is not the click: the game sends it later, from the server
	local f = c.env.CreateFrame("Frame")
	f:RegisterEvent("UNIT_SPELLCAST_START")
	f:SetScript("OnEvent", asWuber(c, "SetRaidTarget('player', 1)"))
	b:SetScript("OnClick", function() c:fire("UNIT_SPELLCAST_START", "player", "cast-1", 698) end)
	c:clickOn(b)
	eq(#seen, 1, "from the cast's event, while the button goes down: " .. list(seen))
	eq(#w.violations, 1)
	w.violations = {}
	T.clean(w)
end)

test("restricted: each one Wuber names is answered by the fake game, so a call from an event cannot stay unseen", function()
	local _, c = world()
	local names, missing, named = {}, {}, {}
	for _, n in ipairs(R.LIST.globals) do names[#names + 1] = { name = n } end
	for _, n in ipairs(R.LIST.namespaced) do names[#names + 1] = { name = n:match("%.(.+)$"), full = n } end
	local full = {}
	for _, n in ipairs(names) do full[n.name] = n.full or n.name end
	for _, rel in ipairs(H.tocFiles("Wuber")) do
		if rel:find("%.lua$") and not rel:find("Locales", 1, true) then
			local f = assert(io.open(H.ADDONS.Wuber .. "/" .. rel, "rb"))
			local src = f:read("*a")
			f:close()
			for _, hit in ipairs(T.CHECK.scanForbidden(src, names)) do
				local what = full[hit.name]
				local ns, fn = what:match("^(.-)%.(.+)$")
				-- a plain word (Cancel, SetTab ...) is a call of that function only next to its namespace
				if not ns or src:find("%f[%w_]" .. ns .. "%f[^%w_]") then
					named[what] = true
					local v = ns and type(c.env[ns]) == "table" and c.env[ns][fn] or not ns and c.env[what]
					if type(v) ~= "function" then missing[what .. " (" .. rel .. ":" .. hit.line .. ")"] = true end
				end
			end
		end
	end
	ok(named["C_PartyInfo.PromoteToLeader"], "the scan finds the ones that are there")
	local out = {}
	for k in pairs(missing) do out[#out + 1] = k end
	table.sort(out)
	eq(table.concat(out, "\n"), "", "add these to the fake game (tests/harness.lua or a file in tests/lib)")
	eq(named.SetRaidTarget, nil, "SetRaidTarget is not named in Wuber at all")
end)
