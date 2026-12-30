-- The extra shots of the part "crew" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (one row "No answer? Press Add anyway." and that button: the setup and the Crew screen share it)
local function noAnswerWith(shotStub)
	return function(w)
		local DR = w.Drive
		if type(DR) ~= "table" then return "no Drive" end
		local key = "wolfgangbert"
		shotStub(DR, "Crew", function() return {} end)
		shotStub(DR, "Roster", function() return { { name = "Wolfgangbert", key = key, class = "WARLOCK" } } end)
		shotStub(DR, "offers", { [key] = { name = "Wolfgangbert", at = 0, state = "noapp" } })
		return true
	end
end

local function rowCheck(w, rows, want)
	for _, r in ipairs(rows or {}) do
		if type(r) == "table" and r.sub and r.IsShown and r:IsShown() and r.person then
			local txt = r.sub:GetText() or ""
			if txt ~= w.Lf("No answer? Press %s.", w.L["Add anyway"]) then return "the row says: " .. txt end
			if not (r.btn and r.btn:IsShown()) then return "no Add anyway button on the row" end
			-- whole, inside the row and clear of the button (the frame edges, in screen units)
			local sb, rb, sr, bl = r.sub:GetBottom(), r:GetBottom(), r.sub:GetRight(), r.btn:GetLeft()
			-- (a button on a line of its own, under the words, is clear of the line whatever its left edge)
			local bt = r.btn:GetTop()
			if bt and sb and bt <= sb + 0.5 then bl = nil end
			-- a client in another language: a longer line is a layout finding of that screen (not a broken run): said
			-- on stderr, the shot is still taken for the sweep's own checks
			if w.L["No answer? Press %s."] ~= "No answer? Press %s." then
				local why = (sb and rb and sb < rb and "the line runs below its row") or (sr and bl and sr > bl and "the line reaches the button")
					or (r.sub.IsTruncated and r.sub:IsTruncated() and "the line is cut")
				if why then io.stderr:write("layout note (" .. tostring(want) .. "): " .. why .. "\n") end
				return true
			end
			if sb and rb and sb < rb then return "the line runs below its row (" .. sb .. " < " .. rb .. ")" end
			if sr and bl and sr > bl then return "the line reaches the button (" .. sr .. " > " .. bl .. ")" end
			if r.sub.IsTruncated and r.sub:IsTruncated() then return "the line is cut" end
			return true
		end
	end
	return "no " .. want .. " row is showing"
end

