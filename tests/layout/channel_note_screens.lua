-- Layout scenes for the line while Wuber cannot get on its own channel (W.ChannelNote, Net/Slots.lua): on the rider's
-- "Where to?" page, above the rider's list, and at the top of the Drive console, open and closed. Each runs a screen the
-- sweep already has and stands in for W.ChannelNote (a shot stub, put back before the next screen). Installed by
-- tests/layout/extra_screens.lua. The Lab's Auto check has its own copy of each in AutoLayout2.lua (same ids and titles).
local X = {}

local FULL = "Too many chat channels for Wuber. Leave one: type /leave and its number."
local KEPT = "Wuber isn't on its channel. It keeps trying; whispers still work."

-- { id, the screen it stands on, side, title, the line }
local SCENES = {
	{ "where_channel_full", "where_to_empty", "rider", "Simple Home Where to?: too many chat channels for Wuber's own", FULL },
	{ "where_channel_kept", "where_to_three", "rider", "Simple Home Where to? with drivers open: kept off Wuber's channel", KEPT },
	{ "home_channel_full", "home", "rider", "Rider home, the drivers' list: too many chat channels for Wuber's own", FULL },
	{ "home_channel_empty", "home_empty", "rider", "Rider home, nobody online: kept off Wuber's channel", KEPT },
	{ "console_channel_full", "console_open", "driver", "Driver console, open: too many chat channels for Wuber's own", FULL },
	{ "console_channel_kept", "console_closed", "driver", "Driver console, closed: kept off Wuber's channel", KEPT },
}

function X.install(L, W)
	local added = {}
	local K = L.PhotoKit
	if type(W.ChannelNote) ~= "function" then return added end
	for _, sc in ipairs(SCENES) do
		local b
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == sc[2] then b = s end end
		if b and type(b.run) == "function" then
			L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = sc[1], side = sc[3], unfold = false, title = sc[4], ready = b.ready,
				run = function(w)
					local r = b.run(w)
					if r ~= true then return r end
					local t = K and type(K.tour) == "function" and K.tour()
					if not (t and type(K.stub) == "function") then return "no shot stub (L.PhotoKit)" end
					t.shotStubs = t.shotStubs or {}
					t.shotStubs[#t.shotStubs + 1] = { w, "ChannelNote", w.ChannelNote } -- (L.PhotoReset puts it back: the next screens have no such line)
					K.stub(w, "ChannelNote", function() return w.L[sc[5]], "full" end)
					if type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
					if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
					return true
				end,
				afterShot = b.afterShot, hide = b.hide }
			added[#added + 1] = sc[1]
		end
	end
	return added
end

return X
