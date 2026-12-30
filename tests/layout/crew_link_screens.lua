-- Layout scenes for the crew's words of 2.9.15 and 3.0.0: a Warlock on the Crew page whose own window is in no crew ("not linked yet",
-- Ask again) with what to look at when nobody answers, one who gives no answer at all (Add anyway), the crew offer from somebody on the
-- player's own blocked list, the same question as a row on each page, and an old crew whose captain is away. Named in
-- tests/v3_crew/tour.lua; the Lab's rows for them are in lab/WuberLab/AutoLayout2.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table" and type(DR.NotLinked) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "crew" then base = s end end
	if not (base and type(base.run) == "function") then return added end
	local function add(s)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = s
		added[#added + 1] = s.id
	end

	local env = getfenv and getfenv(W.UI.Toast) or _G
	local LONG = "Wilhelmina Thunderstrike"
	local function now() return env.GetTime() end
	-- a Warlock on the list who is not linked, asked with this state: the row's words and the word of its button beside Remove
	local function member(id, title, state, words, button)
		add({ id = id, side = "driver", title = title, run = base.run, post = function(w)
			if not w.UI.ShowDrive("crew") then return "no crew screen" end
			local s = w.Driver.ui and w.Driver.ui.subs and w.Driver.ui.subs.crew
			if not s then return "no crew screen" end
			local who
			for _, m in ipairs(w.Drive.Crew() or {}) do
				if not m.me and m.app ~= false and m.here ~= false and not who then who = m.key end
			end
			if not who then return "nobody in the crew has Wuber" end
			if shotStub(w.Drive, "Unlinked", function(k) return k == who end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.Drive, "IsCaptain", function() return true end)
			shotStub(w.Drive, "NoWord", function(k) return k == who and state == "noapp" end)
			shotStub(w.Drive, "NotLinked", function(k) return k == who end) -- (nothing is known of their shards)
			shotStub(w.Drive, "offers", { [who] = { name = LONG, at = now() - 30, state = state, late = true } })
			w.Driver.RefreshNow()
			for _, row in ipairs(s.members and s.members.list or {}) do
				if row:IsShown() and row.person and row.person.key == who then
					if not tostring(row.sub:GetText()):find(words(w), 1, true) then return "the row says: " .. tostring(row.sub:GetText()) end
					if not (row.again and row.again:IsShown() and row.btn and row.btn:IsShown()) then return "the row lacks a button" end
					if row.again.label:GetText() ~= w.L[button] then return "the button says: " .. tostring(row.again.label:GetText()) end
					if not tostring(s.intro:GetText()):find(w.L["No answer? The question waits on their Drive tab. Not there? Look under Blocked, and under Blocked drivers in Settings."], 1, true) then return "nothing about the answer that does not come" end
					return true
				end
			end
			return "no row for them"
		end })
	end
	member("crew_notlinked", "Your crew: a Warlock whose own window has not said yes", "waiting", function(w) return w.L["not linked yet"] end, "Ask again")
	member("crew_silent", "Your crew: one on the list who gives no answer, with Add anyway and Remove", "noapp", function(w)
		return w.Lf("No answer? Press %s.", w.L["Add anyway"])
	end, "Add anyway")

	local function hideOffer()
		local f = env.WuberCrewOffer
		if type(f) == "table" and type(f.Hide) == "function" then f.from = nil f:Hide() end
	end
	local function clear(w) -- the card alone: no window, no big button under it
		if w.UI.IsShown and w.UI.IsShown() then w.UI.Toggle(false) end
		for _, f in ipairs({ w.UI.state.win or false, w.UI.state.phone or false }) do if f then f:Hide() end end
		for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini", "WuberDriveFrame", "WuberInFlight", "WuberNewsCard", "WuberBell" }) do
			local f = env[name]
			if type(f) == "table" and type(f.Hide) == "function" then f:Hide() end
		end
	end
	add({ id = "crew_offer_blocked", side = "driver", noWin = true, wait = 0.5,
		title = "The crew offer of somebody on the player's own blocked list",
		run = function(w)
			if shotStub(w.Drive, "BlockEntry", function() return { reason = "you left without paying last time", at = "1" } end) == false then
				return "no shot stub (L.PhotoKit)"
			end
			if w.db and w.db.drive and w.db.drive.button then shotStub(w.db.drive.button, "shown", false) end
			clear(w)
			return true
		end,
		post = function(w)
			clear(w)
			if not w.UI.CrewOffer("Wilhelmina Thunderstrike", "") then return "no offer card" end
			return true
		end,
		afterShot = hideOffer, hide = hideOffer })

	-- the question as a row, over each page that shows it (the longest name; the others of the scene as they are)
	local function row(id, of, side, unfold, title, find)
		local from
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == of then from = s end end
		if not from then return end
		add({ id = id, side = side, unfold = unfold, title = title, run = function(w)
			local r = from.run(w)
			if r ~= true then return r end
			local key = w.Key(LONG)
			if shotStub(w.Drive, "pendingOffers", { [key] = { name = LONG, service = "", at = now() } }) == false then return "no shot stub (L.PhotoKit)" end
			if w.Driver.RefreshNow then w.Driver.RefreshNow() end
			w.UI.Refresh(true)
			return true
		end, post = function(w)
			local r = from.post and from.post(w)
			if type(r) == "string" then return r end
			local f = find(w)
			if not (f and f:IsVisible()) then return "no row with the question" end
			return true
		end })
	end
	local function onHome(w)
		local h = w.UI.state.screens.home
		return h.parts.crewask and h.parts.crewask:IsVisible() and h.parts.crewask or h.shelf and h.shelf.crewask
	end
	row("home_crew_ask", "home", "rider", true, "Rider home: a captain asks this player into their crew", onHome)
	row("where_crew_ask", "where_to_foryou", "rider", nil, "Where to?: a captain asks this player into their crew", onHome)
	row("wizard_crew_ask", "wizard_notlock", "driver", nil, "The setup: another captain asks this player into their crew", function(w)
		local v = w.Driver.ui.subs.wizard
		return v and v.ask
	end)
	row("console_crew_ask", "console_closed", "driver", true, "Driver console: another captain asks this player into their crew", function(w)
		return w.Driver.ui.console.crewAsk
	end)
	local closed
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_closed" then closed = s end end
	if closed then
		add({ id = "console_crew_old", side = "driver", title = "Driver console: in an old crew whose captain is not here", run = function(w)
			local r = closed.run(w)
			if r ~= true then return r end
			if shotStub(w.Drive, "Readiness", function()
				return { { ok = false, text = w.Lf("You're in %s's crew", LONG), fix = { label = w.L["Leave this crew"], run = function() end } } }
			end) == false then return "no shot stub (L.PhotoKit)" end
			w.Driver.RefreshNow()
			return true
		end })
	end
	return added
end

return X
