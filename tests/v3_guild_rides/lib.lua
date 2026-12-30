-- tests/v3_guild_rides/lib.lua: the scenes for the tests of this folder: Ana (a Warlock who drives), her guild member Dan (with Wuber or
-- without), and Bea (the crew's second Warlock). The fare is an odd one, so that wherever it is named to Dan it is this ride's.
return function(T)
	local H, ok, eq = T.H, T.ok, T.eq
	local G = { LOCK = "Ana Smith", DAN = "Dan Moss", BEA = "Bea Jones", EVE = "Eve Hall", HOME = "Undercity", FAR = "Orgrimmar",
		OURS = "Night Shift", OTHER = "Day Shift", FARE = 33700, VER = "3.0.0" }

	function G.key(name) return (name:lower():gsub("[%s%-]+", " ")) end
	local key = G.key

	-- the game's guild roster of client c as it is before the game has loaded it, or (names) with other names in it; s.load brings it
	function G.roster(s, c, names)
		local n, info = c.env.GetNumGuildMembers, c.env.GetGuildRosterInfo
		if names then
			c.env.GetNumGuildMembers = function() return #names, #names, #names end -- stub: the roster's names
			c.env.GetGuildRosterInfo = function(i) if names[i] then return names[i], "Member", 2, 60, "Mage", G.FAR, "", "", true end end
		else
			c.env.GetNumGuildMembers = function() return 0, 0, 0 end -- stub: not loaded yet
			local real = c.env.GetGuildInfo
			c.env.GetGuildInfo = function(unit) if unit == "player" then return real(unit) end end -- stub: nor does it know the riders' guild
		end
		s.load = function()
			c.env.GetNumGuildMembers, c.env.GetGuildRosterInfo = n, info
			c:fire("GUILD_ROSTER_UPDATE", false)
			s.w:advance(1)
		end
	end

	-- o.wuber: Dan runs Wuber (o.dirs: another Wuber's folder); o.guild: Dan's guild (default Ana's, false: none); o.set: the setting;
	-- o.roster "late"; o.opts: more settings; o.driver: Ana's Wuber's folder; o.locale: Ana's language; o.version: what Ana's Wuber says
	-- it is (default 3.0.0, from which on riders are promised a ride on the house; a released folder says its own); o.testBuild: Ana's
	-- Wuber is a test install of that version
	function G.scene(o)
		o = o or {}
		local w = H.NewWorld({})
		local d = w:addClient(G.LOCK, { spot = G.HOME, class = "WARLOCK", shards = 10, addonDirs = o.driver, locale = o.locale, languageOn = o.locale and true or nil,
			version = o.version or not o.driver and G.VER or nil })
		d.testBuild = o.testBuild
		d.W.Char().frontDoor = true
		w:player(G.LOCK).guild = G.OURS
		local r
		if o.wuber then
			r = w:addClient(G.DAN, { spot = G.FAR, class = o.class or "MAGE", money = 1000000, addonDirs = o.dirs, version = not o.dirs and G.VER or nil })
			r.W.Char().frontDoor = true
		else
			w:addBot(G.DAN, { spot = G.FAR, class = o.class or "MAGE", acceptsInvites = true, money = 1000000 })
		end
		if o.guild == nil then w:player(G.DAN).guild = G.OURS elseif o.guild then w:player(G.DAN).guild = o.guild end
		w:advance(15)
		local s = { w = w, d = d, r = r, DR = d.W.Drive }
		if o.roster == "late" then G.roster(s, d) end
		if o.set ~= false then s.DR.SetOpt("guildHouse", true) end
		for k, v in pairs(o.opts or {}) do s.DR.SetOpt(k, v) end
		d.W.Char().price = G.FARE
		s.DR.SetOpen(true)
		w:advance(8)
		return s
	end

	function G.row(s, name) return s.DR.customers[key(name or G.DAN)] end

	-- into Ana's group by a whisper, or by the request in Wuber
	function G.join(s, text)
		if s.r then
			ok(s.r.W.RequestRide(key(G.LOCK)), "requested")
			s.w:advance(6)
			if not s.r.W.InGroup() and s.w:player(G.DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		else
			s.w:botWhisper(G.DAN, s.d, text or "summon pls")
			s.w:advance(6)
		end
		local c = G.row(s)
		eq(c and c.state, "joined", "on the list and in the group")
		return c
	end

	function G.cast(s, name)
		name = name or G.DAN
		s.DR.Do("CAST", name)
		s.DR.Do("END", name, "1")
		s.w:advance(3)
		eq(G.row(s, name).state, "waiting", name .. " has the summon window")
	end

	function G.land(s, name)
		name = name or G.DAN
		s.w:move(name, G.HOME)
		s.w:advance(6)
		eq(G.row(s, name) and G.row(s, name).state, "arrived", name .. " landed")
	end

	function G.ride(s, text)
		local c = G.join(s, text)
		G.cast(s)
		G.land(s)
		return c
	end

	function G.leave(s, name, secs)
		local p = s.w:player(name or G.DAN)
		if p.trade then s.w:tradeCancel(p) s.w:advance(0.2) end
		s.w:leave(p.name)
		s.w:advance(secs or 15)
	end

	function G.blocked(s, name) return s.DR.BlockEntry(key(name or G.DAN)) end

	-- the kinds of whispers that Ana owes this player, as one text
	function G.owed(s, name)
		local out = {}
		for _, p in ipairs(s.DR.Pending()) do if key(p.c.name) == key(name or G.DAN) then out[#out + 1] = p.kind end end
		table.sort(out)
		return table.concat(out, " ")
	end

	function G.lines(s, name)
		local out = {}
		for _, line in ipairs(s.d.W.db.drive.log.rides or {}) do
			if tostring(line):find("," .. (name or G.DAN) .. ",", 1, true) then out[#out + 1] = line end
		end
		return out
	end

	-- nobody asks Dan for gold, and nothing is held against him
	function G.free(s, what)
		eq(s.w.tradeOpens or 0, 0, what .. ": no trade is opened")
		for _, kind in ipairs({ "pay", "short", "mailpay" }) do ok(not G.owed(s):find(kind, 1, true), what .. ": no whisper about gold (" .. kind .. ")") end
		G.clean(s, what)
	end
	function G.clean(s, what)
		eq(G.blocked(s), nil, what .. ": not blocked")
		eq(s.DR.MailRecord(G.DAN), nil, what .. ": not on the list of riders who owe")
		eq(#s.DR.LeftUnpaidList(), 0, what .. ": no \"left after the summon\" row")
		eq(s.DR.owing[key(G.DAN)], nil, what .. ": nothing left to decide")
	end

	-- a text that names gold: the fare, or any sum
	function G.names(text) return text:find("%d+g") ~= nil and not text:find("%f[%d]0g") or text:find("%d+s%f[%A]") ~= nil end

	return G
end
