-- Layout scene for 2.6.4 step 06c: Earnings with the last five thank-yous kept.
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
	local base = screen("earnings")
	if base and type(base.run) == "function" then
		addAfter("earnings", {
			id = "earnings_thanks",
			side = "driver",
			title = "Earnings: recent rider thank-yous",
			run = function(w)
				local dr, d = w.Drive, w.Driver
				if shotStub(w, "Advanced", function() return false end) == false then return "no shot stub (L.PhotoKit)" end
				shotStub(dr, "RecentThanks", function()
					return {
						{ name = "Dan", text = "thanks, you saved my raid." },
						{ name = "Bea", text = "fast summon!" },
					}
				end)
				local r = base.run(w)
				if r ~= true then return r end
				local e = w.UI and w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.earnings
				if e and e.update then e.update() end
				return true
			end,
		})
	end
	return added
end

return X
