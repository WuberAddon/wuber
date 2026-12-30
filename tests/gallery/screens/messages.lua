-- Driver: "Messages" (UI/Driver/Messages.lua): the list, and the editor of one message in each thing it can say. Wide, the editor
-- stands beside the list: its words are looked for in the whole window.
local function any(...)
	local list = { ... }
	for i, words in ipairs(list) do list[i] = { words, anywhere = true } end
	return list
end
local function editor(kind, more)
	return function(g)
		g.W.Driver.ShowScreen("messages", kind)
		g.wait(1)
		if more then more(g, g.W.Driver.ui.subs.messages) end
		g.wait(1)
	end
end
local function typed(words) -- as a player types it
	return function(_, v)
		v.editor.field.edit:SetText(words)
		v:Typed()
	end
end
local function reveal(name)
	return function(_, v) v.editor:Reveal(v.editor[name]) end
end
-- Simple: a message picked in the list, as a player gets there
local function pick(kind, more)
	return function(g)
		local v = g.W.Driver.ui.subs.messages
		for _, b in ipairs(v.easy.lines) do if b.id == kind then g.click(b) end end
		g.wait(1)
		if more then more(g, v) end
		g.wait(1)
	end
end
local FOLDED = { "folded" }

return {
	id = "messages",
	title = "Messages",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Messages.lua" },
	parent = "window",
	words = { folded = 110, unfolded = 180 },
	data = function(g)
		local d, W = g.data or {}, g.W
		W.SetAdvanced(d.simple ~= true)
		for kind, words in pairs(d.own or {}) do W.Drive.SetTemplate(kind, words) end
		for _, kind in ipairs(d.auto or {}) do W.Drive.SetLineOn(kind, true) end
		if d.payee then W.Drive.PayeeKey = function() return d.payee end end
		if d.hour then W.Drive.WuberHourActive = function() return true end end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("messages")
	end,
	frame = function(g) return g.W.Driver.ui.subs.messages.frame end,
	-- (what lies across the edge of the page that scrolls: tests/layout/allow.lua, and tests/v3_messages/edge_test.lua reaches all of it)
	states = {
		{ id = "list", title = "the seventeen messages", shows = { "Messages", "Greeting", "Price", "Offer", "You're next" } },
		{ id = "list_end", title = "the list's last ones", after = function(g)
			local s = g.W.Driver.ui.subs.messages.cards.scroll
			s:ScrollTo(s.max, true)
			g.wait(1)
		end, shows = { "Messages", "Ask a summoner", "Raid: summon coming", "Raid: click the portal" } },
		{ id = "greet", title = "Wuber's own words, and the switch that is off", after = editor("greet"),
			shows = any("Greeting", "As the rider reads it", "Your message", "Click to add", "Reset to default", "Save") },
		{ id = "own", title = "the driver's own words", data = { own = { thanks = "Cheers {name}, safe travels! Whisper {keyword} next time." } }, after = editor("thanks"),
			shows = any("Thanks", "As the rider reads it", "{name}", "Reset to default", "Save") },
		{ id = "auto", title = "the switch of You're next is on", data = { auto = { "next" } }, after = editor("next", reveal("auto")),
			shows = any("You're next", "Send You're next by itself", "Save") },
		{ id = "payee", title = "a crew mate gets the gold", data = { payee = "bea jones" },
			after = editor("pay", function(g, v) typed(g.W.Drive.TEMPLATES.pay)(g, v) end), -- (untouched, the box has the words that go out: nothing to explain)
			shows = any("Welcome, please pay", "As the rider reads it", "%s takes the gold, so Wuber uses its own words.", "Save") },
		{ id = "spam", title = "words the spam check refuses", after = editor("offer", typed("Summons and gold at www.example.com, 123456789")),
			shows = any("Offer", "The spam check would refuse this (%s). Change the words.", "Reset to default") },
		{ id = "refused", title = "too long: Save said no", after = editor("greet", function(g, v)
			typed(("Your summon is on its way, stay where you are. "):rep(5))(g, v)
			g.click(v.editor.save)
		end), shows = any("Greeting", "Not saved: %s", "Save") },
		{ id = "advert", title = "the advert, Wuber's line", after = editor("advert"),
			shows = any("My advert line", "Sent %s. Wuber adds %s in front.", "As the rider reads it", "Reset to default", "Save") },
		{ id = "hour", title = "the driver's own advert while WUBER HOUR runs", data = { own = { advert = "Summons to {dest}, {price}. Quick and friendly!" }, hour = true },
			after = editor("advert"), shows = any("My advert line", "During WUBER HOUR Wuber posts its own line instead of yours.", "Save") },
		{ id = "tip", title = "the advert's note", after = editor("advert", reveal("tip")),
			shows = any("Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you.") },
		{ id = "simple", title = "Simple: the four lines a driver changes", data = { simple = true }, views = FOLDED,
			shows = { "Messages", "Greeting", "Welcome, please pay", "Thanks", "My advert line" } },
		{ id = "simple_more", title = "Simple: and the others", data = { simple = true }, views = FOLDED, after = function(g)
			local v = g.W.Driver.ui.subs.messages
			v.column:Reveal(v.easy.more)
			g.wait(1)
			g.click(v.easy.more)
			g.wait(1)
			v.column:Reveal(v.easy.rows[#v.easy.rows])
			g.wait(1)
		end, shows = { "Messages", "Raid: click the portal" } },
		{ id = "simple_thanks", title = "Simple: Wuber's words, one click later", data = { simple = true }, views = FOLDED, after = pick("thanks"),
			shows = { "Thanks", "The coloured words fill themselves in.", "+ Name", "+ Price", "+ Place", "Done" } },
		{ id = "simple_own", title = "Simple: the driver's own words", data = { simple = true, own = { thanks = "Cheers {name}, enjoy {dest}! See you next time." } }, views = FOLDED,
			after = pick("thanks"), shows = { "Thanks", "Back to the usual words", "Done" } },
		{ id = "simple_pay", title = "Simple: a crew mate gets the gold", data = { simple = true, payee = "bea jones", auto = { "pay" } }, views = FOLDED,
			after = pick("pay"), shows = { "Welcome, please pay", "Done" } },
		{ id = "simple_spam", title = "Simple: words the spam check refuses", data = { simple = true }, views = FOLDED,
			after = pick("greet", typed("Summons and gold at www.example.com, 123456789")),
			shows = { "Greeting", "The spam check would refuse this (%s). Change the words.", "Back to the usual words", "Done" } },
		{ id = "simple_advert", title = "Simple: the advert", data = { simple = true }, views = FOLDED, after = pick("advert"),
			shows = { "My advert line", "+ Price", "+ Place", "Done" } },
		{ id = "simple_hour", title = "Simple: the driver's own advert while WUBER HOUR runs", views = FOLDED,
			data = { simple = true, own = { advert = "Summons to {dest}, {price}. Quick and friendly!" }, hour = true }, after = pick("advert"),
			shows = { "My advert line", "During WUBER HOUR Wuber posts its own line instead of yours.", "Done" } },
	},
}
