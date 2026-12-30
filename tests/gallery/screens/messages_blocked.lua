-- Driver: "Blocked" (UI/Driver/Messages.lua): nobody, a few players, more than are drawn, and the search.
local WHY = { "didn't pay", "blocked by hand", "" }
local function block(g, name, reason, ago) g.W.Drive.db.blocklist[name:lower()] = { name = name, reason = reason, at = g.env.GetServerTime() - ago } end
local function search(words)
	return function(g)
		local v = g.W.Driver.ui.subs.blocked
		v.search:SetText(words)
		v.update()
		g.wait(1)
	end
end

return {
	id = "messages_blocked",
	title = "Blocked",
	side = "driver",
	files = { "UI/Driver/Messages.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 100 },
	data = function(g)
		local d = g.data or {}
		g.W.Drive.SetOpt("autoBlock", d.auto ~= false)
		for i, name in ipairs(d.names or {}) do block(g, name, WHY[(i - 1) % #WHY + 1], i * 90000) end
		for i = 1, d.many or 0 do
			block(g, "Rider " .. string.char(97 + math.floor(i / 26)) .. string.char(97 + i % 26), WHY[i % 3 + 1], i * 5000)
		end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("blocked")
	end,
	frame = function(g) return g.W.Driver.ui.subs.blocked.frame end,
	allow = {
		{ kind = "reach", state = "many_end", key = "%(Forms%.lua%) Button reach$", reason = "the check turns the wheel 60 times, one row each; the first of the 100 rows is further up than that" },
	},
	states = {
		{ id = "nobody", title = "nobody; riders who leave without paying are blocked by themselves", shows = { "Blocked", "Nobody blocked",
			"Players Wuber won't invite or summon. Your crew shares this list.", "Type a name above and click Block. Riders who leave without paying are blocked by themselves." } },
		{ id = "nobody_off", title = "nobody; that switch is off", data = { auto = false }, shows = { "Blocked", "Nobody blocked",
			"Type a name above and click Block. Riders who leave without paying are not blocked by themselves: that switch is off in Settings." } },
		{ id = "few", title = "three players, one with no reason", data = { names = { "Mia Stone", "Wolfgangbert", "Eve Night" } }, shows = { "Blocked", "Mia Stone", "Eve Night", "Unblock" } },
		{ id = "many", title = "more players than are drawn", data = { many = 130 }, shows = { "Blocked", "Unblock", "Scroll for %d more" } },
		{ id = "many_end", title = "the end of a long list", data = { many = 130 }, after = function(g)
			local s = g.W.Driver.ui.subs.blocked.rows.scroll
			s:ScrollTo(s.max, true)
			g.wait(1)
		end, shows = { "Blocked", "Unblock", "%d more: search by name" } },
		{ id = "found", title = "a search", data = { names = { "Mia Stone", "Wolfgangbert", "Eve Night" } }, after = search("wolf"), shows = { "Blocked", "Wolfgangbert", "Unblock" } },
		{ id = "add", title = "a name typed: Block puts it on the list", data = { names = { "Mia Stone" } }, after = search("Zed Carter"), shows = { "Blocked", "Block", "Nobody by that name." } },
		{ id = "none", title = "a search without a hit", data = { names = { "Mia Stone" } }, after = search("zed"), shows = { "Blocked", "Nobody by that name." } },
	},
}
