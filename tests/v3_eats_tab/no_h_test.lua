-- Version 3 says nothing about clickers by itself (the kind H of 2.5 to 2.9): only a click on "Find clickers" or "I can click" sends one
-- (28 Dec; tests/v3_find_clickers/). And an H from somebody else is taken quietly: no error, no answer, nothing saved, nothing passed on,
-- nothing on a page that is open. The old players run the packed release (tests/lib/oldwuber.lua).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local ANA, BEA, CAL, DAN, OTTO = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Clicker", "Otto Smith"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock who drives, two on the crew list and one of them in the group: a clicker is missing
local function short(w, name, opts)
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	opts = opts or {}
	opts.spot, opts.class = "Undercity", "WARLOCK"
	opts.saved = { Wuber = { advanced = true, coach = true, chars = { [key(name)] = { captain = "", wizard = true, crew = crew } } } }
	return w:addClient(name, opts)
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
-- every key and value of a saved table, as one text
local function dump(t, out, path)
	out, path = out or {}, path or ""
	for k, v in pairs(t) do
		if path == "" and k == "peers" then v = nil end -- (whoever is heard at all is a contact, by any kind of message)
		if type(v) == "table" then dump(v, out, path .. "." .. tostring(k)) elseif v ~= nil then out[#out + 1] = path .. "." .. tostring(k) .. "=" .. tostring(v) end
	end
	if path == "" then table.sort(out) return table.concat(out, "\n") end
end

test("v3 eats tab, no H: a driver without clickers who uses every page of the Drive tab sends none", function()
	local w = T.newWorld()
	local a = short(w, ANA)
	local d = w:addClient(DAN, { spot = "Undercity", class = "MAGE" })
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA })
	w:advance(2)
	local UI = a.W.UI
	UI.Toggle(true)
	for _, page in ipairs({ "wizard", "crew" }) do
		UI.ShowDrive(page)
		w:advance(5)
	end
	a.W.Driver.SetOnline(true)
	w:advance(120)
	d.W.UI.Toggle(true)
	for _, tab in ipairs({ "Eats", "Trips", "Ride" }) do
		d.W.UI.SelectTab(tab)
		w:advance(20)
	end
	eq(#T.msgs(w, "H"), 0, "not one H in two minutes")
	done(w)
end)

test("v3 eats tab, no H: only the network part of Find clickers sends the kind", function()
	for _, file in ipairs(H.tocFiles("Wuber")) do
		local f = assert(io.open(H.ADDONS.Wuber .. "/" .. file:gsub("\\", "/"), "rb"))
		local text = f:read("*a")
		f:close()
		if file:gsub("\\", "/") ~= "Net/Clickers.lua" then ok(not text:find('Send%w*%([^\n]-"H"%s*,'), file .. " sends no H") end
	end
end)

-- every form of the message, as 2.9 writes it
local FORMS = {
	{ "H~1~A~Stratholme~0~2~H~30~0", "CHANNEL" }, { "H~1~A~Orgrimmar~1454~1~H~29~1", "CHANNEL" }, { "H~1~E~Stratholme", "CHANNEL" },
	{ "H~1~V~Orgrimmar~1454~H~30", "CHANNEL" }, { "H~1~W", "CHANNEL" }, { "H~1~O~Stratholme", "WHISPER" }, { "H~1~O", "WHISPER" },
	{ "H~2~Q~a form nobody knows", "CHANNEL" }, { "H", "WHISPER" },
}
test("v3 eats tab, no H: an H of 2.9 in any form does nothing: no error, no answer, nothing kept, shown or passed on", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, { spot = "Undercity", class = "MAGE" })
	local a = short(w, ANA)
	w:addBot(OTTO, { spot = "Undercity" })
	T.settle(w, 30)
	d.W.UI.Toggle(true)
	w:advance(20)
	for _, c in ipairs({ d, a }) do
		local fired, sent, heard = #c.fired, c.W.net.sent, c.W.net.heard
		local db, words = dump(c.W.db), table.concat(c:visibleTexts(), "\n")
		for _, form in ipairs(FORMS) do w:inject(OTTO, form[1], form[2], c) end
		-- (at once: what the clock itself does is not mixed in)
		eq(c.W.net.sent, sent, "no answer")
		eq(c.W.QueueLength(), 0, "and none waits")
		for i = fired + 1, #c.fired do eq(c.fired[i].name, "CLICKERS", "nobody else hears of it") end
		eq(dump(c.W.db), db, "nothing is saved")
		eq(table.concat(c:visibleTexts(), "\n"), words, "nothing shows")
		eq(c.W.drivers[key(OTTO)], nil, "they are no driver")
		ok(c.W.net.heard <= heard + #FORMS, "control: the messages came")
	end
	w:advance(30)
	eq(#w:messages(nil, DAN, "WHISPER"), 0, "nobody whispers to them later")
	eq(#T.msgs(w, "H"), 0, "nor passes one on")
	done(w)
end)

test("v3 eats tab, no H: a 2.9 driver asks for clickers: a version 3 player beside them sees nothing, and the 2.9 board stays empty without an error", function()
	local version = Old.versions[#Old.versions]
	local w = T.newWorld()
	local a = short(w, ANA, Old.opts(version))
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local o = w:addClient(OTTO, Old.opts(version, { spot = "Orgrimmar", class = "MAGE" }))
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	a.crewRule = true
	T.settle(w, 30)
	w:group({ ANA, BEA })
	w:advance(5)
	d.W.UI.Toggle(true)
	w:advance(2)
	a.W.Clickers.Ask(true)
	w:advance(5)
	ok(#T.msgs(w, "H", ANA) > 0, "control: " .. version .. " asks for clickers")
	eq(#o.W.Clickers.List(), 1, "control: another " .. version .. " player has it on the board")
	eq(#T.msgs(w, "H", DAN), 0, "version 3 says nothing")
	eq(#d:findText("clicker", false, true), 0, "and shows nothing on Ride")
	-- the Clickers tab of 2.9 with nobody but version 3 to hear: no row, no error
	a.W.UI.Toggle(true)
	a.W.UI.SelectTab("Clickers")
	w:advance(60)
	eq(#a.W.Clickers.List(), 0, "no row on the old board from version 3")
	a.W.Clickers.Ask(false)
	w:advance(5)
	-- and the summon itself still knows both versions: the 2.9 driver is in version 3's list
	a.W.Driver.SetOnline(true)
	w:advance(20)
	done(w)
end)

test("v3 eats tab, no H: a 2.9 player's offer to click reaches a version 3 Warlock as nothing at all", function()
	local w = T.newWorld()
	local a = short(w, ANA)
	local o = w:addClient(OTTO, Old.opts(Old.versions[#Old.versions], { spot = "Orgrimmar", class = "MAGE" }))
	T.settle(w, 30)
	a.W.UI.Toggle(true)
	w:advance(5)
	local before = #a:findText("Otto", false, true)
	o.W.SendTo(ANA, "H", "O", "Undercity")
	w:advance(3)
	ok(#T.msgs(w, "H", OTTO) > 0, "control: the offer went")
	eq(#a:findText("Otto", false, true), before, "no toast and no row")
	eq(#T.msgs(w, nil, ANA, "WHISPER"), 0, "no answer")
	done(w)
end)
