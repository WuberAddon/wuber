-- Layout scene for 2.6.4 step 06a: Trophy shelf with the Driving medals row.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W.UI) == "table" and type(W.UI.OpenShelf) == "function") then return added end
	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local base = screen("trips")
	if base and type(base.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
			id = "sheet_trophy_driving",
			side = "rider",
			title = "Trophy shelf: Driving medals row",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if type(w.UI.OpenShelf) == "function" then
					local sh, _, heads = w.UI.OpenShelf(), nil, nil
					if type(w.UI.ShelfFrame) == "function" then sh, _, heads = w.UI.ShelfFrame() end
					if sh and sh.scroll and type(heads) == "table" then
						for _, h in ipairs(heads) do
							if h.group == "driving" and h:IsShown() then
								local _, _, _, _, yOfs = h:GetPoint(1)
								if type(yOfs) == "number" then sh.scroll:ScrollTo(math.max(0, -yOfs - 6), true) end
								break
							end
						end
					end
				end
				return true
			end,
		}
		added[#added + 1] = "sheet_trophy_driving"
	end
	return added
end

return X
