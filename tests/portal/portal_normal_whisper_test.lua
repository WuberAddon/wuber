-- A portal request in public chat gets the same whisper as an ordinary summon request.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriver(spot)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = spot or "Orgrimmar" })
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	ok(DR.SetOpen(true), "driver open")
	w:advance(3)
	return w, a, DR, (a.player and a.player.faction) or "Horde"
end

local function say(w, faction, name, text, wait)
	if wait then w:advance(8) end
	if not w:player(name) then
		w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = faction })
	end
	w:chatFrom(name, text, "CHANNEL", "Trade", faction)
	w:advance(0.5)
end

local function plain(text)
	local low = (text or ""):lower()
	return low:find("portal", 1, true) == nil and low:find("summon you to", 1, true) == nil
end

test("portal normal 1: a portal request gets the ordinary summon whisper, with invites on", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = true
	say(w, faction, "Dan Portal", "WTB portal UC to OG")
	local r = w:whispersTo("Dan Portal", "reply")
	eq(#r, 1, "one whisper")
	eq(r[1] and r[1].text, DR.ReplyText("Orgrimmar", DR.EffectivePrice()), "the normal whisper text")
	ok(plain(r[1] and r[1].text), "no portal wording")
	T.clean(w)
end)

test("portal normal 2: same text when invites are off", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	DR.opts().autoPublic = false
	say(w, faction, "Eve Portal", "WTB portal UC to OG")
	local r = w:whispersTo("Eve Portal", "reply")
	eq(#r, 1, "one whisper")
	eq(r[1] and r[1].text, DR.ReplyText("Orgrimmar", DR.EffectivePrice()), "the normal whisper text")
	ok(plain(r[1] and r[1].text), "no portal wording")
	T.clean(w)
end)

test("portal normal 3: a portal request and a summon request get identical text", function()
	local w, a, DR, faction = openDriver("Orgrimmar")
	say(w, faction, "Sam Summon", "WTB summon to Org")
	say(w, faction, "Pia Portal", "WTB portal to Org", true)
	local s = w:whispersTo("Sam Summon", "reply")
	local p = w:whispersTo("Pia Portal", "reply")
	eq(#s, 1, "summon whisper sent")
	eq(#p, 1, "portal whisper sent")
	eq(p[1] and p[1].text, s[1] and s[1].text, "same text")
	T.clean(w)
end)
