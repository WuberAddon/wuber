-- Earnings after a good week (tools/site-pictures.py)
local decl = dofile("tests/gallery/screens/earnings.lua")
local week
for _, s in ipairs(decl.states) do if s.id == "week" then week = s end end
week.data.rating = nil -- (riders give no stars any more)
week.data.goal, week.data.earned = 50000, 32000
decl.id, decl.states, decl.allow = "home_earnings", { week }, nil
return decl
