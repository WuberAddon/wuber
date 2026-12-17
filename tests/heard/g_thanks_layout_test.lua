-- "Say thanks" (UI.Rider.Done) in the layout check: nothing cut, clipped or off its card, folded and unfolded, with a short and
-- a long name, in English and the nine languages. The scenes are tests/layout/thanks_screens.lua; they are not part of the whole sweep.
-- Loaded by tests/run.lua with its helper table T.
-- Run: lua5.1 tests/run.lua --files=heard/g_thanks_layout_test
local T = ...
local test, eq, H = T.test, T.eq, T.H

local function shoot(locale, cfg)
	local keep = { H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD }
	local lab, untag, said = H.ADDONS.WuberLab, nil, {}
	H.ADDONS.WuberLab = H.root .. "/lab/WuberLab" -- (as tools/layout-check.lua sets it: the tour takes the shots)
	rawset(_G, "WUBER_THANKS_SHOTS", true)
	local good, res = pcall(function()
		local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)
		local tag = E.tag
		E.tag = function(...) untag = tag(...) return untag end
		local Run = assert(loadfile(H.root .. "/tests/layout/run.lua"))(H, E, H.root)
		return Run.config(cfg, { screens = { "say_thanks" }, scenes = false, locale = locale, collect = function(fs)
			local text = tostring(fs:GetText() or "")
			for _, name in ipairs({ "Mia", "Alexandrina" }) do if text:find(name, 1, true) then said[name] = (said[name] or 0) + 1 end end
		end })
	end)
	rawset(_G, "WUBER_THANKS_SHOTS", nil)
	H.ADDONS.WuberLab = lab
	if type(untag) == "function" then untag() end
	H.textMetrics, H.TEXT_PIXELS, H.ALPHA_HOLD = keep[1], keep[2], keep[3] -- (the layout run turns its own measure on)
	if not good then error(res, 0) end
	local bad = {}
	for _, h in ipairs(res.hits) do
		if not h.allowed then bad[#bad + 1] = h.shot .. " " .. h.kind .. ": " .. tostring(h.what) .. " " .. tostring(h.detail) end
	end
	eq(table.concat(res.broken, " | "), "", "every shot was taken")
	eq(table.concat(res.errors, " | "), "", "no Lua error")
	eq(res.shots >= 2, true, "both scenes were shot: " .. tostring(res.shots))
	-- an empty card would fit too: the question, the line under it and the "You found" line each name the seller
	for _, name in ipairs({ "Mia", "Alexandrina" }) do eq((said[name] or 0) >= 3, true, name .. " is named on the card: " .. tostring(said[name])) end
	eq(table.concat(bad, "\n  "), "", "the card fits")
end

for _, locale in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	test("say thanks layout: the card fits in " .. locale, function()
		shoot(locale ~= "enUS" and locale or nil, { w = 1920, h = 1080, ui = 1, scale = 1 })
	end)
end

test("say thanks layout: the question and the line under it stay apart in Korean at the largest window", function()
	shoot("koKR", { w = 2662, h = 2089, ui = 0.7353, scale = 2.2 })
end)

test("say thanks layout: the card fits on a small screen and at Wuber's largest size", function()
	shoot(nil, { w = 1366, h = 768, ui = 1, scale = 1 })
	shoot(nil, { w = 1920, h = 1080, ui = 1, scale = 1.3 })
end)
