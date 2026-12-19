-- Tests for DR.OopsMigrate in Wuber/Drive/Book.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	local now = (a.env and a.env.time and a.env.time()) or os.time()
	return w, a, DR, now
end

test("OopsMigrate does nothing when oops marks are missing or empty", function()
	local w, a, DR = driver()
	local d = a.W.db.drive
	d.oops = nil
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops is nil")

	d.oops = {}
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops.players is nil")

	d.oops = { players = {} }
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops.players is empty")
	T.clean(w)
end)

test("OopsMigrate moves active oops marks into book hold and oopsHold", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	d.oops = { players = { ["anita lift"] = now - 60 } }

	DR.OopsMigrate()

	ok(type(d.book) == "table", "book created")
	ok(type(d.book.hold["anita lift"]) == "number" and d.book.hold["anita lift"] > now, "hold expiry set in future")
	eq(d.book.oopsHold["anita lift"], true, "oopsHold flag set")
	T.clean(w)
end)

test("OopsMigrate prunes expired marks and clamps invalid or future timestamps", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	d.oops = {
		players = {
			["anita lift"] = 1e9,
			["testchar"] = "not-a-number",
			["bramblex"] = now + 99999,
			["keldorn"] = 500,
		},
	}

	DR.OopsMigrate()

	eq(d.oops.players["anita lift"], nil, "expired mark removed from oops.players")
	eq(d.book.hold["anita lift"], nil, "expired mark not added to hold")

	for _, key in ipairs({ "testchar", "bramblex", "keldorn" }) do
		ok(type(d.book.hold[key]) == "number" and d.book.hold[key] > now, "clamped hold set for " .. key)
		eq(d.book.oopsHold[key], true, "oopsHold set for " .. key)
	end
	T.clean(w)
end)

test("OopsMigrate preserves an existing hold entry", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	local existingTill = now + 123
	d.book = { v = 1, seq = 0, list = {}, seen = {}, hold = { ["anita lift"] = existingTill } }
	d.oops = { players = { ["anita lift"] = now - 60 } }

	DR.OopsMigrate()

	eq(d.book.hold["anita lift"], existingTill, "existing hold expiry preserved")
	eq(d.book.oopsHold["anita lift"], nil, "oopsHold not added over existing hold")
	T.clean(w)
end)
