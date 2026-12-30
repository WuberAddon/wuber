-- The stray checker's walk through the whole window (tests/layout/stray.lua): a rider and a driver open it, go to every page and back, make it
-- wide and narrow, open Settings and a section, look at a ride, and shut it. Every way is looked at while it moves.
--   local Walk = assert(loadfile("tests/layout/stray_walk.lua"))(H, E, Stray, root)
--   Walk.run(note[, only]) -> { what went wrong }      note(where, hits); only: { rider = true }: these walks alone
--   Walk.seen(where, client): set it to look at every moment as well (a picture, tests/gallery/scene.lua)
local H, E, Stray, root = ...
local Walk = {}

local function client(name, class, more)
	E.tag({ Wuber = H.ADDONS.Wuber })
	local TL = dofile(root .. "/tools/preview/textlayout.lua")
	TL.PX, TL.SNAP, TL.SIZE_SNAP = 1080 / 768, "round", "round"
	H.textMetrics = TL
	local w = H.NewWorld({})
	local c = w:addClient(name, { spot = "Orgrimmar", class = class, money = 100000, addons = { "Wuber" }, screenW = 768 / 1080 * 1920, screenH = 768, physW = 1920, physH = 1080 })
	w:advance(15)
	local W = c.W
	W.db.coach, W.db.sizeAsked = true, true
	W.Char().frontDoor, W.Char().wizard = true, true
	if type(W.CheckMilestones) == "function" then W.CheckMilestones(true) end
	if more.narrow then
		local pages = {}
		for p in pairs(W.Mod("UI.Fold").PAGES) do pages[p] = "closed" end
		W.db.fold = { v = 1, pages = pages, narrow = false }
	end
	return w, c, W
end

local function drivers(c)
	local W = c.W
	for _, d in ipairs({ { "Mia Runner", "Undercity", 15000 }, { "Bob Stone", "Ratchet", 16000 }, { "Ivy Dusk", "Gadgetzan", 20000 } }) do
		local key = d[1]:lower()
		W.drivers[key] = { name = d[1], key = key, dest = d[2], price = d[3], state = "open", team = 3, crew = 3, queue = 0, service = d[1] .. "'s Rides", heard = c.env.GetTime() }
	end
	W.Fire("DRIVERS")
end

local WALKS = {}
-- every page a rider has; wide or narrow, and one into the other
local function rider(narrow)
	return function()
		local w, c, W = client("Pip Rider", "MAGE", { narrow = narrow })
		local UI = W.UI
		drivers(c)
		local function tab(n) return function() drivers(c) UI.SelectTab(n) end end
		return w, c, {
			{ "open", function() UI.Toggle(true) end, function() UI.Toggle(false) end },
			{ "opened", function() UI.Toggle(true) end },
			{ "trips", tab("Trips"), tab("Ride") },
			{ "drive", tab("Drive"), tab("Ride") },
			{ "eats", tab("Eats"), tab("Ride") },
			{ "settings", function() UI.OpenSettings() end, function() drivers(c) UI.CloseSettings() end },
			{ "one driver", function() UI.Show("confirm", "mia runner") end, function() drivers(c) UI.Show("home") end },
			{ narrow and "made wide" or "made narrow", function() UI.Fold.Toggle() end, function() UI.Fold.Toggle() end },
			{ "a message", function() UI.Toast("Mia Runner is open again", "info") end },
		}
	end
end
WALKS.rider, WALKS.wide = rider(true), rider(false)
-- a ride, on its own page and in the island
function WALKS.ride()
	local w, c, W = client("Pip Rider", "MAGE", { narrow = true })
	local UI = W.UI
	drivers(c)
	UI.Toggle(true)
	w:advance(2)
	local function state(s) return function()
		W.ride = { id = "walk", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 15000, state = s, at = c.env.GetTime(), service = "Mia Runner's Rides" }
		W.Fire("RIDE")
		UI.RefreshNow()
	end end
	return w, c, {
		{ "in the group", state("ingroup") },
		{ "the ride from Trips", function() UI.SelectTab("Trips") end },
		{ "and in Settings", function() UI.OpenSettings() end, function() UI.CloseSettings() end },
		{ "the ride's page", function() UI.Show("found") end },
		{ "the portal", state("portal") },
		{ "arrived", state("arrived") },
	}
end
-- a driver: the Drive page with the big button in it, and what floats when the window is shut
function WALKS.driver()
	local w, c, W = client("Anita Lift", "WARLOCK", { narrow = true })
	local UI = W.UI
	W.Char().price = 15000
	W.Driver.SetOnline(true)
	w:advance(3)
	return w, c, {
		{ "the Drive page", function() UI.Toggle(true) UI.SelectTab("Drive") end },
		{ "Trips", function() UI.SelectTab("Trips") end, function() UI.SelectTab("Drive") end },
		{ "Settings", function() UI.OpenSettings() end, function() UI.CloseSettings() end },
		{ "a sheet", function() c:slash("/wuber bug") end, function() c.env.WuberSheet1:Close() end },
		{ "the driver's window shut", function() UI.Toggle(false) end, function() UI.Toggle(true) end },
	}
end
Walk.WALKS = WALKS
Walk.ORDER = { "rider", "wide", "ride", "driver" }

function Walk.run(note, only)
	local wrong = {}
	local judge, was = Stray.judge, H.textMetrics
	for _, name in ipairs(Walk.ORDER) do
		if not only or only[name] then
			local at, w
			local ok, err = pcall(function()
				local world, c, steps = WALKS[name]()
				w = world
				for _, s in ipairs(steps) do for i = 2, 3 do
					local go = s[i]
					if go then s[i] = function() at = name .. ": " .. s[1] .. (i == 3 and " and back" or "") go() end end
				end end
				Stray.judge = function(client, drawn)
					if Walk.seen then Walk.seen(at, client) end
					return judge(client, drawn)
				end
				Stray.walk(w, c, steps, function(where, hits) note(name .. ": " .. where, hits) end)
				if #(c.W.errorLog or {}) > 0 then error("Wuber caught an error in " .. c.W.errorLog[1].where .. ": " .. c.W.errorLog[1].text, 0) end
			end)
			Stray.judge = judge
			if not ok then wrong[#wrong + 1] = name .. " (" .. tostring(at) .. "): " .. tostring(err) end
			for _, e in ipairs(w and w.errors or {}) do wrong[#wrong + 1] = name .. ": " .. tostring(e):match("^[^\n]*") end
		end
	end
	H.textMetrics = was
	return wrong
end

return Walk
