-- The words a driver typed in this window stay (Wuber/Drive/Chat.lua: DR.TakeTemplate). When windows of a crew meet again, after a
-- /reload or a login, each says its message texts; until 2.9.29 the captain's replaced the player's own for good.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA = "Ana Smith", "Bea Jones"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- Ana leads the crew, Bea is in it. o.own: each marked the other window as their own; o.ana, o.bea: texts saved by an older version
local function start(o)
	o = o or {}
	local w = H.NewWorld({})
	local function add(name, mate, captain, texts)
		return w:addClient(name, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { drive = { templates = texts or {} },
			chars = { [key(name)] = { crew = { { name = mate, role = "lock", app = true } }, captain = captain, wizard = true,
				bookOwn = o.own and { [key(mate)] = true } or nil } } } } })
	end
	local a, b = add(ANA, BEA, "", o.ana), add(BEA, ANA, ANA, o.bea)
	w:group({ ANA, BEA })
	w:advance(20)
	return w, a, b
end
local function says(c, kind) return c.W.db.drive.templates[kind or "thanks"] end

test("own words: what I typed in a crew window is still there after a reload, and after the captain changes theirs", function()
	local w, a, b = start({ ana = { thanks = "Thank you from Ana" } })
	eq(says(b), "Thank you from Ana", "control: a crew window without words of its own follows the captain")
	ok(b.W.Drive.SetTemplate("thanks", "Thank you from Bea"))
	w:reload(b)
	w:advance(20)
	eq(says(b), "Thank you from Bea", "after my reload")
	w:reload(a)
	w:advance(20)
	eq(says(b), "Thank you from Bea", "after the captain's reload")
	ok(a.W.Drive.SetTemplate("thanks", "New thanks from Ana"))
	w:advance(5)
	eq(says(b), "Thank you from Bea", "after the captain's change")
	T.clean(w)
end)

test("own words: Wuber's own words put back in a crew window stay too", function()
	local w, a, b = start({ ana = { thanks = "Thank you from Ana" } })
	ok(b.W.Drive.SetTemplate("thanks", nil))
	w:reload(b)
	w:advance(20)
	eq(says(b), nil, "the default was my choice")
	T.clean(w)
end)

test("own words: texts saved by an older version are not replaced, the same words go on following", function()
	local w, a, b = start({ ana = { thanks = "Thank you from Ana", greet = "Hello from Ana" }, bea = { thanks = "Thank you from Bea", greet = "Hello from Ana" } })
	eq(says(b), "Thank you from Bea", "my older words")
	ok(a.W.Drive.SetTemplate("greet", "New hello from Ana"))
	w:advance(5)
	eq(says(b, "greet"), "New hello from Ana", "words I had from the captain follow them")
	ok(a.W.Drive.SetTemplate("greet", nil))
	w:advance(5)
	eq(says(b, "greet"), nil, "back to Wuber's words as well")
	T.clean(w)
end)

test("own words: between my own windows the words typed last count, also over a reload", function()
	local w, a, b = start({ own = true, ana = { thanks = "Thank you from Ana" } })
	w:advance(5)
	ok(b.W.Drive.SetTemplate("thanks", "Typed in the second window"))
	w:advance(5)
	w:reload(b)
	w:advance(20)
	eq(says(b), "Typed in the second window", "the older words of the first window do not come back")
	ok(a.W.Drive.SetTemplate("thanks", "Typed last in the first window"))
	w:advance(5)
	eq(says(b), "Typed last in the first window", "the newer ones do")
	T.clean(w)
end)
