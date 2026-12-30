-- (3.0.0) A driver's typed service name keeps its letters: with marks, Greek, Cyrillic, Korean, Chinese, as the game's fonts have them. What stays
-- refused: words of gold sellers in letters that look like others, and the name of another driver, a founder or a VIG written so. An older
-- Wuber that hears one does what it does with any text.
-- Made-up names. Loaded by tests/run.lua with its helper table T.   Run: lua5.1 tests/run.lua --files=v3_names/typed_name_test
local T = ...
if not T.HAVE_UI then return end
local test, ok, eq, H = T.test, T.ok, T.eq, T.H
local V = dofile(T.dir .. "/lib/vig.lua")

local function rider(o)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, o)
	T.settle(w)
	return r.W, w, r
end
local function hear(w, r, name, service)
	if not w:player(name) then V.online(w, name) end
	w:inject(name, "D~1~Undercity~~~~10000~" .. service .. "~open~1~4~~3.0.0", "CHANNEL")
	w:advance(1)
	return r.W.drivers[r.W.Key(name)]
end
local GOOD = { "Günther's Cabs", "Taxi à Paris", "Żwawa Łódź", "Быстрые поездки", "Такси в Оргриммар", "번개 소환", "闪电召唤", "閃電召喚", "Ταξί", "Señor Portal 24", "Việt Cabs" }

test("v3 typed name: letters stay, on both sides, and cleaning a clean one changes nothing", function()
	local W, w, r = rider()
	for i, s in ipairs(GOOD) do
		local name, why = W.CleanService(s, "Mia Runner")
		eq(name, s, "typed") eq(why, nil, s)
		eq(W.SpamReason(s), nil, s .. " is no spam")
		eq(W.ServiceWire(s), s, "sent whole")
		local d = hear(w, r, "Mia Runner" .. string.char(96 + i), s)
		eq(d and d.service, s, "heard whole")
	end
	T.clean(w)
end)

test("v3 typed name: a driver types it, a rider reads it, 2.9.12 does what it does with any text", function()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	local dir, why = dofile(T.dir .. "/lib/real_load.lua")(H, Swarm).release(T.dir .. "/..", "v2.9.12")
	if not dir then print("SKIP the release: " .. tostring(why)) end
	for _, p in ipairs({ { "Björn's Cabs", "Bjrn's Cabs" }, { "Быстрые поездки", "Ana Smith" }, { "번개 소환", "Ana Smith" } }) do
		local w = T.newWorld()
		local d = T.driver(w, "Ana Smith")
		local r = T.rider(w, T.TESTCHAR)
		local old = dir and Swarm.addClient(w, "Olda Rider", { light = true, addonDirs = { Wuber = dir } })
		T.settle(w)
		eq(d.W.Drive.SetService(p[1]), true, "saved")
		eq(d.W.Char().service, p[1], "as typed")
		eq(d.W.Drive.ServiceName(), p[1], "in the driver's messages")
		ok(d.W.Drive.Text("price", { name = "Dan Rider", price = 5000 }):find(p[1], 1, true), "there it is")
		T.goOnline(d)
		w:advance(20)
		eq(r.W.drivers["ana smith"].service, p[1], "heard by a rider")
		if old then eq(old.W.drivers["ana smith"].service, p[2], "heard by 2.9.12") end
		T.clean(w)
	end
end)

