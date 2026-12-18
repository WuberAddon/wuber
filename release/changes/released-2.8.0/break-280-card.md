Version: 2.8.0
For: everyone
Changelog: Update card fixes from the 2.8.0 break test: a long title (French, Spanish, Portuguese, Korean) now wraps and the card grows to hold it instead of ending in "..."; the card keeps clear of Daylight UI's party frames (where there is no such place beside the open Wuber window it waits, not seen, until there is room); Read more that no longer fits beside Wuber's windows hides the card until there is room instead of standing too close to them; boarding a flight while the card shows hides it (not seen) and it comes back after landing; a saved travel time that is not a real number or is absurdly large reads as "Your rides will count the time you save." instead of "inf days".
# Wuber/UI/WhatsNew.lua (SavedLine: K.MAXSAVED; layout: the title wraps and the card grows; WINDOWS: DaylightUIPartyHeader; Expand: no place, hidden and retried; watch and PLAYER_CONTROL_LOST: a flight hides it; Show: laid out again a moment later; Mod.NoRoom)
# tests/layout/f3_j_screens.lua (the Daylight sweep: a card that waits for room beside the unfolded phone is a note, not a broken run)
# tests/v24/newscard_break_test.lua
Player text: The update card's title no longer gets cut off in some languages, it keeps clear of Daylight UI's party frames, and it hides while you fly.
Restart: no
