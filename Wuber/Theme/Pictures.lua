-- Module: Theme.Pictures
-- Purpose: says that the pictures of version 3 (Media/v3) are there. The game reads its list of files, and with it both this
--   file and the new pictures, only when it starts. After an update and a /reload the new T.ART is there already (it is in an
--   old file), the pictures are not; this file is missing then as well. T.HasArt() asks for this one number and nothing else:
--   until it is there, everything is drawn with the older pictures.
-- API: sets T.PICTURES (3: the pictures of version 3)
-- Internals: (none)
-- Uses: Theme.Tokens
-- Later: (none)
-- Events: listens (none); fires (none)
-- Standalone: no. No other file may need this one.
-- Test: tests/v3_art/pictures_test.lua

local _, W = ...
W.Module("Theme.Pictures", { "Theme.Tokens" })

W.Theme.PICTURES = 3
