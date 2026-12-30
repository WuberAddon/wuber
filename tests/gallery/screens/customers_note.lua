-- Driver: a customer's Note sheet (UI/Driver/Customers.lua), one state for each thing it can say.
local Made = assert(loadfile("tests/v3_customers/scene.lua"))()
local NAME = "Dan Reeve"
local function sheet(g) return g.W.Driver.ui.sheets.note end
local function rider(o)
	local c = { name = NAME, rides = 2, ago = 600 }
	for k, v in pairs(o or {}) do c[k] = v end
	return { list = { c }, name = c.name }
end
local function type(text)
	return function(g)
		sheet(g).field:SetText(text)
		g.wait(1)
	end
end
local SHEET = { NAME, "Only you and your own windows see notes. Never the rider.", "Save" }
local function with(...)
	local out = { unpack(SHEET) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end

-- "Remove note?" and "Saved" last a few seconds: their timers end here, so the sheet stands still for every look's picture
local function hold(g)
	g.wait(0.2)
	local m = g.W.Mod("UI.Driver.Customers").Kept.note
	m.turn = m.turn + 1
end

return {
	id = "customers_note",
	title = "A customer's note",
	side = "driver",
	class = "WARLOCK",
	spot = "Orgrimmar",
	files = { "UI/Driver/Customers.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 90 },
	data = function(g) Made.set(g, g.data) end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.W.Driver.ShowSheet("note", { name = g.data.name })
		g.wait(1)
	end,
	frame = function(g) return sheet(g).frame.card end,
	states = {
		{ id = "new", title = "no note yet", data = rider(), shows = with("Your note", "Anything you want to remember (200 letters)", "Block") },
		{ id = "norides", title = "asked, never rode", data = rider({ rides = 0 }), shows = with("No rides with you yet") },
		{ id = "note", title = "a note, a request in the queue", data = rider({ rides = 14, copper = 6500, note = "Tips well, always Orgrimmar.", state = "lead", getapp = true }),
			shows = with("Your note · %s") },
		{ id = "ride", title = "a ride that can be given away", data = rider({ rides = 14, copper = 6500, state = "joined" }), shows = with("Gift ride", "Block") },
		{ id = "gifted", title = "gifted", data = rider({ gift = true }),
			shows = { NAME, { "Gifted %s", part = true }, "Block", "Save" } },
		{ id = "owes", title = "left owing", data = rider({ owes = true }),
			shows = with("Don't serve again until %s") },
		{ id = "blocked", title = "blocked, held", data = rider({ held = true, blocked = "didn't pay" }), shows = with("Blocked", "Unblock", "Don't serve again until %s") },
		{ id = "crew", title = "one of the crew: no Block", data = (function() local d = rider({ note = "My helper" }) d.crew = { NAME } return d end)(), shows = with("Your note · %s") },
		{ id = "long", title = "two hundred letters, a long name", data = (function()
			local d = rider({ name = "Constantinex-Everlook", owes = true, blocked = "didn't pay",
				note = "Asked about the raid on Thursday night and the one after it, wants the whole group brought to Kargath by eight, pays for everybody. Likes to be asked first; never on Sundays, and always by whisper." })
			return d
		end)(), shows = { "Constantinex-Everlook", "Blocked", "Unblock", "Save" } },
		{ id = "asks", title = "Remove note?, asked once more", data = rider({ note = "Tips well" }), after = function(g)
			type("")(g)
			g.click(sheet(g).save)
			hold(g)
		end, shows = { NAME, "Remove note?" } },
		{ id = "saved", title = "Saved", data = rider(), after = function(g)
			type("Tips well")(g)
			g.click(sheet(g).save)
			hold(g)
		end, shows = { NAME, "Saved" } },
	},
	allow = {
		{ kind = "clipped", state = "long", locale = "zhCN,zhTW,koKR,deDE,frFR,ptBR", words = { "Unblock" }, reason = "the longest record, in the languages with the longest lines: the sheet scrolls, and the button lies across its lower edge" },
	},
}
