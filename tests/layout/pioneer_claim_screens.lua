-- Layout scenes for 2.6.4 step 04b: Pioneer Drivers claim card at the 420th confirmed summon.
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	local UI, DR = W.UI, W.Drive
	if not (type(UI) == "table" and type(UI.PioneerClaimCard) == "function" and type(DR) == "table") then return added end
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
	local base = screen("console_closed")
	if base and type(base.run) == "function" then
		local activeCard
		local function makeRun(mode)
			return function(w)
				if activeCard and type(activeCard.Close) == "function" then pcall(activeCard.Close, activeCard, true) end
				activeCard = nil
				local r = base.run(w)
				if r ~= true then return r end
				if shotStub(w, "PIONEER_LEFT", 50) == false then return "no shot stub (L.PhotoKit)" end
				if type(w.SetAdvanced) == "function" then
					local wasAdv = type(w.Advanced) == "function" and w.Advanced()
					shotStub(w, "_pioneerClaimWasAdv", wasAdv)
					pcall(w.SetAdvanced, false)
				end
				shotStub(w.Drive, "RankInfo", function() return { n = 420 } end)
				if type(w.Drive.RankCount) == "function" then shotStub(w.Drive, "RankCount", function() return 420 end) end -- (3.0.0: the engine counts)
				if mode == "unknown" then
					shotStub(w, "Ruleset", function() return nil end)
				elseif mode == "details" then
					shotStub(w, "Ruleset", function() return "EU-PvE" end)
				end
				local ch = type(w.Char) == "function" and w.Char()
				if type(ch) == "table" then
					shotStub(ch, "pioneerClaimSeen", ch.pioneerClaimSeen)
					ch.pioneerClaimSeen = nil
				end
				local f = w.UI.PioneerClaimCard()
				if not (f and f.IsShown and f:IsShown()) then return "the Pioneer claim card did not show" end
				activeCard = f
				if mode ~= "prompt" then
					if type(f.showDetails) ~= "function" then return "the Pioneer claim card has no showDetails" end
					f:showDetails()
				end
				return true
			end
		end
		local function hideCard()
			if activeCard and type(activeCard.Close) == "function" then pcall(activeCard.Close, activeCard, true) end
			activeCard = nil
			local w = L.W and L.W()
			if type(w) == "table" and type(w.SetAdvanced) == "function" and w._pioneerClaimWasAdv ~= nil then
				pcall(w.SetAdvanced, w._pioneerClaimWasAdv)
				w._pioneerClaimWasAdv = nil
			end
			if type(base.hide) == "function" then pcall(base.hide) end
		end
		if type(L.PhotoReset) == "function" and not L._pioneerClaimResetWrapped then
			L._pioneerClaimResetWrapped = true
			local prevReset = L.PhotoReset
			L.PhotoReset = function(w, ...)
				if activeCard and type(activeCard.Close) == "function" then pcall(activeCard.Close, activeCard, true) end
				activeCard = nil
				if type(w) == "table" and type(w.SetAdvanced) == "function" and w._pioneerClaimWasAdv ~= nil then
					pcall(w.SetAdvanced, w._pioneerClaimWasAdv)
					w._pioneerClaimWasAdv = nil
				end
				return prevReset(w, ...)
			end
		end
		addAfter("console_closed", {
			id = "pioneer_claim_card",
			side = "driver",
			simple = true,
			unfold = false,
			title = "Pioneer Driver claim card at 420 confirmed summons",
			run = makeRun("prompt"),
			hide = hideCard,
		})
		addAfter("pioneer_claim_card", {
			id = "pioneer_claim_details",
			side = "driver",
			simple = true,
			unfold = false,
			title = "Pioneer Driver claim card details (known realm type)",
			run = makeRun("details"),
			hide = hideCard,
		})
		addAfter("pioneer_claim_details", {
			id = "pioneer_claim_unknown",
			side = "driver",
			simple = true,
			unfold = false,
			title = "Pioneer Driver claim card details (unknown realm type)",
			run = makeRun("unknown"),
			hide = hideCard,
		})
	end
	return added
end

return X
