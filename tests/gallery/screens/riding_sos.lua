-- Riding SOS preview and floating icon, using the real button click and an ordinary demo offer.
local function open(g)
	local W = g.W
	W.db.ridingSOSPosition = { x = 185, y = g.env.UIParent:GetHeight() / 2 - 155 }
	W.SetFeature("ridingsos", true)
	local sos = W.Mod("Features.RidingSOS.SOS")
	sos.SettingsGroup("riding").rows[1].commit(true)
	sos.SetIcon(g.data.icon or "1")
	local key = W.Key("Bramble")
	local list = W.drivers
	list[key] = { key = key, name = "Bramble", addr = "Bramble", state = "open", team = 3, seats = 1,
		queue = 0, price = 12500, dest = "Sun Rock Retreat", destOk = true, heard = W.Now() }
	local button = sos.Views()
	g.click(button)
	g.wait(0.25)
end

return {
	id = "riding_sos", title = "Riding SOS confirmation", side = "rider", parent = "screen",
	files = { "Features/RidingSOS/SOS.lua" },
	class = "WARRIOR", views = { "folded" }, open = open,
	frame = function(g)
		local button, card = g.W.Mod("Features.RidingSOS.SOS").Views()
		if g.data.button then return button end
		return card
	end,
	states = {
		{ id = "confirm", title = "Review a fare", data = { icon = "3" },
			shows = { "Confirm SOS ride", { "Bramble", part = true }, { "Quoted fare 1g 25s", part = true }, { "Click SOS again to confirm.", part = true } } },
		{ id = "icon1", title = "Floating icon one", data = { icon = "1", button = true }, shows = { "6" } },
		{ id = "icon2", title = "Floating icon two", data = { icon = "2", button = true }, shows = { "6" } },
		{ id = "icon3", title = "Floating icon three", data = { icon = "3", button = true }, shows = { "6" } },
	},
}
