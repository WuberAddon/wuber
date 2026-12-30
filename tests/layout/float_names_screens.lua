-- Layout scenes for the names behind Skip and Gift ride (3.0.0, D.ShowNames in UI/Driver/Mini.lua): the floating console with the tour's
-- own riders, two of them possible for each of the two buttons, and the list open beside the button. Installed by v3_mini/tour.lua.
-- The Lab's Auto check has its own copy of each in AutoLayout2.lua (same ids and titles).
local X = {}

function X.install(L, W)
	local added = {}
	local base, at
	for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == "float_open" then base, at = s, i end end
	if not (base and type(W.Driver) == "table" and type(W.Driver.ShowNames) == "function") then return added end
	local dan
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "float_summon" then dan = s end end -- (this one has the demo's queue)
	if not dan then return added end
	local function list(w)
		local G = getfenv(w.Mod) -- (the fake game runs each client in its own environment)
		return type(G) == "table" and G.WuberNames or nil
	end
	local function shut(w)
		local f = list(w)
		if f then f:Hide() end
	end
	for i, sc in ipairs({ { "float_names_gift", "gift", "Floating console: the names behind Gift ride" }, { "float_names_skip", "skip", "Floating console: the names behind Skip" } }) do
		table.insert(L.PHOTO_SCREENS, at + i, { id = sc[1], side = "driver", title = sc[3], wait = dan.wait, maxWait = dan.maxWait, ready = dan.ready,
			run = function(w)
				shut(w)
				return dan.run(w)
			end,
			post = function(w)
				local r = dan.post(w)
				if r ~= true then return r end
				shut(w)
				w.Drive.Button.Place() -- (the window has only just gone: the big button takes its own place first, as it has long done when a driver clicks)
				w.Driver.UpdateMini()
				w.Driver.ShowNames(sc[2], "mini")
				local f = list(w)
				return f and f:IsShown() and true or "the list of names is not open"
			end,
			afterShot = shut, hide = dan.hide })
		added[#added + 1] = sc[1]
	end
	return added
end

return X
