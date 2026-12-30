-- Driver: "Customers" (UI/Driver/Customers.lua), one state for each thing it can say; wide, with the picked one's record beside the list.
local Made = assert(loadfile("tests/v3_customers/scene.lua"))()
local DAN = { name = "Dan Reeve", rides = 14, ago = 600, copper = 6500, note = "Tips well, always Orgrimmar.", gift = true }
local EVE = { name = "Eve Nightsong", rides = 2, place = "Undercity" }
local CAL = { name = "Cal Brown", rides = 1, place = "Light's Hope Chapel" }
local FEW = { DAN, EVE, CAL }
local LONG = { name = "Constantinex-Everlook", rides = 125, place = "Light's Hope Chapel", blocked = "didn't pay",
	note = "Asked about the raid on Thursday night and the one after it, wants the whole group brought to Kargath by eight, pays for everybody.", gift = true }
local function many(n)
	local out = {}
	local first, last = { "Ada", "Bram", "Cleo", "Dov", "Elin", "Finn", "Greta", "Hugo", "Ines", "Jory" }, { "Ash", "Birch", "Cole", "Dell", "Elm", "Ford", "Gale", "Hale", "Iver", "Jute", "Kerr", "Lark" }
	for i = 1, n do
		out[i] = { name = first[(i - 1) % 10 + 1] .. " " .. last[math.floor((i - 1) / 10) % 12 + 1], rides = 1 + i % 4, place = ({ "Orgrimmar", "Undercity", "Kargath" })[i % 3 + 1],
			note = i % 7 == 2 and "Regular on raid nights." or nil }
	end
	return out
end
local function page(g) return g.W.Driver.ui.subs.customers end
local function typed(text)
	return function(g)
		page(g).search:SetText(text)
		page(g).update()
		g.wait(1)
	end
end
-- (the record stands beside the page's own frame)
local function beside(...)
	local out = { "Customers", "Search by name", "Dan Reeve", "Eve Nightsong", "Cal Brown" }
	for _, s in ipairs({ ... }) do out[#out + 1] = type(s) == "table" and s or { s, anywhere = true } end
	return out
end
local HEAD = { "Customers", "Search by name", "Dan Reeve", "Eve Nightsong", "Cal Brown" }
local function with(...)
	local out = { unpack(HEAD) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end
local WIDE, NARROW = { "unfolded" }, { "folded" }

return {
	id = "customers",
	title = "Customers",
	side = "driver",
	class = "WARLOCK",
	spot = "Orgrimmar",
	files = { "UI/Driver/Customers.lua" },
	parent = "window",
	views = { "folded", "unfolded" },
	words = { folded = 110, unfolded = 190 },
	data = function(g)
		if g.data then Made.set(g, g.data) end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("customers")
		g.wait(1)
	end,
	frame = function(g) return page(g).frame end,
	states = {
		{ id = "empty", title = "nobody yet", data = { list = {} }, shows = { "Customers", "Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts." } },
		{ id = "few", title = "a note, a gift", data = { list = FEW }, shows = with({ "Tips well, always Orgrimmar.", part = true }) },
		{ id = "all", title = "everything a row can say, a long name", data = { list = { DAN, LONG, EVE, { name = "Ida Reed", rides = 3, mail = "Mail seen: 5g from Ida, 21 Nov." } } },
			views = NARROW, shows = { "Customers", "Blocked", { "pays for everybody.", part = true }, { "Mail seen: 5g", part = true } } },
		{ id = "many", title = "thirty: more than the window holds", data = { list = many(30) }, shows = { "Customers", { "Ada Ash", part = true }, "Scroll for %d more" } },
		{ id = "hundred", title = "more than a hundred", data = { list = many(120) }, views = NARROW, after = function(g)
			g.wait(2)
			local s = page(g).list.scroll
			s:ScrollTo(s.max, true)
			g.wait(1)
		end, shows = { "Customers", "%d more: search by name" } },
		{ id = "none", title = "a search without a hit", data = { list = FEW }, after = typed("x"), shows = { "Customers", "Nobody by that name." } },
		{ id = "found", title = "part of a name: one hit", data = { list = FEW }, after = typed("da"), shows = { "Customers", "Dan Reeve" } },
		{ id = "queue", title = "wide: a rider in the queue", data = { list = { { name = "Dan Reeve", rides = 2, ago = 600, state = "lead" }, EVE, CAL } }, views = WIDE,
			shows = beside("Save", "Invite to Wuber", "Block") },
		{ id = "ride", title = "wide: a ride that can be given away", data = { list = { { name = "Dan Reeve", rides = 2, ago = 600, state = "joined" }, EVE, CAL } }, views = WIDE,
			shows = beside("Save", "Gift ride", "Block") },
		{ id = "queued", title = "wide: the invite goes with the next click", data = { list = { { name = "Dan Reeve", rides = 2, ago = 600, state = "lead", getapp = true }, EVE, CAL } },
			views = WIDE, shows = beside("Next click sends", "Block") },
		{ id = "owes", title = "wide: left owing, blocked", data = { list = { { name = "Dan Reeve", rides = 2, ago = 600, owes = true, blocked = "didn't pay" }, EVE, CAL } },
			views = WIDE, shows = beside({ "Unblock", anywhere = true }) },
		{ id = "typed", title = "wide: words in the note box, not saved", data = { list = FEW }, views = WIDE, after = function(g)
			g.W.Mod("UI.Driver.Customers").side.field:SetText("Pays at the gate.")
			g.wait(1)
		end, shows = beside("Save") },
	},
	allow = {
		{ kind = "reach", state = "hundred", key = "^Customers%.lua:%d+ Button reach$", reason = "a hundred rows are more than the 60 turns of the wheel the check makes; tests/v3_customers/screen_test.lua brings the last one into view" },
	},
}
