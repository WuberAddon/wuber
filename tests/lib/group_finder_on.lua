-- tests/lib/group_finder_on.lua: for tests of the Group Finder feature, which the released files keep switched off
-- (GF.ENABLED in Wuber/Net/GroupFinder.lua). Every other test runs with what ships.
--   local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")
--   gfOn(d.W)   -- this client only, before its pages are built; again after a reload (the client loads its files anew)
-- The player's own setting (W.db.groupFinder) stays what the test makes it.
return function(W)
	W.GroupFinder.ENABLED = true
end
