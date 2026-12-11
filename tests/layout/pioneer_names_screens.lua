-- Layout scenes for 2.6.4 step 04c (Pioneer Drivers: number and 100-name scrolling credits):
--   pioneer_console  Drive console for a Pioneer Driver with claim number 7 ("Pioneer Driver No. 7")
--   pioneer_credits  Settings window with 100 Pioneer Drivers (count + scrolling credits box)
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W.Driver) == "table" and type(W.UI) == "table" and type(W.PioneerNo) == "function") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function addScreen(s)
		table.insert(L.PHOTO_SCREENS, s)
		added[#added + 1] = s.id
	end

	local function screen(id)
		for i, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s, i end end
	end
	local base = screen("console_closed")
	if base and type(base.run) == "function" then
		addScreen({
			id = "pioneer_console",
			side = "driver",
			title = "Drive console: Pioneer Driver No. 7",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
				local me = w.myKey or "anita lift"
				if shotStub(w, "PIONEERS", { drivers = { [rs] = { "Alpha One", "Beta Two", me } }, riders = {} }) == false then
					return "no shot stub (L.PhotoKit)"
				end
				shotStub(w, "PIONEER_NO", { [rs] = { [me] = 7 } })
				shotStub(w, "IsCreator", function() return false end)
				if w.Driver and w.Driver.RefreshNow then w.Driver.RefreshNow() end
				return true
			end,
		})
	end

	local function openCreditsWindow(w)
		w.UI.OpenSettings("window")
		local st = w.UI.settings
		if st and st.content and st.clip and st.scrollMax then
			local target = st.scrollMax
			st.scroll = math.max(st.scrollMin or 0, math.min(st.scrollMax, target))
			st.scrollTarget = st.scroll
			st.content:ClearAllPoints()
			st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
			local clipTop = st.clip:GetTop()
			if clipTop then
				local nudge = 0
				local function scan(f)
					for _, r in ipairs({ f:GetRegions() }) do
						if r:IsVisible() and r:GetObjectType() == "FontString" then
							local rt, rb = r:GetTop(), r:GetBottom()
							if rt and rb and rt > clipTop and rb < clipTop then
								nudge = math.max(nudge, rt - clipTop)
							end
						end
					end
					for _, c in ipairs({ f:GetChildren() }) do
						if c:IsVisible() then scan(c) end
					end
				end
				scan(st.content)
				if nudge > 0 then
					st.scroll = math.max(st.scrollMin or 0, st.scroll - nudge)
					st.scrollTarget = st.scroll
					st.content:ClearAllPoints()
					st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
				end
			end
		end
	end

	addScreen({
		id = "pioneer_credits",
		side = "rider",
		title = "Settings: 100 Pioneer Drivers in a scrolling credits box",
		run = function(w)
			local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
			local drivers = {}
			for i = 1, 100 do drivers[i] = string.format("Driver%03d", i) end
			if shotStub(w, "PIONEERS", { drivers = { [rs] = drivers }, riders = { [rs] = { "Rider001", "Rider002" } } }) == false then
				return "no shot stub (L.PhotoKit)"
			end
			openCreditsWindow(w)
			return true
		end,
	})

	addScreen({
		id = "pioneer_credits_one",
		side = "rider",
		title = "Settings: 1 Pioneer Driver in credits box",
		run = function(w)
			local rs = type(w.Ruleset) == "function" and w.Ruleset() or "EU-PvE"
			if shotStub(w, "PIONEERS", { drivers = { [rs] = { "Driver001" } }, riders = {} }) == false then
				return "no shot stub (L.PhotoKit)"
			end
			openCreditsWindow(w)
			return true
		end,
	})

	return added
end

return X
