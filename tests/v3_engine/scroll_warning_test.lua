-- tests/v3_engine/scroll_warning_test.lua: the scroll warnings on the Drive tab (somebody's Mage casts a Scroll of Liminal Passage
-- during a summon, or comes before it). What the driver answers is written down by the engine (Drive/ScrollHop.lua: DR.ScrollKicked,
-- DR.ScrollBlock, DR.ScrollDismiss); the screen used to write into the engine's own tables.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ENGINE = { "ScrollKicked", "ScrollBlock", "ScrollDismiss" }

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function pill(c, label)
	for _, b in ipairs(c.widgets) do
		if type(b.label) == "table" and b.label.GetText and b:IsVisible() and plain(b.label:GetText()) == label then return b end
	end
	error("no \"" .. label .. "\" on the screen", 2)
end

local function shows(c, words)
	for _, t in ipairs(c:visibleTexts()) do if plain(t):find(words, 1, true) then return true end end
	return false
end

-- a table and everything in it as one text
local function dump(t, seen)
	if type(t) ~= "table" then return tostring(t) end
	seen = seen or {}
	if seen[t] then return "(again)" end
	seen[t] = true
	local keys, out = {}, {}
	for k in pairs(t) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v = t[k]
		if v == nil then v = t[tonumber(k)] end
		out[#out + 1] = k .. "=" .. dump(v, seen)
	end
	return "{" .. table.concat(out, ",") .. "}"
end

local function console()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(1)
	return w, d
end

local function draw(w, d)
	d.W.Driver.RefreshNow()
	w:advance(0.2)
	d.W.UI.SyncSecure()
end

-- the two kinds of warning, as the engine makes them
local function casting(w, d)
	d.W.Drive.scrollAbuse["castmage"] = { key = "castmage", name = "Castmage", status = "casting scroll", kickPending = true, hopFeeDue = 5000, at = w.now }
	draw(w, d)
	ok(shows(d, "Scroll cast detected"), "control: the warning is up")
	w:advance(1.2) -- (a button that has just come rests for a moment)
	d.W.UI.SyncSecure()
end

local function early(w, d)
	d.W.Drive.customers["flymage"] = { name = "Flymage", key = "flymage", class = "MAGE", state = "joined", at = w.now, arrivedWithoutSummon = true }
	draw(w, d)
	ok(shows(d, "Arrived early (warn only)"), "control: the warning is up")
end

local CLICKS = {
	{ "Kick & Block", casting, function(d) return d.W.UI.secure.scrollKick end, "ScrollKicked(Castmage)" },
	{ "Dismiss (a cast)", casting, function(d) return pill(d, "Dismiss") end, "ScrollDismiss(castmage)" },
	{ "Dismiss (an early one)", early, function(d) return pill(d, "Dismiss") end, "ScrollDismiss(flymage)" },
	{ "Block", early, function(d) return pill(d, "Block") end, "ScrollBlock(flymage, Flymage)" },
}

for _, c in ipairs(CLICKS) do
	local label, make, button, want = c[1], c[2], c[3], c[4]
	test("v3 engine: " .. label .. " on a scroll warning tells the engine, and the screen writes nothing of its own", function()
		local w, d = console()
		local DR = d.W.Drive
		make(w, d)
		local said = {}
		for _, name in ipairs(ENGINE) do
			ok(type(DR[name]) == "function", "DR." .. name)
			DR[name] = function(...)
				said[#said + 1] = name .. "(" .. table.concat({ ... }, ", ") .. ")"
				return true
			end
		end
		local before = dump(DR.scrollAbuse) .. dump(DR.customers) .. dump(DR.db.blocklist)
		d:clickOn(button(d))
		eq(table.concat(said, " "), want, "what the engine was told")
		eq(dump(DR.scrollAbuse) .. dump(DR.customers) .. dump(DR.db.blocklist), before, "the engine's tables as they were")
		T.clean(w)
	end)
end

test("v3 engine: the answers to a scroll warning do what they did: gone from the screen, on the blocklist, told to the crew once", function()
	local w, d = console()
	local DR = d.W.Drive
	local sent, send = {}, DR.Send
	DR.Send = function(kind, ...)
		if kind == "BLK" then sent[#sent + 1] = tostring((...)) end
		return send(kind, ...)
	end
	casting(w, d)
	d:clickOn(d.W.UI.secure.scrollKick)
	draw(w, d)
	eq(DR.scrollAbuse["castmage"].kickPending, false, "the kick is done")
	eq(DR.BlockEntry("castmage").reason, d.W.L["abused Scroll of Liminal Passage"], "blocked, with why")
	ok(shows(d, "Auto-kicked & blocked"), "the warning says so")
	w:advance(0.7) -- (the card says something else now: its first click counts after a moment)
	d:clickOn(pill(d, "Dismiss"))
	draw(w, d)
	ok(not shows(d, "Auto-kicked & blocked"), "read: gone from the screen")
	eq(DR.BlockEntry("castmage") ~= nil, true, "and still blocked")
	w:advance(0.7) -- (3.0.0: after an answer the cards take no click for 0.6 s, so a double click never answers the next one)
	early(w, d)
	d:clickOn(pill(d, "Dismiss"))
	draw(w, d)
	ok(not shows(d, "Arrived early (warn only)"), "an early one, read: gone")
	eq(DR.BlockEntry("flymage"), nil, "and not blocked")
	w:advance(0.7)
	early(w, d)
	d:clickOn(pill(d, "Block"))
	draw(w, d)
	ok(not shows(d, "Arrived early (warn only)"), "blocked: gone too")
	eq(DR.BlockEntry("flymage").reason, d.W.L["abused Scroll of Liminal Passage"], "with why")
	eq(table.concat(sent, " "), "castmage flymage", "each told to the crew once")
	T.clean(w)
end)

test("v3 engine: an answer to a warning that is gone says so, and one about nobody does nothing", function()
	local w, d = console()
	local DR = d.W.Drive
	local function said(...) return tostring((...)) .. " " .. tostring((select(2, ...))) end
	eq(said(DR.ScrollDismiss("nobody")), "false gone", "Dismiss")
	eq(said(DR.ScrollDismiss(nil)), "false gone", "Dismiss without a player")
	eq(said(DR.ScrollBlock("nobody", nil)), "false gone", "Block without a name")
	eq(said(DR.ScrollKicked("")), "false gone", "Kick & Block without a name")
	eq(next(DR.db.blocklist), nil, "nobody blocked")
	-- the warning ran out between the drawing and the click: a block the driver asked for still counts
	eq(DR.ScrollBlock("castmage", "Castmage"), true, "Block")
	ok(DR.BlockEntry("castmage"), "blocked")
	T.clean(w)
end)
