-- The bug hunt gives a card that stands beside the window for a while a moment before it judges it, and does not miss it after a /reload.
-- UI/InFlight.lua has one of those: the Helper's address to copy (3.0.0: the cards that came by themselves from that file are gone).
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

test("self cards: the hunt knows the card with the Helper's address, all of its pieces", function()
	eq(probe("cards"), "fail|WuberHelperCopyBox all", "whose pieces count as a card that goes again")
end)

test("self cards: the address that was up before a /reload is no lost text", function()
	eq(probe("reload"):match("^[^|]*"), "pass", "universal.reload_same with the address up")
end)
