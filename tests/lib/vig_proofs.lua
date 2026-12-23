-- Proofs for tests (tests/fixtures/vig-proofs.txt, made by tests/tools/vig_vectors.py with a TEST key):
--   local P = dofile(T.dir .. "/lib/vig_proofs.lua")
--   P.use(W)                    this window checks proofs with the test key, whatever key the addon ships, and knows its world:
--                               P.WORLD unless the scene has one (the fake game names none, as the real one)
--   P.proof("Anita Lift")       a proof for that character of P.WORLD; P.proof("Anita Lift", 500) the one with that serial number;
--                               a third argument names another world
--   P.good, P.bad, P.near, P.public     every row
local dir = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/lib/[^/]*$") or "tests"
local P = { good = {}, bad = {}, near = {}, WORLD = "EU-PvE" }

for line in io.lines(dir .. "/fixtures/vig-proofs.txt") do
	local f = {}
	for v in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = v end
	if f[1] == "public" then
		P.public = f[2]
	elseif f[1] == "good" then
		P.good[#P.good + 1] = { serial = tonumber(f[2]), world = f[3], name = f[4]:gsub("\\t", "\t"), key = f[5], proof = f[6] }
	elseif f[1] == "bad" then
		local g = P.good[tonumber(f[2])]
		P.bad[#P.bad + 1] = { text = g.proof:sub(1, tonumber(f[3]) - 1) .. f[5] .. g.proof:sub(tonumber(f[4]) + 1), name = f[6] ~= "" and f[6] or g.name,
			world = f[7] ~= "" and f[7] or g.world, line = line }
	elseif f[1] == "near" then
		P.near[#P.near + 1] = { good = P.good[tonumber(f[2])], limb = f[3], block = f[4]:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end) }
	end
end

function P.use(W)
	W.Mod("Core.Proof").PUBLIC = P.public
	if not W.RulesetKnown() then W.Char().ruleset = P.WORLD end
end

function P.proof(name, serial, world)
	for _, g in ipairs(P.good) do
		if g.name == name and g.world == (world or P.WORLD) and (serial == nil or g.serial == serial) then return g.proof, g.serial end
	end
	error("no test proof for " .. tostring(name) .. ": add the name to tests/tools/vig_vectors.py", 2)
end

return P
