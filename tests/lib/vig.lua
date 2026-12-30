-- VIG marks in tests, with the real check and the test key (tests/lib/vig_proofs.lua; the names with a proof are listed there):
--   local V = dofile(T.dir .. "/lib/vig.lua")
--   V.use(W, ...)              these clients check proofs with the test key
--   V.proof("Anita Lift")      a proof for that character (V.proof(name, 500): another number)
--   V.unlock(W)                the character W plays gets the mark: "/wuber vig <proof>"
--   V.give(W), V.take(W)       ... has it as if from an earlier session, without the party; has it no more
--   V.mark(W, "Bob Stone")     W has heard this player's claim and a proof that checked out (any name)
--   V.online(w, "Bob Stone")   that name plays without a client: a whisper to it arrives and is never answered. (Without it the
--                              game says "No player named", and the row of a driver whose whispers bounce goes, rightly.)
--   V.hear(w, r, name, o)      r hears a D of that name; o: flag, held, ver, price, count, rs (false: no ruleset), chat, order
--   V.prove(w, r, name, text, o)   r hears a VG of that name with this proof; o: stamp
--   V.apart(seed, fn, ...)     fn(...) while Net.Vig draws its waits from a generator of its own: everything else then draws the same
--                              numbers with marks and without, so two runs of one scene can be compared
local dir = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/lib/[^/]*$") or "tests"
local P = dofile(dir .. "/lib/vig_proofs.lua")
local V = { proof = P.proof }

function V.use(...)
	for _, W in ipairs({ ... }) do P.use(W) end
end

function V.unlock(W, serial)
	P.use(W)
	return W.UnlockVig((P.proof(W.UnitName("player"), serial, W.RulesetKnown())))
end

function V.give(W)
	P.use(W)
	W.db.vigProofs = W.db.vigProofs or {}
	W.db.vigProofs[W.myKey] = P.proof(W.UnitName("player"), nil, W.RulesetKnown())
	assert(W.IsVig(W.myKey), "the mark is there")
end

function V.take(W) W.db.vigProofs = {} end

function V.mark(W, name)
	W.VigHeard(name, "1")
	local m = W.Mod("Net.Vig").marks()[W.Key(name)]
	m.serial, m.by = 1, name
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
	f[22], f[25], f[26], f[34] = tostring(o.count or ""), o.flag or "", tostring(o.order or ""), o.held or ""
	f[29] = o.rs == nil and CODES[r.W.Ruleset() or ""] or o.rs or ""
	local chat = o.chat or "CHANNEL"
	w:inject(name, "D~1~" .. table.concat(f, "~"), chat, chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

function V.prove(w, r, name, text, o)
	local W = r.W
	w:inject(name, W.Encode("VG", "2", o and o.stamp or W.Mod("Net.Vig").stamp(text, W.Key(name)), text:sub(1, 60), text:sub(61, 120), text:sub(121)), "WHISPER", r)
	w:advance(1)
end

function V.apart(seed, fn, ...)
	local own, x = math.random, seed
	math.random = function(a, b)
		if debug.getinfo(2, "S").source:find("Net[/\\]Vig%.lua$") then
			x = (x * 16807) % 2147483647
			return x / 2147483647
		end
		if b then return own(a, b) elseif a then return own(a) end
		return own()
	end
	local out = { pcall(fn, ...) }
	math.random = own
	if not out[1] then error(out[2], 0) end
	return unpack(out, 2)
end

return V