test("v3 typed name: cut at whole letters, 24 of them and 32 bytes at most", function()
	local W, w = rider()
	for _, s in ipairs({ ("Ж"):rep(40), ("ё "):rep(20), ("風"):rep(30), "a" .. ("Ö"):rep(30), ("Wonderful Summoning "):rep(3), "Ünbelievably long name of a cab" }) do
		local name = W.CleanService(s, "Mia Runner")
		local _, n = name:gsub("[^\128-\191]", "")
		ok(#name <= 32 and n <= 24, name .. ": " .. #name .. " bytes, " .. n .. " letters")
		ok(name:gsub("[%z\1-\127]", ""):gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", "") == "", "whole letters")
		eq(W.CleanService(name, "Mia Runner"), name, "a second look cuts nothing more")
	end
	T.clean(w)
end)

test("v3 typed name: no codes, nothing invisible, no direction, no half letter, no signs", function()
	local W, w = rider()
	for _, p in ipairs({
		{ "Bj\195\182rn|cffff0000 Cabs|r", "Mia Runner" }, { "Bj\195\182rn|r Cabs|n", "Björnr Cabsn" }, { "Bj\195\182rn\226\128\174 Cabs", "Björn Cabs" }, { "Bj\195\182rn\226\128\139 Cabs", "Björn Cabs" },
		{ "Bj\195\182rn\239\187\191 Cabs", "Björn Cabs" }, { "Bj\195\182rn\195 Cabs", "Björn Cabs" }, { "Bj\195\182rn\192\175 Cabs", "Björn Cabs" }, { "Bj\195\182rn\224\128\175 Cabs", "Björn Cabs" },
		{ "Bj\195\182rn\237\160\128 Cabs", "Björn Cabs" }, { "Bj\195\182rn\2\127 Cabs", "Björn Cabs" }, { "Bj\195\182rn ★ Cabs~x", "Björn Cabs x" }, { "Bjo\204\136rn Cabs", "Bjorn Cabs" },
		{ "Bj\195\182rn\240\159\152\128 Cabs", "Björn Cabs" }, { "Björn\194\160Cabs", "Björn Cabs" }, { "\227\133\164\227\133\164", "Mia Runner" }, { "★★★", "Mia Runner" },
	}) do eq((W.CleanService(p[1], "Mia Runner")), p[2], ("%q"):format(p[1])) end
	T.clean(w)
end)

test("v3 typed name: a gold seller's word in other letters is refused, honest ones are not", function()
	local W, w, r = rider()
	for i, s in ipairs({ "gоld shop", "GÔLD", "g ö l d", "gol\226\128\139d", "my gol·d shop", "Сheap rides", "сhеар", "wŵw rides", "ṡell gold", "bооst", "PаyРаl", "Βuy here", "güld gold", "g口ld", "g山o山l山d",
		"ＧＯＬＤ gold", "1\194\1600\194\16000 4444é", "søll dıscount" }) do
		local name, why = W.CleanService(s, "Mia Runner")
		eq(name, "Mia Runner", s) ok(why, s .. " says why")
		local d = hear(w, r, "Spam Lock" .. string.char(96 + i), s)
		eq(d and d.service, "Spam Lock" .. string.char(96 + i), "heard: " .. s)
	end
	for _, s in ipairs({ "Goldshire Cabs", "Göldshire Cabs", "Марина и Ко", "Поезд к вам", "Нет очереди", "Рейс домой", "Призыв за минуту", "É vite", "Straße Express" }) do eq(W.SpamReason(s), nil, s) end
	eq(W.SpamReason("바람 山風"), "letters", "two scripts no one font has")
	T.clean(w)
end)

test("v3 typed name: not another driver's name, a founder's or a VIG's by letters that look like it", function()
	local W, w, r = rider()
	hear(w, r, "Björn Halvard", "")
	hear(w, r, "Mila Stone", "")
	hear(w, r, "Метелица Гринвальд", "")
	V.online(w, "Bob Marlow")
	V.mark(W, "Bob Marlow")
	ok(W.VigProven("Bob Marlow"), "setup: a VIG")
	local ruleset = W.IsFounder
	W.IsFounder = function(k) return W.CREATOR[W.Key(k)] == true end
	local maker = next(W.CREATOR)
	ok(maker and maker:find("a", 1, true), "setup: a founder")
	for i, s in ipairs({ "Bjorn Halvard", "BJÖRN HALVARD", "Bjørn-Halvard", "Вjörn Наlvаrd", "MiIa Stone", "Мilа Stоnе", "Mi1a St0ne", "МЕТЕЛИЦА ГРИНВАЛЬД", "Bоb Marlow", "Bob Mаrlow", "Böb Marlów",
		(maker:gsub("a", "а")), (maker:gsub("a", "á", 1)), "Метелица Гринвал", "Mетелица Гpинвaль" }) do
		local own = "Sly Fox" .. string.char(96 + i)
		local d = hear(w, r, own, s)
		eq(d and d.service, own, "refused: " .. s)
	end
	W.IsFounder = ruleset
	eq(hear(w, r, "Sly Foxy", "Björn's Friend").service, "Björn's Friend", "a name in more words is no pose")
	eq(hear(w, r, "Björn Halvard", "Björn Halvard").service, "Björn Halvard", "their own")
	eq(hear(w, r, "Метелица Гринвальд", "").service, "Метелица Гринвальд", "and theirs, longer than a typed one may be")
	T.clean(w)
end)

test("v3 typed name: hidden names hide it in other letters and capitals too", function()
	local W, w = rider()
	W.db.streamHide = true
	for _, s in ipairs({ "Jürgen's Rides", "JÜRGEN's Rides", "Jurgen Express", "Метелица такси" }) do
		local name = s:find("М") and "Метелица" or "Jürgen"
		local shown = W.ShowService(s, name)
		ok(shown:find("^Driver %d"), s .. " -> " .. shown)
		eq(W.HasLook(shown, name), false, "nothing of the name")
	end
	eq((W.ShowService("Быстрые поездки", "Jürgen")), "Быстрые поездки", "one without it stays")
	T.clean(w)
end)

test("v3 typed name: a key in small letters is written as a name, letters with marks in it", function()
	local W, w = rider()
	eq(W.NameFromKey("jürgen lift-ups"), "Jürgen Lift-Ups")
	eq(W.NameFromKey("ömer stone"), "ömer Stone", "never a capital inside a word")
	eq(W.NameFromKey("anita lift"), "Anita Lift")
	T.clean(w)
end)

test("v3 typed name: the longest one in a message cuts no line that was whole, and the D stays in its 250 bytes", function()
	local w = T.newWorld()
	local d = T.driver(w, "Ana Smith", { spot = "Undercity" })
	T.settle(w)
	local W, DR = d.W, d.W.Drive
	eq(DR.SetService(("Ж"):rep(16)), true)
	eq(#W.Char().service, 32, "setup: the longest")
	W.Char().price = 125000
	local c = { name = "Bartholomewx Applebottomx", key = "bartholomewx applebottomx", price = 125000, paid = 125000 }
	local real = DR.ServiceName
	for kind in pairs(DR.TEMPLATES) do
		local text = DR.Text(kind, c)
		DR.ServiceName = function() return ("x"):rep(24) end
		local before = DR.Text(kind, c)
		DR.ServiceName = real
		eq(text:sub(-1), before:sub(-1), kind .. ": " .. text)
	end
	T.goOnline(d)
	w:advance(20)
	local all = w:messages("D", "Ana Smith", "CHANNEL")
	ok(#all > 0 and #all[#all].text <= 250, "the D")
	T.clean(w)
end)
