-- Version 3, UI.Driver.Rows: Mod.Data for every state of a rider's row and a raider's, and what the acts do. The window is never
-- built here. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	o = o or {}
	local w = T.newWorld({ locale = o.locale })
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.SetAdvanced(o.simple ~= true)
	DR.customers = {}
	for _, c in ipairs(o.queue or {}) do DR.customers[c.key] = c end
	local Rows = W.Mod("UI.Driver.Rows")
	local function row(c, t)
		DR.customers[c.key] = c
		return Rows.Data({ view = "row", key = c.key, at = t or 1000 })
	end
	return w, W, DR, Rows, row, a
end

local function rider(o)
	local c = { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 953, price = 5000, paid = 0, order = 1 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end
local function first(it) return it.words:match("^[^\n]*") end
local function noteIds(it)
	local out = {}
	for _, n in ipairs(it.notes or {}) do out[#out + 1] = n.id end
	return table.concat(out, " ")
end

test("v3 queue data: every state has its words, its right end, its tone and its mark", function()
	local w, W, DR, _, row = driver()
	DR.GetAppState = function() return "none" end
	local paid = { state = "arrived", paid = 2000 }
	for _, s in ipairs({
		{ "queued", { state = "queued" }, "in the queue", "0:47", "quiet", "idle" },
		{ "invited", { state = "invited", invitedAt = 990 }, "invited", "0:10", "quiet", "idle" },
		{ "joined", {}, "ready to summon", nil, "white", "ready" },
		{ "failed", { summonFailed = true }, "summon again", nil, "warn", "trouble" },
		{ "summoning", { state = "summoning", caster = W.myKey }, "summoning (you)", nil, "good", "portal" },
		{ "waiting", { state = "waiting", endAt = 995 }, "has the summon window", "0:05", "good", "portal" },
		{ "walked", { state = "arrived", walked = true }, "is here (no ride)", nil, "quiet", "idle" },
		{ "gifted", { state = "arrived", gifted = true }, "Gifted", "50s", "good", "idle" },
		{ "guildie", { state = "arrived", gifted = true, guildHouse = true }, "Guildie: on the house", nil, "good", "idle" },
		{ "baller", { state = "arrived", baller = true }, "Dan went BALLER: +5g", "owes 5g 50s", "quiet", "owes" },
		{ "part", paid, "paid 20s", "owes 30s", "quiet", "owes" },
		{ "landed", { state = "arrived" }, "landed", "owes 50s", "quiet", "owes" },
		{ "paid", { state = "paid", paid = 5000 }, "paid", "50s", "good", "paid" },
		{ "paid, left", { state = "paid", paid = 5000, gone = true }, "paid, left", "50s", "good", "paid" },
		{ "done", { state = "done", paid = 5000 }, "done", "50s", "quiet", "idle" },
		{ "crew ride", { crewRide = true }, "Crew ride", nil, "white", "ready" },
		{ "came with", { state = "lead", helperOf = "Eve Night", source = "group" }, "came with Eve? · in your group", nil, "quiet", "idle" },
		{ "busy", { state = "lead", busy = true }, "already in a group · whisper", "0:47", "quiet", "idle" },
		{ "price", { state = "lead", wantsPrice = true }, "asks the price · whisper", "0:47", "quiet", "idle" },
		{ "lead", { state = "lead", msg = "summon please" }, "\"summon please\" · whisper", "0:47", "quiet", "idle" },
	}) do
		local it = row(rider(s[2]))
		eq(first(it), s[3], s[1] .. ": words")
		eq(it.right, s[4], s[1] .. ": right end")
		eq(it.tone, s[5], s[1] .. ": tone")
		eq(it.mark, s[6], s[1] .. ": mark")
		eq(it.rightTone, s[6] == "owes" and "fare" or s[6] == "paid" and "good" or "quiet", s[1] .. ": the right end's tone")
	end
	eq(row(rider({ state = "lead", busy = true })).dim, true, "a rider somebody serves already is dim")
	T.clean(w)
end)

test("v3 queue data: a guild member who did not book through Wuber: the note says how the ride would be free, the row still what it costs", function()
	local w, W, DR, _, row = driver()
	DR.SetOpt("guildHouse", true)
	for _, s in ipairs({
		{ {}, "guildie" }, { { state = "lead" }, "guildie" }, { { state = "arrived" }, "guildie" }, { { state = "arrived", paid = 2000 }, "guildie" },
		{ { mate = false }, "" }, { { booked = true }, "" }, { { wuberRide = "ABCDEF" }, "" }, { { rideId = "ABCDEF" }, "" }, { { gifted = true }, "" },
		{ { crewRide = true }, "" }, { { state = "paid", paid = 5000 }, "" }, { { state = "done" }, "" }, { { prepaid = true, paid = 5000 }, "" },
	}) do
		local c = rider(s[1])
		if c.mate == nil then c.mate = true end
		local it = row(c)
		local ids = " " .. noteIds(it) .. " "
		eq(ids:find(" guildie ", 1, true) ~= nil, s[2] == "guildie", "the note")
		if s[2] == "guildie" then
			eq(it.notes[1].text, "Guildie: free with Wuber")
			eq(it.notes[1].tone, "coupon")
			if c.state == "arrived" then ok(it.right:find("owes", 1, true), "the fare stands: " .. it.right) end
		end
	end
	DR.SetOpt("guildHouse", false)
	eq(noteIds(row(rider({ mate = true }))), "", "the setting off: no note")
	T.clean(w)
end)

test("v3 queue data: the game's word on a summon, long to short", function()
	local w, _, DR, _, row = driver()
	DR.SummonSeen = function() return "declined", 990 end
	local it = row(rider({ state = "waiting" }))
	eq(it.words, "declined: summon again?\nsummon declined\ndeclined", "three forms")
	eq(it.mark, "trouble", "its mark")
	DR.SummonSeen = function() return "accepted", 990 end
	eq(row(rider({ state = "waiting" })).words, "summon accepted\naccepted", "accepted")
	T.clean(w)
end)

test("v3 queue data: what a click does, and the names a stream may not show", function()
	local w, W, DR, _, row = driver()
	for state, does in pairs({ lead = "invite", queued = "menu", invited = "menu", joined = "next", summoning = "menu", waiting = "next", arrived = "menu", paid = "menu" }) do
		eq(row(rider({ state = state })).does, does, state)
	end
	eq(row(rider({ state = "lead", helperOf = "Eve Night" })).does, "menu", "a friend who came along")
	DR.ClickInvites = function() return true end
	eq(row(rider({ state = "queued" })).does, "invite", "invites by hand")
	W.db.streamHide = true
	local it = row(rider({ state = "lead", msg = "hi", heardVia = "mia runner" }))
	ok(not it.title:find("Dan", 1, true), "the shown name is masked")
	ok(not it.heard:find("mia", 1, true) and not it.heard:find("Mia", 1, true), "and the clicker's")
	eq(it.name, "Dan Rider", "the real one stays for the acts")
	T.clean(w)
end)

test("v3 queue data: the small words and buttons, Advanced and Simple", function()
	local c = rider({ state = "lead", source = "public", msg = "summon to Ratchet?", station = "Undercity", heardVia = "mia runner" })
	for _, simple in ipairs({ false, true }) do
		local w, W, DR, _, row = driver({ simple = simple })
		W.Driver.Stations = function() return { {}, {} } end
		DR.RideCount = function() return 2 end
		DR.ReplyStatus = function() return "sent" end
		DR.ManualReplyState = function() return "grey", "You wrote to them already." end
		DR.GetAppState = function() return "queued" end
		local it = row(c)
		eq(noteIds(it), simple and "whispered station" or "whispered station rides", "the notes in order")
		if not simple then
			eq(it.notes[3].text, "2 rides with you", "a lead's rides so far")
			eq(it.invite.label, "Next click sends", "queued")
			eq(it.invite.on, true, "and on")
		else
			eq(it.invite, nil, "Simple: no invite")
		end
		eq(it.reply.off, "You wrote to them already.", "a grey reply says why")
		ok(it.inline and it.inline >= 1 and it.heard, "who heard them: in the words, or on its own")
		T.clean(w)
	end
end)

test("v3 queue data: the same engine gives the same answer, items stay with their rider, nothing is written", function()
	local dan, eve = rider(), rider({ name = "Eve Night", key = "eve night", state = "lead", order = 2 })
	local w, W, DR, Rows = driver({ queue = { dan, eve } })
	local out = Rows.Data({ view = "queue", list = { dan, eve }, at = 1000 })
	eq(#out.rows, 2, "two rows")
	local d, e = out.rows[1], out.rows[2]
	local again = Rows.Data({ view = "queue", list = { eve, dan }, at = 1000 }, out)
	ok(again == out and out.rows[1] == e and out.rows[2] == d, "in another order every item is its rider's")
	local part = {}
	eq(W.Theme.Changed(part, d, Rows.FIELDS), true, "drawn once")
	Rows.Data({ view = "queue", list = { dan }, at = 1000 }, out)
	eq(#out.rows, 1, "Eve left")
	eq(W.Theme.Changed(part, d, Rows.FIELDS), false, "nothing changed for Dan")
	Rows.Data({ view = "queue", list = { rider({ state = "arrived" }) }, at = 1000 }, out)
	eq(W.Theme.Changed(part, d, Rows.FIELDS), true, "he landed")
	eq(Rows.Data({ view = "row", key = "nobody" }), nil, "nobody by that key")
	T.clean(w)
end)

test("v3 queue data: a raider's row", function()
	local w, W, DR, Rows = driver()
	local list = {
		{ name = "Ivy Moss", key = "ivy moss", asked = 953, state = "queued", tries = 0 },
		{ name = "Gus Hill", key = "gus hill", asked = 953, state = "queued", tries = 1 },
		{ name = "Cal Brown", key = "cal brown", asked = 953, state = "summoning", claimedBy = W.myKey, tries = 0 },
		{ name = "Zep Ash", key = "zep ash", asked = 953, state = "waiting", tries = 0 },
	}
	DR.RaidQueue = function() return list end
	local r = Rows.Data({ view = "raids", at = 1000 }).rows
	eq(r[1].words .. "|" .. r[1].does .. "|" .. r[1].right, "asked for a summon|next|0:47", "asked")
	eq(r[2].words .. "|" .. r[2].mark, "summon again (try 2)\nsummon again|trouble", "again")
	eq(r[3].words .. "|" .. r[3].does, "summoning (you)|menu", "somebody has them")
	eq(r[4].mark, "portal", "has the window")
	eq(Rows.Data({ view = "raid", key = "gus hill", at = 1000 }).name, "Gus Hill", "one by its key")
	T.clean(w)
end)

test("v3 queue acts: they act on the rider the key means now, and do nothing for one who left", function()
	local dan = rider({ state = "lead", source = "public" })
	local w, W, DR, Rows = driver({ queue = { dan } })
	local sent = 0
	DR.ManualReply = function(c) eq(c, dan, "the rider") sent = sent + 1 end
	DR.ManualReplyState = function() return "live" end
	eq(Rows.Acts.reply("dan rider"), true, "sent")
	DR.ManualReplyState = function() return "grey", "why" end
	local yes, why = Rows.Acts.reply("dan rider")
	eq(tostring(yes) .. " " .. tostring(why), "false changed", "no longer live: nothing goes")
	eq(sent, 1, "one whisper")
	DR.customers = {}
	for _, act in ipairs({ "reply", "add", "invite", "menu" }) do
		yes, why = Rows.Acts[act]("dan rider")
		eq(tostring(yes) .. " " .. tostring(why), "false gone", act .. ": they left")
	end
	T.clean(w)
end)
