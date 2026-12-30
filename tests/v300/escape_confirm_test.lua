-- A driver's page with nothing asked yet is not kept when the window is shut: also not when Escape shuts it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

for _, how in ipairs({ "Escape", "its icon" }) do
	test("v300 escape confirm: a window shut with " .. how .. " opens on Home, and the find log hears it once", function()
		local w = T.newWorld()
		T.driver(w, T.ANITA, { spot = "Undercity" }):slash("/wuber drive")
		local c = T.rider(w, "Pat Rider", { screenW = 1920, screenH = 1080 })
		w:advance(15)
		local UI, W = c.W.UI, c.W
		UI.Show("confirm", "Undercity")
		w:advance(2)
		eq(UI.state.screen, "confirm", "control: on a page to ask from")
		local said = {}
		local real = W.FindLog.Window
		W.FindLog.Window = function(on) said[#said + 1] = tostring(on) return real(on) end
		if how == "Escape" then
			for _ = 1, 3 do if UI.IsShown() then c:pressEscape() w:advance(1) end end
		else
			UI.Toggle()
		end
		w:advance(1)
		ok(not UI.IsShown(), "control: shut")
		eq(table.concat(said, " "), "false", "said once")
		UI.Toggle(true)
		w:advance(1)
		eq(UI.state.screen, "home")
		T.clean(w)
	end)
end
