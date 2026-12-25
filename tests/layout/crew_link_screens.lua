-- Layout scenes for the 2.9.15 crew words: a Warlock on the Crew page whose own window is in no crew ("not linked yet", Ask again),
-- and the crew offer from somebody on the player's own blocked list. Installed by tests/layout/extra_screens.lua.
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

	add({ id = "crew_notlinked", side = "driver", title = "Your crew: a Warlock whose own window has not said yes",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			return true
		end,
		post = function(w)
			if not w.UI.ShowDrive("crew") then return "no crew screen" end
			local s = w.Driver.ui and w.Driver.ui.subs and w.Driver.ui.subs.crew
			if not s then return "no crew screen" end
			local who
			for _, m in ipairs(w.Drive.Crew() or {}) do
				if not m.me and m.app ~= false and m.here ~= false and not who then who = m.key end
			end
			if not who then return "nobody in the crew has Wuber" end
			if shotStub(w.Drive, "NotLinked", function(k) return k == who end) == false then return "no shot stub (L.PhotoKit)" end
			shotStub(w.Drive, "IsCaptain", function() return true end)
			w.Driver.RefreshNow()
			for _, row in ipairs(s.members and s.members.list or {}) do
				if row:IsShown() and row.person and row.person.key == who then
					if not tostring(row.sub:GetText()):find(w.L["not linked yet"], 1, true) then return "the row says: " .. tostring(row.sub:GetText()) end
					if row.btn.label and row.btn.label:GetText() ~= w.L["Ask again"] then return "the button says: " .. tostring(row.btn.label:GetText()) end
					return true
				end
			end
			return "no row for them"
		end })

	local env = getfenv and getfenv(W.UI.Toast) or _G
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
	return added
end

return X
