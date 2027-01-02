-- (4.2.1) Help is measured again when the player picked another window size: until 4.2.0 it kept the heights of the size it was first opened at, and a
-- sentence that wraps anew at the other size ended in "..." (English: the one about the world map, at the size Small on a 1080p screen).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")

-- the words as wide as the game draws them on a 1080p screen whose own UI scale is 768 / 1082
local function measured(fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = TL, 1080 / 1082, "round", "round", 1
	local good, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	if not good then error(err, 0) end
end

test("421 help: every sentence is whole at each window size picked in one session, and Help is laid out again only then", function()
	measured(function()
		local w = T.newWorld()
		local c = w:addClient("Fitter", { spot = "Orgrimmar", class = "WARLOCK", saved = { Wuber = { coach = true, sizeAsked = true, tipsOn = false, scaleV = 2 } },
			screenW = 1920 / 1080 * 1082, screenH = 1082, physW = 1920, physH = 1080 })
		T.settle(w)
		local UI, P, laid = c.W.UI, c.W.Mod("UI.Settings.Panel"), 0
		local real = P.helpLayout
		P.helpLayout = function(...) laid = laid + 1 return real(...) end
		UI.Toggle(true)
		w:advance(3)
		local function look(what)
			UI.OpenHelp("settings")
			w:advance(1)
			for _, e in ipairs(UI.settings.help.texts) do ok(not e.fs:IsTruncated(), what .. ": cut: " .. e.text) end
			UI.CloseHelp()
			w:advance(0.5)
			return laid
		end
		local n = look("as it comes")
		eq(look("opened again"), n, "nothing changed: not laid out again")
		for _, size in ipairs({ "small", "large", "medium", "fit" }) do
			ok(UI.SetSize(size), size)
			w:advance(1)
			n = look(size)
			eq(look(size .. ", opened again"), n, size .. ": laid out once")
		end
		P.helpLayout = real
		T.clean(w)
	end)
end)
