local D = dofile("tests/gallery/screens/trips.lua")
D.id, D.allow = "web_trips", nil
D.states = { { id = "silver", data = { rides = 17, trip = { price = 12500, stars = false, saved = 720 }, silver = true }, shows = { "Trips", "Time saved" } } }
return D
