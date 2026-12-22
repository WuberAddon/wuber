-- Driver: "Places right now", the page over the Drive tab (UI/Driver/Demand.lua), one state for each thing it can say.
local MIN = 60
local function place(name, status, o)
	local e = { place = name, status = status, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 0 }
	for k, v in pairs(o or {}) do e[k] = v end
	return e
end
local function wanted() return place("Gadgetzan", "nodriver", { bountyRiders = 3, bountyLow = 5000, bountyHigh = 10000, bountyNewest = 2 * MIN }) end
local function busy() return place("Thunder Bluff", "busy", { drivers = 2, waiting = 5, lo = 20000, hi = 30000 }) end
local function here(mine) return place("Undercity", "open", { drivers = 1, askedHour = 4, lo = 7500, hi = 7500, mine = mine }) end
local function asked() return place("Everlook", "nodriver", { askedHour = 2 }) end
local function crowded() return place("Kargath", "crowded", { drivers = 7, lo = 10000, hi = 40000 }) end
local function many()
	local out = { wanted(), busy(), here(), asked(), crowded() }
	for _, name in ipairs({ "Booty Bay", "Ratchet", "Tarren Mill", "Moonglade", "Orgrimmar", "Light's Hope Chapel", "Camp Mojache", "Freewind Post" }) do
		out[#out + 1] = place(name, "open", { drivers = 2, waiting = 1, lo = 10000, hi = 25000 })
	end
	return out
end
local function pick(label)
	return function(g)
		local Page = g.UI.drive.screens.places
		for _, chip in ipairs(Page.chips) do if chip.label:GetText() == g.W.L[label] then g.click(chip) g.wait(1) return end end
		error("no sort called " .. label)
	end
end
local BOARD = { "Places right now", "Where riders are waiting or asking", "Busy & few drivers", "Most waiting", "No driver yet" }
local function with(...)
	local out = { unpack(BOARD) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end

local FOOT = "Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours."

return {
	id = "places",
	title = "Places right now",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Demand.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 100 },
	data = function(g)
		g.W.DriverList.PlaceSummary = function() return g.data or {} end
		g.W.DestHere = function() return "Undercity" end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("places")
	end,
	frame = function(g) return g.UI.drive.screens.places.frame end,
	states = {
		{ id = "empty", title = "nothing heard", shows = with("No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here.") },
		{ id = "mixed", title = "one of each kind", data = { wanted(), busy(), here(), asked(), crowded() }, shows = with("Gadgetzan", "Thunder Bluff", "No driver", "Busy", "Open", "Go there", "Serve it") },
		{ id = "mine", title = "I summon here", data = { here(true) }, shows = with({ "Undercity", part = true }, "Open") },
		{ id = "waiting", title = "most waiting", data = { wanted(), busy(), here(), asked(), crowded() }, after = pick("Most waiting"), shows = with("Thunder Bluff", "Go there") },
		{ id = "nodriver", title = "no driver yet", data = { wanted(), busy(), here(), asked() }, after = pick("No driver yet"), shows = with("Gadgetzan", "Everlook", "Go there") },
		{ id = "manned", title = "no driver yet, but every place has one", data = { busy() }, after = pick("No driver yet"), shows = with("Every active place has a driver right now.") },
		{ id = "travel", title = "the travel note", data = { wanted(), busy() }, after = function(g)
			g.click(g.UI.drive.screens.places.rows[1].serve)
			g.wait(1)
		end, shows = with("Gadgetzan", "Go there", { "Travel to %s first. Wuber summons riders to where you stand.", part = true }) },
		{ id = "many", title = "more than twelve", data = many(), shows = with("Gadgetzan", "Go there") },
	},
	allow = {
		-- (the page scrolls and says so: what stands at its lower edge is cut there; which row that is depends on how tall the words are)
		{ kind = "clipped", state = "mixed,waiting,many", words = { "Everlook" }, reason = "the row at the lower edge of the page, which scrolls" },
		{ kind = "clipped", state = "mixed,travel,many", locale = "deDE", words = { "Open", "Busy", { "%d driver", part = true }, { "%d drivers", part = true } }, reason = "the row at the lower edge of the page, which scrolls" },
		{ kind = "clipped", state = "travel", words = { FOOT }, reason = "the note under the list, over the travel note in the page's foot: the page scrolls" },
	},
}
