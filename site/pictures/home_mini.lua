-- The small driving window: the big button and its riders, with the large window shut (tools/site-pictures.py)
local decl = dofile("tests/gallery/screens/mini.lua")
decl.id, decl.allow = "home_mini", nil
decl.states = { { id = "evening", title = "a good evening", data = { asking = 5, goal = 50000, earned = 32000, run = 4,
	riders = { { state = "joined" }, { state = "arrived" }, { state = "invited" } } }, shows = { "Main window" } } }
return decl
