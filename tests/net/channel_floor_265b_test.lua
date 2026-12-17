-- The second part of tests/net/channel_floor_265_test.lua (whispers are the floor, 2.6.5 A1): a live channel, a channel live for
-- 5 minutes then dead, and every name dead. The tests and their helpers stay in that file; this part loads it with half "b".
-- Loaded by tests/run.lua with its helper table T.
local T = ...
assert(loadfile(T.dir .. "/net/channel_floor_265_test.lua"))(T, "b")
