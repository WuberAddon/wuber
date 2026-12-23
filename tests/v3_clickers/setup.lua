-- Shared by the tests of the Clickers tab (version 3). Not a test file. local K = assert(loadfile(T.dir .. "/v3_clickers/setup.lua"))(T)
local T = ...
local C = assert(loadfile(T.dir .. "/v3_crew/setup.lua"))(T)
local K = { C = C, key = C.key }

function K.mod(a) return a.W.Mod("UI.Clickers") end
function K.data(a, used) return C.data(a, K.mod(a), { page = K.mod(a).page }, used) end

-- What another player's Wuber says, as it comes in: ask (a Warlock asks), avail ("I can click"), offer (offers to click)
function K.hear(a, what, name, place, need, split)
	local f = what == "ask" and { "A", place or "Undercity", "0", tostring(need or 1), "H", "30", split }
		or what == "avail" and { "V", place or "Undercity", "0", "H" } or { "O", "H" }
	a.W.Mod("Net.Clickers").heard(name .. "-Realm", name, C.key(name), f, what == "offer" and "WHISPER" or "CHANNEL")
end

-- The tab, open -> its board
function K.open(w, a)
	a.W.db.coach, a.W.db.sizeAsked = true, true
	a.W.UI.Toggle(true)
	T.ok(a.W.UI.SelectTab("Clickers"), "the Clickers tab opens")
	w:advance(1)
	return a.W.UI.ClickersBoard.Board()
end

-- Whom this window asked into the crew
function K.asked(a)
	local sent, orig = {}, a.W.Drive.OfferCrew
	a.W.Drive.OfferCrew = function(n, ...) sent[#sent + 1] = n return orig(n, ...) end
	return sent
end

function K.done(w)
	T.eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

return K
