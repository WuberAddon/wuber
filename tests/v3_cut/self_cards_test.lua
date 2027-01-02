-- The bug hunt gives a card that stands beside the window for a while a moment before it judges it, and does not miss it after a /reload.
-- UI/InFlight.lua had one of those: the Helper's address to copy (3.0.0: the cards that came by themselves from that file are gone).
-- (4.2.1) That card is gone too: the hunt finds none after the click that brought it up, and a /reload is judged without one.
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

test("self cards: the hunt finds no card with the Helper's address: the click that brought it up opens Help", function()
	eq(probe("cards"), "fail|WuberHelperCopyBox is not up, Help open", "what the hunt sees after a click on the signal bars")
end)

test("self cards: with no address card there is nothing for a /reload to lose", function()
	eq(probe("reload"):match("^[^|]*"), "pass", "universal.reload_same on Ride home, no card of UI/InFlight.lua beside the window")
end)
