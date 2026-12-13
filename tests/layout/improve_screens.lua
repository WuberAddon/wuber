-- Layout scene for 2.6.5 step 09b: /wuber improve copy sheet (improve_sheet) over Help.
-- Installed by tests/layout/extra_screens.lua so it works alone (--screen improve_sheet) and in a sweep.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "help_bug" then base = s break end end
	local okb, Bug = pcall(function() return W.UI and W.UI.Bug end)
	if not (base and type(base.run) == "function" and okb and type(Bug) == "table" and type(Bug.OpenImprove) == "function") then
		return added
	end
	local savedOops, hadOops
	local function restoreOops(w)
		local drive = type(w) == "table" and type(w.db) == "table" and w.db.drive or nil
		if hadOops ~= nil and type(drive) == "table" then
			if hadOops then drive.oops = savedOops else drive.oops = nil end
		end
		hadOops, savedOops = nil, nil
	end
	local function closeImprove(w)
		local B = type(w) == "table" and type(w.UI) == "table" and w.UI.Bug
		if type(B) == "table" and type(B.CloseImprove) == "function" then pcall(B.CloseImprove, true) end
		if type(B) == "table" and type(B.CloseNetReport) == "function" then pcall(B.CloseNetReport, true) end
		restoreOops(w)
	end
	if type(L.PhotoReset) == "function" then
		local prevReset = L.PhotoReset
		L.PhotoReset = function(w, ...)
			closeImprove(w)
			return prevReset(w, ...)
		end
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "improve_sheet",
		side = base.side,
		unfold = base.unfold,
		title = "Requests Wuber was unsure about copy sheet over Help",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			if w.UI and type(w.UI.CloseHelp) == "function" then pcall(w.UI.CloseHelp, true) end
			if w.UI and type(w.UI.CloseSettings) == "function" then pcall(w.UI.CloseSettings, true) end
			if w.UI and type(w.UI.OpenHelp) == "function" then w.UI.OpenHelp("home") end
			if w.UI and type(w.UI.ScrollHelp) == "function" then w.UI.ScrollHelp(-60) end
			local drive = type(w.db) == "table" and w.db.drive or nil
			if type(drive) == "table" then
				hadOops = drive.oops ~= nil
				savedOops = drive.oops
				drive.oops = {
					players = {},
					lines = {},
					log = {},
					unsure = {
						["any lock in kargath? need a lift"] = 1,
						["hey <name> got shards for booty bay?"] = 2,
						["lf summon tanaris will tip well"] = 3,
					},
				}
			end
			local B = w.UI and w.UI.Bug
			if type(B) ~= "table" or type(B.OpenImprove) ~= "function" then
				restoreOops(w)
				return "W.UI.Bug.OpenImprove is missing"
			end
			B.OpenImprove()
			return true
		end,
		hide = function()
			local B = W.UI and W.UI.Bug
			if type(B) == "table" and type(B.CloseImprove) == "function" then pcall(B.CloseImprove, true) end
			restoreOops(W)
			if W.UI and type(W.UI.CloseHelp) == "function" then pcall(W.UI.CloseHelp) end
			if type(base.hide) == "function" then pcall(base.hide) end
		end,
	}
	added[#added + 1] = "improve_sheet"
	-- /wuber netreport: the same sheet with this session's figures, over Help (its own line on that page)
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = {
		id = "netreport_sheet",
		side = base.side,
		unfold = base.unfold,
		title = "Network report copy sheet over Help",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local B = w.UI and w.UI.Bug
			if type(B) ~= "table" or type(B.OpenNetReport) ~= "function" then return "W.UI.Bug.OpenNetReport is missing" end
			if w.UI and type(w.UI.CloseHelp) == "function" then pcall(w.UI.CloseHelp, true) end
			if w.UI and type(w.UI.CloseSettings) == "function" then pcall(w.UI.CloseSettings, true) end
			if w.UI and type(w.UI.OpenHelp) == "function" then w.UI.OpenHelp("home") end
			if w.UI and type(w.UI.ScrollHelp) == "function" then w.UI.ScrollHelp(-60) end
			w.NetCount("s", "D")
			w.NetCount("r", "D")
			B.OpenNetReport()
			return true
		end,
		hide = function()
			local B = W.UI and W.UI.Bug
			if type(B) == "table" and type(B.CloseNetReport) == "function" then pcall(B.CloseNetReport, true) end
			if W.UI and type(W.UI.CloseHelp) == "function" then pcall(W.UI.CloseHelp) end
			if type(base.hide) == "function" then pcall(base.hide) end
		end,
	}
	added[#added + 1] = "netreport_sheet"
	return added
end

return X
