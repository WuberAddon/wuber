-- (3.0.4) "Clicker" on the rows of the Drive tab: somebody the driver invited by hand, and somebody who came with a rider (UI/Driver/Rows.lua).
-- What the click does to the crew and the fare is proven in tests/v304/clicker_button_test.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "console_open" then base = s end end
	if not (base and type(base.run) == "function" and type(W.Drive) == "table" and type(W.Driver) == "table") then return added end
	-- (stubs of its own, put back when the next screen comes: the button walk, tests/buttons/lib.lua, has no L.PhotoKit stubs and shows this one too)
	local kept = {}
	local function stub(tbl, key, value)
		kept[#kept + 1] = { tbl, key, tbl[key] }
		tbl[key] = value
	end
	local function putBack()
		for i = #kept, 1, -1 do kept[i][1][kept[i][2]], kept[i] = kept[i][3], nil end
	end
	if type(L.PhotoReset) == "function" then
		local prev = L.PhotoReset
		L.PhotoReset = function(...) putBack() return prev(...) end
	end
	L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "console_clicker_row", side = "driver", unfold = false,
		title = "Driver console: Clicker on the row of somebody who never asked for a ride",
		run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			local DR, D = w.Drive, w.Driver
			local env = type(getfenv) == "function" and getfenv(w.New) or _G -- (the check runs outside the game's own environment)
			local t = type(env.GetTime) == "function" and env.GetTime() or 0
			local list = {
				{ name = "Dan Miller", key = "dan miller", state = "joined", source = "group", at = t - 20, price = 10000, paid = 0, order = 1 },
				{ name = "Eva Stone", key = "eva stone", state = "lead", cameWith = "Dan Miller", helperOf = "Dan Miller", source = "group", at = t - 10, price = 10000, paid = 0, order = 2 },
			}
			putBack()
			stub(DR, "Sorted", function() return list end)
			local Rows = w.Mod("UI.Driver.Rows")
			local rider = Rows.Rider
			stub(Rows, "Rider", function(key)
				for _, c in ipairs(list) do if c.key == key then return c end end
				return rider(key)
			end)
			stub(DR, "CanBeClicker", function() return true end)
			stub(DR, "MakeClicker", function() return true end)
			stub(D, "CanAddRider", function(c) return c.helperOf ~= nil end)
			stub(DR, "Crew", function() return {} end)
			if type(w.Bounty) == "table" then stub(w.Bounty, "Demand", function() return nil end) end
			D.RefreshNow()
			local row = D.ui.console and D.ui.console.rows[1]
			if not (row and row.clickBtn and row.clickBtn:IsShown()) then return "no Clicker button on the row" end
			return true
		end,
		hide = putBack }
	added[#added + 1] = "console_clicker_row"
	return added
end

return X
