-- The bug hunt gives a card that comes up by itself a moment before it judges it, and does not miss it after a /reload. Five of those
-- cards are in UI/InFlight.lua since 3.0 (the Helper's nudge, its copy box, "Get Wuber Helper", the Mage tip, the realm question). The
-- hunt told them by their old file, Bird.lua. The flight offer, InFlight's own card, never had that moment and must not get it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq = T.test, T.eq

local function probe(case)
	local lua = ((arg and arg[-1]) or "lua5.1"):gsub("\\", "/")
	local p = io.popen(('cd %s && "%s" tests/v3_cut/self_cards_probe.lua %s 2>&1'):format(T.dir .. "/..", lua, case))
	local out = p and p:read("*a") or ""
	if p then p:close() end
	return out:match("([^\r\n]*)%s*$") or ""
end

test("self cards: the hunt knows the five cards of InFlight.lua that come up by themselves, and not the flight offer", function()
	eq(probe("cards"), "fail|WuberHelperNudgeCard all, WuberHelperCopyBox all, WuberGetHelperCard all, WuberMageTipCard all, "
		.. "WuberRealmAskCard all, WuberInFlight none", "whose pieces count as a card that comes up by itself")
end)

test("self cards: a realm question that was up before a /reload is no lost text", function()
	eq(probe("reload"):match("^[^|]*"), "pass", "universal.reload_same with the question up")
end)
