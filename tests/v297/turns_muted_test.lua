-- 2.9.7: a driver whose words no longer arrive on the channel (its owner muted them) is known to the others by whisper only, and
-- a whispered row can be minutes old: nobody stands in for them, and nobody is whispered twice. Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("turns muted: nobody stands in for a driver known by whisper only: one whisper for each asker", function()
	local w, cs = T.newWorld({ seed = 297 }), {}
	for i, name in ipairs({ T.ANITA, T.BOB, T.ANA }) do cs[i] = T.driver(w, name, { spot = "Orgrimmar", version = "2.9.7" }) end
	T.settle(w)
	for _, c in ipairs(cs) do
		c.W.Drive.opts().autoInvite, c.W.Drive.opts().watchPublic = true, true
		ok(c.W.Drive.SetOpen(true), c.player.name .. " opens")
	end
	w:advance(35)
	local a = cs[1]
	for name in pairs(w.channels) do if name:match("^wuber") then w:muteChannel(name, a, true) end end
	w:advance(1500)
	local row = cs[2].W.drivers[a.W.myKey]
	ok(row and row.state == "open" and row.via == "WHISPER", "he knows her by whisper only")
	w:addBot("Rita Rider", { spot = "Ratchet", faction = a.player.faction })
	w:botWhisper("Rita Rider", a, "summon Orgrimmar")
	w:advance(20)
	ok(a.W.Drive.Busy(), "she has a ride on the way")
	local function round(tag)
		local most = 0
		for i = 1, 12 do
			local name = "Muted" .. string.char(96 + i) .. " Test"
			if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction }) end
			w:chatFrom(name, "WTB summon to Orgrimmar", "CHANNEL", "Trade", a.player.faction)
			w:advance(12)
			most = math.max(most, #w:whispersTo(name, "reply"))
		end
		eq(most, 1, tag .. ": the most whispers one asker got")
	end
	round("during the ride")
	a.W.Drive.MarkPaid(a.W.Drive.customers["rita rider"])
	w:advance(30)
	round("asked again after the ride")
	T.clean(w)
end)
