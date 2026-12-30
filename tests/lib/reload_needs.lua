-- tests/lib/reload_needs.lua: which old file names something that only a new file makes (tests/reload/needs_test.lua).
--
-- The rule of docs/RELOAD-PROOF.md: a file may be new only if nothing else breaks without it, because a player who updates and types
-- /reload plays on without it. A click test finds a break only where it clicks; this reads every line. It starts two windows, a whole
-- Wuber and one the way a game started with that release loads it, and takes every name the whole one has and the other has not:
-- fields of W, W.UI, W.Drive, W.Driver, W.Theme, W.FX and the modules' own tables, globals, module names. Then it reads the old files
-- for those names. W.MissingParts and its lists (UI/Commands.lua, W.FEATURE_PARTS in Core/Registry.lua) are there to name them; anybody else has to be in the list
-- Needs.KNOWN with what the player sees until the restart. Asking first ("if W.New then") is not enough to pass: a button that asks
-- first and then does nothing is dead without any Lua error.
--
-- local Needs = dofile(T.dir .. "/lib/reload_needs.lua")(T)
--   Needs.find(version, dir)   -> the uses as lines { file, line, name, from }, and the new names
--   Needs.judge(uses)          -> what is wrong, as lines (a use nobody wrote down; a written one that is gone)
-- What it cannot see: a name put together at run time, and a use through a table the new file fills under names old files loop over.
return function(T)
local H = T.H
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(H)
local Needs = { Old = Old }

