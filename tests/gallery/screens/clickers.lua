-- The Clickers tab (UI/Clickers.lua), one state for each thing it can say. The Crew page's "Ask for clickers" is in crew.lua.
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function people(list)
	local out = {}
	for i, r in ipairs(list or {}) do
		local it = { key = key(r[1]), name = r[1], place = r[2], age = r[3] or 0, mapID = 0 }
		for k, v in pairs(r[4] or {}) do it[k] = v end
		out[i] = it
	end
	return out
end
local C40, EQUAL = { rule = "clicks", caster = 40 }, { rule = "equal" }
local ASKING = {
	{ "Bea Jones", "Undercity", 20, { need = 1, split = C40 } },
	{ "Constantinex Winterbottom", "Feathermoon Stronghold", 130, { need = 2, split = EQUAL } },
	{ "Cal Brown", "Stratholme", 300, { need = 2, split = C40 } },
}
local MANY = {}
for i, n in ipairs({ "Bea Jones", "Cal Brown", "Dan Pike", "Eve Moss", "Finn Oakley", "Hal Birch", "Ida Reed", "Wolfgangbert" }) do
	MANY[i] = { n, i % 3 == 0 and "Light's Hope Chapel" or i % 2 == 0 and "Orgrimmar" or "Thunder Bluff", i * 40, { need = 1 + i % 2, split = i % 4 ~= 0 and C40 or nil } }
end
local FREE = { { "Mia Runner", "Orgrimmar", 40 }, { "Christopherx Abercrombiex", "Light's Hope Chapel", 200 } }
local HEAD = "Clickers wanted"

