-- Layout scene for 2.6.4 step 02a: Your first shift (five ticks on the Ready card and console).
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
	local base = screen("console_closed")
	if base and type(base.run) == "function" then
		local _, at = screen("console_closed")
		table.insert(L.PHOTO_SCREENS, (at or #L.PHOTO_SCREENS) + 1, {
			id = "console_first_shift",
			side = "driver",
			title = "Driver console: Your first shift (five ticks)",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local dr, d = w.Drive, w.Driver
				if shotStub(dr, "Readiness", function() return {} end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "FirstShiftTicks", function()
					return {
						{ id = "crew",       label = w.L["Crew"],            done = true },
						{ id = "pricePlace", label = w.L["Price and place"], done = true },
						{ id = "open",       label = w.L["Open"],            done = true },
						{ id = "firstRider", label = w.L["First rider"],     done = false },
						{ id = "firstFare",  label = w.L["First fare"],      done = false },
					}
				end)
				if type(d.RefreshNow) == "function" then d.RefreshNow() elseif type(d.Refresh) == "function" then d.Refresh(true) end
				return true
			end,
		})
		added[#added + 1] = "console_first_shift"
	end
	return added
end

return X
