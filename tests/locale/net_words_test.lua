local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- The network's own words in another language: a badge's name and the two lines about a channel or an account that does not work are
-- read in the player's language, and what goes over the channel is the same, byte for byte, as from an English client.

local BADGES = { bolt = "Blitz", star = "Stern", flame = "Flamme", moon = "Mond", crystal = "Kristall", skull = "Schädel" }

-- everything the client sends to other clients in this world: "prefix|kind of chat|target|text"
local function record(w)
	local out, send = {}, w.sendAddon
	function w.sendAddon(self, client, prefix, text, chatType, target)
		out[#out + 1] = table.concat({ client.player.name, tostring(prefix), tostring(chatType), tostring(target), tostring(text) }, "|")
		return send(self, client, prefix, text, chatType, target)
	end
	return out
end

local function openDriving(c, w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	return c.W.UI.settings
end

-- a driver picks one badge after the other by its tile and is on the network with each -> what was sent, the names shown
local function drive(locale)
	math.randomseed(7)
	local w = T.newWorld()
	local sent = record(w)
	local d = T.driver(w, T.BOB, { locale = locale })
	T.settle(w)
	d.W.Drive.SetOpen(true)
	local st, names = openDriving(d, w), {}
	for _, b in ipairs(d.W.BADGES) do
		for _, tile in ipairs(st.badges) do
			if tile.id == b.id then tile:GetScript("OnClick")(tile, "LeftButton") end -- direct-click: a scroll to the tile takes another time in each language, and a beacon says when it was sent
		end
		eq(d.W.Char().badge, b.id, "the id is what is kept")
		names[b.id] = st.badgeName:GetText()
		w:advance(70)
	end
	-- (the settings overview names the badge in the same words)
	local Find = d.W.Mod("UI.Settings.Find")
	for _, b in ipairs(d.W.BADGES) do
		d.W.Char().badge = b.id
		ok(Find.summary("driving"):find(names[b.id], 1, true), "the overview says " .. tostring(names[b.id]) .. ": " .. Find.summary("driving"))
	end
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
	return sent, names
end

test("network words: a badge picked on a German client goes out as from an English one, byte for byte", function()
	local en, enNames = drive(nil)
	local de, deNames = drive("deDE")
	for id, word in pairs(BADGES) do
		eq(enNames[id], id:sub(1, 1):upper() .. id:sub(2), "English name of " .. id)
		eq(deNames[id], word, "German name of " .. id)
		local seen = false
		for _, line in ipairs(de) do
			ok(not line:find(word, 1, true), "no German word is sent: " .. line)
			if line:find("~" .. id .. "~", 1, true) then seen = true end
		end
		ok(seen, "a message with the id " .. id .. " went out")
	end
	ok(#en >= 6, "messages went out (" .. #en .. ")")
	eq(#de, #en, "as many messages")
	for i = 1, #en do eq(de[i], en[i], "message " .. i) end
end)

local function linesOf(c)
	local lines, real = {}, c.W.Print
	c.W.Print = function(s, ...) lines[#lines + 1] = tostring(s) return real(s, ...) end
	return lines
end
local function has(lines, part)
	for _, s in ipairs(lines) do if s:find(part, 1, true) then return true end end
	return false
end

test("network words: a German client reads in German that the channel could not be joined, and nothing of it is sent", function()
	local w = T.newWorld({ joinFails = true })
	local sent = record(w)
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", locale = "deDE" })
	local lines = linesOf(r)
	w:advance(200)
	ok(has(lines, "Der Beitritt zum Wuber-Netz hat nicht geklappt."), "the line is German: " .. table.concat(lines, " / "))
	ok(not has(lines, "Couldn't join"), "and not English as well")
	ok(not has(sent, "Beitritt"), "it stays on this client")
	T.clean(w)
end)

test("network words: a German client reads in German that its account can't send", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", locale = "deDE" })
	local lines = linesOf(r)
	r.addonFails = true -- (the game refuses every message of this account)
	for i = 1, 3 do r.W.SendTo(T.BOB, "C", "try" .. i) end
	ok(r.W.net.cantSend, "setup: every send was refused")
	ok(has(lines, "Dieses Konto kann keine Addon-Nachrichten senden"), "the line is German: " .. table.concat(lines, " / "))
	T.clean(w)
end)

-- a password on the channel: set before this client joins (the join is refused), or heard of after the join had failed for another reason
local function locked(locale, late)
	math.randomseed(7)
	local w = T.newWorld({ joinFails = late or nil })
	local sent = record(w)
	if not late then w.channels["wubernet"] = { name = "WuberNet", members = {}, password = "secret" } end
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", locale = locale })
	local lines = linesOf(r)
	w:advance(200)
	if late then
		r.W.net.warned = true
		r.W.CHANNEL_CYCLE_ON = false
		r.W.Mod("Net.Base").channelPassword(true)
		w:advance(5)
	end
	r.W.SendTo(T.BOB, "C", "try") -- (off the channel only whispers go out)
	w:advance(5)
	T.clean(w)
	return lines, sent
end
for _, late in ipairs({ false, true }) do
	test("network words: the channel's password is told in German, and what is sent stays the same" .. (late and " (told later)" or ""), function()
		local en, enSent = locked(nil, late)
		local de, deSent = locked("deDE", late)
		ok(has(en, "The Wuber channel has a password; requests still work by whisper."), "the English line: " .. table.concat(en, " / "))
		ok(has(de, "Der Wuber-Kanal hat ein Passwort. Anfragen gehen weiterhin per Flüstern."), "the German line: " .. table.concat(de, " / "))
		ok(not has(de, "has a password"), "and not English as well")
		ok(#enSent > 0, "messages went out")
		eq(table.concat(deSent, "\n"), table.concat(enSent, "\n"), "the messages sent")
	end)
end
