-- Settings: Riding, what every player sees (UI.Settings.Rows, Mod.Data "riding"); with adv, its rows that wait for Advanced mode too.
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(d.adv == true)
	if d.sos then W.SetFeature("ridingsos", true) end
	for _, name in ipairs(d.hidden or {}) do W.HideDriver(name) end
	W.db.onlyWhenOpened = d.quiet
	if d.off then
		for _, id in ipairs({ "flightMapCard", "suggestions", "favOnline", "showDriverNotes", "ballerShades", "glowMine" }) do W.db[id] = false end
		W.db.birdTip, W.db.flightOffers, W.db.stowOff = false, false, true
	end
end
local function to(id) -- the row at the top of the view
	return function(g)
		local st = g.UI.settings
		local r = g.W.Mod("UI.Settings.Rows").Shown("riding").rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(2)
	end
end
return {
	id = "setrows_riding", title = "Settings: Riding", side = "settings",
	words = { folded = 110, unfolded = 130 }, -- (a page of settings says what each of them does)
	views = { "folded" }, -- (wide shows more than the simple list: setrows_riding_advanced)
	files = { "UI/Settings/Rows.lua" },
	class = "WARRIOR",
	open = function(g) g.UI.OpenSettings("riding") end,
	frame = function(g) return g.UI.settings.riding end,
	data = data,
	states = {
		{ id = "sos", title = "Riding SOS controls", data = { sos = true }, after = to("sosEnabled"),
			shows = { "Enable SOS", "SOS icon", "Maximum SOS fare" } },
		{ id = "first", title = "a new player", shows = { "No pop-ups", "Flight offers" } },
		{ id = "changed", title = "quiet, most of it off", data = { quiet = true, off = true }, shows = { "No pop-ups", "Flight offers" } },
		{ id = "suggestions", title = "Advanced: what may come up", data = { adv = true }, after = to("flightOffers"), shows = { "Flight offers", "Suggestions" } },
		{ id = "drivers", title = "Advanced: drivers, two of them hidden", data = { adv = true, hidden = { "Bob", "Ann" } }, after = to("showDriverNotes"),
			shows = { "Drivers", "Blocked drivers", "Unblock all" } },
		{ id = "heard", title = "Advanced: sellers in chat, and Eats for a buyer", data = { adv = true }, after = to("heardSellers"), shows = { "Heard in chat", "Show sellers heard in chat" } },
		{ id = "simple_end", title = "the rest of the page, a driver hidden", data = { hidden = { "Bob", "Ann" } }, after = to("stowOff"), shows = { "Blocked drivers", "Extras", "Stowaways" } },
		{ id = "extras", title = "Advanced: the rest", data = { adv = true }, after = to("stowOff"), shows = { "Extras", "Stowaways", "Show my GLOW UP" } },
		{ id = "extras_off", title = "the rest, Stowaways off", data = { off = true }, after = to("stowOff"), shows = { "Extras", "Stowaways" } },
	},
	allow = {
		{ kind = "clipped", state = "extras", words = { "Auto-accept my driver's invite", "Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "extras_off", words = { "Only your rides, payments, invites, watched places and warnings still come up." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "changed,first", words = { "Show" }, reason = "it crosses an edge of the page, which scrolls" },
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "changed,first", words = { "Wuber Eats: on/off", "Mages deliver conjured water and food to you." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "drivers", words = { "Only the player you just whispered from \"Heard in chat\", once, for 5 minutes.", "A card after a summon from a seller you found in \"Heard in chat\".", "Accept the invite of a seller I whispered", "Wuber Eats", "You found %s in \"Heard in chat\"" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "heard", words = { "Show when Mages are delivering" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "extras", words = { "Share drivers with my guild and group", "Hidden messages ask your guild and group which Wuber drivers they know. Nothing shows in chat." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "extras_off,simple_end", words = { "Suggestions", "heading: Suggestions", "Flight offers", "A summon that beats flying: beside the flight map and on it.", "Favourite drivers online", "A note with a Ride button when a favourite starts driving." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "suggestions", words = { "Drivers", "Heard in chat", "Show drivers' notes", "Suggestions", "Offer a ride when your next quest step is near an open driver.",
			"The short line a driver adds under their place.", "Sort and Open now buttons", "Show them above the drivers on Ride home." }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
