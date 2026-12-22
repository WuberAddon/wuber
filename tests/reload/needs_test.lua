-- The /reload proof: no old file needs, or asks for, a part that only a new file makes (tests/lib/reload_needs.lua, docs/RELOAD-PROOF.md).
-- The click tests find a break where they click; this one reads every line of every old file, so it also finds the button no test reaches
-- and the button that asks first and then does nothing.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local Needs = dofile(T.dir .. "/lib/reload_needs.lua")(T)
local B = dofile(T.dir .. "/lib/reload_broken.lua")(T)
local Old = Needs.Old

test("reload needs: no old file uses what only a new file makes, from any packed release", function()
	local all, seen = {}, {}
	for _, version in ipairs(Old.versions) do
		local uses, new, modules = Needs.find(version)
		ok(#Old.missing(version) == 0 or next(new) or next(modules), "control: the files new since " .. version .. " make something")
		for _, u in ipairs(uses) do
			local id = u.file .. u.line .. u.name
			if not seen[id] then seen[id], all[#all + 1] = true, u end
		end
	end
	local bad = Needs.judge(all)
	ok(#bad == 0, #bad .. " problem(s). Put it into an old file; if nothing breaks without it, write what the player sees into Needs.KNOWN:\n  "
		.. table.concat(bad, "\n  "))
end)

-- the same on copies that need a new file, or ask for it first and leave a dead button
local function uses(path, from, to) return (Needs.find(B.FROM, B.copy(path, from, to, B.USE))) end
local function unknown(path, from, to) return Needs.unknown(uses(path, from, to)) end
local function caught(what, list, file)
	local n = 0
	for _, u in ipairs(list) do if u.file == file and u.name == "ReloadNew" then n = n + 1 end end
	ok(n > 0, what .. " was not seen")
	ok(#Needs.judge(list) > 0, what .. " is judged wrong")
end
test("reload needs: a copy where an old file uses the new one on a click no test makes is caught", function()
	caught("the use", uses(B.BACK[1], B.BACK[2], B.BACK[3]), B.BACK[1])
end)
test("reload needs: a copy whose button asks first and then does nothing is caught", function()
	caught("the question", uses("UI/Rider/Cards.lua", "\t\tUI.Show(\"confirm\", self.key)\n\tend)\n\tT.Tip(c,",
		"\t\tif W.ReloadNew then UI.Show(\"confirm\", self.key) end\n\tend)\n\tT.Tip(c,"), "UI/Rider/Cards.lua")
end)
test("reload needs: a new file that nobody uses is fine, and W.MissingParts may name it", function()
	local list = unknown("UI/Commands.lua", "function W.MissingParts()\n\tlocal DR = W.Drive\n\tlocal out = {}\n",
		"function W.MissingParts()\n\tlocal DR = W.Drive\n\tlocal out = {}\n\tif not W.ReloadNew then out[1] = \"Core_ReloadNew\" end\n")
	eq(#list, 0, "uses: " .. (list[1] and list[1].file .. ":" .. list[1].line .. " " .. list[1].name or ""))
end)
test("reload needs: the list of the features' files may name it, the line after that list may not", function()
	local END = "-- END FEATURES\n"
	local list = unknown("Core/Registry.lua", "W.FEATURE_PARTS = {\n", "W.FEATURE_PARTS = {\n\t\"ReloadNew\",\n")
	eq(#list, 0, "uses: " .. (list[1] and list[1].file .. ":" .. list[1].line .. " " .. list[1].name or ""))
	caught("the line after the list", uses("Core/Registry.lua", END, END .. "W.reloadProbe = W.ReloadNew\n"), "Core/Registry.lua")
end)
