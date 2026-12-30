-- Module: Core.PioneerList
-- Purpose: the Pioneer Drivers with their numbers, one text for each realm type, as they were when this version came out. Core.Base
--   searches it when a name is asked for (W.PioneerKind, W.PioneerNo); nothing is read or built at login.
-- API: W.PIONEER_LIST, W.PIONEER_LEFT
-- Internals: (none)
-- Uses: (none)
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/v3_pioneer/list_test.lua
-- From: new in Wuber 3.0.0
--
-- Written by tools/pioneer-list.py at a release: do not change it by hand. "1=rowan vale,2=mira stone,": the number, and the name as W.Key writes it.
local _, W = ...
W.Module("Core.PioneerList", {})
-- BEGIN PIONEERS (tools/pioneer-list.py)
W.PIONEER_LEFT = 1000
W.PIONEER_LIST = {
}
-- END PIONEERS
