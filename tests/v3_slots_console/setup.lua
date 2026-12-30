-- tests/v3_slots_console/setup.lua: a driver on the Drive tab for the tests of UI.Driver.State, UI.Driver.Console and UI.Driver.Raid.
-- Buttons are found the way a player finds them: by the words on them, or by the slot they carry (tests/lib/player.lua). No test in this
-- folder reads a field of today's drawing, so each stands before and after the new one.
--
-- local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
--   X.console(o)       a Warlock with two friends who click the portal, on the Drive tab -> S (below). o: open, simple, saved, spot, names
--   X.drawn(data, o)   the page drawn from made-up data (scene.lua), no real crew or rider -> S; S:draw(data) draws other data in the same window.
--                      o: wide, locale, class, hd (a full HD screen, with X.real)
--   X.today(name, mark, body)   a safety test the old screen fails at one check (tests/lib/known_red.lua): green while it does, red as soon as
--                      the new screen holds it: then the mark comes off
--   X.view(mod, name, body)     a test of a module's Mod.Data. While the module has none it waits (a known red), by itself a plain test after
return function(T)
	local H, ok, eq = T.H, T.ok, T.eq
	local declare = T.test -- (the tests are in the files that load this one)
	local X = {}
	X.P = dofile(T.dir .. "/lib/player.lua")(T)
	X.R = dofile(T.dir .. "/oldnew/lib.lua")(T)
	X.O = dofile(T.dir .. "/lib/overlays.lua")
	X.scene = assert(loadfile("tests/v3_slots_console/scene.lua"))()
	X.today = dofile(T.dir .. "/lib/known_red.lua")(T)
	local P, R = X.P, X.R

	local FILES = { ["UI.Driver.State"] = "UI/Driver/State.lua", ["UI.Driver.Console"] = "UI/Driver/Console.lua", ["UI.Driver.Raid"] = "UI/Driver/Raid.lua" }
	function X.hasData(mod)
		local text = T.readFile(H.ADDONS.Wuber .. "/" .. FILES[mod]) or error("no file for " .. mod)
		return text:find("\nfunction Mod.Data", 1, true) ~= nil
	end
	function X.view(mod, name, body)
		if X.hasData(mod) then return declare(name, body) end
		X.today(name, { fails = mod .. " has no Mod.Data yet", turns = "with the new drawing of " .. FILES[mod] }, function()
			body()
			error("a test of Mod.Data that never asked for it", 0)
		end)
	end
	-- the module's answer to a view, or the reason to wait
	function X.data(c, mod, arg)
		local M = c.W.Mod(mod)
		if type(M.Data) ~= "function" then error(mod .. " has no Mod.Data yet", 0) end
		return M.Data(arg)
	end

	local S = {}
	S.__index = S

	-- runs fn with the shipped fonts' own letter widths on a full HD screen (X.drawn's o.hd), so that words wrap as in the game
	local HD = { w = 768 * 1920 / 1080, h = 768 } -- the game's units on it at UI scale 1, as the gallery draws
	function X.real(fn)
		local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
		local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
		H.textMetrics = TL
		TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / HD.h, "round", "round", 1
		if TL.resetCache then TL.resetCache() end
		TL.LF.installCaseModel()
		local good, err = pcall(fn)
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
		if not good then error(err, 0) end
	end

	-- the word on a drawn button, without colours
	function X.word(b) return b and P.plain(b.label and b.label:GetText() or b:GetText() or "") or nil end

	-- the driver's row of buttons: today's words in this window's language
	function S:button(english, area)
		return P.button(self.d, area and self.W.LC(area, english) or self.W.L[english])
	end
	function S:open() return self:button("Open", "button") end
	-- (3.0.0: the state is said once: by the big button, "Closed", "Open · waiting for riders", or else by the line over it)
	function S:says(word)
		local big = self.env.WuberDriveButton
		local title = big and H.visible(big) and P.plain(big.title:GetText() or "") or ""
		local on = title == word or title:sub(1, #word + 2) == word .. " \194" or title:sub(1, #word + 1) == word .. ":"
		local strip = self.D.ui.console.status.word
		local line = H.visible(strip) and P.plain(strip:GetText() or "") == word
		return (on or line) and not (on and line)
	end
	function S:close() return self:button("Stop driving") end
	function S:need(b, what) return b or error(what .. " is not on the screen (" .. T.list(self.d:visibleTexts()) .. ")", 2) end

	-- what a player and the server can see of the driver, as one line: the same line before and after means a click did nothing
	function S:state()
		local w, d, DR = self.w, self.d, self.DR
		local g = d.player.group
		return ("open %s, paused %s, last ride %s, group %d, public lines %d, whispers %d, group lines %d, blocked %d, ritual %s"):format(
			tostring(DR.IsOpen()), tostring(DR.IsPaused()), tostring(DR.LastRide() and true or false), g and #g.members or 0, self:posts(), #w.whispers,
			#(w.groupPosts or {}), self:blocked(), tostring(w.rituals and w.rituals[d.player.name] and w.rituals[d.player.name].target.name))
	end
	function S:blocked()
		local n = 0
		for _ in pairs(self.DR.db.blocklist or {}) do n = n + 1 end
		return n
	end
	-- the lines in a channel, in /say and in /yell so far (the game's own list holds party and raid lines too)
	local function publicLines(w)
		local out = {}
		for _, p in ipairs(w.chatPosts or {}) do
			if p.kind ~= "PARTY" and p.kind ~= "RAID" then out[#out + 1] = p.text end
		end
		return out
	end
	function X.posts(w) return #publicLines(w) end
	function S:posts() return X.posts(self.w) end
	-- runs fn; the public lines it made, one text
	function S:posted(fn)
		local n = self:posts()
		fn()
		local out, all = {}, publicLines(self.w)
		for i = n + 1, #all do out[#out + 1] = all[i] end
		return table.concat(out, "\n"), #out
	end
	function S:redraw(wait)
		self.W.Driver.RefreshNow()
		self.w:advance(wait or 0.3)
	end
	function S:toasts(fn)
		local said, UI, was = {}, self.W.UI, self.W.UI.Toast
		UI.Toast = function(text, ...)
			said[#said + 1] = P.plain(text)
			return was(text, ...)
		end
		local good, err = pcall(fn)
		UI.Toast = was
		if not good then error(err, 0) end
		return table.concat(said, " | ")
	end
	-- two clicks as fast as a hand does them, where the button is now. The second goes to whatever lies there then.
	function S:twice(b, gap)
		local r = H.rect(b)
		local x, y = r.l + r.w / 2, r.b + r.h / 2
		self.d:clickAt(x, y)
		self.w:advance(gap or 0.12)
		self.d:clickAt(x, y)
	end
	-- the game's lock came first, the invisible buttons lie where they were: a fight that starts under the mouse
	function S:stuckFight()
		self.d.player.combat = true
		self.d:fire("PLAYER_REGEN_DISABLED")
	end
	function S:done(o)
		eq(#self.w.violations, 0, "nothing blocked by the game: " .. T.list(self.w.violations))
		T.clean(self.w, o)
	end

	-- the big button lies on its place and takes the click there
	function S:big() return self.d.env.WuberDriveButton end
	function S:slot() return self.W.UI.DriveSlot() end
	function S:docked(when)
		local slot = self:slot()
		ok(slot and H.visible(slot), when .. ": the big button has its place")
		local all, got = X.O.reach(self.d, slot, self:big())
		ok(all == X.O.ALL and got == all, ("%s: the big button takes the click at %d of %d points of its place"):format(when, got, all))
	end

	-- the same hands for a driver who is no X.console: s = X.hands({ w =, d =, ... })
	function X.hands(s)
		local W = s.d.W
		s.W, s.D, s.DR, s.UI, s.env = W, W.Driver, W.Drive, W.UI, s.d.env
		return setmetatable(s, S)
	end
	function X.bare(o)
		o = o or {}
		local w = T.newWorld()
		local d = R.driver(w, o.name, { spot = o.spot or "Undercity", saved = o.saved })
		T.settle(w)
		local s = X.hands({ w = w, d = d })
		d.crewRule = o.crewRule -- (the fake game leaves "no Open without a crew" out unless a test asks for it)
		d.W.db.coach, d.W.db.sizeAsked = true, true
		d.W.Char().frontDoor = true
		if o.simple then d.W.SetAdvanced(false) end
		return s
	end
	-- the window narrow or wide, chosen by the player with the fold button on each page (so that button is there in both)
	function X.width(c, wide)
		local pages = {}
		if not wide then for p in pairs(c.W.Mod("UI.Fold").PAGES) do pages[p] = "closed" end end
		c.W.db.fold = { v = 1, pages = pages, narrow = false }
	end
	function X.drawn(data, o)
		o = o or {}
		local w = T.newWorld()
		local d = w:addClient("Pip Rider", { spot = "Undercity", class = o.class or "WARLOCK", locale = o.locale, languageOn = o.locale ~= nil or nil, shards = 14,
			screenW = o.hd and HD.w or nil, screenH = o.hd and HD.h or nil, physW = o.hd and 1920 or nil, physH = o.hd and 1080 or nil })
		T.settle(w)
		d.wide = o.wide or nil
		local s = X.hands({ w = w, d = d })
		d.W.db.coach, d.W.db.sizeAsked = true, true
		d.W.Char().frontDoor = true
		X.width(d, o.wide)
		if o.hd then
			d.W.db.scale = 1
			s.UI.ApplyScale()
		end
		s.g = { W = d.W, UI = d.W.UI, w = w, c = d, env = d.env, data = data, wait = function(secs) w:advance(secs) end }
		X.scene.data(s.g)
		s.UI.Toggle(true)
		w:advance(2)
		X.scene.open(s.g)
		return s
	end
	function S:draw(data)
		self.g.data = data
		X.scene.data(self.g)
		self:redraw(0.6)
	end
	-- the crew of clickers in the group
	function S:crew()
		for _, n in ipairs(self.d.clickers) do self.DR.AddPlainHelper(n) end
		self.w:group({ self.d.player.name, unpack(self.d.clickers) })
		self.w:advance(1)
	end
	function X.console(o)
		o = o or {}
		local s = X.bare(o)
		s:crew()
		if o.open then ok(s.DR.SetOpen(true) ~= false, "control: the driver could not open") s.w:advance(3) end
		T.openDrive(s.d)
		s.UI.ShowDrive("console")
		s.w:advance(1.5)
		return s
	end
	-- riders on the driver's list and in the group, each with a window of their own
	function S:riders(...)
		local out = {}
		for i, name in ipairs({ ... }) do
			out[i] = R.rider(self.w, name)
		end
		T.settle(self.w)
		for i, name in ipairs({ ... }) do
			R.knows(self.w, out[i], self.d.player.name)
			R.request(self.w, out[i], self.d.player.name)
			R.reach(self.w, out[i], "ingroup")
		end
		self.w:advance(1)
		return unpack(out)
	end
	function S:row(name) return R.row(self.d, name) end

	-- players without a window of their own, in the driver's group
	function S:guests(...)
		local names = { self.d.player.name, unpack(self.d.clickers) }
		for _, n in ipairs({ ... }) do
			self.w:addBot(n, { spot = self.d.player.zone and nil or "Orgrimmar", class = "MAGE" })
			names[#names + 1] = n
		end
		self.w:group(names)
		self.w:advance(1)
	end
	function S:inGroup(name)
		local g = self.d.player.group
		for _, n in ipairs(g and g.members or {}) do if n == name then return true end end
		return false
	end
	function S:blockedName(name) return (self.DR.db.blocklist or {})[X.R.key(name)] ~= nil end

	-- The warnings about a scroll, as the engine writes them down (Drive/ScrollHop.lua). kind: "casting" "hopped" "autokick" "early"
	function S:warn(kind, name)
		local DR, key = self.DR, X.R.key(name)
		if kind == "early" then
			self.order = (self.order or 100) + 1
			DR.customers[key] = { name = name, key = key, class = "MAGE", state = "joined", at = self.env.GetTime(), order = self.order, source = "whisper",
				price = 5000, arrivedWithoutSummon = true, tries = 0, paid = 0 }
		else
			DR.scrollAbuse[key] = { key = key, name = name, at = self.env.GetTime(), hopFeeDue = 5000, kickPending = kind == "casting",
				status = kind == "hopped" and "hopped with a scroll" or "casting scroll" }
		end
	end
	-- the drawn button that kicks: the one its slot names, else the one that says so
	function S:kick()
		local on = self.UI.SlotButtons().kick
		if on then return on end
		for _, b in ipairs(self:buttons("Kick & Block")) do return b end
	end
	-- every button on show whose words begin with these (English key), from the top of the screen down
	function S:buttons(english)
		local out, want = {}, self.W.L[english]
		for _, f in ipairs(self.d.widgets) do
			local st = H.state[f]
			if st.otype == "Button" and type(f.label) == "table" and f.label.GetText and H.visible(f) and P.plain(f.label:GetText()):sub(1, #want) == want then out[#out + 1] = f end
		end
		table.sort(out, function(a, b) return H.rect(a).b > H.rect(b).b end)
		return out
	end
	function S:middle(b)
		local r = H.rect(b)
		return r.l + r.w / 2, r.b + r.h / 2
	end
	return X
end
