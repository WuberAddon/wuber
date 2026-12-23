-- Layout scenes for the 2.5.3 Clickers tab cards (UI/Clickers.lua): "Need clickers yourself?" with its I need clickers
-- button, the same card while asking (the switch, its line, an offer), the reason for a Warlock in someone's crew,
-- "Clickers available" with Add to crew, and anyone's "I can click" card (off and on). Installed by
-- tests/layout/extra_screens.lua (X.install calls this file's install), so the scenes work alone (--screen clickers_tab)
-- and inside a whole sweep; their words are then drawn in the sweep (tests/locale/fit_coverage.txt).
--   clickers_tab_need     a Warlock whose crew is short: the I need clickers button, two clickers available, the empty board
--   clickers_tab_asking   the same Warlock asking: the switch on, "You show on other players' Clickers tab...", one offer
--   clickers_tab_crew     a Warlock in someone's crew: the plain reason, no button
--   clickers_tab_can      a player who is no Warlock: "Happy to click for Warlocks?" and the I can click button
--   clickers_tab_can_on   the same player listed: the switch on and its line
-- They build on the lab's trips screen (the window open on a tab); the states are the tour's own shot stubs (L.PhotoKit),
-- which L.PhotoReset puts back before the next screen. Nothing is sent: no click, only stubbed answers.
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if not (type(W.Clickers) == "table" and type(W.UI) == "table" and type(W.UI.ClickersBoard) == "table") then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local base, at
	for i, s in ipairs(L.PHOTO_SCREENS or {}) do if s.id == "trips" then base, at = s, i end end
	if not (base and type(base.run) == "function") then return added end
	local function const(v) return function() return v end end
	local AVAIL = { { key = "mia", name = "Mia", place = "Orgrimmar", mapID = 1454, age = 40, here = true },
		{ key = "dan", name = "Dan", place = "Thunder Bluff", mapID = 1456, age = 200, here = false } }
	-- s: { warlock, captain, asking, avail, canOn }
	local function dress(w, s)
		local cl, dr = w.Clickers, w.Drive
		if shotStub(cl, "Asking", const(s.asking == true)) == false then return "no shot stub (L.PhotoKit)" end
		shotStub(cl, "CanAsk", const(s.warlock and s.captain ~= false and not s.asking))
		shotStub(cl, "List", const({}))
		shotStub(cl, "Offers", const(s.asking and { { key = "dan", name = "Dan", age = 30 } } or {}))
		shotStub(cl, "AvailList", const(s.avail and AVAIL or {}))
		shotStub(cl, "IsAvailable", const(s.canOn == true))
		shotStub(cl, "CanAvail", const(not s.warlock))
		shotStub(dr, "IsWarlock", const(s.warlock == true))
		shotStub(dr, "IsCaptain", const(s.captain ~= false))
		shotStub(dr, "CrewHere", const(0)) -- (a crew that is complete is offered no button)
		shotStub(dr, "Lock", const(nil))
		shotStub(w, "ClickTotal", const(s.clicks or 0))
		local UI = w.UI
		if UI.SelectTab("Clickers") == false then return "no Clickers tab" end
		UI.ClickersBoard.Update()
		local b = UI.ClickersBoard.Board()
		if type(b) ~= "table" then return "the Clickers tab built no board" end
		-- the scene checks itself: the card it is about shows (a shot without it would prove nothing)
		if s.warlock then
			if not (b.need and b.need:IsShown()) then return "no Need clickers card" end
			if s.asking and not b.need.toggle:IsShown() then return "asking: no switch" end
			if s.captain == false and not b.need.why:IsShown() then return "in a crew: no reason line" end
			if s.captain ~= false and not s.asking and not b.need.ask:IsShown() then return "no I need clickers button" end
		elseif not (b.can and b.can:IsShown()) then
			return "no I can click card"
		end
		if s.avail and not (b.avail and b.avail.group:IsShown()) then return "no Clickers available list" end
		return true
	end
	local scenes = {
		{ "clickers_tab_need", "driver", "Clickers tab: a Warlock whose crew is short (I need clickers), two clickers available, the empty board",
			{ warlock = true, avail = true } },
		{ "clickers_tab_asking", "driver", "Clickers tab: the Warlock asking (the switch on, the line, an offer to click), one clicker available",
			{ warlock = true, asking = true, avail = true } },
		{ "clickers_tab_crew", "driver", "Clickers tab: a Warlock in someone's crew sees the plain reason, no button",
			{ warlock = true, captain = false } },
		{ "clickers_tab_can", "rider", "Clickers tab: a player who is no Warlock: Happy to click for Warlocks? and I can click",
			{ warlock = false, clicks = 1 } },
		{ "clickers_tab_can_on", "rider", "Clickers tab: the same player listed as a clicker (the switch on)",
			{ warlock = false, canOn = true, clicks = 37 } },
	}
	for i, sc in ipairs(scenes) do
		table.insert(L.PHOTO_SCREENS, at + i, { id = sc[1], side = sc[2], title = sc[3],
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				return dress(w, sc[4])
			end })
		added[#added + 1] = sc[1]
	end
	return added
end

return X
