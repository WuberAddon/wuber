-- tests/v3_slots_console/reload_test.lua: /reload while driving. The page says again what the engine does, nothing is posted by it, and with two
-- Warlocks at work no rider is summoned by both. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local P, R = X.P, X.R
local DAN, EVE = "Dan Miller", "Eve Moss"

-- the /reload of one window; the Drive tab is up again after it -> the new window's hands
local function reload(s, name)
	local w = s.w
	w:reload(w:player(name).client)
	w:advance(4)
	local d = w:player(name).client
	d.clickers = s.d.clickers
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1.5)
	return X.hands({ w = w, d = d })
end
local function title(c) return P.plain(c.env.WuberDriveButton.title:GetText() or "") end
local function target(w, c)
	local r = w.rituals and w.rituals[c.player.name]
	return r and r.target and r.target.name or nil
end

test("slots-console: a /reload gives back the same page: closed, open, paused, last ride; no advert goes out by it", function()
	for _, want in ipairs({
		{ "closed", function() end, "Closed", "Open" },
		{ "open", function(s) s.DR.SetOpen(true) end, "Open", "Stop driving" },
		{ "paused", function(s) s.DR.SetOpen(true) s.DR.SetPaused(true) end, "Paused", "Resume" },
	}) do
		local s = X.console()
		want[2](s)
		s.w:advance(2)
		local open, paused = s.DR.IsOpen(), s.DR.IsPaused()
		local posts = s:posts()
		s = reload(s, s.d.player.name)
		eq(s.DR.IsOpen(), open, want[1] .. ": open or not")
		eq(s.DR.IsPaused(), paused, want[1] .. ": paused or not")
		ok(s:says(want[3]), want[1] .. ": the page says " .. want[3])
		ok(want[4] == "Open" and s:open() or s:button(want[4]), want[1] .. ": the button " .. want[4])
		eq(s:posts() - posts, 0, want[1] .. ": public lines")
		s:docked(want[1])
		s:done()
	end
end)

-- a captain and a second Warlock at one place with two clickers, two riders in the group; both Drive tabs up
local function crew(o)
	local w = T.newWorld()
	local cs = R.crew(w, { R.DRIVER, R.SECOND }, { R.CLICK1, R.CLICK2 }, { extra = { caster = "-" }, spot = "Undercity" })
	local r1, r2 = R.rider(w, DAN), R.rider(w, EVE)
	T.settle(w)
	for _, r in ipairs({ r1, r2 }) do
		R.knows(w, r, R.DRIVER)
		R.request(w, r, R.DRIVER)
		w:advance(1)
		w:answerConvert(cs[1], true)
		R.reach(w, r, "ingroup")
	end
	for _, c in ipairs({ cs[1], cs[2] }) do
		c.W.db.coach, c.W.db.sizeAsked = true, true
		c.clickers = { R.CLICK1, R.CLICK2 }
		T.openDrive(c)
		c.W.UI.ShowDrive("console")
	end
	w:advance(1.5)
	return X.hands({ w = w, d = cs[1] }), cs
end
-- a click on the big button of this window when it says Summon; the rider of the cast, or nil within the time
local function summon(w, c, limit)
	local stop = w.time + (limit or 40)
	while w.time < stop do
		local words = title(c)
		if words:find("^Summon ") and not words:find("sent to") then
			c:clickOn(c.W.UI.DriveSlot())
			w:advance(0.3)
			local who = target(w, c)
			if who then
				ok(words:find(who:match("^%S+"), 1, true), c.player.name .. ": the words named " .. who .. ": " .. words)
				return who
			end
		end
		w:advance(0.5)
	end
end

for _, who in ipairs({ "the captain", "the second Warlock" }) do
	test("slots-console: " .. who .. " reloads while both Warlocks summon: the rider the other one casts on is not cast on again", function()
		local s = crew()
		local w = s.w
		local cap, second = w:player(R.DRIVER).client, w:player(R.SECOND).client
		local first = summon(w, cap)
		ok(first, "control: the captain casts")
		w:advance(1.5)
		R.portal(w, R.CLICK1, R.CLICK2)
		w:advance(2)
		local other = summon(w, second)
		ok(other and other ~= first, "control: the second Warlock casts on the other rider: " .. tostring(other))
		local back = who == "the captain" and R.DRIVER or R.SECOND
		reload(s, back)
		local c = w:player(back).client
		local still = who == "the captain" and other or first
		-- half a minute of clicks on whatever the button offers
		local casts = 0
		for _ = 1, 30 do
			local words = title(c)
			if words:find("^Summon ") and not words:find("sent to") then
				c:clickOn(c.W.UI.DriveSlot())
				w:advance(0.3)
				local t = target(w, c)
				if t then
					casts = casts + 1
					local held = target(w, w:player(who == "the captain" and R.SECOND or R.DRIVER).client)
					ok(t ~= held, "two Warlocks cast on " .. tostring(t) .. " at once")
				end
			end
			w:advance(0.7)
		end
		eq(c.W.Drive.IsOpen(), true, "still open")
		ok(c.W.Drive.customers[R.key(DAN)] and c.W.Drive.customers[R.key(EVE)], "both riders are listed again")
		ok(still ~= nil, "control: the other cast")
		s = X.hands({ w = w, d = c })
		s:done()
	end)
end
