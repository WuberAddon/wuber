-- Settings: Driving, the rows of Advanced mode (UI.Settings.Pages, Mod.Data "drivingAdv"), one state for each card.
local function to(id, act)
	return function(g)
		local st, Rows = g.UI.settings, g.W.Mod("UI.Settings.Rows")
		if act then act(st, g) end
		g.wait(5) -- (a toast is gone again)
		local r = Rows.Shown("drivingAdv", g.W.Mod("UI.Settings.Pages")).rows[id]
		if r == r.group.rows[1] and r.group.head then r = r.group.head end -- (with its heading)
		st.scrollTarget = math.max(st.scrollMin or 0, math.min(st.scrollMax or 0, st.scroll + st.clip:GetTop() - r:GetTop() - 8))
		g.wait(1)
	end
end
local function put(id, v) return function(_, g) g.UI.Act(g.W.Mod("UI.Settings.Pages"), "set", { id = id, value = v }) end end
return {
	id = "setdriving_advanced", title = "Settings: Driving, Advanced", side = "settings", class = "WARLOCK",
	files = { "UI/Settings/Pages.lua" },
	open = function(g) g.UI.OpenSettings("driving") end,
	frame = function(g) return g.UI.settings.driveAdv end,
	data = function(g)
		local d, W = g.data or {}, g.W
		W.SetAdvanced(true)
		local o = W.Drive.opts()
		for k, v in pairs(d.opts or {}) do o[k] = v end
		if d.member then W.Drive.IsCaptain = function() return false end end
	end,
	words = { folded = 150, unfolded = 190 }, -- (a page of settings says what each of them does; wide, the shell's list of pages stands beside it: 25 words)
	states = {
		{ id = "public", after = to("drive.autoPublic"), shows = { "Public chat", "Invite public chat riders", "Whisper back to public requests" } },
		{ id = "channels", title = "no whispers back: portal requests wait for that", data = { opts = { autoReply = false } }, after = to("drive.answerPortals"),
			shows = { "Also answer portal requests", "Chat channels", "Read these", "Advertise in these" } },
		{ id = "tester", title = "a line was typed", after = to("drive.keywords", put("drive.lineTest", "lf summon paying 70s")),
			shows = { "Request words", "What would this line do?" } },
		{ id = "price", after = to("drive.lowestPrice"), shows = { "Price", "Lowest price I accept", "Empty: lower offers are skipped." } },
		{ id = "price_told", title = "the setup's other answer: tell them my price", data = { opts = { skipLowOffers = false } }, after = to("drive.skipLowOffers"),
			shows = { "Skip requests that offer less than my price", "Lowest price I accept" } },
		{ id = "price_open", title = "lower offers are heard, down to a price", after = to("drive.lowestPrice", put("drive.lowestPrice", "1g 50s")),
			shows = { "Lowest price I accept", "Regulars: rides needed", "WUBER HOUR" } },
		{ id = "inviting", after = to("drive.maxGroup"), shows = { "Group size", "Pause driving when I am away, in an instance or on a flight" } },
		{ id = "trades", after = to("drive.whisperMode"), shows = { "How whispers leave", "Chat box", "Whisper to riders already in a group" } },
		{ id = "leavers", title = "in somebody else's crew", data = { member = true }, after = to("drive.acceptUnder"),
			shows = { "Count a smaller payment as paid", "Follows your driver's setting.", "Riders who leave without paying", "Block quietly" } },
		{ id = "summoning", after = to("drive.lowShards"), shows = { "Warn me at this many shards", "Call out summons in group chat" } },
		{ id = "spell", after = to("drive.raidsum"), shows = { "Auto-block summon scroll abusers", "Summoning spell name" } },
		{ id = "crew", after = to("drive.chooseCaster"), shows = { "Crew", "Choose who summons", "Open with my crew on call" } },
		{ id = "crew_choose", title = "the captain chooses who summons", data = { opts = { chooseCaster = true } }, after = to("drive.chooseCaster"),
			shows = { "Choose who summons", "Who summons?", "Take turns" } },
		{ id = "accounts", after = to("ownWindow"), shows = { "My other account", "My own window", "Alert character", "Test", "This is my alert window", "Forget" } },
		{ id = "note", title = "a note was refused", after = to("driverNote", put("driverNote", "WTS gold www.cheap.com")), words = { folded = 310, unfolded = 340 }, -- (what riders see about a driver: it is said in full)
			shows = { "Note for riders", "Every Wuber user on your realm and faction sees this while you are open." } },
		{ id = "listed", after = to("starter"), shows = { "List me in Wuber's starter list", "Show ride passphrase" } },
		{ id = "button", after = to("drive.onScreen"), shows = { "Big button on screen", "When riders wait", "Big button size", "Fit", "Driving window size" } },
		{ id = "button_end", after = to("drive.locked"), shows = { "Lock the big button", "Reset place", "Typed commands: /wuber drive help" } },
	},
	allow = {
		-- (one long page that scrolls: what stands at an edge of the view is cut there, in one language or another)
		{ kind = "clipped", state = "public", words = { "0: never", "Advert reminder" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "tester", words = { "%s: on.", "Lowest price I accept", "Skip requests that offer less than my price" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "price_open", words = { "Pause driving when I am away, in an instance or on a flight" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "trades", words = { "Off: they're asked for the rest.", "Opening the trade for a rider who landed" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "leavers", words = { "%d shards", "Call out summons in group chat" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "spell", words = { "Accepting your crew's invites", "Open with my crew on call" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "note", words = { "List me in Wuber's starter list", { "While you are open as a driver, every Wuber user on your realm and faction can see: your character's name and service name, that you are online, the place you stand in and where on its map, your price, whether you are free, busy or paused, how many are waiting and whether your group is full, who summons for you when that is another character, your PvP danger warning while there is one, your badge, your average summon time and summon count, your note, which Wuber version you use, and, with List me on, your name in the next release's starter list. While you are closed, your Wuber sends nothing about you. Riders who heard you in the last 14 days remember your name and the place you were at, so they can ask you again. Their Wuber also passes your name to other Wuber users so those can ask whether you are open (they see you only if you answer): for 30 minutes after it last heard you and, unless you turn off \"List me in Wuber's starter list\", for 24 hours (a Wuber founder's for 30 days). That switch also keeps the place (never your name) out of \"Seen in the last 48 hours\" on their screen.", part = true }, "Your name ships in the next Wuber release so new riders can find you." }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "button_end", words = { "большая кнопка", "The big button" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "channels", words = { "Listing people who ask for a summon in public chat" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "price", words = { "Invite" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "summoning", words = { "Asking the raid to click the portal", "Auto-block summon scroll abusers" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "crew", words = { "A character on another account.", "Sharing notes with your own accounts" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "listed", words = { "Reset", "Small" }, reason = "it crosses an edge of the page, which scrolls" },
		{ kind = "clipped", state = "inviting", words = { "Whispers and group lines Wuber writes for you go out in English, for realms with players of many languages.", "Write to other players in English" }, reason = "it crosses an edge of the page, which scrolls" },
		-- (tests/v3_setdriving/screen_test.lua turns the wheel until each control of this page is in view, from both ends)
		{ kind = "words", state = "listed", key = "^words$", locale = "koKR", reason = "the long note over this place on the page is scrolled out but for its last edge, and counts whole" },
		{ kind = "reach", state = "note,listed,button,button_end", key = "^Rows%.lua:%d+%(Widgets%.lua%) switch reach$", reason = "a switch near the top, seen from the end of the page: it is further away than the 60 turns of the wheel the check makes, and more turns reach it" },
	},
}
