-- tests/lib/restricted.lua: the functions the client's documentation marks HasRestrictions (tests/fixtures/restricted-api.lua).
-- Addon code that calls one outside a click gets what the game gives: ADDON_ACTION_FORBIDDEN(addon, "UNKNOWN()"), nothing done and
-- no error (so a pcall sees nothing); here also a violation that stays on the world, which fails the test (H.forbiddenLeft).
-- The documentation does not say which restriction a function has. The strict reading is taken for all of them: only in a click.
-- A function with a rule of its own in the fake game is on the fixture's own list and is left alone.
-- An event counts as outside the click even when the fake game sends it while the button is still going down: in the game the
-- cast's events come from the server, later.
-- Loaded by tests/harness.lua: assert(loadfile(...))()(H, the fixture); R.api(api, client) once per client.
return function(H, LIST)
	local R = { LIST = LIST }
	R.MARK = " outside a click: the client restricts it (tests/fixtures/restricted-api.lua)"

	-- the addon whose code is running, or nil for the test's and the fake game's own calls
	local function addonNow()
		for level = 3, 40 do
			local info = debug.getinfo(level, "S")
			if not info then return nil end
			local src = info.source or ""
			for name, dir in pairs(H.ADDONS) do
				if src:find(dir, 1, true) then return name end
			end
		end
	end

	-- true: refused (the event is sent, the violation written)
	local function refused(client, what)
		local w = client.world
		local ev = client.firing
		if w.hardware == client and (not ev or ev:find("^GLOBAL_MOUSE_")) then return false end
		local addon = addonNow()
		if not addon then return false end
		w.violations[#w.violations + 1] = client.player.name .. ": " .. what .. "()" .. R.MARK
		client:fire("ADDON_ACTION_FORBIDDEN", addon, "UNKNOWN()")
		return true
	end

	local function guard(client, holder, key, what)
		local orig = rawget(holder, key)
		if orig ~= nil and type(orig) ~= "function" then return end
		holder[key] = function(...)
			if refused(client, what) then return nil end
			if orig then return orig(...) end
		end
	end

	function R.api(api, client)
		for _, name in ipairs(R.LIST.globals) do guard(client, api, name, name) end
		for _, full in ipairs(R.LIST.namespaced) do
			local ns, fn = full:match("^(.-)%.(.+)$")
			-- a namespace the fake game does not have stays away (restricted_test.lua: Wuber names none of those)
			if not R.LIST.own[full] and type(rawget(api, ns)) == "table" then guard(client, api[ns], fn, full) end
		end
		-- the old global of the same function, while the fake game still has it (H.GONE takes the others away)
		for _, name in ipairs({ "PromoteToLeader", "PromoteToAssistant" }) do
			if type(rawget(api, name)) == "function" then guard(client, api, name, name) end
		end
	end
	return R
end