TOUR[#TOUR + 1] = { at = 130, install = function(L, W, X, added)
	-- (round 47, AUD-147) the setup (and the Crew screen) with one row "No answer. ..."
	-- for the longest allowed name (12 letters) and the Add anyway button showing: the line must be whole, inside its
	-- row and clear of the button, at every size
	local wizBase = X.shot(L, "wizard_summoner")
	local noAnswer = noAnswerWith(X.shotStub(L))
	if wizBase and type(wizBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "wizard_noanswer_long", side = "driver", video = true,
			title = "The setup: a 12-letter name with \"No answer\" and the Add anyway button",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				return noAnswer(w)
			end,
			post = function(w)
				if not w.UI.ShowDrive("wizard") then return "no setup screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.wizard
				if not (type(s) == "table" and type(s.paint) == "function") then return "no setup screen" end
				s.step = 1
				s.paint()
				return rowCheck(w, s.people and s.people.list, "setup")
			end }
		added[#added + 1] = "wizard_noanswer_long"
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "wizard_find_two_clickers", side = "driver", video = true,
			title = "The setup with nobody in the group: Invite a friend",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				local stub = X.shotStub(L)
				stub(w, "IsWarlock", function() return true end) -- (a Warlock on their own)
				stub(w.Drive, "IsWarlock", function() return true end)
				stub(w.Drive, "Crew", function() return {} end)
				if not w.UI.ShowDrive("wizard") then return "no setup screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.wizard
				if not (type(s) == "table" and type(s.paint) == "function") then return "no setup screen" end
				s.step = 1
				s.paint()
				return true
			end }
		added[#added + 1] = "wizard_find_two_clickers"
	end
end }

-- (28 Dec) Find clickers. Nothing is sent: the network part only says what these shots are about, and a click on Invite asks nobody.
local function asking(stub, w, on)
	local cl, dr = w.Clickers, w.Drive
	local function const(v) return function() return v end end
	stub(cl, "Ask", function(want) on = want ~= false return true end)
	stub(cl, "Asking", function() return on end)
	stub(cl, "MinutesLeft", function() if on then return 25, 2 end end)
	stub(cl, "CanAsk", const(true))
	stub(cl, "Missing", const(2))
	stub(cl, "Here", const("Undercity"))
	stub(cl, "Offers", const({}))
	stub(cl, "AvailList", const({ { key = "bea jones", name = "Bea Jones", place = "Undercity", mapID = 0, age = 40, here = true },
		{ key = "cal reed", name = "Cal Reed", place = "Undercity", mapID = 0, age = 90, here = true },
		{ key = "dan moor", name = "Dan Moor", place = "Orgrimmar", mapID = 0, age = 20, here = false } }))
	stub(w, "IsWarlock", const(true)) -- (a Warlock on their own)
	stub(dr, "IsWarlock", const(true))
	stub(dr, "Crew", const({}))
	stub(dr, "IsCaptain", const(true))
	stub(dr, "Mode", const("sell"))
	stub(dr, "CrewHere", const(1))
	stub(dr, "InviteClicker", const(true))
end
TOUR[#TOUR + 1] = { at = 131, install = function(L, _, X, added)
	local base = X.shot(L, "wizard_summoner")
	if not (base and type(base.run) == "function") then return end
	-- (tests/buttons/lib.lua walks the screens without a tour, so nobody keeps the stubs there: this does, till the next screen)
	local kept, reset = {}, L.PhotoReset
	L.PhotoReset = function(...)
		for i = #kept, 1, -1 do kept[i][1][kept[i][2]] = kept[i][3] end
		kept = {}
		return reset(...)
	end
	local tourStub = X.shotStub(L)
	local function stub(tbl, key, value)
		if tourStub(tbl, key, value) then return end
		kept[#kept + 1] = { tbl, key, tbl[key] }
		tbl[key] = value
	end
	for _, s in ipairs({ { "crew_find", "Your crew while clickers are missing: Find clickers", "crew" },
		{ "wizard_find_clickers", "The setup of a Warlock on their own: Find clickers under Invite a friend", "wizard" }, { "find_clickers", "Find clickers: Wuber is asking, three can click", "find" } }) do
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = s[1], side = "driver", video = true, title = s[2], run = function(w)
			local r = base.run(w)
			if r ~= true then return r end
			asking(stub, w, s[3] == "find")
			if s[3] == "crew" then stub(w, "Advanced", function() return false end) end
			w.Mod("UI.Driver.FindClickers").page.invited = {}
			if not (s[3] == "wizard" and w.UI.ShowDrive or w.Driver.ShowScreen)(s[3]) then return "no page" end
			if s[3] == "wizard" then
				local v = w.Mod("UI.Driver.Wizard").view
				v.step = 1 -- (the shots before stand at "Who summons?")
				v.paint()
			else
				w.Driver.Refresh(true)
			end
			return true
		end }
		added[#added + 1] = s[1]
	end
end }

TOUR[#TOUR + 1] = { at = 150, install = function(L, W, X, added)
	-- the same line on the Crew screen
	local wizBase = X.shot(L, "wizard_summoner")
	local noAnswer = noAnswerWith(X.shotStub(L))
	if wizBase and type(wizBase.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "crew_noanswer_long", side = "driver", video = true,
			title = "Your crew: a 12-letter name with \"No answer\" and the Add anyway button",
			run = function(w)
				local r = wizBase.run(w)
				if r ~= true then return r end
				return noAnswer(w)
			end,
			post = function(w)
				if not w.UI.ShowDrive("crew") then return "no crew screen" end
				local ui = type(w.Driver) == "table" and w.Driver.ui
				local s = type(ui) == "table" and type(ui.subs) == "table" and ui.subs.crew
				if type(s) ~= "table" then return "no crew screen" end
				if type(s.paint) == "function" then s.paint() end
				local rows = {}
				for _, key in ipairs({ "others", "members" }) do
					if type(s[key]) == "table" and type(s[key].list) == "table" then
						for _, r in ipairs(s[key].list) do rows[#rows + 1] = r end
					end
				end
				return rowCheck(w, rows, "crew")
			end }
		added[#added + 1] = "crew_noanswer_long"
	end
end }

-- a crew row that is not linked yet, and the question of a captain as a card and as a row on each page (after for_you_screens: one is its page)
TOUR[#TOUR + 1] = { at = 1090, file = "crew_link_screens.lua" }

return TOUR
