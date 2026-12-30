-- Layout scene for 3.0.0: the Drive tab of a Warlock without a crew is the setup itself, one page with one gold button.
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
			id = "start_page",
			side = "driver",
			title = "Drive tab, a Warlock without a crew: the start page and its one button",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(w, "IsWarlock", function() return true end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(w, "Advanced", function() return false end)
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
				end
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				local v = type(d.ui) == "table" and d.ui.setup
				if not (v and v.IsVisible and v:IsVisible()) then return "the start page did not show" end
				return true
			end,
		}
		added[#added + 1] = "start_page"
	end
	return added
end

return X
