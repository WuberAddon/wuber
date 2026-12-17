-- Layout scenes for "Say thanks" (Net.Heard's card, drawn by UI.Rider.Done). Installed by tests/layout/extra_screens.lua, so they
-- work alone (--screen say_thanks) and inside a whole sweep. The card is a stub for this shot only (L.PhotoReset puts it back).
--   say_thanks        a seller heard in chat summoned the rider to Ratchet
--   say_thanks_long   the same with a long place and a long name
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.Heard) ~= "table" or type(W.Heard.Card) ~= "function" then return added end
	local K = L.PhotoKit
	local base
	for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == "home_empty" then base = s end end
	if not (base and type(base.run) == "function") then return added end
	local function scene(id, title, name, place)
		local e = {}
		for k, v in pairs(base) do e[k] = v end
		e.id, e.title = id, title
		e.run = function(w, view)
			local t = K and type(K.tour) == "function" and K.tour()
			if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
			local r = base.run(w, view)
			if r ~= true then return r end
			t.shotStubs = t.shotStubs or {}
			t.shotStubs[#t.shotStubs + 1] = { w.Heard, "Card", w.Heard.Card }
			local c = { key = name:lower(), name = name, place = place }
			K.stub(w.Heard, "Card", function() return c end)
			if w.UI.RefreshNow then w.UI.RefreshNow() end
			return w.UI.state.screen == "thanks" or "the Say thanks card did not show"
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end
	scene("say_thanks", "Say thanks: a seller heard in chat summoned the rider", "Mia Runner", "Ratchet")
	scene("say_thanks_long", "Say thanks: the longest place and a long name", "Alexandrina Longname", "Blackrock Depths")
	return added
end

return X