-- old file -> new name -> what the player sees until he restarts the game.
-- (2.9.6 was released with three new files: Core/Proof.lua and Net/Vig.lua, the VIG mark's proof, and Net/Counts.lua, how far a summon
-- count is believed. They stay files of their own here, as they are in 2.9.6 and later. Every use asks first, and what is missing
-- without them is a mark or a number on the screen, never a button, a place in a list, a price or a step of a ride: a rider who had
-- 2.9.6 running has them, tests/reload/*_295_* and *_290_* play the rides of those who had not.)
local GOLD = "no driver has the gold VIG look, the player's own mark is not shown either, until the restart"
local COUNT = "a summon count is shown as the other Wuber says it, until the restart; no list goes by it"
-- (2.9.9's Net/ChannelSpread.lua, the many further channel names. Every use asks first whether it is there.)
local GIFT = "a ride the driver gives away is told in a line at the top (UI.Moments), as in 2.9, and the page after it thanks for the ride, until the restart"
local SPREAD = "nothing visible: it uses the first channel names only, as 2.9.6 does, until the restart; whispers and the list are the same"
-- (3.0.0's Net/Call.lua. Both uses ask first.)
local CALL = "nothing visible: a question that names a place is answered like any other question, as 2.9 does, until the restart"
-- (3.0.0's UI/Driver/FindClickers.lua and ICanClick.lua. The place that draws a button asks first; without the button nothing reaches its page.)
local CLICKERS = "the button Find clickers is not there, as on a page that is not short of clickers, until the restart; Invite a friend is"
local CANCLICK = "the button I can click is not there, until the restart; the rest of the page is the same"
Needs.KNOWN = {
	["UI/Driver/Crew.lua"] = { ["UI.Driver.FindClickers"] = CLICKERS },
	["UI/Driver/Wizard.lua"] = { ["UI.Driver.FindClickers"] = CLICKERS, ["UI.Driver.ICanClick"] = CANCLICK },
	["Core/Base.lua"] = { ProofCheck = GOLD, VigProven = GOLD, PIONEER_LIST = "no Pioneer Driver has a badge, as in 2.9 with its empty list, until the restart" },
	["Net/Base.lua"] = { ["Net.Vig"] = GOLD .. " (a proof that arrives is dropped, as an older Wuber drops it)", ["Net.ChannelSpread"] = SPREAD },
	["Net/Channels.lua"] = { ["Net.ChannelSpread"] = SPREAD },
	["Net/Transport.lua"] = { ["Net.ChannelSpread"] = SPREAD,
		proofWanted = "nothing is missing for good: a driver's mark may turn gold a little later, by a question of its own, until the restart" },
	["Net/RingTurn.lua"] = { ["Net.ChannelSpread"] = SPREAD },
	["Net/Beacons.lua"] = { VigHides = "a driver with a false mark is listed like any other, without the gold, until the restart",
		VigHeard = GOLD, sentD = GOLD, CountBelieved = COUNT, VigLooks = "a title is compared with fewer names, as in 2.9, until the restart", ["Net.Vig"] = "every driver is listed as an older Wuber lists them, whatever version their message names, until the restart" },
	["Net/Rides.lua"] = { VigShow = GOLD .. " (the request goes out before this is asked)" },
	["Net/Inbox.lua"] = { VigOther = GOLD .. " (so there is no proven name to keep apart from another)", VigHeard = GOLD, ["Net.Vig"] = GOLD, ["Net.ChannelSpread"] = SPREAD, ["Net.Call"] = CALL },
	["Net/ChannelSlots.lua"] = { ["Net.Call"] = CALL },
	["Drive/Rank.lua"] = { ["Net.Counts"] = "the player's own count goes on as it did, without the check of its pace, until the restart" },
	["Eats/Mage.lua"] = { CountBelieved = COUNT },
	["FX/Moments.lua"] = { ["UI.Gift"] = GIFT },
	["UI/Moments.lua"] = { ["UI.Gift"] = GIFT },
	["UI/Rider/Done.lua"] = { ["UI.Gift"] = GIFT },
	["UI/Settings/Panel.lua"] = { PIONEER_LIST = "nothing visible: the credits only ask whether their lists changed (3.0.0)" },
	["UI/Bug.lua"] = { ["UI.BugText"] = "the Bug report sheet opens and its verdict says that the update is only half there and the game must be restarted (3.0.0)" },
}

local SHORT = { UI = "W.UI", DR = "W.Drive", D = "W.Driver", T = "W.Theme", FX = "W.FX", Drive = "W.Drive", Driver = "W.Driver", Theme = "W.Theme", W = "W" }

local function read(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
local function source(dir, file) return H.memFiles[dir .. "/" .. file] or read((H.memBase[dir] or dir) .. "/" .. file) end

-- the tokens of a Lua source: { kind = "name" | "string" | "sign", text, line }
function Needs.tokens(src)
	local out, i, n, line = {}, 1, #src, 1
	local function add(kind, text) out[#out + 1] = { kind = kind, text = text, line = line } end
	local function skip(to) for _ in src:sub(i, to):gmatch("\n") do line = line + 1 end i = to + 1 end
	while i <= n do
		local c = src:sub(i, i)
		local eq = src:match("^%-%-%[(=*)%[", i)
		local str = not eq and src:match("^%[(=*)%[", i)
		if eq or str then
			local _, e = src:find("]" .. (eq or str) .. "]", i, true)
			e = e or n
			if str then add("string", src:sub(i + #str + 2, e - #str - 2)) end
			skip(e)
		elseif src:sub(i, i + 1) == "--" then i = src:find("\n", i, true) or n + 1
		elseif c == "\"" or c == "'" then
			local e = i + 1
			while e <= n and src:sub(e, e) ~= c do e = e + (src:sub(e, e) == "\\" and 2 or 1) end
			add("string", src:sub(i + 1, e - 1))
			skip(e)
		elseif c:find("[%a_]") then
			local w = src:match("^[%w_]+", i)
			add("name", w)
			i = i + #w
		elseif c:find("%d") then i = i + #src:match("^[%w%.]+", i)
		elseif c:find("%s") then if c == "\n" then line = line + 1 end i = i + 1
		else add("sign", c) i = i + 1 end
	end
	return out
end

-- every name of a window's Wuber: path of the table -> name -> true
local SKIP = { db = true, modules = true, _G = true }
local function namesOf(c)
	local out, seen = {}, {}
	local function walk(t, path, depth)
		if seen[t] or H.state[t] ~= nil then return end
		seen[t] = true
		local here = out[path] or {}
		out[path] = here
		for k, v in pairs(t) do
			if type(k) == "string" and k:find("^[%a_][%w_]*$") then
				here[k] = true
				if type(v) == "table" and depth > 0 and not SKIP[k] then walk(v, path .. "." .. k, depth - 1) end
			end
		end
	end
	local W = c.W
	for _, k in ipairs({ "UI", "Drive", "Driver", "Theme", "FX" }) do if type(W[k]) == "table" then walk(W[k], "W." .. k, 2) end end
	walk(W, "W", 2)
	for name in pairs(W.modules) do walk(W.Mod(name), "module " .. name, 1) end
	local env = {}
	for k in pairs(c.env) do if type(k) == "string" and k:find("^[%a_][%w_]*$") then env[k] = true end end
	out["the globals"] = env
	return out
end

-- the lines of UI/Commands.lua that say what is missing: naming a new file's part is their job
local function askers(src)
	local ok, inside, n = {}, false, 0
	for text in (src .. "\n"):gmatch("(.-)\n") do
		n = n + 1
		if text:find("^function W%.MissingParts%(%)") then inside = true end
		if inside or text:find("^local %u+_PARTS = ") then ok[n] = true end
		if inside and text:find("^end") then inside = false end
	end
	return ok
end
-- the generated list in Core/Registry.lua that W.MissingParts reads (tools/features.lua): the files every feature ships. Its lines only.
local function featureList(src)
	local ok, inside, n = {}, false, 0
	for text in (src .. "\n"):gmatch("(.-)\n") do
		n = n + 1
		if text:find("^W%.FEATURE_PARTS = {") then inside = true end
		if inside then ok[n] = true end
		if text:find("^}") then inside = false end
	end
	return ok
end

function Needs.find(version, dir)
	local home = dir or H.ADDONS.Wuber
	local missing, new = {}, {}
	for _, file in ipairs(Old.missing(version, dir)) do missing[file] = Needs.tokens(source(home, file)) end
	if not next(missing) then return {}, {} end
	local w = T.newWorld({ seed = 42 })
	local dirs = dir and { Wuber = dir } or nil
	local whole = w:addClient("Whole One", { spot = "Undercity", class = "WARLOCK", addonDirs = dirs })
	local half = w:addClient("Half One", { spot = "Undercity", class = "WARLOCK", addonDirs = dirs, knownFiles = { Wuber = Old.get(version).known } })
	w:advance(3)
	T.eq(#whole.notLoaded, 0, "control: a whole Wuber")
	T.ok(#half.notLoaded > 0, "control: a half-new Wuber")
	-- (a name counts only when a new file writes it down itself: two windows also differ by who plays in them)
	local said = {}
	for file, tokens in pairs(missing) do
		for _, t in ipairs(tokens) do if t.kind ~= "sign" then said[t.text] = said[t.text] or file end end
	end
	local a, b = namesOf(whole), namesOf(half)
	local elsewhere = {}
	for _, names in pairs(b) do for k in pairs(names) do elsewhere[k] = true end end
	for path, names in pairs(a) do
		local old = b[path]
		if old or path:find("^module ") == nil then
			for k in pairs(names) do
				if not (old and old[k]) and said[k] and (old or not elsewhere[k]) then
					new[k] = new[k] or { from = said[k], at = {}, alone = not elsewhere[k] }
					new[k].at[path] = true
				end
			end
		end
	end
	local modules = {}
	for name in pairs(whole.W.modules) do if not half.W.modules[name] then modules[name] = said[name] or "a new file" end end
	local uses = {}
	for _, file in ipairs(H.tocFiles("Wuber", dir)) do
		if not missing[file] and file:find("%.lua$") and not file:find("^Locales/") then
			local src = source(home, file)
			local may = file == "UI/Commands.lua" and askers(src) or file == "Core/Registry.lua" and featureList(src) or {}
			local tokens, me = nil, nil
			local maybe = false
			for k in pairs(new) do maybe = maybe or src:find(k, 1, true) ~= nil end
			for k in pairs(modules) do maybe = maybe or src:find(k, 1, true) ~= nil end
			tokens = maybe and Needs.tokens(src) or {}
			for i, t in ipairs(tokens) do
				local before, base = tokens[i - 1], tokens[i - 2]
				if t.kind == "string" and i > 3 and before.text == "(" and base.text == "Module" then me = me or t.text end
				local hit, from
				if t.kind == "string" and modules[t.text] then hit, from = t.text, modules[t.text]
				elseif new[t.text] then
					local x = new[t.text]
					if t.kind == "string" then hit = x.alone
					elseif before and (before.text == "." or before.text == ":") and not (base and base.text == ".") then
						local owner = base and (base.text == "Mod" and me and "module " .. me or SHORT[base.text])
						hit = x.alone or (owner and x.at[owner])
					elseif x.at["the globals"] then hit = x.alone end
					hit, from = hit and t.text, x.from
				end
				if hit and not may[t.line] then uses[#uses + 1] = { file = file, line = t.line, name = hit, from = from } end
			end
		end
	end
	return uses, new, modules
end

function Needs.judge(uses)
	local bad, met = {}, {}
	for _, u in ipairs(uses) do
		local known = Needs.KNOWN[u.file] and Needs.KNOWN[u.file][u.name]
		if known then met[u.file .. " " .. u.name] = true
		else
			bad[#bad + 1] = ("%s:%d uses %s, which only the new file %s makes: a player who updates and types /reload has the one without the other")
				:format(u.file, u.line, u.name, u.from)
		end
	end
	for file, names in pairs(Needs.KNOWN) do
		for name, why in pairs(names) do
			if type(why) ~= "string" or #why < 20 then bad[#bad + 1] = file .. " " .. name .. ": what does the player see until the restart?" end
			if not met[file .. " " .. name] then bad[#bad + 1] = file .. " no longer uses " .. name .. ": take it off Needs.KNOWN" end
		end
	end
	return bad
end

return Needs
end
