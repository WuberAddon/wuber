-- Helper for tests/v3_cut/self_cards_test.lua; not a test itself (its name does not end in _test.lua).
-- Runs one case of the bug hunt in this process and prints one line: "<status>|<what it saw>".
--   lua5.1 tests/v3_cut/self_cards_probe.lua cards | reload
local here = ((arg and arg[0]) or ""):gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local Hunt = dofile(here .. "/../hunt/lib.lua")
Hunt.init({})
local U = dofile("tests/hunt/lib/universal_util.lua")
local S, visible = Hunt.H.state, Hunt.H.visible
local which = arg[1]

local function run(promise, sit, seed)
	local res = Hunt.runPromise(promise, sit, seed, { always = false })
	print((res.status or "?") .. "|" .. tostring(res.seen or res.detail))
end

-- "said/pieces": how many of a card's own visible pieces the hunt takes for a card that comes up by itself
local function said(ctx, name)
	local root = rawget(ctx.me.env, name)
	if not (root and visible(root)) then return name .. " is not up" end
	local pieces, yes = 0, 0
	for _, o in ipairs(ctx.me.widgets) do
		local p = S[o].parent
		while p and p ~= root do p = S[p].parent end
		local piece = U.E.nameOf(o)
		-- (the portal of the offer comes from FX/Effects.lua: that counts as an effect in every card)
		if p and visible(o) and piece:find("^InFlight%.lua:") and not piece:find("(Effects.lua)", 1, true) then
			pieces = pieces + 1
			if U.fxOwned(piece, ctx.me) then yes = yes + 1 end
		end
	end
	return name .. " " .. (pieces == 0 and "no pieces" or yes == pieces and "all" or yes == 0 and "none" or yes .. " of " .. pieces)
end

if which == "cards" then
	Hunt.promise({ id = "probe.self_cards", kind = "scenario", text = "probe", check = function(ctx)
		local W = ctx.W
		local UI = W.UI
		local out = {}
		ctx:advance(70)
		-- (4.2.1) the click that brought the Helper's address up, for a player without the Helper
		W.HelperStatus = function() return "none" end
		UI.Toggle(true)
		ctx:advance(1)
		ctx.me:clickOn(UI.state.phone.signal)
		ctx:advance(0.5)
		out[#out + 1] = said(ctx, "WuberHelperCopyBox")
		out[#out + 1] = "Help " .. (UI.HelpShown() and "open" or "shut")
		ctx:fail(table.concat(out, ", "))
	end })
	run("probe.self_cards", { phone = "closed", ride = "none" }, 11)
elseif which == "reload" then
	-- (4.2.1) the Helper's address to copy stood beside the window here; there is no such card now, so the /reload is judged without one
	local build = Hunt.build
	Hunt.build = function(...)
		local ctx = build(...)
		if ctx and ctx.me and ctx.W then
			if ctx.W.UI.ShowHelperCopy ~= nil or rawget(ctx.me.env, "WuberHelperCopyBox") ~= nil then error("the address to copy is still there") end
		end
		return ctx
	end
	run("universal.reload_same", { phone = "home" }, 11)
else
	print("broken|no such case " .. tostring(which))
end
