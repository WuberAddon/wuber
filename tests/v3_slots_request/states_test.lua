-- tests/v3_slots_request/states_test.lua: every state of states.lua on the page as it is drawn: the words a player must find are there,
-- the main button says what it should, and one press of it asks the driver shown at the price shown, or nobody. In a fight and out of
-- one. The page is read as a player reads it (tests/lib/player.lua), so the same test judges the drawing of 2.9 and the new one.
-- Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local States = dofile(T.dir .. "/v3_slots_request/states.lua")
local Words = assert(loadfile(T.dir .. "/gallery/words.lua"))({ plain = X.P.plain })
local P, C = X.P, X.C

for _, page in ipairs({ "driver", "place", "where", "ask", "raid" }) do
	for _, s in ipairs(States[page]) do
		local name = ("slots-request state: %s, %s (%s)"):format(page, s.title, s.id)
		local function body()
			local S, g = X.made(s.data)
			S.r.wide = s.views ~= nil and s.views[1] == "unfolded" or nil
			States.setUp(g)
			S.UI.Toggle(true)
			S.w:advance(3)
			States.open(g, page)
			if s.after then s.after(g) end
			local function shown(entry)
				for _, line in ipairs(X.lines(S)) do if Words.is(S.W, entry, line) then return true end end
				return false
			end
			for _, entry in ipairs(s.shows) do
				ok(shown(entry), ("\"%s\" is not on the page: %s"):format(type(entry) == "table" and entry[1] or entry, P.words(S.r, P.page(S.r))))
			end
			if s.counts then ok(shown(s.counts), ("\"%s\" is not on the page"):format(s.counts)) end -- (not in the gallery: a language may have more than two forms)
			local slot = S.UI.SlotButtons().request
			if s.button and not s.unseen then ok(shown(s.button), ("the button \"%s\" is not on the page: %s"):format(s.button, P.words(S.r, P.page(S.r)))) end
			if s.asks then
				ok(slot, "the button asks nobody")
				ok(X.saysOn(S, slot, s.button, Words), "the button that asks says other words: " .. P.words(S.r, slot))
				local sent = X.click(S, slot)
				X.one(S, sent, s.asks, "one press", s.data.fight)
			else
				eq(slot, nil, "no button of this page asks for a summon (" .. tostring(slot and P.words(S.r, slot)) .. ")")
				local b = s.button and X.pickLine(S, s.button, Words)
				if b then
					local sent, said = X.click(S, b)
					X.nobody(sent, "a press of \"" .. s.button .. "\"")
					if s.dead then
						local words = (S.W.Mod("UI.Secure").BLOCK_TEXT or {})[s.why]
						ok(shown(s.button) or said == words, "it says why")
					end
				end
			end
			T.clean(S.w)
		end
		if s.waits then X.waits(name, { fails = "no button of this page asks", turns = s.waits }, body) else test(name, body) end
	end
end
