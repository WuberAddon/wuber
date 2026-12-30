-- tests/v3_slots_riding/proof_test.lua: the riding screen's tests can go red (tests/v3_slots_riding/breaks.lua). How: tests/v3_slots/proof_test.lua,
-- run here on this folder. Run through tests/run.lua.
local T = ...
assert(loadfile(T.dir .. "/v3_slots/proof_test.lua"))(setmetatable({ proof = "v3_slots_riding" }, { __index = T }))
