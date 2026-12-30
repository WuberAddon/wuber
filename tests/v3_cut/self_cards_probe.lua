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
		local function look(name, show, hide)
			show()
			ctx:advance(0.5)
			out[#out + 1] = said(ctx, name)
			hide(true)
			ctx:advance(0.5)
		end
		look("WuberHelperCopyBox", UI.ShowHelperCopy, UI.HideHelperCopy)
		ctx:fail(table.concat(out, ", "))
	end })
	run("probe.self_cards", { phone = "closed", ride = "none" }, 11)
elseif which == "reload" then
	-- the Helper's address to copy is up beside the window; the player opened it, so after the /reload it is gone, as it should be
	local build = Hunt.build
	Hunt.build = function(...)
		local ctx = build(...)
		if ctx and ctx.me and ctx.W then
			ctx.W.UI.ShowHelperCopy()
			local box = rawget(ctx.me.env, "WuberHelperCopyBox")
			if not (box and visible(box)) then error("the address to copy is not up") end
		end
		return ctx
	end
	run("universal.reload_same", { phone = "home" }, 11)
else
	print("broken|no such case " .. tostring(which))
end
