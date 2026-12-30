-- The extra shots of "I can click" (UI.Driver.ICanClick) in the photo tour and the layout check. tests/layout/extra_screens.lua finds this
-- file by itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 755, install = function(L, _, X, added)
	local base = X.shot(L, "wizard_notlock")
	if not (base and type(base.run) == "function") then return end
	local stub = X.shotStub(L)
	-- Outside the photo tour (tests/buttons) nothing puts a stub back, so stub() does nothing there: then the real engine is used, and
	-- what the first shot sets on the character is put back by the next one.
	local kept
	local function putBack(w)
		if kept then for k, v in pairs(kept) do w.Char()[k] = v[1] end end
		kept = nil
	end
	-- on: the player is on the list; rows: who is looking; first: the Drive tab's own first page, with the button
	local function page(id, title, on, rows, first)
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = id, side = "driver", title = title, run = function(w)
			putBack(w)
			local r = base.run(w)
			if r ~= true then return r end
			local cl, ch = w.Clickers, w.Char()
			local now, told = on, { wolfgangbert = true }
			if stub(cl, "IsAvailable", function() return now end) == false then
				cl.Available(on)
				for _, n in ipairs(rows) do
					w.Mod("Net.Clickers").heard(n .. "-Realm", n, n:lower(), { "A", "Undercity", "0", "1", w.Faction(), "30" }, "CHANNEL")
				end
				if first then
					kept = {}
					for _, k in ipairs({ "wizard", "welcomed" }) do kept[k], ch[k] = { ch[k] }, false end
				end
			else
				stub(cl, "CanAvail", function() return true end)
				stub(cl, "AvailLeft", function() return now and 25 or nil end)
				stub(cl, "Available", function(yes) now = yes return true end)
				stub(cl, "Offer", function(key) told[key] = true return true end)
				stub(cl, "List", function()
					local out = {}
					for i, n in ipairs(rows) do
						out[i] = { key = n:lower(), name = n, place = w.PlaceLabel("Undercity"), mapID = 0, need = 1, age = i, offered = told[n:lower()] == true }
					end
					return out
				end)
				for _, k in ipairs({ "wizard", "welcomed", "drive" }) do stub(ch, k, false) end
				stub(w, "Advanced", function() return false end)
			end
			if w.Theme.Animate.StopPage then pcall(w.Theme.Animate.StopPage) end
			if not w.UI.ShowDrive(first and "console" or "canclick") then return "no page" end
			w.Driver.RefreshNow()
			if first then
				local v = w.Mod("UI.Driver.Wizard").view
				return v and v.can:IsVisible() and true or "the button did not show"
			end
			local v = w.Mod("UI.Driver.ICanClick").view
			return v and v.data and #v.data.rows == #rows or "the page did not show its rows"
		end }
		added[#added + 1] = id
	end
	page("wizard_canclick_first", "The Drive tab of who drives for nobody: I can click, under the big button", false, {}, true)
	page("wizard_canclick_off", "I can click: not on the list, nobody is looking", false, {})
	page("wizard_canclick", "I can click: on the list, two drivers are looking", true, { "Bea Jones", "Wolfgangbert" })
end }

return TOUR
