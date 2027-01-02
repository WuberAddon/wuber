local D = dofile("tests/gallery/screens/home.lua")
local by, set = {}, D.data
for _, s in ipairs(D.states) do by[s.id] = s end
local seen, where = by.seen, by.whereto_stow
seen.data = { seen = { { place = "Undercity", count = 3, ago = 1500 }, { place = "Ratchet", count = 1, ago = 9000 }, { place = "Booty Bay", count = 2, ago = 14000 }, { place = "Gadgetzan", count = 2, ago = 21000 } } }
where.data = { drivers = 12, simple = true, eats = 1, stow = { "Feralas", "Durotar", "Mulgore" } }
D.id, D.allow, D.states = "web_home", nil, { seen, where }
return D