return {
	id = "clickers",
	title = "Clickers",
	side = "rider",
	class = "MAGE",
	files = { "UI/Clickers.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 150 },
	-- d: lock (a Warlock), crew (how many can click, me too), captain = false (in somebody's crew), addon (an old one drives), asking, on (I can
	-- click), rows, avail, offers, clicks
	data = function(g)
		local d = g.data or {}
		local W, cl, DR = g.W, g.W.Clickers, g.W.Drive
		DR.IsWarlock = function() return d.lock == true end
		DR.IsCaptain = function() return d.captain ~= false end
		DR.CrewHere = function() return d.crew or 1 end
		DR.Lock = function() return d.addon end
		cl.Asking = function() return d.asking == true end
		cl.CanAsk = function() return d.lock == true and d.crew ~= 3 and not d.asking, "crew" end
		cl.IsAvailable = function() return d.on == true end
		cl.CanAvail = function() return not d.lock or d.addon ~= nil end
		cl.List = function() return people(d.rows) end
		cl.AvailList = function() return people(d.avail) end
		cl.Offers = function() return people(d.offers) end
		W.ClickTotal = function() return d.clicks or 0 end
	end,
	open = function(g) g.UI.SelectTab("Clickers") end,
	frame = function(g) return g.UI.GetTab("Clickers") end,
	states = {
		{ id = "empty", title = "nobody asks: I can click", shows = { HEAD, "Happy to click for Warlocks?", "Press \"I can click\" and Warlocks who need clickers see you and your zone for 30 minutes.",
			"No Warlock is asking for clickers right now.", "I can click" } },
		{ id = "on", title = "listed as a clicker, nobody asks", data = { on = true, clicks = 37 }, shows = { HEAD, "I can click",
			"Warlocks who need clickers see you and your zone. If one adds you, accept the crew offer in your Wuber.", "No Warlock is asking for clickers right now." } },
		{ id = "wanted", title = "three Warlocks ask, one of them was offered to", data = { clicks = 1, rows = { ASKING[1], { ASKING[2][1], ASKING[2][2], 130, { need = 2, split = EQUAL, offered = true } }, ASKING[3] } },
			shows = { HEAD, "Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew.", "Bea Jones", "Offer to click", "Offered",
				"suggested split: equal shares", "I can click" } },
		{ id = "wanted_end", title = "the end of that page", data = { clicks = 1, rows = ASKING }, after = function(g)
			local b = g.UI.ClickersBoard.Board()
			b.scroll:ScrollTo(9999, true)
		end, shows = { "These Warlocks can't summon yet. To book a ride, use the Ride tab.", "Happy to click for Warlocks?", "I can click" } },
		{ id = "wanted_one", title = "one Warlock asks, with an older Wuber (no split)", data = { rows = { { "Bea Jones", "Undercity", 20, { need = 1 } } } }, shows = { HEAD, "Bea Jones", "Offer to click", "I can click" } },
		{ id = "wanted_many", title = "eight ask, and I am listed as a clicker", data = { on = true, rows = MANY }, shows = { HEAD, "I can click", "Bea Jones" } },
		{ id = "need", title = "a Warlock with one clicker there: I need clickers", data = { lock = true, crew = 2 },
			shows = { HEAD, "Need clickers yourself?", "Players with the Clickers board see that you need clickers. Riders don't see you until your crew is complete.", "I need clickers" } },
		{ id = "need_some", title = "the same with clickers available and another Warlock asking", data = { lock = true, crew = 1, avail = FREE, rows = { ASKING[1] } },
			shows = { HEAD, "Need clickers yourself?", "Clickers available", "Mia Runner", "Add to crew", "I need clickers" } },
		{ id = "asking", title = "asking, nobody yet", data = { lock = true, crew = 1, asking = true },
			shows = { HEAD, "Ask for clickers", "You show on other players' Clickers tab. Riders see you once 2 clickers are in your group." } },
		{ id = "asking_offers", title = "asking: an offer, and two clickers available", data = { lock = true, crew = 2, asking = true, offers = { { "Dan Pike" } }, avail = FREE },
			shows = { HEAD, "Ask for clickers", "Offers to click", "Dan Pike", "wants to click", "Add to crew" } },
		{ id = "crew", title = "in somebody's crew: the reason", data = { lock = true, captain = false }, shows = { HEAD, "Need clickers yourself?", "You're in a crew: your captain asks for clickers." } },
		{ id = "crew_rows", title = "the same while another Warlock asks", data = { lock = true, captain = false, rows = { ASKING[2] } }, shows = { HEAD, "You're in a crew: your captain asks for clickers.", "Offer to click" } },
		{ id = "ready", title = "a Warlock whose crew is complete", data = { lock = true, crew = 3, clicks = 12 }, shows = { HEAD, "Crew ready", "No Warlock is asking for clickers right now." } },
	},
	-- (looked at in English, German and Russian; in the other languages another line may stand at the edge)
	allow = {
		{ kind = "clipped", state = "wanted,wanted_end", locale = "zhCN", words = { "Offer to click" }, reason = "the button of the row at the edge of the page, which scrolls" },
		{ kind = "clipped", state = "wanted_end", words = { "Warlocks who need people to click their summoning portal. Offer to click and they can invite you to their crew." }, reason = "the words over the list, scrolled away: the page is at its end" },
		{ kind = "clipped", state = "wanted_end", locale = "deDE", words = { { "just now", part = true } }, reason = "the row at the edge of the page, which scrolls" },
		{ kind = "clipped", state = "wanted_one", locale = "deDE", words = { "Press \"I can click\" and Warlocks who need clickers see you and your zone for 30 minutes." }, reason = "the words at the lower edge of the page, which scrolls; the button they speak of is pinned under them" },
		{ kind = "clipped", state = "wanted_many", words = { "needs 2 clickers", "Dan Pike" }, reason = "the row at the edge of the page, which scrolls" },
		{ kind = "clipped", state = "wanted_many", locale = "deDE", words = { "suggested split: clickers share %d%%" }, reason = "the row at the edge of the page, which scrolls" },
		{ kind = "clipped", state = "wanted_many", locale = "ruRU", words = { { "needs %d clicker", part = true } }, reason = "the row at the edge of the page, which scrolls" },
		{ kind = "clipped", state = "asking_offers", words = { "Christopherx Abercrombiex" }, reason = "the row at the edge of the page, which scrolls" },
	},
}
