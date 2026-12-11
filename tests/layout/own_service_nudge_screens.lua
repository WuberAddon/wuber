-- Layout scene for 2.6.4 step 05e: "You know the job. Start your own service?" nudge on the Drive welcome card.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local DR, D = W.Drive, W.Driver
	if not (type(DR) == "table" and type(D) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local function addAfter(base, s)
		local _, at = screen(base)
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, s)
		added[#added + 1] = s.id
	end
	local base = screen("console_closed")
	if base and type(base.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "welcome_own_service_nudge",
			side = "driver",
			title = "Drive welcome card: 25-click Warlock nudge (You know the job. Start your own service?)",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(w, "IsWarlock", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(w, "Advanced", function() return false end)
				shotStub(w, "ClickTotal", function() return 25 end)
				shotStub(dr, "IsOpen", function() return false end)
				shotStub(dr, "Crew", function() return {} end)
				if type(d.CrewCount) == "function" then shotStub(d, "CrewCount", function() return 0 end) end
				if type(dr.Mode) == "function" then shotStub(dr, "Mode", function() return "sell" end) end
				shotStub(dr, "Stats", function() return { rides = 0, copper = 0, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end)
				local ch = type(w.Char) == "function" and w.Char()
				if type(ch) == "table" then
					shotStub(ch, "wizard", false)
					shotStub(ch, "welcomed", false)
					shotStub(ch, "drive", false)
					shotStub(ch, "rank", nil)
					shotStub(ch, "ownServiceNudged", false)
				end
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				local v = type(d.ui) == "table" and d.ui.welcome
				if not (v and v.IsVisible and v:IsVisible()) then return "welcome card did not show" end
				if not (v.nudge and v.nudge.IsVisible and v.nudge:IsVisible()) then return "own-service nudge did not show" end
				return true
			end,
		}
		added[#added + 1] = "welcome_own_service_nudge"
	end
	return added
end

return X
