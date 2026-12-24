local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

test("r33 j3 AUD-113: Test says 'sent' to the alert character while the game blocks addon whispers", function()
	local w = H.NewWorld({})
	local wub = w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE" })
	local ana = w:addClient("Ana Smith", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(5)
	ana:slash("/wuber drive bell Wuber Rocks")
	w:advance(3)
	local function count()
		local n = 0
		for _, e in ipairs(w.addonLog) do
			if e.prefix == "WUBERT" and e.from == "Ana Smith" and e.chatType == "WHISPER" and (e.text or ""):match("^B[EH]~") and e.result == 0 then n = n + 1 end
		end
		return n
	end
	local okT, how = ana.W.Drive.BellTest()
	w:advance(4)
	eq(okT, true, "control: with nothing blocked the test goes out")
	eq(how, "sent")
	ok(count() >= 2, "control: the hello and the test alert reached the wire: " .. count())
	ok(wub:said("Test from Ana") or #wub.W.db.drive.bell.team > 0, "control: the alert character heard")
	-- the game refuses addon messages, while the call runs (2.9.15: such a refusal is not saved, the messages rest for a while)
	local before = count()
	local api, refuse = ana.env.C_ChatInfo, true
	local send = api.SendAddonMessage
	api.SendAddonMessage = function(prefix, ...)
		if refuse and prefix == "WUBERT" then ana:fire("ADDON_ACTION_BLOCKED", "Wuber", "UNKNOWN()") return end
		return send(prefix, ...)
	end
	w:advance(700) -- clear the 5 s repeat guard
	for _, at in ipairs({ "refused just now", "it rests", "refused again" }) do
		okT, how = ana.W.Drive.BellTest()
		eq(okT, false, at .. ": Settings > Test says '" .. tostring(how) .. "' (ok=" .. tostring(okT) .. ") but nothing was sent")
		w:advance(at == "refused just now" and 2 or 40)
		eq(count(), before, "no new alert whisper can go out while the game refuses them")
	end
	refuse = false
	w:advance(700)
	okT, how = ana.W.Drive.BellTest()
	w:advance(4)
	eq(okT, true, "over: it goes out again") eq(how, "sent")
	ok(count() > before, "and is on the wire")
	T.clean(w)
end)
