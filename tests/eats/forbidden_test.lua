-- Wuber Eats E4, the calls Eats never makes (hard rules 2, 3 and 4): no Eats file calls SetTradeMoney, AcceptTrade,
-- InviteUnit, TargetUnit, CastSpellByName, SendChatMessage or UninviteUnit (a static scan of Wuber/Eats and
-- Wuber/UI/Eats with the comments taken out), and a live spy on both clients through one whole order (order, accept,
-- the trade, I got it, the stars) sees none of them called. (2.9.2) The one exception: the Mage's Wuber invites the
-- order's buyer once on Accept, W.Invite in Eats/Track.lua only (so the buyer gets a party dot and a portrait); the spy
-- sees exactly that one invite.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats forbidden"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local NAMES = { "SetTradeMoney", "AcceptTrade", "InviteUnit", "TargetUnit", "CastSpellByName", "SendChatMessage", "UninviteUnit" }

-- the code of a Lua file with its comments taken out (strings stay)
local function code(src)
	src = src:gsub("%-%-%[(=*)%[.-%]%1%]", "")
	src = src:gsub("%-%-[^\n]*", "")
	return src
end

-- (a guard: it passes on today's code too; it pins the rule for every later Eats file)
test("eats forbidden: no Eats file names a forbidden call", function()
	local n = 0
	for _, f in ipairs(E.FILES) do
		local path = T.dir .. "/../Wuber/" .. f:gsub("\\", "/")
		local src = T.readFile(path)
		ok(src ~= nil, "read " .. path)
		if src then
			n = n + 1
			local c = code(src)
			for _, name in ipairs(NAMES) do
				ok(not c:find("%f[%w_]" .. name .. "%f[^%w_]"), f .. " calls " .. name)
			end
			ok(not c:find("W%.Invite%f[^%w_]") or f == "Eats\\Track.lua", f .. ": W.Invite only in Eats/Track.lua (the buyer's invite)")
			ok(not c:find("InitiateTrade", 1, true) or f == "UI\\Eats\\Handover.lua", f .. ": InitiateTrade only in the hand-over screen (the Open trade click)")
		end
	end
	eq(n, #E.FILES, "every Eats file read")
end)

test("eats forbidden: a whole order calls none of them (live spy on both clients)", function()
	local w, m, b, id = E.accepted()
	if not id then ok(false, "an accepted order") T.clean(w) return end
	local calls = {}
	local function wrap(c, tbl, key, label)
		local orig = tbl and tbl[key]
		if type(orig) ~= "function" then return end
		tbl[key] = function(...)
			calls[#calls + 1] = c.player.name .. ": " .. label
			return orig(...)
		end
	end
	for _, c in ipairs({ m, b }) do
		local env = c.env
		for _, name in ipairs({ "AcceptTrade", "InviteUnit", "TargetUnit", "CastSpellByName", "SendChatMessage", "SetTradeMoney", "UninviteUnit" }) do
			wrap(c, env, name, name)
		end
		wrap(c, env.C_TradeInfo, "SetTradeMoney", "C_TradeInfo.SetTradeMoney")
		wrap(c, env.C_PartyInfo, "InviteUnit", "C_PartyInfo.InviteUnit")
		wrap(c, c.W, "Invite", "W.Invite")
	end
	m.player.target = b.player
	m:fire("PLAYER_TARGET_CHANGED")
	if T.HAVE_UI then
		E.console(m)
		local card = E.card(b, 320)
		if card and card.open then card.open(true) end
	end
	E.trade(w, m, b)
	ok(type(b.W.Eats.Rate) == "function", "Eats.Rate is there")
	if type(b.W.Eats.Rate) == "function" then b.W.Eats.Rate(id, 5) end
	w:advance(20)
	eq((b.W.Eats.Order(id) or {}).state, "delivered", "the order went the whole way")
	local invites, others = 0, {}
	for _, c in ipairs(calls) do
		if c == m.player.name .. ": W.Invite" then
			invites = invites + 1
		elseif c ~= m.player.name .. ": C_PartyInfo.InviteUnit" and c ~= m.player.name .. ": InviteUnit" then
			others[#others + 1] = c -- (the game call inside that W.Invite is the same invite)
		end
	end
	eq(invites, 0, "(2.9.2) no invite after the accept (the one invite went on Accept, before the spy)")
	local toBuyer = 0
	for _, e in ipairs(w.invites or {}) do if e.from == MAGE and e.to == BUYER then toBuyer = toBuyer + 1 end end
	eq(#(w.invites or {}), 1, "(2.9.2) one invite in the whole order")
	eq(toBuyer, 1, "(2.9.2) from the Mage to the buyer")
	eq(table.concat(others, "; "), "", "no other forbidden call")
	eq(#w.violations, 0, "no violation")
	T.clean(w)
end)
