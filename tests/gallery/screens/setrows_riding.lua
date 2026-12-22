-- Settings: Riding, what every player sees (UI.Settings.Rows, Mod.Data "riding").
local function data(g)
	local W, d = g.W, g.data or {}
	W.SetAdvanced(false)
	for _, name in ipairs(d.hidden or {}) do W.HideDriver(name) end
	W.db.onlyWhenOpened = d.quiet
	W.db.bookMaxGold = d.gold
	if d.off then
		for _, id in ipairs({ "flightMapCard", "suggestions", "nextStop", "weeklyRecap", "newsCard", "favOnline", "showDriverNotes", "ballerShades", "glowMine" }) do W.db[id] = false end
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
		{ id = "first", title = "a new player", shows = { "Login tips", "Replay", "Most I'll pay for a one-tap ride", "per summon", "Suggestions" } },
		{ id = "changed", title = "quiet, a high limit, most of it off", data = { quiet = true, gold = 20, off = true }, shows = { "Only when I open it", "Most I'll pay for a one-tap ride" } },
		{ id = "suggestions", title = "what may come up", after = to("flightOffers"), shows = { "Flight offers", "Next stop rides" } },
		{ id = "drivers", title = "drivers, two of them hidden", data = { hidden = { "Bob", "Ann" } }, after = to("showDriverNotes"),
			shows = { "Drivers", "Hidden drivers", "Show all" } },
		{ id = "heard", title = "sellers in chat, and Eats for a buyer", after = to("heardSellers"), shows = { "Heard in chat", "Show sellers heard in chat" } },
		{ id = "extras", title = "the rest", after = to("stowOff"), shows = { "Extras", "Stowaways", "Show my GLOW UP" } },
		{ id = "extras_off", title = "the rest, Stowaways off", data = { off = true }, after = to("stowOff"), shows = { "Extras", "Stowaways" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "changed,first", words = { "A note with a Ride button when a favourite starts driving.", "Favourite drivers online" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "drivers", words = { "Only the player you just whispered from \"Heard in chat\", once, for 5 minutes.", "A card after a summon from a seller you found in \"Heard in chat\".", "Accept the invite of a seller I whispered", "Wuber Eats", "You found %s in \"Heard in chat\"" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "extras,extras_off", words = { "Food and water offers" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "heard", words = { "Show when Mages are delivering" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "suggestions", words = { "Next stop rides", "Offer a ride when your next quest step is near an open driver." }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
