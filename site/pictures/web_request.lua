-- One driver's page, to Booty Bay, against flying
local D = dofile("tests/gallery/screens/slots_request_driver.lua")
local set = D.data
D.id, D.allow, D.spot = "web_request", nil, "Undercity"
D.data = function(g) set(g) g.W.db.eatsOff = false end
D.states = { { id = "booty", data = { driver = { avgSummon = 45, rank = 640 }, place = "Booty Bay", price = 15000, fly = 12 * 60, measured = true, coins = 2300 }, shows = { "Fly", "Summon" } } }
return D
