local D = dofile("tests/gallery/screens/setshell_help.lua")
D.id, D.allow, D.states = "web_help", nil, { { id = "first", after = function(g) g.UI.ScrollHelp(-0.13) g.wait(2) end, shows = { "How Wuber finds drivers" } } }
return D
