-- Players without a window of their own in tests, and what an older release says of its gold mark:
--   local S = dofile(T.dir .. "/lib/strangers.lua")
--   S.online(w, "Bob Stone")   that name plays without a client: a whisper to it arrives and is never answered. (Without it the
--                              game says "No player named", and the row of a driver whose whispers bounce goes, rightly.)
--   S.hear(w, r, name, o)      r hears a D of that name; o: flag (field 25), held (field 34), ver, price, count, rs (false: no
--                              ruleset), chat, order
--   S.knows(W, ...)            these windows know their server type: EU-PvE, unless the scene gave them one (the fake game names
--                              none, as the real one)
--   S.claim(W)                 W is the Wuber of a release that knew the gold mark (2.6.3 to 4.2.0): from now on it says in every
--                              D and Q that it has one, and hands out PROOF to whoever asks. Any other Wuber is left as it is.
--   S.PROOF                    a text of the shape those releases sent as a proof; it proves nothing
local S = { PROOF = "1." .. ("A"):rep(171) }

function S.online(w, name)
	local function plain(s) return tostring(s):lower():gsub("[%s%-]+", " ") end
	if not w.ghosts then
		w.ghosts = {}
		local real = w.sendAddon
		w.sendAddon = function(self, c, prefix, text, chat, target, ...)
			if chat == "WHISPER" and w.ghosts[plain(target)] then
				self.addonLog[#self.addonLog + 1] = { prefix = prefix, text = text, chatType = chat, target = target, from = c.player.name, result = 0, at = self.time }
				return 0
			end
			return real(self, c, prefix, text, chat, target, ...)
		end
	end
	w.ghosts[plain(name)] = true
end

local CODES = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D", ["EU-HC"] = "E",
	["US-PvE"] = "F", ["US-PvP"] = "G", ["US-RP"] = "H", ["US-RPPvP"] = "I", ["US-HC"] = "J" }
function S.hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then S.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[22], f[25], f[26], f[34] = tostring(o.count or ""), o.flag or "", tostring(o.order or ""), o.held or ""
	f[29] = o.rs == nil and CODES[r.W.Ruleset() or ""] or o.rs or ""
	local chat = o.chat or "CHANNEL"
	w:inject(name, "D~1~" .. table.concat(f, "~"), chat, chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

function S.knows(...)
	for _, W in ipairs({ ... }) do
		if W.RulesetKnown and not W.RulesetKnown() then W.Char().ruleset = "EU-PvE" end -- (2.8.2 asks nobody: it takes its own guess)
	end
end

function S.claim(W)
	if W.VigFlag then W.VigFlag = function() return "1" end end
	if W.VigProof then W.VigProof = function() return S.PROOF end end
end

return S
