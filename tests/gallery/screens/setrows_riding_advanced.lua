-- Settings: Riding, the rows of Advanced mode (UI.Settings.Rows, Mod.Data "ridingAdv").
local function to(id)
	return function(g)
		local st, Rows = g.UI.settings, g.W.Mod("UI.Settings.Rows")
		local r = Rows.Shown("ridingAdv").rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		if g.data then g.UI.Act(Rows, "set", { id = "thankText", value = "x" }) Rows.Shown("ridingAdv"):Do("thankText", "value", g.data) end
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(5) -- (the toast is gone again)
	end
end
return {
	id = "setrows_riding_advanced", title = "Settings: Riding, Advanced", side = "settings",
	files = { "UI/Settings/Rows.lua" },
	open = function(g) g.UI.OpenSettings("riding") end,
	frame = function(g) return g.UI.settings.ridingAdv end,
	data = function(g) g.W.SetAdvanced(true) end,
	words = { folded = 134, unfolded = 182 }, -- (what Wuber sends is said in full, on purpose; wide, the shell's list of pages stands beside it and is counted: 25 words; 4.2.1: it names the gift whisper too, 10 words more)
	states = {
		{ id = "network", after = to("groupShare"), shows = { "Share drivers with my guild and group" } },
		{ id = "driver", after = to("autoAccept"), shows = { "Your driver", "Auto-accept my driver's invite", "Leave the driver's group after I pay" } },
		{ id = "refused", title = "a thank-you that reads as a request", data = "can I get a summon to Booty Bay please", after = to("thankText"), shows = { "Whisper my driver a thank-you after I pay", "Reset" } },
		{ id = "sending", after = to("sending"), shows = { "What Wuber sends" } },
	},
	allow = {
		{ kind = "clipped", state = "network", words = { "What Wuber sends", "Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), one thank-you whisper to your driver after you pay (change or switch off in Settings), and one whisper to a rider when you gift their ride. Every other line waits for your click, unless you switched it on in Messages." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "driver,refused,sending", words = { "Share drivers with my guild and group" }, reason = "it crosses an edge of the page, which scrolls" },
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "driver", words = { "What Wuber sends", "Hidden messages: at most 12 at once, then 2 a second. One whisper back to a public request (once an hour for each person, never in combat), one thank-you whisper to your driver after you pay (change or switch off in Settings), and one whisper to a rider when you gift their ride. Every other line waits for your click, unless you switched it on in Messages.", "For time saved" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "network", words = { "In your own words (empty: sends nothing).", "Reset", "Whisper my driver a thank-you after I pay",
			{ "{driver}", part = true } }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "refused,sending", words = { "A few seconds after your payment has gone through.", "Only the driver you booked, or the Mage bringing your Wuber Eats order; nobody else." }, reason = "it crosses an edge of the page, which scrolls" },
	},
}
