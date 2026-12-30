-- The words of Settings, Help and Quick setup stand close: a paragraph is as tall as the lines the game draws, in every language. One
-- line counted too many left an empty line under words that just fit, and a row taller than its neighbours.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")

-- the words are measured with the fonts themselves
local function measured(f)
	local was = { H.textMetrics, TL.PX }
	H.textMetrics, TL.PX = TL, 1080 / 768
	local good, err = pcall(f)
	H.textMetrics, TL.PX = was[1], was[2]
	if not good then error(err, 0) end
end

for _, loc in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	test("setshell lines: no empty line under the words of Settings, Help and Quick setup, " .. loc, function()
		measured(function()
			local w = T.newWorld()
			local opts = { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, saved = { Wuber = { coach = true } },
				screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 }
			if loc ~= "enUS" then
				w:setLocale(loc)
				opts.locale, opts.saved.Wuber.languageTest = loc, true
				opts.prepare = function(env) env.GetLocale = function() return loc end end
			end
			local c = w:addClient("Fitter", opts)
			T.settle(w)
			local W, UI = c.W, c.W.UI
			eq(W.Locale.Code(), loc, "the language")
			W.SetAdvanced(true)
			UI.Toggle(true)
			w:advance(3)
			local bad, seen = {}, 0
			local function judge(where, fs, lines)
				local drawn = fs:GetNumLines()
				seen = seen + 1
				if lines ~= drawn then bad[#bad + 1] = ("%s: %d lines tall, %d drawn: %s"):format(where, lines, drawn, fs:GetText()) end
			end
			local function look(where)
				for _, fs in ipairs(c.widgets) do
					if rawget(fs, "paraLines") and H.visible(fs) and (fs:GetText() or "") ~= "" then judge(where, fs, fs.paraLines) end
				end
			end
			local Panel = W.Mod("UI.Settings.Panel")
			for _, wide in ipairs({ false, true }) do
				W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
				c.wide = wide
				UI.Fold.Apply()
				local how = wide and " wide" or " narrow"
				UI.OpenSettings()
				w:advance(1)
				look("the first page" .. how)
				local keys = {}
				for _, r in ipairs(Panel.sectionRanges()) do keys[#keys + 1] = r.key end
				for _, key in ipairs(keys) do
					Panel.openSection(key, true)
					w:advance(1)
					look(key .. how)
				end
				UI.OpenHelp("settings")
				w:advance(1)
				eq(UI.settings.help.wide and true or false, wide, "Help is" .. how)
				for _, e in ipairs(UI.settings.help.texts) do judge("Help" .. how, e.fs, e.lines) end
				look("Help" .. how)
				UI.CloseHelp()
				UI.CloseSettings()
				w:advance(1)
			end
			for _, step in ipairs({ "looks", "theme", "skins", "motion" }) do
				UI.QuickSetup.Open(step)
				w:advance(1)
				look("Quick setup " .. step)
			end
			ok(seen > 100, "words judged: " .. seen)
			eq(table.concat(bad, "\n"), "", "as tall as drawn")
			T.clean(w)
		end)
	end)
end
