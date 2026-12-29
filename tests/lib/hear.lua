-- Drivers who are only heard: a D from a name that plays without a client.
--   local V = dofile(T.dir .. "/lib/hear.lua")
--   V.world(W, ...)            these clients know their world: V.WORLD unless the scene has one (the fake game names none, as the real one)
--   V.online(w, "Bob Stone")   that name plays without a client: a whisper to it arrives and is never answered. (Without it the
--                              game says "No player named", and the row of a driver whose whispers bounce goes, rightly.)
--   V.hear(w, r, name, o)      r hears a D of that name; o: ver, price, count, rs (false: no ruleset), chat, order,
--                              fields ({ [number] = text }: any other field of the D)
local V = { WORLD = "EU-PvE" }

function V.world(...)
	for _, W in ipairs({ ... }) do
		if not W.RulesetKnown() then W.Char().ruleset = V.WORLD end
	end
end

function V.online(w, name)
	local function plain(s) return tostring(s):lower():gsub("[%s%-]+", " ") end
	if not w.ghosts then
		w.ghosts = {}
		local real = w.sendAddon
		w.sendAddon = function(self, c, prefix, text, chat, target, ...)
			if chat == "WHISPER" and w.ghosts[plain(target)] then
				self.addonLog[#self.addonLog + 1] = { prefix = prefix, text = text, chatType = chat, target = target, from = c.player.name, result = 0 }
				return 0
			end
			return real(self, c, prefix, text, chat, target, ...)
		end
	end
	w.ghosts[plain(name)] = true
end

local CODES = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D", ["EU-HC"] = "E",
	["US-PvE"] = "F", ["US-PvP"] = "G", ["US-RP"] = "H", ["US-RPPvP"] = "I", ["US-HC"] = "J" }
function V.hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[22], f[26] = tostring(o.count or ""), tostring(o.order or "")
	f[29] = o.rs == nil and CODES[r.W.Ruleset() or ""] or o.rs or ""
	for i, text in pairs(o.fields or {}) do f[i] = text end
	local chat = o.chat or "CHANNEL"
	w:inject(name, "D~1~" .. table.concat(f, "~"), chat, chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

return V
